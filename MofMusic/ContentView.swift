import SwiftUI

struct ContentView: View {
    @StateObject private var state = AppState()
    @State private var showPlayer = false
    var body: some View {
        TabView {
            HomeView(showPlayer: $showPlayer).tabItem { Label("主页", systemImage: "house") }
            PlaylistsView(showPlayer: $showPlayer).tabItem { Label("歌单", systemImage: "music.note.list") }
            SearchView(showPlayer: $showPlayer).tabItem { Label("搜索", systemImage: "magnifyingglass") }
            MineView(showPlayer: $showPlayer).tabItem { Label("我的", systemImage: "person") }
        }
        .environmentObject(state)
        .environmentObject(state.player)
        .safeAreaInset(edge: .bottom) {
            if state.player.current != nil {
                MiniPlayer(showPlayer: $showPlayer).padding(.horizontal, 12).padding(.bottom, 4)
            }
        }
        .sheet(isPresented: $showPlayer) {
            PlayerView().environmentObject(state).environmentObject(state.player)
        }
        .overlay(alignment: .top) {
            if !state.toast.isEmpty {
                Text(state.toast).font(.subheadline)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule()).padding(.top, 8)
            }
        }
    }
}

/// 顶部标题：双击到顶（不用返回顶部按钮）。返回键用系统 iOS 样式，不自绘。
struct TopTitle: View {
    let title: String
    let onDoubleTap: () -> Void
    var body: some View {
        Text(title).font(.headline)
            .onTapGesture(count: 2) { onDoubleTap() }
    }
}

struct CoverImage: View {
    @EnvironmentObject var state: AppState
    let url: String
    var size: CGFloat = 52
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else {
                ZStack {
                    Color.secondary.opacity(0.15)
                    Image(systemName: "music.note").foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous))
        .task(id: url) { await load() }
    }
    private func load() async {
        guard !url.isEmpty else { image = nil; return }
        let key = "cover:" + url
        if let data = state.coverCache.data(for: key), let img = UIImage(data: data) { image = img; return }
        guard let u = URL(string: url) else { return }
        var req = URLRequest(url: u)
        req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let img = UIImage(data: data) else { return }
        image = img
        state.coverCache.store(data: data, for: key)
        state.coverCache.prune(limitBytes: 256_000_000)
    }
}

struct SongRow: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    let song: Song
    var number: Int? = nil
    var body: some View {
        HStack(spacing: 12) {
            if let number {
                Text("\(number).").font(.system(size: 15, weight: .heavy))
                    .frame(width: 30, alignment: .leading)
                    .foregroundStyle(player.current?.key == song.key ? Color.accentColor : .primary)
            } else if state.songCoverOn { CoverImage(url: song.cover) }
            VStack(alignment: .leading, spacing: 3) {
                Text(song.title).lineLimit(1)
                    .foregroundStyle(player.current?.key == song.key ? Color.accentColor : .primary)
                Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if player.songCache.cachedURL(for: song.key) != nil {
                Image(systemName: "arrow.down.circle.fill").font(.caption).foregroundStyle(.secondary)
            }
            Text(song.durationText).font(.caption).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

struct SongListView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    let title: String
    let cover: String
    @State var songs: [Song]
    var numbered = false
    @Binding var showPlayer: Bool
    var body: some View {
        ScrollViewReader { proxy in
        List {
            Section {
                HStack(spacing: 16) {
                    CoverImage(url: cover, size: 92)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(title).font(.title3.bold()).lineLimit(2)
                        Text("\(songs.count) 首").font(.caption).foregroundStyle(.secondary)
                        Button {
                            player.play(songs: songs, startAt: 0); showPlayer = true
                        } label: { Label("播放全部", systemImage: "play.fill").font(.subheadline.bold()) }
                        .buttonStyle(.borderedProminent).disabled(songs.isEmpty)
                    }
                }.listRowSeparator(.hidden).id("top")
            }
            Section {
                ForEach(Array(songs.enumerated()), id: \.element.key) { i, song in
                    SongRow(song: song, number: numbered ? i + 1 : nil)
                        .onTapGesture { player.play(songs: songs, startAt: i); showPlayer = true }
                        .contextMenu {
                            Button(state.isFavorite(song) ? "取消收藏" : "收藏") { state.toggleFavorite(song) }
                            ForEach(state.localPlaylists) { pl in
                                Button("添加到 \(pl.name)") { state.addToLocalPlaylist(pl.id, song: song) }
                            }
                        }
                }
            }
        }
        .listStyle(.plain)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                TopTitle(title: title) {
                    withAnimation { proxy.scrollTo("top", anchor: .top) }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { player.play(songs: songs, startAt: 0); showPlayer = true } label: {
                        Label("播放全部", systemImage: "play.fill")
                    }
                    Button {
                        if player.mode != .shuffle { player.mode = .shuffle }
                        player.play(songs: songs, startAt: 0); showPlayer = true
                    } label: { Label("随机播放", systemImage: "shuffle") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Binding var showPlayer: Bool
    @State private var recommend: [Song] = []
    @State private var playlists: [PlaylistInfo] = []
    @State private var likedSongs: [Song] = []
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                Picker("", selection: $state.homeMode) {
                    Text("推荐").tag("推荐")
                    Text("我喜欢的音乐").tag("我喜欢的音乐")
                    Text("Mof歌单").tag("Mof歌单")
                }.pickerStyle(.segmented).listRowSeparator(.hidden).id("top")
                .onChange(of: state.homeMode) { _ in state.persist() }
                if state.homeMode == "我喜欢的音乐" && !state.isSynced {
                    VStack(spacing: 12) {
                        Text("尚未同步“我喜欢的音乐”")
                        Text("去「我的」同步后显示").font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity).listRowSeparator(.hidden)
                } else {
                    let songs = homeSongs
                    if !songs.isEmpty {
                        Button {
                            player.play(songs: songs, startAt: 0); showPlayer = true
                        } label: {
                            Label(playLabel, systemImage: "play.fill").bold()
                        }.listRowSeparator(.hidden)
                    }
                    ForEach(Array(songs.enumerated()), id: \.element.key) { i, song in
                        SongRow(song: song).onTapGesture {
                            player.play(songs: songs, startAt: i); showPlayer = true
                        }
                    }
                    if state.homeMode == "推荐" && !playlists.isEmpty {
                        Section("推荐歌单") {
                            ForEach(playlists) { pl in
                                NavigationLink {
                                    RemotePlaylistView(playlist: pl, showPlayer: $showPlayer)
                                } label: {
                                    HStack(spacing: 12) {
                                        CoverImage(url: pl.cover)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(pl.name).lineLimit(1)
                                            Text("\(pl.count) 首").font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.plain).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    TopTitle(title: "Mof Music") {
                        withAnimation { proxy.scrollTo("top", anchor: .top) }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { Task { await load() } } label: {
                            Label("刷新推荐", systemImage: "arrow.clockwise")
                        }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .task { await load() }
            .refreshable { await load() }
            .onChange(of: state.uid) { _ in Task { await load() } }
            }
        }
    }
    private var homeSongs: [Song] {
        switch state.homeMode {
        case "我喜欢的音乐": return likedSongs
        case "Mof歌单": return state.localPlaylists.first?.songs ?? []
        default: return recommend
        }
    }
    private var playLabel: String {
        switch state.homeMode {
        case "我喜欢的音乐": return "播放我喜欢的音乐"
        case "Mof歌单": return "播放 Mof歌单"
        default: return "播放今日推荐"
        }
    }
    private func load() async {
        // 没同步也有推荐歌曲和歌单；同步了按喜欢的风格推荐
        if let liked = state.likedPlaylist {
            likedSongs = await API.playlistSongs(id: liked.id).songs
        }
        if state.isSynced && !likedSongs.isEmpty {
            recommend = await API.styleRecommend(liked: likedSongs)
        } else {
            recommend = await API.recommendSongs()
        }
        playlists = await API.recommendPlaylists()
    }
}

struct PlaylistsView: View {
    @EnvironmentObject var state: AppState
    @Binding var showPlayer: Bool
    @State private var showNew = false
    @State private var newName = ""
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                Color.clear.frame(height: 1).listRowSeparator(.hidden).id("top")
                if state.isSynced {
                    Section("网易云同步") {
                        ForEach(state.syncedPlaylists.filter { state.syncEnabled[String($0.id)] ?? true }) { pl in
                            NavigationLink {
                                RemotePlaylistView(playlist: pl, showPlayer: $showPlayer)
                            } label: {
                                HStack(spacing: 12) {
                                    CoverImage(url: pl.cover)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(pl.liked ? "我喜欢的音乐" : pl.name).lineLimit(1)
                                        Text("网易云导入 · \(pl.count) 首").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                Section("Mof歌单") {
                    ForEach(state.localPlaylists) { pl in
                        NavigationLink {
                            SongListView(title: pl.name, cover: pl.songs.first?.cover ?? "",
                                         songs: pl.songs, showPlayer: $showPlayer)
                        } label: {
                            HStack(spacing: 12) {
                                CoverImage(url: pl.songs.first?.cover ?? "")
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(pl.name).lineLimit(1)
                                    Text("\(state.isSynced ? "已同步" : "未同步") · \(pl.songs.count) 首")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        state.localPlaylists.remove(atOffsets: offsets)
                        if state.localPlaylists.isEmpty {
                            state.localPlaylists = [LocalPlaylist(id: "mof-default", name: "Mof歌单", songs: [])]
                        }
                        state.persist(); state.pushCloud()
                    }
                }
                if !state.favorites.isEmpty {
                    Section {
                        NavigationLink {
                            SongListView(title: "我喜欢的音乐", cover: state.favorites.first?.cover ?? "",
                                         songs: state.favorites, showPlayer: $showPlayer)
                        } label: { Label("收藏 · \(state.favorites.count) 首", systemImage: "heart") }
                    }
                }
                if !state.recent.isEmpty {
                    Section {
                        NavigationLink {
                            SongListView(title: "最近播放", cover: state.recent.first?.cover ?? "",
                                         songs: state.recent, showPlayer: $showPlayer)
                        } label: { Label("最近播放 · \(state.recent.count) 首", systemImage: "clock") }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    TopTitle(title: "歌单") {
                        withAnimation { proxy.scrollTo("top", anchor: .top) }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { showNew = true } label: {
                            Label("新建歌单", systemImage: "plus")
                        }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .alert("新建歌单", isPresented: $showNew) {
                TextField("歌单名", text: $newName)
                Button("取消", role: .cancel) { newName = "" }
                Button("新建") {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    state.localPlaylists.append(LocalPlaylist(id: UUID().uuidString,
                        name: name.isEmpty ? "Mof歌单" : name, songs: []))
                    newName = ""; state.persist(); state.pushCloud()
                }
            }
            }
        }
    }
}

struct RemotePlaylistView: View {
    let playlist: PlaylistInfo
    @Binding var showPlayer: Bool
    @State private var songs: [Song] = []
    @State private var loaded = false
    var body: some View {
        Group {
            if loaded {
                SongListView(title: playlist.liked ? "我喜欢的音乐" : playlist.name,
                             cover: playlist.cover, songs: songs, showPlayer: $showPlayer)
            } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .task { songs = await API.playlistSongs(id: playlist.id).songs; loaded = true }
    }
}

struct SearchView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Binding var showPlayer: Bool
    @State private var query = ""
    @State private var source = "netease"
    @State private var results: [Song] = []
    @State private var artists: [ArtistInfo] = []
    @State private var chartName = ""
    @State private var chart: [Song] = []
    @State private var recommend: [Song] = []
    @State private var searching = false
    @State private var searched = false
    @State private var offset = 0
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                Picker("", selection: $source) {
                    Text("网易云").tag("netease")
                    Text("QQ音乐").tag("qq")
                    Text("酷我").tag("kuwo")
                }.pickerStyle(.segmented).listRowSeparator(.hidden).id("top")
                .onChange(of: source) { _ in
                    Task { await loadHome() }
                    if searched { Task { await doSearch(reset: true) } }
                }
                if searching && results.isEmpty {
                    ForEach(0..<6, id: \.self) { _ in
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 9).fill(.secondary.opacity(0.15)).frame(width: 52, height: 52)
                            VStack(alignment: .leading, spacing: 6) {
                                RoundedRectangle(cornerRadius: 4).fill(.secondary.opacity(0.15)).frame(width: 140, height: 14)
                                RoundedRectangle(cornerRadius: 4).fill(.secondary.opacity(0.1)).frame(width: 90, height: 11)
                            }
                        }.listRowSeparator(.hidden)
                    }
                } else if searched {
                    if !artists.isEmpty {
                        Section("艺人") {
                            ForEach(artists.prefix(5)) { artist in
                                NavigationLink {
                                    ArtistView(artist: artist, showPlayer: $showPlayer)
                                } label: {
                                    HStack(spacing: 12) {
                                        CoverImage(url: artist.cover)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(artist.name)
                                            Text("\(artist.musicSize) 首").font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Section("搜索结果") {
                        ForEach(Array(results.enumerated()), id: \.element.key) { i, song in
                            SongRow(song: song)
                                .onTapGesture { player.play(songs: results, startAt: i); showPlayer = true }
                                .onAppear {
                                    if source == "netease" && i >= results.count / 2 && !searching && results.count >= 20 {
                                        Task { await doSearch(reset: false) }
                                    }
                                }
                        }
                        if searching {
                            HStack { Spacer(); Text("正在加载…").font(.caption).foregroundStyle(.secondary); Spacer() }
                                .listRowSeparator(.hidden)
                        }
                    }
                } else {
                    if !state.searchHistory.isEmpty {
                        Section("搜索历史") {
                            ForEach(state.searchHistory, id: \.self) { h in
                                Text(h).onTapGesture { query = h; Task { await doSearch(reset: true) } }
                            }
                            Button("清空历史", role: .destructive) { state.searchHistory = []; state.persist() }
                        }
                    }
                    if !recommend.isEmpty {
                        Section("为你推荐") {
                            ForEach(Array(recommend.enumerated()), id: \.element.key) { i, song in
                                SongRow(song: song).onTapGesture {
                                    player.play(songs: recommend, startAt: i); showPlayer = true
                                }
                            }
                        }
                    }
                    if !chart.isEmpty {
                        Section(chartName.isEmpty ? "排行" : chartName) {
                            ForEach(Array(chart.enumerated()), id: \.element.key) { i, song in
                                SongRow(song: song, number: i + 1).onTapGesture {
                                    player.play(songs: chart, startAt: i); showPlayer = true
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.plain).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    TopTitle(title: "搜索") {
                        withAnimation { proxy.scrollTo("top", anchor: .top) }
                    }
                }
            }
            .searchable(text: $query, prompt: "搜索歌曲、艺人")
            .onSubmit(of: .search) { Task { await doSearch(reset: true) } }
            .onChange(of: query) { q in if q.isEmpty { searched = false; results = []; artists = [] } }
            .task { await loadHome() }
            }
        }
    }
    private func loadHome() async {
        let home = await API.searchHome(source: source)
        chartName = home.chartName; chart = home.chart; recommend = home.recommend
    }
    private func doSearch(reset: Bool) async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        if reset {
            offset = 0; results = []; searched = true
            state.searchHistory.removeAll { $0 == q }
            state.searchHistory.insert(q, at: 0)
            if state.searchHistory.count > 20 { state.searchHistory = Array(state.searchHistory.prefix(20)) }
            state.persist()
            artists = source == "netease" ? await API.searchArtists(q) : []
        }
        searching = true
        let page = await API.search(q, source: source, offset: offset)
        searching = false
        if reset { results = page }
        else {
            let seen = Set(results.map { $0.key })
            results += page.filter { !seen.contains($0.key) }
        }
        offset += page.count
    }
}

struct ArtistView: View {
    let artist: ArtistInfo
    @Binding var showPlayer: Bool
    @State private var songs: [Song] = []
    @State private var loaded = false
    var body: some View {
        Group {
            if loaded {
                SongListView(title: artist.name, cover: artist.cover, songs: songs, showPlayer: $showPlayer)
            } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .task { songs = await API.artistSongs(id: artist.id).songs; loaded = true }
    }
}

struct MineView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Binding var showPlayer: Bool
    @State private var showSync = false
    @State private var showLogout = false
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                Section {
                    HStack(spacing: 14) {
                        CoverImage(url: state.avatar, size: 56)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(state.isSynced ? state.nickname : "Mof Music").bold()
                            if state.isSynced {
                                Text("UID \(state.uid)").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if state.isSynced {
                            Button("登出") { showLogout = true }.buttonStyle(.bordered)
                        } else {
                            Button("同步") { showSync = true }.buttonStyle(.borderedProminent)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { showSync = true }
                }.id("top")
                Section {
                    NavigationLink {
                        SettingsView()
                    } label: { Label("设置", systemImage: "gearshape") }
                }
                Section {
                    NavigationLink {
                        SongListView(title: "最近播放", cover: state.recent.first?.cover ?? "",
                                     songs: state.recent, showPlayer: $showPlayer)
                    } label: { Label("最近播放", systemImage: "clock") }
                    NavigationLink {
                        SongListView(title: "我喜欢的音乐", cover: state.favorites.first?.cover ?? "",
                                     songs: state.favorites, showPlayer: $showPlayer)
                    } label: { Label("我喜欢的音乐", systemImage: "heart") }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    TopTitle(title: "我的") {
                        withAnimation { proxy.scrollTo("top", anchor: .top) }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { showSync = true } label: {
                            Label(state.isSynced ? "同步歌单" : "同步", systemImage: "arrow.triangle.2.circlepath")
                        }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .sheet(isPresented: $showSync) { SyncView().environmentObject(state) }
            .confirmationDialog("登出后只解绑 UID，已同步歌单保留。", isPresented: $showLogout) {
                Button("登出", role: .destructive) { state.logout() }
                Button("取消", role: .cancel) {}
            }
            }
        }
    }
}

/// 设置页：从「我的」推入，左侧系统返回（iOS 样式）。歌单页、艺人页同理推入左侧返回。
struct SettingsView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @State private var customText = ""
    @State private var statsTick = 0
    var body: some View {
        ScrollViewReader { proxy in
            List {
                Color.clear.frame(height: 1).listRowSeparator(.hidden).id("top")
                Section("常用") {
                    Toggle("歌单内歌曲封面", isOn: $state.songCoverOn)
                        .onChange(of: state.songCoverOn) { _ in state.persist() }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("收藏功能")
                        Picker("收藏功能", selection: $state.favTarget) {
                            Text("Mof歌单").tag("mof")
                            Text("我喜欢的音乐").tag("liked")
                        }.pickerStyle(.segmented)
                        .onChange(of: state.favTarget) { _ in state.persist() }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("首页模式")
                        Picker("首页模式", selection: $state.homeMode) {
                            Text("推荐").tag("推荐")
                            Text("我喜欢的音乐").tag("我喜欢的音乐")
                            Text("Mof歌单").tag("Mof歌单")
                        }.pickerStyle(.segmented)
                        .onChange(of: state.homeMode) { _ in state.persist() }
                    }
                    HStack {
                        Text("首页样式")
                        Spacer()
                        Text(state.homeStyle).foregroundStyle(.secondary)
                    }
                }
                Section("播放页和歌词") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("播放器样式")
                        Picker("播放器样式", selection: $state.playerStyle) {
                            Text("极简").tag("极简")
                            Text("经典").tag("经典")
                        }.pickerStyle(.segmented)
                        .onChange(of: state.playerStyle) { _ in state.persist() }
                    }
                    HStack {
                        Text("横屏播放样式")
                        Spacer()
                        Text(state.landStyle).foregroundStyle(.secondary)
                    }
                    Toggle("歌词居左", isOn: $state.lyricLeft)
                        .onChange(of: state.lyricLeft) { _ in state.persist() }
                }
                Section("歌曲缓存") {
                    Picker("歌曲缓存上限", selection: Binding(
                        get: { state.cacheCustom ? -1 : state.cacheGB },
                        set: { v in
                            if v < 0 { state.cacheCustom = true }
                            else { state.cacheCustom = false; state.cacheGB = v; state.applyCacheLimit() }
                            statsTick += 1
                        })) {
                        Text("1G").tag(1.0); Text("2G").tag(2.0); Text("3G").tag(3.0)
                        Text("4G").tag(4.0); Text("5G").tag(5.0); Text("自定义").tag(-1.0)
                    }
                    if state.cacheCustom {
                        HStack {
                            TextField("自定义 GB", text: $customText).keyboardType(.decimalPad)
                            Button("确定") {
                                if let v = Double(customText), v >= 0.1, v <= 20 {
                                    state.cacheGB = v; state.applyCacheLimit(); statsTick += 1
                                }
                            }
                        }
                    }
                    HStack {
                        Text("歌曲已用 \(formatBytes(player.songCache.totalBytes)) · \(player.songCache.count) 首")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("清除歌曲", role: .destructive) { player.songCache.clearAll(); statsTick += 1 }
                            .font(.caption)
                    }
                    HStack {
                        Text("封面已用 \(formatBytes(state.coverCache.totalBytes)) · \(state.coverCache.count) 张")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("清除封面", role: .destructive) { state.coverCache.clearAll(); statsTick += 1 }
                            .font(.caption)
                    }
                    Text("播过的歌自动存本地，断网能播。超出上限自动清理最久没用的。")
                        .font(.caption).foregroundStyle(.secondary)
                }.id(statsTick)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    TopTitle(title: "设置") {
                        withAnimation { proxy.scrollTo("top", anchor: .top) }
                    }
                }
            }
        }
    }
}

struct SyncView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) var dismiss
    @State private var input = ""
    @State private var syncing = false
    @State private var error = ""
    var body: some View {
        NavigationStack {
            Form {
                if !state.isSynced {
                    Section {
                        TextField("粘贴网易云主页链接或 UID", text: $input).autocorrectionDisabled()
                        Text("获取方法：网易云 - 我的 - 右上角更多 - 分享 - 复制链接")
                            .font(.caption).foregroundStyle(.secondary)
                        if !error.isEmpty { Text(error).font(.caption).foregroundStyle(.red) }
                    }
                } else {
                    Section {
                        HStack(spacing: 12) {
                            CoverImage(url: state.avatar, size: 48)
                            VStack(alignment: .leading) {
                                Text(state.nickname).bold()
                                Text("UID \(state.uid)").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section("同步歌单") {
                        ForEach(state.syncedPlaylists) { pl in
                            Toggle(pl.liked ? "我喜欢的音乐" : pl.name, isOn: Binding(
                                get: { state.syncEnabled[String(pl.id)] ?? true },
                                set: { state.syncEnabled[String(pl.id)] = $0; state.persist() }))
                        }
                    }
                }
            }
            .navigationTitle("同步")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(syncing ? "同步中…" : "完成") {
                        Task {
                            if state.isSynced { dismiss(); return }
                            syncing = true
                            let ok = await state.syncWithUID(input)
                            syncing = false
                            if ok { dismiss() } else { error = "没同步上，检查链接再试" }
                        }
                    }.disabled(syncing || (!state.isSynced && input.isEmpty))
                }
            }
        }
    }
}

struct MiniPlayer: View {
    @EnvironmentObject var player: Player
    @Binding var showPlayer: Bool
    var body: some View {
        if let song = player.current {
            HStack(spacing: 12) {
                CoverImage(url: song.cover, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(song.title).font(.subheadline.bold()).lineLimit(1)
                    Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button { player.toggle() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.title3)
                }
                Button { player.next() } label: {
                    Image(systemName: "forward.fill").font(.title3)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
            .onTapGesture { showPlayer = true }
        }
    }
}

struct PlayerView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Environment(\.dismiss) var dismiss
    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var scrubbing: Double? = nil
    var body: some View {
        ZStack {
            if let song = player.current, !song.cover.isEmpty {
                CoverImage(url: song.cover, size: 600).blur(radius: 60).opacity(0.45).ignoresSafeArea()
            }
            VStack(spacing: 18) {
                HStack {
                    Button { dismiss() } label: { Image(systemName: "chevron.down").font(.title3) }
                    Spacer()
                    if !player.lyrics.isEmpty {
                        Button { player.showTranslation.toggle() } label: {
                            Text("译").font(player.showTranslation ? .body.bold() : .body)
                        }
                    }
                }.padding(.horizontal, 20)
                if showLyrics {
                    LyricsView().frame(maxHeight: .infinity)
                        .onTapGesture { showLyrics = false }
                } else if let song = player.current {
                    // 经典：封面卡片；极简：封面贴边放大。默认经典
                    CoverImage(url: song.cover,
                               size: state.playerStyle == "极简"
                                   ? min(UIScreen.main.bounds.width, 420) : 300)
                        .shadow(color: .black.opacity(0.25), radius: 24, y: 12)
                        .onTapGesture { showLyrics = true }
                    // 封面页歌词常开（无开关）：当前句 + 下一句
                    CoverLyrics()
                    Spacer()
                }
                if let song = player.current {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(song.title).font(.title3.bold()).lineLimit(1)
                            Text(song.artist).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Button { state.toggleFavorite(song) } label: {
                            Image(systemName: state.isFavorite(song) ? "heart.fill" : "heart").font(.title3)
                        }
                    }.padding(.horizontal, 24)
                }
                VStack(spacing: 4) {
                    Slider(value: Binding(get: { scrubbing ?? player.currentTime },
                                          set: { scrubbing = $0 }),
                           in: 0...max(player.duration, 1),
                           onEditingChanged: { editing in
                               if !editing, let v = scrubbing { player.seek(to: v); scrubbing = nil }
                           })
                    HStack {
                        Text(timeText(scrubbing ?? player.currentTime))
                        Spacer()
                        if player.loading { Text("加载中").foregroundStyle(.secondary) }
                        Spacer()
                        Text(timeText(player.duration))
                    }.font(.caption).foregroundStyle(.secondary)
                }.padding(.horizontal, 24)
                HStack(spacing: 36) {
                    Button { player.cycleMode() } label: { Image(systemName: modeIcon).font(.title3) }
                    Button { player.previous() } label: { Image(systemName: "backward.fill").font(.title) }
                    Button { player.toggle() } label: {
                        Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 68))
                    }
                    Button { player.next() } label: { Image(systemName: "forward.fill").font(.title) }
                    Button { showQueue = true } label: { Image(systemName: "list.bullet").font(.title3) }
                }
                Text(player.mode.rawValue).font(.caption).foregroundStyle(.secondary).padding(.bottom, 12)
            }.padding(.top, 12)
        }
        .sheet(isPresented: $showQueue) {
            NavigationStack {
                List {
                    ForEach(Array(player.queue.enumerated()), id: \.element.key) { i, song in
                        SongRow(song: song).onTapGesture { player.jump(to: i); showQueue = false }
                    }
                }.listStyle(.plain).navigationTitle("播放列表").navigationBarTitleDisplayMode(.inline)
            }
            .environmentObject(state).environmentObject(player)
            .presentationDetents([.medium, .large])
        }
    }
    private var modeIcon: String {
        switch player.mode {
        case .sequence: return "repeat"
        case .single: return "repeat.1"
        case .shuffle: return "shuffle"
        }
    }
    private func timeText(_ s: Double) -> String {
        let v = max(0, Int(s))
        return String(format: "%d:%02d", v / 60, v % 60)
    }
}

/// 封面页歌词：常开，当前句 + 下一句，居左跟设置走
struct CoverLyrics: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    var body: some View {
        let idx = player.lyrics.lastIndex { $0.time <= player.currentTime }
        VStack(alignment: state.lyricLeft ? .leading : .center, spacing: 6) {
            if let idx {
                Text(player.lyrics[idx].text).font(.headline).lineLimit(2)
                    .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                if idx + 1 < player.lyrics.count {
                    Text(player.lyrics[idx + 1].text).font(.subheadline)
                        .foregroundStyle(.secondary).lineLimit(1)
                        .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: state.lyricLeft ? .leading : .center)
        .padding(.horizontal, 24)
        .frame(minHeight: 52, alignment: .top)
    }
}

struct LyricsView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    var body: some View {
        if player.lyrics.isEmpty {
            VStack { Spacer(); Text("暂无歌词").foregroundStyle(.secondary); Spacer() }
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: state.lyricLeft ? .leading : .center, spacing: 18) {
                        ForEach(player.lyrics) { line in
                            let active = line.id == currentLineId
                            VStack(alignment: state.lyricLeft ? .leading : .center, spacing: 4) {
                                Text(line.text)
                                    .font(active ? .title3.bold() : .body)
                                    .foregroundStyle(active ? .primary : .secondary)
                                    .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                                if player.showTranslation && !line.translation.isEmpty {
                                    Text(line.translation).font(.caption).foregroundStyle(.secondary)
                                        .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                                }
                            }
                            .frame(maxWidth: .infinity,
                                   alignment: state.lyricLeft ? .leading : .center)
                            .id(line.id)
                            .onTapGesture { player.seek(to: line.time) }
                        }
                    }.padding(.horizontal, 28).padding(.vertical, 120)
                }
                .onChange(of: currentLineId) { id in
                    if let id {
                        withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo(id, anchor: .center) }
                    }
                }
            }
        }
    }
    private var currentLineId: Double? {
        player.lyrics.last { $0.time <= player.currentTime }?.id
    }
}

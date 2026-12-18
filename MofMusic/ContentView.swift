import SwiftUI

// MARK: - 网页液态玻璃配色（照真站 theme-glass 变量）
enum G {
    static let bg = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0, green: 0, blue: 0, alpha: 1)
        : UIColor(red: 1, green: 1, blue: 1, alpha: 1) })
    static let card = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)   // #1C1C1E
        : UIColor(red: 1, green: 1, blue: 1, alpha: 1) })
    static let cardSoft = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1)   // #2C2C2E
        : UIColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1) }) // #F5F5F7
    static let line = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.22, green: 0.22, blue: 0.23, alpha: 1)   // #38383A
        : UIColor(red: 0.90, green: 0.90, blue: 0.91, alpha: 1) }) // #E6E6E8
    static let ink = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1)   // #F5F5F7
        : UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1) }) // #1D1D1F
    static let inkSoft = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.68, green: 0.68, blue: 0.70, alpha: 1)   // #AEAEB2
        : UIColor(red: 0.43, green: 0.43, blue: 0.45, alpha: 1) }) // #6E6E73
    static let inkFaint = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.39, green: 0.39, blue: 0.40, alpha: 1)   // #636366
        : UIColor(red: 0.68, green: 0.68, blue: 0.70, alpha: 1) }) // #AEAEB2
    static let blue = Color(red: 0.04, green: 0.52, blue: 1.0)    // #0A84FF
}

/// 悬浮玻璃胶囊：系统毛玻璃材质 + 斜向高光 + 亮边（照网页底栏/迷你播放器）
struct GlassCapsule: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background {
                Capsule(style: .continuous).fill(.ultraThinMaterial)
                Capsule(style: .continuous).fill(
                    LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.06),
                                            .white.opacity(0.03), .white.opacity(0.22)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(.white.opacity(0.55), lineWidth: 0.7)
            }
            .shadow(color: .black.opacity(0.14), radius: 18, y: 8)
    }
}
extension View {
    func glassCapsule() -> some View { modifier(GlassCapsule()) }
}

/// 页面大标题（内容里左对齐大字，没有标题顶栏），双击到顶
struct PageTitleRow<MenuContent: View>: View {
    let title: String
    let onDoubleTap: () -> Void
    @ViewBuilder var menu: () -> MenuContent
    var body: some View {
        HStack(alignment: .center) {
            Text(title)
                .font(.system(size: 34, weight: .heavy))
                .foregroundStyle(G.ink)
                .onTapGesture(count: 2) { onDoubleTap() }
            Spacer()
            menu()
        }
        .padding(.top, 14).padding(.bottom, 6)
    }
}

struct GlassCircleMenu<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        Menu {
            content()
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(G.ink)
                .frame(width: 40, height: 40)
                .glassCapsule()
        }
    }
}

struct ContentView: View {
    @StateObject private var state = AppState()
    @State private var showPlayer = false
    @State private var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            HomeView(showPlayer: $showPlayer).tag(0)
            PlaylistsView(showPlayer: $showPlayer).tag(1)
            MineView(showPlayer: $showPlayer).tag(2)
            SearchView(showPlayer: $showPlayer).tag(3)
        }
        .toolbar(.hidden, for: .tabBar)
        .environmentObject(state)
        .environmentObject(state.player)
        .safeAreaInset(edge: .bottom) {
            DockView(tab: $tab, showPlayer: $showPlayer)
        }
        .sheet(isPresented: $showPlayer) {
            PlayerView().environmentObject(state).environmentObject(state.player)
        }
        .overlay(alignment: .top) {
            if !state.toast.isEmpty {
                Text(state.toast).font(.subheadline).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Color.black.opacity(0.82), in: Capsule()).padding(.top, 8)
            }
        }
    }
}

/// 底栏：迷你播放器胶囊 + 底栏胶囊，悬浮、左右留白 21（照网页 dock）
struct DockView: View {
    @EnvironmentObject var state: AppState
    @Binding var tab: Int
    @Binding var showPlayer: Bool
    private let tabs: [(String, String)] = [
        ("首页", "house"), ("歌单", "list.bullet"),
        ("我的", "person"), ("搜索", "magnifyingglass"),
    ]
    var body: some View {
        VStack(spacing: 7) {
            if state.player.current != nil {
                MiniPlayer(showPlayer: $showPlayer)
            }
            HStack(spacing: 0) {
                ForEach(Array(tabs.enumerated()), id: \.offset) { i, t in
                    Button {
                        tab = i
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: t.1)
                                .font(.system(size: 21, weight: .regular))
                            Text(t.0).font(.system(size: 11, weight: tab == i ? .semibold : .regular))
                        }
                        .foregroundStyle(tab == i ? G.blue : G.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background {
                            if tab == i {
                                Capsule(style: .continuous)
                                    .fill(Color.primary.opacity(0.07))
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .glassCapsule()
        }
        .padding(.horizontal, 21)
        .padding(.bottom, 4)
    }
}

struct MiniPlayer: View {
    @EnvironmentObject var player: Player
    @Binding var showPlayer: Bool
    var body: some View {
        if let song = player.current {
            HStack(spacing: 8) {
                CoverImage(url: song.cover, size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(song.title).font(.system(size: 15, weight: .medium))
                        .foregroundStyle(G.ink).lineLimit(1)
                    Text(song.artist).font(.system(size: 13))
                        .foregroundStyle(G.inkSoft).lineLimit(1)
                }
                Spacer()
                Button { player.toggle() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 20)).foregroundStyle(G.ink)
                        .frame(width: 40, height: 40).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button { player.next() } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 18)).foregroundStyle(G.ink)
                        .frame(width: 40, height: 40).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 12).padding(.trailing, 8)
            .frame(height: 48)
            .glassCapsule()
            .contentShape(Capsule())
            .onTapGesture { showPlayer = true }
        }
    }
}

struct CoverImage: View {
    @EnvironmentObject var state: AppState
    let url: String
    var size: CGFloat = 52
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    G.cardSoft
                    Image(systemName: "music.note").foregroundStyle(G.inkFaint)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.16, style: .continuous))
        .task(id: url + "|\(Int(size))") { await load() }
    }
    private func load() async {
        guard !url.isEmpty, let u = API.webURL(url) else { image = nil; return }
        let key = "cover:" + url
        let maxPixel = min(size * 3, 900)
        if let data = state.coverCache.data(for: key) {
            image = downsampledImage(data: data, maxPixel: maxPixel)
            return
        }
        var req = URLRequest(url: u)
        req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              !Task.isCancelled,
              let img = downsampledImage(data: data, maxPixel: maxPixel) else { return }
        image = img
        if data.count <= 1_500_000 {
            state.coverCache.store(data: data, for: key)
            state.coverCache.prune(limitBytes: 256_000_000)
        }
    }
}

struct SongRow: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    let song: Song
    var number: Int? = nil
    var body: some View {
        let now = player.current?.key == song.key
        HStack(spacing: 12) {
            if let number {
                Text("\(number)")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 22)
                    .foregroundStyle(number <= 3 ? G.ink : G.inkFaint)
            } else if state.songCoverOn {
                CoverImage(url: song.cover, size: 52)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title).font(.system(size: 15, weight: now ? .semibold : .medium))
                    .foregroundStyle(G.ink).lineLimit(1)
                Text(song.artist).font(.system(size: 13))
                    .foregroundStyle(G.inkSoft).lineLimit(1)
            }
            Spacer()
            if player.songCache.peekURL(for: song.key) != nil {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.caption).foregroundStyle(G.inkFaint)
            }
            Text(song.durationText).font(.system(size: 13)).foregroundStyle(G.inkFaint)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background {
            if now {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(G.cardSoft)
            }
        }
        .contentShape(Rectangle())
    }
}

/// 歌曲列表卡：白卡圆角 20、细边、行间细分隔线（照网页 song-list-card）
struct SongCardList: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    let songs: [Song]
    var numbered = false
    @Binding var showPlayer: Bool
    var onTapIndex: ((Int) -> Void)? = nil
    var onLastAppear: (() -> Void)? = nil
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(songs.enumerated()), id: \.offset) { i, song in
                SongRow(song: song, number: numbered ? i + 1 : nil)
                    .onTapGesture {
                        if let onTapIndex { onTapIndex(i) }
                        else { player.play(songs: songs, startAt: i); showPlayer = true }
                    }
                    .onAppear { if i == songs.count - 1 { onLastAppear?() } }
                    .contextMenu {
                        Button(state.isFavorite(song) ? "取消收藏" : "收藏") {
                            state.toggleFavorite(song)
                        }
                        ForEach(state.localPlaylists) { pl in
                            Button("添加到 \(pl.name)") { state.addToLocalPlaylist(pl.id, song: song) }
                        }
                    }
                if i < songs.count - 1 {
                    Divider().overlay(G.line).padding(.leading, 76)
                }
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 4)
        .background(G.card)
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(G.line, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct SectionHead: View {
    let title: String
    var count: String = ""
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(G.ink)
            Spacer()
            if !count.isEmpty {
                Text(count).font(.system(size: 13)).foregroundStyle(G.inkFaint)
            }
        }
        .padding(.top, 12).padding(.bottom, 10)
    }
}

// MARK: - 首页（照网页：大标题、推荐歌单网格、今日推荐列表）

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
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        PageTitleRow(title: "首页") {
                            withAnimation { proxy.scrollTo("top", anchor: .top) }
                        } menu: {
                            GlassCircleMenu {
                                Button { Task { await load() } } label: {
                                    Label("刷新推荐", systemImage: "arrow.clockwise")
                                }
                            }
                        }
                        .id("top")
                        if state.homeMode == "推荐" {
                            if !playlists.isEmpty {
                                SectionHead(title: "推荐歌单")
                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                                    GridItem(.flexible(), spacing: 12)],
                                          spacing: 16) {
                                    ForEach(playlists) { pl in
                                        NavigationLink {
                                            RemotePlaylistView(playlist: pl, showPlayer: $showPlayer)
                                        } label: {
                                            VStack(alignment: .leading, spacing: 0) {
                                                GeometryReader { geo in
                                                    CoverImage(url: pl.cover, size: geo.size.width)
                                                }
                                                .aspectRatio(1, contentMode: .fit)
                                                Text(pl.name)
                                                    .font(.system(size: 15, weight: .medium))
                                                    .foregroundStyle(G.ink).lineLimit(1)
                                                    .padding(.top, 9)
                                                Text("\(pl.count) 首")
                                                    .font(.system(size: 13))
                                                    .foregroundStyle(G.inkSoft)
                                                    .padding(.top, 2)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            HStack(alignment: .center) {
                                SectionHead(title: "今日推荐", count: "\(recommend.count) 首")
                                if !recommend.isEmpty {
                                    Button {
                                        player.play(songs: recommend, startAt: 0); showPlayer = true
                                    } label: {
                                        Label("播放今日推荐", systemImage: "play.fill")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(G.bg)
                                            .padding(.horizontal, 16).frame(height: 38)
                                            .background(G.ink, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.top, 12).padding(.bottom, 10).padding(.leading, 10)
                                }
                            }
                            if !recommend.isEmpty {
                                SongCardList(songs: recommend, showPlayer: $showPlayer)
                            }
                        } else if state.homeMode == "我喜欢的音乐" {
                            SectionHead(title: "我喜欢的音乐", count: "\(likedSongs.count) 首")
                            if !state.isSynced {
                                Text("尚未同步“我喜欢的音乐”，去「我的」同步后显示")
                                    .font(.subheadline).foregroundStyle(G.inkSoft)
                                    .frame(maxWidth: .infinity).padding(.vertical, 28)
                                    .background(G.card)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .strokeBorder(G.line, lineWidth: 1)
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            } else if !likedSongs.isEmpty {
                                SongCardList(songs: likedSongs, showPlayer: $showPlayer)
                            }
                        } else {
                            let songs = state.localPlaylists.first?.songs ?? []
                            SectionHead(title: "Mof歌单", count: "\(songs.count) 首")
                            if !songs.isEmpty {
                                SongCardList(songs: songs, showPlayer: $showPlayer)
                            }
                        }
                        Color.clear.frame(height: 16)
                    }
                    .padding(.horizontal, 16)
                }
                .background(G.bg)
                .toolbar(.hidden, for: .navigationBar)
                .task { await load() }
                .refreshable { await load() }
                .onChange(of: state.uid) { _ in Task { await load() } }
            }
        }
    }
    private func load() async {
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

// MARK: - 歌单页 / 详情

struct SongListView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    let title: String
    let cover: String
    @State var songs: [Song]
    var numbered = false
    @Binding var showPlayer: Bool
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    CoverImage(url: cover, size: 92)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(title).font(.title3.bold()).foregroundStyle(G.ink).lineLimit(2)
                        Text("\(songs.count) 首").font(.caption).foregroundStyle(G.inkSoft)
                        Button {
                            player.play(songs: songs, startAt: 0); showPlayer = true
                        } label: {
                            Label("播放全部", systemImage: "play.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(G.bg)
                                .padding(.horizontal, 16).frame(height: 38)
                                .background(G.ink, in: Capsule())
                        }
                        .buttonStyle(.plain).disabled(songs.isEmpty)
                    }
                    Spacer()
                }
                .padding(.top, 8).padding(.bottom, 14)
                if !songs.isEmpty {
                    SongCardList(songs: songs, numbered: numbered, showPlayer: $showPlayer)
                }
                Color.clear.frame(height: 16)
            }
            .padding(.horizontal, 16)
        }
        .background(G.bg)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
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

struct PlaylistsView: View {
    @EnvironmentObject var state: AppState
    @Binding var showPlayer: Bool
    @State private var showNew = false
    @State private var newName = ""
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    PageTitleRow(title: "歌单") {
                        withAnimation { proxy.scrollTo("top", anchor: .top) }
                    } menu: {
                        GlassCircleMenu {
                            Button { showNew = true } label: {
                                Label("新建歌单", systemImage: "plus")
                            }
                        }
                    }
                    .listRowSeparator(.hidden).listRowBackground(Color.clear).id("top")
                    if state.isSynced {
                        Section("网易云同步") {
                            ForEach(state.syncedPlaylists.filter { state.syncEnabled[String($0.id)] ?? true }) { pl in
                                NavigationLink {
                                    RemotePlaylistView(playlist: pl, showPlayer: $showPlayer)
                                } label: {
                                    HStack(spacing: 12) {
                                        CoverImage(url: pl.cover, size: 52)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(pl.liked ? "我喜欢的音乐" : pl.name)
                                                .font(.system(size: 15, weight: .medium))
                                                .foregroundStyle(G.ink).lineLimit(1)
                                            Text("网易云导入 · \(pl.count) 首")
                                                .font(.system(size: 13)).foregroundStyle(G.inkSoft)
                                        }
                                    }
                                }
                                .listRowBackground(G.card)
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
                                    CoverImage(url: pl.songs.first?.cover ?? "", size: 52)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pl.name)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(G.ink).lineLimit(1)
                                        Text("\(state.isSynced ? "已同步" : "未同步") · \(pl.songs.count) 首")
                                            .font(.system(size: 13)).foregroundStyle(G.inkSoft)
                                    }
                                }
                            }
                            .listRowBackground(G.card)
                        }
                        .onDelete { offsets in
                            state.localPlaylists.remove(atOffsets: offsets)
                            if state.localPlaylists.isEmpty {
                                state.localPlaylists = [LocalPlaylist(id: "mof-default", name: "Mof歌单", songs: [])]
                            }
                            state.persist(); state.pushCloud()
                        }
                    }
                    if !state.favorites.isEmpty || !state.recent.isEmpty {
                        Section {
                            if !state.favorites.isEmpty {
                                NavigationLink {
                                    SongListView(title: "我喜欢的音乐", cover: state.favorites.first?.cover ?? "",
                                                 songs: state.favorites, showPlayer: $showPlayer)
                                } label: { Label("我喜欢的音乐 · \(state.favorites.count) 首", systemImage: "heart") }
                                    .listRowBackground(G.card)
                            }
                            if !state.recent.isEmpty {
                                NavigationLink {
                                    SongListView(title: "最近播放", cover: state.recent.first?.cover ?? "",
                                                 songs: state.recent, showPlayer: $showPlayer)
                                } label: { Label("最近播放 · \(state.recent.count) 首", systemImage: "clock") }
                                    .listRowBackground(G.card)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(G.bg)
                .toolbar(.hidden, for: .navigationBar)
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
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(G.bg)
                    .navigationTitle("").navigationBarTitleDisplayMode(.inline)
            }
        }
        .task { songs = await API.playlistSongs(id: playlist.id).songs; loaded = true }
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
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(G.bg)
                    .navigationTitle("").navigationBarTitleDisplayMode(.inline)
            }
        }
        .task { songs = await API.artistSongs(id: artist.id).songs; loaded = true }
    }
}

// MARK: - 搜索（照网页：大标题、玻璃搜索胶囊、来源分段胶囊）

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
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        PageTitleRow(title: "搜索") {
                            withAnimation { proxy.scrollTo("top", anchor: .top) }
                        } menu: { EmptyView() }
                        .id("top")
                        HStack(spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass").foregroundStyle(G.inkSoft)
                                TextField("搜歌曲、歌手", text: $query)
                                    .submitLabel(.search)
                                    .autocorrectionDisabled()
                                    .onSubmit { Task { await doSearch(reset: true) } }
                                if !query.isEmpty {
                                    Button {
                                        query = ""; searched = false; results = []; artists = []
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(G.inkFaint)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 18).frame(height: 48)
                            .glassCapsule()
                            Button {
                                Task { await doSearch(reset: true) }
                            } label: {
                                Text("搜索").font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(G.ink)
                                    .frame(width: 64, height: 48)
                                    .glassCapsule()
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.top, 6)
                        // 来源分段胶囊
                        HStack(spacing: 0) {
                            ForEach(Array([("网易云", "netease"), ("QQ音乐", "qq"), ("酷我", "kuwo")].enumerated()),
                                    id: \.offset) { _, pair in
                                let label = pair.0
                                let value = pair.1
                                Button {
                                    source = value
                                } label: {
                                    Text(label)
                                        .font(.system(size: 14, weight: source == value ? .semibold : .regular))
                                        .foregroundStyle(G.ink)
                                        .frame(maxWidth: .infinity).frame(height: 38)
                                        .background {
                                            if source == value {
                                                Capsule(style: .continuous)
                                                    .fill(Color.primary.opacity(0.08))
                                            }
                                        }
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(4)
                        .glassCapsule()
                        .padding(.top, 12)
                        .onChange(of: source) { _ in
                            Task { await loadHome() }
                            if searched { Task { await doSearch(reset: true) } }
                        }
                        if searching && results.isEmpty {
                            VStack(spacing: 0) {
                                ForEach(0..<6, id: \.self) { _ in
                                    HStack(spacing: 12) {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(G.cardSoft).frame(width: 52, height: 52)
                                        VStack(alignment: .leading, spacing: 6) {
                                            RoundedRectangle(cornerRadius: 4).fill(G.cardSoft)
                                                .frame(width: 140, height: 14)
                                            RoundedRectangle(cornerRadius: 4).fill(G.cardSoft)
                                                .frame(width: 90, height: 11)
                                        }
                                        Spacer()
                                    }
                                    .padding(.vertical, 8).padding(.horizontal, 12)
                                }
                            }
                            .padding(.top, 18)
                        } else if searched {
                            if !artists.isEmpty {
                                SectionHead(title: "艺人")
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 18) {
                                        ForEach(artists.prefix(8)) { artist in
                                            NavigationLink {
                                                ArtistView(artist: artist, showPlayer: $showPlayer)
                                            } label: {
                                                VStack(spacing: 6) {
                                                    CoverImage(url: artist.cover, size: 64)
                                                        .clipShape(Circle())
                                                    Text(artist.name)
                                                        .font(.system(size: 13))
                                                        .foregroundStyle(G.ink).lineLimit(1)
                                                        .frame(width: 72)
                                                }
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                            SectionHead(title: "搜索结果", count: "\(results.count) 首")
                            if !results.isEmpty {
                                SongCardList(songs: results, showPlayer: $showPlayer,
                                             onLastAppear: {
                                                 if source == "netease" && !searching && results.count >= 20 {
                                                     Task { await doSearch(reset: false) }
                                                 }
                                             })
                            } else if !searching {
                                Text("没找到，换个词试试")
                                    .font(.subheadline).foregroundStyle(G.inkSoft)
                                    .padding(.vertical, 20)
                            }
                            if searching {
                                HStack {
                                    Spacer()
                                    Text("正在加载…").font(.caption).foregroundStyle(G.inkSoft)
                                    Spacer()
                                }
                                .padding(.top, 12)
                            }
                        } else {
                            if !state.searchHistory.isEmpty {
                                HStack {
                                    SectionHead(title: "搜索历史")
                                    Button("清空") { state.searchHistory = []; state.persist() }
                                        .font(.system(size: 13)).foregroundStyle(G.inkFaint)
                                        .padding(.top, 12).padding(.bottom, 10)
                                }
                                FlowChips(items: state.searchHistory) { h in
                                    query = h; Task { await doSearch(reset: true) }
                                }
                            }
                            if !recommend.isEmpty {
                                SectionHead(title: "为你推荐")
                                SongCardList(songs: recommend, showPlayer: $showPlayer)
                            }
                            if !chart.isEmpty {
                                SectionHead(title: chartName.isEmpty ? "排行" : chartName)
                                SongCardList(songs: chart, numbered: true, showPlayer: $showPlayer)
                            }
                        }
                        Color.clear.frame(height: 16)
                    }
                    .padding(.horizontal, 16)
                }
                .background(G.bg)
                .toolbar(.hidden, for: .navigationBar)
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

struct FlowChips: View {
    let items: [String]
    let onTap: (String) -> Void
    var body: some View {
        // 简单横向滚动一排，避免复杂流式布局
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.self) { h in
                    Button { onTap(h) } label: {
                        Text(h).font(.system(size: 13)).foregroundStyle(G.ink)
                            .padding(.horizontal, 13).frame(height: 32)
                            .background(G.cardSoft, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - 我的 / 设置 / 同步

struct MineView: View {
    @EnvironmentObject var state: AppState
    @Binding var showPlayer: Bool
    @State private var showSync = false
    @State private var showLogout = false
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        PageTitleRow(title: "我的") {
                            withAnimation { proxy.scrollTo("top", anchor: .top) }
                        } menu: {
                            NavigationLink {
                                SettingsView()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "gearshape")
                                        .font(.system(size: 15, weight: .medium))
                                    Text("设置").font(.system(size: 14, weight: .medium))
                                }
                                .foregroundStyle(G.ink)
                                .padding(.horizontal, 14).frame(height: 40)
                                .glassCapsule()
                            }
                        }
                        .id("top")
                        HStack(spacing: 14) {
                            CoverImage(url: state.avatar, size: 56)
                                .clipShape(Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(state.isSynced ? state.nickname : "未绑定")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(G.ink)
                                Text(state.isSynced ? "UID \(state.uid)" : "同步公开歌单至 Mof 歌单。")
                                    .font(.system(size: 13)).foregroundStyle(G.inkSoft)
                            }
                            Spacer()
                            if state.isSynced {
                                Button("登出") { showLogout = true }
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(G.ink)
                                    .padding(.horizontal, 16).frame(height: 38)
                                    .glassCapsule()
                                    .buttonStyle(.plain)
                            } else {
                                Button("同步") { showSync = true }
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(G.bg)
                                    .padding(.horizontal, 20).frame(height: 38)
                                    .background(G.ink, in: Capsule())
                                    .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                        .background(G.card)
                        .overlay {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(G.line, lineWidth: 1)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .contentShape(Rectangle())
                        .onTapGesture { showSync = true }
                        .padding(.top, 8)
                        VStack(spacing: 0) {
                            NavigationLink {
                                SongListView(title: "我喜欢的音乐", cover: state.favorites.first?.cover ?? "",
                                             songs: state.favorites, showPlayer: $showPlayer)
                            } label: {
                                menuRow("我喜欢的音乐")
                            }
                            Divider().overlay(G.line).padding(.leading, 16)
                            NavigationLink {
                                SongListView(title: "最近播放", cover: state.recent.first?.cover ?? "",
                                             songs: state.recent, showPlayer: $showPlayer)
                            } label: {
                                menuRow("最近播放")
                            }
                        }
                        .background(G.card)
                        .overlay {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(G.line, lineWidth: 1)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .padding(.top, 16)
                        Color.clear.frame(height: 16)
                    }
                    .padding(.horizontal, 16)
                }
                .background(G.bg)
                .toolbar(.hidden, for: .navigationBar)
                .sheet(isPresented: $showSync) { SyncView().environmentObject(state) }
                .confirmationDialog("登出后只解绑 UID，已同步歌单保留。", isPresented: $showLogout) {
                    Button("登出", role: .destructive) { state.logout() }
                    Button("取消", role: .cancel) {}
                }
            }
        }
    }
    private func menuRow(_ title: String) -> some View {
        HStack {
            Text(title).font(.system(size: 16)).foregroundStyle(G.ink)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(G.inkFaint)
        }
        .padding(.horizontal, 16).frame(height: 54)
        .contentShape(Rectangle())
    }
}

struct SettingsView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @State private var customText = ""
    @State private var statsTick = 0
    var body: some View {
        List {
            Text("设置")
                .font(.system(size: 34, weight: .heavy)).foregroundStyle(G.ink)
                .listRowSeparator(.hidden).listRowBackground(Color.clear)
                .padding(.top, 6)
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
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(G.bg)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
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
                            CoverImage(url: state.avatar, size: 48).clipShape(Circle())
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
            .navigationBarTitleDisplayMode(.inline)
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

// MARK: - 播放页

struct PlayerView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Environment(\.dismiss) var dismiss
    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var scrubbing: Double? = nil
    var body: some View {
        ZStack {
            G.bg.ignoresSafeArea()
            if let song = player.current, !song.cover.isEmpty {
                // 背景只用小图虚化，不拿原图大图虚化（爆内存闪退）
                CoverImage(url: song.cover, size: 160)
                    .scaleEffect(3.2)
                    .blur(radius: 50).opacity(0.4)
                    .ignoresSafeArea()
            }
            VStack(spacing: 18) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(G.ink)
                            .frame(width: 40, height: 40)
                            .glassCapsule()
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    if !player.lyrics.isEmpty {
                        Button { player.showTranslation.toggle() } label: {
                            Text("译")
                                .font(player.showTranslation ? .body.bold() : .body)
                                .foregroundStyle(G.ink)
                                .frame(width: 40, height: 40)
                                .glassCapsule()
                        }
                        .buttonStyle(.plain)
                    }
                }.padding(.horizontal, 20)
                if showLyrics {
                    LyricsView().frame(maxHeight: .infinity)
                        .onTapGesture { showLyrics = false }
                } else if let song = player.current {
                    CoverImage(url: song.cover,
                               size: state.playerStyle == "极简"
                                   ? min(UIScreen.main.bounds.width - 32, 420) : 300)
                        .shadow(color: .black.opacity(0.22), radius: 24, y: 12)
                        .onTapGesture { showLyrics = true }
                    CoverLyrics()
                    Spacer()
                }
                if let song = player.current {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(song.title).font(.title3.bold())
                                .foregroundStyle(G.ink).lineLimit(1)
                            Text(song.artist).foregroundStyle(G.inkSoft).lineLimit(1)
                        }
                        Spacer()
                        Button { state.toggleFavorite(song) } label: {
                            Image(systemName: state.isFavorite(song) ? "heart.fill" : "heart")
                                .font(.title3).foregroundStyle(G.ink)
                        }
                        .buttonStyle(.plain)
                    }.padding(.horizontal, 24)
                }
                VStack(spacing: 4) {
                    let upper = max(player.duration.isFinite ? player.duration : 0, 1)
                    Slider(value: Binding(
                        get: { min(max(scrubbing ?? player.currentTime, 0), upper) },
                        set: { scrubbing = $0 }),
                           in: 0...upper,
                           onEditingChanged: { editing in
                               if !editing, let v = scrubbing { player.seek(to: v); scrubbing = nil }
                           })
                    HStack {
                        Text(timeText(scrubbing ?? player.currentTime))
                        Spacer()
                        if player.loading { Text("加载中").foregroundStyle(G.inkSoft) }
                        Spacer()
                        Text(timeText(player.duration))
                    }.font(.caption).foregroundStyle(G.inkSoft)
                }.padding(.horizontal, 24)
                HStack(spacing: 36) {
                    Button { player.cycleMode() } label: {
                        Image(systemName: modeIcon).font(.title3).foregroundStyle(G.ink)
                    }
                    Button { player.previous() } label: {
                        Image(systemName: "backward.fill").font(.title).foregroundStyle(G.ink)
                    }
                    Button { player.toggle() } label: {
                        Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 68)).foregroundStyle(G.ink)
                    }
                    Button { player.next() } label: {
                        Image(systemName: "forward.fill").font(.title).foregroundStyle(G.ink)
                    }
                    Button { showQueue = true } label: {
                        Image(systemName: "list.bullet").font(.title3).foregroundStyle(G.ink)
                    }
                }
                .buttonStyle(.plain)
                Text(player.mode.rawValue).font(.caption)
                    .foregroundStyle(G.inkSoft).padding(.bottom, 12)
            }.padding(.top, 12)
        }
        .sheet(isPresented: $showQueue) {
            NavigationStack {
                ScrollView {
                    SongCardList(songs: player.queue, showPlayer: .constant(false),
                                 onTapIndex: { i in player.jump(to: i); showQueue = false })
                        .padding(.horizontal, 16).padding(.top, 12)
                }
                .background(G.bg)
                .navigationTitle("播放列表").navigationBarTitleDisplayMode(.inline)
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
        let v = s.isFinite ? max(0, Int(s)) : 0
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
                Text(player.lyrics[idx].text).font(.headline)
                    .foregroundStyle(G.ink).lineLimit(2)
                    .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                if idx + 1 < player.lyrics.count {
                    Text(player.lyrics[idx + 1].text).font(.subheadline)
                        .foregroundStyle(G.inkSoft).lineLimit(1)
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
            VStack { Spacer(); Text("暂无歌词").foregroundStyle(G.inkSoft); Spacer() }
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: state.lyricLeft ? .leading : .center, spacing: 18) {
                        ForEach(player.lyrics) { line in
                            let active = line.id == currentLineId
                            VStack(alignment: state.lyricLeft ? .leading : .center, spacing: 4) {
                                Text(line.text)
                                    .font(active ? .title3.bold() : .body)
                                    .foregroundStyle(active ? G.ink : G.inkSoft)
                                    .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                                if player.showTranslation && !line.translation.isEmpty {
                                    Text(line.translation).font(.caption)
                                        .foregroundStyle(G.inkSoft)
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
    private var currentLineId: Int? {
        player.lyrics.last { $0.time <= player.currentTime }?.id
    }
}

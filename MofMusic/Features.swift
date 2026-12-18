import SwiftUI
import UIKit
import AppIntents

// MARK: - 艺人页（照网页最新版）
//
// 大图头：头像铺上半屏渐变，名字下移、播放按钮紧跟名字下，
// 名字下方不写“艺人”小字；“专辑”横排 + 右上角四方块展开；
// “全部歌曲”后面写 N 首，全部拿全、热门在前。
// 加载时先摆已知头像名字 + 骨架行，不摆空框。

struct ArtistPageView: View {
    let artist: ArtistInfo
    @Binding var showPlayer: Bool
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @State private var songs: [Song]
    @State private var albums: [AlbumInfo] = []
    @State private var cover: String
    @State private var loaded: Bool

    init(artist: ArtistInfo, showPlayer: Binding<Bool>) {
        self.artist = artist
        self._showPlayer = showPlayer
        let cached = PlaylistCache.memory("artist-\(artist.id)") // 同上，磁盘走load()后台
        self._songs = State(initialValue: cached?.songs ?? [])
        self._cover = State(initialValue: artist.cover.isEmpty ? (cached?.cover ?? "") : artist.cover)
        self._loaded = State(initialValue: cached != nil)
    }

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // 头图：封面铺满宽、高约半屏，下半段渐变压暗，
                    // 名字和播放按钮压在下半段（照网页：名字下移）
                    ZStack(alignment: .bottomLeading) {
                        CoverImage(url: cover, size: geo.size.width,
                                   cornerRadius: 0, onDark: true)
                            .frame(width: geo.size.width,
                                   height: landscape ? geo.size.height * 0.72
                                                     : geo.size.width * 1.02)
                            .clipped()
                        LinearGradient(
                            stops: [.init(color: .clear, location: 0.42),
                                    .init(color: .black.opacity(0.55), location: 0.82),
                                    .init(color: G.bg.opacity(0.96), location: 1)],
                            startPoint: .top, endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 12) {
                            Text(artist.name)
                                .font(.system(size: 34, weight: .heavy))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.45), radius: 6, y: 2)
                                .lineLimit(2)
                            Button {
                                player.play(songs: songs, startAt: 0)
                                showPlayer = true
                            } label: {
                                HStack(spacing: 5) {
                                    PlayPauseIcon(isPlaying: false, size: 16)
                                    Text("播放全部")
                                }
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(G.bg)
                            }
                            .tint(G.ink)
                            .systemGlassButton(prominent: true)
                            .disabled(songs.isEmpty)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 18)
                    }
                    .frame(width: geo.size.width,
                           height: landscape ? geo.size.height * 0.72
                                             : geo.size.width * 1.02)

                    if !albums.isEmpty {
                        HStack(alignment: .center) {
                            Text("专辑")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(G.ink)
                            Spacer()
                            NavigationLink {
                                AlbumGridView(artistName: artist.name,
                                              albums: albums, showPlayer: $showPlayer)
                            } label: {
                                // 四方块展开按钮：小一点、颜色浅一点，
                                // 距右 = 距顶（照网页）
                                Image(systemName: "square.grid.2x2")
                                    .font(.system(size: 14, weight: .regular))
                                    .foregroundStyle(G.inkFaint)
                                    .frame(width: 32, height: 32)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("展开专辑")
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 14).padding(.bottom, 10)
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 14) {
                                ForEach(Array(albums.prefix(20).enumerated()), id: \.offset) { _, album in
                                    NavigationLink {
                                        AlbumDetailView(album: album, showPlayer: $showPlayer)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 6) {
                                            CoverImage(url: album.cover, size: 96,
                                                       cornerRadius: 14)
                                            Text(album.name)
                                                .font(.system(size: 13, weight: .medium))
                                                .foregroundStyle(G.ink)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                                .frame(width: 96, height: 34, alignment: .topLeading)
                                            if !album.yearText.isEmpty {
                                                Text(album.yearText)
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(G.inkFaint)
                                            }
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("全部歌曲")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(G.ink)
                        if !songs.isEmpty {
                            Text("\(songs.count) 首")
                                .font(.system(size: 13))
                                .foregroundStyle(G.inkFaint)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16).padding(.bottom, 10)

                    Group {
                        if !songs.isEmpty {
                            SongCardList(songs: songs, showPlayer: $showPlayer)
                        } else if !loaded {
                            // 加载中：骨架行，不摆空框
                            VStack(spacing: 0) {
                                ForEach(0..<6, id: \.self) { i in
                                    HStack(spacing: 12) {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(G.cardSoft).frame(width: 52, height: 52)
                                        VStack(alignment: .leading, spacing: 8) {
                                            RoundedRectangle(cornerRadius: 4).fill(G.cardSoft)
                                                .frame(width: 150, height: 14)
                                            RoundedRectangle(cornerRadius: 4).fill(G.cardSoft)
                                                .frame(width: 90, height: 12)
                                        }
                                        Spacer()
                                    }
                                    .padding(.vertical, 8).padding(.horizontal, 12)
                                    if i < 5 { Divider().overlay(G.line).padding(.leading, 76) }
                                }
                            }
                            .padding(.vertical, 6).padding(.horizontal, 4)
                        } else {
                            Button("重新加载") { loaded = false; Task { await load() } }
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(G.ink)
                                .systemGlassButton()
                                .frame(maxWidth: .infinity)
                                .padding(.top, 24)
                        }
                    }
                    .padding(.horizontal, 16)
                    Color.clear.frame(height: 56)
                }
            }
            .background(G.bg)
            .ignoresSafeArea(edges: .top)
        }
        .iosGlassBack()
        .task { await load() }
        .task(id: "artist-prefetch-\(songs.count)-\(songs.first?.key ?? "")") {
            await API.prefetchPlayURLs(Array(songs.prefix(12)))
        }
    }

    private func load() async {
        let key = "artist-\(artist.id)"
        if albums.isEmpty,
           let data = UserDefaults.standard.data(forKey: "artist-albums-\(artist.id)"),
           let cachedAlbums = try? JSONDecoder().decode([AlbumInfo].self, from: data) {
            albums = cachedAlbums
        }
        if songs.isEmpty, let cached = await PlaylistCache.load(key) {
            songs = cached.songs
            if cover.isEmpty { cover = cached.cover }
            loaded = true
        }
        let fresh = await API.artistDetail(id: artist.id)
        if !fresh.songs.isEmpty {
            if fresh.songs != songs { songs = fresh.songs }
            if cover.isEmpty { cover = fresh.cover }
            PlaylistCache.save(key: key, name: fresh.name.isEmpty ? artist.name : fresh.name,
                               cover: fresh.cover.isEmpty ? cover : fresh.cover,
                               songs: fresh.songs)
        }
        if !fresh.albums.isEmpty {
            albums = fresh.albums
            if let data = try? JSONEncoder().encode(fresh.albums) {
                UserDefaults.standard.set(data, forKey: "artist-albums-\(artist.id)")
            }
        }
        loaded = true
    }
}

/// 专辑展示页：两列大封面，横屏四列，名字预留两行高、封面顶对齐，
/// 最新发布在最前（接口已排好）
struct AlbumGridView: View {
    let artistName: String
    let albums: [AlbumInfo]
    @Binding var showPlayer: Bool
    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let cols = landscape ? 4 : 2
            let gap: CGFloat = 16
            let cell = (geo.size.width - 32 - gap * CGFloat(cols - 1)) / CGFloat(cols)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("专辑")
                        .font(.system(size: 34, weight: .heavy))
                        .foregroundStyle(G.ink)
                        .padding(.top, 14).padding(.bottom, 4)
                    Text(artistName)
                        .font(.system(size: 14)).foregroundStyle(G.inkSoft)
                        .padding(.bottom, 16)
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: gap),
                                             count: cols),
                              alignment: .leading, spacing: 20) {
                        ForEach(Array(albums.enumerated()), id: \.offset) { _, album in
                            NavigationLink {
                                AlbumDetailView(album: album, showPlayer: $showPlayer)
                            } label: {
                                VStack(alignment: .leading, spacing: 7) {
                                    CoverImage(url: album.cover, size: cell,
                                               cornerRadius: cell * 0.09)
                                    Text(album.name)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(G.ink)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                        .frame(width: cell, height: 38, alignment: .topLeading)
                                    Text(album.yearText.isEmpty
                                         ? "\(album.count) 首"
                                         : "\(album.yearText) · \(album.count) 首")
                                        .font(.system(size: 12))
                                        .foregroundStyle(G.inkFaint)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Color.clear.frame(height: 56)
                }
                .padding(.horizontal, 16)
            }
            .background(G.bg)
        }
        .iosGlassBack()
    }
}

/// 专辑详情：类似艺人页，封面在上，每首歌前不加封面（都一样），
/// 粗体数字 1. 2. 3. 标序，点歌队列整张换成该专辑
struct AlbumDetailView: View {
    let album: AlbumInfo
    @Binding var showPlayer: Bool
    @EnvironmentObject var player: Player
    @State private var songs: [Song] = []
    @State private var artistName = ""
    @State private var loaded = false

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack(alignment: .bottomLeading) {
                        CoverImage(url: album.cover, size: geo.size.width,
                                   cornerRadius: 0, onDark: true)
                            .frame(width: geo.size.width,
                                   height: landscape ? geo.size.height * 0.72
                                                     : geo.size.width * 1.02)
                            .clipped()
                        LinearGradient(
                            stops: [.init(color: .clear, location: 0.42),
                                    .init(color: .black.opacity(0.55), location: 0.82),
                                    .init(color: G.bg.opacity(0.96), location: 1)],
                            startPoint: .top, endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(album.name)
                                .font(.system(size: 30, weight: .heavy))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.45), radius: 6, y: 2)
                                .lineLimit(2)
                            Text([artistName, album.yearText,
                                  songs.isEmpty ? "" : "\(songs.count) 首"]
                                    .filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.system(size: 14))
                                .foregroundStyle(.white.opacity(0.85))
                                .shadow(color: .black.opacity(0.4), radius: 4, y: 1)
                            Button {
                                player.play(songs: songs, startAt: 0)
                                showPlayer = true
                            } label: {
                                HStack(spacing: 5) {
                                    PlayPauseIcon(isPlaying: false, size: 16)
                                    Text("播放全部")
                                }
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(G.bg)
                            }
                            .tint(G.ink)
                            .systemGlassButton(prominent: true)
                            .disabled(songs.isEmpty)
                            .padding(.top, 4)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 18)
                    }
                    .frame(width: geo.size.width,
                           height: landscape ? geo.size.height * 0.72
                                             : geo.size.width * 1.02)

                    Group {
                        if !songs.isEmpty {
                            // 粗体数字标序、无每首封面；点歌整张专辑进队列
                            LazyVStack(spacing: 0) {
                                ForEach(Array(songs.enumerated()), id: \.offset) { i, song in
                                    HStack(spacing: 12) {
                                        Text("\(i + 1).")
                                            .font(.system(size: 15, weight: .heavy))
                                            .foregroundStyle(G.ink)
                                            .frame(width: 30, alignment: .leading)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(song.title)
                                                .font(.system(size: 15, weight: .medium))
                                                .foregroundStyle(
                                                    player.current?.key == song.key ? G.blue : G.ink)
                                                .lineLimit(1)
                                            Text(song.artist)
                                                .font(.system(size: 13))
                                                .foregroundStyle(G.inkSoft).lineLimit(1)
                                        }
                                        Spacer()
                                        Text(song.durationText)
                                            .font(.system(size: 13))
                                            .foregroundStyle(G.inkFaint)
                                    }
                                    .padding(.vertical, 10).padding(.horizontal, 12)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        player.play(songs: songs, startAt: i)
                                        showPlayer = true
                                    }
                                    if i < songs.count - 1 {
                                        Divider().overlay(G.line).padding(.leading, 54)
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
                        } else if !loaded {
                            VStack(spacing: 0) {
                                ForEach(0..<6, id: \.self) { i in
                                    HStack(spacing: 12) {
                                        RoundedRectangle(cornerRadius: 4).fill(G.cardSoft)
                                            .frame(width: 22, height: 14)
                                        VStack(alignment: .leading, spacing: 8) {
                                            RoundedRectangle(cornerRadius: 4).fill(G.cardSoft)
                                                .frame(width: 150, height: 14)
                                            RoundedRectangle(cornerRadius: 4).fill(G.cardSoft)
                                                .frame(width: 90, height: 12)
                                        }
                                        Spacer()
                                    }
                                    .padding(.vertical, 10).padding(.horizontal, 12)
                                    if i < 5 { Divider().overlay(G.line).padding(.leading, 54) }
                                }
                            }
                            .padding(.vertical, 6).padding(.horizontal, 4)
                        } else {
                            Button("重新加载") { loaded = false; Task { await load() } }
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(G.ink)
                                .systemGlassButton()
                                .frame(maxWidth: .infinity)
                                .padding(.top, 24)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    Color.clear.frame(height: 56)
                }
            }
            .background(G.bg)
            .ignoresSafeArea(edges: .top)
        }
        .iosGlassBack()
        .task { await load() }
    }

    private func load() async {
        let key = "album-\(album.id)"
        if songs.isEmpty, let cached = await PlaylistCache.load(key) {
            songs = cached.songs
            loaded = true
        }
        let fresh = await API.albumSongs(id: album.id)
        if !fresh.songs.isEmpty {
            songs = fresh.songs
            PlaylistCache.save(key: key, name: fresh.name, cover: fresh.cover,
                               songs: fresh.songs)
        }
        if !fresh.artist.isEmpty { artistName = fresh.artist }
        loaded = true
        await API.prefetchPlayURLs(Array(songs.prefix(12)))
    }
}

// MARK: - 主页样式「瀑布」（照网页）
//
// 整屏黑底封面墙，4 列（横屏也 4 列只是放大），正视近大远小
// 3D 倾斜，一框一封面一首歌。只能上下滑，手指上推封面往上、
// 不反向；滑动第 1 列先动、2/3/4 依次跟随（间隔 40ms，读历史
// 位置），停止也依次停；每列错位 0.10 格；每张封面内周围轻微
// 白色遮罩；封面走本地缓存不闪不乱跳；点封面立刻播放并打开
// 播放页、停在封面页。

struct WaterfallView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Binding var showPlayer: Bool
    let songs: [Song]
    @State private var offset: CGFloat = 0          // 当前滚动量（上推为正）
    @State private var dragStart: CGFloat = 0
    @State private var history: [(Date, CGFloat)] = []
    @State private var velocity: CGFloat = 0
    @State private var inertiaTask: Task<Void, Never>?
    @State private var lastPrefetchRow = 0

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let h = max(geo.size.height, 1)
            let cell = max(w / 4, 1)
            // 尺寸为 0 时 h/cell 是无穷大，Int() 直接崩，先钳住。
            // 屏幕外上下各多备 10 行：倾斜后下方不留空，
            // 往下滑新行直接在，不等现画。
            let rows = min(max(Int(ceil(h / cell)) + 10, 1), 48)
            ZStack {
                Color.black.ignoresSafeArea()
                if songs.isEmpty {
                    Text(state.isSynced ? "暂无封面" : "同步歌单后，这里会出现封面")
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.7))
                } else {
                    // 墙上下各多出 22% 屏高，倾斜后上下都不露边
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { _ in
                        HStack(alignment: .top, spacing: 0) {
                            ForEach(0..<4, id: \.self) { col in
                                column(col, cell: cell, rows: rows, height: h)
                                    .frame(width: cell)
                            }
                        }
                    }
                    .frame(width: w, height: h + h * 0.44)
                    .offset(y: -h * 0.22)
                    .rotation3DEffect(.degrees(12), axis: (x: 1, y: 0, z: 0),
                                      perspective: 0.55)
                    .scaleEffect(x: 1.07, y: 1.03)
                    .clipped()
                }
            }
            .frame(width: w, height: h)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { v in
                        inertiaTask?.cancel()
                        // 手指上推封面往上，不反向
                        offset = dragStart - v.translation.height
                        record(offset)
                    }
                    .onEnded { v in
                        dragStart = offset
                        // DragGesture.Value 没有公开 velocity（旧 SDK 编不过），
                        // 用拖动历史算松手速度，单位和原来一样：每帧位移
                        let now = Date()
                        if let (t0, y0) = history.last(where: {
                            now.timeIntervalSince($0.0) >= 0.05
                        }) {
                            velocity = (offset - y0)
                                / CGFloat(now.timeIntervalSince(t0)) / 60
                        } else {
                            velocity = 0
                        }
                        startInertia()
                    }
            )
            .onAppear {
                record(offset)
                // 墙上封面提前进缓存，滑到哪图都在：
                // 先备前 160 首（约 40 行），滑着再往前备。
                Task { await API.prefetchPlayURLs(Array(songs.prefix(12))) }
                prefetchCovers(start: 0, count: 160, cell: cell)
            }
            // 单参数 onChange：两参数版是 iOS 17 API，部署目标 16 编不过
            .onChange(of: offset) { newValue in
                // 每滑过 4 行，提前备后面 160 首封面
                let row = Int(newValue / cell)
                if abs(row - lastPrefetchRow) >= 4 {
                    lastPrefetchRow = row
                    prefetchCovers(start: max(row, 0) * 4,
                                   count: 160, cell: cell)
                }
            }
        }
        .ignoresSafeArea()
    }

    private func record(_ value: CGFloat) {
        history.append((Date(), value))
        if history.count > 40 { history.removeFirst(history.count - 40) }
    }

    /// 提前把后面封面下好进内存+磁盘，和 CoverImage 同一条路：
    /// 本地有就解码进内存，没有才下并存磁盘。6 路并行，不抢滑动。
    private func prefetchCovers(start: Int, count: Int, cell: CGFloat) {
        guard !songs.isEmpty else { return }
        let n = songs.count
        let list = (0..<count).map { songs[(start + $0) % n] }
        let maxPixel = min(max(cell * 3, 600), 900)
        let disk = AppState.shared.coverCache
        Task.detached(priority: .utility) {
            await withTaskGroup(of: Void.self) { group in
                var running = 0
                for song in list {
                    if running >= 6 {
                        await group.next()
                        running -= 1
                    }
                    running += 1
                    group.addTask {
                        let raw = song.cover
                        guard !raw.isEmpty,
                              let url = API.webURL(
                                CoverMemory.largeURL(raw,
                                                     pixels: maxPixel))
                        else { return }
                        let key = CoverMemory.normalize(raw)
                        if CoverMemory.cache.object(
                            forKey: key as NSString) != nil { return }
                        let diskKey = "cover:" + key
                        var data = disk.data(for: diskKey)
                        if data == nil {
                            var req = URLRequest(url: url)
                            req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
                            data = try? await URLSession.shared.data(for: req).0
                            if let data,
                               let img = downsampledImage(data: data,
                                                          maxPixel: 1200),
                               let jpg = img.jpegData(compressionQuality: 0.9) {
                                disk.store(data: jpg, for: diskKey)
                            }
                        }
                        guard let data,
                              let decoded = downsampledImage(
                                data: data, maxPixel: maxPixel)
                        else { return }
                        let cost = Int(decoded.size.width
                                       * decoded.size.height * 4)
                        CoverMemory.cache.setObject(
                            decoded, forKey: key as NSString, cost: cost)
                    }
                }
            }
        }
    }

    /// 第 col 列读 40ms*col 之前的位置：第 1 列先动，2/3/4 依次跟，
    /// 停也依次停（读历史位置，不是调跟随系数）。间隔从 80ms
    /// 缩到 40ms 跟得更紧；两采样之间插值，60fps 下不顿不乱。
    private func columnOffset(_ col: Int) -> CGFloat {
        if col == 0 { return offset }
        let target = Date().addingTimeInterval(-0.04 * Double(col))
        guard let first = history.first else { return offset }
        if target <= first.0 { return first.1 }
        for i in 1..<history.count {
            let (t1, v1) = history[i]
            if t1 >= target {
                let (t0, v0) = history[i - 1]
                let span = t1.timeIntervalSince(t0)
                guard span > 0 else { return v1 }
                let f = CGFloat(target.timeIntervalSince(t0) / span)
                return v0 + (v1 - v0) * f
            }
        }
        return history.last?.1 ?? offset
    }

    private func startInertia() {
        inertiaTask?.cancel()
        inertiaTask = Task { @MainActor in
            while !Task.isCancelled, abs(velocity) > 0.15 {
                offset += velocity
                dragStart = offset
                record(offset)
                velocity *= 0.94
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
        }
    }

    @ViewBuilder
    private func column(_ col: Int, cell: CGFloat, rows: Int, height: CGFloat) -> some View {
        let colOff = columnOffset(col)
        // 每列错位 0.10 格；一框一歌，框带着歌走，滑出回收换歌
        let base = colOff / cell + CGFloat(col) * 0.10
        let firstRow = Int(floor(base)) - 1
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { r in
                let row = firstRow + r
                let idx = songIndex(col: col, row: row)
                let song = songs[idx]
                ZStack {
                    CoverImage(url: song.cover, size: cell - 8,
                               cornerRadius: (cell - 8) * 0.18, onDark: true)
                    // 封面内周围轻微白色遮罩：中心透明、边缘白 0.28
                    RadialGradient(
                        stops: [.init(color: .clear, location: 0.58),
                                .init(color: .white.opacity(0.28), location: 1)],
                        center: .center, startRadius: 0, endRadius: cell * 0.72)
                        .frame(width: cell - 8, height: cell - 8)
                        .clipShape(RoundedRectangle(cornerRadius: (cell - 8) * 0.18,
                                                    style: .continuous))
                        .allowsHitTesting(false)
                }
                .frame(width: cell, height: cell)
                .contentShape(Rectangle())
                .onTapGesture {
                    // 点封面立刻播放，队列换成墙上这份，停在封面页
                    player.play(songs: songs, startAt: idx)
                    showPlayer = true
                }
            }
        }
        .offset(y: -(base - CGFloat(firstRow)) * cell)
        .frame(height: height + height * 0.44, alignment: .top)
        .clipped()
    }

    private func songIndex(col: Int, row: Int) -> Int {
        let n = songs.count
        let raw = row * 4 + col
        return ((raw % n) + n) % n
    }
}

// MARK: - 横屏「空间」（照网页）
//
// 纯色背景，中间只一句当前歌词（前奏/没歌词显示歌名），整句
// 实心 900 粗体、不逐字、后面无遮罩。浅色苹果白 #F5F5F7 字
// 苹果黑 #1D1D1F，深色反转。单击暂停/播放（不出现图标），
// 纯色时左右滑切歌；双击浮现 60 张封面 360° 围绕歌词、
// 乱序散布有纵深、封面避让歌词；滑动封面跟手指走、歌词倾斜；
// 双指缩放歌词封面一起等比；点封面切到那首；再双击退。
// 不自动归位、没有体感。

struct SpacePlayerView: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    @Environment(\.colorScheme) private var scheme
    var onQueue: () -> Void = {}
    var onClose: () -> Void = {}

    @State private var coversShown = false
    @State private var angle: Double = 0        // 封面球转角
    @State private var tiltX: Double = 0
    @State private var tiltY: Double = 0
    @State private var zoom: CGFloat = 1
    @State private var zoomStart: CGFloat = 1
    @State private var order: [Int] = []
    @State private var lastTapAt = Date.distantPast
    @State private var singleTapTask: Task<Void, Never>?
    @State private var inertiaTask: Task<Void, Never>?
    @State private var angleStart: Double = 0
    @State private var dragging = false

    private var dark: Bool { scheme == .dark }
    private var bg: Color {
        dark ? Color(red: 0.11, green: 0.11, blue: 0.12)      // #1D1D1F
             : Color(red: 0.96, green: 0.96, blue: 0.97)      // #F5F5F7
    }
    private var ink: Color {
        dark ? Color(red: 0.96, green: 0.96, blue: 0.97)
             : Color(red: 0.11, green: 0.11, blue: 0.12)
    }
    private var currentText: String {
        if let line = player.lyrics.last(where: { $0.time <= clock.time }) {
            return line.text
        }
        return player.current?.title ?? ""
    }
    private func fontSize(_ text: String) -> CGFloat {
        let n = text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1) }
        if n <= 9 { return 62 }
        if n <= 14 { return 52 }
        if n <= 20 { return 42 }
        return 34
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                bg.ignoresSafeArea()
                if coversShown {
                    coverSphere(geo)
                }
                // 中间一句歌词，歌词后面始终无封面（封面避让）
                Text(currentText)
                    .font(.system(size: fontSize(currentText), weight: .black))
                    .foregroundStyle(ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .frame(maxWidth: geo.size.width * 0.72)
                    .scaleEffect((coversShown ? 0.94 : 1) * zoom)
                    .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0),
                                      perspective: 0.6)
                    .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0),
                                      perspective: 0.6)
                    .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onTapGesture { handleTap() }
            .gesture(
                DragGesture(minimumDistance: 18)
                    .onChanged { v in
                        guard coversShown else { return }
                        inertiaTask?.cancel()
                        if !dragging { dragging = true; angleStart = angle }
                        // 滑动方向反向、封面跟手指走，歌词倾斜一起
                        angle = angleStart - (Double(v.translation.width) * 0.22
                                  + Double(v.translation.height) * 0.13)
                        tiltY = min(max(-Double(v.translation.width) / 9, -38), 38)
                        tiltX = min(max(Double(v.translation.height) / 11, -28), 28)
                    }
                    .onEnded { v in
                        dragging = false
                        let dx = v.translation.width
                        let dy = v.translation.height
                        if !coversShown {
                            if abs(dx) >= 46, abs(dx) > abs(dy) {
                                if dx < 0 { player.next() } else { player.previous(force: true) }
                            } else if dy >= 70 { onClose() }
                            else if dy <= -70 { onQueue() }
                        } else {
                            // 松手惯性，慢慢停；倾斜回正
                            // 没有公开 velocity，用预测终点差近似松手速度
                            var vel = -Double(v.predictedEndTranslation.width
                                              - v.translation.width) * 0.02
                            inertiaTask?.cancel()
                            inertiaTask = Task { @MainActor in
                                while !Task.isCancelled, abs(vel) > 0.02 {
                                    angle += vel
                                    vel *= 0.94
                                    try? await Task.sleep(nanoseconds: 16_000_000)
                                }
                            }
                            withAnimation(.easeOut(duration: 0.5)) {
                                tiltX = 0; tiltY = 0
                            }
                        }
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        // 双指缩放：歌词和封面一起等比，距离关系绑定
                        zoom = min(max(zoomStart * value, 0.72), 1.4)
                    }
                    .onEnded { _ in zoomStart = zoom }
            )
        }
        .ignoresSafeArea()
    }

    private func handleTap() {
        let now = Date()
        if now.timeIntervalSince(lastTapAt) < 0.32 {
            // 双击进、再双击退，不自动归位
            singleTapTask?.cancel()
            lastTapAt = .distantPast
            if !coversShown { reshuffle() }
            withAnimation(.easeInOut(duration: 0.45)) { coversShown.toggle() }
            return
        }
        lastTapAt = now
        singleTapTask?.cancel()
        singleTapTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            player.toggle()   // 单击暂停/播放，不出现图标
        }
    }

    private func reshuffle() {
        // 每次进入重新洗牌；队列不够循环补满 60
        let n = max(player.queue.count, 1)
        order = (0..<60).map { $0 % n }.shuffled()
        angle = 0
    }

    @ViewBuilder
    private func coverSphere(_ geo: GeometryProxy) -> some View {
        let cx = geo.size.width / 2
        let cy = geo.size.height / 2
        // 歌词占的范围：封面避让，压到字的淡出推开
        let lyricHalfW = geo.size.width * 0.36
        let lyricHalfH: CGFloat = 90
        ZStack {
            ForEach(0..<60, id: \.self) { i in
                let idx = order.indices.contains(i) ? order[i] : i % max(player.queue.count, 1)
                if player.queue.indices.contains(idx) {
                    let song = player.queue[idx]
                    // 12 列 × 5 行打散抖动，乱序散布不一行一行
                    let col = i % 12
                    let row = i / 12
                    let jitterA = Double((i * 37) % 19) - 9
                    let baseAngle = Double(col) * 30 + jitterA
                    let a = (baseAngle + angle) * .pi / 180
                    let radius: CGFloat = 560 * zoom
                    let x = cx + CGFloat(sin(a)) * radius * 0.92
                    let yBase = cy + CGFloat(row - 2) * 128 * zoom
                        + CGFloat((i * 53) % 53 - 26)
                    let depth = cos(a)               // 1 前、-1 后
                    let scale = (0.55 + 0.45 * CGFloat((depth + 1) / 2)) * zoom
                    let inLyric = abs(x - cx) < lyricHalfW + 56
                        && abs(yBase - cy) < lyricHalfH + 56 && depth > 0.2
                    CoverImage(url: song.cover, size: 112, cornerRadius: 14, onDark: true)
                        .scaleEffect(scale)
                        .opacity(inLyric ? 0 : (depth < -0.55 ? 0.25 : 1))
                        .position(x: x, y: yBase)
                        .zIndex(depth)
                        .onTapGesture {
                            if !inLyric, depth > -0.2 {
                                player.jump(to: idx)
                            }
                        }
                }
            }
        }
        .frame(width: geo.size.width, height: geo.size.height)
        .clipped()
    }
}

// MARK: - 横屏「蒙太奇」（照网页）
//
// 纯色背景从专辑取色（取不到回退红底黑字），字色按亮度黑/白。
// 歌词按词语拆逐词蹦出、大小错落位置散开、重点短词放大；
// 有逐字时间按词组首字时间蹦，没有把一句时间分给每个词；
// 前奏/没歌词显示歌名；整句永远在屏幕内；镜头小幅游走。
// 单击暂停/播放，左右滑切歌，下滑收起，上滑播放列表。

/// 蒙太奇满宽散排：词横着排、满宽换行、整块垂直居中，
/// 每行按句对齐左/右/居中（照网页 .red-line flex wrap）。
/// 之前一词一行的竖列挤在屏幕中间，就是缺了这个。
struct MontageFlowLayout: Layout {
    enum Align { case leading, trailing, center }
    var align: Align
    var spacingX: CGFloat
    var spacingY: CGFloat

    private func rows(subviews: Subviews, maxWidth: CGFloat)
        -> [[(Int, CGSize)]] {
        var rows: [[(Int, CGSize)]] = [[]]
        var rowW: CGFloat = 0
        for (i, v) in subviews.enumerated() {
            let size = v.sizeThatFits(.unspecified)
            let add = (rows[rows.count - 1].isEmpty ? 0 : spacingX) + size.width
            if !rows[rows.count - 1].isEmpty && rowW + add > maxWidth {
                rows.append([(i, size)])
                rowW = size.width
            } else {
                rows[rows.count - 1].append((i, size))
                rowW += add
            }
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews,
                      cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? 0
        let rows = rows(subviews: subviews, maxWidth: maxW)
        let h = rows.reduce(CGFloat(0)) { sum, row in
            sum + (row.map(\.1.height).max() ?? 0)
        } + spacingY * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: maxW,
                      height: proposal.height ?? h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout ()) {
        let rows = rows(subviews: subviews, maxWidth: bounds.width)
        let totalH = rows.reduce(CGFloat(0)) { sum, row in
            sum + (row.map(\.1.height).max() ?? 0)
        } + spacingY * CGFloat(max(rows.count - 1, 0))
        var y = bounds.minY + max((bounds.height - totalH) / 2, 0)
        for row in rows {
            let rowH = row.map(\.1.height).max() ?? 0
            let rowW = row.reduce(CGFloat(0)) { $0 + $1.1.width }
                + spacingX * CGFloat(max(row.count - 1, 0))
            var x: CGFloat
            switch align {
            case .leading: x = bounds.minX
            case .trailing: x = bounds.maxX - rowW
            case .center: x = bounds.minX + (bounds.width - rowW) / 2
            }
            for (i, size) in row {
                subviews[i].place(
                    at: CGPoint(x: x, y: y + (rowH - size.height) / 2),
                    proposal: ProposedViewSize(size))
                x += size.width + spacingX
            }
            y += rowH + spacingY
        }
    }
}

struct MontagePlayerView: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    var onQueue: () -> Void = {}
    var onClose: () -> Void = {}
    @State private var bgColor = Color(red: 0.91, green: 0, blue: 0.05)  // #E8000D
    @State private var darkText = true

    private var currentLine: LyricLine? {
        player.lyrics.last { $0.time <= clock.time }
    }
    private var lineEnd: Double {
        guard let line = currentLine,
              let i = player.lyrics.firstIndex(where: { $0.seq == line.seq }),
              i + 1 < player.lyrics.count else {
            return (currentLine?.time ?? 0) + 4
        }
        return player.lyrics[i + 1].time
    }

    /// 按词语拆：英文按单词，中文两三字一蹦（常见词尾粘连）
    static func splitWords(_ text: String) -> [String] {
        var words: [String] = []
        var buf = ""
        func flush() { if !buf.isEmpty { words.append(buf); buf = "" } }
        for ch in text {
            if ch == " " { flush(); continue }
            if ch.isASCII {
                buf.append(ch)
            } else {
                if buf.last?.isASCII == true { flush() }
                buf.append(ch)
                // 两三字一词：攒到 3 字，或 2 字且下一字是新词头时断
                if buf.count >= 3 { flush() }
            }
        }
        flush()
        // 把单字粘到前一个词尾（了/的/能/你 这类不单独蹦太碎）
        var merged: [String] = []
        for w in words {
            if w.count == 1, let last = merged.last, last.count < 4,
               !"我你他她它".contains(w) {
                merged[merged.count - 1] = last + w
            } else {
                merged.append(w)
            }
        }
        return merged.isEmpty ? [text] : merged
    }

    var body: some View {
        GeometryReader { geo in
            let line = currentLine
            let text = line?.text ?? player.current?.title ?? ""
            let words = Self.splitWords(text)
            let start = line?.time ?? 0
            let span = min(max(lineEnd - start, 0.8), 9)
            ZStack(alignment: .bottomLeading) {
                bgColor.ignoresSafeArea()
                // 网页同款极轻明暗：中间微亮、边缘微暗
                RadialGradient(
                    colors: [.white.opacity(0.10), .clear,
                             .black.opacity(0.10)],
                    center: UnitPoint(x: 0.5, y: 0.42),
                    startRadius: 0,
                    endRadius: max(geo.size.width, geo.size.height) * 0.75)
                    .ignoresSafeArea()
                // 词横着散开铺满全屏（照网页 flex 满宽换行），
                // 不是一列竖排挤在中间；整句塞进安全边距不出屏
                wordBlock(words: words, line: line, start: start,
                          span: span, geo: geo)
                    .frame(width: geo.size.width, height: geo.size.height)
                if let song = player.current {
                    Text("\(song.title) — \(song.artist)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(darkText ? Color.black.opacity(0.75)
                                                  : Color.white.opacity(0.8))
                        .padding(.leading, 28).padding(.bottom, 22)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onTapGesture { player.toggle() }
            .gesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { v in
                        let dx = v.translation.width
                        let dy = v.translation.height
                        if abs(dx) >= 46, abs(dx) > abs(dy) {
                            if dx < 0 { player.next() } else { player.previous(force: true) }
                        } else if dy >= 70 { onClose() }
                        else if dy <= -70 { onQueue() }
                    }
            )
            .task(id: player.current?.key ?? "") { await loadColor() }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func wordBlock(words: [String], line: LyricLine?,
                           start: Double, span: Double,
                           geo: GeometryProxy) -> some View {
        let vh = geo.size.height / 100
        let seq = line?.seq ?? 0
        // 每句对齐轮换：左/右/居中（照网页 idx%3）
        let align: MontageFlowLayout.Align = {
            switch seq % 3 {
            case 1: return .trailing
            case 2: return .center
            default: return .leading
            }
        }()
        let times = wordTimes(words: words, line: line, start: start, span: span)
        // 先估整句排满宽后的总高，长句整体缩小塞进屏内（照网页镜头 fit）
        let fitScale = montageFitScale(words: words, seq: seq, geo: geo)
        // 镜头小幅游走：慢慢平移+轻转，幅度留在边距空隙里不出屏
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let camX = sin(t * 0.23 + Double(seq)) * min(10, geo.size.width * 0.012)
            let camY = cos(t * 0.19 + Double(seq) * 0.7) * min(6, geo.size.height * 0.015)
            let camR = sin(t * 0.15 + Double(seq)) * 0.7
            MontageFlowLayout(align: align,
                              spacingX: vh * 3.4, spacingY: vh * 0.8) {
                ForEach(Array(words.enumerated()), id: \.offset) { i, word in
                    let shown = clock.time >= times[i]
                    let h1 = montageHash(seq * 37 + i * 11 + 3)
                    let h2 = montageHash(seq * 53 + i * 17 + 7)
                    Text(word.uppercased())
                        .font(.system(size: wordSize(word, h1: h1, h2: h2, vh: vh),
                                      weight: .black))
                        .tracking(-0.5)
                        .foregroundStyle(darkText
                            ? Color(red: 0.02, green: 0.02, blue: 0.02)
                            : Color(red: 0.96, green: 0.96, blue: 0.97))
                        .lineLimit(1)
                        .fixedSize()
                        .offset(y: shown ? (h2 - 0.5) * 5 * vh : 26)
                        .rotationEffect(.degrees((h1 - 0.5) * 3))
                        .opacity(shown ? 1 : 0)
                        .scaleEffect(shown ? 1 : 0.55)
                        .animation(.timingCurve(0.16, 1.35, 0.3, 1,
                                                duration: 0.34),
                                   value: shown)
                }
            }
            .padding(.horizontal, geo.size.width * 0.05)
            .padding(.vertical, geo.size.height * 0.04)
            .frame(width: geo.size.width, height: geo.size.height)
            .scaleEffect(fitScale)
            .rotationEffect(.degrees(camR))
            .offset(x: camX, y: camY)
        }
    }

    private func montageHash(_ n: Int) -> Double {
        let x = sin(Double(n) * 127.1 + 311.7) * 43758.5453
        return x - floor(x)
    }

    /// 词大小照网页 vh 分档 + 哈希错落：重点短词巨大，
    /// 不是每词一样大排一列。
    private func wordSize(_ word: String, h1: Double, h2: Double,
                          vh: CGFloat) -> CGFloat {
        let len = word.count
        if len <= 2 && h1 > 0.62 { return vh * CGFloat(21 + h2 * 7) }
        if len <= 4 && h1 > 0.35 { return vh * CGFloat(13 + h2 * 5) }
        if len <= 7 { return vh * CGFloat(8.5 + h2 * 3.5) }
        return vh * CGFloat(6 + h2 * 2.5)
    }

    /// 估算满宽换行后的总高，超屏就整体缩小（整句永远在屏内）
    private func montageFitScale(words: [String], seq: Int,
                                 geo: GeometryProxy) -> CGFloat {
        let vh = geo.size.height / 100
        let maxW = geo.size.width * 0.9
        var rowW: CGFloat = 0
        var rowH: CGFloat = 0
        var totalH: CGFloat = 0
        for (i, word) in words.enumerated() {
            let h1 = montageHash(seq * 37 + i * 11 + 3)
            let h2 = montageHash(seq * 53 + i * 17 + 7)
            let size = wordSize(word, h1: h1, h2: h2, vh: vh)
            let weighted = word.reduce(CGFloat(0)) {
                $0 + ($1.isASCII ? 0.58 : 1.0)
            }
            let w = size * weighted
            let h = size * 1.18 + 5 * vh   // 含上下错位余量
            if rowW > 0 && rowW + vh * 3.4 + w > maxW {
                totalH += rowH + vh * 0.8
                rowW = w
                rowH = h
            } else {
                rowW += (rowW > 0 ? vh * 3.4 : 0) + w
                rowH = max(rowH, h)
            }
        }
        totalH += rowH
        let availH = geo.size.height * 0.92
        guard totalH > availH, totalH > 0 else { return 1 }
        return availH / totalH
    }

    private func wordTimes(words: [String], line: LyricLine?,
                           start: Double, span: Double) -> [Double] {
        if let line, line.words.count > 1 {
            // 逐字时间：词组时间取首字时间
            var out: [Double] = []
            var charIndex = 0
            let chars = Array(line.text)
            for w in words {
                let wi = min(charIndex, line.words.count - 1)
                out.append(line.words[wi].start)
                charIndex += w.count
                _ = chars
            }
            return out
        }
        let total = max(words.reduce(0) { $0 + $1.count }, 1)
        var t = start
        return words.map { w in
            defer { t += span * Double(w.count) / Double(total) }
            return t
        }
    }

    private func loadColor() async {
        guard let song = player.current, !song.cover.isEmpty,
              let url = API.webURL(song.cover) else { return }
        let key = "cover:" + CoverMemory.normalize(song.cover)
        let disk = AppState.shared.coverCache
        let data = await Task.detached(priority: .utility) { () -> Data? in
            if let d = disk.data(for: key) { return d }
            return try? await URLSession.shared.data(from: url).0
        }.value
        guard let data, let img = downsampledImage(data: data, maxPixel: 48),
              let cg = img.cgImage else { return }
        // 24×24 采样取主色，面积为主、鲜艳加权
        let w = 24, h = 24
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h,
                                  bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var buckets: [Int: (r: Double, g: Double, b: Double, score: Double)] = [:]
        for i in 0..<(w * h) {
            let r = Double(pixels[i * 4]) / 255
            let g = Double(pixels[i * 4 + 1]) / 255
            let b = Double(pixels[i * 4 + 2]) / 255
            let key2 = (Int(r * 7) << 6) | (Int(g * 7) << 3) | Int(b * 7)
            let vivid = max(r, g, b) - min(r, g, b)
            var e = buckets[key2] ?? (0, 0, 0, 0)
            e.r += r; e.g += g; e.b += b; e.score += 1 + vivid * 2
            buckets[key2] = e
        }
        guard let best = buckets.values.max(by: { $0.score < $1.score }) else { return }
        let n = max(best.score, 1)
        let r = min(best.r / n * 1.15, 1), g = min(best.g / n * 1.15, 1)
        let b = min(best.b / n * 1.15, 1)
        // 相对亮度 > 0.179 用黑字，否则白字
        func lin(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let lum = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        withAnimation(.easeInOut(duration: 0.6)) {
            bgColor = Color(red: r, green: g, blue: b)
            darkText = lum > 0.179
        }
    }
}

// MARK: - Mof歌单：排序 / 批量删除 / 改名 / 导入导出（照网页）
//
// 只给 Mof歌单（自建），网易云导入歌单不给排不给删。
// 排序五档：添加顺序/最近添加/歌名/歌手/时长，记在歌单上随云端。
// 导出纯文本【歌单名】+ 每行“歌名 - 艺术家”；导入认粘贴文本和
// 网易云分享链接，后台静默、认准同一首才加、没找到的报账。

extension AppState {
    func sortedSongs(_ pl: LocalPlaylist) -> [Song] {
        switch pl.sortMode ?? "添加顺序" {
        case "最近添加": return Array(pl.songs.reversed())
        case "歌名": return pl.songs.sorted { $0.title < $1.title }
        case "歌手": return pl.songs.sorted { $0.artist < $1.artist }
        case "时长": return pl.songs.sorted { $0.durationMs < $1.durationMs }
        default: return pl.songs
        }
    }
    func setSort(playlistId: String, mode: String) {
        guard let i = localPlaylists.firstIndex(where: { $0.id == playlistId }) else { return }
        localPlaylists[i].sortMode = mode
        localPlaylists[i].sortAt = Date().timeIntervalSince1970
        persist(); pushCloud()
    }
    func removeSongs(playlistId: String, keys: Set<String>) {
        guard let i = localPlaylists.firstIndex(where: { $0.id == playlistId }) else { return }
        localPlaylists[i].songs.removeAll { keys.contains($0.key) }
        persist(); pushCloud()
    }
    func renamePlaylist(playlistId: String, name: String) {
        guard let i = localPlaylists.firstIndex(where: { $0.id == playlistId }),
              !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        localPlaylists[i].name = name.trimmingCharacters(in: .whitespaces)
        persist(); pushCloud()
    }
    func exportText(playlistId: String? = nil) -> String {
        let lists = playlistId == nil ? localPlaylists
            : localPlaylists.filter { $0.id == playlistId }
        return lists.map { pl in
            (["【\(pl.name)】"] + sortedSongs(pl).map { "\($0.title) - \($0.artist)" })
                .joined(separator: "\n")
        }.joined(separator: "\n\n")
    }

    /// 导入：粘贴文本（【歌单名】分段、每行歌名 - 艺术家）或
    /// 网易云分享链接。后台静默跑，进度回调，认准同一首才加。
    func importText(_ text: String,
                    progress: @escaping (String) -> Void) async -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // 分享链接：走本站 import/link 拿整单
        if trimmed.contains("music.163.com") || trimmed.contains("163cn.tv") {
            progress("正在打开链接…")
            if let d = await API.post("/api/import/link", body: ["text": trimmed]),
               let name = d["name"] as? String {
                let songs = API.parseSongs(d["songs"], source: "netease")
                if !songs.isEmpty {
                    var pl = LocalPlaylist(id: UUID().uuidString,
                                           name: name.isEmpty ? "导入歌单" : name,
                                           songs: songs)
                    pl.neImported = true
                    localPlaylists.append(pl)
                    persist(); pushCloud()
                    return "导入好了：\(pl.name) \(songs.count) 首"
                }
            }
            return "链接没认出来，换个链接试试"
        }
        // 文本：按【歌单名】分段
        var sections: [(String, [(String, String)])] = []
        var currentName = "导入歌单"
        var current: [(String, String)] = []
        func flush() {
            if !current.isEmpty { sections.append((currentName, current)); current = [] }
        }
        for raw in trimmed.split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.hasPrefix("【"), line.hasSuffix("】") {
                flush()
                currentName = String(line.dropFirst().dropLast())
                continue
            }
            if let r = line.range(of: " - ", options: .backwards) {
                current.append((String(line[..<r.lowerBound]).trimmingCharacters(in: .whitespaces),
                                String(line[r.upperBound...]).trimmingCharacters(in: .whitespaces)))
            } else {
                current.append((line, ""))
            }
        }
        flush()
        guard !sections.isEmpty else { return "没认出歌单，检查一下文字" }
        var report: [String] = []
        for (name, items) in sections {
            var found: [Song] = []
            var missing: [String] = []
            // 6 首一起认，近千首的单子不用一首一首等
            var done = 0
            var idx = 0
            while idx < items.count {
                let chunk = Array(items[idx..<min(idx + 6, items.count)])
                let results = await withTaskGroup(of: (Int, Song?).self) { group in
                    for (j, item) in chunk.enumerated() {
                        group.addTask {
                            (j, await self.resolveImport(title: item.0, artist: item.1))
                        }
                    }
                    var slots = Array<Song?>(repeating: nil, count: chunk.count)
                    for await (j, song) in group { slots[j] = song }
                    return slots
                }
                for (j, song) in results.enumerated() {
                    let item = chunk[j]
                    if let song {
                        if !found.contains(where: { $0.key == song.key }) { found.append(song) }
                    } else {
                        missing.append(item.1.isEmpty ? item.0 : "\(item.0) - \(item.1)")
                    }
                }
                done += chunk.count
                progress("正在导入 \(name)：\(done)/\(items.count)")
                idx += 6
            }
            if !found.isEmpty {
                localPlaylists.append(LocalPlaylist(id: UUID().uuidString,
                                                    name: name, songs: found))
            }
            report.append("\(name)：找到 \(found.count)/\(items.count) 首"
                          + (missing.isEmpty ? "" : "，没找到 \(missing.count) 首"))
        }
        persist(); pushCloud()
        return report.joined(separator: "\n")
    }

    /// 导入认歌：网易云优先、没有换酷我/QQ，歌名本体+歌手对上才算，
    /// 版本标记不一致不加（不拿翻唱顶）
    private func resolveImport(title: String, artist: String) async -> Song? {
        let probe = Song(key: "probe", title: title, artist: artist,
                         durationMs: 0, cover: "", source: "netease", remoteId: "")
        func ok(_ c: Song) -> Bool {
            guard API.cleanTitlePublic(c.title) == API.cleanTitlePublic(title) else { return false }
            if !artist.isEmpty {
                let mine = API.normalizeName(artist)
                let theirs = c.artist.split(separator: "/").map { API.normalizeName(String($0)) }
                guard theirs.contains(where: { $0 == mine || $0.contains(mine) || mine.contains($0) })
                else { return false }
            }
            let bad = ["dj", "live", "翻唱", "cover", "伴奏", "remix"]
            for b in bad where c.title.lowercased().contains(b) != title.lowercased().contains(b) {
                return false
            }
            return true
        }
        _ = probe
        for source in ["netease", "kuwo", "qq"] {
            let q = artist.isEmpty ? title : "\(title) \(artist)"
            let hits = await API.search(q, source: source)
            if let hit = hits.first(where: ok) { return hit }
        }
        return nil
    }
}

struct ImportSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var busy = false
    @State private var status = ""
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("粘贴歌单文字，或网易云分享链接")
                    .font(.system(size: 14)).foregroundStyle(G.inkSoft)
                TextEditor(text: $text)
                    .font(.system(size: 15))
                    .frame(minHeight: 220)
                    .padding(10)
                    .background(G.card)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(G.line, lineWidth: 1)
                    }
                if !status.isEmpty {
                    Text(status).font(.system(size: 14)).foregroundStyle(G.inkSoft)
                }
                Spacer()
            }
            .padding(16)
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("导入歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(busy ? "导入中…" : "导入") {
                        busy = true
                        Task {
                            status = await state.importText(text) { status = $0 }
                            busy = false
                        }
                    }
                    .disabled(busy || text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - Siri / 快捷指令（App Intents）
//
// 能做的都做了：播放/暂停、下一首、上一首、搜歌播放、
// 播放我喜欢的音乐。打开 App 执行（后台音频模式在，
// 锁屏也能控）。Siri 说法在 AppShortcuts 里。

struct PlayPauseIntent: AppIntent {
    static var title: LocalizedStringResource = "播放或暂停"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        AppState.shared.player.toggle()
        return .result()
    }
}

struct NextSongIntent: AppIntent {
    static var title: LocalizedStringResource = "下一首"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        AppState.shared.player.next()
        return .result()
    }
}

struct PreviousSongIntent: AppIntent {
    static var title: LocalizedStringResource = "上一首"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        AppState.shared.player.previous(force: true)
        return .result()
    }
}

struct PlayLikedIntent: AppIntent {
    static var title: LocalizedStringResource = "播放我喜欢的音乐"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        let state = AppState.shared
        if let pl = state.likedPlaylist,
           let cached = PlaylistCache.cached("pl-\(pl.id)"), !cached.songs.isEmpty {
            state.player.play(songs: cached.songs, startAt: 0)
        } else if let songs = state.localPlaylists.first?.songs, !songs.isEmpty {
            state.player.play(songs: songs, startAt: 0)
        } else {
            let songs = await API.recommendSongs()
            if !songs.isEmpty { state.player.play(songs: songs, startAt: 0) }
        }
        return .result()
    }
}

struct SearchPlayIntent: AppIntent {
    static var title: LocalizedStringResource = "搜歌播放"
    static var openAppWhenRun = true
    @Parameter(title: "歌曲", requestValueDialog: IntentDialog("想听什么歌？"))
    var query: String?
    @MainActor func perform() async throws -> some IntentResult {
        let q = (query ?? "").trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return .result() }
        var songs = await API.search(q, source: "netease")
        if songs.isEmpty { songs = await API.search(q, source: "kuwo") }
        if let first = songs.first {
            AppState.shared.player.play(songs: songs, startAt: 0)
            _ = first
        }
        return .result()
    }
}

struct MofShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PlayPauseIntent(),
                    phrases: ["用 \(.applicationName) 播放或暂停",
                              "在 \(.applicationName) 播放"],
                    shortTitle: "播放或暂停", systemImageName: "playpause.fill")
        AppShortcut(intent: NextSongIntent(),
                    phrases: ["用 \(.applicationName) 下一首"],
                    shortTitle: "下一首", systemImageName: "forward.fill")
        AppShortcut(intent: PreviousSongIntent(),
                    phrases: ["用 \(.applicationName) 上一首"],
                    shortTitle: "上一首", systemImageName: "backward.fill")
        AppShortcut(intent: PlayLikedIntent(),
                    phrases: ["用 \(.applicationName) 播放我喜欢的音乐"],
                    shortTitle: "播放我喜欢的音乐", systemImageName: "heart.fill")
        AppShortcut(intent: SearchPlayIntent(),
                    phrases: ["用 \(.applicationName) 搜歌播放"],
                    shortTitle: "搜歌播放", systemImageName: "magnifyingglass")
    }
}

// MARK: - Mof歌单详情（排序/批量删除/改名/导出）

struct LocalPlaylistDetailView: View {
    let playlistId: String
    @Binding var showPlayer: Bool
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @State private var selecting = false
    @State private var picked: Set<String> = []
    @State private var confirmDelete = false
    @State private var showRename = false
    @State private var renameText = ""
    @State private var showExport = false

    private var playlist: LocalPlaylist? {
        state.localPlaylists.first { $0.id == playlistId }
    }
    private var songs: [Song] {
        playlist.map { state.sortedSongs($0) } ?? []
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    LocalCoverImage(playlistId: playlistId,
                                    fallbackURL: songs.first?.cover ?? "", size: 92)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(playlist?.name ?? "Mof歌单")
                            .font(.title3.bold()).foregroundStyle(G.ink).lineLimit(2)
                        Text("\(state.isSynced ? "已同步" : "未同步") · \(songs.count) 首")
                            .font(.caption).foregroundStyle(G.inkSoft)
                        Button {
                            player.play(songs: songs, startAt: 0); showPlayer = true
                        } label: {
                            HStack(spacing: 5) {
                                PlayPauseIcon(isPlaying: false, size: 16)
                                Text("播放全部")
                            }
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(G.bg)
                        }
                        .tint(G.ink)
                        .systemGlassButton(prominent: true).disabled(songs.isEmpty)
                    }
                    Spacer()
                }
                .padding(.top, 14).padding(.bottom, 14)

                if selecting {
                    HStack(spacing: 14) {
                        Button(picked.count == songs.count ? "取消全选" : "全选") {
                            picked = picked.count == songs.count
                                ? [] : Set(songs.map { $0.key })
                        }
                        Text("已选 \(picked.count) 首")
                            .font(.system(size: 14)).foregroundStyle(G.inkSoft)
                        Spacer()
                        Button("删除", role: .destructive) { confirmDelete = true }
                            .disabled(picked.isEmpty)
                        Button("完成") { selecting = false; picked = [] }
                    }
                    .font(.system(size: 15, weight: .medium))
                    .padding(.bottom, 12)
                }

                if songs.isEmpty {
                    Text("还没有歌，收藏或导入进来")
                        .font(.subheadline).foregroundStyle(G.inkSoft)
                        .frame(maxWidth: .infinity).padding(.vertical, 28)
                } else if selecting {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(songs.enumerated()), id: \.offset) { i, song in
                            HStack(spacing: 12) {
                                Image(systemName: picked.contains(song.key)
                                      ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22))
                                    .foregroundStyle(picked.contains(song.key) ? G.blue : G.inkFaint)
                                SongRow(song: song)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if picked.contains(song.key) { picked.remove(song.key) }
                                else { picked.insert(song.key) }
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
                } else {
                    SongCardList(songs: songs, showPlayer: $showPlayer)
                }
                Color.clear.frame(height: 56)
            }
            .padding(.horizontal, 16)
        }
        .background(G.bg)
        .iosGlassBack {
            Menu {
                Button { player.play(songs: songs, startAt: 0); showPlayer = true } label: {
                    Label("播放全部", systemImage: "play.fill")
                }
                Button {
                    if player.mode != .shuffle { player.mode = .shuffle }
                    player.play(songs: songs, startAt: 0); showPlayer = true
                } label: { Label("随机播放", systemImage: "shuffle") }
                Menu {
                    ForEach(["添加顺序", "最近添加", "歌名", "歌手", "时长"], id: \.self) { mode in
                        Button { state.setSort(playlistId: playlistId, mode: mode) } label: {
                            if (playlist?.sortMode ?? "添加顺序") == mode {
                                Label(mode, systemImage: "checkmark")
                            } else { Text(mode) }
                        }
                    }
                } label: { Label("分类", systemImage: "arrow.up.arrow.down") }
                Button { selecting = true; picked = [] } label: {
                    Label("批量删除", systemImage: "trash")
                }
                Button {
                    renameText = playlist?.name ?? ""
                    showRename = true
                } label: { Label("改名", systemImage: "pencil") }
                Button { showExport = true } label: {
                    Label("导出歌单", systemImage: "square.and.arrow.up")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(G.ink)
            }
            .accessibilityLabel("更多")
        }
        .alert("改名", isPresented: $showRename) {
            TextField("歌单名", text: $renameText)
            Button("取消", role: .cancel) {}
            Button("确定") { state.renamePlaylist(playlistId: playlistId, name: renameText) }
        }
        .confirmationDialog("删除选中的 \(picked.count) 首？",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                state.removeSongs(playlistId: playlistId, keys: picked)
                picked = []; selecting = false
            }
            Button("取消", role: .cancel) {}
        }
        .sheet(isPresented: $showExport) {
            ExportSheet(text: state.exportText(playlistId: playlistId),
                        title: playlist?.name ?? "Mof歌单")
        }
        .task(id: "local-prefetch-\(songs.count)-\(songs.first?.key ?? "")") {
            await API.prefetchPlayURLs(Array(songs.prefix(12)))
        }
    }
}

struct ExportSheet: View {
    let text: String
    let title: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text)
                    .font(.system(size: 14))
                    .foregroundStyle(G.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(16)
            }
            .background(G.bg)
            .navigationTitle("导出歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    ShareLink(item: text) { Text("分享") }
                }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - 逐字歌词点亮
//
// 有逐字就唱到哪亮到哪：每个字按自己的开始/时长算进度，
// 唱过的实心白、正在唱的渐亮、没唱的淡。没有逐字走逐行。

struct WordLyricText: View {
    let line: LyricLine
    let size: CGFloat
    let weight: Font.Weight
    let alignment: TextAlignment
    @EnvironmentObject var clock: PlaybackClock
    var body: some View {
        // 逐字要细粒度时间，进度时钟 0.5 秒一跳不够，
        // 只在当前句用 TimelineView 按帧刷
        TimelineView(.periodic(from: .now, by: 0.05)) { _ in
            let now = clock.time
            Text(attributed(now: now))
                .font(.system(size: size, weight: weight))
                .multilineTextAlignment(alignment)
        }
    }
    private func attributed(now: Double) -> AttributedString {
        var out = AttributedString()
        for word in line.words {
            var part = AttributedString(word.text)
            let p: Double
            if word.duration > 0 {
                p = min(max((now - word.start) / word.duration, 0), 1)
            } else {
                p = now >= word.start ? 1 : 0
            }
            part.foregroundColor = .white.opacity(0.35 + 0.65 * p)
            out += part
        }
        return out
    }
}

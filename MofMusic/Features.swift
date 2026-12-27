import SwiftUI
import SceneKit
import QuartzCore
import UIKit
import AppIntents
import NaturalLanguage
import Intents

// MARK: - 艺人页（照网页最新版）
//
// 大图头：头像铺上半屏渐变，名字下移、播放按钮紧跟名字下，
// 名字下方不写“艺人”小字；“专辑”横排 + 右上角四方块展开；
// “全部歌曲”后面写 N 首，全部拿全、热门在前。
// 加载时先摆已知头像名字 + 骨架行，不摆空框。


/// 头图下沿渐变（艺人/专辑共用，照网页）：下半段轻轻压暗让
/// 白名字易读，底边多档平滑化进页面底色，到底正好是底色，
/// 和下方内容之间没有横线、没有硬边。以前一档黑 .55 直接跳
/// 到底色 .96，下半段生硬发白、底边一条线。
struct HeroFade: View {
    var body: some View {
        ZStack {
            // 轻压暗：顶部一点（返回钮易读），中间透出原图，
            // 名字一带压到 .32，往下慢慢松开
            LinearGradient(
                stops: [.init(color: .black.opacity(0.18), location: 0),
                        .init(color: .clear, location: 0.28),
                        .init(color: .clear, location: 0.52),
                        .init(color: .black.opacity(0.14), location: 0.68),
                        .init(color: .black.opacity(0.32), location: 0.80),
                        .init(color: .black.opacity(0.26), location: 0.90),
                        .init(color: .black.opacity(0.10), location: 0.97),
                        .init(color: .clear, location: 1)],
                startPoint: .top, endPoint: .bottom)
            // 化进底色：多档缓入，最后一档正好整份底色，
            // 接下方页面不留边
            LinearGradient(
                stops: [.init(color: G.bg.opacity(0), location: 0.70),
                        .init(color: G.bg.opacity(0.08), location: 0.78),
                        .init(color: G.bg.opacity(0.22), location: 0.85),
                        .init(color: G.bg.opacity(0.45), location: 0.91),
                        .init(color: G.bg.opacity(0.72), location: 0.96),
                        .init(color: G.bg, location: 1)],
                startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
    }
}

/// 下拉头图拉伸填充（艺人/专辑共用）：往下拉时头图顶边钉在
/// 屏顶、整图等比放大填满拉出来的那截，底边还和下面内容接上，
/// 上方不再露黑块、没有硬边分割线。封面没出来时底下垫渐变，
/// 也是渐变过渡，不是黑块。
struct StretchyHero<Content: View>: View {
    let width: CGFloat
    let height: CGFloat
    /// 头图内容记号（标题/封面/首数）：记号没变、拉伸高度没变时
    /// 头图整块不重画。以前 GeometryReader 每滚一帧就把头图
    /// 子树（大封面、两层渐变、标题阴影、玻璃按钮）重建一遍，
    /// 滑回顶部头图进屏那段最卡，还会重影叠字；往上滑时
    /// 拉伸是 0、内容本来就没变，不该每帧重算。
    var token: String = ""
    @ViewBuilder var content: (CGFloat) -> Content
    var body: some View {
        GeometryReader { proxy in
            let stretch = max(0, proxy.frame(in: .global).minY)
            let h = height + stretch
            StretchyHeroContent(h: (h * 2).rounded() / 2,
                                width: width, token: token,
                                make: content)
                .equatable()
                .frame(width: width, height: h)
                .offset(y: -stretch)
        }
        .frame(width: width, height: height)
    }
}

private struct StretchyHeroContent<Content: View>: View, Equatable {
    let h: CGFloat
    let width: CGFloat
    let token: String
    // 闭包存着、body 里才调用：记号/高度没变时 Equatable
    // 连头图子树构造都跳过，不只是跳过 body
    let make: (CGFloat) -> Content
    static func == (a: Self, b: Self) -> Bool {
        a.h == b.h && a.width == b.width && a.token == b.token
    }
    var body: some View { make(h) }
}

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
            let heroH = landscape ? geo.size.height * 0.72 : geo.size.width * 1.02
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    // 头图：封面铺满宽、高约半屏，下半段渐变压暗，
                    // 名字和播放按钮压在下半段（照网页：名字下移）；
                    // 下拉时头图拉伸填充到屏顶，不露黑块
                    StretchyHero(width: geo.size.width, height: heroH,
                                 token: "\(artist.name)|\(cover)|\(songs.count)") { h in
                    ZStack(alignment: .bottomLeading) {
                        LinearGradient(colors: [G.cardSoft, G.bg],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(width: geo.size.width, height: h)
                        CoverImage(url: cover, size: max(geo.size.width, heroH),
                                   cornerRadius: 0, onDark: true)
                            .frame(width: geo.size.width, height: heroH)
                            .clipped()
                            .scaleEffect(h / heroH, anchor: .top)
                            .frame(width: geo.size.width, height: h, alignment: .top)
                            .clipped()
                        HeroFade()
                            .frame(width: geo.size.width, height: h)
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
                    .frame(width: geo.size.width, height: h)
                    .clipped()
                    }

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
        let fresh = await API.artistDetail(id: artist.id, name: artist.name,
                                           alias: artist.alias)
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
                LazyVStack(alignment: .leading, spacing: 0) {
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
                                    Text([album.yearText,
                                          album.count > 0 ? "\(album.count) 首" : ""]
                                            .filter { !$0.isEmpty }
                                            .joined(separator: " · "))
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
    @State private var artistName: String
    @State private var loaded = false

    init(album: AlbumInfo, showPlayer: Binding<Bool>) {
        self.album = album
        self._showPlayer = showPlayer
        self._artistName = State(initialValue: album.artist ?? "")
    }

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let heroH = landscape ? geo.size.height * 0.72 : geo.size.width * 1.02
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    // 下拉时头图拉伸填充到屏顶，不露黑块（同艺人页）
                    StretchyHero(width: geo.size.width, height: heroH,
                                 token: "\(album.name)|\(album.cover)|\(artistName)|\(songs.count)") { h in
                    ZStack(alignment: .bottomLeading) {
                        LinearGradient(colors: [G.cardSoft, G.bg],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(width: geo.size.width, height: h)
                        CoverImage(url: album.cover, size: max(geo.size.width, heroH),
                                   cornerRadius: 0, onDark: true)
                            .frame(width: geo.size.width, height: heroH)
                            .clipped()
                            .scaleEffect(h / heroH, anchor: .top)
                            .frame(width: geo.size.width, height: h, alignment: .top)
                            .clipped()
                        HeroFade()
                            .frame(width: geo.size.width, height: h)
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
                    .frame(width: geo.size.width, height: h)
                    .clipped()
                    }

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
                                                .minimumScaleFactor(0.6)
                                                .allowsTightening(true)
                                            Text(song.artist)
                                                .font(.system(size: 13))
                                                .foregroundStyle(G.inkSoft).lineLimit(1)
                                                .minimumScaleFactor(0.65)
                                                .allowsTightening(true)
                                        }
                                        .frame(maxWidth: .infinity,
                                               alignment: .leading)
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
        // 缓存按来源分开：QQ 专辑和网易云专辑数字 id 可能撞
        let key = "album-\(album.source ?? "netease")-\(album.remoteId ?? String(album.id))"
        if songs.isEmpty, let cached = await PlaylistCache.load(key) {
            songs = cached.songs
            loaded = true
        }
        let fresh = await API.albumSongs(album: album)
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


/// 唱片样式点立体专辑展开的拟真专辑列表：照唱片画面——
/// 黑底，立体专辑盒（不发光）旁露出取色发光的黑胶，
/// 下面曲目像唱片内页歌单，点一首整张专辑进队列播放。
struct VinylAlbumListView: View {
    let album: AlbumInfo
    var onClose: () -> Void = {}
    @EnvironmentObject var player: Player
    @Environment(\.dismiss) private var dismiss
    @State private var songs: [Song] = []
    @State private var artistName: String
    @State private var loaded = false
    @State private var page = 0
    @State private var flipDrag: CGFloat = 0
    private let pageSize = 6
    private var pageCount: Int {
        max(1, (songs.count + pageSize - 1) / pageSize)
    }

    init(album: AlbumInfo, onClose: @escaping () -> Void = {}) {
        self.album = album
        self.onClose = onClose
        self._artistName = State(initialValue: album.artist ?? "")
    }
    private var tint: Color {
        MontageColorCache.seed(cover: album.cover)?.color
            ?? Color(red: 0.62, green: 0.92, blue: 0.86)
    }

    @State private var appeared = false
    private var tintUIColor: UIColor {
        guard let e = MontageColorCache.seed(cover: album.cover)
        else { return UIColor(red: 0.62, green: 0.92, blue: 0.86, alpha: 1) }
        return UIColor(red: e.r, green: e.g, blue: e.b, alpha: 1)
    }
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                // 真 3D 空间：盒/内页卡/唱片/歌词同场景，
                // 卡片从盒内右滑，镜头移动拉近跟卡
                if let bg = VinylSceneImage.uiImage {
                    Image(uiImage: bg).resizable()
                        .scaledToFill()
                        .ignoresSafeArea()
                }
                Vinyl3DObjects(cover: album.cover, tint: tintUIColor,
                               playing: player.isPlaying,
                               zoomed: appeared)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { closeAnimated() }
                // 歌曲列表贴在滑出的内页卡面上（右大半）
                VStack(spacing: 0) {
                    VStack(spacing: 5) {
                        Text(album.name)
                            .font(.system(size: 20, weight: .semibold,
                                          design: .serif))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                        Text([artistName, album.yearText]
                                .filter { !$0.isEmpty }
                                .joined(separator: " · "))
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.55))
                        Rectangle().fill(tint.opacity(0.7))
                            .frame(width: 44, height: 1)
                            .padding(.top, 3)
                    }
                    .padding(.top, 20).padding(.bottom, 10)
                    if !songs.isEmpty {
                        let start = min(page, pageCount - 1) * pageSize
                        let pageSongs = Array(
                            songs[start..<min(start + pageSize,
                                              songs.count)])
                        ForEach(Array(pageSongs.enumerated()),
                                id: \.offset) { j, song in
                            let i = start + j
                            let playing = player.current?.key == song.key
                            HStack(spacing: 12) {
                                Text(String(format: "%02d", i + 1))
                                    .font(.system(size: 13,
                                                  weight: .heavy))
                                    .foregroundStyle(
                                        playing ? tint
                                            : .white.opacity(0.35))
                                    .frame(width: 26,
                                           alignment: .trailing)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(song.title)
                                        .font(.system(
                                            size: 15,
                                            weight: playing
                                                ? .semibold : .medium))
                                        .foregroundStyle(
                                            playing ? tint : .white)
                                        .lineLimit(1)
                                    Text(song.artist)
                                        .font(.system(size: 12))
                                        .foregroundStyle(
                                            .white.opacity(0.45))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity,
                                       alignment: .leading)
                                Text(song.durationText)
                                    .font(.system(size: 12))
                                    .foregroundStyle(
                                        .white.opacity(0.4))
                                ZStack {
                                    Circle()
                                        .fill(playing ? tint
                                              : Color.clear)
                                        .overlay(Circle().stroke(
                                            .white.opacity(0.35),
                                            lineWidth: 1))
                                        .frame(width: 30, height: 30)
                                    PlayPauseIcon(
                                        isPlaying: playing
                                            && player.isPlaying,
                                        size: 13)
                                        .foregroundStyle(
                                            playing ? .black : .white)
                                }
                            }
                            .padding(.vertical, 9)
                            .padding(.horizontal, 14)
                            .background(
                                playing ? tint.opacity(0.16)
                                    : Color.clear,
                                in: RoundedRectangle(
                                    cornerRadius: 12,
                                    style: .continuous))
                            .overlay {
                                if playing {
                                    RoundedRectangle(
                                        cornerRadius: 12,
                                        style: .continuous)
                                        .strokeBorder(
                                            tint.opacity(0.65),
                                            lineWidth: 1)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                player.play(songs: songs, startAt: i)
                                closeAnimated()
                            }
                            if j < pageSongs.count - 1 {
                                Rectangle()
                                    .fill(.white.opacity(0.07))
                                    .frame(height: 1)
                                    .padding(.leading, 52)
                            }
                        }
                        if pageCount > 1 {
                            HStack(spacing: 6) {
                                ForEach(0..<pageCount, id: \.self) { p in
                                    Capsule()
                                        .fill(p == page ? tint
                                              : .white.opacity(0.25))
                                        .frame(width: p == page ? 18 : 6,
                                               height: 6)
                                }
                            }
                            .padding(.vertical, 10)
                        }
                        Button {
                            player.play(songs: songs, startAt: 0)
                            closeAnimated()
                        } label: {
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle().stroke(tint, lineWidth: 1.5)
                                        .frame(width: 40, height: 40)
                                    PlayPauseIcon(isPlaying: false,
                                                  size: 16)
                                        .foregroundStyle(tint)
                                }
                                Text("播放全部")
                                    .font(.system(size: 14))
                                    .foregroundStyle(
                                        .white.opacity(0.85))
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    } else if !loaded {
                        ProgressView().tint(.white)
                            .padding(.top, 40)
                    } else {
                        Button("重新加载") {
                            loaded = false
                            Task { await load() }
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                        .padding(.top, 32)
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: w * 0.79, height: geo.size.height * 0.62)
                .rotation3DEffect(.degrees(-7),
                                  axis: (x: 0, y: 1, z: 0),
                                  perspective: 0.55)
                .scaleEffect(appeared ? 1 : 0.88)
                .offset(x: appeared ? w * 0.095 : -w * 0.30,
                        y: -geo.size.height * 0.045)
                .opacity(appeared ? 1 : 0)
                .gesture(
                    DragGesture(minimumDistance: 24)
                        .onEnded { v in
                            let dx = v.translation.width
                            guard abs(dx) > abs(v.translation.height)
                            else { return }
                            withAnimation(.spring(response: 0.45,
                                                  dampingFraction: 0.86)) {
                                if dx < -60, page < pageCount - 1 {
                                    page += 1
                                } else if dx > 60, page > 0 {
                                    page -= 1
                                }
                            }
                        })
            }
            .background(Color.black)
            .onAppear {
                withAnimation(.spring(response: 0.5,
                                      dampingFraction: 0.88)) {
                    appeared = true
                }
            }
        }
        .task { await load() }
    }

    /// 点空白/选歌：内页滑回盒内、镜头拉远，
    /// 回到唱片界面后再关掉这一层
    private func closeAnimated() {
        withAnimation(.spring(response: 0.5,
                              dampingFraction: 0.88)) {
            appeared = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.52) {
            onClose()
        }
    }

    private func load() async {
        let key = "album-\(album.source ?? "netease")-\(album.remoteId ?? String(album.id))"
        if songs.isEmpty, let cached = await PlaylistCache.load(key) {
            songs = cached.songs
            loaded = true
        }
        let fresh = await API.albumSongs(album: album)
        if !fresh.songs.isEmpty {
            songs = fresh.songs
            PlaylistCache.save(key: key, name: fresh.name,
                               cover: fresh.cover,
                               songs: fresh.songs)
        }
        if !fresh.artist.isEmpty { artistName = fresh.artist }
        loaded = true
        await API.prefetchPlayURLs(Array(songs.prefix(12)))
    }
}


/// 唱片样式上滑进入的专辑架：当前队列的歌按封面去重摆上
/// 木架，立体专辑盒一排排，点一张展开它的专辑列表选歌，
/// 选中播放后镜头自然过渡回播放器。点空白/下滑回播放器。
struct VinylShelfView: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var state: AppState
    @State private var albums: [Song] = []
    var onPick: (Song) -> Void = { _ in }
    var onClose: () -> Void = {}


    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let cols = 3
            let box = (w - 64) / CGFloat(cols)
            ZStack {
                Color.black.opacity(0.92).ignoresSafeArea()
                    .onTapGesture { onClose() }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        Text("专辑架")
                            .font(.system(size: 26, weight: .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .padding(.top, 54)
                            .padding(.bottom, 18)
                        let rows = stride(from: 0, to: albums.count,
                                          by: cols).map {
                            Array(albums[$0..<min($0 + cols,
                                                   albums.count)])
                        }
                        ForEach(Array(rows.enumerated()),
                                id: \.offset) { _, row in
                            VStack(spacing: 0) {
                                HStack(alignment: .bottom,
                                       spacing: 16) {
                                    ForEach(row) { song in
                                        VStack(spacing: 8) {
                                            ZStack {
                                                Rectangle()
                                                    .fill(LinearGradient(
                                                        colors: [
                                                            .white.opacity(0.28),
                                                            .black.opacity(0.55)],
                                                        startPoint: .leading,
                                                        endPoint: .trailing))
                                                    .frame(width: 10,
                                                           height: box * 0.985)
                                                    .offset(x: box / 2 + 5,
                                                            y: 2)
                                                Rectangle()
                                                    .fill(Color(white: 0.12))
                                                    .frame(width: box,
                                                           height: box)
                                                SongCoverImage(
                                                    song: song, size: box,
                                                    cornerRadius: 3,
                                                    onDark: true,
                                                    maxPixelCap: 360,
                                                    minPixel: 240)
                                            }
                                            .frame(width: box, height: box)
                                            .shadow(color: .black.opacity(0.6),
                                                    radius: 10, x: 6, y: 8)
                                            Text(song.title)
                                                .font(.system(size: 12))
                                                .foregroundStyle(
                                                    .white.opacity(0.75))
                                                .lineLimit(1)
                                                .frame(width: box)
                                        }
                                        .contentShape(Rectangle())
                                        .onTapGesture { onPick(song) }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 22)
                                // 木架板
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(LinearGradient(
                                        colors: [
                                            Color(red: 0.42, green: 0.29,
                                                  blue: 0.18),
                                            Color(red: 0.24, green: 0.16,
                                                  blue: 0.10)],
                                        startPoint: .top,
                                        endPoint: .bottom))
                                    .frame(height: 10)
                                    .shadow(color: .black.opacity(0.7),
                                            radius: 8, y: 6)
                                    .padding(.horizontal, 14)
                                    .padding(.top, 6)
                                    .padding(.bottom, 26)
                            }
                        }
                        Color.clear.frame(height: 60)
                    }
                }
            }
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in
            if v.translation.height > 70 { onClose() }
        })
        .task { await loadAlbums() }
    }

    /// 歌单全部专辑：本地歌单 + 当前队列 + 已缓存的同步/账号
    /// 歌单歌曲，按封面去重一次算好；架子 LazyVStack 滑到哪
    /// 画到哪，封面只解小图，不卡不耗电。不为架子批量联网拉歌单。
    private func loadAlbums() async {
        var seen = Set<String>()
        var out: [Song] = []
        func add(_ songs: [Song]) {
            for song in songs {
                let key = song.cover.isEmpty ? song.key : song.cover
                if seen.insert(key).inserted { out.append(song) }
            }
        }
        add(player.queue)
        for pl in state.localPlaylists { add(pl.songs) }
        albums = out
        for pl in state.syncedPlaylists + state.accountPlaylists {
            let key: String
            if let source = pl.source, let accountId = pl.accountId {
                key = "pl-\(source)-\(accountId)-\(pl.remoteId ?? String(pl.id))"
            } else {
                key = "pl-\(pl.id)"
            }
            var cached = PlaylistCache.memory(key)
            if cached == nil { cached = await PlaylistCache.load(key) }
            if let cached { add(cached.songs) }
        }
        albums = out
    }
}

// MARK: - 主页样式「瀑布」（照网页）
//
// 整屏黑底封面墙，4 列（横屏也 4 列只是放大），正视近大远小
// 3D 倾斜，一框一封面一首歌。只能上下滑，手指上推封面往上、
// 不反向；滑动第 1 列先动、2/3/4 依次跟随，甩动后惯性滑行
// 自然减速、各列依次慢慢缓停，不一起急停；每列错位 0.10 格；
// 每张封面内周围轻微
// 白色遮罩；封面走本地缓存不闪不乱跳；点封面立刻播放并打开
// 播放页、停在封面页。


/// 瀑布的真滚动层：底栏折叠是系统行为，只认内容里真滚动的
/// 手势。瀑布以前自绘拖动，系统看不见滚动，底栏不折叠。
/// 这里垫一层看不见的系统滚动视图，手指拖墙就是拖它，
/// 滚动量喂给瀑布；系统照图二折叠底栏、迷你胶囊居中，
/// 往回滑/点底栏展开。老系统没有折叠，继续自绘拖动。
private final class WaterfallProxyScrollView: UIScrollView {
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        attachPanToHost()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        attachPanToHost()
    }
    /// 拖动手势挪到墙所在的宿主视图上：手指拖封面墙，
    /// 系统滚动层跟着滚，底栏才知道在滚动。
    private func attachPanToHost() {
        var host: UIView? = superview
        var v = superview
        while let cur = v {
            if NSStringFromClass(type(of: cur)).contains("Hosting") {
                host = cur
                break
            }
            v = cur.superview
        }
        guard let host, panGestureRecognizer.view !== host else { return }
        host.addGestureRecognizer(panGestureRecognizer)
    }
}

private struct WaterfallScrollProxy: UIViewRepresentable {
    let offset: CGFloat
    /// 只有转屏这种外部换算才递增。平时 offset 是滚动层自己
    /// 喂回来的回声，绝不能再写回去：快滑时状态比滚动层慢
    /// 一拍，写回旧位置等于每帧刹车，惯性滑行被掐断急停。
    let syncToken: Int
    var onOffset: (CGFloat) -> Void
    var onSettled: (CGFloat) -> Void = { _ in }
    static let center: CGFloat = 200_000

    final class Coordinator: NSObject, UIScrollViewDelegate {
        var onOffset: (CGFloat) -> Void = { _ in }
        var onSettled: (CGFloat) -> Void = { _ in }
        var lastToken = 0
        var pending: (offset: CGFloat, token: Int)?
        weak var scrollView: UIScrollView?
        func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
            // 用户又拖了，转屏待同步的旧位置作废，不许滑停后
            // 把墙拽回旧处（看着自动回顶/跳位）
            pending = nil
        }
        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            onOffset(scrollView.contentOffset.y - WaterfallScrollProxy.center)
        }
        func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
            applyPending()
            onSettled(scrollView.contentOffset.y
                      - WaterfallScrollProxy.center)
        }
        func scrollViewDidEndDragging(_ scrollView: UIScrollView,
                                      willDecelerate decelerate: Bool) {
            if !decelerate {
                applyPending()
                onSettled(scrollView.contentOffset.y
                          - WaterfallScrollProxy.center)
            }
        }
        /// 转屏换算若赶上滑行，先记下，滑停了再同步，
        /// 不中途拽住滚动层。
        func applyPending() {
            guard let pending, let scrollView else { return }
            self.pending = nil
            lastToken = pending.token
            scrollView.contentOffset = CGPoint(
                x: 0, y: WaterfallScrollProxy.center + pending.offset)
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> WaterfallProxyScrollView {
        let view = WaterfallProxyScrollView()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.showsVerticalScrollIndicator = false
        view.showsHorizontalScrollIndicator = false
        view.alwaysBounceVertical = true
        // 系统正常减速：甩动后长距离自然滑行、慢慢停，
        // 不用快速减速档（那档滑一小截就急停）
        view.decelerationRate = .normal
        view.contentSize = CGSize(width: 1,
                                  height: Self.center * 2)
        view.contentOffset = CGPoint(x: 0,
                                     y: Self.center + offset)
        view.accessibilityElementsHidden = true
        context.coordinator.onOffset = onOffset
        context.coordinator.onSettled = onSettled
        context.coordinator.lastToken = syncToken
        context.coordinator.scrollView = view
        view.delegate = context.coordinator
        return view
    }
    func updateUIView(_ view: WaterfallProxyScrollView,
                      context: Context) {
        context.coordinator.onOffset = onOffset
        context.coordinator.onSettled = onSettled
        context.coordinator.scrollView = view
        // 只在转屏换算（syncToken 变了）时才把位置写回滚动层，
        // 不然下一次拖动从旧位置跳回去。拖动/滑行中先记下，
        // 停稳再同步，绝不中途写回旧位置掐断惯性。
        guard syncToken != context.coordinator.lastToken else { return }
        if view.isTracking || view.isDragging || view.isDecelerating {
            context.coordinator.pending = (offset, syncToken)
        } else {
            context.coordinator.pending = nil
            context.coordinator.lastToken = syncToken
            view.contentOffset = CGPoint(x: 0, y: Self.center + offset)
        }
    }
    static func dismantleUIView(_ view: WaterfallProxyScrollView,
                                coordinator: Coordinator) {
        // 拖动手势摘下来，不留在宿主上继续滚隐藏的墙
        view.panGestureRecognizer.view?
            .removeGestureRecognizer(view.panGestureRecognizer)
        view.delegate = nil
    }
}

/// 瀑布各列的缓停：主位置（手指/系统惯性）是目标，第 1 列
/// 直接跟，第 2/3/4 列各用一根临界阻尼弹簧追目标，越靠后
/// 弹簧越软。拖动时依次跟随；松手滑行时各列带着自己的速度
/// 依次减速，主位置停了后面的列还慢慢滑一截才停，不会四列
/// 一起马上停，也不会回弹。120Hz 屏按 120 帧步进。
private final class WaterfallMotion: ObservableObject {
    private(set) var columns: [CGFloat] = [0, 0, 0, 0]
    private var velocities: [CGFloat] = [0, 0, 0, 0]
    private var target: CGFloat = 0
    private var link: CADisplayLink?
    private var lastTime: CFTimeInterval = 0
    /// 各列弹簧硬度：越靠后越软，停得越晚。第 1 列以前
    /// 直接等于手指位置，滚动事件一跳一跳、只有左列卡，
    /// 其他列有弹簧抹平。给第 1 列最硬的弹簧（70），
    /// 照样先动、跟手不拖，跳动被抹平，四列一起顺
    // 第 1 列再硬一点：手指一滑第一列立刻跟上，
    // 后三列硬度不变，依次跟随的样子不动
    private let omega: [CGFloat] = [110, 32, 24, 18]

    func setTarget(_ value: CGFloat) {
        target = value
        start()
    }
    func snap(to value: CGFloat) {
        target = value
        columns = [value, value, value, value]
        velocities = [0, 0, 0, 0]
    }
    /// 转屏换算：各列位置和速度同比例走，列间错开的距离
    /// 不被抹掉，转完继续依次缓停，不跳不齐停
    func transform(ratio: CGFloat, shift: CGFloat, target value: CGFloat) {
        target = value
        for i in columns.indices {
            columns[i] = columns[i] * ratio + shift
            velocities[i] *= ratio
        }
        start()
    }
    func stop() {
        link?.invalidate()
        link = nil
    }
    private func start() {
        guard link == nil else { return }
        lastTime = 0
        let link = CADisplayLink(target: self,
                                 selector: #selector(step(_:)))
        // 跟着屏幕刷新走：120Hz 屏就是 120 帧
        link.preferredFrameRateRange = CAFrameRateRange(
            minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }
    @objc private func step(_ link: CADisplayLink) {
        let now = link.timestamp
        let dt = lastTime == 0 ? 1.0 / 120
            : min(max(now - lastTime, 1.0 / 240), 1.0 / 30)
        lastTime = now
        var settled = true
        for col in 0..<4 {
            // 临界阻尼解析解一步到位：硬弹簧（第 1 列）
            // 用欧拉积分会抖，解析解任何硬度都稳，
            // 只减速不回弹
            let w = omega[col]
            let d = columns[col] - target
            let decay = exp(-w * CGFloat(dt))
            let b = velocities[col] + w * d
            columns[col] = target + (d + b * CGFloat(dt)) * decay
            velocities[col] = (velocities[col]
                - w * b * CGFloat(dt)) * decay
            if abs(target - columns[col]) > 0.05
                || abs(velocities[col]) > 1 {
                settled = false
            }
        }
        objectWillChange.send()
        if settled {
            for col in 0..<4 {
                columns[col] = target
                velocities[col] = 0
            }
            stop()
        }
    }
}

/// 瀑布滚动位置放普通盒子，不走 @State：系统滚动每帧
/// 报位置，以前每帧写 offset+dragStart 两个状态、再经
/// onChange 喂弹簧，整面墙陪着多重排一遍，第一下就慢。
/// 现在滚动回调直接喂弹簧，位置只记盒子里，停稳才同步
/// 一次状态（转屏换算读盒子）。回弹等其他功能不沾边。
private final class WaterfallScrollBox {
    var offset: CGFloat
    var lastPrefetchRow = 0
    var prefetchBusy = false
    var prefetchTask: Task<Void, Never>?
    init(offset: CGFloat) { self.offset = offset }
}

struct WaterfallView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Binding var showPlayer: Bool
    let songs: [Song]
    @StateObject private var motion = WaterfallMotion()
    @State private var scrollSyncToken = 0
    // 位置存静态：视图重建（切页/样式/转屏重排）不回顶部，
    // 上次尺寸也记着，重建后按锚点换算而不是像素硬套
    private static var savedOffset: CGFloat = 0
    private static var savedSize: CGSize = .zero
    @State private var offset: CGFloat = WaterfallView.savedOffset
    @State private var dragStart: CGFloat = WaterfallView.savedOffset
    @State private var history: [(Date, CGFloat)] = []
    @State private var velocity: CGFloat = 0
    @State private var inertiaTask: Task<Void, Never>?
    @State private var box = WaterfallScrollBox(
        offset: WaterfallView.savedOffset)
    @State private var lastSize: CGSize = WaterfallView.savedSize
    // 转屏换算后短时间内不收滚动层回声：转屏时滚动层还停在
    // 旧位置，它报回来的旧 offset 会把刚换算好的新位置盖掉，
    // 横竖跟随就失效。等同步写回落稳再收。
    @State private var resizeSyncUntil = Date.distantPast

    /// iOS 26+ 用真滚动层喂系统折叠底栏；老系统自绘拖动
    private var usesSystemScroll: Bool {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) { return true }
#endif
        return false
    }

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let h = max(geo.size.height, 1)
            let cell = max(w / 4, 1)
            // 尺寸为 0 时 h/cell 是无穷大，Int() 直接崩，先钳住。
            // 屏幕外多备几行：倾斜后下方不留空，新行在屏外就
            // 摆好图，滑进来不闪。备太多行每帧重画几十格拖帧率。
            let rows = min(max(Int(ceil(h / cell)) + 8, 1), 40)
            ZStack {
                // 瀑布背景跟随系统：浅色日间浅底，深色黑底
                (colorScheme == .dark
                    ? Color.black
                    : Color(red: 0.92, green: 0.92, blue: 0.93))
                    .ignoresSafeArea()
                if usesSystemScroll {
                    // 看不见的真滚动层垫在墙下，拖墙即滚它，
                    // 系统底栏照图二折叠/展开
                    WaterfallScrollProxy(
                        offset: box.offset,
                        syncToken: scrollSyncToken,
                        onOffset: { new in
                            if Date() < resizeSyncUntil,
                               abs(new - box.offset) > 1 {
                                // 转屏旧位置回声，不收
                                return
                            }
                            guard abs(new - box.offset) > 0.01
                            else { return }
                            // 第一时间响应：滚动一报位置就
                            // 直接喂各列弹簧，不等状态重排
                            box.offset = new
                            Self.savedOffset = new
                            motion.setTarget(new)
                            let row = Int(new / cell)
                            if abs(row - box.lastPrefetchRow) >= 8 {
                                let forward =
                                    row >= box.lastPrefetchRow
                                box.lastPrefetchRow = row
                                prefetchCovers(
                                    start: (forward
                                            ? row : row - 60) * 4,
                                    count: 240, cell: cell)
                            }
                        },
                        onSettled: { new in
                            // 停稳才同步一次状态，
                            // 转屏/重建认这个位置
                            box.offset = new
                            offset = new
                            dragStart = new
                        })
                    .frame(width: w, height: h)
                }
                if songs.isEmpty {
                    Text(state.isSynced ? "暂无封面" : "同步歌单后，这里会出现封面")
                        .font(.system(size: 15))
                        .foregroundStyle(colorScheme == .dark ? .white.opacity(0.7) : .black.opacity(0.55))
                } else {
                    // 墙上下各多出 22% 屏高，倾斜后上下都不露边。
                    // 各列位置由 WaterfallMotion 按屏幕刷新步进
                    // （120Hz 屏 120 帧），依次跟随、依次缓停
                    HStack(alignment: .top, spacing: 0) {
                        let signature = state.selectedSources
                            .joined(separator: ",")
                        ForEach(0..<4, id: \.self) { col in
                            column(col, cell: cell, rows: rows,
                                   height: h, signature: signature)
                                .frame(width: cell)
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
                    },
                including: usesSystemScroll ? .none : .all
            )
            .onAppear {
                if lastSize.width > 0, lastSize != geo.size {
                    // 离屏期间转了屏：按右列锚点换算，不回顶
                    followResize(from: lastSize, to: geo.size)
                }
                lastSize = geo.size
                Self.savedSize = geo.size
                motion.snap(to: usesSystemScroll
                            ? box.offset : offset)
                record(offset)
                // 墙上封面提前进缓存，滑到哪图都在：
                // 先备前 240 首（60 行），滑着再往前备。
                Task { await API.prefetchPlayURLs(Array(songs.prefix(12))) }
                // 封面预备晚半秒、从当前行往后备：
                // 进墙第一下滑动先跑，预备不抢帧；
                // 以前一进来就 8 路下 240 张，第一滑就卡
                let startRow = Int((usesSystemScroll
                                    ? box.offset : offset) / cell)
                box.lastPrefetchRow = startRow
                prefetchCovers(start: startRow * 4, count: 240,
                               cell: cell, delay: 0.45)
            }
            // 单参数 onChange：两参数版是 iOS 17 API，部署目标 16 编不过
            .onDisappear {
                motion.stop()
                box.prefetchTask?.cancel()
                box.prefetchBusy = false
            }
            .onChange(of: offset) { newValue in
                Self.savedOffset = newValue
                if Date() < resizeSyncUntil {
                    // 转屏途中各列钉死同一位置，不许弹簧各追各的乱跑
                    motion.snap(to: newValue)
                } else {
                    // 主位置喂给各列弹簧：拖动依次跟、滑行依次缓停
                    motion.setTarget(newValue)
                }
                record(newValue)
                // 每滑过 8 行就往滑动方向提前备 240 首（60 行），
                // 快滑时图赶在格子进屏之前解好，又不每 2 行
                // 就起一批任务抢帧、把滑行拖顿
                let row = Int(newValue / cell)
                if abs(row - box.lastPrefetchRow) >= 8 {
                    let forward = row >= box.lastPrefetchRow
                    box.lastPrefetchRow = row
                    prefetchCovers(start: (forward ? row : row - 60) * 4,
                                   count: 240, cell: cell)
                }
            }
            // 横竖屏切换跟随：尺寸一变就按锚点换算位置，
            // 转屏动画中间的每一档尺寸都换算，锚点行号全程
            // 不变，来回转不跳、不重置、不漂移
            .onChange(of: geo.size) { newSize in
                followResize(from: lastSize, to: newSize)
                lastSize = newSize
            }
        }
        .ignoresSafeArea()
    }

    /// 照网页：位置按格子数记不按像素记。锚点以最右边一列
    /// 为准——竖屏取第 4.2 格处（右列错位 0.30 格，中心正好
    /// 落在第 5 行），横屏把同一行放到屏幕中间。墙上下各多
    /// 出 0.22 屏高，锚点换算要把这截算进去。历史位置、
    /// 拖动起点、惯性速度同比例换算，列依次跟随不断档。
    private func followResize(from old: CGSize, to new: CGSize) {
        guard old.width > 0, old.height > 0,
              new.width > 0, new.height > 0 else { return }
        let oldCell = old.width / 4
        let newCell = new.width / 4
        guard abs(oldCell - newCell) > 0.01
                || abs(old.height - new.height) > 0.5 else { return }
        let anchorOld = old.width > old.height
            ? old.height * 0.5 : oldCell * 4.2
        let anchorNew = new.width > new.height
            ? new.height * 0.5 : newCell * 4.2
        // 锚点处右列的行号（带小数），转屏前后保持同一个：
        // 行号 = (锚点 + 0.22 屏高 + offset) / 格子，照网页公式
        let current = usesSystemScroll ? box.offset : offset
        let q = (anchorOld + old.height * 0.22 + current) / oldCell
        let newOffset = q * newCell - anchorNew - new.height * 0.22
        let ratio = newCell / oldCell
        let shift = newOffset - current * ratio
        history = history.map { ($0.0, $0.1 * ratio + shift) }
        dragStart = dragStart * ratio + shift
        velocity *= ratio
        offset = newOffset
        box.offset = newOffset
        Self.savedOffset = newOffset
        Self.savedSize = new
        resizeSyncUntil = Date().addingTimeInterval(0.8)
        // 转屏各列直接钉到换算位置（错位靠渲染的 0.10 格），
        // 不用弹簧追：转屏动画每档尺寸都换算，弹簧硬度不同
        // 每列就自己乱跑。停稳后滑动依次跟随照旧。
        motion.snap(to: newOffset)
        scrollSyncToken += 1
    }

    private func record(_ value: CGFloat) {
        history.append((Date(), value))
        if history.count > 40 { history.removeFirst(history.count - 40) }
    }

    /// 提前把后面封面下好进内存+磁盘，和 CoverImage 同一条路：
    /// 本地有就解码进内存，没有才下并存磁盘。8 路并行。
    /// 解码到格子显示尺寸（×3）就够清，不解 600 大图：
    /// 内存装得下几百张不互相顶掉，滑动时也不现解码。
    /// 和格子共用同一份在途任务，同一张图不下两遍、解两遍。
    private func prefetchCovers(start: Int, count: Int, cell: CGFloat,
                                delay: Double = 0) {
        // 同一时间只备一批：以前每滑 8 行起一批 240 张，
        // 几批叠在一起下图解码，滑动被拖住。忙时跳过，
        // 下个 8 行还会再触发，不漏备。
        guard !songs.isEmpty, !box.prefetchBusy else { return }
        box.prefetchBusy = true
        let n = songs.count
        var seen = Set<String>()
        let list = (0..<count).compactMap { i -> Song? in
            let song = songs[((start + i) % n + n) % n]
            // 没选的源的封面不预备，格子自己按所选源匹配
            guard MusicSource.isEnabled(song.source) else { return nil }
            return seen.insert(song.cover).inserted ? song : nil
        }
        // 和格子自己的解码尺寸一模一样，下面共用同一份
        // 在途任务：以前两边记号不同，同一张封面预备和
        // 格子各下一遍、各解一遍，白抢一倍
        let maxPixel = min(max((cell - 8) * 3, 1), 1200)
        let disk = AppState.shared.coverCache
        box.prefetchTask = Task { @MainActor in
            if delay > 0 {
                try? await Task.sleep(
                    nanoseconds: UInt64(delay * 1_000_000_000))
                if Task.isCancelled {
                    box.prefetchBusy = false
                    return
                }
            }
            await withTaskGroup(of: Void.self) { group in
                var running = 0
                for song in list {
                    if Task.isCancelled { break }
                    // 4 路就够赶在格子进屏前，留一半力气给滑动
                    if running >= 4 {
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
                        if let hit = CoverMemory.cache.object(
                            forKey: key as NSString),
                           hit.size.width * hit.scale >= maxPixel * 0.9 {
                            return
                        }
                        _ = await CoverMemory.task(
                            for: key + "|\(Int(maxPixel))") {
                            await Task.detached(priority: .medium)
                            { () -> UIImage? in
                                let diskKey = "cover:" + key
                                var data = disk.data(for: diskKey)
                                if data == nil {
                                    var req = URLRequest(url: url)
                                    req.setValue(API.ua,
                                                 forHTTPHeaderField: "User-Agent")
                                    if let (rawData, resp) = try? await
                                        URLSession.shared.data(for: req),
                                       (resp as? HTTPURLResponse)?
                                        .statusCode == 200,
                                       let img = downsampledImage(
                                        data: rawData, maxPixel: 900),
                                       let jpg = img.jpegData(
                                        compressionQuality: 0.9) {
                                        data = jpg
                                        disk.store(data: jpg, for: diskKey)
                                    }
                                }
                                guard let data,
                                      let decoded = downsampledImage(
                                        data: data, maxPixel: maxPixel)
                                else { return nil }
                                CoverMemory.store(decoded, key: key)
                                return decoded
                            }.value
                        }.value
                    }
                }
            }
            box.prefetchBusy = false
        }
    }

    private func startInertia() {
        inertiaTask?.cancel()
        inertiaTask = Task { @MainActor in
            // 120Hz 步进：velocity 是每 60 帧的位移，拆成两步走。
            // 衰减照系统正常减速（每毫秒 0.998）：甩动后长距离
            // 自然滑行、慢慢停。旧衰减 0.9695 半秒就刹没了，
            // 快滑看着像急停。各列弹簧再依次缓停一截。
            while !Task.isCancelled, abs(velocity) > 0.05 {
                offset += velocity * 0.5
                dragStart = offset
                record(offset)
                velocity *= 0.9835
                try? await Task.sleep(nanoseconds: 8_333_333)
            }
        }
    }

    @ViewBuilder
    private func column(_ col: Int, cell: CGFloat, rows: Int,
                        height: CGFloat, signature: String) -> some View {
        // 四列都读弹簧位置，同一帧一起动；第 1 列弹簧
        // 最硬先动，不再直读手指位置一跳一跳地卡
        let colOff = motion.columns[col]
        // 每列错位 0.10 格；一框一歌，框带着歌走，滑出回收换歌
        let base = colOff / cell + CGFloat(col) * 0.10
        let firstRow = Int(floor(base)) - 1
        VStack(spacing: 0) {
            // 格子认绝对行号，不认位置：滑过一行时已有格子带着
            // 自己的图一起走，只新建进屏外那一行。以前认位置，
            // 每滑一行整列格子全换歌、全重载，黑格闪、图迟到。
            ForEach(firstRow..<(firstRow + rows), id: \.self) { row in
                let idx = songIndex(col: col, row: row)
                WaterfallCell(song: songs[idx], cell: cell, idx: idx,
                              sourceSignature: signature) {
                    // 点封面立刻播放，队列换成墙上这份，停在封面页
                    player.play(songs: songs, startAt: idx)
                    showPlayer = true
                }
                .equatable()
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

/// 瀑布一格。等值判断只看封面/尺寸/序号：滑动时墙每帧重排位置，
/// 格子内容没变就不重画，120 帧只动位置、不重建几十个格子。
private struct WaterfallCell: View, Equatable {
    let song: Song
    let cell: CGFloat
    let idx: Int
    let sourceSignature: String
    let onTap: () -> Void
    static func == (a: WaterfallCell, b: WaterfallCell) -> Bool {
        a.song.key == b.song.key && a.song.cover == b.song.cover
            && a.cell == b.cell && a.idx == b.idx
            && a.sourceSignature == b.sourceSignature
    }
    var body: some View {
        ZStack {
            // 解码到显示尺寸×3 就够清，不拿 600 大图拖内存和帧率；
            // 已缓存直接摆，新图下好才换上，不闪空、不串图
            SongCoverImage(song: song, size: cell - 8,
                           cornerRadius: (cell - 8) * 0.18, onDark: true,
                           minPixel: (cell - 8) * 3)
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
        .onTapGesture { onTap() }
    }
}

// MARK: - 横屏「空间」（照网页真 3D）
//
// 纯色背景，中间只一句当前歌词（前奏/没歌词显示歌名），整句
// 实心 900 粗体、不逐字、后面无遮罩。浅色苹果白 #F5F5F7 字
// 苹果黑 #1D1D1F，深色反转。单击暂停/播放（不出现图标），
// 纯色时左右滑切歌、下滑收起、上滑队列；双击浮现 60 张封面：
// 封面贴在以歌词为中心的圆柱内壁上 360° 围绕（半径 560、
// 透视 700，照网页），每张按所在角度真转身（侧面透视收窄、
// 背面整张藏起），乱序散布不重叠；上下左右滑整座空间绕歌词
// 旋转、封面跟手指走、歌词跟着倾斜，松手惯性+慢慢漂移；
// 双指缩放歌词封面一起等比；封面一直避让歌词、压字的推开淡出；
// 点封面切到那首；再双击退。不自动归位、没有体感。

struct SpacePlayerView: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    @Environment(\.colorScheme) private var scheme
    var onQueue: () -> Void = {}
    var onClose: () -> Void = {}

    struct Slot {
        var lon: Double      // 圆柱上的经度
        var y: Double        // 纵向位置
        var idx: Int         // 队列下标
    }

    @State private var coversShown = false
    @State private var show: CGFloat = 0        // 浮现进度 0~1
    @State private var angle: Double = 0        // 空间转角
    @State private var vel: Double = 0          // 度/秒
    @State private var driftDir: Double = 1
    @State private var sceneTiltX: Double = -3
    @State private var sceneTiltTo: Double = -3
    @State private var tiltY: Double = 0
    @State private var tiltX: Double = 0
    @State private var tiltZ: Double = 0
    @State private var zoom: CGFloat = 1
    @State private var zoomStart: CGFloat = 1
    @State private var slots: [Slot] = []
    @State private var lastTapAt = Date.distantPast
    @State private var lastCoverTapAt = Date.distantPast
    @State private var singleTapTask: Task<Void, Never>?
    @State private var loopTask: Task<Void, Never>?
    @State private var dragging = false
    @State private var lastDrag = CGSize.zero
    @State private var lastDragAt = Date()
    // 避让框平滑：换句时歌词宽高跳变，避让框跟着慢慢变，
    // 不然压字的封面一帧被推开/淡出、下一帧又回来，就是闪
    @State private var avoidHalfW: Double = 246
    @State private var avoidHalfH: Double = 62
    @State private var avoidTargetW: Double = 246
    @State private var avoidTargetH: Double = 62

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
        if let line = player.lyrics.last(where: { $0.time <= clock.time }),
           !line.text.isEmpty {
            return line.text
        }
        return player.current?.title ?? ""
    }
    /// 歌词避让框（照网页 offsetWidth/Height 一半 + 边距），
    /// 长句折行后按真行数算高，不再只算一行
    private func lyricBox(width: CGFloat) -> (Double, Double) {
        let fs = fontSize(currentText)
        let rawW = currentText.reduce(0.0) {
            $0 + ($1.isASCII ? 0.55 : 1)
        } * Double(fs)
        let maxW = min(Double(width) * 0.72, 740)
        let lines = max(1, min(3, Int(ceil(rawW / max(maxW, 1)))))
        let halfW = min(rawW, maxW) / 2 * 0.94 * Double(zoom) + 26
        let halfH = Double(fs) * 0.61 * Double(lines)
            * 0.94 * Double(zoom) + 22
        return (halfW, halfH)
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
                if show > 0.01 {
                    coverCylinder(geo)
                }
                // 中间一句歌词，歌词后面始终无封面（封面避让）
                Text(currentText)
                    .font(.system(size: fontSize(currentText), weight: .black))
                    .foregroundStyle(ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .frame(maxWidth: min(geo.size.width * 0.72, 740))
                    .scaleEffect((coversShown ? 0.94 : 1) * zoom)
                    .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0),
                                      perspective: 0.55)
                    .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0),
                                      perspective: 0.55)
                    .rotationEffect(.degrees(tiltZ))
                    .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onAppear {
                let box = lyricBox(width: geo.size.width)
                avoidTargetW = box.0; avoidTargetH = box.1
                avoidHalfW = box.0; avoidHalfH = box.1
            }
            .onChange(of: currentText) { _ in
                let box = lyricBox(width: geo.size.width)
                avoidTargetW = box.0; avoidTargetH = box.1
                if !coversShown { avoidHalfW = box.0; avoidHalfH = box.1 }
            }
            .onChange(of: zoom) { _ in
                let box = lyricBox(width: geo.size.width)
                avoidTargetW = box.0; avoidTargetH = box.1
            }
            .onTapGesture { handleTap() }
            .gesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { v in
                        guard coversShown else { return }
                        if !dragging {
                            dragging = true
                            lastDrag = .zero
                            lastDragAt = Date()
                            vel = 0
                        }
                        // 增量跟手：左右方向反过来，封面跟着手指走
                        let dx = v.translation.width - lastDrag.width
                        let dy = v.translation.height - lastDrag.height
                        lastDrag = v.translation
                        let dAng = Double(dx) * 0.22 - Double(dy) * 0.13
                        angle += dAng
                        let now = Date()
                        let dt = now.timeIntervalSince(lastDragAt)
                        if dt > 0.001 {
                            let inst = max(-150, min(150, dAng / dt))
                            vel = vel * 0.65 + inst * 0.35
                        }
                        lastDragAt = now
                        if abs(vel) > 4 { driftDir = vel > 0 ? 1 : -1 }
                        tiltY = min(max(Double(v.translation.width) * 0.18, -38), 38)
                        tiltX = min(max(Double(v.translation.height) * 0.14, -28), 28)
                        tiltZ = min(max(Double(v.translation.width
                            - v.translation.height) * 0.016, -8), 8)
                        sceneTiltTo = -3 + min(max(-Double(v.translation.height)
                            * 0.055, -16), 16)
                    }
                    .onEnded { v in
                        let dx = v.translation.width
                        let dy = v.translation.height
                        if !coversShown {
                            if abs(dx) >= 46, abs(dx) > abs(dy) {
                                if dx < 0 { player.next() } else { player.previous(force: true) }
                            } else if dy >= 70 { onClose() }
                            else if dy <= -70 { onQueue() }
                        }
                        dragging = false
                        lastDrag = .zero
                        // 松手惯性交给循环慢慢停、再漂移；倾斜回正
                        vel = max(-150, min(150, vel))
                        sceneTiltTo = -3
                        withAnimation(.easeOut(duration: 0.5)) {
                            tiltX = 0; tiltY = 0; tiltZ = 0
                        }
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        guard coversShown else { return }
                        // 双指缩放：歌词和封面一起等比，距离关系绑定
                        zoom = min(max(zoomStart * value, 0.72), 1.4)
                    }
                    .onEnded { _ in zoomStart = zoom }
            )
        }
        .ignoresSafeArea()
        .onDisappear { loopTask?.cancel() }
    }

    private func handleTap() {
        // 点封面切歌那一下不许再触发单击暂停/双击
        if Date().timeIntervalSince(lastCoverTapAt) < 0.45 { return }
        let now = Date()
        if now.timeIntervalSince(lastTapAt) < 0.32 {
            // 双击进、再双击退，不自动归位
            singleTapTask?.cancel()
            lastTapAt = .distantPast
            if coversShown {
                coversShown = false
                withAnimation(.easeInOut(duration: 0.55)) { show = 0; zoom = 1 }
                zoomStart = 1
                loopTask?.cancel()
            } else {
                buildSlots()
                avoidHalfW = avoidTargetW; avoidHalfH = avoidTargetH
                coversShown = true
                withAnimation(.easeOut(duration: 0.7)) { show = 1 }
                startLoop()
            }
            return
        }
        lastTapAt = now
        singleTapTask?.cancel()
        singleTapTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled else { return }
            player.toggle()   // 单击暂停/播放，不出现图标
        }
    }

    /// 惯性 + 漂移 + 场景倾斜回正，逐帧走（照网页 wallLoop）
    private func startLoop() {
        loopTask?.cancel()
        loopTask = Task { @MainActor in
            var last = Date()
            while !Task.isCancelled, coversShown {
                try? await Task.sleep(nanoseconds: 16_000_000)
                let now = Date()
                let dt = min(0.05, now.timeIntervalSince(last))
                last = now
                if !dragging {
                    vel *= exp(-dt * 2.3)
                    let drift = 6 * driftDir
                    vel += (drift - vel) * min(1, dt * 0.7)
                    angle += vel * dt
                    // 歌词轻轻晃出 3D 角度，不僵着
                    let t = now.timeIntervalSince1970
                    tiltY = sin(t / 0.95) * 7
                    tiltX = cos(t / 1.15) * 4
                    tiltZ = sin(t / 1.3) * 2.2
                    sceneTiltTo = -3 + sin(t / 1.4) * 2.6
                }
                sceneTiltX += (sceneTiltTo - sceneTiltX) * min(1, dt * 7)
                // 避让框慢慢跟上新句，封面推开/淡出都平滑不闪
                let ease = min(1, dt * 8)
                avoidHalfW += (avoidTargetW - avoidHalfW) * ease
                avoidHalfH += (avoidTargetH - avoidHalfH) * ease
                if abs(avoidTargetW - avoidHalfW) < 0.3 {
                    avoidHalfW = avoidTargetW
                }
                if abs(avoidTargetH - avoidHalfH) < 0.3 {
                    avoidHalfH = avoidTargetH
                }
            }
        }
    }

    /// 周围的歌随机排序摆满一圈；位置乱序散布、逐张验不重叠
    /// （照网页 wallScatterSlots：12 列 5 行分格打散再抖动）
    private func buildSlots() {
        let queue = player.queue
        guard !queue.isEmpty else { slots = []; return }
        var pool: [Int] = []
        var seen: Set<Int> = [player.index]
        var d = 1
        while pool.count < 60, d <= queue.count {
            for off in [d, -d] {
                if pool.count >= 60 { break }
                let qi = ((player.index + off) % queue.count + queue.count) % queue.count
                if !seen.contains(qi) { seen.insert(qi); pool.append(qi) }
            }
            d += 1
        }
        if pool.isEmpty { pool = [max(0, player.index)] }
        pool.shuffle()

        var cells: [(r: Int, c: Int)] = []
        for r in 0..<5 { for c in 0..<12 { cells.append((r, c)) } }
        cells.shuffle()
        let arcPerDeg = 560.0 * Double.pi / 180
        var placed: [(lon: Double, y: Double)] = []
        for cell in cells {
            var best = (lon: 0.0, y: 0.0)
            var bestD = -1.0
            for _ in 0..<200 {
                let lon = (Double(cell.c) + 0.5) * 30
                    + Double.random(in: -9...9)
                let y = -256 + Double(cell.r) * 128
                    + Double.random(in: -26...26)
                var minD = Double.infinity
                for o in placed {
                    var dl = abs(lon - o.lon).truncatingRemainder(dividingBy: 360)
                    if dl > 180 { dl = 360 - dl }
                    let dx = dl * arcPerDeg, dy = y - o.y
                    minD = min(minD, (dx * dx + dy * dy).squareRoot())
                }
                if minD > bestD { bestD = minD; best = (lon, y) }
                if minD >= 126 { break }
            }
            placed.append(best)
        }
        slots = placed.enumerated().map { i, s in
            Slot(lon: s.lon, y: s.y, idx: pool[i % pool.count])
        }
        angle = 0
        vel = 0
    }

    private struct CoverTile {
        var id: Int
        var song: Song
        var slot: Slot
        var px: Double
        var py: Double
        var persp: Double
        var tiE: CGFloat
        var fade: Double
        var facing: Double
    }

    // 每张封面的位置/淡出在普通函数里算好，ViewBuilder 里只摆图，
    // 不在闭包里赋值（赋值会被当成 View，编译不过）
    private func coverTiles(sceneScale: CGFloat, sceneAngle: Double,
                            lyricHalfW: Double,
                            lyricHalfH: Double) -> [CoverTile] {
        let k = show
        var tiles: [CoverTile] = []
        for (i, slot) in slots.enumerated() {
            guard player.queue.indices.contains(slot.idx) else { continue }
            let song = player.queue[slot.idx]
            let ti: CGFloat = max(0, min(1, k * 1.45
                - (slots.count > 1
                   ? CGFloat(i) / CGFloat(slots.count - 1) : 0) * 0.45))
            let tiE: CGFloat = 1 - pow(1 - ti, 3)
            let radius = 560.0 + Double(1 - tiE) * 300
            let ang = (slot.lon + sceneAngle) * Double.pi / 180
            let facing = cos(ang)          // 1 正面远处、-1 背后
            // 透视 700：正面封面在圆柱远端小，侧面近、大
            let persp = 700.0 / (700.0 + radius * max(0, facing))
            var px = -radius * sin(ang) * persp * Double(sceneScale)
            var py = slot.y * persp * Double(sceneScale)
            py *= cos(sceneTiltX * Double.pi / 180)
            // 避让歌词：压到字的沿离开中心方向推开并淡出
            var fade = 1.0
            if facing > -0.02 {
                let tileHalf = 56 * persp * Double(sceneScale)
                let overX = lyricHalfW + tileHalf - abs(px)
                let overY = lyricHalfH + tileHalf - abs(py)
                if overX > 0, overY > 0 {
                    var dirX = px, dirY = py * 1.6
                    let len = (dirX * dirX + dirY * dirY).squareRoot()
                    if len < 8 {
                        dirX = sin(ang) > 0 ? -1 : 1
                        dirY = slot.y >= 0 ? 0.45 : -0.45
                    } else { dirX /= len; dirY /= len }
                    let exitX = abs(dirX) > 0.02
                        ? ((dirX > 0 ? lyricHalfW + tileHalf
                            : -(lyricHalfW + tileHalf)) - px) / dirX
                        : Double.infinity
                    let exitY = abs(dirY) > 0.02
                        ? ((dirY > 0 ? lyricHalfH + tileHalf
                            : -(lyricHalfH + tileHalf)) - py) / dirY
                        : Double.infinity
                    let push = max(0, min(exitX, exitY))
                    px += dirX * push
                    py += dirY * push
                    // 淡出走平滑曲线，进出避让区不跳
                    let depth = max(0, min(1, min(overX, overY) / 52))
                    fade = 1 - depth * depth * (3 - 2 * depth)
                }
            }
            // 两侧转到背面时慢慢淡没，不在边缘突然消失；
            // 60 张一直都在、不进出视图，不然身份一换图就闪
            let edge = max(0, min(1, (facing + 0.02) / 0.14))
            fade *= edge * edge * (3 - 2 * edge)
            tiles.append(CoverTile(id: i, song: song, slot: slot,
                                   px: px, py: py, persp: persp,
                                   tiE: tiE, fade: fade,
                                   facing: facing))
        }
        return tiles
    }

    @ViewBuilder
    private func coverCylinder(_ geo: GeometryProxy) -> some View {
        let cx = geo.size.width / 2
        let cy = geo.size.height / 2
        let k = show
        let kE: CGFloat = 1 - pow(1 - k, 3)
        let sceneScale = (0.9 + 0.1 * kE) * zoom
        let sceneAngle = angle - 26 * Double(1 - kE)
        // 歌词范围用平滑后的避让框，换句不跳
        let lyricHalfW = avoidHalfW
        let lyricHalfH = avoidHalfH
        let tiles = coverTiles(sceneScale: sceneScale,
                               sceneAngle: sceneAngle,
                               lyricHalfW: lyricHalfW,
                               lyricHalfH: lyricHalfH)
        ZStack {
            ForEach(tiles, id: \.id) { tile in
                SongCoverImage(song: tile.song, size: 112,
                               cornerRadius: 14, onDark: true,
                               minPixel: 336)
                    .shadow(color: .black.opacity(0.22),
                            radius: 17, y: 8)
                    // 真转身：按所在经度绕 Y 轴转，侧面收窄
                    .rotation3DEffect(
                        .degrees(tile.slot.lon + sceneAngle),
                        axis: (x: 0, y: 1, z: 0), perspective: 0.35)
                    .rotation3DEffect(
                        .degrees(tile.slot.y > 0 ? 9 : -9),
                        axis: (x: 1, y: 0, z: 0), perspective: 0.35)
                    .scaleEffect(CGFloat(tile.persp) * sceneScale)
                    .opacity(Double(tile.tiE) * tile.fade)
                    .position(x: cx + CGFloat(tile.px),
                              y: cy + CGFloat(tile.py))
                    .zIndex(tile.facing)
                    .allowsHitTesting(tile.facing > 0.25
                                      && tile.fade > 0.5)
                    .onTapGesture {
                        if tile.facing > 0.25, tile.fade > 0.5,
                           tile.slot.idx != player.index {
                            lastCoverTapAt = Date()
                            singleTapTask?.cancel()
                            player.jump(to: tile.slot.idx)
                        }
                    }
            }
        }
        .frame(width: geo.size.width, height: geo.size.height)
        .clipped()
        .opacity(Double(kE))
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

/// 蒙太奇专辑取色缓存：色先备好、记下来，打开第一帧就是
/// 专辑色。以前底色初始写死第一版默认红，打开后才异步取色
/// 再渐变过去，每次打开都先闪一下红。
enum MontageColorCache {
    struct Entry {
        var r: Double
        var g: Double
        var b: Double
        var darkText: Bool {
            func lin(_ c: Double) -> Double {
                c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            // 相对亮度 > 0.179 用黑字，否则白字
            return 0.2126 * lin(r) + 0.7152 * lin(g)
                + 0.0722 * lin(b) > 0.179
        }
        var color: Color { Color(red: r, green: g, blue: b) }
    }

    static let fallback = Entry(r: 0.91, g: 0, b: 0.05)  // #E8000D
    private static let defaultsKey = "montageCoverColorsV2"
    private static var memory: [String: Entry] = [:]
    private static var loaded = false
    private static var last: Entry?
    private static let lock = NSLock()

    private static func ensureLoadedLocked() {
        guard !loaded else { return }
        loaded = true
        let saved = UserDefaults.standard
            .dictionary(forKey: defaultsKey) as? [String: [Int]] ?? [:]
        for (k, v) in saved where v.count == 3 {
            memory[k] = Entry(r: Double(v[0]) / 255,
                              g: Double(v[1]) / 255,
                              b: Double(v[2]) / 255)
        }
    }

    static func cached(cover: String) -> Entry? {
        guard !cover.isEmpty else { return nil }
        let key = CoverMemory.normalize(cover)
        lock.lock(); defer { lock.unlock() }
        ensureLoadedLocked()
        return memory[key]
    }

    /// 上一首的色：新歌色还没备好时先垫着，不闪红
    static var lastEntry: Entry? {
        lock.lock(); defer { lock.unlock() }
        return last
    }

    static func store(cover: String, entry: Entry) {
        guard !cover.isEmpty else { return }
        let key = CoverMemory.normalize(cover)
        lock.lock()
        ensureLoadedLocked()
        memory[key] = entry
        last = entry
        if memory.count > 600 {
            for k in Array(memory.keys.prefix(memory.count - 500))
            where k != key {
                memory.removeValue(forKey: k)
            }
        }
        let saved = memory.mapValues {
            [Int(($0.r * 255).rounded()), Int(($0.g * 255).rounded()),
             Int(($0.b * 255).rounded())]
        }
        lock.unlock()
        UserDefaults.standard.set(saved, forKey: defaultsKey)
    }

    /// 打开前同步拿色：记下的色直接用；没记过但封面已在
    /// 内存/本地的，当场算好记下。都不走网络、不等异步，
    /// 第一帧就是专辑色。封面还没下到的返回 nil。
    static func seed(cover: String) -> Entry? {
        if let hit = cached(cover: cover) { return hit }
        guard !cover.isEmpty else { return nil }
        let key = CoverMemory.normalize(cover)
        var img = CoverMemory.cache.object(forKey: key as NSString)
        if img == nil,
           let file = AppState.shared.coverCache
               .peekURL(for: "cover:" + key),
           let data = try? Data(contentsOf: file) {
            img = downsampledImage(data: data, maxPixel: 48)
        }
        guard let img, let entry = entry(from: img) else { return nil }
        store(cover: cover, entry: entry)
        return entry
    }

    /// 切歌时后台先备色（只用本地封面，不另外下图）：
    /// 转到蒙太奇时色已经记好了。
    static func prewarm(cover: String) {
        guard !cover.isEmpty, cached(cover: cover) == nil else { return }
        Task.detached(priority: .utility) { _ = seed(cover: cover) }
    }

    /// 24×24 采样取主色，面积为主、鲜艳略加权（照网页 redDominant）
    static func entry(from img: UIImage) -> Entry? {
        guard let cg = img.cgImage else { return nil }
        let w = 24, h = 24
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &pixels, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var buckets: [Int: (n: Double, r: Double, g: Double, b: Double)] = [:]
        for i in 0..<(w * h) {
            if pixels[i * 4 + 3] < 200 { continue }
            let r = Double(pixels[i * 4])
            let g = Double(pixels[i * 4 + 1])
            let b = Double(pixels[i * 4 + 2])
            // 中心加权：封面主体色在中间，边缘大片底色
            // （如上粉下黄的黄）不该抢走发光色
            let cx = Double(i % w) / Double(w - 1) - 0.5
            let cy = Double(i / w) / Double(h - 1) - 0.5
            let weight = max(0.35, 1.7 - 2.2 * (cx * cx + cy * cy))
            let bucket = (Int(r) >> 5) << 6 | (Int(g) >> 5) << 3
                | (Int(b) >> 5)
            var e = buckets[bucket] ?? (0, 0, 0, 0)
            e.n += weight; e.r += r * weight
            e.g += g * weight; e.b += b * weight
            buckets[bucket] = e
        }
        var best: (r: Double, g: Double, b: Double)?
        var bestScore = -1.0
        for e in buckets.values {
            let r = e.r / e.n, g = e.g / e.n, b = e.b / e.n
            let mx = max(r, g, b), mn = min(r, g, b)
            let sat = mx > 0 ? (mx - mn) / mx : 0
            // 鲜艳色明显加权，灰白黑压低
            let score = e.n * (0.30 + 1.25 * sat)
            if score > bestScore { bestScore = score; best = (r, g, b) }
        }
        guard let best else { return nil }
        return Entry(r: best.r / 255, g: best.g / 255, b: best.b / 255)
    }
}

struct MontagePlayerView: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    var onQueue: () -> Void = {}
    var onClose: () -> Void = {}
    @State private var bgColor: Color
    @State private var darkText: Bool
    /// 当前底色是哪张封面的（归一地址），对上了就不重取
    @State private var colorCoverKey: String

    init(initialCover: String = "",
         onQueue: @escaping () -> Void = {},
         onClose: @escaping () -> Void = {}) {
        self.onQueue = onQueue
        self.onClose = onClose
        // 第一帧就摆专辑色：缓存色/本地封面当场算，不先摆红。
        // 没封面才红底；封面还没下到先垫上一首的色（没有就
        // 深色），取到再渐变过去，全程不闪默认红。
        if initialCover.isEmpty {
            _bgColor = State(initialValue: MontageColorCache.fallback.color)
            _darkText = State(initialValue: true)
            _colorCoverKey = State(initialValue: "")
        } else if let entry = MontageColorCache.seed(cover: initialCover) {
            _bgColor = State(initialValue: entry.color)
            _darkText = State(initialValue: entry.darkText)
            _colorCoverKey = State(
                initialValue: CoverMemory.normalize(initialCover))
        } else if let last = MontageColorCache.lastEntry {
            _bgColor = State(initialValue: last.color)
            _darkText = State(initialValue: last.darkText)
            _colorCoverKey = State(initialValue: "")
        } else {
            _bgColor = State(initialValue: Color(red: 0.07, green: 0.07,
                                                 blue: 0.08))
            _darkText = State(initialValue: false)
            _colorCoverKey = State(initialValue: "")
        }
    }
    // clock 0.5 秒才跳一次，逐词蹦出要靠锚点往前推时间，
    // 不然几个词挤在同一拍一起蹦（网页是逐帧跟唱）。
    @State private var anchorTime: Double = 0
    @State private var anchorDate = Date()

    private var currentLine: LyricLine? {
        // 蒙太奇歌词提前 0.2 秒：整句和逐词都早一拍
        player.lyrics.last { $0.time <= clock.time + 0.2 }
    }
    private var lineEnd: Double {
        guard let line = currentLine,
              let i = player.lyrics.firstIndex(where: { $0.seq == line.seq }),
              i + 1 < player.lyrics.count else {
            return (currentLine?.time ?? 0) + 4
        }
        return player.lyrics[i + 1].time
    }

    // MARK: 拆词（照网页 redSegment + redMergeToks）
    //
    // 先用系统分词（和网页 Intl.Segmenter 同源），分不出来
    // 用网页那份词表兜底，再按网页规矩并碎词。旧版三字一刀
    // 切，全是三四字同档大小，看着就是整句一样大居中。

    struct Tok {
        var text: String
        var index: Int   // 在原句里的字位置，逐字时间靠它对
    }

    private static let dict: Set<String> = Set(
        ("跨越 四季 为了 找到 喜欢 夜空 最亮 少年 维持 烦恼 漫长 季节 我们 你们 他们 她们 自己 慢慢 走散 能不能 一首歌 时间 可爱 女人 月亮 代表 朋友 一生 一起 那些 日子 不再 一句话 一辈子 红尘 来去 一场 天涯 何处 芳草 只想 在一起 不一样 后来 总算 学会 如何 可惜 早已 消失 人海 积蓄 漂洋 过海 愿意 忘记 姓名 就算 一秒 停留 世界 不可惜 爱情 梦想 心里 眼里 天空 大海 远方 故事 曾经 现在 明天 昨天 今天 永远 幸福 快乐 悲伤 眼泪 微笑 拥抱 温暖 孤单 寂寞 思念 等待 离开 回来 出现 消失 变成 知道 明白 相信 希望 觉得 以为 还是 或者 因为 所以 但是 如果 虽然 已经 正在 可以 应该 需要 想要 能够 不能 不要 没有 不是 什么 怎么 为什么 哪里 这里 那里 时候 地方 样子 声音 阳光 月光 星星 云朵 雨水 雪花 春天 夏日 秋天 冬天 清晨 黄昏 夜晚 凌晨 城市 街道 房间 窗外 门口 路口 车站 机场 海边 山顶 河边 桥上 灯火 人群 少女 孩子 母亲 父亲 老师 学生 歌手 演员 英雄 青春 年华 岁月 时光 记忆 回忆 往事 前尘 旧梦 新歌 老歌 情歌 旋律 节奏 歌声 舞台 掌声 鲜花 玫瑰 百合 牡丹 梅花 桃花 樱花 枫叶 落叶 飞鸟 蝴蝶 蜜蜂 蜻蜓 猫咪 小狗 骏马 雄鹰 鲸鱼 海豚 彩虹 闪电 雷声 风雨 雪山 草原 沙漠 森林 湖泊 岛屿 港湾 码头 灯塔 帆船 火车 飞机 汽车 单车 地铁 咖啡 奶茶 啤酒 红酒 蛋糕 糖果 巧克力 草莓 西瓜 苹果 香蕉 葡萄 柠檬 蜂蜜 牛奶 面包 米饭 面条 饺子 包子 火锅 烧烤 中国 一个 流泪 独自 天亮 心太软")
            .split(separator: " ").map(String.init))

    private static func isCJK(_ ch: Character) -> Bool {
        ch.unicodeScalars.first.map { (0x4E00...0x9FFF).contains($0.value) } ?? false
    }
    private static func isWordChar(_ ch: Character) -> Bool {
        ch.isLetter || ch.isNumber
    }

    /// 词表兜底拆词（照网页 redSegFallback）
    private static func dictSegment(_ text: String) -> [Tok] {
        let chars = Array(text)
        var out: [Tok] = []
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if ch.isASCII && isWordChar(ch) {
                var j = i + 1
                while j < chars.count,
                      (chars[j].isASCII && isWordChar(chars[j]))
                        || chars[j] == "'" || chars[j] == "’" || chars[j] == "-" {
                    j += 1
                }
                out.append(Tok(text: String(chars[i..<j]), index: i))
                i = j
                continue
            }
            if isCJK(ch) {
                var hit = ""
                var n = min(4, chars.count - i)
                while n >= 2 {
                    let w = String(chars[i..<(i + n)])
                    if dict.contains(w) { hit = w; break }
                    n -= 1
                }
                if !hit.isEmpty {
                    out.append(Tok(text: hit, index: i))
                    i += hit.count
                } else {
                    out.append(Tok(text: String(ch), index: i))
                    i += 1
                }
                continue
            }
            i += 1
        }
        return out
    }

    /// 系统分词（照网页 Segmenter 优先）；分不碎就退词表
    private static func segment(_ text: String) -> [Tok] {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        tokenizer.setLanguage(.simplifiedChinese)
        var out: [Tok] = []
        for range in tokenizer.tokens(for: text.startIndex..<text.endIndex) {
            let piece = String(text[range])
            guard piece.contains(where: { isWordChar($0) }) else { continue }
            let idx = text.distance(from: text.startIndex, to: range.lowerBound)
            out.append(Tok(text: piece, index: idx))
        }
        let cjkCount = text.filter { isCJK($0) }.count
        if out.count <= 1 && cjkCount > 4 { return dictSegment(text) }
        return out.isEmpty ? dictSegment(text) : out
    }

    /// 并碎词（照网页 redMergeToks：代词组拆开、单字实词并、
    /// 助词贴回、只/最/不/没 贴向后、介词贴代词）
    private static func mergeToks(_ toks: [Tok]) -> [Tok] {
        var arr: [Tok] = []
        for tk in toks {
            let t = Array(tk.text)
            if t.count == 2, "我你他她".contains(t[0]),
               "我你他她它在为和跟对给".contains(t[1]) {
                arr.append(Tok(text: String(t[0]), index: tk.index))
                arr.append(Tok(text: String(t[1]), index: tk.index + 1))
                continue
            }
            if t.count >= 3, "我你他她".contains(t[0]),
               "我你他她它".contains(t[t.count - 1]), t[t.count - 1] != "们" {
                arr.append(Tok(text: String(t[0]), index: tk.index))
                arr.append(Tok(text: String(t[1..<(t.count - 1)]),
                               index: tk.index + 1))
                arr.append(Tok(text: String(t[t.count - 1]),
                               index: tk.index + t.count - 1))
                continue
            }
            arr.append(tk)
        }
        let keep = "我你他她它谁能会要想愿敢肯就也都还又再才很太真更最只不没别在为和与跟对从到把被让给向往朝是有的了着地得呢吗吧啊呀哦嗯里中上下前后内外"
        var out: [Tok] = []
        var i = 0
        while i < arr.count {
            let a = arr[i]
            if i + 1 < arr.count {
                let b = arr[i + 1]
                if a.text.count == 1, b.text.count == 1,
                   let ac = a.text.first, let bc = b.text.first,
                   isCJK(ac), isCJK(bc),
                   !keep.contains(ac), !keep.contains(bc) {
                    out.append(Tok(text: a.text + b.text, index: a.index))
                    i += 2
                    continue
                }
            }
            out.append(a)
            i += 1
        }
        arr = out
        out = []
        for tk in arr {
            if tk.text.count == 1, var prev = out.last {
                let t = tk.text
                let tc = Array(t)[0]
                if "了着过地得的里中".contains(tc),
                   (!"我你他她它".contains(prev.text) || prev.text.count > 1) {
                    prev.text += t
                    out[out.count - 1] = prev
                    continue
                }
                if !keep.contains(tc), prev.text.count == 2,
                   let first = prev.text.first, "一这那每哪".contains(first) {
                    prev.text += t
                    out[out.count - 1] = prev
                    continue
                }
                if !keep.contains(tc), let last = prev.text.last,
                   "太很更最真".contains(last), prev.text.count <= 3 {
                    prev.text += t
                    out[out.count - 1] = prev
                    continue
                }
                if !keep.contains(tc),
                   (prev.text == "怎么" || prev.text == "什么") {
                    prev.text += t
                    out[out.count - 1] = prev
                    continue
                }
            }
            out.append(tk)
        }
        arr = out
        out = []
        i = 0
        while i < arr.count {
            let a = arr[i]
            if i + 1 < arr.count {
                let b = arr[i + 1]
                if a.text.count == 1, let ac = a.text.first,
                   "只最不没".contains(ac),
                   a.text.count + b.text.count <= 4,
                   let bc = b.text.first, isCJK(bc) {
                    out.append(Tok(text: a.text + b.text, index: a.index))
                    i += 2
                    continue
                }
                if a.text.count == 1, let ac = a.text.first,
                   "为和对跟给".contains(ac),
                   ["我", "你", "他", "她", "它",
                    "我们", "你们", "他们", "她们"].contains(b.text) {
                    out.append(Tok(text: a.text + b.text, index: a.index))
                    i += 2
                    continue
                }
            }
            out.append(a)
            i += 1
        }
        return out
    }

    static func tokens(_ text: String) -> [Tok] {
        let toks = mergeToks(segment(text))
        if !toks.isEmpty { return toks }
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? [] : [Tok(text: trimmed, index: 0)]
    }

    /// 每词蹦出时间：有逐字时间取词组首字时间；
    /// 没有把一句时间按词长分给每个词（照网页 redTokens）
    private func tokenTimes(_ toks: [Tok], line: LyricLine?,
                            start: Double, span: Double) -> [Double] {
        guard let line else { return toks.map { _ in -1 } }  // 前奏歌名全显
        if line.words.count > 1 {
            var offs: [Int] = []
            var full = 0
            for w in line.words { offs.append(full); full += w.text.count }
            return toks.map { tk in
                var t = start
                for (j, off) in offs.enumerated() {
                    if off <= tk.index { t = line.words[j].start } else { break }
                }
                return t
            }
        }
        let total = max(toks.reduce(0) { $0 + max(1, $1.text.count) }, 1)
        var acc = 0
        return toks.map { tk in
            defer { acc += max(1, tk.text.count) }
            return start + span * Double(acc) / Double(total)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let line = currentLine
            let text = line?.text ?? player.current?.title ?? ""
            let toks = Self.tokens(text)
            let start = line?.time ?? 0
            let span = min(max(lineEnd - start, 0.8), 9)
            ZStack(alignment: .bottomLeading) {
                bgColor.ignoresSafeArea()
                // 网页同款极轻明暗：中间微亮、边缘微暗 + 轻暗角
                RadialGradient(
                    colors: [.white.opacity(0.10), .clear,
                             .black.opacity(0.10)],
                    center: UnitPoint(x: 0.5, y: 0.42),
                    startRadius: 0,
                    endRadius: max(geo.size.width, geo.size.height) * 0.75)
                    .ignoresSafeArea()
                RadialGradient(
                    colors: [.clear, .black.opacity(0.16)],
                    center: .center,
                    startRadius: min(geo.size.width, geo.size.height) * 0.55,
                    endRadius: max(geo.size.width, geo.size.height) * 0.72)
                    .ignoresSafeArea()
                wordBlock(toks: toks, line: line, start: start,
                          span: span, geo: geo)
                    .frame(width: geo.size.width, height: geo.size.height)
                if let song = player.current {
                    Text("\(song.title) — \(song.artist)".uppercased())
                        .font(.system(size: 13, weight: .heavy))
                        .tracking(1.8)
                        .foregroundStyle(darkText
                            ? Color.black.opacity(0.72)
                            : Color.white.opacity(0.78))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: geo.size.width * 0.6,
                               alignment: .leading)
                        .padding(.leading, geo.size.width * 0.05)
                        .padding(.bottom, geo.size.height * 0.045)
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
            .onChange(of: clock.time) { newTime in
                anchorTime = newTime
                anchorDate = Date()
            }
            .onChange(of: player.isPlaying) { _ in
                anchorTime = clock.time
                anchorDate = Date()
            }
            .onAppear {
                anchorTime = clock.time
                anchorDate = Date()
            }
        }
        .ignoresSafeArea()
    }

    /// 词大小照网页 vh 分档 + 哈希错落：重点短词巨大
    private func wordSize(_ word: String, h1: Double, h2: Double,
                          vh: CGFloat) -> CGFloat {
        let len = word.count
        if len <= 2 && h1 > 0.62 { return vh * CGFloat(21 + h2 * 7) }
        if len <= 4 && h1 > 0.35 { return vh * CGFloat(13 + h2 * 5) }
        if len <= 7 { return vh * CGFloat(8.5 + h2 * 3.5) }
        return vh * CGFloat(6 + h2 * 2.5)
    }

    private func montageHash(_ n: Int) -> Double {
        let x = sin(Double(n) * 127.1 + 311.7) * 43758.5453
        return x - floor(x)
    }

    /// 量整句包围盒（真字体量宽 + 上下错位 + 过冲余量），
    /// 镜头缩放/游走都收进安全边距，整句永远在屏内（照网页）
    private func measure(toks: [Tok], seq: Int, geo: GeometryProxy)
        -> (bboxW: CGFloat, bboxH: CGFloat, safeW: CGFloat, safeH: CGFloat) {
        let vh = geo.size.height / 100
        let mx = max(30, geo.size.width * 0.05)
        let safeW = geo.size.width - mx * 2
        let safeH = geo.size.height
            - max(16, geo.size.height * 0.05)
            - max(36, geo.size.height * 0.10)
        let spacingX = vh * 2.2
        let spacingY = vh * 0.6
        var rowW: CGFloat = 0
        var rowH: CGFloat = 0
        var bboxW: CGFloat = 0
        var totalH: CGFloat = 0
        for (i, tk) in toks.enumerated() {
            let h1 = montageHash(seq * 37 + i * 11 + 3)
            let h2 = montageHash(seq * 53 + i * 17 + 7)
            let size = wordSize(tk.text, h1: h1, h2: h2, vh: vh)
            let wide = tk.text.count >= 4 && tk.text.count <= 7 && h2 > 0.72
            let font = UIFont.systemFont(ofSize: size, weight: .black)
            var w = (tk.text.uppercased() as NSString)
                .size(withAttributes: [.font: font]).width
            if wide { w += size * 0.42 * CGFloat(tk.text.count) }
            // 行高 .98 + 上下错位 dy 全程 + 蹦出过冲 1.07
            let h = (size * 0.98 + abs(h2 - 0.5) * 5 * vh) * 1.07
            if rowW > 0 && rowW + spacingX + w > safeW {
                bboxW = max(bboxW, rowW)
                totalH += rowH + spacingY
                rowW = w
                rowH = h
            } else {
                rowW += (rowW > 0 ? spacingX : 0) + w
                rowH = max(rowH, h)
            }
        }
        bboxW = max(bboxW, rowW)
        totalH += rowH
        return (max(bboxW, 1), max(totalH, 1), safeW, safeH)
    }

    @ViewBuilder
    private func wordBlock(toks: [Tok], line: LyricLine?,
                           start: Double, span: Double,
                           geo: GeometryProxy) -> some View {
        let vh = geo.size.height / 100
        let seq = line?.seq ?? 0
        // 每句对齐轮换：左/右/居中（照网页 idx%3，前奏居中）
        let align: MontageFlowLayout.Align = {
            guard line != nil else { return .center }
            switch seq % 3 {
            case 1: return .trailing
            case 2: return .center
            default: return .leading
            }
        }()
        let times = tokenTimes(toks, line: line, start: start, span: span)
        let m = measure(toks: toks, seq: seq, geo: geo)
        // 逐帧跟唱 + 镜头：句内进度推近、横移、轻转，
        // 幅度按剩余空隙收窄，整句不出安全边距（照网页 redCamTarget）
        TimelineView(.animation(minimumInterval: 1.0 / 120.0)) { ctx in
            // 提前 0.2 秒 + 120 帧逐帧推时间，衔接自然
            let now = (player.isPlaying
                ? anchorTime + ctx.date.timeIntervalSince(anchorDate)
                : clock.time) + 0.2
            let p: Double = {
                guard line != nil else {
                    let first = player.lyrics.first?.time ?? 4
                    return min(1, max(0, now / max(1, first)))
                }
                return min(1, max(0, (now - start) / max(span, 0.01)))
            }()
            let dir: Double = seq % 2 == 1 ? -1 : 1
            let camR = dir * (0.35 - p * 0.7)
            let rad = camR * .pi / 180
            let bwR = m.bboxW * abs(cos(rad)) + m.bboxH * abs(sin(rad))
            let bhR = m.bboxW * abs(sin(rad)) + m.bboxH * abs(cos(rad))
            let fitS = min(m.safeW / bwR, m.safeH / bhR)
            let wantS = 1.015 + p * 0.04 + (seq % 3 == 0 ? 0.012 : 0)
            let camS = min(CGFloat(wantS), fitS * CGFloat(0.97 + 0.03 * p))
            let slackX = max(0, (m.safeW - camS * bwR) / 2)
            let slackY = max(0, (m.safeH - camS * bhR) / 2)
            let camX = min(max(dir * (0.8 - p * 1.6) / 100 * geo.size.width,
                               -slackX * 0.8), slackX * 0.8)
            let camY = min(max((0.5 - p) * 1.2 / 100 * geo.size.height,
                               -slackY * 0.8), slackY * 0.8)
            MontageFlowLayout(align: align,
                              spacingX: vh * 2.2, spacingY: vh * 0.6) {
                ForEach(Array(toks.enumerated()), id: \.offset) { i, tk in
                    // 120 帧逐帧衔接：词到点前 0.12 秒
                    // 淡入放大，不一帧硬蹦
                    let reveal = min(1, max(0,
                        (now - (times[i] - 0.12)) / 0.12))
                    let ease = reveal * reveal * (3 - 2 * reveal)
                    let h1 = montageHash(seq * 37 + i * 11 + 3)
                    let h2 = montageHash(seq * 53 + i * 17 + 7)
                    let size = wordSize(tk.text, h1: h1, h2: h2, vh: vh)
                    let wide = tk.text.count >= 4 && tk.text.count <= 7
                        && h2 > 0.72
                    Text(tk.text.uppercased())
                        .font(.system(size: size, weight: .black))
                        .tracking(wide ? size * 0.42 : -size * 0.015)
                        .foregroundStyle(darkText
                            ? Color(red: 0.02, green: 0.02, blue: 0.02)
                            : Color(red: 0.96, green: 0.96, blue: 0.97))
                        .lineLimit(1)
                        .fixedSize()
                        .offset(y: (h2 - 0.5) * 5 * vh)
                        .rotationEffect(.degrees((h1 - 0.5) * 3),
                                        anchor: UnitPoint(x: 0.5, y: 0.6))
                        .opacity(ease)
                        .scaleEffect(CGFloat(0.55 + 0.45 * ease),
                                     anchor: UnitPoint(x: 0.5, y: 0.6))
                }
            }
            .padding(.horizontal, max(30, geo.size.width * 0.05))
            .frame(width: geo.size.width, height: geo.size.height)
            .scaleEffect(camS)
            .rotationEffect(.degrees(camR))
            .offset(x: camX, y: camY)
        }
    }

    private func applyColor(_ entry: MontageColorCache.Entry,
                            coverKey: String, animated: Bool) {
        colorCoverKey = coverKey
        if animated {
            withAnimation(.easeInOut(duration: 0.65)) {
                bgColor = entry.color
                darkText = entry.darkText
            }
        } else {
            bgColor = entry.color
            darkText = entry.darkText
        }
    }

    private func loadColor() async {
        // Apple 资料库封面没有网址，图在本地，照样取色
        guard let song = player.current, !song.cover.isEmpty,
              API.webURL(song.cover) != nil
                || AppleDirect.isLibraryCover(song.cover) else {
            // 真没封面才回退红底
            colorCoverKey = ""
            withAnimation(.easeInOut(duration: 0.65)) {
                bgColor = MontageColorCache.fallback.color
                darkText = true
            }
            return
        }
        let coverKey = CoverMemory.normalize(song.cover)
        // 打开时已同步摆好这张的色，不重取、不渐变、不闪
        if colorCoverKey == coverKey { return }
        // 记下的色/本地封面当场算：切歌也直接是新专辑色，
        // 中间不经过默认红
        if let entry = MontageColorCache.seed(cover: song.cover) {
            applyColor(entry, coverKey: coverKey, animated: true)
            return
        }
        // 封面还没下到：底色先留着现在的，下好算好再渐变；
        // 下不到才回退红底
        let key = "cover:" + coverKey
        let disk = AppState.shared.coverCache
        let data = await Task.detached(priority: .utility) { () -> Data? in
            if let d = disk.data(for: key) { return d }
            if AppleDirect.isLibraryCover(song.cover) {
                return AppleDirect.libraryCoverData(ref: song.cover)
            }
            guard let url = API.webURL(song.cover),
                  let (raw, resp) = try? await URLSession.shared.data(from: url),
                  (resp as? HTTPURLResponse)?.statusCode == 200,
                  let img = downsampledImage(data: raw, maxPixel: 1200),
                  let jpg = img.jpegData(compressionQuality: 0.9)
            else { return nil }
            disk.store(data: jpg, for: key)
            return jpg
        }.value
        guard player.current?.key == song.key else { return }
        guard let data,
              let img = downsampledImage(data: data, maxPixel: 48),
              let entry = MontageColorCache.entry(from: img) else {
            applyColor(MontageColorCache.fallback, coverKey: "",
                       animated: true)
            return
        }
        MontageColorCache.store(cover: song.cover, entry: entry)
        applyColor(entry, coverKey: coverKey, animated: true)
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
        localPlaylists[i].nameAt = Date().timeIntervalSince1970
        persist(); pushCloud(allowEmpty: true)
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
        // 各平台分享链接：Spotify/Apple Music/QQ/酷狗/
        // 汽水/波点，抓公开页歌名+歌手，再认准同一首导入
        if trimmed.contains("open.spotify.com")
            || trimmed.contains("music.apple.com")
            || trimmed.contains("y.qq.com")
            || trimmed.contains("kugou.com")
            || trimmed.contains("qishui")
            || trimmed.contains("bodian")
            || trimmed.contains("kuwo.cn") {
            progress("正在打开链接…")
            let parsed = await Self.fetchLinkTracks(trimmed)
            guard !parsed.items.isEmpty else {
                return "链接没认出来，换个链接试试"
            }
            var found: [Song] = []
            var done = 0
            var idx = 0
            while idx < parsed.items.count {
                let chunk = Array(parsed.items[
                    idx..<min(idx + 6, parsed.items.count)])
                let results = await withTaskGroup(
                    of: (Int, Song?).self) { group in
                    for (j, item) in chunk.enumerated() {
                        group.addTask {
                            (j, await self.resolveImport(
                                title: item.0, artist: item.1))
                        }
                    }
                    var slots = Array<Song?>(
                        repeating: nil, count: chunk.count)
                    for await (j, song) in group { slots[j] = song }
                    return slots
                }
                for song in results.compactMap({ $0 }) {
                    if !found.contains(where: {
                        $0.key == song.key
                    }) { found.append(song) }
                }
                done += chunk.count
                progress("正在导入：\(done)/\(parsed.items.count)")
                idx += 6
            }
            guard !found.isEmpty else {
                return "没找到能导入的歌"
            }
            let pl = LocalPlaylist(
                id: UUID().uuidString,
                name: parsed.name.isEmpty ? "导入歌单" : parsed.name,
                songs: found)
            localPlaylists.append(pl)
            persist(); pushCloud()
            return "导入好了：\(pl.name) \(found.count)/\(parsed.items.count) 首"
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

    /// 各平台分享链接抓歌名+歌手：Spotify 走 embed 页，
    /// Apple Music/QQ/酷狗/汽水/波点/酷我抓公开页里
    /// 嵌的歌名歌手对。只读公开页，不用账号。
    static func fetchLinkTracks(
        _ text: String
    ) async -> (name: String, items: [(String, String)]) {
        guard let range = text.range(
            of: "https?://[^\\s]+",
            options: .regularExpression) else { return ("", []) }
        var link = String(text[range])
        if link.contains("open.spotify.com") && !link.contains("/embed/") {
            link = link.replacingOccurrences(
                of: "open.spotify.com/",
                with: "open.spotify.com/embed/")
        }
        guard let url = URL(string: link) else { return ("", []) }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15",
                     forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 12
        var html = ""
        do {
            let result = try await URLSession.shared.data(for: req)
            html = String(data: result.0, encoding: .utf8) ?? ""
        } catch {
            return ("", [])
        }
        if html.isEmpty { return ("", []) }
        func unescape(_ s: String) -> String {
            var out = s
            let table: [(String, String)] = [
                ("\\u0026", "&"), ("\\u0027", "'"),
                ("\\/", "/"), ("&amp;", "&"),
                ("&quot;", "\""), ("&#39;", "'")]
            for pair in table {
                out = out.replacingOccurrences(of: pair.0, with: pair.1)
            }
            return out.trimmingCharacters(in: .whitespaces)
        }
        func pairs(_ pattern: String) -> [(String, String)] {
            var out: [(String, String)] = []
            guard let regex = try? NSRegularExpression(pattern: pattern) else {
                return out
            }
            let ns = html as NSString
            let matches = regex.matches(
                in: html,
                range: NSRange(location: 0, length: ns.length))
            for m in matches {
                if m.numberOfRanges < 3 { continue }
                let r1 = m.range(at: 1)
                let r2 = m.range(at: 2)
                if r1.location == NSNotFound { continue }
                let title = unescape(ns.substring(with: r1))
                var artist = ""
                if r2.location != NSNotFound {
                    artist = unescape(ns.substring(with: r2))
                }
                if title.isEmpty { continue }
                out.append((title, artist))
            }
            return out
        }
        var name = ""
        if let r = html.range(of: "<title[^>]*>([^<]+)</title>",
                              options: .regularExpression) {
            name = unescape(String(html[r]).replacingOccurrences(
                of: "<[^>]+>", with: "",
                options: .regularExpression))
            let suffixes = [" - Spotify", " | Spotify",
                            " - Apple Music", " | Apple Music"]
            for suffix in suffixes {
                if name.hasSuffix(suffix) {
                    name = String(name.dropLast(suffix.count))
                }
            }
        }
        var items = pairs(
            "\\\"title\\\":\\\"([^\\\"]+)\\\",\\\"subtitle\\\":\\\"([^\\\"]*)\\\"")
        if items.count > 1 {
            let first = items[0]
            if first.1 == "Spotify" || first.0 == name {
                items.removeFirst()
            }
        }
        if items.isEmpty {
            items = pairs(
                "\\\"name\\\":\\\"([^\\\"]+)\\\",\\\"artistName\\\":\\\"([^\\\"]*)\\\"")
        }
        if items.isEmpty {
            items = pairs(
                "\\\"songname\\\":\\\"([^\\\"]+)\\\"[^}]*?\\\"singername\\\":\\\"([^\\\"]*)\\\"")
        }
        if items.isEmpty {
            items = pairs(
                "\\\"songName\\\":\\\"([^\\\"]+)\\\"[^}]*?\\\"artistName\\\":\\\"([^\\\"]*)\\\"")
        }
        var seen = Set<String>()
        var deduped: [(String, String)] = []
        for item in items {
            let key = item.0 + "|" + item.1
            if seen.insert(key).inserted {
                deduped.append(item)
            }
        }
        return (name, Array(deduped.prefix(500)))
    }

    /// 导入认歌：各选中音源依次认，歌名本体+歌手对上才算，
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
        for source in ["netease", "qq", "kugou", "qishui",
                       "bodian", "apple"]
        where MusicSource.isEnabled(source) {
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
                Text("粘贴歌单文字，或各平台分享链接（网易云/QQ/酷狗/汽水/波点/Apple Music/Spotify）")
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
            .background(G.bg)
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
//
// Siri 以前不可用的原因：工程开发语言是英文，包里登记的
// 中文说法被标成英文（locale: en），中文 Siri 对不上。
// 现在 Info.plist 开发语言改 zh-Hans，加 zh-Hans/en 两份
// AppShortcuts.strings，每次启动 updateAppShortcutParameters
// 按当前包名重新登记（自签重签改包名也不丢）。
//
// 还没通的真因（真机截图「不支持」）：「用 Mof Music
// 播放…」这种说法先被 Siri 自带的媒体指令抢走，它去查
// 这个 App 支不支持 SiriKit 媒体播放（INPlayMediaIntent），
// 没接就回「不支持」，根本轮不到 App Shortcuts。而
// SiriKit 的 Siri 权限免费 Apple ID 签不出来（付费才有），
// 自签这条路走不通。所以说法换成媒体指令抢不走的：
// 点歌 / 换一首 / 我喜欢的音乐（不带「播放」），旧说法
// 留着不删。另外一句点歌的歌名只能是系统提前知道的
// （suggestedEntities），以前现拉推荐、慢了就空，任意
// 歌名 Siri 认不出；现在喂最近播放+Mof歌单+我喜欢
// 缓存的本地歌，播新歌就重新登记。任意歌名走「点歌」
// 说法，Siri 问一句再答歌名搜。

struct PlayPauseIntent: AppIntent {
    static var title: LocalizedStringResource = "播放或暂停"
    static var openAppWhenRun = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    @MainActor func perform() async throws -> some IntentResult {
        // 还没播过歌时「播放」直接播我喜欢，不点个空让 Siri 报不可用
        if AppState.shared.player.current == nil {
            _ = try? await PlayLikedIntent().perform()
        } else {
            AppState.shared.player.toggle()
        }
        return .result()
    }
}

struct NextSongIntent: AppIntent {
    static var title: LocalizedStringResource = "下一首"
    static var openAppWhenRun = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    @MainActor func perform() async throws -> some IntentResult {
        if AppState.shared.player.queue.isEmpty {
            _ = try? await PlayLikedIntent().perform()
        } else {
            AppState.shared.player.next()
        }
        return .result()
    }
}

struct PreviousSongIntent: AppIntent {
    static var title: LocalizedStringResource = "上一首"
    static var openAppWhenRun = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    @MainActor func perform() async throws -> some IntentResult {
        if AppState.shared.player.queue.isEmpty {
            _ = try? await PlayLikedIntent().perform()
        } else {
            AppState.shared.player.previous(force: true)
        }
        return .result()
    }
}

struct PlayLikedIntent: AppIntent {
    static var title: LocalizedStringResource = "播放我喜欢的音乐"
    static var openAppWhenRun = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let state = AppState.shared
        // 同步过的我喜欢优先：先摆本机缓存，没缓存就现拉整单，
        // 冷启动从 Siri / 长按菜单进来也能真播，不拿推荐冒充
        if let pl = state.likedPlaylist {
            if let cached = PlaylistCache.cached("pl-\(pl.id)"),
               !cached.songs.isEmpty {
                state.player.play(songs: cached.songs, startAt: 0)
                return .result(dialog: "正在播放我喜欢的音乐")
            }
            let fetched = await API.playlistSongs(id: pl.id)
            if !fetched.songs.isEmpty {
                PlaylistCache.save(key: "pl-\(pl.id)", name: fetched.name,
                                   cover: fetched.cover, songs: fetched.songs)
                state.player.play(songs: fetched.songs, startAt: 0)
                return .result(dialog: "正在播放我喜欢的音乐")
            }
        }
        if let songs = state.localPlaylists.first?.songs, !songs.isEmpty {
            state.player.play(songs: songs, startAt: 0)
            return .result(dialog: "正在播放 Mof 歌单")
        }
        let songs = await API.recommendSongs()
        if !songs.isEmpty {
            state.player.play(songs: songs, startAt: 0)
            return .result(dialog: "正在播放推荐歌曲")
        }
        return .result(dialog: "暂时没有可播放的歌曲")
    }
}

struct SearchPlayIntent: AppIntent {
    static var title: LocalizedStringResource = "搜歌播放"
    static var description = IntentDescription(
        "搜一首歌并播放。说歌名，或者歌名加歌手。")
    static var openAppWhenRun = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    @Parameter(title: "歌曲", requestValueDialog: IntentDialog("想听什么歌？"))
    var query: String?

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        var q = (query ?? "").trimmingCharacters(in: .whitespaces)
        if q.isEmpty {
            // 没带歌名就让 Siri 真问一句，答完接着搜，不是回一句就结束
            q = try await $query.requestValue()
                .trimmingCharacters(in: .whitespaces)
        }
        guard !q.isEmpty else {
            return .result(dialog: "没听清歌名")
        }
        // 三个源一起搜，不排队；以前只搜网易云、空了才搜酷我，
        // 慢不说，第一首还常常是翻唱版
        async let netease = API.search(q, source: "netease", timeout: 8)
        async let kuwo = API.search(q, source: "kuwo", timeout: 8)
        async let qq = API.search(q, source: "qq", timeout: 8)
        let buckets = await [netease, kuwo, qq]
        var seen = Set<String>()
        var merged: [Song] = []
        for bucket in buckets {
            for song in bucket where seen.insert(song.key).inserted {
                merged.append(song)
            }
        }
        guard !merged.isEmpty else {
            return .result(dialog: "没找到《\(q)》")
        }
        // 最像的那首排第一：歌名/歌手对得上优先，
        // Live/DJ/Remix/翻唱/伴奏没点名要就不先播
        let ranked = merged.enumerated().sorted { a, b in
            let sa = Self.score(song: a.element, query: q)
            let sb = Self.score(song: b.element, query: q)
            return sa != sb ? sa > sb : a.offset < b.offset
        }.map(\.element)
        AppState.shared.player.play(songs: ranked, startAt: 0)
        let first = ranked[0]
        return .result(dialog: "正在播放 \(first.artist) 的《\(first.title)》")
    }

    static func score(song: Song, query: String) -> Int {
        let q = query.lowercased().replacingOccurrences(of: " ", with: "")
        let title = song.title.lowercased().replacingOccurrences(of: " ", with: "")
        let artist = song.artist.lowercased().replacingOccurrences(of: " ", with: "")
        var score = 0
        if title == q { score += 100 }
        else if title.contains(q) || q.contains(title) { score += 60 }
        if artist.contains(q) || q.contains(artist) { score += 40 }
        // 查询里同时有歌名和歌手时，两边都对上再加分
        if q.contains(title), q.contains(artist) { score += 50 }
        for marker in ["live", "dj", "remix", "翻唱", "伴奏", "cover"] {
            if title.contains(marker), !q.contains(marker) { score -= 30 }
        }
        // 酷我优先的规矩照旧：同分时酷我排前面（体验最快）
        if song.source == "kuwo" { score += 2 }
        return score
    }
}

/// Siri 一句点歌：「用 Mof Music 播放可爱女人」直接说歌名，
/// 不用先唤起再答第二句。Siri 拿说出的名字来这里搜，
/// 搜到的歌存一份，选中哪首就播哪首。
struct SongEntity: AppEntity {
    var id: String          // Song.key
    var title: String
    var artist: String
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "歌曲")
    static var defaultQuery = SongEntityQuery()
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(artist)")
    }
}

struct SongEntityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [SongEntity] {
        let stored = Self.storedSongs()
        return identifiers.compactMap { id in
            stored[id].map { SongEntity(id: $0.key, title: $0.title,
                                         artist: $0.artist) }
        }
    }

    func entities(matching string: String) async throws -> [SongEntity] {
        let q = string.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        async let netease = API.search(q, source: "netease", timeout: 8)
        async let kuwo = API.search(q, source: "kuwo", timeout: 8)
        async let qq = API.search(q, source: "qq", timeout: 8)
        let buckets = await [netease, kuwo, qq]
        var seen = Set<String>()
        var merged: [Song] = []
        for bucket in buckets {
            for song in bucket where seen.insert(song.key).inserted {
                merged.append(song)
            }
        }
        let ranked = merged.enumerated().sorted { a, b in
            let sa = SearchPlayIntent.score(song: a.element, query: q)
            let sb = SearchPlayIntent.score(song: b.element, query: q)
            return sa != sb ? sa > sb : a.offset < b.offset
        }.map(\.element)
        Self.storeSongs(ranked)
        return ranked.prefix(10).map {
            SongEntity(id: $0.key, title: $0.title, artist: $0.artist)
        }
    }

    func suggestedEntities() async throws -> [SongEntity] {
        // 一句点歌的歌名只能是这里提前喂给系统的。以前现拉
        // 推荐（联网慢/失败就空），她歌单里的歌 Siri 一个都
        // 认不出。现在只喂本地已有的：最近播放、Mof歌单、
        // 我喜欢缓存前段，不联网、立刻有。播了新歌会重新
        // 登记（onSongPlayed 里 updateAppShortcutParameters）。
        // AppState 在主线程，系统问歌名时切回主线程读
        let picked: [Song] = await MainActor.run {
            let state = AppState.shared
            var songs: [Song] = []
            var seen = Set<String>()
            func add(_ list: [Song]) {
                for song in list where seen.insert(song.key).inserted {
                    songs.append(song)
                }
            }
            add(state.recent)
            add(state.localPlaylists.first?.songs ?? [])
            add(state.favorites)
            if let pl = state.likedPlaylist,
               let cached = PlaylistCache.cached("pl-\(pl.id)") {
                add(Array(cached.songs.prefix(80)))
            }
            return Array(songs.prefix(60))
        }
        Self.storeSongs(picked)
        return picked.map {
            SongEntity(id: $0.key, title: $0.title, artist: $0.artist)
        }
    }

    private static let storeKey = "siriSongEntitiesV1"
    static func storedSongs() -> [String: Song] {
        guard let data = UserDefaults.standard.data(forKey: storeKey),
              let dict = try? JSONDecoder().decode([String: Song].self,
                                                   from: data)
        else { return [:] }
        return dict
    }
    static func storeSongs(_ songs: [Song]) {
        var dict = storedSongs()
        for song in songs { dict[song.key] = song }
        if dict.count > 200 {
            dict = Dictionary(uniqueKeysWithValues:
                songs.map { ($0.key, $0) })
        }
        if let data = try? JSONEncoder().encode(dict) {
            UserDefaults.standard.set(data, forKey: storeKey)
        }
    }
}

struct PlaySongIntent: AppIntent {
    static var title: LocalizedStringResource = "播放歌曲"
    static var description = IntentDescription("播放指定歌曲。")
    static var openAppWhenRun = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    @Parameter(title: "歌曲")
    var song: SongEntity

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        if let stored = SongEntityQuery.storedSongs()[song.id] {
            AppState.shared.player.play(songs: [stored], startAt: 0)
            return .result(dialog: "正在播放 \(stored.artist) 的《\(stored.title)》")
        }
        // 存的那份没了就按歌名歌手再搜一次，认准同一首
        let q = "\(song.title) \(song.artist)"
        let results = try await SongEntityQuery().entities(matching: q)
        if let first = results.first,
           let stored = SongEntityQuery.storedSongs()[first.id] {
            AppState.shared.player.play(songs: [stored], startAt: 0)
            return .result(dialog: "正在播放 \(stored.artist) 的《\(stored.title)》")
        }
        return .result(dialog: "没找到《\(song.title)》")
    }
}

struct MofShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        // 带「播放/放/听」的说法会被 Siri 自带媒体指令抢走，
        // 查不到 SiriKit 媒体支持就回「不支持」。每项都加
        // 抢不走的说法（点歌/换一首/不带播放），旧说法保留。
        AppShortcut(intent: PlayPauseIntent(),
                    phrases: ["用 \(.applicationName) 播放或暂停",
                              "在 \(.applicationName) 播放",
                              "用 \(.applicationName) 暂停",
                              "\(.applicationName) 继续听",
                              "用 \(.applicationName) 继续",
                              "\(.applicationName) 停一下"],
                    shortTitle: "播放或暂停", systemImageName: "playpause.fill")
        AppShortcut(intent: NextSongIntent(),
                    phrases: ["用 \(.applicationName) 下一首",
                              "在 \(.applicationName) 切歌",
                              "\(.applicationName) 换一首",
                              "用 \(.applicationName) 换歌"],
                    shortTitle: "下一首", systemImageName: "forward.fill")
        AppShortcut(intent: PreviousSongIntent(),
                    phrases: ["用 \(.applicationName) 上一首",
                              "\(.applicationName) 前一首",
                              "用 \(.applicationName) 回上一首"],
                    shortTitle: "上一首", systemImageName: "backward.fill")
        AppShortcut(intent: PlayLikedIntent(),
                    phrases: ["用 \(.applicationName) 播放我喜欢的音乐",
                              "在 \(.applicationName) 播我喜欢的",
                              "用 \(.applicationName) 放我喜欢的音乐",
                              "\(.applicationName) 我喜欢的音乐",
                              "用 \(.applicationName) 点我喜欢的音乐",
                              "\(.applicationName) 来我喜欢的"],
                    shortTitle: "播放我喜欢的音乐", systemImageName: "heart.fill")
        AppShortcut(intent: SearchPlayIntent(),
                    phrases: ["用 \(.applicationName) 搜歌播放",
                              "在 \(.applicationName) 点歌",
                              "用 \(.applicationName) 放一首歌",
                              "用 \(.applicationName) 播放一首歌",
                              "\(.applicationName) 点歌",
                              "用 \(.applicationName) 点一首",
                              "\(.applicationName) 找一首歌"],
                    shortTitle: "搜歌播放", systemImageName: "magnifyingglass")
        AppShortcut(intent: PlaySongIntent(),
                    phrases: ["用 \(.applicationName) 播放 \(\.$song)",
                              "在 \(.applicationName) 放 \(\.$song)",
                              "用 \(.applicationName) 听 \(\.$song)",
                              "\(.applicationName) 点 \(\.$song)",
                              "用 \(.applicationName) 点 \(\.$song)"],
                    shortTitle: "播放歌曲", systemImageName: "music.note")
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
    @State private var showEdit = false
    @State private var showExport = false
    @State private var query = ""

    private var playlist: LocalPlaylist? {
        state.localPlaylists.first { $0.id == playlistId }
    }
    private var songs: [Song] {
        playlist.map { state.sortedSongs($0) } ?? []
    }

    var body: some View {
        // 过滤结果一次算好，列表和定位钮共用，不重复扫
        let found = playlistFiltered(songs, query: query)
        ScrollViewReader { proxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                // 歌单页顶部左对齐：封面、名字、首数、播放全部靠左
                VStack(alignment: .leading, spacing: 10) {
                    // 大图在上、歌单名在下；自定义封面优先
                    LocalCoverImage(playlistId: playlistId,
                                    fallbackURL: playlist?.songs.first?.cover ?? "", size: 180)
                    Text(playlist?.name ?? "Mof歌单")
                        .font(.title3.bold()).foregroundStyle(G.ink)
                        .lineLimit(2).multilineTextAlignment(.leading)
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
                        .padding(.horizontal, 18)
                    }
                    .tint(G.ink)
                    .systemGlassButton(prominent: true).disabled(songs.isEmpty)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 14).padding(.bottom, 6)
                if !songs.isEmpty {
                    SystemSearchBar(text: $query,
                                    placeholder: "搜索歌单内歌曲",
                                    onSubmit: { query = $0 },
                                    onClear: { query = "" })
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .padding(.horizontal, -8)
                        .padding(.bottom, 8)
                }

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
                        ForEach(Array(found.enumerated()), id: \.offset) { i, pair in
                            let song = pair.1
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
                            if i < found.count - 1 {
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
                    if found.isEmpty {
                        Text("歌单里没找到")
                            .font(.subheadline).foregroundStyle(G.inkSoft)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                    } else {
                        SongCardList(
                            songs: found.map(\.1),
                            playlistMenu: true,
                            showPlayer: $showPlayer,
                            onTapIndex: { i in
                                player.play(songs: songs,
                                            startAt: found[i].0)
                                showPlayer = true
                            })
                    }
                }
                Color.clear.frame(height: 56)
            }
            .padding(.horizontal, 16)
        }
        // 歌单内搜索：滑动列表就收起输入法
        .scrollDismissesKeyboard(.immediately)
        // 滑动等其他输入：左滑打开的下一首自动回弹折叠
        .modifier(SwipeNextScrollCloseModifier())
        // 定位钮位置固定：按屏底算位置，不跟播放控件展开/折叠跳
        .overlay {
            GeometryReader { geo in
                if !selecting, let key = player.current?.key,
                   found.contains(where: { $0.1.key == key }) {
                    LocateCurrentButton {
                        if let i = found.firstIndex(
                            where: { $0.1.key == key }) {
                            NotificationCenter.default.post(
                                name: .mofLocateSongRow, object: i)
                            DispatchQueue.main.asyncAfter(
                                deadline: .now() + 0.08) {
                                withAnimation(.easeInOut(duration: 0.35)) {
                                    proxy.scrollTo(i, anchor: .center)
                                }
                            }
                        }
                    }
                    .position(x: geo.size.width - 28 - 24,
                              y: geo.size.height
                                  + geo.safeAreaInsets.bottom
                                  - 181 - 24)
                }
            }
        }
        // 定位钮不被输入法顶起：键盘弹起这页不跟着抬
        .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .background(G.bg)
        .iosGlassBack {
            Menu {
                Button { player.play(songs: songs, startAt: 0); showPlayer = true } label: {
                    Label("播放全部", systemImage: "play.fill")
                }
                Button {
                    if player.mode != .shuffle { player.setMode(.shuffle) }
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
                Button { showEdit = true } label: {
                    Label("编辑", systemImage: "pencil")
                }
                Button { showExport = true } label: {
                    Label("导出歌单", systemImage: "square.and.arrow.up")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(G.ink)
            }
            .accessibilityLabel("更多")
        }
        .sheet(isPresented: $showEdit) {
            // 编辑和新建同一页：大封面选图、标题输入、X/勾
            NewPlaylistSheet(editingId: playlistId,
                             initialName: playlist?.name ?? "",
                             fallbackCover: playlist?.songs.first?.cover ?? "")
                .environmentObject(state)
                .environmentObject(state.player)
                .environmentObject(state.player.clock)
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
    var active: Bool = true
    var dimOpacity: Double = 0.34
    var inactiveOpacity: Double = 0.38
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    // 进度时钟 0.5 秒才报一次真时间，逐字靠锚点往后推：
    // 每次真时间到了记下锚，帧里用锚+流逝时间算唱到哪，
    // 和蒙太奇一个做法，不然逐字半秒一跳、不流畅
    @State private var anchorTime: Double = 0
    @State private var anchorDate = Date()
    var body: some View {
        // 当前句按屏幕刷新率逐帧刷（ProMotion 120 帧，
        // Info.plist 已放开 60 帧上限）；非当前句/暂停不刷。
        // 当前和非当前用同一个视图，换句不切换视图类型，
        // 不然换句那一下新旧字交叉淡入淡出，部分字短暂消失
        TimelineView(.animation(minimumInterval: nil,
                                paused: !active || !player.isPlaying)) { ctx in
            let now = active && player.isPlaying
                ? anchorTime + ctx.date.timeIntervalSince(anchorDate)
                : clock.time
            Text(attributed(now: now))
                .font(.system(size: size, weight: weight))
                .multilineTextAlignment(alignment)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onAppear {
            anchorTime = clock.time
            anchorDate = Date()
        }
        .onChange(of: clock.time) { newTime in
            // 真时间每 0.5 秒校准一次：直接换锚，推算时间
            // 比真时间快一点时扫亮会往回跳一小格。偏差小
            // 就只朝真时间靠拢三分之一，几轮收敛，扫亮
            // 只往前走；拉进度大跳偏差大，直接落位。
            let predicted = anchorTime
                + Date().timeIntervalSince(anchorDate)
            if player.isPlaying, abs(newTime - predicted) < 0.35 {
                anchorTime = predicted + (newTime - predicted) / 3
            } else {
                anchorTime = newTime
            }
            anchorDate = Date()
        }
        .onChange(of: player.isPlaying) { _ in
            anchorTime = clock.time
            anchorDate = Date()
        }
    }
    /// 平滑阶梯：起止两头慢、中间快，扫亮边缘不硬切
    private func smooth(_ x: Double) -> Double {
        let t = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }
    private func attributed(now: Double) -> AttributedString {
        var out = AttributedString()
        for word in line.words {
            if !active {
                // 非当前句整行一个颜色；逐字自带颜色会盖住外层，
                // 这里直接给网页色，不然已播/未播会近纯白
                var part = AttributedString(word.text)
                part.foregroundColor = .white.opacity(inactiveOpacity)
                out += part
                continue
            }
            // 照 MelismaKit 的逐字扫亮细节自己写：亮度在
            // 字内从左到右扫过去，边缘羽化跨约一个半字，
            // 不是整词一起变亮。英文长词逐字母扫，中文
            // 一字一词时相邻字交叉淡入，不跳字。
            let chars = Array(word.text)
            let count = max(chars.count, 1)
            let wordProgress: Double = word.duration > 0
                ? min(max((now - word.start) / word.duration, 0), 1)
                : (now >= word.start ? 1 : 0)
            // 长音（一个字/词拖 0.9 秒以上）慢慢上浮，
            // 唱完落回原位；只挪基线不改字号，不重新折行。
            // 没有长音数据就不编，时长就是现成逐字数据。
            let lift: CGFloat = word.duration >= 0.9
                ? CGFloat(sin(Double.pi * wordProgress)) * size * 0.07
                : 0
            for (i, ch) in chars.enumerated() {
                var part = AttributedString(String(ch))
                let p: Double
                if word.duration > 0 {
                    let local = (now - word.start)
                        / word.duration * Double(count)
                    p = smooth((local - Double(i) + 0.2) / 1.4)
                } else {
                    p = now >= word.start ? 1 : 0
                }
                // 没唱到的照网页：经典 .34，极简 .48
                part.foregroundColor = .white.opacity(
                    dimOpacity + (1 - dimOpacity) * p)
                if lift > 0.01 { part.baselineOffset = lift }
                out += part
            }
        }
        return out
    }
}


// MARK: - SiriKit 媒体全套
//
// Siri 自带媒体指令送进来的四个：播放、搜索、添加、喜欢/不喜欢。
// 播放认歌名优先、xxx的歌认知名歌手，和应用内语音同一套规矩
// （走 VoiceCommand）。Siri 权限免费 Apple ID 签不出来，
// 自签包可能送不进来；代码全接好，付费证书签就能通，
// 免费自签还有 App Shortcuts 和应用内长按语音。

#if false
final class SiriMediaHandler: NSObject,
    INPlayMediaIntentHandling,
    INSearchForMediaIntentHandling,
    INAddMediaIntentHandling,
    INUpdateMediaAffinityIntentHandling {

    private func mediaItem(_ song: Song) -> INMediaItem {
        INMediaItem(
            identifier: song.key,
            title: song.title,
            type: .song,
            artwork: API.webURL(song.cover).map { INImage(url: $0) },
            artist: song.artist)
    }

    /// 媒体搜索拼成一句话：歌手+歌名 / 专辑 / 歌名
    private func queryText(_ search: INMediaSearch?) -> String {
        guard let search else { return "" }
        var parts: [String] = []
        if let artist = search.artistName, !artist.isEmpty {
            parts.append(artist)
        }
        if let name = search.mediaName, !name.isEmpty {
            parts.append(name)
        }
        if parts.isEmpty, let album = search.albumName {
            parts.append(album)
        }
        return parts.joined(separator: " ")
    }

    private func searchSongs(_ query: String) async -> [Song] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return [] }
        async let kuwo = API.search(q, source: "kuwo", timeout: 8)
        async let netease = API.search(q, source: "netease", timeout: 8)
        async let qq = API.search(q, source: "qq", timeout: 8)
        let buckets = await [kuwo, netease, qq]
        var seen = Set<String>()
        var merged: [Song] = []
        for bucket in buckets {
            for song in bucket where seen.insert(song.key).inserted {
                merged.append(song)
            }
        }
        let ranked = merged.enumerated().sorted { a, b in
            let sa = SearchPlayIntent.score(song: a.element, query: q)
            let sb = SearchPlayIntent.score(song: b.element, query: q)
            return sa != sb ? sa > sb : a.offset < b.offset
        }.map(\.element)
        SongEntityQuery.storeSongs(ranked)
        return ranked
    }

    private func songsFor(items: [INMediaItem]?,
                          search: INMediaSearch?) async -> [Song] {
        if let items, !items.isEmpty {
            let stored = SongEntityQuery.storedSongs()
            let found = items.compactMap {
                $0.identifier.flatMap { stored[$0] }
            }
            if !found.isEmpty { return found }
            let titles = items.compactMap { $0.title }
                .joined(separator: " ")
            if !titles.isEmpty { return await searchSongs(titles) }
        }
        return await searchSongs(queryText(search))
    }

    // MARK: 播放

    func resolveMediaItems(
        for intent: INPlayMediaIntent,
        with completion: @escaping @Sendable (
            [INPlayMediaMediaItemResolutionResult]) -> Void) {
        if let items = intent.mediaItems, !items.isEmpty {
            completion(.successes(with: items))
            return
        }
        let query = queryText(intent.mediaSearch)
        if query.isEmpty {
            completion(.successes(with: []))
            return
        }
        Task {
            let songs = await self.searchSongs(query)
            if songs.isEmpty {
                completion([.unsupported(forReason: .notExplicitlyBeingSought)])
            } else {
                completion(.successes(
                    with: songs.prefix(10).map { self.mediaItem($0) }))
            }
        }
    }


    func handle(intent: INPlayMediaIntent,
                completion: @escaping @Sendable (INPlayMediaIntentResponse) -> Void) {
        let items = intent.mediaItems
        let search = intent.mediaSearch
        let shuffle = intent.playShuffled
        let repeatMode = intent.playbackRepeatMode
        Task { @MainActor in
            let state = AppState.shared
            if shuffle == true {
                state.player.setMode(.shuffle)
            } else if repeatMode == .one {
                state.player.setMode(.single)
            } else if repeatMode == .all {
                state.player.setMode(.sequence)
            }
            let songs = await self.songsFor(items: items, search: search)
            if !songs.isEmpty {
                state.player.play(songs: songs, startAt: 0)
                completion(INPlayMediaIntentResponse(
                    code: .handleInApp, userActivity: nil))
                return
            }
            // 没带歌名：有当前歌就继续播，没有播我喜欢
            if state.player.current != nil {
                if !state.player.isPlaying { state.player.toggle() }
                completion(INPlayMediaIntentResponse(
                    code: .handleInApp, userActivity: nil))
                return
            }
            _ = try? await PlayLikedIntent().perform()
            completion(INPlayMediaIntentResponse(
                code: state.player.current == nil
                    ? .failure : .handleInApp,
                userActivity: nil))
        }
    }

    // MARK: 搜索

    func resolveMediaItems(
        for intent: INSearchForMediaIntent,
        with completion: @escaping @Sendable (
            [INSearchForMediaMediaItemResolutionResult]) -> Void) {
        if let items = intent.mediaItems, !items.isEmpty {
            completion(.successes(with: items))
            return
        }
        let query = queryText(intent.mediaSearch)
        Task {
            let songs = await self.searchSongs(query)
            completion(.successes(
                with: songs.prefix(20).map { self.mediaItem($0) }))
        }
    }

    func handle(intent: INSearchForMediaIntent,
                completion: @escaping @Sendable (
                    INSearchForMediaIntentResponse) -> Void) {
        let query = queryText(intent.mediaSearch)
        Task {
            let songs = await self.searchSongs(query)
            let response = INSearchForMediaIntentResponse(
                code: songs.isEmpty ? .failure : .success,
                userActivity: nil)
            response.mediaItems = songs.prefix(20).map { self.mediaItem($0) }
            completion(response)
        }
    }

    // MARK: 添加到歌单/资料库

    func resolveMediaItems(
        for intent: INAddMediaIntent,
        with completion: @escaping @Sendable (
            [INAddMediaMediaItemResolutionResult]) -> Void) {
        if let items = intent.mediaItems, !items.isEmpty {
            completion(.successes(with: items))
            return
        }
        let query = queryText(intent.mediaSearch)
        Task {
            let songs = await self.searchSongs(query)
            completion(songs.isEmpty
                ? .successes(with: [])
                : .successes(with: songs.prefix(1).map { self.mediaItem($0) }))
        }
    }


    func handle(intent: INAddMediaIntent,
                completion: @escaping @Sendable (INAddMediaIntentResponse) -> Void) {
        let items = intent.mediaItems
        let search = intent.mediaSearch
        let playlistName = intent.mediaDestination?.playlistName
        Task { @MainActor in
            let state = AppState.shared
            let songs = await self.songsFor(items: items, search: search)
            guard let song = songs.first else {
                completion(INAddMediaIntentResponse(
                    code: .failure, userActivity: nil))
                return
            }
            if let playlistName,
               let pl = state.localPlaylists.first(where: {
                   API.normalizeName($0.name)
                       == API.normalizeName(playlistName)
               }) {
                state.addToLocalPlaylist(pl.id, song: song)
            } else if !state.isFavorite(song) {
                state.toggleFavorite(song)
            }
            completion(INAddMediaIntentResponse(
                code: .success, userActivity: nil))
        }
    }

    // MARK: 喜欢 / 不喜欢

    func resolveMediaItems(
        for intent: INUpdateMediaAffinityIntent,
        with completion: @escaping @Sendable (
            [INUpdateMediaAffinityMediaItemResolutionResult]) -> Void) {
        if let items = intent.mediaItems, !items.isEmpty {
            completion(.successes(with: items))
            return
        }
        let query = queryText(intent.mediaSearch)
        if query.isEmpty {
            completion(.successes(with: []))
            return
        }
        Task {
            let songs = await self.searchSongs(query)
            completion(songs.isEmpty
                ? .successes(with: [])
                : .successes(with: songs.prefix(1).map { self.mediaItem($0) }))
        }
    }


    func handle(intent: INUpdateMediaAffinityIntent,
                completion: @escaping @Sendable (
                    INUpdateMediaAffinityIntentResponse) -> Void) {
        let items = intent.mediaItems
        let search = intent.mediaSearch
        let affinity = intent.affinityType
        Task { @MainActor in
            let state = AppState.shared
            var songs = await self.songsFor(items: items, search: search)
            if songs.isEmpty, let current = state.player.current {
                songs = [current]
            }
            guard let song = songs.first else {
                completion(INUpdateMediaAffinityIntentResponse(
                    code: .failure, userActivity: nil))
                return
            }
            if affinity == .like, !state.isFavorite(song) {
                state.toggleFavorite(song)
            } else if affinity == .dislike, state.isFavorite(song) {
                state.toggleFavorite(song)
            }
            completion(INUpdateMediaAffinityIntentResponse(
                code: .success, userActivity: nil))
        }
    }
}
#endif


/// 专辑内页真 3D 空间：专辑盒（左、只露部分）、内页卡片、
/// 下方唱片、左上歌词同在一个 SceneKit 场景里前后远近；
/// 点开时卡片从盒内向右滑出，镜头同时移动拉近跟到卡片。
/// 只有发光唱片和立体专辑是真 3D 模型，其他（背景图、
/// 歌词、内页列表）都是普通界面。背景图已去掉唱片。
struct Vinyl3DObjects: UIViewRepresentable {
    let cover: String
    let tint: UIColor
    let playing: Bool
    var zoomed = false

    final class Coordinator {
        var scene: SCNScene?
        var camera: SCNNode?
        var disc: SCNNode?
        var front: SCNMaterial?
        var label: SCNMaterial?
        var spine: SCNMaterial?
        var discMat: SCNMaterial?
        var key = ""
        var zoomed = false
        var playing = false
    }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView()
        v.backgroundColor = .clear
        v.isOpaque = false
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = true
        let c = context.coordinator
        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        let cam = SCNCamera()
        cam.fieldOfView = 46
        cam.zNear = 0.1
        cam.zFar = 60
        let camNode = SCNNode()
        camNode.camera = cam
        camNode.position = SCNVector3(0, 2.4, 9.5)
        camNode.look(at: SCNVector3(0, -0.3, 0))
        scene.rootNode.addChildNode(camNode)
        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light?.type = .ambient
        amb.light?.intensity = 650
        scene.rootNode.addChildNode(amb)
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 900
        key.position = SCNVector3(3, 6, 6)
        key.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(key)
        // 立体专辑盒模型：封面贴正面，侧面封面取色填充
        let front = SCNMaterial()
        front.diffuse.contents = UIColor(white: 0.15, alpha: 1)
        front.roughness.contents = 0.35
        let spine = SCNMaterial()
        spine.diffuse.contents = tint.withAlphaComponent(0.9)
        spine.emission.contents = tint.withAlphaComponent(0.18)
        let side = SCNMaterial()
        side.diffuse.contents = tint.withAlphaComponent(0.45)
        let box = SCNBox(width: 2.15, height: 2.5, length: 0.17,
                         chamferRadius: 0.02)
        box.materials = [front, side, side, spine, side, side]
        let albumNode = SCNNode(geometry: box)
        albumNode.position = SCNVector3(-1.72, 0.32, -0.9)
        albumNode.eulerAngles = SCNVector3(0, 0.34, 0)
        scene.rootNode.addChildNode(albumNode)
        // 发光唱片模型：浅灰半透明底、封面色发光、
        // 纹路圈、盘心封面贴图，跟着转
        let discGroup = SCNNode()
        discGroup.position = SCNVector3(0.1, -2.72, 0.7)
        let discMat = SCNMaterial()
        discMat.diffuse.contents = tint.withAlphaComponent(0.42)
        discMat.emission.contents = tint.withAlphaComponent(0.55)
        discMat.transparency = 0.78
        discMat.roughness.contents = 0.15
        let disc = SCNCylinder(radius: 2.42, height: 0.045)
        disc.materials = [discMat]
        discGroup.addChildNode(SCNNode(geometry: disc))
        for i in 0..<8 {
            let r = 0.95 + CGFloat(i) * 0.19
            let ringMat = SCNMaterial()
            ringMat.diffuse.contents =
                UIColor.white.withAlphaComponent(0.5)
            ringMat.emission.contents = tint.withAlphaComponent(0.7)
            let ring = SCNTorus(ringRadius: r, pipeRadius: 0.012)
            ring.materials = [ringMat]
            let rn = SCNNode(geometry: ring)
            rn.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
            rn.position = SCNVector3(0, 0.03, 0)
            discGroup.addChildNode(rn)
        }
        let label = SCNMaterial()
        label.diffuse.contents = UIColor(white: 0.12, alpha: 1)
        let labelGeo = SCNCylinder(radius: 0.88, height: 0.055)
        labelGeo.materials = [label]
        discGroup.addChildNode(SCNNode(geometry: labelGeo))
        scene.rootNode.addChildNode(discGroup)
        v.scene = scene
        c.scene = scene
        c.camera = camNode
        c.disc = discGroup
        c.front = front
        c.label = label
        c.spine = spine
        c.discMat = discMat
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        let c = context.coordinator
        if c.key != cover {
            c.key = cover
            if let url = URL(string: cover) {
                let front = c.front
                let label = c.label
                URLSession.shared.dataTask(with: url) { data, _, _ in
                    guard let data, let img = UIImage(data: data)
                    else { return }
                    DispatchQueue.main.async {
                        front?.diffuse.contents = img
                        label?.diffuse.contents = img
                    }
                }.resume()
            }
        }
        c.spine?.diffuse.contents = tint.withAlphaComponent(0.9)
        c.discMat?.diffuse.contents = tint.withAlphaComponent(0.42)
        c.discMat?.emission.contents = tint.withAlphaComponent(0.55)
        if c.playing != playing {
            c.playing = playing
            c.disc?.removeAction(forKey: "spin")
            if playing {
                c.disc?.runAction(.repeatForever(
                    .rotateBy(x: 0, y: CGFloat.pi * 2, z: 0,
                              duration: 3.0)), forKey: "spin")
            }
        }
        if c.zoomed != zoomed {
            c.zoomed = zoomed
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.5
            SCNTransaction.animationTimingFunction =
                CAMediaTimingFunction(name: .easeInEaseOut)
            if zoomed {
                c.camera?.position = SCNVector3(0.72, 1.8, 7.0)
                c.camera?.look(at: SCNVector3(0.42, -0.2, 0))
            } else {
                c.camera?.position = SCNVector3(0, 2.4, 9.5)
                c.camera?.look(at: SCNVector3(0, -0.3, 0))
            }
            SCNTransaction.commit()
        }
    }
}

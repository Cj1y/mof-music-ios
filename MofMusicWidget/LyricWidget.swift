import SwiftUI
import WidgetKit

/// 桌面歌词小组件：底色从当前封面取色，不用固定紫色；
/// 只显示当前这一句歌词，上下句不摆（她 2026-12-29 定）。
/// 长句放不下就字号自适应、自动换行，整句摆全不截断。
/// 底部歌名歌手和播放状态。点整个小组件直接
/// 播放/暂停，不跳进软件（她 2026-12-29 定）。
struct LyricEntry: TimelineEntry {
    var date: Date
    var snapshot: WidgetSnapshot?
}

struct LyricProvider: TimelineProvider {
    func placeholder(in context: Context) -> LyricEntry {
        LyricEntry(date: Date(), snapshot: nil)
    }

    func getSnapshot(in context: Context,
                     completion: @escaping (LyricEntry) -> Void) {
        completion(LyricEntry(date: Date(),
                              snapshot: WidgetStore.load()))
    }

    func getTimeline(in context: Context,
                     completion: @escaping (Timeline<LyricEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetStore.load()
        var entries = [LyricEntry(date: now, snapshot: snapshot)]
        if let snapshot {
            // 按歌词时间表排好接下来每一句的时刻，
            // 桌面到了点自己换句；歌播完/暂停后主 App
            // 会重写数据并叫醒这里重新排。
            for date in snapshot.upcomingLineDates(from: now) {
                entries.append(
                    LyricEntry(date: date, snapshot: snapshot))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct LyricWidgetView: View {
    @Environment(\.widgetFamily) private var family
    // 待机模式（StandBy）系统会把小组件换成强调色渲染，
    // 夜间还会变红；照官方规范：强调色模式下不用彩色底，
    // 内容黑底白字，要上色的部分标 widgetAccentable，
    // 系统自己决定染什么色，远看也认得出。
    @Environment(\.widgetRenderingMode) private var renderingMode
    var entry: LyricEntry

    private var snapshot: WidgetSnapshot? { entry.snapshot }

    private var lyric: String {
        snapshot?.currentText(at: entry.date) ?? "Mof Music"
    }

    /// 字号从大到小试，哪个尺寸能把整句摆全就用哪个：
    /// 短句大字，长句自动变小换行，不截断不省略。
    private var fontSizes: [CGFloat] {
        switch family {
        case .systemMedium:
            return [40, 34, 29, 25, 21, 18, 15]
        case .accessoryRectangular:
            return [20, 17, 15, 13, 11]
        default:
            return [34, 29, 25, 21, 18, 15, 13]
        }
    }

    private var isAccessory: Bool {
        family == .accessoryRectangular
    }

    /// 字色跟着封面色走：亮封面黑字，暗封面白字。
    /// 锁屏/待机强调色模式系统自己管，照旧白字。
    private var foreground: Color {
        if isAccessory || renderingMode != .fullColor {
            return .white
        }
        return (snapshot?.darkText ?? false) ? .black : .white
    }

    var body: some View {
        Button(intent: WidgetPlayIntent()) {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .vertical) {
                ForEach(fontSizes, id: \.self) { size in
                    Text(lyric)
                        .font(.system(size: size, weight: .bold))
                        .foregroundStyle(foreground)
                        .lineSpacing(size * 0.12)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity,
                               alignment: .leading)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Text(bottomText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(foreground.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
                Image(systemName: (snapshot?.isPlaying ?? false)
                      ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: isAccessory ? 16 : 22))
                    .foregroundStyle(foreground)
            }
            .widgetAccentable()
        }
        .padding(isAccessory ? 4 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity,
               alignment: .topLeading)
        .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .widgetBackground(accessory: isAccessory,
                          accented: renderingMode != .fullColor,
                          snapshot: snapshot)
    }

    private var bottomText: String {
        guard let snapshot else { return "播放一首歌" }
        if snapshot.artist.isEmpty { return snapshot.title }
        return "\(snapshot.title) · \(snapshot.artist)"
    }
}

private extension View {
    /// 底色从当前封面取色：封面色做渐变上端，
    /// 同色压暗做下端。还没取到色先用深灰，
    /// 不用固定紫色。待机/强调色模式照官方规范
    /// 换黑底，锁屏小组件不铺底色。
    func widgetBackground(accessory: Bool,
                          accented: Bool,
                          snapshot: WidgetSnapshot?) -> some View {
        containerBackground(for: .widget) {
            if accessory {
                Color.clear
            } else if accented {
                Color.black
            } else if let snapshot, snapshot.hasCoverColor,
                      let r = snapshot.coverRed,
                      let g = snapshot.coverGreen,
                      let b = snapshot.coverBlue {
                LinearGradient(
                    colors: [
                        Color(red: r, green: g, blue: b),
                        Color(red: r * 0.62, green: g * 0.62,
                              blue: b * 0.62),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing)
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.23, green: 0.23, blue: 0.25),
                        Color(red: 0.10, green: 0.10, blue: 0.12),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing)
            }
        }
    }
}

struct MofMusicLyricWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetStore.kind,
                            provider: LyricProvider()) { entry in
            LyricWidgetView(entry: entry)
        }
        .configurationDisplayName("歌词")
        .description("当前歌词一句")
        .supportedFamilies([.systemSmall, .systemMedium,
                            .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

@main
struct MofMusicWidgetBundle: WidgetBundle {
    var body: some Widget {
        MofMusicLyricWidget()
    }
}

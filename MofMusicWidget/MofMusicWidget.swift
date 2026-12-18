import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

/// 灵动岛 / 锁屏歌词小组件。
/// 只显示，不放按钮：点它打开 App（mofmusic://player 进播放页）。
/// 播放控制走系统音乐岛和锁屏控件，那边本来就能控。
@main
struct MofMusicWidgetBundle: WidgetBundle {
    var body: some Widget {
        LyricLiveActivityWidget()
    }
}

struct LyricLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricActivityAttributes.self) { context in
            // 锁屏横幅：封面 + 当前句整句 + 歌名歌手
            HStack(spacing: 12) {
                CoverThumb(data: context.state.coverJPEG, size: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text(context.state.lyric)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(2)
                    Text("\(context.state.title) · \(context.state.artist)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: context.state.isPlaying
                      ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .semibold))
            }
            .padding(14)
            .activityBackgroundTint(Color.black.opacity(0.85))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "mofmusic://player"))
        } dynamicIsland: { context in
            DynamicIsland {
                // 展开：封面左、状态右、歌词整句在中间、歌名在下
                DynamicIslandExpandedRegion(.leading) {
                    CoverThumb(data: context.state.coverJPEG, size: 44)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Image(systemName: context.state.isPlaying
                          ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 44, height: 44)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.lyric)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("\(context.state.title) · \(context.state.artist)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            } compactLeading: {
                // 紧凑：左边封面，右边一截歌词（整句放不下，系统就这么大）
                CoverThumb(data: context.state.coverJPEG, size: 20)
            } compactTrailing: {
                Text(context.state.lyric)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .frame(maxWidth: 72, alignment: .leading)
            } minimal: {
                CoverThumb(data: context.state.coverJPEG, size: 20)
            }
            .widgetURL(URL(string: "mofmusic://player"))
            .keylineTint(.white)
        }
    }
}

private struct CoverThumb: View {
    let data: Data?
    let size: CGFloat

    var body: some View {
        Group {
            if let data, let img = UIImage(data: data) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color.white.opacity(0.15)
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.45))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22,
                                    style: .continuous))
    }
}

// Retrigger build 2026-12-28: playlist title only, no username, focus pin after liked
import SwiftUI
import PhotosUI
import UIKit
import AVFoundation
import Speech
import NaturalLanguage
import WebKit
import Network
import CoreImage.CIFilterBuiltins
import MediaPlayer
import StoreKit
import LinkPresentation
import AuthenticationServices
import CryptoKit
import UniformTypeIdentifiers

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
    /// 设置/同步这类分组页：浅色白底、深色苹果黑底，
    /// 不要深色纯黑整页（看着像没改、像盖了遮罩），
    /// 卡片浅一档分得清。深浅都照这一套，不要各页自己配。
    static let groupedBg = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)   // #1D1D1F
        : UIColor(red: 1, green: 1, blue: 1, alpha: 1) })
    static let groupedCard = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1)   // #2C2C2E
        : UIColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1) }) // #F5F5F7
}

/// 真玻璃：系统 Liquid Glass，真折射，不是自己画的毛玻璃。
/// 前提是打包工具够新：必须用 Xcode 26+（iOS 26 SDK）编，
/// 标准控件（底栏/搜索/返回/更多/菜单/弹窗）才自动变真玻璃，
/// SwiftUI glassEffect 也才编得进去。旧 SDK 编的包在 iOS 27 上
/// 是兼容旧样子，运行时找 UIGlassEffect 只能给自绘胶囊垫一层，
/// 补不回系统控件的样子和动效——之前底栏搜索看着假就是这个原因。
/// 下面运行时那条只留作旧打包工具的兜底，不当真玻璃交付。
/// 只有系统太旧、没有这个类时，才退回系统毛玻璃材质，不自己画高光。
private enum RuntimeGlass {
    static let isAvailable: Bool = {
        guard let cls = NSClassFromString("UIGlassEffect") as? NSObject.Type else {
            return false
        }
        return cls.responds(to: Selector(("effectWithStyle:")))
    }()
}

/// 旧 SDK 下的系统真玻璃底：UIVisualEffectView + UIGlassEffect。
/// 形状交给系统 cornerConfiguration 的胶囊，不自己描边、不加渐变，
/// 边和高光都由系统玻璃自己画。
private final class RuntimeGlassView: UIVisualEffectView {
    private var installed = false
    private var scheduled = false
    private var tint: UIColor?

    init(tint: UIColor? = nil) {
        self.tint = tint
        super.init(effect: nil)
        backgroundColor = .clear
        // 不自己加阴影：系统玻璃自带阴影和高光，自己加的那层
        // 就是看着假、影子不对的来源（更多圆那个影子）
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        scheduleInstall()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // 首帧 bounds 可能是 0：以前装不上就再也不装，整条就是透明的。
        // 每次布局都补一次，直到装上为止。
        scheduleInstall()
        if installed { applyCapsuleCorners() }
    }

    private func scheduleInstall() {
        // 不在第一帧 layoutSubviews 里直接装玻璃：那时改 effect 会
        // 触发布局重入。等上屏后的下一轮 runloop 再装。
        guard window != nil, !installed, !scheduled,
              bounds.width > 0, bounds.height > 0 else { return }
        scheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.scheduled = false
            guard self.window != nil, !self.installed,
                  self.bounds.width > 0, self.bounds.height > 0 else { return }
            self.installed = true
            self.installGlass()
        }
    }

    func update(tint: UIColor?) {
        guard tint != self.tint else { return }
        self.tint = tint
        if installed, let effect {
            if effect.responds(to: Selector(("setTintColor:"))) {
                typealias SetTint = @convention(c) (AnyObject, Selector, UIColor?) -> Void
                let setTint = unsafeBitCast(effect.method(for: Selector(("setTintColor:"))),
                                            to: SetTint.self)
                setTint(effect, Selector(("setTintColor:")), tint)
            }
        }
    }

    private func installGlass() {
        guard let cls = NSClassFromString("UIGlassEffect") as? NSObject.Type else { return }
        let makeSel = Selector(("effectWithStyle:"))
        guard cls.responds(to: makeSel) else { return }
        // UIGlassEffectStyleRegular = 0；+effectWithStyle: 返回的不是自有引用
        typealias MakeGlass = @convention(c) (AnyClass, Selector, Int) -> Unmanaged<AnyObject>?
        let make = unsafeBitCast(cls.method(for: makeSel), to: MakeGlass.self)
        guard let effect = make(cls, makeSel, 0)?.takeUnretainedValue() as? UIVisualEffect else {
            return
        }
        // 按下去有系统玻璃的缩放和高光反应（ObjC 属性名 interactive，
        // 两个 setter 名字都试，哪个有调哪个）
        let interactiveSel = effect.responds(to: Selector(("setInteractive:")))
            ? Selector(("setInteractive:")) : Selector(("setIsInteractive:"))
        if effect.responds(to: interactiveSel) {
            typealias SetInteractive = @convention(c) (AnyObject, Selector, Bool) -> Void
            let setInteractive = unsafeBitCast(effect.method(for: interactiveSel),
                                               to: SetInteractive.self)
            setInteractive(effect, interactiveSel, true)
        }
        // 主按钮那种带色的玻璃：颜色染进系统玻璃里，不是垫一块实色
        if let tint, effect.responds(to: Selector(("setTintColor:"))) {
            typealias SetTint = @convention(c) (AnyObject, Selector, UIColor) -> Void
            let setTint = unsafeBitCast(effect.method(for: Selector(("setTintColor:"))),
                                        to: SetTint.self)
            setTint(effect, Selector(("setTintColor:")), tint)
        }
        self.effect = effect
        applyCapsuleCorners()
    }

    private func applyCapsuleCorners() {
        // 玻璃的形状认 cornerConfiguration，不认 layer.cornerRadius
        let capsuleSel = Selector(("capsuleConfiguration"))
        guard let cfgCls = NSClassFromString("UICornerConfiguration") as? NSObject.Type,
              cfgCls.responds(to: capsuleSel),
              responds(to: Selector(("setCornerConfiguration:"))) else {
            layer.cornerRadius = bounds.height / 2
            layer.cornerCurve = .continuous
            clipsToBounds = true
            return
        }
        // 类方法不能用 perform（那是实例方法），走 IMP 调用
        typealias MakeConfig = @convention(c) (AnyClass, Selector) -> Unmanaged<AnyObject>?
        let makeConfig = unsafeBitCast(cfgCls.method(for: capsuleSel), to: MakeConfig.self)
        guard let config = makeConfig(cfgCls, capsuleSel)?.takeUnretainedValue() else {
            layer.cornerRadius = bounds.height / 2
            layer.cornerCurve = .continuous
            clipsToBounds = true
            return
        }
        typealias SetCorners = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        let setCorners = unsafeBitCast(method(for: Selector(("setCornerConfiguration:"))),
                                       to: SetCorners.self)
        setCorners(self, Selector(("setCornerConfiguration:")), config)
        clipsToBounds = false
    }
}

private struct RuntimeGlassCapsule: UIViewRepresentable {
    var tint: UIColor? = nil
    func makeUIView(context: Context) -> RuntimeGlassView {
        RuntimeGlassView(tint: tint)
    }
    func updateUIView(_ uiView: RuntimeGlassView, context: Context) {
        uiView.update(tint: tint)
    }
}

struct GlassCapsule: ViewModifier {
    var tint: Color? = nil
    var interactive: Bool = true
    @ViewBuilder
    func body(content: Content) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            // 自绘胶囊（迷你兜底/提示条/历史词）用系统 glassEffect，
            // 内容在玻璃里面，按压缩放高光都是系统的。
            content.glassEffect(.regular.tint(tint).interactive(interactive),
                                in: .capsule)
        } else {
            fallback(content)
        }
#else
        fallback(content)
#endif
    }
    @ViewBuilder
    private func fallback(_ content: Content) -> some View {
        if RuntimeGlass.isAvailable {
            // 旧 SDK + 新系统：运行时系统真玻璃，没有假边、假渐变
            content.background {
                RuntimeGlassCapsule(tint: tint.map { UIColor($0) })
            }
        } else {
            materialFallback(content)
        }
    }
    private func materialFallback(_ content: Content) -> some View {
        // 老系统没有真玻璃：只用系统毛玻璃材质，
        // 不自己画渐变高光、描边和阴影冒充玻璃。
        content.background {
            Capsule(style: .continuous).fill(.ultraThinMaterial)
        }
    }
}
extension View {
    func glassCapsule(tint: Color? = nil, interactive: Bool = true) -> some View {
        modifier(GlassCapsule(tint: tint, interactive: interactive))
    }

    /// 系统真玻璃按钮样式：次要 .glass、主要 .glassProminent，
    /// 按压动效和形状都是系统的。老系统退回系统 bordered 样式。
    @ViewBuilder
    func systemGlassButton(prominent: Bool = false, circle: Bool = false) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent)
                    .buttonBorderShape(circle ? .circle : .capsule)
            } else {
                self.buttonStyle(.glass)
                    .buttonBorderShape(circle ? .circle : .capsule)
            }
        } else if prominent {
            self.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        } else {
            self.buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
#else
        if prominent {
            self.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        } else {
            self.buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
#endif
    }

    /// 图二底栏：迷你播放器放系统 tabViewBottomAccessory，
    /// 滚动时底栏折叠成左右圆钮、迷你胶囊在中间（系统行为）。
    /// 没歌时 enabled=false：系统把槽位整个收起，不留空胶囊，
    /// 触发播放后才出现播放控件。
    @ViewBuilder
    func systemTabAccessory<Accessory: View>(
        enabled: Bool = true,
        @ViewBuilder accessory: @escaping () -> Accessory) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.1, *) {
            self.tabViewBottomAccessory(isEnabled: enabled) { accessory() }
                .tabBarMinimizeBehavior(.onScrollDown)
        } else if #available(iOS 26.0, *) {
            self.tabViewBottomAccessory { accessory() }
                .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
#else
        self
#endif
    }
    /// 底栏两条玻璃放一个 GlassEffectContainer，系统一起渲染、能融合
    @ViewBuilder
    func glassContainer() -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 7) { self }
        } else {
            self
        }
#else
        self
#endif
    }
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

/// 返回 + 更多：用系统导航栏 toolbar，iOS 26+ 上系统自己给
/// 真玻璃圆钮、滚动边缘效果和菜单变形动画，不再自绘圆盖在内容上。
/// 页面顶部不要再留 58，导航栏安全区系统会算。
struct GlassBackModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .foregroundStyle(G.ink)
                    }
                    // 触发区加大：玻璃圆样子不变，周围一圈都能点，
                    // 负边距把布局占位收回原样，不挤标题
                    .padding(14)
                    .contentShape(Rectangle())
                    .padding(-14)
                    .accessibilityLabel("返回")
                }
            }
    }
}
struct GlassBackTrailingModifier<Trailing: View>: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let trailing: Trailing
    init(@ViewBuilder trailing: () -> Trailing) { self.trailing = trailing() }
    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .foregroundStyle(G.ink)
                    }
                    // 触发区加大：玻璃圆样子不变，周围一圈都能点，
                    // 负边距把布局占位收回原样，不挤标题
                    .padding(14)
                    .contentShape(Rectangle())
                    .padding(-14)
                    .accessibilityLabel("返回")
                }
                ToolbarItem(placement: .topBarTrailing) { trailing }
            }
    }
}
extension View {
    /// 滚动内容从返回键/底栏下面过时边缘柔化，
    /// 字不直接压在玻璃键下面重叠（设置页滚动时最明显）。
    /// 所有带返回键的滚动页都一样，不要只补设置页。
    @ViewBuilder
    func softScrollEdges() -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
        } else {
            self
        }
#else
        self
#endif
    }
    func iosGlassBack() -> some View {
        modifier(GlassBackModifier()).softScrollEdges()
    }
    func iosGlassBack<Trailing: View>(@ViewBuilder trailing: () -> Trailing) -> some View {
        modifier(GlassBackTrailingModifier(trailing: trailing)).softScrollEdges()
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

/// 点输入框之外收起键盘、退出输入（搜索/新建歌单/同步/设置
/// 自定义/改名都一样）：在窗口上挂一个不拦截触摸的点按，
/// 点在输入框上不收，点别处收键盘且原来的点按照常生效。
struct KeyboardTapDismissInstaller: UIViewRepresentable {
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        @objc func handleTap() {
            UIApplication.shared.sendAction(
                #selector(UIResponder.resignFirstResponder),
                to: nil, from: nil, for: nil)
        }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldReceive touch: UITouch) -> Bool {
            var view = touch.view
            while let v = view {
                if v is UITextField || v is UITextView { return false }
                view = v.superview
            }
            return true
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        DispatchQueue.main.async { attach(to: view, context: context) }
        return view
    }
    func updateUIView(_ view: UIView, context: Context) {
        DispatchQueue.main.async { attach(to: view, context: context) }
    }
    private func attach(to view: UIView, context: Context) {
        guard let window = view.window
                ?? UIApplication.shared.connectedScenes
                    .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        else { return }
        if window.gestureRecognizers?.contains(where: {
            $0.name == "mofKeyboardTapDismiss"
        }) == true { return }
        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap))
        tap.name = "mofKeyboardTapDismiss"
        tap.cancelsTouchesInView = false
        tap.delegate = context.coordinator
        window.addGestureRecognizer(tap)
    }
}

/// 语音入口：按住右下角搜索圆钮开始听写、松手结束执行，
/// 像 3D Touch 那样不用按太久，认出来震一下；按住上滑取消。
/// 搜索钮是系统底栏的，SwiftUI 挂不上手势，就在底栏上挂
/// 长按识别，只认最右边搜索那块；短按不拦，照常进搜索页，
/// 按住认出来就取消这次点按，不会松手又跳进搜索页。
struct SearchVoiceLongPressInstaller: UIViewRepresentable {
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private var started = false
        private var startY: CGFloat = 0
        private var cancelArmed = false
        var lastAttach = Date.distantPast
        @objc func handleLongPress(_ gr: UILongPressGestureRecognizer) {
            switch gr.state {
            case .began:
                if started { return }
                started = true
                cancelArmed = false
                startY = gr.location(in: nil).y
                // 系统触控反馈：认出来震一下，知道开始听了
                let haptic = UIImpactFeedbackGenerator(style: .medium)
                haptic.prepare()
                haptic.impactOccurred()
                Task { @MainActor in VoiceInput.shared.start() }
            case .changed:
                if !started { return }
                // 按住上滑取消：滑过一截进入取消，滑回来恢复
                let up = startY - gr.location(in: nil).y
                let armed = cancelArmed ? up > 32 : up > 64
                if armed != cancelArmed {
                    cancelArmed = armed
                    UIImpactFeedbackGenerator(style: .light)
                        .impactOccurred()
                    Task { @MainActor in
                        VoiceInput.shared.cancelArmed = armed
                    }
                }
            case .ended:
                if !started { return }
                started = false
                let cancel = cancelArmed
                cancelArmed = false
                // 松手结束再轻震一下，和开始那下分得开
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                Task { @MainActor in
                    if cancel { VoiceInput.shared.cancel() }
                    else { VoiceInput.shared.stopAndRun() }
                }
            case .cancelled, .failed:
                if !started { return }
                started = false
                cancelArmed = false
                Task { @MainActor in VoiceInput.shared.cancel() }
            default:
                break
            }
        }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldReceive touch: UITouch) -> Bool {
            // 挂在窗口上：瀑布滑动时底栏折叠、搜索钮换视图，
            // 挂底栏的长按就跟着没了/被滚动手势取消。
            // 只认屏幕右下搜索钮那块，其余不触发。
            guard let win = gestureRecognizer.view else { return false }
            let p = touch.location(in: win)
            return p.x >= win.bounds.width - 96
                && p.y >= win.bounds.height - 120
        }
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool { true }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        scheduleAttach(to: view, context: context)
        return view
    }
    func updateUIView(_ view: UIView, context: Context) {
        scheduleAttach(to: view, context: context)
    }
    private func scheduleAttach(to view: UIView, context: Context) {
        // 底栏上屏/折叠展开后视图会换，稍等再找、每次更新也补找
        for delay in [0.0, 0.4, 1.2] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                attach(to: view, context: context)
            }
        }
    }
    private func attach(to view: UIView, context: Context) {
        guard let window = view.window
                ?? UIApplication.shared.connectedScenes
                    .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        else { return }
        // 更新很频繁时别反复扫视图树，挂上后两秒内不重扫
        if Date().timeIntervalSince(context.coordinator.lastAttach) < 2 {
            return
        }
        // 只挂窗口一个：底栏折叠展开、瀑布滚动换视图都不丢
        context.coordinator.lastAttach = Date()
        if window.gestureRecognizers?.contains(where: {
            $0.name == "mofSearchVoiceLongPress"
        }) == true { return }
        let press = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleLongPress(_:)))
        press.name = "mofSearchVoiceLongPress"
        press.minimumPressDuration = 0.2
        press.allowableMovement = 1000
        press.cancelsTouchesInView = true
        press.delegate = context.coordinator
        window.addGestureRecognizer(press)
    }
    /// 找系统底栏本身，再找底栏里标着「搜索」的那个钮
    /// （折叠/展开时它可能不在底栏视图里，单独挂更稳）。
    private func collectTargets(in view: UIView, window: UIWindow,
                                depth: Int, into targets: inout [UIView]) {
        if view is UITabBar { targets.append(view) }
        let label = view.accessibilityLabel ?? ""
        if label == "搜索" || label == "Search" {
            let frame = view.convert(view.bounds, to: window)
            if frame.minY > window.bounds.height - 160,
               frame.width <= 120, frame.height <= 120,
               frame.minX > window.bounds.width / 2 {
                targets.append(view)
            }
        }
        // 底栏在视图树浅层；滚动内容里不会有底栏，不往里扫
        if depth >= 9 || view is UIScrollView { return }
        for sub in view.subviews {
            collectTargets(in: sub, window: window, depth: depth + 1,
                           into: &targets)
        }
    }
}

struct ContentView: View {
    @ObservedObject private var state = AppState.shared
    // 没歌隐藏播放控件、播放后才出现，要跟着当前歌变
    @ObservedObject private var player = AppState.shared.player
    @State private var showPlayer = false
    @State private var tab = 0
    @State private var voiceArtist: ArtistInfo? = nil
    @State private var voiceAlbum: AlbumInfo? = nil
    // 每次打开换一个播放页身份，封面第一帧就按这次的屏幕/
    // 样式/迷你位置定好，不等出现后再调位置闪一下。
    @State private var playerPresentationID = 0
    // 播放页正在退出：覆盖层立刻放行触摸，底下歌单
    // 马上能上下滑，不等系统撤页那一下
    @State private var playerClosing = false
    /// 播放页打开/关闭动画全在播放页自己里面管，系统呈现不带动画。
    /// 所有入口都走这个 binding，免得哪条路漏了又带系统动画。
    private var playerBinding: Binding<Bool> {
        Binding(get: { showPlayer }, set: { setPlayerVisible($0) })
    }
    private func setPlayerVisible(_ visible: Bool) {
        // 先停迷你位置测量再呈现：呈现动画里迷你栏被系统
        // 盖住/移走，量到的框会漂会变形，不能覆盖真位置
        // 退出途中又点歌/点控件重开，也算新一次打开：
        // 换新播放页，旧页落稳的撤页回调认代号作废
        if visible, !showPlayer || playerClosing {
            playerPresentationID += 1
            // 打开那一帧起控件上就没自己的封面：播放页封面
            // 缩小正好放在那个位置，再从那里放大到播放页。
            // 没封面、横屏空间/蒙太奇不飞封面，控件封面留着。
            let bounds = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
                .first { $0.isKeyWindow }?.bounds ?? UIScreen.main.bounds
            let landscape = bounds.width > bounds.height
            let hasCover = !(state.player.current?.cover
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .isEmpty ?? true)
            let special = !hasCover || (landscape
                && (state.landStyle == "空间" || state.landStyle == "蒙太奇"))
            MiniCoverFlyState.shared.hidden = !special
                && !UIAccessibility.isReduceMotionEnabled
            // 同层覆盖不像系统全屏页会自动收键盘，
            // 打开播放页先收掉，键盘不盖在播放页上
            UIApplication.shared.sendAction(
                #selector(UIResponder.resignFirstResponder),
                to: nil, from: nil, for: nil)
        } else if !visible {
            // 收回落稳才走到这里：克隆封面正好在控件位置，
            // 同一帧撤播放页、露控件自己的封面，不跳不闪。
            MiniCoverFlyState.shared.hidden = false
        }
        if visible { playerClosing = false }
        if !visible { playerClosing = false }
        state.playerPresented = visible
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { showPlayer = visible }
    }
    /// 语音查看艺人/专辑：查当前歌歌手，真页打开
    private func openVoiceArtist(albums: Bool) {
        guard let song = state.player.current else {
            state.showToast("还没有正在播放的歌")
            return
        }
        let name = song.artist.split(separator: "/").first
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            ?? song.artist
        Task { @MainActor in
            if albums {
                // 查看专辑直接跳所在专辑，不摆艺人专辑列表
                setPlayerVisible(false)
                if let album = await resolveSongAlbum(song) {
                    voiceAlbum = album
                } else {
                    state.showToast("没找到专辑")
                }
                return
            }
            let hits = await API.searchArtists(name)
            guard let hit = hits.first(where: {
                API.normalizeName($0.name)
                    == API.normalizeName(name)
            }) ?? hits.first else {
                state.showToast("没找到艺人")
                return
            }
            setPlayerVisible(false)
            voiceArtist = hit
        }
    }
    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                modernTabs
            } else {
                legacyTabs
            }
        }
        // 老系统/旧打包工具没有系统迷你槽位时，迷你胶囊悬浮兜底；
        // iOS 26+ 真玻璃包里这里是空的，迷你在系统槽位里。
        // overlay 内容拿不到 TabView 上的 environmentObject，必须显式传。
        .overlay(alignment: .bottom) {
            DockView(showPlayer: playerBinding)
                .environmentObject(state)
                .environmentObject(state.player)
                .environmentObject(state.player.clock)
                .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .background { KeyboardTapDismissInstaller() }
        .background { SearchVoiceLongPressInstaller() }
        .onAppear { VoiceInput.shared.startWakeListening() }
        .environmentObject(state)
        .environmentObject(state.player)
        .environmentObject(state.player.clock)
        // 播放页照网页 position:fixed; inset:0; z-index:60：
        // 同层全屏覆盖盖住主页/底栏/迷你栏，底下页面不参与
        // 它的排版。以前走系统 fullScreenCover，退出时系统
        // 撤页那一下底下歌单短暂滑不动（100% 复现）；同层
        // 覆盖没有系统转场，退出一开始就放行触摸（见
        // playerClosing），封面飞回的同时歌单就能上下滑。
        // 覆盖底透明，飞的时候能看见底下迷你栏。
        .overlay {
            if showPlayer {
                playerLayer
                    .ignoresSafeArea()
                    .allowsHitTesting(!playerClosing)
            }
        }
        .statusBarHidden(state.forceFullscreen)
        // 图标长按菜单真执行：冷启动 onAppear 消费，后台进来 onChange 消费
        .onChange(of: state.pendingQuickAction) { type in
            if let type {
                state.pendingQuickAction = nil
                QuickAction.perform(type: type)
            }
        }
        .onChange(of: state.pendingPlayerVisible) { visible in
            if let visible {
                setPlayerVisible(visible)
                state.pendingPlayerVisible = nil
            }
        }
        .onChange(of: state.pendingTab) { target in
            if let target { tab = target; state.pendingTab = nil }
        }
        .onAppear {
            if let type = state.pendingQuickAction {
                state.pendingQuickAction = nil
                QuickAction.perform(type: type)
            }
            if let visible = state.pendingPlayerVisible {
                setPlayerVisible(visible)
                state.pendingPlayerVisible = nil
            }
            if let target = state.pendingTab {
                tab = target; state.pendingTab = nil
            }
        }
        .onChange(of: state.pendingVoiceArtist) { want in
            if want {
                state.pendingVoiceArtist = false
                openVoiceArtist(albums: false)
            }
        }
        .onChange(of: state.pendingVoiceAlbums) { want in
            if want {
                state.pendingVoiceAlbums = false
                openVoiceArtist(albums: true)
            }
        }
        .sheet(item: $voiceArtist) { artist in
            NavigationStack {
                ArtistView(artist: artist, showPlayer: playerBinding)
            }
            .environmentObject(state).environmentObject(state.player)
            .environmentObject(state.player.clock)
        }
        .sheet(item: $voiceAlbum) { album in
            NavigationStack {
                AlbumDetailView(album: album,
                                showPlayer: playerBinding)
            }
            .environmentObject(state).environmentObject(state.player)
            .environmentObject(state.player.clock)
        }
        .overlay(alignment: .top) { toastView }
        .overlay {
            VoiceOverlay(mascotOn: state.islandMascotOn,
                         smallEyes: state.islandEyeSize == "小眼睛")
        }
    }

    @ViewBuilder
    private var toastView: some View {
        if !state.toast.isEmpty {
            Text(state.toast).font(.subheadline).foregroundStyle(G.ink)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .glassCapsule(interactive: false).padding(.top, 8)
        }
    }

    @ViewBuilder
    private var playerLayer: some View {
        // 认代号：退出途中重开换了新页，旧页落稳后的
        // 撤页/放行回调不能把新页关掉
        let pid: Int = playerPresentationID
        PlayerView(onDismiss: {
                if pid == playerPresentationID {
                    setPlayerVisible(false)
                }
            }, onCloseStart: {
                if pid == playerPresentationID {
                    playerClosing = true
                }
            })
            .environmentObject(state).environmentObject(state.player)
            .environmentObject(state.player.clock)
            .statusBarHidden(state.forceFullscreen)
            .overlay(alignment: .top) { toastView }
            .id(pid)
    }

    /// 图二样子：系统底栏胶囊（主页/歌单/我的）+ 单独搜索圆钮，
    /// 迷你播放器胶囊在底栏上方系统槽位里；往下滑底栏折叠成
    /// 左边当前页圆钮 + 中间迷你胶囊 + 右边搜索圆钮，全是系统行为。
    /// 每页显式传 environmentObject，不靠 TabView 环境传递。
    @available(iOS 18.0, *)
    private var modernTabs: some View {
        TabView(selection: $tab) {
            Tab("主页", systemImage: "house", value: 0) {
                HomeView(showPlayer: playerBinding)
                    .environmentObject(state).environmentObject(state.player)
                    .environmentObject(state.player.clock)
            }
            Tab("歌单", systemImage: "list.bullet", value: 1) {
                PlaylistsView(showPlayer: playerBinding)
                    .environmentObject(state).environmentObject(state.player)
                    .environmentObject(state.player.clock)
            }
            Tab("我的", systemImage: "person", value: 2) {
                MineView(showPlayer: playerBinding)
                    .environmentObject(state).environmentObject(state.player)
                    .environmentObject(state.player.clock)
            }
            Tab(value: 3, role: .search) {
                SearchView(showPlayer: playerBinding)
                    .environmentObject(state).environmentObject(state.player)
                    .environmentObject(state.player.clock)
            }
        }
        .systemTabAccessory(enabled: player.current != nil) {
            MiniPlayer(showPlayer: playerBinding, inAccessory: true)
                    // 槽位内容不保证拿到外层环境，CoverImage 要 state，一并显式传
                    .environmentObject(state)
                    .environmentObject(state.player)
                    .environmentObject(state.player.clock)
        }
    }

    /// iOS 18 以下没有 Tab 写法：系统底栏 tabItem，搜索是普通一页，
    /// 迷你走 DockView 悬浮兜底。样子是老系统底栏，不冒充真玻璃。
    private var legacyTabs: some View {
        TabView(selection: $tab) {
            HomeView(showPlayer: playerBinding).tag(0)
                .tabItem { Label("主页", systemImage: "house") }
                .environmentObject(state).environmentObject(state.player)
                .environmentObject(state.player.clock)
            PlaylistsView(showPlayer: playerBinding).tag(1)
                .tabItem { Label("歌单", systemImage: "list.bullet") }
                .environmentObject(state).environmentObject(state.player)
                .environmentObject(state.player.clock)
            MineView(showPlayer: playerBinding).tag(2)
                .tabItem { Label("我的", systemImage: "person") }
                .environmentObject(state).environmentObject(state.player)
                .environmentObject(state.player.clock)
            SearchView(showPlayer: playerBinding).tag(3)
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
                .environmentObject(state).environmentObject(state.player)
                .environmentObject(state.player.clock)
        }
    }
}

/// 迷你播放器兜底悬浮（只有系统槽位用不了时才出现）：
/// 胶囊在系统底栏上方，左右留白 21。键盘弹起不跟着抬。
struct DockView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Environment(\.verticalSizeClass) private var vSize
    @Binding var showPlayer: Bool
    private var usesSystemAccessory: Bool {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) { return true }
#endif
        return false
    }
    var body: some View {
        // 刚进来没歌不摆播放控件，触发播放后才出现
        if !usesSystemAccessory, player.current != nil {
            MiniPlayer(showPlayer: $showPlayer)
                .padding(.horizontal, 21)
                // iOS 18 没有系统槽位，播放条自己抬到底栏
                // 上方：底栏高约 49，抬 57 不挡底栏文字
                // 按钮；横屏底栏矮，抬 40。iOS 26+ 走
                // 系统槽位，这里是空的，她的机子样子不变
                .padding(.bottom, vSize == .compact ? 40 : 57)
        }
    }
}

/// 迷你控件左右滑切歌：系统槽位里 SwiftUI 的 DragGesture
/// 被系统玻璃/底栏手势吞掉，滑了没反应。改在窗口上挂
/// UIKit 平移手势，只认落在迷你胶囊框里的触摸，横向滑
/// 才算切歌，点按和按钮照常。
enum MiniSwipeFrame {
    static var frame: CGRect = .zero
    static var onDrag: (CGFloat) -> Void = { _ in }
    static var onEnd: (CGFloat) -> Void = { _ in }
}

struct MiniSwipeInstaller: UIViewRepresentable {
    var onDrag: (CGFloat) -> Void
    var onEnd: (CGFloat) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private var decided = false
        private var horizontal = false
        @objc func handlePan(_ gr: UIPanGestureRecognizer) {
            guard let window = gr.view as? UIWindow else { return }
            let t = gr.translation(in: window)
            switch gr.state {
            case .began:
                decided = false
                horizontal = false
            case .changed:
                if !decided {
                    if max(abs(t.x), abs(t.y)) < 10 { return }
                    decided = true
                    horizontal = abs(t.x) > abs(t.y)
                }
                if horizontal { MiniSwipeFrame.onDrag(t.x) }
            case .ended:
                if horizontal { MiniSwipeFrame.onEnd(t.x) }
                decided = false
                horizontal = false
            case .cancelled, .failed:
                if horizontal { MiniSwipeFrame.onEnd(0) }
                decided = false
                horizontal = false
            default:
                break
            }
        }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldReceive touch: UITouch) -> Bool {
            // 没歌/播放页开着时迷你控件不在，不认
            guard AppState.shared.player.current != nil,
                  !AppState.shared.playerPresented,
                  let window = gestureRecognizer.view as? UIWindow
            else { return false }
            let p = touch.location(in: window)
            return MiniSwipeFrame.frame.insetBy(dx: -4, dy: -4)
                .contains(p)
        }
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool { true }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        DispatchQueue.main.async { attach(to: view, context: context) }
        return view
    }
    func updateUIView(_ view: UIView, context: Context) {
        MiniSwipeFrame.onDrag = onDrag
        MiniSwipeFrame.onEnd = onEnd
        DispatchQueue.main.async { attach(to: view, context: context) }
    }
    private func attach(to view: UIView, context: Context) {
        guard let window = view.window
                ?? UIApplication.shared.connectedScenes
                    .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        else { return }
        if window.gestureRecognizers?.contains(where: {
            $0.name == "mofMiniSwipe"
        }) == true { return }
        let pan = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:)))
        pan.name = "mofMiniSwipe"
        // 不取消原来的点按/按钮：滑远了点按自己会失效，
        // 按钮滑出范围也不会误触发
        pan.cancelsTouchesInView = false
        pan.delegate = context.coordinator
        window.addGestureRecognizer(pan)
    }
}

/// 播放控件/播放页文字：字号固定不缩小。空间够就静止，
/// 放不下且正在播放才慢速滚动；暂停立刻回开头静止。
private struct MiniMarqueeText: View {
    let text: String
    let font: Font
    let color: Color
    let height: CGFloat
    var playing: Bool = true
    @State private var textWidth: CGFloat = 0
    @State private var containerWidth: CGFloat = 0
    @State private var startedAt = Date()

    private var needsScroll: Bool {
        // 留 12pt 余量：底栏展开/折叠变形时容器宽度
        // 一帧帧变，短歌名别在临界点反复进出滚动、
        // 文字被切一截看着重影
        containerWidth > 0 && textWidth > containerWidth + 12
    }

    private func label(measure: Bool) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .background {
                if measure {
                    GeometryReader { g in
                        Color.clear
                            .onAppear { textWidth = g.size.width }
                            .onChange(of: g.size.width) { textWidth = $0 }
                    }
                }
            }
    }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 120.0,
                                    paused: !playing || !needsScroll)) { ctx in
                let cycle = textWidth + 28
                let elapsed = max(0, ctx.date.timeIntervalSince(startedAt) - 1.2)
                // 18pt/秒：比上一版 32 慢接近一半，短歌名根本不进这里。
                // 一圈走完整首再停 1.2 秒，不提前切回开头。
                let travel = cycle > 0 ? Double(cycle / 18) : 0
                let phase = travel > 0
                    ? elapsed.truncatingRemainder(dividingBy: travel + 1.2) : 0
                let offset = (playing && needsScroll && cycle > 0)
                    ? -min(CGFloat(phase * 18), cycle)
                    : 0
                HStack(spacing: 28) {
                    label(measure: true)
                    if needsScroll { label(measure: false) }
                }
                .offset(x: offset)
                .frame(width: geo.size.width, height: height,
                       alignment: .leading)
                .clipped()
            }
            .onAppear {
                containerWidth = geo.size.width
                startedAt = Date()
            }
            // 宽度变（底栏变形）只记新宽，不重启滚动：
            // 以前每帧重启，文字在原地抖/被切
            .onChange(of: geo.size.width) {
                containerWidth = $0
            }
            .onChange(of: text) { _ in startedAt = Date() }
            .onChange(of: playing) { _ in startedAt = Date() }
        }
        .frame(height: height)
    }
}

struct MiniPlayer: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @ObservedObject private var flyState = MiniCoverFlyState.shared
    @Binding var showPlayer: Bool
    /// 在系统槽位里时玻璃底是系统给的，自己不再垫一层；
    /// 兜底悬浮时才用 glassCapsule。
    var inAccessory: Bool = false
    /// 左右滑切歌时信息跟手拖的距离；封面不拖，原位刷新
    @State private var infoDragX: CGFloat = 0
    @State private var swipeDirection: CGFloat = -1
    private var infoTransition: AnyTransition {
        let insertion: Edge = swipeDirection < 0 ? .trailing : .leading
        let removal: Edge = swipeDirection < 0 ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertion).combined(with: .opacity),
            removal: .move(edge: removal).combined(with: .opacity))
    }
    /// 量迷你封面真位置。播放页开着也要量：竖屏打开再转
    /// 横屏，底下迷你栏已经横屏排好，不量的话收回时还拿
    /// 竖屏旧位置（或估的位置）落，横屏落点就不准。
    /// 呈现动画里被挤变形/缩放的框宽高不是正方形 32，
    /// 这种不收；飞的起落点开飞时已冻住，量到新位置也
    /// 不会让正在飞的封面半路换目标。
    private func acceptMiniCoverFrame(_ f: CGRect) {
        guard f.width >= 16, f.width <= 48,
              abs(f.width - f.height) < 0.5,
              f.minX >= -1, f.minY > 0 else { return }
        state.miniCoverFrame = f
    }
    var body: some View {
        if let song = player.current {
            HStack(spacing: 8) {
                SongCoverImage(song: song, size: 32)
                    // 滑动切歌时歌名/歌手从封面底下走：封面层级
                    // 压在文字上面，文字拖到封面位置被封面盖住，
                    // 不从封面脸上滑过去
                    .zIndex(1)
                    // 飞的时候控件上不留自己的封面，只留播放页
                    // 封面缩小放过来的那一张；位置照样占着量。
                    .opacity(flyState.hidden ? 0 : 1)
                    .transaction { $0.animation = nil }
                    // 量迷你封面真位置给播放页飞入/回落用
                    .background {
                        GeometryReader { g in
                            Color.clear
                                .onAppear {
                                    acceptMiniCoverFrame(g.frame(in: .global))
                                }
                                .onChange(of: g.frame(in: .global)) {
                                    acceptMiniCoverFrame($0)
                                }
                        }
                    }
                VStack(alignment: .leading, spacing: 1) {
                    MiniMarqueeText(
                        text: song.title,
                        font: .system(size: 15, weight: .medium),
                        color: G.ink, height: 18,
                        playing: player.isPlaying && !state.playerPresented)
                    MiniMarqueeText(
                        text: song.artist,
                        font: .system(size: 13),
                        color: G.inkSoft, height: 16,
                        playing: player.isPlaying
                            && !state.playerPresented)
                }
                // 文字区一直显示到播放按钮左边一点，不留空
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(song.key)
                .offset(x: infoDragX)
                .opacity(Double(1 - min(abs(infoDragX) / 220, 0.45)))
                .transition(infoTransition)
                Button { player.toggle() } label: {
                    PlayPauseIcon(isPlaying: player.isPlaying, size: 20)
                        .foregroundStyle(G.ink)
                        .frame(width: 40, height: 40).contentShape(Rectangle())
                }
                .buttonStyle(RelayPressStyle())
                // 折叠控件不摆下一曲按钮，左右滑切歌照旧
            }
            .padding(.leading, 12).padding(.trailing, 8)
            .frame(height: 48)
            .modifier(MiniGlassBackground(enabled: !inAccessory))
            .contentShape(Capsule())
            .onTapGesture { showPlayer = true }
            .background {
                GeometryReader { g in
                    Color.clear
                        .onAppear {
                            MiniSwipeFrame.frame = g.frame(in: .global)
                        }
                        .onChange(of: g.frame(in: .global)) {
                            MiniSwipeFrame.frame = $0
                        }
                }
            }
            .background {
                MiniSwipeInstaller(
                    onDrag: { dx in
                        swipeDirection = dx < 0 ? -1 : 1
                        infoDragX = max(-90, min(90, dx * 0.55))
                    },
                    onEnd: { dx in
                        if dx <= -44 {
                            swipeDirection = -1
                            infoDragX = 0
                            player.next()
                        } else if dx >= 44 {
                            swipeDirection = 1
                            infoDragX = 0
                            player.previous(force: true)
                        } else {
                            withAnimation(.spring(
                                response: 0.38, dampingFraction: 1)) {
                                infoDragX = 0
                            }
                        }
                    })
                .frame(width: 0, height: 0)
            }
        } else {
            // 没歌不摆播放控件；语音入口在右下角搜索长按
            EmptyView()
        }
    }
}

private struct MiniGlassBackground: ViewModifier {
    let enabled: Bool
    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.glassCapsule()
        } else {
            content
        }
    }
}

/// 解码好的封面内存缓存：滑回去不用再读盘解码，列表不闪不卡
enum CoverMemory {
    static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 900
        // 瀑布墙一屏几十张、预备几百张，96MB 时 600px 图只能存
        // 六十多张，滑着滑着就被顶掉、回来重解码闪黑格
        c.totalCostLimit = 192 * 1024 * 1024
        return c
    }()
    /// 头图/播放页大图钉住：滑几百首封面把内存缓存顶满时，
    /// 头图不被顶掉，滑回顶部不用重新解 1200 大图，
    /// 不和反弹/遮罩/玻璃按钮/播放控件展开同一帧抢。
    /// 最多钉 8 张，超了放掉最旧的。
    private static var pinned: [String: UIImage] = [:]
    private static var pinnedOrder: [String] = []
    static func pinnedImage(_ key: String) -> UIImage? {
        pinned[key]
    }
    /// 内存警告/退后台：没在看的封面内存全放掉，
    /// 钉住的当前大图留着，回前台不闪空
    static func trim() { cache.removeAllObjects() }
    static func pin(_ img: UIImage, key: String) {
        if pinned[key] == nil { pinnedOrder.append(key) }
        pinned[key] = img
        while pinnedOrder.count > 8 {
            pinned.removeValue(forKey: pinnedOrder.removeFirst())
        }
    }
    /// 存内存缓存：已有一张更大的就不拿小图顶掉大图
    /// （瀑布小格解的图不能把播放页大图换小）
    static func store(_ img: UIImage, key: String) {
        if let old = cache.object(forKey: key as NSString),
           old.size.width * old.scale >= img.size.width * img.scale {
            return
        }
        let cost = Int(img.size.width * img.scale
                       * img.size.height * img.scale * 4)
        cache.setObject(img, forKey: key as NSString, cost: cost)
    }
    /// 同一张封面同时只下一次：列表里几十行同图/同专辑一起出现时，
    /// 以前每行各下一份，慢还闪
    private static var inflight: [String: Task<UIImage?, Never>] = [:]
    private static let lock = NSLock()
    static func task(for key: String,
                     make: @escaping () async -> UIImage?) -> Task<UIImage?, Never> {
        lock.lock(); defer { lock.unlock() }
        if let t = inflight[key] { return t }
        let t = Task<UIImage?, Never> {
            let img = await make()
            lock.lock(); inflight[key] = nil; lock.unlock()
            return img
        }
        inflight[key] = t
        return t
    }
    /// 封面地址归一：网易云同一张图带 ?param=140y140 / 300y300
    /// 是同一张，缓存只记一份，不然列表小图和播放页大图各存一份、
    /// 还互相顶掉，打开就消失再出现
    /// 拿够大的图：网易云封面地址常带 ?param=140y140 小图，
    /// 直接下就是小图放大、糊。照网页 largeCoverUrl 把 param
    /// 换成需要的尺寸（至少 600）；QQ/酷我地址本身是大图，
    /// 加 param 反而可能坏，原样用，只升 https。
    static func largeURL(_ url: String, pixels: CGFloat) -> String {
        var u = url.trimmingCharacters(in: .whitespaces)
        if u.hasPrefix("http://") { u = "https://" + u.dropFirst(7) }
        guard u.contains("music.126.net") else { return u }
        let px = Int(min(max(pixels, 600), 1200))
        if let r = u.range(of: "param=") {
            let tail = u[r.upperBound...]
            let end = tail.firstIndex(of: "&") ?? tail.endIndex
            u = String(u[..<r.upperBound]) + "\(px)y\(px)"
                + String(tail[end...])
            return u
        }
        return u + (u.contains("?") ? "&" : "?") + "param=\(px)y\(px)"
    }
    static func normalize(_ url: String) -> String {
        var u = url.trimmingCharacters(in: .whitespaces)
        if u.hasPrefix("http://") { u = "https://" + u.dropFirst(7) }
        if let q = u.firstIndex(of: "?") { u = String(u[..<q]) }
        return u
    }
}

/// 动态封面视频：静音循环播，盖在静态封面上；
/// 暂停时跟着停，地址变了换新视频。
struct DynamicCoverVideo: UIViewRepresentable {
    let url: String
    let playing: Bool

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        var queuePlayer: AVQueuePlayer?
        var looper: AVPlayerLooper?
        var currentURL: String = ""
    }

    func makeUIView(context: Context) -> PlayerView {
        let v = PlayerView()
        v.backgroundColor = .clear
        v.playerLayer.videoGravity = .resizeAspectFill
        v.isUserInteractionEnabled = false
        return v
    }

    func updateUIView(_ v: PlayerView, context: Context) {
        if v.currentURL != url {
            v.currentURL = url
            v.looper?.disableLooping()
            v.queuePlayer?.pause()
            v.queuePlayer = nil
            v.looper = nil
            if let u = API.webURL(url) {
                let item = AVPlayerItem(url: u)
                let qp = AVQueuePlayer()
                qp.isMuted = true
                v.looper = AVPlayerLooper(player: qp, templateItem: item)
                v.queuePlayer = qp
                v.playerLayer.player = qp
            } else {
                v.playerLayer.player = nil
            }
        }
        if playing {
            v.queuePlayer?.play()
        } else {
            v.queuePlayer?.pause()
        }
    }

    static func dismantleUIView(_ v: PlayerView, coordinator: ()) {
        v.looper?.disableLooping()
        v.queuePlayer?.pause()
        v.playerLayer.player = nil
    }
}

/// 播放页封面：静态图打底，有动态封面就叠视频在上面，
/// 尺寸圆角和静态封面一模一样，飞入回落量位置不受影响。
struct PlayerCover: View {
    @EnvironmentObject var player: Player
    let song: Song
    var size: CGFloat
    var cornerRadius: CGFloat
    var body: some View {
        ZStack {
            SongCoverImage(song: song, size: size,
                           cornerRadius: cornerRadius, onDark: true)
            if player.dynamicCoverKey == song.key,
               !player.dynamicCoverURL.isEmpty {
                DynamicCoverVideo(url: player.dynamicCoverURL,
                                  playing: player.isPlaying)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(
                        cornerRadius: cornerRadius, style: .continuous))
                    .allowsHitTesting(false)
                    // 动态封面后到时淡入盖上，不在过渡结尾
                    // 突然闪现一张动图
                    .transition(.opacity)
            }
        }
        .frame(width: size, height: size)
        .animation(.easeInOut(duration: 0.35),
                   value: player.dynamicCoverURL)
    }
}

/// 歌曲封面只接当前音源：这首歌自带的直接摆，没封面
/// 就后台去它自己那个平台认同一首拿，认不到空着，
/// 不拿别的平台的封面顶。
struct SongCoverImage: View {
    @EnvironmentObject var state: AppState
    let song: Song
    var size: CGFloat = 52
    var cornerRadius: CGFloat? = nil
    var onDark: Bool = false
    var maxPixelCap: CGFloat = 1200
    // 默认按显示尺寸×3 解码：小图不解 600 大图拖滚动，
    // 播放页大图尺寸大自然解大图，缓存不够大时自动升级
    var minPixel: CGFloat = 0
    @State private var resolved: String = ""
    @State private var resolvedKey: String = ""
    private var taskKey: String {
        song.key + "|" + state.selectedSources.joined(separator: ",")
    }
    private var shownURL: String {
        if resolvedKey == taskKey { return resolved }
        return song.cover
    }
    var body: some View {
        CoverImage(url: shownURL, size: size,
                   cornerRadius: cornerRadius, onDark: onDark,
                   maxPixelCap: maxPixelCap, minPixel: minPixel)
            .task(id: taskKey) {
                // 没封面、或 Apple 资料库记号抽不到真图，
                // 都去它自己平台补；记号摆着不等于有图，
                // 以前只认空封面，云端歌就一直灰
                let needFill = shownURL.isEmpty
                    || AppleDirect.isLibraryCover(shownURL)
                guard needFill else { return }
                if shownURL.isEmpty {
                    try? await Task.sleep(
                        nanoseconds: 300_000_000)
                }
                guard !Task.isCancelled else { return }
                let key = taskKey
                let cover = await API.matchedCover(song: song)
                guard !Task.isCancelled, !cover.isEmpty
                else { return }
                resolved = cover
                resolvedKey = key
            }
    }
}

struct CoverImage: View {
    @EnvironmentObject var state: AppState
    let url: String
    var size: CGFloat = 52
    var cornerRadius: CGFloat? = nil
    var onDark: Bool = false
    /// 解码上限：默认按显示尺寸×3（Retina）拿够大，
    /// 背景虚化那种不用大图的传小一点省内存
    var maxPixelCap: CGFloat = 1200
    /// 解码下限：默认 0 即显示尺寸×3，小图不解 600 大图；
    /// 需要更大图的处所显式传
    var minPixel: CGFloat = 0
    @State private var image: UIImage?
    @State private var loadedURL: String = ""
    // 缓存只按封面地址记，不按尺寸：列表小图、播放页大图、横屏、
    // 沉浸缩放用的是同一张，进播放页/转屏/缩放直接摆出来，不先空一下。
    // 图不够大时先摆已有的，后台再解大图换上，只变清、不闪空。
    private var memoryKey: String { CoverMemory.normalize(url) }
    var body: some View {
        Group {
            if let shown = (loadedURL == url ? image : nil)
                ?? CoverMemory.pinnedImage(memoryKey)
                ?? CoverMemory.cache.object(forKey: memoryKey as NSString) {
                Image(uiImage: shown).resizable().scaledToFill()
            } else {
                ZStack {
                    // 播放页封面没出来时不摆灰块占位，背景直接透出来
                    if !onDark {
                        G.cardSoft
                        Image(systemName: "music.note")
                            .foregroundStyle(G.inkFaint)
                    }
                }
            }
        }
        // 只掐图本身的换图动画，不掐外框：以前整块掐掉，沉浸时
        // 封面尺寸变化不跟动画、直接跳一帧，和周围布局对不上
        .transaction { $0.animation = nil }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius ?? size * 0.16, style: .continuous))
        .task(id: memoryKey + "|" + String(Int(size))) { await load() }
    }
    private func load() async {
        let wantURL = url
        // 按显示尺寸×3 拿图，至少 600：列表小图和播放页大图
        // 共用一份缓存，先在列表下过小图、进播放页放大就糊，
        // 所以下限就按大图下（照网页直接大图）
        let maxPixel = min(max(size * 3, minPixel), maxPixelCap)
        guard !wantURL.isEmpty else {
            image = nil; loadedURL = wantURL; return
        }
        // Apple 资料库封面没有网址（apple-cover:// 记号），
        // 图在本地封面缓存/资料库里，下面先读本地再说
        // 下就下 1200 大图存本地：列表小图先下的 600 存死了，
        // 歌单头图/播放页再放大就糊，还永远不升级
        let u = API.webURL(CoverMemory.largeURL(wantURL,
                                                pixels: 1200))
        if let hit = CoverMemory.cache.object(forKey: memoryKey as NSString) {
            image = hit
            loadedURL = wantURL
            if size >= 300 { CoverMemory.pin(hit, key: memoryKey) }
            // 已有图够大就不用再解；不够大先摆着，下面后台解大图换上
            if hit.size.width * hit.scale >= maxPixel * 0.9 { return }
        }
        let key = "cover:" + memoryKey
        let disk = state.coverCache
        let memKey = memoryKey
        // 本地有就直接用本地，不重下、不消失再出现；
        // 封面缓存上限同歌曲（设置里那个数），超了删最久没用的。
        let img = await CoverMemory.task(for: memKey + "|\(Int(maxPixel))") {
            // 正在看的格子优先解，别排在预备队列后面迟到弹出
            await Task.detached(priority: .userInitiated) { () -> UIImage? in
                // 本地有就直接用本地，不重下、不等网络：
                // 以前本地是小图就先等网络下大图，图迟迟不出来，
                // 而且存的时候本地已有又不给换，等于每次都白等一遍
                var fallback: UIImage? = nil
                if let data = disk.data(for: key),
                   let decoded = downsampledImage(data: data, maxPixel: maxPixel) {
                    CoverMemory.store(decoded, key: memKey)
                    // 本地图够大直接用；不够大先摆着，
                    // 下面下大图换掉本地那份小图
                    if decoded.size.width * decoded.scale
                        >= maxPixel * 0.9 { return decoded }
                    fallback = decoded
                }
                // Apple 资料库封面：本地没有就从资料库抽图存下，
                // 切到 Apple 眼前这格马上出图，不等后台全抓完
                if AppleDirect.isLibraryCover(wantURL) {
                    guard let data = AppleDirect.libraryCoverData(
                            ref: wantURL),
                          let decoded = downsampledImage(
                            data: data, maxPixel: maxPixel)
                    else { return nil }
                    CoverMemory.store(decoded, key: memKey)
                    return decoded
                }
                guard let u else { return fallback }
                // 本地没有/坏了/太小才下；旧小图删掉换大图
                disk.remove(key)
                var req = URLRequest(url: u)
                req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
                guard let (raw, resp) = try? await URLSession.shared.data(for: req),
                      (resp as? HTTPURLResponse)?.statusCode == 200,
                      let img = downsampledImage(data: raw, maxPixel: 1200),
                      let jpg = img.jpegData(compressionQuality: 0.9),
                      let decoded = downsampledImage(data: jpg, maxPixel: maxPixel)
                else {
                    // 大图没下成，把删掉的小图存回去，不丢缓存
                    if let fallback,
                       let jpg = fallback.jpegData(
                           compressionQuality: 0.9) {
                        disk.store(data: jpg, for: key)
                    }
                    return fallback
                }
                // 存 1200 以内的大图，不存几 MB 原图；坏图/404 页不存
                disk.store(data: jpg, for: key)
                CoverMemory.store(decoded, key: memKey)
                return decoded
            }.value
        }.value
        guard !Task.isCancelled, wantURL == url, let img else { return }
        image = img
        loadedURL = wantURL
        // 大图（头图/播放页）钉住，滑远再回来不重解码
        if size >= 300 { CoverMemory.pin(img, key: memoryKey) }
    }
}

struct SongRow: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    let song: Song
    var number: Int? = nil
    /// 下载标记由列表一次算好传进来；没传才自己查（单行用处）
    var downloaded: Bool? = nil
    var body: some View {
        let now = player.current?.key == song.key
        HStack(spacing: 12) {
            if let number {
                Text("\(number)")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 22)
                    .foregroundStyle(number <= 3 ? G.ink : G.inkFaint)
            } else if state.songCoverOn {
                SongCoverImage(song: song, size: 52)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title).font(.system(size: 15, weight: now ? .semibold : .medium))
                    .foregroundStyle(now ? G.blue : G.ink).lineLimit(1)
                    .minimumScaleFactor(0.6).allowsTightening(true)
                Text(song.artist).font(.system(size: 13))
                    .foregroundStyle(G.inkSoft).lineLimit(1)
                    .minimumScaleFactor(0.65).allowsTightening(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if downloaded ?? (player.songCache.peekURL(for: song.key) != nil) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.caption).foregroundStyle(G.inkFaint)
            }
            Text(song.durationText).font(.system(size: 13)).foregroundStyle(G.inkFaint)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
    }
}

/// 列表专用轻行：只吃摆好的值、Equatable，不观察全局状态，
/// 封面只解 156px 小图。以前通用 SongRow 每行观察
/// AppState+Player，封面按 600px 解，滑动一屏十几行一起
/// 重画+解大图，120 帧每帧 8 毫秒根本不够。
private struct ListSongRow: View, Equatable {
    let song: Song
    let number: Int?
    let now: Bool
    let coverOn: Bool
    let downloaded: Bool
    let sourceSignature: String
    let isLast: Bool
    var body: some View {
        HStack(spacing: 12) {
            if let number {
                Text("\(number)")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 22)
                    .foregroundStyle(number <= 3 ? G.ink : G.inkFaint)
            } else if coverOn {
                QueueSongCoverImage(song: song,
                                    sourceSignature: sourceSignature)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title)
                    .font(.system(size: 15,
                                  weight: now ? .semibold : .medium))
                    .foregroundStyle(now ? G.blue : G.ink)
                    .lineLimit(1)
                Text(song.artist).font(.system(size: 13))
                    .foregroundStyle(G.inkSoft).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if downloaded {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.caption).foregroundStyle(G.inkFaint)
            }
            Text(song.durationText).font(.system(size: 13))
                .foregroundStyle(G.inkFaint)
        }
        .padding(.horizontal, 12)
        .frame(height: number == nil ? 68 : 54)
        .overlay(alignment: .bottom) {
            if !isLast {
                Rectangle().fill(G.line).frame(height: 1)
                    .padding(.leading, number == nil ? 76 : 46)
            }
        }
        .contentShape(Rectangle())
    }
}

/// 收藏弹窗选歌单：我喜欢的音乐和每个本地歌单都在，
/// 已在里面的打勾，点一下加进去、再点一下拿出来，
/// 选完点完成关。收藏不再只进设置里预设的那一个。
struct FavoritePlaylistPicker: View {
    let song: Song
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    // 我喜欢首数认当前账号/同步歌单那份真数，
    // 不摆本地收藏那几首冒充（实际 1001 首摆成 1 首就是这个）
    private var likedCount: Int {
        if state.activeAccount != nil {
            return max(state.accountLikedPlaylist?.count ?? 0,
                       state.accountLikedSongs.count)
        }
        if let pl = state.likedPlaylist { return pl.count }
        return state.favorites.count
    }
    private var inLiked: Bool {
        state.accountLikedKeys.contains(song.key)
            || state.favorites.contains { $0.key == song.key }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        state.toggleLikedSong(song)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "heart.fill")
                                .foregroundStyle(.red)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("我喜欢的音乐")
                                    .foregroundStyle(G.ink)
                                Text("\(likedCount) 首")
                                    .font(.system(size: 13))
                                    .foregroundStyle(G.inkFaint)
                            }
                            Spacer()
                            if inLiked {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(G.blue)
                            }
                        }
                    }
                }
                Section {
                    ForEach(state.localPlaylists) { pl in
                        Button {
                            state.toggleSong(song,
                                             inLocalPlaylist: pl.id)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "music.note.list")
                                    .foregroundStyle(G.inkFaint)
                                    .frame(width: 24)
                                VStack(alignment: .leading,
                                       spacing: 2) {
                                    Text(pl.name)
                                        .foregroundStyle(G.ink)
                                    Text("\(pl.songs.count) 首")
                                        .font(.system(size: 13))
                                        .foregroundStyle(G.inkFaint)
                                }
                                Spacer()
                                if pl.songs.contains(
                                    where: { $0.key == song.key }) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(G.blue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("收藏到歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        // 打开就拿最新：账号歌单/首数后台刷新，
        // Mof歌单拉云端合并，弹窗里数字和打勾跟着变
        .task {
            state.refreshAccountDataIfStale()
            await state.pullCloud()
        }
    }
}

/// 分享链接：好友/朋友圈点开是网页在线播放页，
/// 直接听这一首，像网易云分享页那样
func songShareURL(_ song: Song) -> URL {
    // 干净短链接走 mmmmmof.us.ci：不带一串参数，
    // 音频封面走我们服务器转发，微信卡片能发。
    // 网易云/QQ 服务端按编号查歌名歌手封面；
    // 其他源把歌名歌手时长编码进路径一段。
    let id = song.remoteId.addingPercentEncoding(
        withAllowedCharacters: .alphanumerics
            .union(CharacterSet(charactersIn: "-_.")))
        ?? song.remoteId
    var path = "/s/\(song.source)/\(id)"
    if song.source != "netease" && song.source != "qq" {
        let raw = "\(song.title)\n\(song.artist)\n"
            + String(song.durationMs)
        let b64 = Data(raw.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        path += "/\(b64)"
    }
    return URL(string: "https://mmmmmof.us.ci" + path)
        ?? URL(string: "https://mmmmmof.us.ci/")!
}

/// 复制兜底文字：歌名 - 歌手 加干净链接。
func songShareText(_ song: Song) -> String {
    "\(song.title) - \(song.artist)\n"
        + songShareURL(song).absoluteString
}

/// 分享卡片：封面做图标，标题歌名歌手，链接分享页。
/// 分享页音频走我们服务器转发，不直接走网易云域名。
final class SongShareSource: NSObject, UIActivityItemSource {
    let song: Song
    let image: UIImage?
    init(song: Song, image: UIImage?) {
        self.song = song
        self.image = image
    }
    func activityViewControllerPlaceholderItem(
        _ activityViewController: UIActivityViewController)
        -> Any { songShareURL(song) }
    func activityViewController(
        _ activityViewController: UIActivityViewController,
        itemForActivityType activityType: UIActivity.ActivityType?)
        -> Any? { songShareURL(song) }
    func activityViewControllerLinkMetadata(
        _ activityViewController: UIActivityViewController)
        -> LPLinkMetadata? {
        let meta = LPLinkMetadata()
        meta.title = "\(song.title) - \(song.artist)"
        meta.originalURL = songShareURL(song)
        meta.url = songShareURL(song)
        if let image {
            let provider = NSItemProvider(object: image)
            meta.imageProvider = provider
            meta.iconProvider = provider
        }
        return meta
    }
}

/// 兜底复制：微信拦链接时，复制文字加链接粘贴发，
/// 封面也能单独复制粘贴发。
final class CopyShareLinkActivity: UIActivity {
    let song: Song
    init(song: Song) { self.song = song }
    override var activityType: UIActivity.ActivityType? {
        UIActivity.ActivityType("mof.copyShareLink")
    }
    override var activityTitle: String? { "复制链接" }
    override var activityImage: UIImage? {
        UIImage(systemName: "link")
    }
    override class var activityCategory: UIActivity.Category {
        .action
    }
    override func canPerform(
        withActivityItems activityItems: [Any]) -> Bool { true }
    override func perform() {
        UIPasteboard.general.string = songShareText(song)
        activityDidFinish(true)
    }
}

final class CopyCoverActivity: UIActivity {
    let image: UIImage?
    init(image: UIImage?) { self.image = image }
    override var activityType: UIActivity.ActivityType? {
        UIActivity.ActivityType("mof.copyCover")
    }
    override var activityTitle: String? { "复制封面" }
    override var activityImage: UIImage? {
        UIImage(systemName: "photo")
    }
    override class var activityCategory: UIActivity.Category {
        .action
    }
    override func canPerform(
        withActivityItems activityItems: [Any]) -> Bool {
        image != nil
    }
    override func perform() {
        if let image { UIPasteboard.general.image = image }
        activityDidFinish(true)
    }
}

/// 弹分享面板：先拿封面（没有拿 Mof Logo）做面板图标，
/// 拿不到也不挡分享，照样弹。
func presentSongShare(_ song: Song) {
    // 先后台打开一次分享页，把预览封面备进服务端缓存，
    // 微信抓卡片时封面直接命中，不等源站慢慢下图。
    Task.detached(priority: .utility) {
        _ = try? await URLSession.shared.data(
            from: songShareURL(song))
    }
    Task { @MainActor in
        // 没封面的歌先按严格同歌找一张封面再分享，
        // 每条卡片都要有封面，不摆空图
        var song = song
        if song.cover.isEmpty {
            let q = song.title + " " + song.artist
            let hits = await API.search(q, source: song.source)
            if let hit = hits.first(where: {
                API.sameSong($0, as: song) && !$0.cover.isEmpty
            }) { song.cover = hit.cover }
        }
        var image: UIImage? = nil
        let coverKey = CoverMemory.normalize(song.cover)
        image = CoverMemory.cache.object(
            forKey: coverKey as NSString)
        if image == nil {
            let coverHTTPS = song.cover
                .replacingOccurrences(of: "http://",
                                      with: "https://")
            let urlText = coverHTTPS.hasPrefix("https://")
                ? coverHTTPS
                : "https://mmmmmof.us.ci/mof-logo.png"
            if let url = URL(string: urlText) {
                var req = URLRequest(url: url)
                req.timeoutInterval = 3
                if let (data, _) = try? await URLSession.shared
                    .data(for: req) {
                    image = UIImage(data: data)
                }
            }
        }
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).first,
              let root = scene.windows.first(
                where: { $0.isKeyWindow })?.rootViewController
        else { return }
        var top = root
        while let presented = top.presentedViewController {
            top = presented
        }
        let vc = UIActivityViewController(
            activityItems: [
                "\(song.title) - \(song.artist) · Mof Music",
                SongShareSource(song: song, image: image)],
            applicationActivities: [
                CopyShareLinkActivity(song: song),
                CopyCoverActivity(image: image)])
        vc.popoverPresentationController?.sourceView = top.view
        top.present(vc, animated: true)
    }
}

/// 这首歌所在的那张专辑：QQ 封面里带专辑编号直接认，
/// 网易云查歌曲详情里的专辑，其他源按严格同歌去
/// 网易云/QQ 找同一首再认它的专辑，不认翻唱另一版。
func resolveSongAlbum(_ song: Song) async -> AlbumInfo? {
    if song.source == "qq",
       let album = await qqAlbum(fromCover: song.cover,
                                 artist: song.artist) {
        return album
    }
    if song.source == "netease",
       let album = await neteaseAlbum(songId: song.remoteId,
                                      artist: song.artist) {
        return album
    }
    let q = song.title + " " + song.artist
    let neHits = await API.search(q, source: "netease")
    if let hit = neHits.first(where: { API.sameSong($0, as: song) }),
       let album = await neteaseAlbum(songId: hit.remoteId,
                                      artist: song.artist) {
        return album
    }
    let qqHits = await API.search(q, source: "qq")
    if let hit = qqHits.first(where: { API.sameSong($0, as: song) }) {
        return await qqAlbum(fromCover: hit.cover,
                             artist: song.artist)
    }
    return nil
}

private func qqAlbum(fromCover cover: String,
                     artist: String) async -> AlbumInfo? {
    // QQ 专辑封面地址形如 .../T002R500x500M000<专辑编号>.jpg
    guard let start = cover.range(of: "M000"),
          let end = cover.range(of: ".jpg",
                                range: start.upperBound..<cover.endIndex)
    else { return nil }
    let mid = String(cover[start.upperBound..<end.lowerBound])
    guard !mid.isEmpty else { return nil }
    let stub = AlbumInfo(id: 0, name: "", cover: cover, count: 0,
                         publishTime: 0, source: "qq",
                         remoteId: mid, artist: artist)
    let detail = await API.albumSongs(album: stub)
    guard !detail.name.isEmpty else { return nil }
    return AlbumInfo(id: 0, name: detail.name, cover: cover,
                     count: detail.songs.count,
                     publishTime: detail.publishTime,
                     source: "qq", remoteId: mid,
                     artist: detail.artist.isEmpty
                         ? artist : detail.artist)
}

private func neteaseAlbum(songId: String,
                          artist: String) async -> AlbumInfo? {
    guard !songId.isEmpty,
          songId.allSatisfy({ $0.isNumber }) else { return nil }
    let url = "https://music.163.com/api/song/detail/?id="
        + songId + "&ids=%5B" + songId + "%5D"
    let d = await API.externalJSON(
        url, referer: "https://music.163.com/")
    let first = ((d?["songs"] as? [[String: Any]]) ?? []).first
    let album = (first?["album"] as? [String: Any])
        ?? (first?["al"] as? [String: Any]) ?? [:]
    guard let aid = (album["id"] as? NSNumber)?.int64Value,
          aid > 0 else { return nil }
    let name = album["name"] as? String ?? ""
    guard !name.isEmpty else { return nil }
    var cover = album["picUrl"] as? String ?? ""
    if cover.hasPrefix("http://") {
        cover = "https://" + cover.dropFirst("http://".count)
    }
    return AlbumInfo(id: aid, name: name, cover: cover, count: 0,
                     publishTime: (album["publishTime"]
                         as? NSNumber)?.doubleValue ?? 0,
                     source: "netease", remoteId: String(aid),
                     artist: artist)
}

/// 歌曲列表卡：真懒加载。整单只给 LazyVStack 一个下标范围，
/// 系统只建屏幕上那十几行，滑到哪建到哪；不再先摆 48 首
/// 再后台每 400 毫秒补 160 首反复重排整列，也不用等高
/// 空位和几万 pt 高的 clipShape/描边层拖合成。
extension Notification.Name {
    /// 定位当前歌：先把列表窗口挪到那首附近再滚动，
    /// 窗口外没有真行，scrollTo 找不到目标
    static let mofLocateSongRow =
        Notification.Name("MofLocateSongRow")
}

struct SongCardList: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    let songs: [Song]
    var numbered = false
    /// 歌单内列表：长按多出下一首播放/分享
    var playlistMenu = false
    @Binding var showPlayer: Bool
    var onTapIndex: ((Int) -> Void)? = nil
    var onLastAppear: (() -> Void)? = nil
    @State private var downloadedKeys: Set<String> = []
    @State private var favSong: Song? = nil
    var body: some View {
        // 回退到做左滑下一首之前的歌单滑动：整单一个
        // LazyVStack 真懒加载，滑到哪建到哪；不再窗口化
        // 空位顶高、不再滑动中写窗口状态重排整列。
        // 长按下一首播放保留。
        let currentKey = player.current?.key ?? ""
        let signature = state.selectedSources.joined(separator: ",")
        LazyVStack(spacing: 0) {
            ForEach(0..<songs.count, id: \.self) { i in
                let song = songs[i]
                ListSongRow(song: song,
                            number: numbered ? i + 1 : nil,
                            now: song.key == currentKey,
                            coverOn: state.songCoverOn,
                            downloaded: downloadedKeys.contains(song.key),
                            sourceSignature: signature,
                            isLast: i == songs.count - 1)
                    .equatable()
                    .id(i)
                    .onTapGesture {
                        if let onTapIndex { onTapIndex(i) }
                        else {
                            player.play(songs: songs, startAt: i)
                            showPlayer = true
                        }
                    }
                    .onAppear {
                        if i >= max(0, songs.count - 10) {
                            onLastAppear?()
                        }
                    }
                    .contextMenu {
                        Button {
                            favSong = song
                        } label: {
                            Label("收藏到歌单", systemImage: "heart")
                        }
                        if playlistMenu {
                            Button {
                                player.playNext(song)
                            } label: {
                                Label("下一首播放",
                                      systemImage: "forward.end.fill")
                            }
                            Button {
                                // 等长按菜单收完再弹分享面板
                                DispatchQueue.main.asyncAfter(
                                    deadline: .now() + 0.35) {
                                    presentSongShare(song)
                                }
                            } label: {
                                Label("分享",
                                      systemImage: "square.and.arrow.up")
                            }
                        }
                    }
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(G.card))
        .sheet(item: $favSong) { picked in
            FavoritePlaylistPicker(song: picked)
                .environmentObject(state)
        }
        .task(id: "warm|\(songs.count)|\(songs.first?.key ?? "")") {
            // 刚进歌单先让转场和第一下滑动跑完，
            // 预备地址延后半秒，不和出现那一下抢帧
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            await API.prefetchPlayURLs(Array(songs.prefix(12)))
        }
        .task(id: "dl|\(songs.count)|\(songs.first?.key ?? "")|\(songs.last?.key ?? "")") {
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            let keys = Set(songs.map(\.key))
            let found = await Task.detached(priority: .utility) {
                DiskCache.song.cachedKeysSnapshot()
                    .intersection(keys)
                    .filter { DiskCache.song.peekURL(for: $0) != nil }
            }.value
            if !Task.isCancelled, found != downloadedKeys {
                downloadedKeys = found
            }
        }
    }
}

/// 播放列表行封面专用小图：52pt 的行只解 156px（3 倍屏）。
/// 以前行里走通用 CoverImage，按至少 600px 解码、还要整张
/// 转一遍 JPEG 再解小图，快速滑动时一屏十几行一起解，
/// 120 帧每帧只有 8 毫秒，主线程和解码队列都被拖住。
/// 这里：内存小图缓存命中直接摆；磁盘有就只解 156px；
/// 没有才下（地址仍拿 600 图存盘，播放页大图照样够清），
/// 解码全在后台，不观察任何全局状态，行重画不牵连封面。
private struct QueueCoverImage: View {
    let url: String
    @State private var image: UIImage?
    @State private var loadedURL: String = ""

    private static let thumbs: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 900
        c.totalCostLimit = 48 * 1024 * 1024
        return c
    }()

    private var key: String { CoverMemory.normalize(url) }

    /// 行封面下载/解码并发门：快滑一屏十几行不一起抢 CPU
    private static let gate = SourceMatchGate(limit: 6)

    var body: some View {
        Group {
            if let shown = (loadedURL == url ? image : nil)
                ?? Self.thumbs.object(forKey: key as NSString)
                ?? CoverMemory.pinnedImage(key)
                ?? CoverMemory.cache.object(
                    forKey: key as NSString) {
                Image(uiImage: shown).resizable().scaledToFill()
            } else {
                ZStack {
                    G.cardSoft
                    Image(systemName: "music.note")
                        .foregroundStyle(G.inkFaint)
                }
            }
        }
        .transaction { $0.animation = nil }
        .frame(width: 52, height: 52)
        .clipShape(RoundedRectangle(cornerRadius: 52 * 0.16,
                                    style: .continuous))
        .task(id: key) { await load() }
    }

    private func load() async {
        let wantURL = url
        let memKey = key
        guard !wantURL.isEmpty else {
            image = nil; loadedURL = wantURL; return
        }
        if let hit = Self.thumbs.object(forKey: memKey as NSString) {
            image = hit; loadedURL = wantURL; return
        }
        let diskKey = "cover:" + memKey
        // 没缓存的图等行停稳再下：快滑划过的行任务被取消，
        // 不进下载队列抢帧；本地有的直接解不等待
        if DiskCache.cover.peekURL(for: diskKey) == nil,
           !AppleDirect.isLibraryCover(wantURL) {
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard !Task.isCancelled else { return }
            if let hit = Self.thumbs.object(
                forKey: memKey as NSString) {
                image = hit; loadedURL = wantURL; return
            }
        }
        await Self.gate.acquire()
        if Task.isCancelled {
            await Self.gate.release()
            return
        }
        let img = await CoverMemory.task(for: memKey + "|q156") {
            // 后台优先级解：快滑时一屏行一起解码，
            // 不跟滑动本身抢 CPU，封面晚一帧出来不卡手
            await Task.detached(priority: .utility) { () -> UIImage? in
                // 本地有就只解行要的 156px，不解 600 大图
                if let data = DiskCache.cover.data(for: diskKey),
                   let thumb = downsampledImage(data: data, maxPixel: 156) {
                    Self.thumbs.setObject(thumb, forKey: memKey as NSString,
                                         cost: 156 * 156 * 4)
                    return thumb
                }
                // Apple 资料库封面：从资料库抽图存下再解小图
                if AppleDirect.isLibraryCover(wantURL) {
                    guard let data = AppleDirect.libraryCoverData(
                            ref: wantURL),
                          let thumb = downsampledImage(
                            data: data, maxPixel: 156)
                    else { return nil }
                    Self.thumbs.setObject(thumb, forKey: memKey as NSString,
                                         cost: 156 * 156 * 4)
                    return thumb
                }
                guard let u = API.webURL(
                    CoverMemory.largeURL(wantURL, pixels: 600))
                else { return nil }
                var req = URLRequest(url: u)
                req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
                guard let (raw, resp) = try? await URLSession.shared.data(for: req),
                      (resp as? HTTPURLResponse)?.statusCode == 200,
                      let thumb = downsampledImage(data: raw, maxPixel: 156)
                else { return nil }
                // 原图不大就整份存盘，播放页放大照样清；
                // 太大的不存，免得封面缓存被原图撑爆，
                // 播放页打开时走它自己的路下大图存。
                if raw.count <= 600_000 {
                    DiskCache.cover.store(data: raw, for: diskKey)
                }
                Self.thumbs.setObject(thumb, forKey: memKey as NSString,
                                     cost: 156 * 156 * 4)
                return thumb
            }.value
        }.value
        await Self.gate.release()
        guard !Task.isCancelled, wantURL == url, let img else { return }
        image = img
        loadedURL = wantURL
    }
}

/// 播放列表行封面只接当前音源：自带的直接摆，没封面
/// 后台去它自己那个平台认。只吃摆好的值，
/// 不观察全局状态，滑动帧率不受影响。
private struct QueueSongCoverImage: View {
    let song: Song
    let sourceSignature: String
    @State private var resolved: String = ""
    @State private var resolvedKey: String = ""
    private var taskKey: String { song.key + "|" + sourceSignature }
    private var shownURL: String {
        if resolvedKey == taskKey { return resolved }
        return song.cover
    }
    var body: some View {
        QueueCoverImage(url: shownURL)
            .task(id: taskKey) {
                // 真封面摆着不用再认；没封面、或 Apple
                // 资料库记号抽不到真图，都去补。记号不等于
                // 有图，以前只认空封面，歌单内就全灰。
                // 等行停稳再认，打开/快滑不刷搜索。
                let needFill = shownURL.isEmpty
                    || AppleDirect.isLibraryCover(shownURL)
                guard needFill else { return }
                try? await Task.sleep(nanoseconds: 300_000_000)
                guard !Task.isCancelled else { return }
                let key = taskKey
                let cover = await API.matchedCover(song: song)
                guard !Task.isCancelled, !cover.isEmpty
                else { return }
                resolved = cover
                resolvedKey = key
            }
    }
}

/// 播放列表专用行：只吃摆好的值，不观察 Player/AppState。
/// 以前用通用 SongRow，每行都观察两个全局状态，播放状态、
/// 歌词、提示一变，屏幕上十几行全重画；每行渲染还要查一遍
/// 磁盘（下载图标，最多 7 次文件存在检查）——滑动时新行
/// 不停进屏，这些全压在每一帧里。现在行是 Equatable，
/// 内容没变 SwiftUI 直接跳过，下载标记由列表后台一次算好。
private struct QueueSongRow: View, Equatable {
    let song: Song
    let now: Bool
    let coverOn: Bool
    let downloaded: Bool
    let sourceSignature: String

    var body: some View {
        HStack(spacing: 12) {
            if coverOn {
                QueueSongCoverImage(song: song,
                                    sourceSignature: sourceSignature)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title)
                    .font(.system(size: 15,
                                  weight: now ? .semibold : .medium))
                    .foregroundStyle(now ? G.blue : G.ink).lineLimit(1)
                    .minimumScaleFactor(0.6).allowsTightening(true)
                Text(song.artist).font(.system(size: 13))
                    .foregroundStyle(G.inkSoft).lineLimit(1)
                    .minimumScaleFactor(0.65).allowsTightening(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if downloaded {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.caption).foregroundStyle(G.inkFaint)
            }
            Text(song.durationText).font(.system(size: 13))
                .foregroundStyle(G.inkFaint)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
    }
}

/// 播放列表滚动时钟盒子：只记时间，不触发重画。
private final class QueueScrollClock {
    var lastRowAppearAt = Date.distantPast
}

/// 播放列表专用：切模式换顺序时不整单一次全画。
/// 先只摆当前歌附近几十首，马上能上下滑；滑到离已摆
/// 边缘还十几首时就提前往那个方向补一大段，滚动跟得上；
/// 同时后台静默一小段一小段往两边补，直到整单摆完。
/// 没摆到的地方用等高空位顶着（每首固定 68 + 分隔线 1），
/// 总高度从一开始就是整单高度，补行时空位同步缩掉，
/// 列表不跳、滚动位置不漂，定位当前歌一次就准。
///
/// 120 帧滑动：行是 Equatable 轻行（见 QueueSongRow），
/// 封面只解 156px 小图，下载标记后台一次算好不在渲染里
/// 查磁盘，预备地址等行停稳 0.4 秒才备（快速划过的行
/// 不起网络任务抢帧），静默补行只在没滚动时补、补得
/// 少而大段，打开列表期间挂 120 帧驱动不让系统降帧。
struct QueueWindowList: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    /// 原队列的歌，order 是摆的顺序（存原下标）
    let songs: [Song]
    let order: [Int]
    /// 当前歌在摆的顺序里的位置
    let currentPos: Int
    /// 顺序版本：变了就只重摆当前歌附近
    let version: Int
    var onTapIndex: (Int) -> Void
    /// 顺序变了、附近重摆好之后回调，父层再定位当前歌
    var onOrderReset: () -> Void = {}

    /// 先摆当前歌上下各多少首
    private static let nearRadius = 24
    /// 滑到离边缘剩多少首就提前补
    private static let scrollLead = 16
    /// 滚动时一次往那个方向补多少首：补大段、次数少，
    /// 每次补行都要重排一次列表，次数越少掉帧越少
    private static let scrollChunk = 192

    @State private var low: Int
    @State private var high: Int
    @State private var seenVersion: Int
    /// 已下载到本地的歌 key：后台一次算好，行渲染只查集合
    @State private var downloadedKeys: Set<String> = []
    /// 最近一次有行进屏的时间（滚动中）：静默补行避开滚动。
    /// 放引用盒子里不放 @State，不然每行进屏改一次时间
    /// 就触发整列重画，滑动更卡。
    @State private var scrollClock = QueueScrollClock()
    @State private var favSong: Song? = nil

    init(songs: [Song], order: [Int], currentPos: Int, version: Int,
         onTapIndex: @escaping (Int) -> Void,
         onOrderReset: @escaping () -> Void = {}) {
        self.songs = songs
        self.order = order
        self.currentPos = currentPos
        self.version = version
        self.onTapIndex = onTapIndex
        self.onOrderReset = onOrderReset
        let count = order.count
        let pos = min(max(0, currentPos), max(0, count - 1))
        _low = State(initialValue: max(0, pos - Self.nearRadius))
        _high = State(initialValue: min(count, pos + Self.nearRadius + 1))
        _seenVersion = State(initialValue: version)
    }

    private var count: Int { order.count }

    private func songAt(_ i: Int) -> Song? {
        guard order.indices.contains(i),
              songs.indices.contains(order[i]) else { return nil }
        return songs[order[i]]
    }

    var body: some View {
        LazyVStack(spacing: 0) {
            if low > 0 {
                Color.clear.frame(height: CGFloat(low) * 69)
            }
            ForEach(low..<high, id: \.self) { i in
                if let song = songAt(i) {
                    QueueSongRow(song: song,
                                 now: i == currentPos,
                                 coverOn: state.songCoverOn,
                                 downloaded: downloadedKeys
                                     .contains(song.key),
                                 sourceSignature: state.selectedSources
                                     .joined(separator: ","))
                        .equatable()
                        .frame(height: 68)
                        .id(i)
                        .onTapGesture { onTapIndex(i) }
                        .onAppear {
                            expandForScroll(visible: i)
                        }
                        // 播放列表长按：收藏到歌单、下一首播放（插队）
                        .contextMenu {
                            Button("收藏到歌单") { favSong = song }
                            Button {
                                player.playNext(song)
                            } label: {
                                Label("下一首播放",
                                      systemImage: "forward.end.fill")
                            }
                        }
                    if i < count - 1 {
                        Rectangle().fill(G.line)
                            .frame(height: 1)
                            .padding(.leading, 76)
                    }
                }
            }
            if high < count {
                Color.clear.frame(
                    height: CGFloat(count - high) * 69 - 1)
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 4)
        // 卡片底直接画圆角形，不再对整列几万 pt 高的列表
        // 做 clipShape 裁剪层，滚动合成少一层大裁剪
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(G.card))
        .sheet(item: $favSong) { song in
            FavoritePlaylistPicker(song: song)
                .environmentObject(state)
        }
        .onAppear {
            // 打开列表期间挂 120 帧驱动：系统不把刷新率
            // 降回 60，滑动按 120 帧走；关掉就撤，不常驻
            MorphFrameRateDriver.shared.run(seconds: 600)
            // 关掉期间换了顺序/当前歌跑出已摆范围，打开先摆附近
            if seenVersion != version
                || !(low <= currentPos && currentPos < high) {
                resetWindow()
            }
        }
        .onDisappear {
            MorphFrameRateDriver.shared.stop()
        }
        .onChange(of: version) { _ in
            resetWindow()
            DispatchQueue.main.async { onOrderReset() }
        }
        // 下载标记后台一次算好：换顺序/切歌后重算，
        // 结果没变就不赋值、不触发整列重画
        .task(id: "\(version)-\(currentPos)") {
            let keys = Set(songs.map(\.key))
            let found = await Task.detached(priority: .utility) {
                DiskCache.song.cachedKeysSnapshot().intersection(keys)
                    .filter { DiskCache.song.peekURL(for: $0) != nil }
            }.value
            if !Task.isCancelled, found != downloadedKeys {
                downloadedKeys = found
            }
        }
    }

    private func resetWindow() {
        seenVersion = version
        let pos = min(max(0, currentPos), max(0, count - 1))
        low = max(0, pos - Self.nearRadius)
        high = min(count, pos + Self.nearRadius + 1)
    }

    /// 滚动提前补：看见的行离已摆边缘还剩二十几首，
    /// 就往那个方向先补一大段，手指滑到之前行已摆好。
    private func expandForScroll(visible i: Int) {
        if i < low + Self.scrollLead, low > 0 {
            low = max(0, low - Self.scrollChunk)
        }
        if i >= high - Self.scrollLead, high < count {
            high = min(count, high + Self.scrollChunk)
        }
    }
}

struct SectionHead: View {
    let title: String
    var count: String = ""
    /// 首数挨着标题写（今日推荐 30 首），不推到右边远处；
    /// 挨着时也不撑满整行，不然旁边的播放推荐按钮被挤出屏幕
    var countBesideTitle: Bool = false
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(G.ink)
            if !countBesideTitle { Spacer() }
            if !count.isEmpty {
                Text(count).font(.system(size: 13)).foregroundStyle(G.inkFaint)
            }
        }
        .padding(.top, 12).padding(.bottom, 10)
    }
}

/// 账号头像：有真头像摆真头像；Apple 免费自签拿不到
/// 用户头像，摆名字首字圆（照 Apple 主页右上角），
/// 不拿歌单封面冒充头像。旧包存错的封面头像也不摆。
struct AccountAvatarView: View {
    let account: MusicAccount
    let size: CGFloat
    var body: some View {
        if account.platform != "apple",
           !account.avatar.isEmpty,
           !AppleDirect.isLibraryCover(account.avatar) {
            CoverImage(url: account.avatar, size: size)
                .frame(width: size, height: size)
                .clipShape(Circle())
        } else {
            ZStack {
                Circle().fill(LinearGradient(
                    colors: [Color(red: 0.45, green: 0.52,
                                   blue: 0.95),
                             Color(red: 0.62, green: 0.45,
                                   blue: 0.92)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing))
                Text(String(account.nickname
                    .trimmingCharacters(in: .whitespaces)
                    .first ?? "A"))
                    .font(.system(size: size * 0.44,
                                  weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
        }
    }
}

// MARK: - 主页（照网页：大标题、推荐歌单网格、今日推荐列表）

struct HomeView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Binding var showPlayer: Bool
    // 打开先摆上次缓存的那版，后台刷新好了再换，不先空着。
    // 同步了只摆这个用户自己的缓存，没同步才摆默认的，两份不混。
    @State private var recommend: [Song] = HomeCache.initialRecommend()
    // Apple 真卡：电台/艺人/精选集/专辑/官方歌单
    @State private var appleCards: [AppleDirect.HomeCard] = []
    @State private var appleRecommendMoreBusy = false
    // 无限推荐这轮已经摆过的歌：下拉换一批时避开，
    // 不在两批之间来回换；池子刷完才重新开始
    @State private var recommendSeenKeys: Set<String> = []
    @State private var recommendUID: String = HomeCache.storedUID
    @State private var playlists: [PlaylistInfo] = HomeCache.playlists
    @State private var likedSongs: [Song] = []
    // 主页模式选了网易云同步歌单时，那个歌单的歌摆这里
    @State private var homeSongs: [Song] = []
    @State private var homeSongsKey: String = ""
    @State private var loading = false
    // 网易云登录后首页大图：我喜欢第一，后面每日推荐/雷达/漫游/相似
    @State private var accountLikedSongs: [Song] = []
    @State private var dailySongs: [Song] = []
    @State private var radarSongs: [Song] = []
    @State private var roamSongs: [Song] = []
    @State private var similarSongs: [Song] = []
    @State private var similarSeedId: String = ""
    @State private var extrasKey: String = ""
    @State private var extrasLoading = false
    // 切账号后旧平台那路还没回来的加载作废，
    // 不许晚到把新账号主页盖回旧平台
    @State private var homeLoadEpoch = 0
    var body: some View {
        NavigationStack {
            if state.homeStyle == "瀑布" {
                WaterfallView(showPlayer: $showPlayer, songs: waterfallSongs)
                    .toolbar(.hidden, for: .navigationBar)
                    .task { await load() }
                    .onChange(of: state.uid) { _ in Task { await load() } }
.onChange(of: state.activeAccountId) { _ in resetForAccountChange(); Task { await load() } }
.onChange(of: likedIdentity) { _ in
                        // 账号我喜欢晚到：无限推荐按这个账号风格重推，
                        // 不留刚切过来时拿的平台热门那批
                        if state.homeRecommendMode == "无限",
                           state.homeMode == "推荐",
                           recommendSeenKeys.isEmpty,
                           !state.accountLikedSongs.isEmpty {
                            Task { await load() }
                        }
                    }
                    .onChange(of: state.homeMode) { _ in Task { await load() } }
                    .onChange(of: state.homeRecommendMode) { _ in
                        recommendSeenKeys = []
                        Task { await load() }
                    }
            } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        PageTitleRow(title: "主页") {
                            withAnimation { proxy.scrollTo("top", anchor: .top) }
                        } menu: {
                            // 主页右上角不摆头像，她 2026-12-23 定
                            EmptyView()
                        }
                        .id("top")
                        if state.homeMode == "推荐" {
                            if appleActive {
                                appleHomeSections
                            } else if hasBigCards {
                                SectionHead(title: bigCardsTitle)
                                bigCardsRow
                            }
                            // Apple 主页不摆歌曲推荐列表，
                            // 只留专属精选/最近播放/为你推荐卡
                            if !appleActive {
                            HStack(alignment: .center) {
                                SectionHead(title: "歌曲推荐", count: "\(recommend.count) 首",
                                            countBesideTitle: true)
                                Spacer()
                                if !recommend.isEmpty {
                                    Button {
                                        player.play(songs: recommend, startAt: 0); showPlayer = true
                                    } label: {
                                        HStack(spacing: 4) {
                                            PlayPauseIcon(isPlaying: false, size: 14)
                                            Text("播放推荐")
                                        }
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(G.bg)
                                    }
                                    .tint(G.ink)
                                    .systemGlassButton(prominent: true)
                                    .padding(.top, 12).padding(.bottom, 10)
                                }
                            }
                            .padding(.top, hasBigCards ? -12 : 0)
                            if !recommend.isEmpty {
                                SongCardList(songs: recommend,
                                             showPlayer: $showPlayer)
                            } else if loading {
                                // 还没拿到先摆骨架行，主页不空着、不消失
                                VStack(spacing: 0) {
                                    ForEach(0..<6, id: \.self) { _ in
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
                                        .padding(.horizontal, 14).padding(.vertical, 9)
                                    }
                                }
                                .background(G.card)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        .strokeBorder(G.line, lineWidth: 1)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            } else {
                                Button {
                                    Task { await load() }
                                } label: {
                                    Text("重新加载").font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(G.ink)
                                        .frame(maxWidth: .infinity).padding(.vertical, 22)
                                        .background(G.card)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                                .strokeBorder(G.line, lineWidth: 1)
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            }
                        } else if state.homeMode == "我喜欢的音乐" || state.homeMode == "liked" {
                            // 我喜欢跟账号换：有账号只摆当前账号那份，
                            // 没账号才摆 UID 同步那份
                            SectionHead(title: "我喜欢的音乐",
                                        count: "\(likedCardSongs.count) 首")
                            if state.activeAccount == nil, !state.isSynced {
                                Text("尚未同步“我喜欢的音乐”，去「我的」同步后显示")
                                    .font(.subheadline).foregroundStyle(G.inkSoft)
                                    .frame(maxWidth: .infinity).padding(.vertical, 28)
                                    .background(G.card)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .strokeBorder(G.line, lineWidth: 1)
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            } else if !likedCardSongs.isEmpty {
                                SongCardList(songs: likedCardSongs,
                                             showPlayer: $showPlayer)
                            } else if state.accountLoading || loading {
                                Text("加载中").font(.subheadline)
                                    .foregroundStyle(G.inkSoft)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 28)
                            }
                        } else if let pl = state.homeLocalPlaylist {
                            SectionHead(title: pl.name, count: "\(pl.songs.count) 首")
                            if !pl.songs.isEmpty {
                                SongCardList(songs: pl.songs, showPlayer: $showPlayer)
                            }
                        } else if let pl = state.homeSyncedPlaylist {
                            SectionHead(title: pl.liked ? "我喜欢的音乐" : pl.displayName,
                                        count: "\(homeSongs.count) 首")
                            if !homeSongs.isEmpty {
                                SongCardList(songs: homeSongs, showPlayer: $showPlayer)
                            } else if loading {
                                Text("加载中").font(.subheadline).foregroundStyle(G.inkSoft)
                                    .frame(maxWidth: .infinity).padding(.vertical, 28)
                            }
                        }
                        Color.clear.frame(height: 56)
                    }
                    .padding(.horizontal, 16)
                }
                .background(G.bg)
                .toolbar(.hidden, for: .navigationBar)
                .task { await load() }
                .refreshable {
                    // 无限：下拉换一批 30 首，整批换掉，
                    // 不往后累加，主页永远就 30 首；
                    // 每日推荐：下拉只重拿每日那份
                    if state.homeRecommendMode == "无限" {
                        await refreshInfiniteRecommend()
                    } else {
                        await load()
                    }
                }
                .onChange(of: state.uid) { _ in Task { await load() } }
                .onChange(of: state.activeAccountId) { _ in resetForAccountChange(); Task { await load() } }
.onChange(of: likedIdentity) { _ in
                        // 账号我喜欢晚到：无限推荐按这个账号风格重推，
                        // 不留刚切过来时拿的平台热门那批
                        if state.homeRecommendMode == "无限",
                           state.homeMode == "推荐",
                           recommendSeenKeys.isEmpty,
                           !state.accountLikedSongs.isEmpty {
                            Task { await load() }
                        }
                    }
                .onChange(of: state.homeMode) { _ in Task { await load() } }
                .onChange(of: state.homeRecommendMode) { _ in
                    recommendSeenKeys = []
                    // 切到无限马上截到 30 首，
                    // 不留每日那份的 32 首在主页上
                    if state.homeRecommendMode == "无限",
                       recommend.count > 30 {
                        recommend = Array(recommend.prefix(30))
                    }
                    Task { await load() }
                }
            }
            }
        }
    }
    // MARK: Apple 主页（照她发的 Apple Music 主页视频）
    //
    // 切到 Apple 后主页换成 Apple 的样子：专属精选推荐
    // 大竖卡横滑（下一张露边）、最近播放方形卡、
    // 为你推荐方形卡，卡内小字+标题+副标题。
    // 每张卡点进去就是它自己那份：艺人卡进艺人混单、
    // 歌单卡进那个歌单、歌曲卡直接播那首，
    // 不拿一张卡冒充另一张。
    private var likedIdentity: String {
        String(state.accountLikedSongs.count) + "|"
            + (state.accountLikedSongs.first?.key ?? "")
    }
    private var appleRecentSongs: [Song] {
        // 整页跟账号走：Apple 主页最近播放只摆 Apple 的，
        // 不拿其他平台最近播放顶
        state.recent.filter { $0.source == "apple" }
    }
    /// 当前账号平台的最近播放；没账号摆全部
    private var accountRecentSongs: [Song] {
        guard let platform = state.activeAccount?.platform
        else { return state.recent }
        return state.recent.filter { $0.source == platform }
    }
    /// 常听艺人混单：我喜欢+推荐里出现最多的歌手，
    /// 照视频「周杰伦与类似艺人」那张卡的做法。
    private var appleArtistMixes: [(artist: String, songs: [Song])] {
        var counts: [String: Int] = [:]
        var firstCover: [String: String] = [:]
        for song in likedCardSongs + recommend {
            let artist = song.artist
                .components(separatedBy: "/").first?
                .trimmingCharacters(in: .whitespaces) ?? ""
            guard !artist.isEmpty else { continue }
            counts[artist, default: 0] += 1
            if firstCover[artist] == nil, !song.cover.isEmpty {
                firstCover[artist] = song.cover
            }
        }
        // 别一首凑一张卡：这个歌手自己至少 3 首、
        // 整张混单至少 8 首才摆，不够就不摆这张，
        // 不拿一首歌冒充「与类似艺人」
        let ranked = counts.sorted {
            $0.value != $1.value ? $0.value > $1.value
                : $0.key < $1.key
        }.filter { $0.value >= 3 }.prefix(3)
        return ranked.compactMap { artist, _ in
            var seen = Set<String>()
            var songs: [Song] = []
            // 先摆这个歌手自己的，再用常听池补类似艺人
            for song in likedCardSongs + recommend
            where song.artist.contains(artist) {
                guard seen.insert(song.key).inserted else { continue }
                songs.append(song)
                if songs.count >= 30 { break }
            }
            if songs.count < 30 {
                for song in likedCardSongs + recommend {
                    guard seen.insert(song.key).inserted
                    else { continue }
                    songs.append(song)
                    if songs.count >= 30 { break }
                }
            }
            return songs.count >= 8 ? (artist, songs) : nil
        }
    }
    @ViewBuilder
    private var appleHomeSections: some View {
        // 混单/最近播放一次算好：以前 body 每刷一次
        // 就重算几遍（播放进度一跳就刷），横滑必卡
        let mixes = appleCards.isEmpty ? appleArtistMixes : []
        let recent = appleRecentSongs
        appleSectionHead(title: "专属精选推荐")
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
                // 真卡在前：电台/专辑/艺人/精选集/官方歌单，
                // 点哪张进哪张的真曲目
                ForEach(appleCards) { card in
                    NavigationLink {
                        AppleCardDetailView(card: card,
                                            showPlayer: $showPlayer)
                    } label: {
                        appleRealCard(card)
                    }
                    .buttonStyle(.plain)
                }
                if appleCards.isEmpty {
                ForEach(mixes, id: \.artist) { mix in
                    NavigationLink {
                        SongListView(
                            title: "\(mix.artist)与类似艺人",
                            cover: mix.songs.first?.cover ?? "",
                            songs: mix.songs,
                            showPlayer: $showPlayer)
                    } label: {
                        appleLargeCard(
                            eyebrow: "\(mix.artist)参与的作品",
                            title: "\(mix.artist)与类似艺人",
                            subtitle: mix.songs.prefix(3)
                                .map(\.title).joined(separator: "、"),
                            cover: mix.songs.first?.cover ?? "",
                            song: mix.songs.first)
                    }
                    .buttonStyle(.plain)
                }
                }
                if showLikedCard {
                    NavigationLink {
                        if let pl = state.accountLikedPlaylist {
                            RemotePlaylistView(
                                playlist: pl,
                                showPlayer: $showPlayer)
                        } else {
                            SongListView(
                                title: "我喜欢的音乐",
                                cover: likedCardCover,
                                songs: likedCardSongs,
                                showPlayer: $showPlayer)
                        }
                    } label: {
                        appleLargeCard(
                            eyebrow: "专属精选",
                            title: "我喜欢的音乐",
                            subtitle: likedCardSongs.isEmpty
                                ? "Apple Music"
                                : "\(likedCardSongs.count) 首",
                            cover: likedCardCover,
                            song: likedCardSongs.first)
                    }
                    .buttonStyle(.plain)
                }
                ForEach(Array(state.accountPlaylists
                    .filter { !$0.liked }.enumerated()),
                        id: \.offset) { _, pl in
                    NavigationLink {
                        RemotePlaylistView(playlist: pl,
                                           showPlayer: $showPlayer)
                    } label: {
                        appleLargeCard(
                            eyebrow: "Apple Music 歌单",
                            title: pl.name,
                            subtitle: "\(pl.count) 首",
                            cover: pl.cover)
                    }
                    .buttonStyle(.plain)
                }
                // 热门大卡也别一首凑：够 8 首才摆大卡，
                // 不够只在下面为你推荐里摆歌曲卡
                if appleCards.isEmpty, recommend.count >= 8 {
                    NavigationLink {
                        SongListView(
                            title: "热门歌曲",
                            cover: recommend.first?.cover ?? "",
                            songs: recommend,
                            showPlayer: $showPlayer)
                    } label: {
                        appleLargeCard(
                            eyebrow: "专属精选",
                            title: "热门歌曲",
                            subtitle: recommend.prefix(3)
                                .map(\.artist)
                                .joined(separator: "、"),
                            cover: recommend.first?.cover ?? "",
                            song: recommend.first)
                    }
                    .buttonStyle(.plain)
                }
                if mixes.isEmpty, !showLikedCard,
                   state.accountPlaylists.isEmpty,
                   recommend.isEmpty, appleCards.isEmpty {
                    // Apple 没歌给提示并写清原因，
                    // 不摆一片空白让她猜
                    VStack(alignment: .leading, spacing: 8) {
                        Text(loading || state.accountLoading
                             ? "加载中"
                             : AppleDirect.authorizationStatus()
                                != .authorized
                             ? "Apple Music 还没授权"
                             : "Apple Music 没拿到歌")
                            .font(.system(size: 17,
                                          weight: .semibold))
                            .foregroundStyle(G.ink)
                        if !loading, !state.accountLoading {
                            Text(AppleDirect.authorizationStatus()
                                    != .authorized
                                 ? "去「我的」账号里授权同步后显示"
                                 : "检查网络，下拉刷新重试")
                                .font(.subheadline)
                                .foregroundStyle(G.inkSoft)
                        }
                    }
                    .frame(width: 254, height: 386,
                           alignment: .topLeading)
                    .padding(.top, 8)
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 8)
        }
        .padding(.horizontal, -16)
        if !recent.isEmpty
            || !state.accountPlaylists.isEmpty {
            NavigationLink {
                SongListView(
                    title: "最近播放",
                    cover: recent.first?.cover ?? "",
                    songs: recent,
                    showPlayer: $showPlayer)
            } label: {
                appleSectionHead(title: "最近播放", chevron: true)
            }
            .buttonStyle(.plain)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(Array(recent.prefix(12)
                        .enumerated()), id: \.offset) { i, song in
                        Button {
                            player.play(songs: recent,
                                        startAt: i)
                            showPlayer = true
                        } label: {
                            appleSquareCard(title: song.title,
                                            subtitle: song.artist,
                                            cover: song.cover,
                                            song: song)
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(Array(state.accountPlaylists
                        .prefix(6).enumerated()),
                            id: \.offset) { _, pl in
                        NavigationLink {
                            RemotePlaylistView(
                                playlist: pl,
                                showPlayer: $showPlayer)
                        } label: {
                            appleSquareCard(
                                title: pl.liked
                                    ? "我喜欢的音乐" : pl.name,
                                subtitle: "\(pl.count) 首",
                                cover: pl.cover)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 8)
            }
            .padding(.horizontal, -16)
        }
        if !recommend.isEmpty {
            NavigationLink {
                SongListView(title: "歌曲推荐",
                             cover: recommend.first?.cover ?? "",
                             songs: recommend,
                             showPlayer: $showPlayer)
            } label: {
                appleSectionHead(title: "为你推荐", chevron: true)
            }
            .buttonStyle(.plain)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(Array(recommend
                        .enumerated()), id: \.offset) { i, song in
                        Button {
                            player.play(songs: recommend,
                                        startAt: i)
                            showPlayer = true
                        } label: {
                            appleSquareCard(title: song.title,
                                            subtitle: song.artist,
                                            cover: song.cover,
                                            song: song)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 8)
            }
            .padding(.horizontal, -16)
        }
    }
    /// 当前账号平台自己的推荐：先按这个账号我喜欢的风格
    /// 在这个平台里找，不够用这个平台搜索首页的推荐/排行补。
    /// 切酷狗全是酷狗歌、切 QQ 全是 QQ 歌，不混其他平台，
    /// 也不拿网易云推荐顶。
    private func platformRecommend(account: MusicAccount,
                                   excluding: Set<String> = [],
                                   limit: Int = 30,
                                   styled: Bool) async -> [Song] {
        var buckets: [[Song]] = []
        if styled, !state.accountLikedSongs.isEmpty,
           state.activeAccountId == account.id {
            buckets.append(await API.styleRecommend(
                liked: state.accountLikedSongs,
                excluding: excluding, limit: limit,
                source: account.platform))
        }
        let home = await API.searchHome(source: account.platform)
        buckets.append(home.recommend)
        buckets.append(home.chart)
        if !styled, !state.accountLikedSongs.isEmpty,
           state.activeAccountId == account.id {
            buckets.append(await API.styleRecommend(
                liked: state.accountLikedSongs,
                excluding: excluding, limit: limit,
                source: account.platform))
        }
        var out: [Song] = []
        var seen = Set<String>()
        for bucket in buckets {
            for song in bucket {
                if out.count >= limit { break }
                guard song.source == account.platform,
                      !excluding.contains(song.key),
                      !seen.contains(song.key) else { continue }
                seen.insert(song.key)
                out.append(song)
            }
            if out.count >= limit { break }
        }
        return out
    }
    /// 无限推荐下拉换一批：拿新的 30 首整批换掉
    /// 现在摆着的，不往后累加，主页永远就 30 首。
    /// 避开这轮已经摆过的，不在两批之间来回换；
    /// 池子刷完拿不够 30，就重新开始一轮。
    /// Apple 按资料库常听风格，其余按我喜欢的风格。
    private func refreshInfiniteRecommend() async {
        guard state.homeRecommendMode == "无限",
              state.homeMode == "推荐",
              !appleRecommendMoreBusy else { return }
        appleRecommendMoreBusy = true
        defer { appleRecommendMoreBusy = false }
        let account = state.activeAccount
        let currentKeys = Set(recommend.map(\.key))
        // 同一首换个音源 key 就变了，只认 key 会把
        // 刚摆过的歌又摆回来；歌名+歌手一起认
        func identity(_ song: Song) -> String {
            API.cleanTitlePublic(song.title).lowercased()
                + "|" + song.artist.lowercased()
        }
        let currentIds = Set(recommend.map(identity))
        func fetch(excluding: Set<String>) async -> [Song] {
            if appleActive {
                return await AppleDirect.homeRecommend(
                    excluding: excluding, limit: 30)
            }
            // 有账号只推当前账号平台的：切酷狗下拉换的
            // 还是酷狗歌，不退 UID/本地/其他平台
            if let account {
                return await platformRecommend(
                    account: account, excluding: excluding,
                    limit: 30, styled: true)
            }
            let basis = !likedSongs.isEmpty ? likedSongs
                : state.favorites + state.recent
            if !basis.isEmpty {
                return await API.styleRecommend(
                    liked: basis, excluding: excluding, limit: 30)
            }
            return await API.recommendSongs()
                .filter { !excluding.contains($0.key) }
        }
        var more = await fetch(
            excluding: recommendSeenKeys.union(currentKeys))
        if more.count < 30, !recommendSeenKeys.isEmpty {
            // 这轮池子刷完了，重新开始，只避开当前这批
            let retry = await fetch(excluding: currentKeys)
            if retry.count > more.count {
                more = retry
                recommendSeenKeys = []
            }
        }
        // 下拉途中切了账号，这批旧平台的作废
        guard state.homeRecommendMode == "无限",
              state.activeAccountId == (account?.id ?? "")
        else { return }
        var seen = Set<String>()
        var batch = Array(more.filter {
            !currentKeys.contains($0.key)
                && !currentIds.contains(identity($0))
                && seen.insert(identity($0)).inserted
        }.prefix(30))
        if batch.count < 30 {
            // 新批拿不够（甚至一首没拿到）也不能把旧的
            // 32 首原样留着：用手边真歌池子补满 30，
            // 整批换掉，下拉永远换一批、永远 30 首
            // 补批也只用当前账号平台的歌池
            var pool: [Song] = []
            if let account {
                if account.platform == "netease" {
                    pool = dailySongs + radarSongs + roamSongs
                        + similarSongs
                }
                pool += state.accountLikedSongs
                pool += accountRecentSongs
            } else {
                pool = likedSongs + state.favorites + state.recent
            }
            for song in pool.shuffled() {
                if batch.count >= 30 { break }
                guard !currentKeys.contains(song.key),
                      !currentIds.contains(identity(song)),
                      seen.insert(identity(song)).inserted
                else { continue }
                batch.append(song)
            }
        }
        guard !batch.isEmpty else {
            // 实在没歌可换，也先截到 30，不摆 32
            if recommend.count > 30 {
                recommend = Array(recommend.prefix(30))
            }
            return
        }
        recommendSeenKeys.formUnion(currentKeys)
        recommendSeenKeys.formUnion(batch.map(\.key))
        recommend = batch
        if appleActive {
            HomeCache.saveAppleRecommend(batch)
        } else if let account, account.platform != "netease" {
            HomeCache.saveAccountRecommend(
                batch, accountId: account.id)
        } else {
            HomeCache.saveRecommend(batch, uid: state.uid)
        }
    }
    private func appleSectionHead(title: String,
                                  chevron: Bool = false) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(G.ink)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(G.inkSoft)
            }
            Spacer()
        }
        .padding(.top, 20).padding(.bottom, 12)
        .contentShape(Rectangle())
    }
    private func appleLargeCard(eyebrow: String, title: String,
                                subtitle: String,
                                cover: String,
                                song: Song? = nil) -> some View {
        ZStack(alignment: .bottomLeading) {
            // 有代表歌曲就走补封面那条路：资料库记号
            // 抽不到图时去 Apple 目录补，不灰卡
            Group {
                // 卡片去灰底：没图时透明，不摆灰块；
                // 解码按卡宽来，不解 1158px 大图拖横滑
                if let song {
                    SongCoverImage(song: song, size: 386,
                                   cornerRadius: 18,
                                   onDark: true,
                                   maxPixelCap: 900,
                                   minPixel: 450)
                } else {
                    CoverImage(url: cover, size: 386,
                               cornerRadius: 18,
                               onDark: true,
                               maxPixelCap: 900,
                               minPixel: 450)
                }
            }
            .frame(width: 254, height: 386)
            .clipShape(RoundedRectangle(
                cornerRadius: 18, style: .continuous))
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.42),
                    .init(color: .black.opacity(0.62), location: 1),
                ],
                startPoint: .top, endPoint: .bottom)
                .clipShape(RoundedRectangle(
                    cornerRadius: 18, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(eyebrow)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                Text(title)
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(18)
            VStack {
                HStack {
                    Spacer()
                    HStack(spacing: 2) {
                        Image(systemName: "apple.logo")
                        Text("music")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35),
                            radius: 4, y: 1)
                }
                Spacer()
            }
            .padding(14)
        }
        .frame(width: 254, height: 386, alignment: .bottomLeading)
        // 不带灰影：卡下灰底去掉，横滑也不用每帧算阴影
    }
    private func appleSquareCard(title: String, subtitle: String,
                                 cover: String,
                                 song: Song? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                if let song {
                    SongCoverImage(song: song, size: 150,
                                   cornerRadius: 12,
                                   onDark: true,
                                   maxPixelCap: 450,
                                   minPixel: 450)
                } else {
                    CoverImage(url: cover, size: 150,
                               cornerRadius: 12,
                               onDark: true,
                               maxPixelCap: 450,
                               minPixel: 450)
                }
            }
            .frame(width: 150, height: 150)
            .clipShape(RoundedRectangle(
                cornerRadius: 12, style: .continuous))
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(G.ink)
                .lineLimit(1)
            Text(subtitle)
                .font(.system(size: 13))
                .foregroundStyle(G.inkSoft)
                .lineLimit(1)
        }
        .frame(width: 150, alignment: .leading)
    }
    /// 照视频的真卡：电台红橙箭头、精选集紫卡、
    /// 艺人大圆+小圆、专辑/歌单封面满卡。
    private func appleRealCard(
        _ card: AppleDirect.HomeCard) -> some View {
        ZStack(alignment: .bottomLeading) {
            switch card.kind {
            case "station":
                LinearGradient(
                    colors: [Color(red: 0.98, green: 0.36,
                                   blue: 0.05),
                             Color(red: 0.92, green: 0.05,
                                   blue: 0.28)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing)
                // 电台箭头：一层层往右的尖角
                ForEach(0..<3, id: \.self) { i in
                    Path { path in
                        let x = CGFloat(i) * 52
                        path.move(to: CGPoint(x: x, y: 40))
                        path.addLine(to: CGPoint(x: x + 150,
                                                 y: 193))
                        path.addLine(to: CGPoint(x: x, y: 346))
                        path.addLine(to: CGPoint(x: x + 62,
                                                 y: 193))
                        path.closeSubpath()
                    }
                    .fill(Color.orange.opacity(
                        0.55 - Double(i) * 0.16))
                }
            case "favorites":
                LinearGradient(
                    colors: [Color(red: 0.16, green: 0.10,
                                   blue: 0.75),
                             Color(red: 0.55, green: 0.12,
                                   blue: 0.85),
                             Color(red: 0.95, green: 0.30,
                                   blue: 0.55)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing)
                // 柔光用径向渐变画，不用 blur：
                // 横滑时不用每帧算模糊
                Circle()
                    .fill(RadialGradient(
                        colors: [Color.pink.opacity(0.55),
                                 Color.pink.opacity(0)],
                        center: .center,
                        startRadius: 0, endRadius: 150))
                    .frame(width: 300, height: 300)
                    .offset(x: 90, y: -120)
                VStack {
                    Spacer()
                    Text("你的\n精选集")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    Spacer()
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            case "artist":
                Color(hex: card.bgHex)
                VStack(spacing: 0) {
                    CoverImage(url: card.mainArt, size: 158,
                               cornerRadius: 79,
                               onDark: true,
                               maxPixelCap: 474,
                               minPixel: 474)
                        .clipShape(Circle())
                        .padding(.top, 34)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
                HStack {
                    Spacer()
                    ZStack {
                        ForEach(Array(card.smallArts.enumerated()),
                                id: \.offset) { i, art in
                            CoverImage(url: art, size: 62,
                                       cornerRadius: 31,
                                       onDark: true,
                                       maxPixelCap: 186,
                                       minPixel: 186)
                                .clipShape(Circle())
                                .offset(x: CGFloat(i) * -46,
                                        y: CGFloat(i) * 26)
                        }
                    }
                    .padding(.trailing, 18)
                    .padding(.bottom, 118)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity,
                       alignment: .bottomTrailing)
            default:
                CoverImage(url: card.cover, size: 386,
                           cornerRadius: 18,
                           onDark: true,
                           maxPixelCap: 900,
                           minPixel: 450)
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.42),
                        .init(color: .black.opacity(0.62),
                              location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(card.eyebrow)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                if card.kind != "favorites" {
                    Text(card.title)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                if !card.subtitle.isEmpty {
                    Text(card.subtitle)
                        .font(.system(size: card.kind == "favorites"
                                      ? 12 : 14))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(16)
            VStack {
                HStack {
                    Spacer()
                    HStack(spacing: 2) {
                        Image(systemName: "apple.logo")
                        Text("music")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35),
                            radius: 4, y: 1)
                }
                Spacer()
            }
            .padding(14)
        }
        .frame(width: 254, height: 386, alignment: .bottomLeading)
        .clipShape(RoundedRectangle(cornerRadius: 18,
                                    style: .continuous))
        // 不带灰影：卡下灰底去掉，横滑也不用每帧算阴影
    }
    private var bigCardsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 16) {
                if showLikedCard {
                    bigCard(title: "我喜欢的音乐",
                            cover: likedCardCover,
                            songs: likedCardSongs,
                            loading: state.accountLoading
                                && likedCardSongs.isEmpty)
                }
                if !accountRecentSongs.isEmpty {
                    bigCard(title: "最近播放",
                            cover: accountRecentSongs.first?.cover ?? "",
                            songs: accountRecentSongs)
                }
                if neteaseAccount != nil {
                    bigCard(title: "每日推荐",
                            cover: dailySongs.first?.cover ?? "",
                            songs: dailySongs)
                    bigCard(title: "私人雷达",
                            cover: radarSongs.first?.cover ?? "",
                            songs: radarSongs)
                    bigCard(title: "私人漫游",
                            cover: roamSongs.first?.cover ?? "",
                            songs: roamSongs)
                    bigCard(title: "相似歌曲",
                            cover: similarSongs.first?.cover ?? "",
                            songs: similarSongs)
                }
                // 大卡歌单跟账号换：切酷狗摆酷狗歌单、
                // 切 QQ 摆 QQ 歌单；只有当前是网易云账号
                // （或没账号）才摆网易云推荐歌单，
                // 前面已有私人雷达时雷达歌单不重复摆
                ForEach(Array(bigCardPlaylists.enumerated()),
                        id: \.offset) { _, pl in
                    NavigationLink {
                        RemotePlaylistView(playlist: pl, showPlayer: $showPlayer)
                    } label: {
                        bigCardLabel(title: pl.displayName, cover: pl.cover)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
        }
        .padding(.horizontal, -16)
    }
    /// 主页整页跟当前账号走：切哪个平台账号，
    /// 我喜欢、歌单大卡、歌曲推荐、最近播放全换那个平台的。
    /// 以前只要登过网易云，切酷狗主页还是网易云大图和推荐。
    private var appleActive: Bool {
        state.activeAccount?.platform == "apple"
    }
    /// 只有当前账号就是网易云，才摆网易云每日/雷达/漫游/相似
    private var neteaseAccount: MusicAccount? {
        guard let account = state.activeAccount,
              account.platform == "netease" else { return nil }
        return AccountStore.account(for: "netease") ?? account
    }
    /// 我喜欢跟账号换：有账号只认当前账号那份，
    /// 拿不到先空着等它回来，不拿 UID/其他平台顶；
    /// 没账号才摆 UID 同步那份
    private var likedCardSongs: [Song] {
        if state.activeAccount != nil {
            return state.accountLikedSongs
        }
        return likedSongs
    }
    private var showLikedCard: Bool {
        if state.activeAccount != nil {
            return state.accountLikedPlaylist != nil
                || !likedCardSongs.isEmpty
                || state.accountLoading
        }
        return !likedCardSongs.isEmpty
    }
    private var likedCardCover: String {
        if state.activeAccount != nil {
            if let cover = state.accountLikedPlaylist?.cover,
               !cover.isEmpty { return cover }
            return likedCardSongs.first?.cover ?? ""
        }
        if let cover = state.likedPlaylist?.cover,
           !cover.isEmpty { return cover }
        return likedCardSongs.first?.cover ?? ""
    }
    /// 大卡歌单：有账号摆当前账号歌单（我喜欢已单独摆），
    /// 网易云账号摆每日推荐歌单，没账号摆公开推荐歌单
    private var bigCardPlaylists: [PlaylistInfo] {
        guard let account = state.activeAccount else {
            return playlists
        }
        if account.platform == "netease" {
            return playlists.filter { !$0.name.contains("雷达") }
        }
        return state.accountPlaylists.filter { !$0.liked }
    }
    private var bigCardsTitle: String {
        guard let account = state.activeAccount,
              account.platform != "netease" else {
            return "推荐歌单"
        }
        return "\(MusicSource.name(account.platform))歌单"
    }
    private var hasBigCards: Bool {
        showLikedCard || !accountRecentSongs.isEmpty
            || neteaseAccount != nil
            || !bigCardPlaylists.isEmpty
    }
    /// 切账号立刻清掉上一平台主页内容，先摆新账号缓存，
    /// 不让旧平台推荐/大卡在新主页上露脸
    private func resetForAccountChange() {
        homeLoadEpoch += 1
        recommendSeenKeys = []
        appleCards = []
        accountLikedSongs = []
        dailySongs = []; radarSongs = []
        roamSongs = []; similarSongs = []
        similarSeedId = ""; extrasKey = ""
        if let account = state.activeAccount {
            if account.platform == "apple" {
                recommend = HomeCache.appleRecommend
            } else if account.platform == "netease" {
                recommend = HomeCache.recommend(uid: state.uid)
            } else {
                recommend = HomeCache.accountRecommend(
                    accountId: account.id)
            }
        } else {
            recommend = HomeCache.recommend(uid: state.uid)
        }
    }
    @ViewBuilder
    private func bigCard(title: String, cover: String,
                         songs: [Song],
                         loading: Bool = false) -> some View {
        NavigationLink {
            SongListView(title: title, cover: cover, songs: songs,
                         loading: songs.isEmpty
                            && (loading || extrasLoading),
                         showPlayer: $showPlayer)
        } label: {
            bigCardLabel(title: title, cover: cover)
        }
        .buttonStyle(.plain)
    }
    private func bigCardLabel(title: String, cover: String) -> some View {
        ZStack(alignment: .bottomLeading) {
            CoverImage(url: cover, size: 280, cornerRadius: 18)
                .frame(width: 220, height: 280)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.48),
                    .init(color: .black.opacity(0.58), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(title.replacingOccurrences(of: "#", with: "")
                    .replacingOccurrences(of: "＃", with: "")
                    .trimmingCharacters(in: .whitespaces))
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .shadow(color: .black.opacity(0.35), radius: 4, y: 1)
                .padding(18)
        }
        .frame(width: 220, height: 280, alignment: .bottomLeading)
        .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
    }
    /// 网易云登录后拿首页大图那几份：我喜欢/每日推荐/
    /// 私人雷达/私人漫游/相似歌曲，账号或种子歌变了才重拿。
    private func loadNeteaseExtras() async {
        guard let account = neteaseAccount else {
            if !extrasKey.isEmpty {
                extrasKey = ""
                accountLikedSongs = []; dailySongs = []
                radarSongs = []; roamSongs = []; similarSongs = []
            }
            return
        }
        // 相似歌曲种子：正在播的网易云歌优先，
        // 没有就用我喜欢/最近播放里第一首网易云歌
        var seed = ""
        if let cur = player.current, cur.source == "netease" {
            seed = cur.remoteId
        } else if let first = likedCardSongs.first(where: {
            $0.source == "netease"
        }) {
            seed = first.remoteId
        } else if let first = state.recent.first(where: {
            $0.source == "netease"
        }) {
            seed = first.remoteId
        }
        let key = "\(account.id)|\(seed)"
        if extrasKey == key, !dailySongs.isEmpty { return }
        extrasKey = key
        extrasLoading = true
        defer { extrasLoading = false }
        async let daily = NeteaseDirect.dailySongs(account: account)
        async let radar = NeteaseDirect.privateRadar(account: account)
        async let roam = NeteaseDirect.personalRoam(account: account)
        async let similar: [Song] = {
            if seed.isEmpty { return [] }
            return await NeteaseDirect.similarSongs(account: account,
                                                    seedId: seed)
        }()
        async let liked: [Song] = {
            let pls = await ProviderAPI.playlists(account: account)
            guard let pl = pls.first(where: { $0.liked }) else {
                return []
            }
            return await ProviderAPI.playlistSongs(account: account,
                                                  playlist: pl)
        }()
        let d = await daily
        let r = await radar
        let ro = await roam
        let si = await similar
        let li = await liked
        guard extrasKey == key,
              state.activeAccountId == account.id else { return }
        if !li.isEmpty { accountLikedSongs = li }
        if !d.isEmpty { dailySongs = d }
        if !r.isEmpty { radarSongs = r }
        if !ro.isEmpty { roamSongs = ro }
        if !si.isEmpty { similarSongs = si }
        similarSeedId = seed
        // 每日推荐拿到了，今日推荐列表也用真日推，
        // 不再用按歌手拼的那份
        // 无限模式不拿每日那份盖掉已经往后刷的列表
        if !d.isEmpty, state.homeRecommendMode == "每日推荐" {
            recommend = d
            HomeCache.saveRecommend(d, uid: state.uid)
        }
        // 无限模式主页按账号我喜欢推：账号我喜欢刚拿到，
        // 还没下拉换过批时，先摆按它风格的 30 首，
        // 不留每日/默认那份在主页上
        if state.homeRecommendMode == "无限",
           recommendSeenKeys.isEmpty, !li.isEmpty {
            let styled = await API.styleRecommend(
                liked: li, limit: 30, source: "netease")
            if extrasKey == key,
               state.activeAccountId == account.id,
               !styled.isEmpty,
               state.homeRecommendMode == "无限",
               recommendSeenKeys.isEmpty {
                recommend = styled
                HomeCache.saveRecommend(styled, uid: state.uid)
            }
        }
        // 相似种子当时还没有（我喜欢刚拿到），补拿一次
        if seed.isEmpty, let first = li.first(where: {
            $0.source == "netease"
        }) {
            let si2 = await NeteaseDirect.similarSongs(
                account: account, seedId: first.remoteId)
            if extrasKey == key,
               state.activeAccountId == account.id,
               !si2.isEmpty {
                similarSongs = si2
                similarSeedId = first.remoteId
                extrasKey = "\(account.id)|\(first.remoteId)"
            }
        }
    }
    /// Apple 首页推荐：先摆上次缓存的那份马上出，
    /// 后台拿新的（资料库常听 + Apple 热门）再换；
    /// 歌单大图走已同步的 Apple 歌单，没同步先触发一次。
    private func loadAppleHome() async {
        let accountId = state.activeAccountId
        let cached = HomeCache.appleRecommend
        if !cached.isEmpty { recommend = cached }
        if state.accountPlaylists.isEmpty {
            state.refreshAccountData()
        }
        let fresh = await AppleDirect.homeRecommend()
        guard appleActive,
              state.activeAccountId == accountId else { return }
        if !fresh.isEmpty {
            recommend = fresh
            HomeCache.saveAppleRecommend(fresh)
        }
        // 真卡走 Apple 目录真数据 + 她资料库常听，
        // 拿到就换上，不拿拼的卡冒充
        let cards = await AppleDirect.homeCards(
            liked: state.accountLikedSongs,
            recommend: recommend)
        guard appleActive,
              state.activeAccountId == accountId else { return }
        if !cards.isEmpty { appleCards = cards }
    }
    private var waterfallSongs: [Song] {
        let base: [Song]
        if state.homeMode == "我喜欢的音乐" || state.homeMode == "liked" {
            base = likedCardSongs
        } else if let pl = state.homeLocalPlaylist {
            base = pl.songs
        } else if state.homeSyncedPlaylist != nil {
            base = homeSongs
        } else {
            base = recommend
        }
        var seen = Set<String>()
        let clean = base.filter { !$0.cover.isEmpty && seen.insert($0.key).inserted }
        // 打乱一次的固定顺序（按 key 哈希排，不每次刷新重洗乱跳）
        return clean.sorted { $0.key.hashValue < $1.key.hashValue }
    }
    private func load() async {
        // 无限模式主页永远 30 首：缓存里留着每日那份
        // 32 首也先截掉，不等下拉才变
        if state.homeRecommendMode == "无限",
           recommend.count > 30 {
            recommend = Array(recommend.prefix(30))
        }
        // 主页模式存了怪值、或选的歌单被删了，就回到推荐，
        // 不让主页整页消失；同步歌单还没同步回来时先留着等
        let mode = state.homeMode
        if !["推荐", "我喜欢的音乐", "Mof歌单", "liked"].contains(mode),
           state.homeLocalPlaylist == nil, state.homeSyncedPlaylist == nil,
           !(mode.hasPrefix("sync:") && state.syncedPlaylists.isEmpty) {
            state.homeMode = "推荐"
        }
        loading = true
        defer { loading = false }
        // 这次加载认准开始时的账号：中途切账号，
        // 旧平台晚回来的结果一律作废，不盖新主页
        homeLoadEpoch += 1
        let epoch = homeLoadEpoch
        let account = state.activeAccount
        let uid = state.uid
        func stillCurrent() -> Bool {
            epoch == homeLoadEpoch
                && state.activeAccountId == (account?.id ?? "")
                && state.uid == uid
        }
        // 当前账号歌单/我喜欢还没拉就马上拉：
        // 切酷狗主页大卡和我喜欢等的是酷狗那份
        if account != nil, state.accountPlaylists.isEmpty,
           !state.accountLoading {
            state.refreshAccountData()
        }
        // 切到 Apple：首页推荐同步 Apple，不拿网易云那份
        if appleActive, state.homeMode == "推荐" {
            await loadAppleHome()
            return
        }
        // 切 QQ/酷狗/汽水/波点：推荐只拿这个平台自己的，
        // 大卡摆这个账号歌单（bigCardsRow），我喜欢摆
        // 这个账号的，整页不留网易云那份
        if let account, account.platform != "netease",
           account.platform != "apple",
           state.homeMode == "推荐" {
            if recommend.first?.source != account.platform {
                recommend = HomeCache.accountRecommend(
                    accountId: account.id)
            }
            for attempt in 0..<2 {
                let fresh = await platformRecommend(
                    account: account, limit: 30,
                    styled: state.homeRecommendMode == "无限")
                guard stillCurrent() else { return }
                if !fresh.isEmpty {
                    recommend = fresh
                    HomeCache.saveAccountRecommend(
                        fresh, accountId: account.id)
                    break
                }
                if attempt == 0 {
                    try? await Task.sleep(
                        nanoseconds: 1_000_000_000)
                    guard stillCurrent() else { return }
                }
            }
            return
        }
        // 只有当前是网易云账号才拿网易云大图那几份
        if neteaseAccount != nil {
            Task { await loadNeteaseExtras() }
        }
        if account == nil || account?.platform == "netease" {
            if recommendUID != uid {
                // 刚同步（或登出/换号）：马上扔掉上一份推荐，
                // 只摆当前这份的缓存；同步后没用户缓存就先空着，
                // 绝不让默认推荐露脸
                recommendUID = uid
                recommend = HomeCache.recommend(uid: uid)
                likedSongs = []
            }
            // 从别的平台切回网易云/没账号：别留上一平台推荐
            if let first = recommend.first,
               first.source != "netease" {
                recommend = HomeCache.recommend(uid: uid)
            }
            // 冷启动先摆缓存的我喜欢整单，后台刷新好了再换
            if likedSongs.isEmpty, let pl = state.likedPlaylist,
               let cached = await PlaylistCache.load("pl-\(pl.id)") {
                if stillCurrent() { likedSongs = cached.songs }
            }
        }
        // 主页选了网易云同步歌单：先摆缓存整单，再后台拿新的，
        // 换了歌单旧那份不许摆上来
        if let pl = state.homeSyncedPlaylist {
            let key = "pl-\(pl.id)"
            if homeSongsKey != key {
                homeSongsKey = key
                homeSongs = PlaylistCache.memory(key)?.songs ?? []
                if homeSongs.isEmpty, let cached = await PlaylistCache.load(key) {
                    if homeSongsKey == key { homeSongs = cached.songs }
                }
            }
            let fresh = await API.playlistSongs(id: pl.id)
            if homeSongsKey == key, !fresh.songs.isEmpty {
                homeSongs = fresh.songs
                PlaylistCache.save(key: key,
                                   name: fresh.name.isEmpty ? pl.name : fresh.name,
                                   cover: fresh.cover.isEmpty ? pl.cover : fresh.cover,
                                   songs: fresh.songs)
            }
        }
        // 主页模式不是推荐时，推荐不用再拿
        guard state.homeMode == "推荐" else { return }
        // 并行拿，不排队。拿到空的留缓存；
        // 今日推荐还空就隔一秒再试一次。
        for attempt in 0..<2 {
            // 网易云账号推荐歌单用每日推荐歌单，
            // 拿不到退公开推荐；没账号用公开推荐
            let neAccount = neteaseAccount
            async let freshPlaylists: [PlaylistInfo] = {
                if let neAccount {
                    let daily = await NeteaseDirect
                        .recommendPlaylists(account: neAccount)
                    if !daily.isEmpty { return daily }
                }
                return await API.recommendPlaylists()
            }()
            let likedId: Int64? = (account == nil
                || account?.platform == "netease")
                && !uid.isEmpty ? state.likedPlaylist?.id : nil
            async let freshLiked: [Song] = {
                guard let likedId else { return [] }
                return await API.playlistSongs(id: likedId).songs
            }()
            async let freshDefault: [Song] = {
                guard account == nil, uid.isEmpty else { return [] }
                return await API.recommendSongs()
            }()
            let pls = await freshPlaylists
            guard stillCurrent() else { return }
            if !pls.isEmpty {
                playlists = pls
                HomeCache.savePlaylists(pls)
            }
            let liked = await freshLiked
            guard stillCurrent() else { return }
            if !liked.isEmpty {
                likedSongs = liked
                // 顺手存进歌单缓存：点进「我喜欢的音乐」直接摆，不再重新拉整单
                if let pl = state.likedPlaylist {
                    let newCover = liked.first?.cover ?? pl.cover
                    PlaylistCache.save(key: "pl-\(pl.id)", name: pl.name,
                                       cover: newCover, songs: liked)
                    state.updatePlaylistMeta(pl, cover: newCover,
                                             count: liked.count)
                }
            }
            if neteaseAccount != nil,
               state.homeRecommendMode == "每日推荐" {
                // 网易云每日推荐用每日推荐接口
                // （loadNeteaseExtras 里），这里不盖它
            } else if let account {
                // 网易云无限：按这个账号我喜欢在这个平台推
                let basis = !state.accountLikedSongs.isEmpty
                    ? state.accountLikedSongs : accountLikedSongs
                if recommendSeenKeys.isEmpty, !basis.isEmpty {
                    let styled = await API.styleRecommend(
                        liked: basis, limit: 30,
                        source: account.platform)
                    guard stillCurrent() else { return }
                    if !styled.isEmpty {
                        recommend = styled
                        HomeCache.saveRecommend(styled, uid: uid)
                    }
                }
            } else if uid.isEmpty {
                let fresh = await freshDefault
                guard stillCurrent() else { return }
                if !fresh.isEmpty {
                    recommend = state.homeRecommendMode == "无限"
                        ? Array(fresh.prefix(30)) : fresh
                    HomeCache.saveRecommend(recommend, uid: uid)
                }
            } else {
                // 没账号、UID 同步：按同步我喜欢的风格推，
                // 新拿的为空就用缓存那份，不退默认推荐
                let basis = liked.isEmpty ? likedSongs : liked
                if !basis.isEmpty {
                    let styled = await API.styleRecommend(liked: basis)
                    guard stillCurrent() else { return }
                    if !styled.isEmpty {
                        recommend = styled
                        HomeCache.saveRecommend(styled, uid: uid)
                    }
                }
            }
            if !recommend.isEmpty { break }
            if attempt == 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard stillCurrent() else { return }
            }
        }
    }
}
// MARK: - 歌单页 / 详情

/// 自建歌单封面：自定义封面优先，永远不被第一首歌封面替代
/// （加歌/删歌/同步都不换）；没自定义才用歌单内第一首歌的封面。
struct LocalCoverImage: View {
    @EnvironmentObject var state: AppState
    let playlistId: String
    let fallbackURL: String
    var size: CGFloat = 52
    var cornerRadius: CGFloat? = nil
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius ?? size * 0.16, style: .continuous))
            } else {
                CoverImage(url: fallbackURL, size: size, cornerRadius: cornerRadius)
            }
        }
        .task(id: "\(playlistId)|\(state.playlistCoverVersion)") {
            image = PlaylistCoverStore.image(for: playlistId)
        }
    }
}

/// 歌单内搜索：歌名/歌手都认，不分大小写
func playlistFiltered(_ songs: [Song], query: String)
    -> [(Int, Song)] {
    let q = query.trimmingCharacters(in: .whitespaces)
    if q.isEmpty { return Array(songs.enumerated()) }
    return songs.enumerated().filter { _, song in
        song.title.localizedStandardContains(q)
            || song.artist.localizedStandardContains(q)
    }
}

/// 歌单悬浮定位小圆钮：点一下滚到正在播那首。
/// 和右下搜索圆钮一样大（直径 48）：系统玻璃按钮自带一圈
/// 内边距，图标框 35 摆进去，整圆正好 48，不再比搜索大一圈。
struct LocateCurrentButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "scope")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(G.ink)
                .frame(width: 35, height: 35)
        }
        .systemGlassButton(circle: true)
        .accessibilityLabel("定位到正在播放")
    }
}

struct SongListView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @State private var query = ""
    @State private var sortMode = "添加顺序"
    private var sortedSongs: [Song] {
        switch sortMode {
        case "歌名": return songs.sorted { $0.title < $1.title }
        case "歌手": return songs.sorted { $0.artist < $1.artist }
        case "时长": return songs.sorted { $0.durationMs < $1.durationMs }
        default: return songs
        }
    }
    let title: String
    let cover: String
    var localCoverId: String? = nil
    // 不能用 @State：缓存先摆、后台刷新到新歌单时，@State 不跟着换，
    // 列表和点歌队列会一直停在旧缓存那版
    let songs: [Song]
    var numbered = false
    // 歌单页顶部左对齐：封面、歌单名、首数、播放全部都靠左；
    // 艺人页照旧居中，不跟着改
    var headerLeading = true
    var loading = false
    var onRetry: (() -> Void)? = nil
    @Binding var showPlayer: Bool
    @ViewBuilder
    private func heroCover(width: CGFloat) -> some View {
        if let localCoverId {
            LocalCoverImage(playlistId: localCoverId,
                            fallbackURL: cover,
                            size: width, cornerRadius: 0)
        } else if cover.isEmpty
                    || AppleDirect.isLibraryCover(cover),
                  let first = songs.first {
            // 头图记号抽不到真图就用第一首补封面，不摆灰头图
            SongCoverImage(song: first, size: width,
                           cornerRadius: 0, onDark: true)
        } else {
            CoverImage(url: cover, size: width,
                       cornerRadius: 0, onDark: true)
        }
    }
    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let heroH = landscape ? geo.size.height * 0.72
                : geo.size.width * 1.02
            // 过滤结果一次算好，列表和定位钮共用：以前 body 里
            // 算一遍、定位钮显不显再扫一遍、点定位又算一遍，
            // 1000 首的单每次重画都白扫三遍
            let found = playlistFiltered(sortedSongs, query: query)
            let foundSongs: [Song] = found.map(\.1)
            let currentFoundIndex: Int? = player.current.flatMap { cur in
                found.firstIndex(where: { $0.1.key == cur.key })
            }
        ScrollViewReader { proxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                // 歌单内照艺人页：封面铺满宽、贴到屏顶，
                // 下半段渐变化进底色，歌单名/首数/播放全部
                // 压在头图下半段，不再小封面摆在下面留白
                StretchyHero(width: geo.size.width,
                             height: heroH,
                             token: "\(title)|\(cover)|\(songs.count)|\(songs.first?.key ?? "")|\(localCoverId ?? "")|\(state.playlistCoverVersion)") { h in
                    ZStack(alignment: .bottomLeading) {
                        LinearGradient(
                            colors: [G.cardSoft, G.bg],
                            startPoint: .top,
                            endPoint: .bottom)
                            .frame(width: geo.size.width,
                                   height: h)
                        heroCover(width: max(geo.size.width, heroH))
                        .frame(width: geo.size.width,
                               height: heroH)
                        .clipped()
                        .scaleEffect(h / heroH, anchor: .top)
                        .frame(width: geo.size.width,
                               height: h, alignment: .top)
                        .clipped()
                        HeroFade()
                            .frame(width: geo.size.width,
                                   height: h)
                        VStack(alignment: .leading,
                               spacing: 8) {
                            Text(title)
                                .font(.system(size: 30,
                                              weight: .heavy))
                                .foregroundStyle(.white)
                                .shadow(color: .black
                                    .opacity(0.45),
                                        radius: 6, y: 2)
                                .lineLimit(2)
                                .multilineTextAlignment(
                                    .leading)
                            Text("\(songs.count) 首")
                                .font(.system(size: 14))
                                .foregroundStyle(
                                    .white.opacity(0.85))
                                .shadow(color: .black
                                    .opacity(0.4),
                                        radius: 4, y: 1)
                            Button {
                                player.playAllSequential(
                                    songs: sortedSongs)
                                showPlayer = true
                            } label: {
                                HStack(spacing: 5) {
                                    PlayPauseIcon(
                                        isPlaying: false,
                                        size: 16)
                                    Text("播放全部")
                                }
                                .font(.system(
                                    size: 14,
                                    weight: .semibold))
                                .foregroundStyle(G.bg)
                                .padding(.horizontal, 18)
                            }
                            .tint(G.ink)
                            .systemGlassButton(
                                prominent: true)
                            .disabled(songs.isEmpty)
                            .padding(.top, 4)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 18)
                    }
                    .frame(width: geo.size.width, height: h)
                    .clipped()
                }
                // 不再用 VStack 包搜索框+列表：包一层后
                // 列表行进不了外层懒加载，整单全建、滑动卡。
                // 搜索框和每一行直接进 LazyVStack，
                // 边距逐个补回原来那份
                if !songs.isEmpty {
                    SystemSearchBar(text: $query,
                                    placeholder: "搜索歌单内歌曲",
                                    onSubmit: { query = $0 },
                                    onClear: { query = "" })
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .padding(.horizontal, -8)
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 8)
                }
                if !songs.isEmpty {
                    if found.isEmpty {
                        Text("歌单里没找到")
                            .font(.subheadline).foregroundStyle(G.inkSoft)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .padding(.horizontal, 16)
                    } else {
                        SongCardList(
                            songs: foundSongs, numbered: numbered,
                            playlistMenu: true,
                            showPlayer: $showPlayer,
                            onTapIndex: { i in
                                // 队列还是整张歌单，从点中那首播
                                player.play(songs: sortedSongs,
                                            startAt: found[i].0)
                                showPlayer = true
                            })
                            .padding(.horizontal, 16)
                    }
                } else if loading {
                    // 还没拿到歌先摆骨架行，页头头像名字已经在，不整页空转圈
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
                    .background(G.card)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                } else if let onRetry {
                    Button("重新加载") { onRetry() }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(G.ink)
                        .systemGlassButton()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 32)
                        .padding(.horizontal, 16)
                }
                Color.clear.frame(height: 56)
            }
        }
        .ignoresSafeArea(edges: .top)
        // 歌单内搜索：滑动列表就收起输入法
        .scrollDismissesKeyboard(.immediately)
        // 定位钮位置固定：按屏底算位置，播放控件展开/折叠
        // 安全区变高变低都不跟着上下跳
        .overlay {
            GeometryReader { geo in
                if let i = currentFoundIndex {
                    LocateCurrentButton {
                        NotificationCenter.default.post(
                            name: .mofLocateSongRow, object: i)
                        DispatchQueue.main.asyncAfter(
                            deadline: .now() + 0.08) {
                            withAnimation(.easeInOut(duration: 0.35)) {
                                proxy.scrollTo(i, anchor: .center)
                            }
                        }
                    }
                    // 右边和右下搜索圆钮对齐：右边缘离屏边 28，
                    // 底边离屏底 181（约截图飞1999那行高度）（直径 48，中心再往里 24）
                    .position(x: geo.size.width - 28 - 24,
                              y: geo.size.height
                                  + geo.safeAreaInsets.bottom
                                  - 181 - 24)
                }
            }
        }
        // 定位钮不被输入法顶起：键盘弹起这页不跟着抬，
        // 定位钮停在原地（搜索框在页头，不靠键盘顶）
        .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        }
        .background(G.bg)
        .iosGlassBack {
            Menu {
                Button { player.playAllSequential(songs: sortedSongs); showPlayer = true } label: {
                    Label("播放全部", systemImage: "play.fill")
                }
                Button {
                    player.playRandom(songs: sortedSongs); showPlayer = true
                } label: { Label("随机播放", systemImage: "shuffle") }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(G.ink)
            }
            .accessibilityLabel("更多")
        }
        // 打开列表就提前拿前 12 首的播放地址，点下去不用等拿地址；
        // 缓存版先摆、刷新版换上时再补拿，拿过的命中缓存不重复发
        .task(id: "\(title)|\(songs.count)|\(songs.first?.key ?? "")") {
            // 同上：进页先能滑，预备延后半秒
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            await API.prefetchPlayURLs(Array(songs.prefix(12)))
        }
    }
}

/// 新建/编辑歌单：照系统音乐「新建播放列表」整页样子——
/// 左上叉圆、中间标题、右上对勾圆（没填名字是灰的，填了变蓝），
/// 中间大封面方块点选照片，下面居中标题输入加一条细线。
/// 整页 sheet 盖住底栏，键盘弹起底栏不跟着抬。
/// 编辑时大封面先摆自定义封面，没自定义摆第一首歌封面；
/// 没选新图就保存，自定义封面原样不动。
struct NewPlaylistSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    var editingId: String? = nil
    var fallbackCover: String = ""
    @State private var name: String
    @State private var pickerItem: PhotosPickerItem?
    @State private var coverData: Data?
    @State private var coverImage: UIImage?
    @State private var existingCover: UIImage?
    @FocusState private var nameFocused: Bool

    init(editingId: String? = nil, initialName: String = "",
         fallbackCover: String = "") {
        self.editingId = editingId
        self.fallbackCover = fallbackCover
        _name = State(initialValue: initialName)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }
    private var canCreate: Bool { !trimmed.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(G.ink)
                }
                .systemGlassButton(circle: true)
                .accessibilityLabel("取消")
                Spacer()
                Text(editingId == nil ? "新建歌单" : "编辑歌单")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(G.ink)
                Spacer()
                Button { create() } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(canCreate ? Color.white : G.inkFaint)
                }
                .tint(G.blue)
                .systemGlassButton(prominent: canCreate, circle: true)
                .disabled(!canCreate)
                .accessibilityLabel(editingId == nil ? "新建" : "保存")
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .glassContainer()

            PhotosPicker(selection: $pickerItem, matching: .images) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(G.cardSoft)
                    if let coverImage {
                        Image(uiImage: coverImage).resizable().scaledToFill()
                    } else if let existingCover {
                        // 已有自定义封面：摆它，不拿第一首歌封面顶
                        Image(uiImage: existingCover).resizable().scaledToFill()
                    } else if editingId != nil, !fallbackCover.isEmpty {
                        // 没自定义：摆歌单内第一首歌封面，点它可选图换自定义
                        CoverImage(url: fallbackCover, size: 188, cornerRadius: 12)
                    } else {
                        Circle().fill(G.ink).frame(width: 72, height: 72)
                        Image(systemName: "photo")
                            .font(.system(size: 26, weight: .regular))
                            .foregroundStyle(G.bg)
                    }
                }
                .frame(width: 188, height: 188)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(G.line, lineWidth: 0.5)
                }
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("选择封面")
            .padding(.top, 44)

            VStack(spacing: 10) {
                TextField("歌单标题", text: $name)
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(G.ink)
                    .multilineTextAlignment(.center)
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .onSubmit { if canCreate { create() } }
                Divider().overlay(G.line)
            }
            .padding(.horizontal, 16)
            .padding(.top, 64)

            Spacer()
        }
        .background(G.bg)
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .onAppear {
            if let editingId { existingCover = PlaylistCoverStore.image(for: editingId) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { nameFocused = true }
        }
        .onChange(of: pickerItem) { item in
            Task {
                guard let item,
                      let data = try? await item.loadTransferable(type: Data.self),
                      let img = UIImage(data: data) else { return }
                coverData = data
                coverImage = img
            }
        }
    }

    private func create() {
        guard canCreate else { return }
        if let editingId {
            // 选了新图才换自定义封面；没选就原样留着，不被第一首歌替代
            if let coverData {
                PlaylistCoverStore.save(coverData, for: editingId)
                state.playlistCoverVersion += 1
            }
            // 改名存本机 + 推云端（0 首也推，名字要同步过去）
            state.renamePlaylist(playlistId: editingId, name: trimmed)
            dismiss()
            return
        }
        let id = UUID().uuidString
        if let coverData { PlaylistCoverStore.save(coverData, for: id) }
        var pl = LocalPlaylist(id: id, name: trimmed, songs: [])
        pl.nameAt = Date().timeIntervalSince1970
        state.localPlaylists.append(pl)
        state.persist(); state.pushCloud(allowEmpty: true)
        dismiss()
    }
}

struct PlaylistsView: View {
    @EnvironmentObject var state: AppState
    @Binding var showPlayer: Bool
    @State private var showNew = false
    @State private var showImport = false
    @State private var showExportAll = false
    // 更多菜单里「选择」多选歌单折叠：选中的收进页面最下面的
    // 「已折叠」，默认折叠，点开才展示；折叠名单存本机，
    // 关掉 App 再打开还是折着。已折叠的也能多选展开回来。
    @State private var selecting = false
    @State private var selectedKeys: Set<String> = []
    @State private var foldedExpanded = false
    @AppStorage("foldedPlaylistKeys") private var foldedRaw = ""
    // 长按拖动排好的歌单顺序（key 一行一个），存本机，
    // 列表/网格/焦点三种排列都按这个顺序摆
    @AppStorage("playlistOrderKeys") private var playlistOrderRaw = ""
    @State private var draggingPlaylistKey: String? = nil
    // 排列三种模式：列表（原行列表）/ 网格（两列大图，横屏
    // 四列）/ 焦点（顶上封面大图贴顶横滑 + 下面歌单横排）。
    // 选择记本机；老版本只记了网格开关，没记模式时按它迁移
    @AppStorage("playlistGridLayout") private var gridLayout = false
    @AppStorage("playlistLayoutMode") private var layoutModeRaw = ""
    @State private var focusPage = 0
    private enum PlaylistLayoutMode: String, CaseIterable {
        case list, grid, focus
        var title: String {
            switch self {
            case .list: return "列表"
            case .grid: return "网格"
            case .focus: return "焦点"
            }
        }
        var icon: String {
            switch self {
            case .list: return "list.bullet"
            case .grid: return "square.grid.2x2"
            case .focus: return "photo.on.rectangle.angled"
            }
        }
    }
    private var layoutMode: PlaylistLayoutMode {
        if let mode = PlaylistLayoutMode(rawValue: layoutModeRaw) {
            return mode
        }
        return gridLayout ? .grid : .list
    }
    private func setLayoutMode(_ mode: PlaylistLayoutMode) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            layoutModeRaw = mode.rawValue
            gridLayout = mode == .grid
            if mode == .focus { focusPage = 0 }
        }
    }

    private enum PlaylistDestination {
        case remote(PlaylistInfo)
        case local(LocalPlaylist)
    }
    private struct PlaylistEntryItem: Identifiable {
        let key: String
        let cover: String
        var localCoverId: String? = nil
        let name: String
        var isLiked: Bool = false
        let destination: PlaylistDestination
        var id: String { key }
    }
    private struct PlaylistGroup: Identifiable {
        let title: String
        let items: [PlaylistEntryItem]
        var id: String { title }
    }

    private var foldedKeys: Set<String> {
        Set(foldedRaw.split(separator: "\n").map(String.init))
    }
    private var playlistOrderKeys: [String] {
        playlistOrderRaw.split(separator: "\n").map(String.init)
    }
    private func orderedItems(
        _ items: [PlaylistEntryItem]) -> [PlaylistEntryItem] {
        let pos = Dictionary(
            uniqueKeysWithValues: playlistOrderKeys.enumerated()
                .map { ($1, $0) })
        return items.enumerated().sorted { a, b in
            // 我喜欢一直在最顶上，拖动排序也压不过它
            if a.element.isLiked != b.element.isLiked {
                return a.element.isLiked
            }
            let pa = pos[a.element.key] ?? Int.max
            let pb = pos[b.element.key] ?? Int.max
            if pa != pb { return pa < pb }
            return a.offset < b.offset
        }.map { $0.element }
    }
    /// 长按拖动排序：拖到哪首歌单上就插到它前面，
    /// 只在同一组里排，顺序存本机，松手就定下来。
    private func reorderPlaylist(dragged: String,
                                 target: String,
                                 scope: [String]) {
        guard dragged != target,
              scope.contains(dragged),
              scope.contains(target),
              let from = scope.firstIndex(of: dragged),
              let to = scope.firstIndex(of: target)
        else { return }
        var nextScope = scope
        nextScope.remove(at: from)
        nextScope.insert(dragged, at: to)
        var global = playlistOrderKeys.filter {
            !scope.contains($0)
        }
        let insertAt = playlistOrderKeys.firstIndex(
            where: { scope.contains($0) }) ?? global.count
        global.insert(contentsOf: nextScope,
                      at: min(insertAt, global.count))
        withAnimation(.spring(response: 0.35,
                              dampingFraction: 0.9)) {
            playlistOrderRaw = global.joined(separator: "\n")
        }
    }
    private func remoteKey(_ pl: PlaylistInfo) -> String {
        "remote|\(pl.source ?? "netease")|\(pl.remoteId ?? String(pl.id))"
    }
    private var allGroups: [PlaylistGroup] {
        var groups: [PlaylistGroup] = []
        if let account = state.activeAccount, !state.accountPlaylists.isEmpty {
            groups.append(PlaylistGroup(
                title: MusicSource.name(account.platform),
                items: state.accountPlaylists.map { pl in
                    PlaylistEntryItem(
                        key: remoteKey(pl),
                        // 我喜欢的歌单封面自带大白爱心还糊，
                        // 用第一首歌的高清大图，没爱心
                        cover: pl.liked
                            ? (state.accountLikedSongs.first?.cover
                               ?? pl.cover) : pl.cover,
                        name: pl.liked ? "我喜欢的音乐" : pl.displayName,
                        isLiked: pl.liked,
                        destination: .remote(pl))
                }))
        }
        if state.isSynced {
            let pls = state.syncedPlaylists.filter { state.syncEnabled[String($0.id)] ?? true }
            if !pls.isEmpty {
                groups.append(PlaylistGroup(
                    title: "网易云同步",
                    items: pls.map { pl in
                        PlaylistEntryItem(
                            key: remoteKey(pl),
                            cover: pl.liked
                                ? (state.accountLikedSongs.first?.cover
                                   ?? pl.cover) : pl.cover,
                            name: pl.liked ? "我喜欢的音乐" : pl.displayName,
                            isLiked: pl.liked,
                            destination: .remote(pl))
                    }))
            }
        }
        groups.append(PlaylistGroup(
            title: "Mof歌单",
            items: state.localPlaylists.map { pl in
                PlaylistEntryItem(
                    key: "local|\(pl.id)",
                    cover: pl.songs.first?.cover ?? "",
                    localCoverId: pl.id, name: pl.name,
                    destination: .local(pl))
            }))
        // 焦点大图：我喜欢+最近3首
        // 下面顺序按长按拖动排好的来，没排过的照平台顺序
        // 账号组和网易云同步组是同一单就只摆一次；
        // 我喜欢全页只摆一个，当前账号那份优先
        var seenKeys: Set<String> = []
        var seenLiked = false
        return groups.compactMap { group in
            let items = orderedItems(group.items).filter { item in
                guard seenKeys.insert(item.key).inserted
                else { return false }
                if item.isLiked {
                    if seenLiked { return false }
                    seenLiked = true
                }
                return true
            }
            return items.isEmpty ? nil
                : PlaylistGroup(title: group.title, items: items)
        }
    }
    private func visibleGroups(
        from groups: [PlaylistGroup]) -> [PlaylistGroup] {
        groups.compactMap { group in
            let items = group.items.filter { !foldedKeys.contains($0.key) }
            return items.isEmpty ? nil : PlaylistGroup(title: group.title, items: items)
        }
    }
    private func foldedItems(
        from groups: [PlaylistGroup]) -> [PlaylistEntryItem] {
        var seen: Set<String> = []
        return orderedItems(groups.flatMap(\.items).filter {
            foldedKeys.contains($0.key) && seen.insert($0.key).inserted
        })
    }
    private var selectedAllFolded: Bool {
        !selectedKeys.isEmpty && selectedKeys.isSubset(of: foldedKeys)
    }
    private var foldActionTitle: String { selectedAllFolded ? "展开" : "折叠" }

    var body: some View {
        NavigationStack {
          GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let cols = landscape ? 4 : 2
            let gap: CGFloat = 16
            let cell = (geo.size.width - 32 - gap * CGFloat(cols - 1))
                / CGFloat(cols)
            let groups = allGroups
            let visible = visibleGroups(from: groups)
            let folded = foldedItems(from: groups)
            ScrollViewReader { proxy in
                // 分组一次算好共用
                // 和主页/搜索/我的一样用 ScrollView，不用 List：
                // List 自带顶部留白，会把大标题往下推，和其他页不在同一高度。
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if layoutMode == .focus {
                            focusHero(visible: visible,
                                      width: geo.size.width,
                                      height: landscape
                                          ? geo.size.height * 0.72
                                          : geo.size.width * 1.02)
                                .id("top")
                        } else {
                        PageTitleRow(title: "歌单") {
                            withAnimation { proxy.scrollTo("top", anchor: .top) }
                        } menu: {
                            HStack(spacing: 8) {
                                if selecting {
                                    // 取消/折叠悬浮在右上角
                                    // （见下面 overlay），滚动
                                    // 时固定浮着不跟列表走；
                                    // 这里只留等高空位，标题
                                    // 高度不变
                                    Color.clear.frame(
                                        width: 1, height: 40)
                                } else {
                                    playlistMenu()
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .id("top")
                        }
                        ForEach(visible) { group in
                            if layoutMode == .focus {
                                Text(group.title)
                                    .font(.system(size: 24, weight: .heavy))
                                    .foregroundStyle(G.ink)
                                    .lineLimit(1)
                                    .padding(.horizontal, 16)
                                    .padding(.top, 22).padding(.bottom, 12)
                                focusRow(group.items,
                                         cardW: min(168, geo.size.width * 0.44))
                            } else {
                                groupHead(group.title)
                                    .padding(.horizontal, 16)
                                if layoutMode == .grid {
                                    playlistGrid(group.items, cell: cell, cols: cols)
                                        .padding(.horizontal, 16)
                                } else {
                                    groupCard {
                                        ForEach(Array(group.items.enumerated()), id: \.element.key) { i, item in
                                            playlistEntry(item, scope: group.items)
                                            if i < group.items.count - 1 { rowDivider }
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                }
                            }
                        }
                        if !folded.isEmpty {
                            // 最下面的折叠区：默认折叠，点这一行才展开
                            groupCard {
                                Button {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                                        foldedExpanded.toggle()
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "folder")
                                            .font(.system(size: 22))
                                            .foregroundStyle(G.inkSoft)
                                            .frame(width: 52, height: 52)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("已折叠")
                                                .font(.system(size: 15, weight: .medium))
                                                .foregroundStyle(G.ink).lineLimit(1)
                                            Text("\(folded.count) 个歌单")
                                                .font(.system(size: 13)).foregroundStyle(G.inkSoft)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.down")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(G.inkFaint)
                                            .rotationEffect(.degrees(
                                                (foldedExpanded || selecting) ? 180 : 0))
                                    }
                                    .padding(.horizontal, 12).padding(.vertical, 9)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(foldedExpanded ? "收起已折叠歌单" : "展开已折叠歌单")
                                if foldedExpanded || selecting {
                                    if layoutMode == .focus {
                                        focusRow(folded,
                                                 cardW: min(168, geo.size.width * 0.44),
                                                 inset: 12)
                                            .padding(.bottom, 12)
                                    } else if layoutMode == .grid {
                                        playlistGrid(folded,
                                                     cell: cell - 24 / CGFloat(cols),
                                                     cols: cols)
                                            .padding(.horizontal, 12)
                                            .padding(.bottom, 12)
                                    } else {
                                        rowDivider
                                        ForEach(Array(folded.enumerated()), id: \.element.key) { i, item in
                                            playlistEntry(item, scope: folded)
                                            if i < folded.count - 1 { rowDivider }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 22)
                        }
                        Color.clear.frame(height: 56)
                    }
                }
                .background(G.bg)
                // 焦点：顶上大图贴顶，滚到屏顶不留白边
                .ignoresSafeArea(edges: layoutMode == .focus ? .top : [])
                .overlay(alignment: .top) {
                    if layoutMode == .focus && !selecting {
                        HStack(alignment: .center) {
                            Spacer()
                            playlistMenu()
                        }
                        .padding(.horizontal, 16)
                        // overlay 本身已在安全区下，再加 safeAreaInsets
                        // 会把更多按钮往下推一截
                        .padding(.top, 6)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if selecting {
                        HStack(spacing: 8) {
                            Button {
                                selecting = false
                                selectedKeys = []
                            } label: {
                                Text("取消")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(G.ink)
                                    .padding(.horizontal, 14)
                                    .frame(height: 40)
                                    .glassCapsule()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("取消选择")
                            Button { finishSelection() } label: {
                                Text(selectedKeys.isEmpty
                                     ? foldActionTitle
                                     : "\(foldActionTitle) \(selectedKeys.count)")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(G.bg)
                                    .padding(.horizontal, 14)
                                    .frame(height: 40)
                                    .glassCapsule(tint: G.ink)
                                    .opacity(selectedKeys.isEmpty ? 0.45 : 1)
                            }
                            .buttonStyle(.plain)
                            .disabled(selectedKeys.isEmpty)
                            .accessibilityLabel(foldActionTitle)
                        }
                        .padding(.top, layoutMode == .focus ? 6 : 14)
                        .padding(.trailing, 16)
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
                .onAppear { state.refreshAccountDataIfStale() }
                .sheet(isPresented: $showNew) {
                    NewPlaylistSheet().environmentObject(state).environmentObject(state.player).environmentObject(state.player.clock)
                }
                .sheet(isPresented: $showImport) {
                    ImportSheet().environmentObject(state).environmentObject(state.player).environmentObject(state.player.clock)
                }
                .sheet(isPresented: $showExportAll) {
                    ExportSheet(text: state.exportText(), title: "全部歌单")
                }
            }
          }
        }
    }
    /// 右上角菜单（标题行和焦点大图上共用一份）：
    /// 排列展开三种模式，当前模式打勾
    private func playlistMenu() -> some View {
        GlassCircleMenu {
            Button {
                selecting = true
                selectedKeys = []
            } label: {
                Label("选择", systemImage: "checkmark.circle")
            }
            Menu {
                ForEach(PlaylistLayoutMode.allCases, id: \.rawValue) { mode in
                    Button {
                        setLayoutMode(mode)
                    } label: {
                        Label(mode.title,
                              systemImage: layoutMode == mode
                                  ? "checkmark" : mode.icon)
                    }
                }
            } label: {
                Label("排列", systemImage: layoutMode.icon)
            }
            Button { showNew = true } label: {
                Label("新建歌单", systemImage: "plus")
            }
            Button { showImport = true } label: {
                Label("导入歌单", systemImage: "square.and.arrow.down")
            }
            Button { showExportAll = true } label: {
                Label("导出全部歌单", systemImage: "square.and.arrow.up")
            }
        }
    }

    // MARK: 焦点排列
    // 顶上照艺人页：封面大图贴顶铺满宽、下沿渐变化进底色，
    // 名字压在下半段。第一个默认「我喜欢的音乐」在最左，
    // 向右滑（手指左滑翻页）是最近收藏进歌单的歌曲，
    // 点歌曲直接播；下面依旧是歌单，按组横排大封面。
    private struct FocusPage: Identifiable {
        let id: String
        let cover: String
        var localCoverId: String? = nil
        let title: String
        let sub: String
        var item: PlaylistEntryItem? = nil
        var song: Song? = nil
        var queue: [Song] = []
        var queueIndex: Int = 0
    }
    /// 最近收藏进歌单的歌曲：收藏和各本地歌单都是新加的
    /// 插在最前，账号我喜欢也是最近在前；合并去重取前面
    private var recentCollectedSongs: [Song] {
        var seen: Set<String> = []
        var out: [Song] = []
        let pools = [state.accountLikedSongs, state.favorites]
            + state.localPlaylists.map { $0.songs }
        for pool in pools {
            for song in pool where seen.insert(song.key).inserted {
                out.append(song)
                if out.count >= 3 { return out }
            }
        }
        return out
    }
    private func focusPages(visible: [PlaylistGroup]) -> [FocusPage] {
        let items = visible.flatMap { $0.items }
        // 第一个默认我喜欢的音乐；没有就拿第一个歌单顶上
        let first = items.first { $0.name == "我喜欢的音乐" }
            ?? items.first
        var pages: [FocusPage] = []
        if let first {
            pages.append(FocusPage(
                id: "pl|" + first.key, cover: first.cover,
                localCoverId: first.localCoverId,
                title: first.name,
                // 歌单只留标题，下面不显示小字
                sub: "",
                item: first))
        }
        let recent = recentCollectedSongs
        for (i, song) in recent.enumerated() {
            pages.append(FocusPage(
                id: "song|" + song.key, cover: song.cover,
                title: song.title, sub: song.artist,
                song: song, queue: recent, queueIndex: i))
        }
        return pages
    }
    @ViewBuilder
    private func focusHero(visible: [PlaylistGroup],
                           width: CGFloat, height: CGFloat) -> some View {
        let pages = focusPages(visible: visible)
        if !pages.isEmpty {
            VStack(spacing: 0) {
                TabView(selection: $focusPage) {
                    ForEach(Array(pages.enumerated()), id: \.element.id) { i, page in
                        focusHeroPage(page, width: width, height: height)
                            .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(width: width, height: height)
                if pages.count > 1 {
                    HStack(spacing: 7) {
                        ForEach(pages.indices, id: \.self) { i in
                            Capsule()
                                .fill(i == focusPage
                                      ? G.inkSoft : G.line)
                                .frame(width: i == focusPage ? 18 : 6,
                                       height: 6)
                        }
                    }
                    .padding(.top, 14)
                    .animation(.spring(response: 0.35,
                                       dampingFraction: 0.9),
                               value: focusPage)
                }
            }
            .onChange(of: pages.count) { count in
                if focusPage >= count { focusPage = max(0, count - 1) }
            }
        }
    }
    @ViewBuilder
    private func focusHeroPage(_ page: FocusPage,
                               width: CGFloat,
                               height: CGFloat) -> some View {
        let label = ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [G.cardSoft, G.bg],
                           startPoint: .top, endPoint: .bottom)
                .frame(width: width, height: height)
            Group {
                if let localCoverId = page.localCoverId {
                    LocalCoverImage(playlistId: localCoverId,
                                    fallbackURL: page.cover,
                                    size: max(width, height),
                                    cornerRadius: 0)
                } else {
                    CoverImage(url: page.cover,
                               size: max(width, height),
                               cornerRadius: 0, onDark: true)
                }
            }
            .frame(width: width, height: height)
            .clipped()
            HeroFade().frame(width: width, height: height)
            VStack(alignment: .leading, spacing: 4) {
                Text(page.title)
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.45),
                            radius: 6, y: 2)
                    .lineLimit(2)
                if !page.sub.isEmpty {
                Text(page.sub)
                    .font(.system(size: 16))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.45),
                            radius: 6, y: 2)
                    .lineLimit(1)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 22)
            if selecting, let item = page.item {
                Image(systemName: selectedKeys.contains(item.key)
                      ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 28))
                    .foregroundStyle(selectedKeys.contains(item.key)
                                     ? G.blue : .white)
                    .background(Circle().fill(G.bg.opacity(0.85)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: .bottomTrailing)
                    .padding(16)
            }
        }
        .frame(width: width, height: height)
        .clipped()
        .contentShape(Rectangle())
        if let item = page.item {
            playlistEntry(item, draggable: false) { label }
        } else if let song = page.song {
            Button {
                if !selecting {
                    state.player.play(songs: page.queue,
                                      startAt: page.queueIndex)
                    showPlayer = true
                }
            } label: { label }
            .buttonStyle(.plain)
            .accessibilityLabel("\(song.title)，\(song.artist)")
        } else {
            label
        }
    }
    /// 焦点下面歌单横排：大封面、名字在图下，右边露下一张
    private func focusRow(_ items: [PlaylistEntryItem],
                          cardW: CGFloat,
                          inset: CGFloat = 16) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 16) {
                ForEach(Array(items.enumerated()), id: \.element.key) { _, item in
                    playlistEntry(item, scope: items) {
                        playlistGridCell(item, cell: cardW,
                                         selecting: selecting)
                    }
                }
            }
            .padding(.horizontal, inset)
        }
    }

    /// 长按拖动排序的落点：拖进哪首歌单就排到它前面，
    /// 拖动中实时让位，松手顺序存本机。
    private struct PlaylistDropDelegate: DropDelegate {
        let targetKey: String
        let scopeKeys: [String]
        @Binding var draggingKey: String?
        let reorder: (String, String, [String]) -> Void
        func validateDrop(info: DropInfo) -> Bool {
            guard let draggingKey else { return false }
            return scopeKeys.contains(draggingKey)
        }
        func dropEntered(info: DropInfo) {
            guard let draggingKey,
                  draggingKey != targetKey else { return }
            reorder(draggingKey, targetKey, scopeKeys)
        }
        func dropUpdated(info: DropInfo) -> DropProposal? {
            DropProposal(operation: .move)
        }
        func performDrop(info: DropInfo) -> Bool {
            draggingKey = nil
            return true
        }
    }

    @ViewBuilder
    private func playlistEntry<Label: View>(
        _ item: PlaylistEntryItem,
        scope: [PlaylistEntryItem] = [],
        draggable: Bool = true,
        @ViewBuilder label: () -> Label) -> some View {
        // 长按抬起拖动排序；轻点照旧进歌单。
        // 焦点大图和
        // 多选时不拖，免得和横滑翻页/勾选打架。
        if selecting || !draggable {
            playlistEntryContent(item, label: label)
        } else {
        Group {
            playlistEntryContent(item, label: label)
        }
        // 长按拖动不压透明度：拖动取消时系统不回调，
        // 压了会一直泛白回不来
        .onDrag {
            draggingPlaylistKey = item.key
            return NSItemProvider(
                object: item.key as NSString)
        } preview: {
            // 拖拽预览只摆封面，不要白底歌单名
            Group {
                if let localCoverId = item.localCoverId {
                    LocalCoverImage(playlistId: localCoverId,
                                    fallbackURL: item.cover,
                                    size: 72)
                } else {
                    CoverImage(url: item.cover, size: 72)
                }
            }
            .frame(width: 72, height: 72)
        }
        .onDrop(of: [.text],
                delegate: PlaylistDropDelegate(
                    targetKey: item.key,
                    scopeKeys: scope.map { $0.key },
                    draggingKey: $draggingPlaylistKey,
                    reorder: { dragged, target, scopeKeys in
                        reorderPlaylist(
                            dragged: dragged, target: target,
                            scope: scopeKeys)
                    }))
        }
    }

    @ViewBuilder
    private func playlistEntryContent<Label: View>(
        _ item: PlaylistEntryItem,
        @ViewBuilder label: () -> Label) -> some View {
        if selecting {
            Button {
                if selectedKeys.contains(item.key) {
                    selectedKeys.remove(item.key)
                } else {
                    selectedKeys.insert(item.key)
                }
            } label: {
                label()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.name)，\(selectedKeys.contains(item.key) ? "已选" : "未选")")
        } else {
            switch item.destination {
            case .remote(let pl):
                NavigationLink {
                    RemotePlaylistView(playlist: pl, showPlayer: $showPlayer)
                } label: {
                    label()
                }
                .buttonStyle(.plain)
            case .local(let pl):
                NavigationLink {
                    LocalPlaylistDetailView(playlistId: pl.id,
                                            showPlayer: $showPlayer)
                } label: {
                    label()
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("删除歌单", role: .destructive) { deleteLocal(pl) }
                }
            }
        }
    }
    @ViewBuilder
    private func playlistEntry(_ item: PlaylistEntryItem,
                               gridCell: CGFloat? = nil,
                               scope: [PlaylistEntryItem] = [])
        -> some View {
        playlistEntry(item, scope: scope) {
            playlistEntryLabel(item, gridCell: gridCell,
                               selecting: selecting)
        }
    }
    @ViewBuilder
    private func playlistEntryLabel(_ item: PlaylistEntryItem,
                                    gridCell: CGFloat?,
                                    selecting: Bool = false) -> some View {
        if let gridCell {
            playlistGridCell(item, cell: gridCell, selecting: selecting)
        } else {
            playlistRow(cover: item.cover, localCoverId: item.localCoverId,
                        name: item.name,
                        selecting: selecting,
                        selected: selectedKeys.contains(item.key))
        }
    }
    /// 排列大图：两列大封面，歌单名在图下，照专辑展示页
    private func playlistGrid(_ items: [PlaylistEntryItem],
                              cell: CGFloat, cols: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: 16),
                                 count: cols),
                  alignment: .leading, spacing: 20) {
            ForEach(Array(items.enumerated()), id: \.element.key) { _, item in
                playlistEntry(item, gridCell: cell, scope: items)
            }
        }
    }
    private func playlistGridCell(_ item: PlaylistEntryItem, cell: CGFloat,
                                  selecting: Bool) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topLeading) {
                if let localCoverId = item.localCoverId {
                    LocalCoverImage(playlistId: localCoverId,
                                    fallbackURL: item.cover, size: cell,
                                    cornerRadius: cell * 0.09)
                } else {
                    CoverImage(url: item.cover, size: cell,
                               cornerRadius: cell * 0.09)
                }
                if selecting {
                    Image(systemName: selectedKeys.contains(item.key)
                          ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24))
                        .foregroundStyle(selectedKeys.contains(item.key)
                                         ? G.blue : G.inkFaint)
                        .background(Circle().fill(G.bg.opacity(0.85)))
                        .padding(8)
                }
            }
            Text(item.name)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(G.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(width: cell, height: 38, alignment: .topLeading)
        }
        .contentShape(Rectangle())
    }
    private func finishSelection() {
        guard !selectedKeys.isEmpty else { return }
        var next = foldedKeys
        if selectedAllFolded {
            next.subtract(selectedKeys)
        } else {
            next.formUnion(selectedKeys)
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            foldedRaw = next.sorted().joined(separator: "\n")
            selecting = false
            selectedKeys = []
            // 折完回到默认折叠样子，点最下面那行才展开
            foldedExpanded = false
        }
    }
    private func deleteLocal(_ pl: LocalPlaylist) {
        PlaylistCoverStore.remove(for: pl.id)
        state.localPlaylists.removeAll { $0.id == pl.id }
        if state.localPlaylists.isEmpty {
            state.localPlaylists = [LocalPlaylist(id: "mof-default", name: "Mof歌单", songs: [])]
        }
        var next = foldedKeys
        next.remove("local|\(pl.id)")
        foldedRaw = next.sorted().joined(separator: "\n")
        playlistOrderRaw = playlistOrderKeys.filter {
            $0 != "local|\(pl.id)"
        }.joined(separator: "\n")
        state.persist(); state.pushCloud()
    }
    private func groupHead(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13)).foregroundStyle(G.inkSoft)
            .padding(.top, 22).padding(.bottom, 8)
    }
    private func groupCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        LazyVStack(spacing: 0) { content() }
            .padding(.vertical, 6).padding(.horizontal, 4)
            .background(G.card)
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(G.line, lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    private var rowDivider: some View {
        Divider().overlay(G.line).padding(.leading, 76)
    }
    private func playlistRow(cover: String, localCoverId: String? = nil,
                             name: String,
                             selecting: Bool = false,
                             selected: Bool = false) -> some View {
        HStack(spacing: 12) {
            if selecting {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(selected ? G.blue : G.inkFaint)
            }
            if let localCoverId {
                LocalCoverImage(playlistId: localCoverId, fallbackURL: cover, size: 52)
            } else {
                QueueCoverImage(url: cover)
            }
            Text(name)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(G.ink).lineLimit(1)
            Spacer()
            if !selecting {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(G.inkFaint)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .contentShape(Rectangle())
    }
    private func iconRow(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20)).foregroundStyle(G.blue)
                .frame(width: 52)
            Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(G.ink)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(G.inkFaint)
        }
        .padding(.horizontal, 12).padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

struct RemotePlaylistView: View {
    @EnvironmentObject var state: AppState
    let playlist: PlaylistInfo
    @Binding var showPlayer: Bool
    @State private var songs: [Song]
    @State private var cover: String
    @State private var loaded: Bool

    init(playlist: PlaylistInfo, showPlayer: Binding<Bool>) {
        self.playlist = playlist
        self._showPlayer = showPlayer
        // 打开过就直接摆缓存整单，不转圈、不重新拉
        let cached = PlaylistCache.memory(RemotePlaylistView.cacheKey(playlist)) // init只看内存，磁盘缓存load()后台读，免得列表每次刷新同步解码近千首
        self._songs = State(initialValue: cached?.songs ?? [])
        self._cover = State(initialValue: playlist.cover.isEmpty ? (cached?.cover ?? "") : playlist.cover)
        self._loaded = State(initialValue: cached != nil)
    }

    var body: some View {
        // 有缓存第一帧就摆歌；没缓存先摆封面名字 + 骨架，不整页转圈
        SongListView(title: playlist.liked ? "我喜欢的音乐" : playlist.displayName,
                     cover: cover, songs: songs, loading: !loaded,
                     onRetry: { loaded = false; Task { await load() } },
                     showPlayer: $showPlayer)
        .task { await load() }
    }

    static func cacheKey(_ playlist: PlaylistInfo) -> String {
        if let source = playlist.source, let accountId = playlist.accountId {
            return "pl-\(source)-\(accountId)-\(playlist.remoteId ?? String(playlist.id))"
        }
        return "pl-\(playlist.id)"
    }
    private func load() async {
        let key = Self.cacheKey(playlist)
        var cached = PlaylistCache.memory(key)
        if cached == nil {
            cached = await PlaylistCache.load(key)
            if let cached {
                if songs != cached.songs { songs = cached.songs }
                if cover.isEmpty { cover = cached.cover }
                if !loaded { loaded = true }
            }
        }
        // 缓存先摆，后台每次打开都刷新一遍：歌单加了新歌，
        // 列表、首数、顶部大封面要跟着变，不能等缓存过期
        // （15 分钟）才换。拿到空的留旧版，不清空。
        _ = cached
        // 缓存先摆、能滑了再刷新：刚进页就发请求+整单
        // 对比换列表，会和转场/第一下滑动抢帧，短暂滑不动
        if cached != nil {
            try? await Task.sleep(nanoseconds: 500_000_000)
            if Task.isCancelled { return }
        }
        if let accountId = playlist.accountId,
           let account = AccountStore.all().first(where: { $0.id == accountId }) {
            let fresh = await ProviderAPI.playlistSongs(
                account: account, playlist: playlist)
            if !fresh.isEmpty {
                if fresh != songs { songs = fresh }
                // 我喜欢大封面跟第一首走（平台封面更新慢，
                // 还摆上一首的图）；别的歌单封面等账号刷新
                if playlist.liked, let c = fresh.first?.cover,
                   !c.isEmpty, cover != c { cover = c }
                PlaylistCache.save(key: key, name: playlist.name,
                                   cover: cover, songs: fresh)
                state.updatePlaylistMeta(playlist, cover: cover,
                                         count: fresh.count)
            }
            if !loaded { loaded = true }
            return
        }
        let fresh = await API.playlistSongs(id: playlist.id)
        if !fresh.songs.isEmpty {
            if fresh.songs != songs { songs = fresh.songs }
            // 封面该换就换：以前只在封面为空时才换，
            // 歌单变了大图永远是旧的。我喜欢跟第一首，
            // 别的认平台最新封面。
            if playlist.liked, let c = fresh.songs.first?.cover,
               !c.isEmpty {
                if cover != c { cover = c }
            } else if !fresh.cover.isEmpty, cover != fresh.cover {
                cover = fresh.cover
            }
            PlaylistCache.save(key: key, name: fresh.name.isEmpty ? playlist.name : fresh.name,
                               cover: cover,
                               songs: fresh.songs)
            state.updatePlaylistMeta(playlist, cover: cover,
                                     count: fresh.songs.count)
        }
        if !loaded { loaded = true }
    }
}

struct ArtistView: View {
    let artist: ArtistInfo
    @Binding var showPlayer: Bool
    @State private var songs: [Song]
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
        // 有缓存第一帧就摆歌；没缓存先摆头像名字 + 骨架，不整页转圈
        SongListView(title: artist.name, cover: cover, songs: songs,
                     headerLeading: false,
                     loading: !loaded,
                     onRetry: { loaded = false; Task { await load() } },
                     showPlayer: $showPlayer)
        .task { await load() }
    }

    private func load() async {
        let key = "artist-\(artist.id)"
        var cached = PlaylistCache.memory(key)
        if cached == nil {
            cached = await PlaylistCache.load(key)
            if let cached {
                songs = cached.songs
                if cover.isEmpty { cover = cached.cover }
                loaded = true
            }
        }
        if let cached, PlaylistCache.isFresh(cached) { return }
        let fresh = await API.artistSongs(id: artist.id, name: artist.name,
                                          alias: artist.alias)
        if !fresh.songs.isEmpty {
            if fresh.songs != songs { songs = fresh.songs }
            if cover.isEmpty { cover = fresh.cover }
            PlaylistCache.save(key: key, name: fresh.name.isEmpty ? artist.name : fresh.name,
                               cover: fresh.cover.isEmpty ? cover : fresh.cover,
                               songs: fresh.songs)
        }
        loaded = true
    }
}

// MARK: - 搜索（照网页：大标题、玻璃搜索胶囊、来源分段胶囊）

struct SearchView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @Binding var showPlayer: Bool
    @State private var query = ""
    @State private var source = MusicSource.enabled().first ?? "netease"
    @State private var results: [Song] = []
    @State private var artists: [ArtistInfo] = []
    @State private var chartName = MusicSource.isEnabled("netease")
        ? SeedData.chartName : "排行"
    @State private var chart: [Song] = MusicSource.isEnabled("netease")
        ? SeedData.chart : []
    @State private var searching = false
    @State private var searched = false
    @State private var offset = 0
    @State private var hasMore = true
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        PageTitleRow(title: "搜索") {
                            withAnimation { proxy.scrollTo("top", anchor: .top) }
                        } menu: { EmptyView() }
                        .id("top")
                        // 第一栏：系统真搜索栏 UISearchBar（minimal），
                        // 整行一条，清除钮和键盘搜索键都是系统的；
                        // 用新 SDK 编时它自己就是真玻璃，不自绘胶囊。
                        SystemSearchBar(text: $query, placeholder: "搜歌曲、歌手",
                                        onSubmit: { text in
                                            query = text
                                            Task { await doSearch(reset: true, q: text) }
                                        },
                                        onClear: {
                                            searched = false; results = []; artists = []
                                        })
                        // 左右拉齐：整行铺满，抵掉搜索栏自带的
                        // 左右内缩，框边和下面分段/卡片对齐
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .padding(.horizontal, -8)
                        .padding(.top, 6)
                        // 第二栏：播放音源。用系统分段控件，iOS 27 上
                        // 它本身就是系统真玻璃，不自己画选中胶囊。
                        // 只选了一个源就不出现这一栏。
                        if state.selectedSources.count > 1 {
                            Picker("播放音源", selection: $source) {
                                ForEach(state.selectedSources, id: \.self) { src in
                                    Text(src == "apple" ? "Apple"
                                             : (MusicSource.names[src] ?? src)).tag(src)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(height: 44)
                            .padding(.top, 12)
                            .onChange(of: source) { _ in
                                Task { await loadHome() }
                                if searched { Task { await doSearch(reset: true) } }
                            }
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
                                        ForEach(Array(artists.prefix(8).enumerated()), id: \.offset) { _, artist in
                                            NavigationLink {
                                                ArtistPageView(artist: artist, showPlayer: $showPlayer)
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
                            // 一次只抓 30 首，不是总数，不写几首
                            SectionHead(title: "搜索结果")
                            if !results.isEmpty {
                                SongCardList(songs: results, showPlayer: $showPlayer,
                                             onLastAppear: {
                                                 // 网易云/QQ/酷我都自动加载下一批
                                                 if hasMore && !searching && results.count >= 20 {
                                                     Task { await doSearch(reset: false) }
                                                 }
                                             })
                            } else if !searching {
                                Text(source == "apple"
                                     ? "Apple 没找到，或网络没通，换个词重试"
                                     : "没找到，换个词试试")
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
                            if !chart.isEmpty {
                                SectionHead(title: chartName.isEmpty ? "排行" : chartName)
                                SongCardList(songs: chart, numbered: true, showPlayer: $showPlayer)
                            }
                        }
                        Color.clear.frame(height: 56)
                    }
                    .padding(.horizontal, 16)
                }
                .background(G.bg)
                .scrollDismissesKeyboard(.immediately)
                .toolbar(.hidden, for: .navigationBar)
                .task {
                    if let q = state.pendingSearchQuery {
                        state.pendingSearchQuery = nil
                        if let src = state.pendingSearchSource {
                            state.pendingSearchSource = nil
                            source = src
                        }
                        query = q
                        await doSearch(reset: true, q: q)
                    }
                    if let platform = state.activeAccount?.platform,
                       state.selectedSources.contains(platform) {
                        source = platform
                    }
                    await loadHome()
                }
                .onChange(of: state.pendingSearchQuery) { q in
                    if let q {
                        state.pendingSearchQuery = nil
                        if let src = state.pendingSearchSource {
                            state.pendingSearchSource = nil
                            source = src
                        }
                        query = q
                        Task { await doSearch(reset: true, q: q) }
                    }
                }
                .onChange(of: state.activeAccountId) { _ in
                    if let platform = state.activeAccount?.platform,
                       state.selectedSources.contains(platform),
                       source != platform {
                        source = platform
                        Task { await loadHome() }
                        if searched { Task { await doSearch(reset: true) } }
                    }
                }
                .onChange(of: state.selectedSources) { selected in
                    // 设置里增减播放音源，搜索页跟着变；
                    // 当前源被关掉就切到剩下的第一个并重搜
                    if !selected.contains(source) {
                        source = selected.first ?? "netease"
                    }
                    Task { await loadHome() }
                    if searched { Task { await doSearch(reset: true) } }
                }
            }
        }
    }
    private func loadHome() async {
        if !state.selectedSources.contains(source) {
            source = state.selectedSources.first ?? "netease"
        }
        let home = await API.searchHome(source: source)
        chartName = home.chartName; chart = home.chart
    }
    private func doSearch(reset: Bool, q rawQ: String? = nil) async {
        if !state.selectedSources.contains(source) {
            source = state.selectedSources.first ?? "netease"
        }
        let q = (rawQ ?? query).trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        if !reset && (searching || !hasMore) { return }
        if reset {
            offset = 0; results = []; searched = true; hasMore = true
            state.searchHistory.removeAll { $0 == q }
            state.searchHistory.insert(q, at: 0)
            if state.searchHistory.count > 20 { state.searchHistory = Array(state.searchHistory.prefix(20)) }
            state.persist()
        }
        searching = true
        async let foundArtists: [ArtistInfo] = {
            source == "netease" ? await API.searchArtists(q) : []
        }()
        async let foundPage = API.search(q, source: source, offset: offset)
        if reset { artists = await foundArtists }
        let page = await foundPage
        searching = false
        if reset { results = page }
        else {
            let seen = Set(results.map { $0.key })
            let fresh = page.filter { !seen.contains($0.key) }
            results += fresh
            if fresh.isEmpty { hasMore = false }
        }
        if page.isEmpty { hasMore = false }
        // 每批固定 30，过滤掉几首也按整批往后翻，不重复拿同一页
        offset += 30
    }
}

/// 系统搜索栏：直接用 UISearchBar，不自绘。
/// SwiftUI searchable 在导航栏抽屉里是灰底，minimal 的
/// UISearchBar 用新 SDK 编时是系统真玻璃，所以用这个。
struct SystemSearchBar: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let onSubmit: (String) -> Void
    let onClear: () -> Void

    final class Coordinator: NSObject, UISearchBarDelegate {
        var parent: SystemSearchBar
        // 上次从外面（点搜索历史）写进来的字，和绑定对账用
        var lastBindingText = ""
        init(_ parent: SystemSearchBar) { self.parent = parent }
        func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
            // 拼音组字中（还没选字上屏）：不回写绑定、不触发页面重画，
            // 不然回写会把没打完的拼音打断、自动上屏抢字。
            // 选字上屏后 markedTextRange 变空，那次再同步。
            if searchBar.searchTextField.markedTextRange != nil { return }
            lastBindingText = searchText
            if parent.text != searchText { parent.text = searchText }
            if searchText.isEmpty { parent.onClear() }
        }
        func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
            // 先收键盘让组字上屏，再拿框里最终的字去搜，
            // 不拿可能还没同步的绑定旧值
            searchBar.resignFirstResponder()
            let finalText = searchBar.text ?? ""
            lastBindingText = finalText
            if parent.text != finalText { parent.text = finalText }
            parent.onSubmit(finalText)
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UISearchBar {
        let bar = UISearchBar()
        bar.delegate = context.coordinator
        bar.placeholder = placeholder
        bar.searchBarStyle = .minimal
        bar.autocorrectionType = .no
        bar.returnKeyType = .search
        bar.backgroundColor = .clear
        bar.isTranslucent = true
        bar.text = text
        context.coordinator.lastBindingText = text
        return bar
    }
    func updateUIView(_ bar: UISearchBar, context: Context) {
        context.coordinator.parent = self
        // 组字中绝不往框里回写字，一回写拼音就被打断上屏
        if bar.searchTextField.markedTextRange != nil { return }
        // 只认外面改的字（点搜索历史）：绑定和上次对账的一样，
        // 说明是自己打字引起的重画，框里的字已经是对的，不碰它
        if text != context.coordinator.lastBindingText {
            context.coordinator.lastBindingText = text
            if bar.text != text { bar.text = text }
        }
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
                    }
                    .controlSize(.small)
                    .systemGlassButton()
                }
            }
        }
    }
}

// MARK: - 我的 / 设置 / 同步

/// 「我的」页我喜欢跟账号换：有账号只摆当前账号那份，
/// 拿不到先空着等，不退 UID/本地收藏冒充这个账号的；
/// 没账号才摆 UID 同步那份，再退本地收藏。
struct MineLikedView: View {
    @EnvironmentObject var state: AppState
    @Binding var showPlayer: Bool
    @State private var syncedSongs: [Song] = []
    @State private var loading = false
    private var songs: [Song] {
        if state.activeAccount != nil {
            return state.accountLikedSongs
        }
        if !syncedSongs.isEmpty { return syncedSongs }
        return state.favorites
    }
    private var cover: String {
        // 我喜欢大封面跟第一首走，歌单封面字段更新慢会摆旧图
        if let c = songs.first?.cover, !c.isEmpty { return c }
        if state.activeAccount != nil {
            return state.accountLikedPlaylist?.cover ?? ""
        }
        return state.likedPlaylist?.cover ?? ""
    }
    var body: some View {
        SongListView(title: "我喜欢的音乐", cover: cover, songs: songs,
                     loading: (loading || state.accountLoading) && songs.isEmpty,
                     showPlayer: $showPlayer)
            .task(id: "\(state.activeAccountId)|\(state.uid)") {
                await load()
            }
    }
    private func load() async {
        // 账号我喜欢还没拿到就再拉一次，拿到后 state 变了列表自己换；
        // 有账号就不拉 UID 那份，切哪个账号看哪个账号的我喜欢
        if state.activeAccount != nil {
            if state.accountLikedSongs.isEmpty,
               !state.accountLoading {
                state.refreshAccountData()
            }
            return
        }
        guard let pl = state.likedPlaylist else { return }
        let uid = state.uid
        if syncedSongs.isEmpty,
           let cached = await PlaylistCache.load("pl-\(pl.id)") {
            if state.uid == uid { syncedSongs = cached.songs }
        }
        loading = syncedSongs.isEmpty
        let fresh = await API.playlistSongs(id: pl.id)
        loading = false
        guard state.uid == uid, !fresh.songs.isEmpty else { return }
        syncedSongs = fresh.songs
        let newCover = fresh.songs.first?.cover ?? pl.cover
        PlaylistCache.save(key: "pl-\(pl.id)", name: pl.name,
                           cover: newCover, songs: fresh.songs)
        state.updatePlaylistMeta(pl, cover: newCover,
                                 count: fresh.songs.count)
    }
}

struct MineView: View {
    @EnvironmentObject var state: AppState
    @Binding var showPlayer: Bool
    @State private var showLogout = false
    @State private var showAccounts = false
    @State private var showSettings = false
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        PageTitleRow(title: "我的") {
                            withAnimation { proxy.scrollTo("top", anchor: .top) }
                        } menu: {
                            NavigationLink {
                                SettingsView()
                            } label: {
                                // 设置按钮只留齿轮，不写「设置」两字
                                Image(systemName: "gearshape")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(G.ink)
                                    .frame(width: 40, height: 40)
                                    .glassCapsule()
                                    .accessibilityLabel("设置")
                            }
                        }
                        .id("top")
                        HStack(spacing: 14) {
                            if let account = state.activeAccount {
                                AccountAvatarView(account: account,
                                                  size: 56)
                            } else {
                                CoverImage(url: state.avatar, size: 56)
                                    .clipShape(Circle())
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(state.activeAccount?.nickname ?? (state.isSynced ? state.nickname : "未登录"))
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(G.ink).lineLimit(1)
                                Text(state.activeAccount.map {
                                    MusicSource.name($0.platform)
                                } ?? "网易云 / QQ / 酷狗 / 汽水 / 波点")
                                    .font(.system(size: 13)).foregroundStyle(G.inkSoft)
                            }
                            Spacer()
                            Button(state.accounts.isEmpty ? "登录" : "切换") {
                                showAccounts = true
                            }
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(G.bg)
                            .tint(G.ink)
                            .systemGlassButton(prominent: true)
                        }
                        .padding(16)
                        .background(G.card)
                        .overlay {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(G.line, lineWidth: 1)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .contentShape(Rectangle())
                        .onTapGesture { showAccounts = true }
                        .padding(.top, 8)
                        VStack(spacing: 0) {
                            NavigationLink {
                                MineLikedView(showPlayer: $showPlayer)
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
                        Color.clear.frame(height: 56)
                    }
                    .padding(.horizontal, 16)
                }
                .background(G.bg)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $showSettings) {
                    SettingsView()
                }
                .onChange(of: state.pendingSettings) { want in
                    if want {
                        showSettings = true
                        state.pendingSettings = false
                    }
                }
                .onChange(of: state.pendingAccounts) { want in
                    if want {
                        showAccounts = true
                        state.pendingAccounts = false
                    }
                }
                .onAppear {
                    if state.pendingSettings {
                        showSettings = true
                        state.pendingSettings = false
                    }
                    if state.pendingAccounts {
                        showAccounts = true
                        state.pendingAccounts = false
                    }
                }
                .sheet(isPresented: $showAccounts) { AccountsView().environmentObject(state).environmentObject(state.player).environmentObject(state.player.clock) }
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
    @State private var coverCustomText = ""
    @State private var statsTick = 0
    @State private var sourcesExpanded = false

    // 分组页配色走 G.groupedBg/groupedCard：浅色白底、
    // 深色苹果黑底，不要纯黑整页、不要系统分组灰底
    private var groupedBG: Color { G.groupedBg }
    private var cardBG: Color { G.groupedCard }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                Text("设置")
                    .font(.system(size: 34, weight: .heavy)).foregroundStyle(G.ink)
                    .padding(.top, 14)

                settingsGroup("常用") {
                    Toggle("歌单内歌曲封面", isOn: $state.songCoverOn)
                        .font(.system(size: 17))
                        .onChange(of: state.songCoverOn) { _ in state.persist() }
                        .settingsRow()
                    rowDivider
                    // 收藏到歌单：每个歌单都可选，导入/自建/Mof歌单都在，
                    // 外加我喜欢的音乐
                    choiceRow("收藏到歌单",
                              value: state.favTargetName,
                              options: state.localPlaylists.map { ($0.name, $0.id) }
                                  + [("我喜欢的音乐", "liked")],
                              selected: state.favTargetId) { state.favTarget = $0; state.persist() }
                    rowDivider
                    // 主页模式：所有歌单都可选，同步/本地都在
                    choiceRow("主页模式", value: state.homeModeName,
                              options: state.homeModeOptions,
                              selected: state.homeModeSelectedId) { state.homeMode = $0; state.persist() }
                    rowDivider
                    choiceRow("主页样式", value: state.homeStyle,
                              options: [("默认", "默认"), ("瀑布", "瀑布")],
                              selected: state.homeStyle) { state.homeStyle = $0; state.persist() }
                    rowDivider
                    // 首页歌曲推荐：每日推荐接每日推荐歌单那份；
                    // 无限按风格推，首页下拉换一批 30 首不累加
                    choiceRow("首页歌曲推荐",
                              value: state.homeRecommendMode,
                              options: [("每日推荐", "每日推荐"),
                                        ("无限", "无限")],
                              selected: state.homeRecommendMode) {
                        state.homeRecommendMode = $0; state.persist()
                    }
                    rowDivider
                    choiceRow("音质选择", value: state.audioQuality,
                              options: AudioQuality.allCases.map {
                                  ($0.rawValue, $0.rawValue)
                              },
                              selected: state.audioQuality) {
                        state.audioQuality = $0; state.persist()
                        API.clearSourceCaches()
                    }
                    rowDivider
                    Toggle("切歌无缝衔接", isOn: $state.gaplessOn)
                        .font(.system(size: 17))
                        .onChange(of: state.gaplessOn) { _ in
                            state.persist()
                            state.player.refreshGapless()
                        }
                        .settingsRow()
                    rowDivider
                    // 小组件歌单：默认每日推荐，任意歌单可选
                    choiceRow("小组件歌单",
                              value: state.widgetPlaylistName,
                              options: state.widgetPlaylistOptions,
                              selected: state.widgetPlaylist) {
                        state.selectWidgetPlaylist($0)
                    }
                }

                // 所有音源统一折叠为「音源」一行，点开才展开开关
                VStack(spacing: 0) {
                    Button {
                        withAnimation(.snappy(duration: 0.28)) {
                            sourcesExpanded.toggle()
                        }
                    } label: {
                        HStack {
                            Text("音源").font(.system(size: 17))
                                .foregroundStyle(G.ink)
                            Spacer()
                            Text("\(state.selectedSources.count) 个")
                                .font(.system(size: 17))
                                .foregroundStyle(G.inkSoft)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(G.inkFaint)
                                .rotationEffect(.degrees(
                                    sourcesExpanded ? 90 : 0))
                        }
                        .settingsRow()
                    }
                    .buttonStyle(.plain)
                    if sourcesExpanded {
                        ForEach(Array(MusicSource.all.enumerated()),
                                id: \.element) { _, source in
                            rowDivider
                            Toggle(MusicSource.names[source] ?? source,
                                   isOn: Binding(
                                    get: { state.selectedSources.contains(source) },
                                    set: { state.setSource(source, enabled: $0) }))
                                .font(.system(size: 17))
                                .settingsRow()
                        }
                    }
                }
                .background(cardBG)
                .clipShape(RoundedRectangle(cornerRadius: 28,
                                            style: .continuous))

                settingsGroup("播放页和歌词") {
                    choiceRow("播放器样式", value: state.playerStyle,
                              options: [("极简", "极简"), ("经典", "经典")],
                              selected: state.playerStyle) { state.playerStyle = $0; state.persist() }
                    rowDivider
                    choiceRow("横屏播放样式", value: state.landStyle,
                              options: [("跟随", "跟随"), ("空间", "空间"), ("蒙太奇", "蒙太奇")],
                              selected: state.landStyle) { state.landStyle = $0; state.persist() }
                    rowDivider
                    Toggle("歌词居左", isOn: $state.lyricLeft)
                        .font(.system(size: 17))
                        .onChange(of: state.lyricLeft) { _ in state.persist() }
                        .settingsRow()
                    rowDivider
                    Toggle("强制全屏", isOn: $state.forceFullscreen)
                        .font(.system(size: 17))
                        .onChange(of: state.forceFullscreen) { _ in state.persist() }
                        .settingsRow()
                }

                VStack(alignment: .leading, spacing: 8) {
                    settingsGroup("音频下载") {
                        Toggle("自动缓存", isOn: $state.autoDownload)
                            .font(.system(size: 17))
                            .onChange(of: state.autoDownload) { _ in state.persist() }
                            .settingsRow()
                        rowDivider
                        Menu {
                            cacheOption("1G", 1); cacheOption("2G", 2); cacheOption("3G", 3)
                            cacheOption("4G", 4); cacheOption("5G", 5); cacheOption("自定义", -1)
                        } label: {
                            HStack {
                                Text("歌曲缓存上限").font(.system(size: 17)).foregroundStyle(G.ink)
                                Spacer()
                                Text(state.cacheCustom ? "自定义" : "\(Int(state.cacheGB))G")
                                    .font(.system(size: 17)).foregroundStyle(G.inkSoft)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(G.inkFaint)
                            }.settingsRow()
                        }
                        if state.cacheCustom {
                            rowDivider
                            HStack {
                                TextField("自定义 GB", text: $customText).keyboardType(.decimalPad)
                                    .font(.system(size: 17))
                                Button("确定") {
                                    if let v = Double(customText), v >= 0.1, v <= 20 {
                                        state.cacheGB = v; state.applyCacheLimit(); statsTick += 1
                                    }
                                }.font(.system(size: 17))
                            }.settingsRow()
                        }
                        rowDivider
                        Menu {
                            coverCacheOption("1G", 1); coverCacheOption("2G", 2)
                            coverCacheOption("3G", 3); coverCacheOption("4G", 4)
                            coverCacheOption("5G", 5); coverCacheOption("自定义", -1)
                        } label: {
                            HStack {
                                Text("封面缓存上限").font(.system(size: 17)).foregroundStyle(G.ink)
                                Spacer()
                                Text(state.coverCacheCustom ? "自定义" : "\(Int(state.coverCacheGB))G")
                                    .font(.system(size: 17)).foregroundStyle(G.inkSoft)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(G.inkFaint)
                            }.settingsRow()
                        }
                        if state.coverCacheCustom {
                            rowDivider
                            HStack {
                                TextField("自定义 GB", text: $coverCustomText).keyboardType(.decimalPad)
                                    .font(.system(size: 17))
                                Button("确定") {
                                    if let v = Double(coverCustomText), v >= 0.1, v <= 20 {
                                        state.coverCacheGB = v; state.applyCoverCacheLimit(); statsTick += 1
                                    }
                                }.font(.system(size: 17))
                            }.settingsRow()
                        }
                        rowDivider
                        HStack {
                            Text("已下载").font(.system(size: 17)).foregroundStyle(G.ink)
                            Spacer()
                            Text("\(player.songCache.count) 首 · \(formatBytes(player.songCache.totalBytes))")
                                .font(.system(size: 17)).foregroundStyle(G.inkSoft)
                        }.settingsRow()
                        rowDivider
                        Button("清除下载", role: .destructive) { player.songCache.clearAll(); statsTick += 1 }
                            .font(.system(size: 17))
                            .settingsRow()
                        rowDivider
                        HStack {
                            Text("封面缓存").font(.system(size: 17)).foregroundStyle(G.ink)
                            Spacer()
                            Text("\(state.coverCache.count) 张 · \(formatBytes(state.coverCache.totalBytes))")
                                .font(.system(size: 17)).foregroundStyle(G.inkSoft)
                        }.settingsRow()
                        rowDivider
                        Button("清除封面", role: .destructive) { state.coverCache.clearAll(); statsTick += 1 }
                            .font(.system(size: 17))
                            .settingsRow()
                    }
                }.id(statsTick)

                settingsGroup("更多") {
                    Toggle("灵动岛团子", isOn: $state.islandMascotOn)
                        .font(.system(size: 17))
                        .onChange(of: state.islandMascotOn) { _ in
                            state.persist()
                        }
                        .settingsRow()
                    rowDivider
                    choiceRow("团子眼睛", value: state.islandEyeSize,
                              options: [("小眼睛", "小眼睛"),
                                        ("大眼睛", "大眼睛")],
                              selected: state.islandEyeSize) {
                        state.islandEyeSize = $0; state.persist()
                    }
                }
            }
            // 横屏别把卡片拉满整屏宽：限宽居中，和竖屏同一列，
            // 不和左右安全区/返回键错位重叠；竖屏宽不够限宽，
            // 样子不变
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.bottom, 56)
        }
        // 不要给 ScrollView 本身加底部 padding：那会把滚动区
        // 截短，内容硬切、下面留一条黑带看着像重叠。
        // 迷你播放器+底栏的高度系统安全区已经算了，
        // 内容自己留的底部 padding 够最后一组滚出来。
        // 背景铺满整屏，横屏上下左右不露底下页面
        .background { groupedBG.ignoresSafeArea() }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .iosGlassBack()
        .onAppear { state.refreshAccountDataIfStale() }
    }

    private var rowDivider: some View {
        Divider().overlay(G.line).padding(.leading, 20)
    }

    private func valueRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 17)).foregroundStyle(G.ink)
            Spacer()
            Text(value).font(.system(size: 17)).foregroundStyle(G.inkSoft)
        }.settingsRow()
    }

    /// 单行选择：左边标题，右边当前值 + 上下小箭头，点开菜单打勾（照系统设置）
    private func choiceRow(_ title: String, value: String,
                           options: [(String, String)], selected: String,
                           pick: @escaping (String) -> Void) -> some View {
        Menu {
            ForEach(options, id: \.1) { opt in
                Button { pick(opt.1) } label: {
                    if opt.1 == selected { Label(opt.0, systemImage: "checkmark") }
                    else { Text(opt.0) }
                }
            }
        } label: {
            HStack {
                Text(title).font(.system(size: 17)).foregroundStyle(G.ink)
                Spacer()
                Text(value).font(.system(size: 17)).foregroundStyle(G.inkSoft)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(G.inkFaint)
            }.settingsRow()
        }
    }

    private func cacheOption(_ title: String, _ value: Double) -> some View {
        Button {
            if value < 0 { state.cacheCustom = true }
            else { state.cacheCustom = false; state.cacheGB = value; state.applyCacheLimit() }
            statsTick += 1
        } label: {
            if (value < 0 && state.cacheCustom) || (!state.cacheCustom && state.cacheGB == value) {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }

    private func coverCacheOption(_ title: String, _ value: Double) -> some View {
        Button {
            if value < 0 { state.coverCacheCustom = true }
            else { state.coverCacheCustom = false; state.coverCacheGB = value; state.applyCoverCacheLimit() }
            statsTick += 1
        } label: {
            if (value < 0 && state.coverCacheCustom)
                || (!state.coverCacheCustom && state.coverCacheGB == value) {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }

    @ViewBuilder
    private func settingsGroup<Content: View>(_ title: String,
                                              @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13)).foregroundStyle(G.inkSoft)
                .padding(.horizontal, 20)
            VStack(spacing: 0) { content() }
                .background(cardBG)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
    }
}

private extension View {
    func settingsRow() -> some View {
        self.padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(minHeight: 56)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
    }
}

struct SyncView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) var dismiss
    @State private var input = ""
    @State private var syncing = false
    @State private var error = ""

    // 和设置页同一套分组配色，深浅都一样
    private var groupedBG: Color { G.groupedBg }
    private var cardBG: Color { G.groupedCard }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    if !state.isSynced {
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("粘贴网易云主页链接或 UID", text: $input)
                                .autocorrectionDisabled()
                                .font(.system(size: 17))
                                .settingsRow()
                                .background(cardBG)
                                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                            Text("获取方法：网易云 - 我的 - 右上角更多 - 分享 - 复制链接")
                                .font(.system(size: 13)).foregroundStyle(G.inkSoft)
                                .padding(.horizontal, 20)
                            if !error.isEmpty {
                                Text(error).font(.system(size: 13)).foregroundStyle(.red)
                                    .padding(.horizontal, 20)
                            }
                        }
                    } else {
                        HStack(spacing: 14) {
                            CoverImage(url: state.avatar, size: 56).clipShape(Circle())
                            Text(state.nickname)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(G.ink)
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(cardBG)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("同步歌单")
                                .font(.system(size: 13)).foregroundStyle(G.inkSoft)
                                .padding(.horizontal, 20)
                            VStack(spacing: 0) {
                                ForEach(Array(state.syncedPlaylists.enumerated()),
                                        id: \.offset) { index, pl in
                                    Toggle(pl.liked ? "我喜欢的音乐" : pl.displayName, isOn: Binding(
                                        get: { state.syncEnabled[String(pl.id)] ?? true },
                                        set: { state.syncEnabled[String(pl.id)] = $0; state.persist() }))
                                        .font(.system(size: 17))
                                        .lineLimit(1)
                                        .settingsRow()
                                    if index < state.syncedPlaylists.count - 1 {
                                        Divider().overlay(G.line).padding(.leading, 20)
                                    }
                                }
                            }
                            .background(cardBG)
                            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 32)
            }
            .background { groupedBG.ignoresSafeArea() }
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

// MARK: - 播放页（照网页液态玻璃：经典 / 极简）

/// 播放/暂停图标照网页 SVG 原样画（24 坐标系）：三角是圆角的，
/// 暂停两竖条圆角 1.6。不要用系统 play.fill/pause.fill，
/// 那个三角尖、竖条方，和网页不是一个样子。
struct PlayPauseIcon: View {
    let isPlaying: Bool
    var size: CGFloat
    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 24
            if isPlaying {
                for x in [6.0, 13.8] {
                    let r = CGRect(x: x * s, y: 4.5 * s, width: 4.2 * s, height: 15 * s)
                    ctx.fill(Path(roundedRect: r, cornerRadius: 1.6 * s), with: .foreground)
                }
            } else {
                var p = Path()
                p.move(to: CGPoint(x: 7 * s, y: 6.4 * s))
                p.addQuadCurve(to: CGPoint(x: 9.2 * s, y: 5.1 * s),
                               control: CGPoint(x: 7 * s, y: 3.9 * s))
                p.addLine(to: CGPoint(x: 18.5 * s, y: 10.3 * s))
                p.addQuadCurve(to: CGPoint(x: 18.5 * s, y: 13.7 * s),
                               control: CGPoint(x: 20.5 * s, y: 12 * s))
                p.addLine(to: CGPoint(x: 9.2 * s, y: 18.9 * s))
                p.addQuadCurve(to: CGPoint(x: 7 * s, y: 17.6 * s),
                               control: CGPoint(x: 7 * s, y: 20.1 * s))
                p.closeSubpath()
                ctx.fill(p, with: .foreground)
            }
        }
        .frame(width: size, height: size)
    }
}

/// 上一首/下一首照网页 SVG：圆角三角 + 圆角竖条。
struct PrevNextIcon: View {
    let next: Bool
    var size: CGFloat
    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 24
            var p = Path()
            if next {
                p.move(to: CGPoint(x: 6 * s, y: 5.4 * s))
                p.addLine(to: CGPoint(x: 6 * s, y: 18.6 * s))
                p.addQuadCurve(to: CGPoint(x: 7.6 * s, y: 19.5 * s),
                               control: CGPoint(x: 6 * s, y: 19.9 * s))
                p.addLine(to: CGPoint(x: 15.6 * s, y: 12.9 * s))
                p.addQuadCurve(to: CGPoint(x: 15.6 * s, y: 11.1 * s),
                               control: CGPoint(x: 16.1 * s, y: 12 * s))
                p.addLine(to: CGPoint(x: 7.6 * s, y: 4.5 * s))
                p.addQuadCurve(to: CGPoint(x: 6 * s, y: 5.4 * s),
                               control: CGPoint(x: 6 * s, y: 4.1 * s))
                ctx.fill(Path(roundedRect: CGRect(x: 17 * s, y: 5 * s,
                                                  width: 2.6 * s, height: 14 * s),
                              cornerRadius: 1.3 * s), with: .foreground)
            } else {
                p.move(to: CGPoint(x: 18 * s, y: 5.4 * s))
                p.addLine(to: CGPoint(x: 18 * s, y: 18.6 * s))
                p.addQuadCurve(to: CGPoint(x: 16.4 * s, y: 19.5 * s),
                               control: CGPoint(x: 18 * s, y: 19.9 * s))
                p.addLine(to: CGPoint(x: 8.4 * s, y: 12.9 * s))
                p.addQuadCurve(to: CGPoint(x: 8.4 * s, y: 11.1 * s),
                               control: CGPoint(x: 7.9 * s, y: 12 * s))
                p.addLine(to: CGPoint(x: 16.4 * s, y: 4.5 * s))
                p.addQuadCurve(to: CGPoint(x: 18 * s, y: 5.4 * s),
                               control: CGPoint(x: 18 * s, y: 4.1 * s))
                ctx.fill(Path(roundedRect: CGRect(x: 4.4 * s, y: 5 * s,
                                                  width: 2.6 * s, height: 14 * s),
                              cornerRadius: 1.3 * s), with: .foreground)
            }
            p.closeSubpath()
            ctx.fill(p, with: .foreground)
        }
        .frame(width: size, height: size)
    }
}

/// 红心照网页 fav-heart 的 SVG 原样画：30x30、线宽 1.9、圆头圆角，
/// 没收藏镂空，收藏了用图标本身的颜色填满，不变红。
struct WebHeartIcon: View {
    let on: Bool
    var size: CGFloat = 30
    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 24
            var p = Path()
            p.move(to: CGPoint(x: 12 * s, y: 20.7 * s))
            p.addCurve(to: CGPoint(x: 3 * s, y: 9.9 * s),
                       control1: CGPoint(x: 6.4 * s, y: 16.9 * s),
                       control2: CGPoint(x: 3 * s, y: 13.6 * s))
            p.addCurve(to: CGPoint(x: 7.6 * s, y: 5 * s),
                       control1: CGPoint(x: 3 * s, y: 7.2 * s),
                       control2: CGPoint(x: 5 * s, y: 5 * s))
            p.addCurve(to: CGPoint(x: 12 * s, y: 7.4 * s),
                       control1: CGPoint(x: 9.3 * s, y: 5 * s),
                       control2: CGPoint(x: 10.9 * s, y: 5.9 * s))
            p.addCurve(to: CGPoint(x: 16.4 * s, y: 5 * s),
                       control1: CGPoint(x: 13.1 * s, y: 5.9 * s),
                       control2: CGPoint(x: 14.7 * s, y: 5 * s))
            p.addCurve(to: CGPoint(x: 21 * s, y: 9.9 * s),
                       control1: CGPoint(x: 19 * s, y: 5 * s),
                       control2: CGPoint(x: 21 * s, y: 7.2 * s))
            p.addCurve(to: CGPoint(x: 12 * s, y: 20.7 * s),
                       control1: CGPoint(x: 21 * s, y: 13.6 * s),
                       control2: CGPoint(x: 17.6 * s, y: 16.9 * s))
            p.closeSubpath()
            if on { ctx.fill(p, with: .foreground) }
            ctx.stroke(p, with: .foreground,
                       style: StrokeStyle(lineWidth: 1.9 * s,
                                          lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
    }
}

/// 播放列表图标照网页 SVG 原样画：26x26、线宽 2、圆头，
/// 左边三个实心小圆点。不要用系统 list.bullet，样式和网页不一样。
struct WebQueueIcon: View {
    var size: CGFloat = 26
    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 24
            var lines = Path()
            for y in [6.0, 12.0, 18.0] {
                lines.move(to: CGPoint(x: 9 * s, y: y * s))
                lines.addLine(to: CGPoint(x: 20 * s, y: y * s))
            }
            ctx.stroke(lines, with: .foreground,
                       style: StrokeStyle(lineWidth: 2 * s, lineCap: .round))
            for y in [6.0, 12.0, 18.0] {
                let r = CGRect(x: (4.5 - 1.1) * s, y: (y - 1.1) * s,
                               width: 2.2 * s, height: 2.2 * s)
                ctx.fill(Path(ellipseIn: r), with: .foreground)
            }
        }
        .frame(width: size, height: size)
    }
}

/// 按下缩到 .9，照网页 fav-heart:active；松手弹簧弹回，
/// 不用 easeOut 硬停，结尾慢慢落稳不闪
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.9),
                       value: configuration.isPressed)
    }
}

/// 播放控件接力按压：照 MelismaKit 切歌接力细节自己写。
/// 按下时图标往切歌方向送一截并缩小，松手弹簧弹回原位，
/// 像箭头把歌送出去又接回来；播放键方向 0，只缩弹。
struct RelayPressStyle: ButtonStyle {
    var direction: CGFloat = 0
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .offset(x: configuration.isPressed ? direction * 3.5 : 0)
            .animation(.spring(response: 0.3, dampingFraction: 0.85),
                       value: configuration.isPressed)
    }
}

/// 弹窗顶部圆角加大（播放列表页照用户截图要求 32）
struct SheetTopCornerRadius: ViewModifier {
    let radius: CGFloat
    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.presentationCornerRadius(radius)
        } else {
            content
        }
    }
}

/// 封面页点按带位置（全屏坐标）：双击判定要分近处/远处第二下。
/// iOS 17+ 用系统 SpatialTapGesture；老系统拿不到位置，
/// 传 nil，判定按近处算（双击收藏照常，远处区分不了）。
/// 播放列表三点更多按钮：系统原生玻璃钮 + 原生 UIMenu。
/// 菜单只在快照（当前歌/音质/定时）变了才重建，页面
/// 怎么重画都不碰已打开的菜单，文字不闪不重影不跳。
struct QueueMoreButton: UIViewRepresentable {
    let snapshot: String
    let makeMenu: () -> UIMenu

    final class Coordinator {
        var snapshot = ""
    }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        var config: UIButton.Configuration
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            config = .glass()
        } else {
            config = .plain()
            config.background.backgroundColor =
                .tertiarySystemFill
        }
#else
        config = .plain()
        config.background.backgroundColor = .tertiarySystemFill
#endif
        config.cornerStyle = .capsule
        config.image = UIImage(
            systemName: "ellipsis",
            withConfiguration: UIImage.SymbolConfiguration(
                pointSize: 17, weight: .semibold))
        config.contentInsets = .zero
        button.configuration = config
        button.tintColor = .label
        button.showsMenuAsPrimaryAction = true
        button.accessibilityLabel = "更多"
        context.coordinator.snapshot = snapshot
        button.menu = makeMenu()
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        // 快照没变就不重建菜单：打开期间文字全程不动
        guard context.coordinator.snapshot != snapshot
        else { return }
        context.coordinator.snapshot = snapshot
        button.menu = makeMenu()
    }

    func sizeThatFits(_ proposal: ProposedViewSize,
                      uiView: UIButton,
                      context: Context) -> CGSize? {
        CGSize(width: 48, height: 48)
    }
}

struct CoverTapModifier: ViewModifier {
    var action: (CGPoint?) -> Void
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.gesture(
                SpatialTapGesture(coordinateSpace: .global)
                    .onEnded { action($0.location) })
        } else {
            content.onTapGesture { action(nil) }
        }
    }
}

/// 横屏不钳整页：背景要往屏外多铺一截盖住下方空隙，
/// 钳住就把多铺的那截切掉、空隙还在。竖屏照旧钳住。
private struct ClipUnlessLandscape: ViewModifier {
    let landscape: Bool
    func body(content: Content) -> some View {
        if landscape {
            content
        } else {
            content.clipped()
        }
    }
}

/// 封面飞入回落的 120 帧驱动：Info.plist 的开关只是放开
/// 上限，系统按正在跑的动画自己定刷新率，整页虚化背景+
/// 歌词+控件一起淡的时候它只给 60 帧，看着顶多 60。
/// 飞的这半秒挂一个只要 120 帧的 CADisplayLink（照瀑布
/// 那套 preferredFrameRateRange），系统把刷新率抬到 120，
/// SwiftUI 弹簧跟着按 120 帧走；飞完立刻撤，不常驻耗电。
/// 回调本身不做事，位置还是弹簧算，不改动画样子和落点。
private final class MorphFrameRateDriver: NSObject {
    static let shared = MorphFrameRateDriver()
    private var link: CADisplayLink?
    private var stopWork: DispatchWorkItem?
    private var lastTimestamp: CFTimeInterval = 0

    func run(seconds: Double) {
        stopWork?.cancel()
        if link == nil {
            let link = CADisplayLink(
                target: self, selector: #selector(tick(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(
                minimum: 80, maximum: 120, preferred: 120)
            link.add(to: .main, forMode: .common)
            self.link = link
        }
        let work = DispatchWorkItem { [weak self] in self?.stop() }
        stopWork = work
        DispatchQueue.main.asyncAfter(
            deadline: .now() + max(seconds, 0.1), execute: work)
    }

    func stop() {
        stopWork?.cancel()
        stopWork = nil
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        lastTimestamp = link.timestamp
    }
}

/// 整页跟着 morphP 走的那几下（位移/缩放/淡入淡出、背景
/// 淡、横屏控件淡）单独做成 AnimatableModifier：以前
/// morphP 一变，播放页整棵视图树跟着重算，虚化背景、歌词
/// 列、控件全刷一遍，120 帧每帧只有 8 毫秒，算不完就
/// 掉回 60。现在只有这个 modifier 按帧插值，里面的内容
/// 原样不动，只动 transform 和透明度，GPU 直接合成。
/// 公式和以前一模一样，位置落点不变。
private struct MorphPageModifier: AnimatableModifier {
    enum Mode { case page, backdrop, landscapeContent }
    var mode: Mode
    var p: Double
    var dragDown: CGFloat
    var pageOpacity: Double
    var landscape: Bool
    var minimal: Bool
    var flyOpening: Bool
    var flyVisible: Bool
    var bottomSlide: Bool
    var screenHeight: CGFloat

    var animatableData: AnimatablePair<Double,
        AnimatablePair<CGFloat, Double>> {
        get { AnimatablePair(p, AnimatablePair(dragDown, pageOpacity)) }
        set {
            p = newValue.first
            dragDown = newValue.second.first
            pageOpacity = newValue.second.second
        }
    }

    private func clamp(_ v: Double) -> Double { min(max(v, 0), 1) }
    private func smoothstep(_ v: Double) -> Double {
        let t = clamp(v)
        return t * t * (3 - 2 * t)
    }

    func body(content: Content) -> some View {
        let opacity: Double
        var scaleX: CGFloat = 1
        var scaleY: CGFloat = 1
        var offsetY: CGFloat = 0
        switch mode {
        case .page:
            if flyVisible, !bottomSlide {
                // 照 Apple 控件形变逐帧学：控件组不是整块
                // 一起淡没，是先被压向底部胶囊形状（横向
                // 压得比纵向多、锚点在底边），透明度晚
                // 一截才跟上，打开时反过来从胶囊里长出来；
                // 封面克隆层和背景不吃这套，各走各的。
                opacity = landscape ? 1
                    : (minimal || flyOpening)
                        ? 1 - smoothstep((p - 0.15) / 0.85)
                        : 1 - smoothstep((p - 0.5) / 0.5)
                if !landscape {
                    let t = CGFloat(smoothstep(p))
                    scaleX = 1 - 0.06 * t
                    scaleY = 1 - 0.035 * t
                    if minimal || flyOpening {
                        offsetY = 36 * t
                    } else {
                        offsetY = CGFloat(p) * max(screenHeight, 1) * 0.58
                    }
                }
            } else {
                opacity = pageOpacity
                offsetY = dragDown
            }
        case .backdrop:
            if flyVisible, !bottomSlide {
                // 背景钉死铺满不动、只变透明（横竖经典
                // 极简一样）：打开淡入、回落/下滑从一
                // 开始慢慢透明，边角不进屏幕，没有框、
                // 没有割裂线，随缩放无声消失。
                opacity = 1 - smoothstep(p)
            } else {
                opacity = pageOpacity
                    * max(0, 1 - Double(dragDown) / 200 * 0.95)
            }
        case .landscapeContent:
            opacity = (landscape && flyVisible && !bottomSlide)
                ? 1 - smoothstep((p - 0.30) / 0.45) : 1
        }
        return content
            .scaleEffect(x: scaleX, y: scaleY, anchor: .bottom)
            .offset(y: offsetY)
            .opacity(opacity)
    }
}

/// 极简克隆封面的渐隐 mask 随进度收掉（照网页 --morph-p）：
/// p=0 和真清晰封面一模一样，p=1 收成完整小图，落到迷你
/// 图上不跳。经典不带 mask：以前经典也挂一层纯黑 mask，
/// 等于每帧多一遍全图离屏合成，拖帧；不挂样子一模一样。
private struct FlyingCoverMaskModifier: ViewModifier {
    var minimal: Bool
    var landscape: Bool
    var p: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if minimal, landscape {
            content.mask {
                LinearGradient(
                    stops: ([(1, 0.44), (0.92, 0.56), (0.76, 0.67),
                            (0.55, 0.77), (0.34, 0.86), (0.16, 0.93),
                            (0.05, 0.97), (0, 1)] as [(Double, CGFloat)]).map {
                        .init(color: .black.opacity($0.0),
                              location: 1 - (1 - $0.1) * (1 - p))
                    },
                    startPoint: .leading, endPoint: .trailing)
            }
        } else if minimal {
            content.mask {
                LinearGradient(
                    stops: ([(0, 0), (0.05, 0.05), (0.16, 0.11),
                            (0.36, 0.17), (0.62, 0.23), (0.85, 0.28),
                            (1, 0.33)] as [(Double, CGFloat)]).map {
                        .init(color: .black.opacity($0.0),
                              location: $0.1 * (1 - p))
                    } + ([(1, 0.50), (0.86, 0.64), (0.62, 0.75),
                         (0.38, 0.84), (0.18, 0.92), (0.06, 0.97),
                         (0, 1)] as [(Double, CGFloat)]).map {
                        .init(color: .black.opacity($0.0),
                              location: 1 - (1 - $0.1) * (1 - p))
                    },
                    startPoint: .top, endPoint: .bottom)
            }
        } else {
            content
        }
    }
}

/// 飞的封面单独 AnimatableModifier：位置/缩放/圆角/mask
/// 只在这里按帧插值，封面图本身不重建、不重解码。以前
/// morphP 一变整页跟着重算，封面层也陪着刷，帧率上不去。
/// 起落点、圆角、缩放和以前同一套数，一像素不动。
private struct FlyingCoverModifier: AnimatableModifier {
    var p: Double
    var big: CGRect
    var mini: CGRect
    var minimal: Bool
    var landscape: Bool
    var showLyrics: Bool
    var screenWidth: CGFloat
    var screenHeight: CGFloat
    /// 动态模糊开关量：下滑跟手时 0（不模糊），
    /// 松手飞回/收回时动画到 1（动态模糊慢慢进来）
    var blurScale: Double = 1

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(p, blurScale) }
        set { p = newValue.first; blurScale = newValue.second }
    }

    func body(content: Content) -> some View {
        let pp = CGFloat(min(max(p, 0), 1))
        let x = big.minX + (mini.minX - big.minX) * pp
        let y = big.minY + (mini.minY - big.minY) * pp
        let w = big.width + (mini.width - big.width) * pp
        // 大图小图都是正方形，只用一个缩放比例，封面不变形
        let sx = w / max(big.width, 1)
        let bigRadius: CGFloat = minimal ? 0 : 20
        // 迷你封面真圆角：CoverImage 默认 size*0.16
        let miniRadius = mini.width * 0.16
        let radius = (bigRadius + (miniRadius - bigRadius) * pp)
            / max(sx, 0.01)
        // 动态模糊：飞得最快时最糊，起落两头清晰，
        // 打开回落都一样。模糊放到缩放之后按屏幕像素算：
        // 以前在大图上先模糊再缩，半径除以缩放涨到 70，
        // 每帧对整张大图做高斯滤镜最卡；缩放后图小了，
        // 同样 13 屏幕像素的糊度，滤镜面积小很多
        let blur = CGFloat(sin(Double(pp) * .pi) * 13
                           * min(max(blurScale, 0), 1))
        return content
            .frame(width: big.width, height: big.height)
            .clipShape(RoundedRectangle(cornerRadius: radius,
                                        style: .continuous))
            .modifier(FlyingCoverMaskModifier(
                minimal: minimal, landscape: landscape, p: pp))
            // 不带阴影：真封面、控件封面都没阴影，克隆层带了
            // 落稳换手就会闪一下
            .scaleEffect(sx, anchor: .topLeading)
            .blur(radius: blur)
            .offset(x: x, y: y)
            // 极简歌词页下滑：克隆封面边缩边淡入（照网页）
            .opacity(showLyrics && minimal
                     ? min(max(p * 2.4, 0), 1) : 1)
            .frame(width: max(screenWidth, 1),
                   height: max(screenHeight, 1),
                   alignment: .topLeading)
    }
}

/// 长按切样式时两边露出的整页预览卡：照效果图，是一整张
/// 播放页的样子（不是一张封面小图），在中间卡后面被遮挡，
/// 只露外侧一截。内容跟当前歌/当前句实时走；单独一个视图
/// 观察时钟，逐句刷新不拖整页重算。预览只摆样子不接手势。
struct StylePreviewCard: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    @Environment(\.colorScheme) private var scheme
    /// 卡片代表的样式名（竖屏极简/经典，横屏跟随/空间/蒙太奇）
    let name: String
    /// 横屏「跟随」实际跟的是竖屏样式
    let followStyle: String
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat
    /// 离中间越远压得越暗，前后遮挡的景深靠它和缩放
    let dim: Double

    private var effective: String {
        name == "跟随" ? followStyle : name
    }
    private var landscape: Bool { width > height }
    private var lyricIndex: Int? {
        player.lyrics.lastIndex { $0.time <= clock.time }
    }
    private func lyric(offset: Int) -> String {
        guard let i = lyricIndex,
              player.lyrics.indices.contains(i + offset) else {
            return offset == 0 ? (player.current?.title ?? "") : ""
        }
        return player.lyrics[i + offset].text
    }
    private var playIcon: String {
        player.isPlaying ? "pause.fill" : "play.fill"
    }
    /// 蒙太奇底色只读缓存色，不在预览里做取色文件活
    private var montageEntry: MontageColorCache.Entry {
        player.current.flatMap {
            MontageColorCache.cached(cover: $0.cover)
        } ?? MontageColorCache.lastEntry ?? MontageColorCache.fallback
    }

    @ViewBuilder
    private func cover(size: CGFloat, radius: CGFloat) -> some View {
        if let song = player.current {
            SongCoverImage(song: song, size: size,
                           cornerRadius: radius, onDark: true)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: radius,
                                            style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .frame(width: size, height: size)
        }
    }

    @ViewBuilder
    private func titleBlock(size: CGFloat, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(player.current?.title ?? "")
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(color)
                .lineLimit(1)
            Text(player.current?.artist ?? "")
                .font(.system(size: size * 0.78))
                .foregroundStyle(color.opacity(0.6))
                .lineLimit(1)
        }
    }

    /// 预览底照真播放页：封面小图虚化 + 同一条压暗渐变。
    /// 以前预览是纯黑/灰底，和真页蓝虚化底差一大截，
    /// 长按交接、滑动换卡时整卡颜色跳一下就是闪。
    @ViewBuilder
    private func blurredBackdrop(minimal: Bool) -> some View {
        ZStack {
            minimal ? Color(red: 0.08, green: 0.09, blue: 0.11)
                : Color(red: 0.17, green: 0.18, blue: 0.21)
            if let song = player.current, !song.cover.isEmpty {
                SongCoverImage(song: song, size: 240,
                               cornerRadius: 0, onDark: true,
                               maxPixelCap: 320, minPixel: 240)
                    .blur(radius: minimal ? 26 : 18)
                    .drawingGroup()
                    .scaleEffect(max(width, height) * 1.15 / 240)
                    .frame(width: width, height: height)
                    .clipped()
                    .opacity(minimal ? 0.75 : 0.6)
            }
            LinearGradient(stops: minimal
                ? [.init(color: .black.opacity(0.04), location: 0),
                   .init(color: .black.opacity(0.10), location: 0.22),
                   .init(color: .black.opacity(0.20), location: 0.45),
                   .init(color: .black.opacity(0.34), location: 0.68),
                   .init(color: .black.opacity(0.50), location: 0.86),
                   .init(color: .black.opacity(0.62), location: 1)]
                : [.init(color: .black.opacity(0.12), location: 0),
                   .init(color: .black.opacity(0.28), location: 0.5),
                   .init(color: .black.opacity(0.58), location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .frame(width: width, height: height)
        .clipped()
    }

    @ViewBuilder
    private var content: some View {
        switch effective {
        case "空间":
            // 纯色底中间一句当前歌词，照空间本体
            ZStack {
                (scheme == .dark
                    ? Color(red: 0.11, green: 0.11, blue: 0.12)
                    : Color(red: 0.96, green: 0.96, blue: 0.97))
                Text(lyric(offset: 0))
                    .font(.system(size: height * 0.17,
                                  weight: .black))
                    .foregroundStyle(scheme == .dark
                        ? Color(red: 0.96, green: 0.96, blue: 0.97)
                        : Color(red: 0.11, green: 0.11, blue: 0.12))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .frame(maxWidth: width * 0.88)
            }
        case "蒙太奇":
            // 专辑取色底 + 大字歌词，照蒙太奇本体
            ZStack(alignment: .bottomLeading) {
                montageEntry.color
                Text(lyric(offset: 0))
                    .font(.system(size: height * 0.18,
                                  weight: .black))
                    .foregroundStyle(montageEntry.darkText
                                     ? Color.black : Color.white)
                    .lineLimit(3)
                    .frame(maxWidth: width * 0.88, alignment: .leading)
                    .offset(x: width * 0.06, y: -height * 0.28)
                Text("\(player.current?.title ?? "") — \(player.current?.artist ?? "")")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle((montageEntry.darkText
                                      ? Color.black : Color.white)
                                     .opacity(0.75))
                    .lineLimit(1)
                    .padding(.leading, width * 0.045)
                    .padding(.bottom, height * 0.07)
            }
        case "极简" where landscape:
            // 封面贴左方形往右渐隐，右边歌词/歌名/进度。
            // 底和封面渐隐照真极简横屏：虚化封面打底，
            // 清晰封面用同一条 mask 往右融进背景，不再
            // 一整块黑压在右边（交接时右边突然变蓝就是闪）
            ZStack(alignment: .bottomTrailing) {
                blurredBackdrop(minimal: true)
                HStack(spacing: 0) {
                    cover(size: height, radius: 0)
                        .mask {
                            LinearGradient(
                                stops: [
                                    .init(color: .black, location: 0.44),
                                    .init(color: .black.opacity(0.92),
                                          location: 0.56),
                                    .init(color: .black.opacity(0.76),
                                          location: 0.67),
                                    .init(color: .black.opacity(0.55),
                                          location: 0.77),
                                    .init(color: .black.opacity(0.34),
                                          location: 0.86),
                                    .init(color: .black.opacity(0.16),
                                          location: 0.93),
                                    .init(color: .black.opacity(0.05),
                                          location: 0.97),
                                    .init(color: .clear, location: 1),
                                ],
                                startPoint: .leading,
                                endPoint: .trailing)
                        }
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: 14) {
                    Spacer()
                    Text(lyric(offset: -1))
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.4))
                        .lineLimit(1)
                    Text(lyric(offset: 0))
                        .font(.system(size: 36, weight: .heavy))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(lyric(offset: 1))
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                    titleBlock(size: 20, color: .white)
                        .padding(.top, 8)
                    Capsule()
                        .fill(Color.white.opacity(0.35))
                        .frame(width: width * 0.40, height: 4)
                        .padding(.top, 10)
                    Spacer().frame(height: height * 0.08)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, width * 0.47)
                .padding(.trailing, width * 0.045)
                Image(systemName: playIcon)
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.trailing, width * 0.045)
                    .padding(.bottom, height * 0.10)
            }
        case "极简":
            // 清晰封面铺满宽贴上、往下融进暗底，歌词在下
            ZStack(alignment: .bottomTrailing) {
                blurredBackdrop(minimal: true)
                VStack(spacing: 0) {
                    cover(size: width, radius: 0)
                    Spacer(minLength: 0)
                }
                LinearGradient(
                    stops: [.init(color: .clear, location: 0.30),
                            .init(color: .black.opacity(0.45),
                                  location: 0.55),
                            .init(color: .black.opacity(0.94),
                                  location: 0.82)],
                    startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 12) {
                    Spacer()
                    Text(lyric(offset: 0))
                        .font(.system(size: 27, weight: .heavy))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(lyric(offset: 1))
                        .font(.system(size: 27, weight: .heavy))
                        .foregroundStyle(.white.opacity(0.48))
                        .lineLimit(2)
                    Spacer().frame(height: height * 0.13)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 26)
                Image(systemName: playIcon)
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.trailing, 30)
                    .padding(.bottom, height * 0.075)
            }
        case "经典" where landscape:
            // 封面在左、歌词在右，照经典横屏
            ZStack {
                blurredBackdrop(minimal: false)
                HStack(spacing: width * 0.045) {
                    cover(size: height * 0.82, radius: 18)
                    VStack(alignment: .leading, spacing: 13) {
                        Text(lyric(offset: -1))
                            .font(.system(size: 25, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.4))
                            .lineLimit(1)
                        Text(lyric(offset: 0))
                            .font(.system(size: 35, weight: .heavy))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        Text(lyric(offset: 1))
                            .font(.system(size: 25, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                        HStack(alignment: .center, spacing: 26) {
                            titleBlock(size: 20, color: .white)
                            Spacer(minLength: 0)
                            Image(systemName: "heart.fill")
                                .font(.system(size: 26))
                                .foregroundStyle(.white)
                            Image(systemName: playIcon)
                                .font(.system(size: 34, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.top, 10)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, width * 0.045)
                .frame(maxWidth: .infinity,
                       maxHeight: .infinity)
            }
        default:
            // 经典竖屏：封面居中、歌名歌手、控件一排
            ZStack {
                blurredBackdrop(minimal: false)
                VStack(spacing: 0) {
                    Spacer().frame(height: height * 0.14)
                    cover(size: min(width * 0.68, height * 0.40),
                          radius: 20)
                    titleBlock(size: 21, color: .white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, width * 0.09)
                        .padding(.top, height * 0.045)
                    Capsule()
                        .fill(Color.white.opacity(0.35))
                        .frame(height: 4)
                        .padding(.horizontal, width * 0.09)
                        .padding(.top, height * 0.035)
                    HStack(spacing: width * 0.14) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 30))
                        Image(systemName: playIcon)
                            .font(.system(size: 44, weight: .semibold))
                        Image(systemName: "forward.fill")
                            .font(.system(size: 30))
                    }
                    .foregroundStyle(.white)
                    .padding(.top, height * 0.04)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    var body: some View {
        ZStack {
            content
                .frame(width: width, height: height)
                .clipped()
            Color.black.opacity(dim)
            RoundedRectangle(cornerRadius: cornerRadius,
                             style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 1.5)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius,
                                    style: .continuous))
        .allowsHitTesting(false)
    }
}

struct PlayerView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    /// 关闭动画放完才回调把播放页撤掉（不用系统 dismiss 动画）
    var onDismiss: () -> Void = {}
    /// 一开始退出就回调：覆盖层放行触摸，底下歌单
    /// 在封面飞回的同时就能上下滑
    var onCloseStart: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showLyrics = false
    // 长按切样式：整页缩小露出两边，左右滑直接换
    // 极简/经典（不用应用按钮），点一下回全屏
    @State private var stylePicking = false
    @State private var styleDragX: CGFloat = 0
    // 切样式进出只用一个连续进度驱动：0 全屏、1 卡片态。
    // 缩放/上移/圆角/背景/主题名/侧卡全从它算，同一条
    // 弹簧走完，不再真页淡出+预览卡淡入两层叠影。
    // 横屏真页有钉回偏移、跟着缩放错位，所以横屏中间卡
    // 用预览卡（底和排版已对齐真页），长按第一帧同位置
    // 同大小接手、退出长回全屏才换回真页，全程不交叉淡。
    @State private var stylePickProgress: CGFloat = 0
    // 模糊背景层单独开关：进入先一帧铺满（被全屏页盖着
    // 看不见），缩小才露出来；退出等卡长回全屏才撤。
    // 以前背景跟着淡入淡出，过渡中途消失、漏底下页面。
    @State private var styleBackdropShown = false
    // 竖屏长按前停在歌词页也只预览封面页：进入时收起
    // 歌词页，退出长回全屏途中再恢复，播放状态不动。
    @State private var styleSavedLyrics = false
    @State private var styleExiting = false
    @State private var styleEnterSeq = 0
    @State private var showQueue = false
    @State private var queueArtist: ArtistInfo? = nil
    @State private var queueAlbum: AlbumInfo? = nil
    @State private var vinylAlbum: AlbumInfo? = nil
    @State private var showVinylShelf = false
    @State private var queueFavSong: Song? = nil
    @State private var dragDown: CGFloat = 0
    @State private var coverDragX: CGFloat = 0
    // 左右滑切歌时提前备好目标封面：拖动途中就把大图
    // 解好，切过去新封面进来不用现解码、不会卡一下
    @State private var coverPrewarmSongs: [Song] = []
    @State private var coverSwitchSeq = 0
    // 背景虚化双层交叉淡入：切歌时旧背景留着打底，
    // 新背景慢慢盖上，不闪黑屏、不瞬间换
    @State private var backdropSong: Song? = nil
    @State private var backdropOldSong: Song? = nil
    @State private var backdropFade: Double = 1
    @State private var backdropTask: Task<Void, Never>? = nil
    @State private var immersive = false
    @State private var immersiveTask: Task<Void, Never>? = nil
    @State private var landscapeNow = false
    @State private var screenHeight: CGFloat = 0
    @State private var screenWidth: CGFloat = 0
    @State private var safeTop: CGFloat = 0
    @State private var safeBottom: CGFloat = 0
    @State private var safeLeft: CGFloat = 0
    @State private var safeRight: CGFloat = 0
    // 横屏真封面量到的位置：落稳后量一次，收回/下滑时
    // 按真位置落，不只靠算式（安全区/排版一有出入，
    // 算的落点就和真封面差一截）。转屏作废重测。
    @State private var measuredLandscapeCoverFrame: CGRect? = nil
    @State private var measuredCoverScreenSize: CGSize = .zero
    @State private var closing = false
    // 歌词页顶部下滑关闭：整页照蒙太奇滑走，不飞封面回落
    @State private var lyricTopClose = false
    // 双击封面收藏照网页：单击先等 260ms 双击窗口，
    // 近处第二下收藏/取消不切歌词，远处第二下立刻切歌词，
    // 没等到第二下等满才切歌词页。
    @State private var coverTapTask: Task<Void, Never>? = nil
    @State private var coverTapPoint: CGPoint? = nil
    @State private var coverTapSongKey: String? = nil
    @State private var favPopOn: Bool? = nil
    @State private var favPopScale: CGFloat = 0.35
    @State private var favPopOpacity: Double = 0
    @State private var favPopTask: Task<Void, Never>? = nil
    // 打开/关闭封面飞入回落照网页版 coverMorph 一套参数：
    // 进度 p 一套画法，p=0 播放页大图、p=1 迷你小图，克隆层
    // 按 p 在两个真位置之间插值（左/上/宽/高/圆角/阴影/渐隐
    // mask 全随 p），整页同时跟着 p 走。打开先把第一帧摆在
    // 迷你小图上（paintCoverMorph(1)），再用苹果官方弹簧
    // （照 iOS 打开/退出应用，见 morphAnimation）飞回大图，
    // 打开那一拍不闪大图。落稳那一帧
    // 撤克隆层、真图露出来，位置严丝合缝，不闪不跳。
    // 以前用 .position(center) 在 overlay 里定位，坐标系不是
    // 整屏左上原点，封面飞到左下角；而且第一帧还没摆稳就
    // 开动画，打开闪一下。现在克隆层钉整屏左上、offset 定位。
    @State private var pageOpacity: Double = 0
    @State private var flyVisible = false
    @State private var morphP: Double = 0
    @State private var flySeq = 0
    @State private var flyClosing = false
    // 经典打开中：整页钉在最终位置只淡入，不跟着 p 位移/缩放，
    // 不然封面落稳了控件还在下面一截、最后再跳上来。
    // 关闭/下滑跟手时关掉，整页照旧跟着走。极简本来就不位移。
    @State private var flyOpening = false
    @State private var flyCloseDur: Double = 0.34
    @State private var flySettling = false
    /// 手指正下滑跟手：这时封面不模糊，松手才动态模糊
    @State private var flyDragging = false
    // 飞的起落点照网页 beginCoverMorph 量一次冻住，整段飞
    // 不再重读：以前每帧重读迷你位置，全屏呈现后底下迷你栏
    // 被系统盖住做动画，量到的框一边飞一边漂、宽高还不等，
    // 封面就变形、落错位，整页盖在主页上看着重叠。转屏作废。
    @State private var frozenMiniFrame: CGRect? = nil
    @State private var frozenBigFrame: CGRect? = nil
    @State private var frozenLandscape: Bool? = nil
    // 第一帧已在 init 里一步定位好（克隆封面正好缩在控件
    // 位置、真封面藏起），onAppear 只开飞，不再调位置。
    @State private var openPrepared = false
    init(onDismiss: @escaping () -> Void = {},
         onCloseStart: @escaping () -> Void = {}) {
        self.onDismiss = onDismiss
        self.onCloseStart = onCloseStart
        let shared = AppState.shared
        // 打开前量窗口尺寸/安全区并冻住排版：呈现后第一帧
        // geo 尺寸/安全区会变一截，照它排版控件就位移一下。
        // key window 拿不到时用最大的可见窗口，不让安全区变 0
        // 再在 onAppear 补写（补写那一帧控件直接跳）。
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .filter { !$0.isHidden }
        let window = windows.first { $0.isKeyWindow }
            ?? windows.max {
                $0.bounds.width * $0.bounds.height
                    < $1.bounds.width * $1.bounds.height
            }
        let windowBounds = window?.bounds ?? UIScreen.main.bounds
        let safe = window?.safeAreaInsets ?? .zero
        let landscape = windowBounds.width > windowBounds.height
        // 横屏第一帧整页抬高、下方露背后：呈现那一帧窗口
        // 尺寸可能比真屏矮一截，照它排版整页就短一截，
        // 呈现落稳尺寸变回真屏，整页突然下移。横屏排版
        // 尺寸直接按真屏长短边定死，第一帧就是最终位置。
        // 竖屏原样用窗口尺寸，不动。
        let bounds = landscape
            ? CGRect(x: 0, y: 0,
                     width: max(UIScreen.main.bounds.width,
                                UIScreen.main.bounds.height),
                     height: min(UIScreen.main.bounds.width,
                                 UIScreen.main.bounds.height))
            : windowBounds
        let minimalStyle = shared.playerStyle == "极简"
        let hasCoverNow = !(shared.player.current?.cover
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty ?? true)
        let special = !hasCoverNow || (landscape
            && (shared.landStyle == "空间" || shared.landStyle == "蒙太奇"))
        let reduce = UIAccessibility.isReduceMotionEnabled
        let fly = !special && !reduce
        _backdropSong = State(initialValue: shared.player.current)
        _landscapeNow = State(initialValue: landscape)
        _screenHeight = State(initialValue: bounds.height)
        _screenWidth = State(initialValue: bounds.width)
        _safeTop = State(initialValue: safe.top)
        _safeBottom = State(initialValue: safe.bottom)
        _safeLeft = State(initialValue: safe.left)
        _safeRight = State(initialValue: safe.right)
        _pageOpacity = State(initialValue:
            reduce ? 1 : (special && minimalStyle ? 0 : 1))
        _flyVisible = State(initialValue: fly)
        _flyOpening = State(initialValue: fly && !minimalStyle)
        _morphP = State(initialValue: fly ? 1 : 0)
        _dragDown = State(initialValue:
            reduce ? 0 : (special ? (minimalStyle ? 28 : bounds.height) : 0))
        _frozenMiniFrame = State(initialValue: fly
            ? Self.miniFrame(shared.miniCoverFrame,
                             width: bounds.width, height: bounds.height)
            : nil)
        _frozenBigFrame = State(initialValue: fly
            ? Self.coverFrame(width: bounds.width, height: bounds.height,
                              safe: safe, landscape: landscape,
                              minimal: minimalStyle, immersive: false)
            : nil)
        _frozenLandscape = State(initialValue: fly ? landscape : nil)
        _openPrepared = State(initialValue: true)
    }
    private func captureFlyFrames() {
        frozenMiniFrame = liveMiniCoverFrame
        frozenBigFrame = livePlayerCoverFrame
        frozenLandscape = landscapeNow
    }
    private func captureFlyFramesIfNeeded() {
        if frozenMiniFrame == nil || frozenBigFrame == nil
            || frozenLandscape != landscapeNow {
            captureFlyFrames()
        } else if !flyVisible {
            // 迷你位冻住不动；大图位开飞前按当前样子重冻
            // （沉浸时封面小一号，拿打开时的大图位会跳）
            frozenBigFrame = livePlayerCoverFrame
            frozenLandscape = landscapeNow
        }
    }
    /// 有封面才需要封面飞入回落。没封面、横屏「空间」/
    /// 「蒙太奇」、经典歌词页（没有大封面可飞，照网页）
    /// 整页从底部滑入滑出，不走封面飞。
    private var hasCover: Bool {
        !(player.current?.cover
            .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }
    private var landscapeSpecial: Bool {
        landscapeNow && (state.landStyle == "空间" || state.landStyle == "蒙太奇")
    }
    private var bottomSlide: Bool {
        landscapeSpecial || !hasCover || (showLyrics && !minimal)
            || lyricTopClose
    }
    private var coverHiddenForFly: Bool { flyVisible && !bottomSlide }
    /// 整页/背景/横屏控件跟着 morphP 走的位移缩放淡入淡出
    /// 全在 MorphPageModifier 里按帧插值（背景钉死不动
    /// 只变透明，横屏控件晚淡，竖屏经典下移缩小后半程
    /// 淡，极简只交叉淡），这里只把当前状态递过去，
    /// 不再让 morphP 一变整页重算拖掉帧率。
    private func morphModifier(
        _ mode: MorphPageModifier.Mode) -> MorphPageModifier {
        MorphPageModifier(mode: mode, p: morphP, dragDown: dragDown,
                          pageOpacity: pageOpacity,
                          landscape: landscapeNow, minimal: minimal,
                          flyOpening: flyOpening,
                          flyVisible: flyVisible,
                          bottomSlide: bottomSlide,
                          screenHeight: screenHeight)
    }
    /// 下滑跟手时封面要走的纵向距离（照网页 travel）：
    /// 极简按封面顶边到迷你顶边的实际距离（至少 240），
    /// 手指走多少封面走多少；经典按屏高 0.58。
    private var morphTravel: CGFloat {
        if minimal {
            return max(240, miniCoverFrame.minY - playerCoverFrame.minY)
        }
        return max(screenHeight, 1) * 0.58
    }
    private func morphClamp(_ v: Double) -> Double { min(max(v, 0), 1) }
    /// 飞的时候用冻住的起落点，不重读（见 frozenMiniFrame）
    private var playerCoverFrame: CGRect {
        if flyVisible, let f = frozenBigFrame,
           frozenLandscape == landscapeNow {
            return f
        }
        return livePlayerCoverFrame
    }
    private var miniCoverFrame: CGRect {
        if flyVisible, let f = frozenMiniFrame,
           frozenLandscape == landscapeNow {
            return f
        }
        return liveMiniCoverFrame
    }

    /// 播放页封面位（飞入终点/回落起点），按真布局算死，
    /// 和真封面一像素不差，落稳换手才不跳。打开前 init
    /// 就用这套数一步定位，第一帧不再闪调。
    private static func coverFrame(width: CGFloat, height: CGFloat,
                                   safe: UIEdgeInsets, landscape: Bool,
                                   minimal: Bool,
                                   immersive: Bool) -> CGRect {
        let w = max(width, 1), h = max(height, 1)
        if landscape {
            if minimal {
                return CGRect(x: 0, y: 0, width: h, height: h)
            }
            // 经典横屏左右留边照网页 max(56, 22 + 真安全区)，
            // 和 classicLandscapePlayer 同一套数：整页全屏后
            // geo 安全区是 0，照它算左右各少留一截，封面列和
            // 歌词列往灵动岛/圆角里偏，落点也跟着偏。
            // 封面中心在左列正中、上下正中（行高 h-58-顶安全区、
            // 顶 6+顶安全区、封面下移 23-顶安全区/2，中心 h/2）
            let insetL = max(56, 22 + safe.left)
            let insetR = max(56, 22 + safe.right)
            let leftW = max((w - insetL - insetR - 22) * 0.46, 0)
            let side = min(300, w * 0.44, max(h - 132, 120))
            return CGRect(x: insetL + leftW / 2 - side / 2,
                          y: h / 2 - side / 2,
                          width: side, height: side)
        }
        if minimal {
            // 极简清晰封面 offset 的是 geo 安全区（整页全屏时
            // 是 0）+ clamp(26, 屏高6.5%, 60)，不加窗口安全区
            let top = min(max(h * 0.065, 26), 60)
            return CGRect(x: 0, y: top, width: w, height: w)
        }
        let baseSide = min(272, w * 0.72)
        let immSide = min(228, w * 0.60)
        let side = immersive ? immSide : baseSide
        // 真布局里 geo 安全区是 0（整页 ignoresSafeArea），
        // 封面区高在布局代码里是 h-216，中心 (区高-64)/2，
        // 区顶在 safeTop+54。以前这里又减了一遍窗口安全区
        // （safeTop+safeBottom），克隆封面落点比真封面高
        // 约 46，落稳换手就跳一截，打开回落都错。照网页
        // 量真位置的口径：和布局代码用同一套数，不重复减。
        // 封面区真高 = 屏高 - 安全区 - 顶距10 - 顶行44
        // - 控件组134 - 底距48，和下面布局同一套数；
        // 以前少减 20+安全区，封面中心低约 33，缩放落点不准
        let areaH = max(h - safe.top - 236, 1)
        let centerY = immersive ? 14 + immSide / 2 : (areaH - 64) / 2
        return CGRect(x: w / 2 - side / 2,
                      y: safe.top + 10 + 44 + centerY - side / 2,
                      width: side, height: side)
    }
    private var livePlayerCoverFrame: CGRect {
        // 横屏量到真封面位就按真位置落（同屏尺寸才算数，
        // 转屏/换尺寸后的旧量值不用）
        if landscapeNow, let m = measuredLandscapeCoverFrame,
           abs(measuredCoverScreenSize.width - screenWidth) < 1,
           abs(measuredCoverScreenSize.height - screenHeight) < 1 {
            return m
        }
        // 安全区用排版实际读的那套（geo 与窗口取大，存
        // 在 safeTop/Bottom/Left/Right），和横屏布局同一套数；
        // 只读窗口的话 geo 安全区更大时落点偏一截。
        let stored = UIEdgeInsets(top: safeTop, left: safeLeft,
                                  bottom: safeBottom, right: safeRight)
        let win = windowSafeInsets
        let safe = UIEdgeInsets(
            top: max(stored.top, win.top),
            left: max(stored.left, win.left),
            bottom: max(stored.bottom, win.bottom),
            right: max(stored.right, win.right))
        return Self.coverFrame(width: screenWidth, height: screenHeight,
                               safe: safe, landscape: landscapeNow,
                               minimal: minimal, immersive: immersive)
    }
    /// 量横屏真封面位：只在落稳（没在飞、没拖、没关页）
    /// 时收，飞的半路整页位移/缩放会把量到的框带偏；
    /// 尺寸和真封面边长对不上、或出屏的也不收。
    private func acceptMeasuredCoverFrame(_ f: CGRect,
                                          expected: CGFloat,
                                          screenW: CGFloat,
                                          screenH: CGFloat) {
        guard landscapeNow, !flyVisible, !closing,
              measuredLandscapeCoverFrame != f,
              morphP == 0, coverDragX == 0, dragDown == 0,
              abs(f.width - expected) < 2,
              abs(f.height - expected) < 2,
              f.minX >= -2, f.minY >= -2,
              f.maxX <= screenW + 2, f.maxY <= screenH + 2
        else { return }
        measuredLandscapeCoverFrame = f
        measuredCoverScreenSize = CGSize(width: screenW, height: screenH)
    }
    /// 挂在横屏真封面后面量位置；飞落稳那一帧 frame 可能
    /// 没变、不会再报，所以 flyVisible 变 false 时补量一次。
    /// 量到的框不带封面自己的 offset（offset 只动画面、
    /// 不动排版框），经典横屏封面下移了 23-安全区/2，
    /// 量到的就比真封面高这一截：下滑松手克隆封面回弹到
    /// 偏高位停住，撤克隆换真封面时再向下跳一截，就是
    /// 回弹多出的那段“向上跳”。把下移量补回量到的框，
    /// 克隆落点和真封面严丝合缝。极简只横移、不补。
    private func coverFrameReporter(expected: CGFloat,
                                    screenW: CGFloat,
                                    screenH: CGFloat,
                                    yOffset: CGFloat = 0) -> some View {
        GeometryReader { g in
            Color.clear
                .onAppear {
                    acceptMeasuredCoverFrame(
                        g.frame(in: .global)
                            .offsetBy(dx: 0, dy: yOffset),
                        expected: expected,
                        screenW: screenW,
                        screenH: screenH)
                }
                .onChange(of: g.frame(in: .global)) {
                    acceptMeasuredCoverFrame(
                        $0.offsetBy(dx: 0, dy: yOffset),
                        expected: expected,
                        screenW: screenW,
                        screenH: screenH)
                }
                .onChange(of: flyVisible) { flying in
                    if !flying {
                        acceptMeasuredCoverFrame(
                            g.frame(in: .global)
                                .offsetBy(dx: 0, dy: yOffset),
                            expected: expected,
                            screenW: screenW,
                            screenH: screenH)
                    }
                }
        }
    }
    /// 迷你封面位：量到的真位置（全局坐标，整屏左上原点）；
    /// 没量到才按胶囊位置估。迷你封面本身是正方形，量到的框
    /// 宽高不等就是系统动画挤的，强制收成正方形（中心不动），
    /// 不然飞的封面横竖缩放不一样、直接变形。
    private static func miniFrame(_ f: CGRect, width: CGFloat,
                                  height: CGFloat) -> CGRect {
        if f.width > 0, f.height > 0, f.minX >= -1, f.minY > 0,
           height <= 0 || f.maxY <= height + 1,
           width <= 0 || f.maxX <= width + 1 {
            let side = min(max(f.width, f.height), 48)
            if side >= 16 {
                return CGRect(x: f.midX - side / 2,
                              y: f.midY - side / 2,
                              width: side, height: side)
            }
        }
        return CGRect(x: 28, y: max(height - 134, 0),
                      width: 32, height: 32)
    }
    private var liveMiniCoverFrame: CGRect {
        Self.miniFrame(state.miniCoverFrame,
                       width: screenWidth, height: screenHeight)
    }
    /// 飞的动画用苹果官方弹簧（SwiftUI .spring），参数照
    /// iOS 打开/退出应用那套：打开 response 0.24、收回
    /// response 0.336，阻尼都是 1（临界阻尼，非线性快起步
    /// 长尾落稳，不回弹、不过冲）。不再用网页贝塞尔曲线仿。
    /// 120 帧：Info.plist 开关放开上限还不够，飞的时候再
    /// 挂 MorphFrameRateDriver 要 120 帧，整页和封面只动
    /// transform/透明度，系统才真按 120 帧跑，不掉回 60。
    private func morphAnimation(opening: Bool) -> Animation {
        .spring(response: opening ? 0.24 : 0.336,
                dampingFraction: 1)
    }
    /// 打开：先把第一帧摆在迷你小图上（morphP=1、克隆层
    /// 出现、真封面藏起），克隆层真上了屏（onAppear）才开
    /// 飞回大图，打开那一拍不闪大图。没封面、横屏
    /// 空间/蒙太奇不飞封面，整页照网页升上来（经典 440ms
    /// 整页滑入，极简 460ms 淡入轻升 28）。
    private func openAnimation(landscape: Bool, height: CGFloat) {
        let special = !hasCover || (landscape
            && (state.landStyle == "空间" || state.landStyle == "蒙太奇"))
        flySeq += 1
        let seq = flySeq
        guard !reduceMotion else {
            flyVisible = false
            flyOpening = false
            morphP = 0
            pageOpacity = 1
            dragDown = 0
            return
        }
        if special {
            flyOpening = false
            flyVisible = false
            morphP = 0
            if minimal {
                pageOpacity = 0
                dragDown = 28
                DispatchQueue.main.async {
                    guard seq == flySeq else { return }
                    MorphFrameRateDriver.shared.run(seconds: 0.6)
                    withAnimation(.timingCurve(0.32, 0.72, 0.24, 1,
                                               duration: 0.46)) {
                        pageOpacity = 1
                        dragDown = 0
                    }
                }
            } else {
                pageOpacity = 1
                dragDown = max(height, 1)
                DispatchQueue.main.async {
                    guard seq == flySeq else { return }
                    MorphFrameRateDriver.shared.run(seconds: 0.6)
                    withAnimation(.timingCurve(0.32, 0.72, 0.24, 1,
                                               duration: 0.44)) {
                        dragDown = 0
                    }
                }
            }
            return
        }
        flyClosing = false
        flyOpening = !minimal
        flySettling = false
        // 起落点量一次冻住，整段飞不再重读（照网页）
        captureFlyFrames()
        morphP = 1
        dragDown = 0
        pageOpacity = 1
        flyVisible = true
        // 开飞在克隆层 onAppear 里（第一帧已摆在迷你位）；
        // 这里只兜底：万一 onAppear 没来，也别停在迷你位
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            guard seq == flySeq, flyVisible, !flyClosing,
                  morphP >= 0.999 else { return }
            startOpenFly(seq: seq)
        }
    }
    /// 第一帧已在 init 一步定位好：飞封面的克隆层正好缩在
    /// 控件位置（控件自己的封面已藏），这里只开飞；不飞的
    /// 整页已摆在屏下/淡入位，这里只滑入。不再调位置。
    private func startPreparedOpen(landscape: Bool, height: CGFloat) {
        let seq = flySeq
        if reduceMotion {
            flyVisible = false
            flyOpening = false
            morphP = 0
            pageOpacity = 1
            dragDown = 0
            return
        }
        if bottomSlide {
            flyOpening = false
            flyVisible = false
            morphP = 0
            DispatchQueue.main.async {
                guard seq == flySeq else { return }
                MorphFrameRateDriver.shared.run(seconds: 0.6)
                if minimal {
                    withAnimation(.timingCurve(0.32, 0.72, 0.24, 1,
                                               duration: 0.46)) {
                        pageOpacity = 1
                        dragDown = 0
                    }
                } else {
                    withAnimation(.timingCurve(0.32, 0.72, 0.24, 1,
                                               duration: 0.44)) {
                        dragDown = 0
                    }
                }
            }
            return
        }
        // 克隆层 onAppear 开飞；这里只兜底，位置不动
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            guard seq == flySeq, flyVisible, !flyClosing,
                  morphP >= 0.999 else { return }
            startOpenFly(seq: seq)
        }
    }
    private func startOpenFly(seq: Int) {
        guard seq == flySeq, flyVisible, !flyClosing else { return }
        MorphFrameRateDriver.shared.run(seconds: 0.65)
        withAnimation(morphAnimation(opening: true)) {
            morphP = 0
        }
        // 弹簧长尾落稳再撤克隆层：0.50 秒时离大图不到 0.1 像素
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.50) {
            guard seq == flySeq, !flyClosing else { return }
            // 落稳同一帧撤克隆层、真封面露出来，位置一模一样
            flyVisible = false
            flyOpening = false
            morphP = 0
            pageOpacity = 1
            dragDown = 0
        }
    }
    /// 关闭：封面从当前进度接着飞，正好落到迷你小图上；
    /// 用退出应用那根弹簧，落稳那一帧才撤页，克隆层和迷你
    /// 小图同位置换手，不闪。没封面、横屏空间/蒙太奇、
    /// 经典歌词页不飞封面，整页照网页滑出/淡出。
    private func closePlayer() {
        guard !closing else { return }
        cancelCoverTapPending()
        closing = true
        onCloseStart()
        flyOpening = false
        immersiveTask?.cancel()
        immersiveTask = nil
        flySeq += 1
        let seq = flySeq
        if reduceMotion {
            flyVisible = false
            MiniCoverFlyState.shared.hidden = false
            withAnimation(.easeOut(duration: 0.18)) { pageOpacity = 0 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.19) {
                onDismiss()
            }
            return
        }
        if bottomSlide {
            flyVisible = false
            // 整页滑出会露出控件，控件封面先露出来，
            // 不等滑完才突然出现
            MiniCoverFlyState.shared.hidden = false
            let h = max(screenHeight, 1)
            let remain = max(0, h - dragDown)
            let dur = min(0.52, max(0.24, Double(remain) / 1050))
            MorphFrameRateDriver.shared.run(seconds: dur + 0.15)
            if minimal, !lyricTopClose {
                withAnimation(.timingCurve(0.32, 0.72, 0.24, 1,
                                           duration: dur)) {
                    dragDown = 36
                    pageOpacity = 0
                    coverDragX = 0
                }
            } else {
                withAnimation(.timingCurve(0.32, 0.72, 0.24, 1,
                                           duration: dur)) {
                    dragDown = h
                    coverDragX = 0
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + dur + 0.04) {
                guard seq == flySeq else { return }
                onDismiss()
            }
            return
        }
        // 下滑跟手时 morphP 已经走了一截，从那儿接着飞；
        // 没拖直接关时 morphP=0，从大图起飞
        captureFlyFramesIfNeeded()
        // 收回缩小到控件：控件上不留自己的封面，
        // 只留这张缩小放过去，落稳再换手
        if !MiniCoverFlyState.shared.hidden {
            MiniCoverFlyState.shared.hidden = true
        }
        if !flyVisible { morphP = 0 }
        // 收回弹簧 response 0.336 没有固定时长，这里算的是
        // 长尾落到离控件不到半像素、可以撤页换手的时刻：
        // 从大图整段收 0.56 秒，已经拖走一截的按剩下比例少等
        flyCloseDur = 0.38 + 0.18 * (1 - morphP)
        flyClosing = true
        flySettling = false
        dragDown = 0
        pageOpacity = 1
        coverDragX = 0
        if flyVisible {
            // 克隆层已在屏上（跟手拖出来的），直接接着飞
            startCloseFly(seq: seq)
        } else {
            // 先摆第一帧在大图位，上了屏（onAppear）再飞，
            // 不然插入和动画同一帧，封面会跳/闪
            flyVisible = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                guard seq == flySeq, flyVisible, flyClosing,
                      morphP <= 0.001 else { return }
                startCloseFly(seq: seq)
            }
        }
    }
    private func startCloseFly(seq: Int) {
        guard seq == flySeq, flyVisible, flyClosing else { return }
        MorphFrameRateDriver.shared.run(seconds: flyCloseDur + 0.15)
        withAnimation(morphAnimation(opening: false)) {
            flyDragging = false
            morphP = 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + flyCloseDur) {
            guard seq == flySeq else { return }
            // 落稳同一帧克隆层随页撤掉、控件封面露出来，
            // 正好在控件那个位置换手，不跳不闪。横屏以前
            // 还多停 0.04 秒画一帧，封面偏高停住再被拉回
            // 控件位；整页钉回真屏坐标后克隆封面落点就是
            // 控件位，不停留、自然换手。
            onDismiss()
        }
    }
    /// 下滑跟手：手指走多少，封面往迷你控件走多少（照网页
    /// paintDrag），整页位置也由同一进度算，严丝合缝。
    private func morphDrag(dy: CGFloat) {
        guard !bottomSlide, !reduceMotion else {
            dragDown = max(dy, 0)
            return
        }
        flySeq += 1
        flyClosing = false
        flyOpening = false
        flySettling = false
        flyDragging = true
        captureFlyFramesIfNeeded()
        if !MiniCoverFlyState.shared.hidden {
            MiniCoverFlyState.shared.hidden = true
        }
        dragDown = 0
        pageOpacity = 1
        morphP = morphClamp(Double(max(dy, 0) / morphTravel))
        MorphFrameRateDriver.shared.run(seconds: 0.3)
        if !flyVisible { flyVisible = true }
    }
    /// 拖了没够收起：用打开那根弹簧从当前进度飞回大图，
    /// 长尾落稳撤克隆层（等多久按已拉走的比例算）。
    private func morphSettleBack() {
        guard flyVisible, !bottomSlide else {
            withAnimation(.easeOut(duration: 0.18)) {
                dragDown = 0
                coverDragX = 0
            }
            return
        }
        guard !flySettling else { return }
        flySettling = true
        flySeq += 1
        let seq = flySeq
        flyClosing = false
        flyDragging = false
        let dur = 0.34 + 0.14 * morphP
        MorphFrameRateDriver.shared.run(seconds: dur + 0.15)
        withAnimation(morphAnimation(opening: true)) {
            morphP = 0
            coverDragX = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + dur) {
            guard seq == flySeq, !flyClosing else { return }
            flyVisible = false
            flySettling = false
            morphP = 0
            pageOpacity = 1
            dragDown = 0
        }
    }
    /// 飞的封面层（克隆层）：按播放页封面尺寸画，靠缩放+
    /// 左上 offset 飞，不改尺寸重解码。位置/大小/圆角/渐隐
    /// mask 全在 FlyingCoverModifier 里按 morphP 插值，照
    /// 网页 paintCoverMorph，整页不陪着重算。整层钉整屏
    /// 左上，坐标就是屏幕坐标。内存里有够大的图直接摆那张，
    /// 不再走 CoverImage 的加载状态，飞的半路不换图不闪；
    /// 没有才走 CoverImage 现下。
    @ViewBuilder
    private var flyingCover: some View {
        if flyVisible, !bottomSlide, let song = player.current {
            let big = playerCoverFrame
            let mini = miniCoverFrame
            Group {
                if let img = CoverMemory.cache.object(
                    forKey: CoverMemory.normalize(song.cover) as NSString),
                   img.size.width * img.scale >= big.width * 2 {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: big.width, height: big.height)
                        .clipped()
                } else {
                    SongCoverImage(song: song, size: big.width,
                                   cornerRadius: 0, onDark: true)
                }
            }
            .modifier(FlyingCoverModifier(
                p: morphP, big: big, mini: mini, minimal: minimal,
                landscape: landscapeNow, showLyrics: showLyrics,
                screenWidth: screenWidth, screenHeight: screenHeight,
                blurScale: flyDragging ? 0 : 1))
            .allowsHitTesting(false)
            .onAppear {
                // 先让首帧真画出来（打开在控件位、关闭在
                // 播放页封面位），下一拍才开飞。onAppear 同拍
                // 开动画，首帧会被动画吞掉，看着没一步定位、
                // 直接从半路飞，落稳还要跳一下。
                let seq = flySeq
                DispatchQueue.main.async {
                    guard seq == flySeq, flyVisible else { return }
                    if flyClosing {
                        startCloseFly(seq: seq)
                    } else if morphP >= 0.999 {
                        startOpenFly(seq: seq)
                    }
                }
            }
        }
    }

    private var minimal: Bool { state.playerStyle == "极简" }
    // 长按切样式：竖屏极简/经典，横屏跟随/空间/蒙太奇，
    // 横屏长按也一样整页缩小左右滑换
    private var styleOptions: [String] {
        landscapeNow ? ["跟随", "空间", "蒙太奇"]
            : ["极简", "经典"]
    }
    private var currentStyleName: String {
        landscapeNow ? state.landStyle : state.playerStyle
    }
    private func styleName(side: Int) -> String {
        let opts = styleOptions
        let i = opts.firstIndex(of: currentStyleName) ?? 0
        return opts[(i + side + opts.count) % opts.count]
    }
    private func switchStyle(dir: CGFloat) {
        // 左滑下一个、右滑上一个，直接生效不用应用按钮
        let next = styleName(side: dir < 0 ? 1 : -1)
        if landscapeNow { state.landStyle = next }
        else { state.playerStyle = next }
        state.persist()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    // 切样式照效果图：整页只缩小一点露出两边（竖屏 0.74、
    // 横屏 0.78），两边整页预览卡在后面更小一号（0.66/0.70），
    // 整张落在屏内、内侧被中间卡遮挡；卡片整体上移一截，
    // 主题名写在卡片下方。
    // 横屏居中：中间卡左右露出一样宽，上下靠上移给名字留位。
    private var styleBaseScale: CGFloat { landscapeNow ? 0.78 : 0.74 }
    // 侧卡再小一号，滑动时边移边缩看得出来
    private var styleSideScale: CGFloat { landscapeNow ? 0.64 : 0.60 }
    /// 相邻卡中心离中间卡中心的距离：背后卡整张落在
    /// 屏内显示全，外侧圆角完整露出、不被屏边切掉，
    /// 内侧被中间卡遮挡，前后关系靠遮挡和压暗
    private var styleCardSpacing: CGFloat {
        let w = max(screenWidth, 320)
        return max(w * (0.5 - styleSideScale / 2) - 10, 44)
    }
    /// 卡离中间越远越小：拖动途中中间卡边走边缩、迎面来的
    /// 侧卡边走边长，松手换卡时新卡正好从侧卡大小长回中间
    private func styleScale(forOffset offset: CGFloat) -> CGFloat {
        // 大小随离中心距离平滑交接：smoothstep 两头斜率
        // 为 0，起滑不猛缩、到位不顿；以前 pow(p,0.75)
        // 起滑斜率无穷大，一动就缩一截，看着不自然。
        // 位置和大小同一帧算，中间卡边移边缩、迎面卡
        // 边移边长，不叠住后卡、不跳位。
        let p = min(abs(offset) / max(styleCardSpacing, 1), 1)
        let eased = p * p * (3 - 2 * p)
        return styleBaseScale
            - (styleBaseScale - styleSideScale) * eased
    }
    /// 进出共用一条临界偏软的弹簧：不回弹过头，
    /// 结尾不闪不顿；拖动松手另走带速度的弹簧。
    private var styleSpring: Animation {
        .spring(response: 0.44, dampingFraction: 0.92)
    }
    /// 松手继承手指速度：predictedEndTranslation 反推
    /// 速度，换算成相对速度喂给弹簧，拖动和收尾之间
    /// 没有速度断层。距离太小时钳住，不窜。
    private func styleReleaseAnimation(velocity: CGFloat,
                                       distance: CGFloat) -> Animation {
        let rel = abs(distance) > 1
            ? min(max(velocity / distance, -4), 4) : 0
        return .interpolatingSpring(mass: 1, stiffness: 210,
                                    damping: 27,
                                    initialVelocity: Double(rel))
    }
    /// 拖动跟手：起步一比一，拉远渐渐加阻力（tanh 平滑
    /// 封顶，没有以前过半程突然打折的拐点）
    private func styleRubberBand(_ dx: CGFloat) -> CGFloat {
        let a = max(styleCardSpacing, 1) * 1.7
        return a * CGFloat(tanh(Double(dx / a)))
    }
    private var styleCenterScale: CGFloat {
        // 进出进度把全屏 1 和卡片态大小连续接起来
        1 + (styleScale(forOffset: styleDragX) - 1)
            * stylePickProgress
    }
    private var styleCardYOffset: CGFloat {
        -max(screenHeight, 1) * (landscapeNow ? 0.04 : 0.045)
            * stylePickProgress
    }
    /// 圆角大一点照效果图：屏幕上看着竖屏约 46、横屏约 36，
    /// 裁切在缩放之前做，半径按缩放折算才不变小；
    /// 圆角随进出进度长出来/收回去，不在起止帧跳变
    private var styleCornerRadius: CGFloat {
        (landscapeNow ? 36 : 46) * stylePickProgress
            / max(styleCenterScale, 0.01)
    }
    /// 主题名中心纵坐标：贴在卡片底边下方
    private func styleNameY(scale: CGFloat) -> CGFloat {
        max(screenHeight, 1) / 2 + styleCardYOffset
            + scale * max(screenHeight, 1) / 2 + 24
    }
    private var vinyl: Bool { false }
    /// 沉浸进/出主曲线照网页 FLIP：540ms cubic-bezier(.32,.72,.24,1)。
    /// 封面只动缩放和位置（transform），控件淡出下退同曲线，
    /// 布局尺寸一帧不动，才不跳不闪。减动效时直接切（照网页）。
    private var immersiveAnimation: Animation? {
        reduceMotion ? nil : .timingCurve(0.32, 0.72, 0.24, 1, duration: 0.54)
    }
    /// 沉浸照网页：播放页 6 秒没操作就藏控件。经典藏歌名/进度/控件/译，
    /// 封面页这时才出沉浸歌词；极简只藏歌名/进度/译，播放键留着能按。
    /// 播放列表开着不进沉浸。点空白唤醒，点歌词字跳转不唤醒。
    private func scheduleImmersive() {
        immersiveTask?.cancel()
        immersiveTask = nil
        guard !immersive, !showQueue else { return }
        immersiveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled, !showQueue else { return }
            withAnimation(immersiveAnimation) {
                immersive = true
            }
        }
    }
    private func wakeImmersive() {
        guard immersive else { scheduleImmersive(); return }
        withAnimation(immersiveAnimation) {
            immersive = false
        }
        scheduleImmersive()
    }
    /// 有操作就重新计时；沉浸时普通操作先唤醒。
    /// 极简沉浸的播放键例外：直接用，不唤醒（照网页）。
    private func pokeImmersive() {
        if immersive { wakeImmersive() } else { scheduleImmersive() }
    }

    private var hasTranslation: Bool { player.lyrics.contains { !$0.translation.isEmpty } }

    private func cancelCoverTapPending() {
        coverTapTask?.cancel()
        coverTapTask = nil
        coverTapPoint = nil
        coverTapSongKey = nil
    }

    /// 封面页点按（经典/极简竖屏共用，含极简封面歌词那几行）。
    /// 沉浸时点空白立刻唤醒，不等双击、不收藏（照网页；
    /// 点歌词字跳转由歌词层自己接，不进这里）。
    private func handleCoverTap(at point: CGPoint?) {
        if immersive {
            cancelCoverTapPending()
            wakeImmersive()
            return
        }
        guard !closing, !showLyrics, !landscapeNow,
              let song = player.current else {
            cancelCoverTapPending()
            return
        }
        pokeImmersive()
        if coverTapTask != nil {
            // 窗口内第二下：近处（横竖都差 <56，照网页）且
            // 同一首才是真双击收藏；远处或换了歌不算双击，
            // 立刻按单击切歌词，不再多等。
            let near: Bool
            if let point, let first = coverTapPoint {
                near = abs(point.x - first.x) < 56
                    && abs(point.y - first.y) < 56
            } else {
                near = true
            }
            let sameSong = coverTapSongKey == song.key
            cancelCoverTapPending()
            if near, sameSong {
                doubleTapFavorite(song)
            } else {
                withAnimation(.spring(response: 0.38, dampingFraction: 1)) { showLyrics = true }
            }
            return
        }
        coverTapPoint = point
        coverTapSongKey = song.key
        coverTapTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 260_000_000)
            guard !Task.isCancelled else { return }
            coverTapTask = nil
            coverTapPoint = nil
            let key = coverTapSongKey
            coverTapSongKey = nil
            // 等的这一小会儿里关页/切歌/滑起来/进沉浸/转横屏，
            // 就不切歌词了（照网页）
            guard !closing, !showLyrics, !immersive, !landscapeNow,
                  dragDown == 0, coverDragX == 0,
                  player.current?.key == key else { return }
            withAnimation(.spring(response: 0.38, dampingFraction: 1)) { showLyrics = true }
        }
    }

    /// 双击收藏/取消 + 爱心弹出照网页 favPop：
    /// 屏高 42% 处 88 爱心，收藏了实心、取消了镂空，
    /// .72s 弹入上浮淡出，播完摘掉不重播。
    private func doubleTapFavorite(_ song: Song) {
        let wasOn = state.isFavorite(song)
        state.toggleFavorite(song)
        guard !reduceMotion else { return }
        favPopTask?.cancel()
        favPopOn = !wasOn
        favPopScale = 0.35
        favPopOpacity = 0
        withAnimation(.timingCurve(0.3, 1.4, 0.36, 1, duration: 0.36)) {
            favPopScale = 1.12
            favPopOpacity = 1
        }
        favPopTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 360_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.36)) {
                favPopScale = 1.04
                favPopOpacity = 0
            }
            try? await Task.sleep(nanoseconds: 380_000_000)
            guard !Task.isCancelled else { return }
            favPopOn = nil
        }
    }

    @ViewBuilder
    private var favPopOverlay: some View {
        if let on = favPopOn {
            WebHeartIcon(on: on, size: 88)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.28), radius: 12, y: 10)
                .scaleEffect(favPopScale)
                .opacity(favPopOpacity)
                .position(x: screenWidth / 2, y: screenHeight * 0.42)
                .allowsHitTesting(false)
        }
    }

    /// 播放页整页 .ignoresSafeArea() 全屏，GeometryReader 报的安全区
    /// 全是 0，照它排版“译”就压到状态栏电量上。改读窗口的真
    /// 安全区（转屏后 body 重算，读到的就是当前方向的），和 geo
    /// 报的取大。竖屏译字顶距 = 真安全区 + 10，落在状态栏下方。
    private var windowSafeInsets: UIEdgeInsets {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?.safeAreaInsets ?? .zero
    }
    private func safeInsets(_ geo: GeometryProxy) -> EdgeInsets {
        let win = windowSafeInsets
        return EdgeInsets(
            top: max(geo.safeAreaInsets.top, win.top),
            leading: max(geo.safeAreaInsets.leading, win.left),
            bottom: max(geo.safeAreaInsets.bottom, win.bottom),
            trailing: max(geo.safeAreaInsets.trailing, win.right))
    }
    /// 排版安全区开页那一刻冻住（init 读的窗口值），打开动画
    /// 途中不再跟系统呈现变：呈现时 geo/窗口安全区会变一截，
    /// 照它排版封面和控件就位移一下、看着抖。经典极简横竖
    /// 都用这套冻住的数，转屏时才更新（onChange landscape）。
    private func layoutSafeInsets(_ geo: GeometryProxy) -> EdgeInsets {
        if safeTop == 0, safeBottom == 0, safeLeft == 0, safeRight == 0 {
            return safeInsets(geo)
        }
        return EdgeInsets(top: safeTop, leading: safeLeft,
                          bottom: safeBottom, trailing: safeRight)
    }

    /// 左右滑将要切到的那首（照播放顺序，随机也按打乱顺序）。
    /// 拖动途中先把它的封面备好，进来那一下不现解码。
    private func prewarmAdjacentCover(dir: CGFloat) {
        guard !player.queue.isEmpty else { return }
        let order = player.queueOrder
        guard let pos = order.firstIndex(of: player.index) else { return }
        let targetPos = dir < 0
            ? (pos + 1 < order.count ? pos + 1 : 0)
            : max(0, pos - 1)
        let idx = order[targetPos]
        guard player.queue.indices.contains(idx) else { return }
        let song = player.queue[idx]
        guard song.key != player.current?.key,
              !coverPrewarmSongs.contains(where: { $0.key == song.key })
        else { return }
        coverPrewarmSongs.append(song)
    }

    /// 滑动封面切歌动画，滑封面和按控件切歌按钮共用：
    /// 旧封面顺方向移出，新封面从另一边进来，
    /// 背景慢慢过渡。dir -1 下一首、1 上一首。
    private func switchCover(dir: CGFloat, forcePrevious: Bool) {
        let off = max(screenWidth, 320)
        prewarmAdjacentCover(dir: dir)
        coverSwitchSeq += 1
        let switchSeq = coverSwitchSeq
        dragDown = 0
        MorphFrameRateDriver.shared.run(seconds: 1.15)
        withAnimation(.easeIn(duration: 0.16)) {
            coverDragX = dir * off
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard switchSeq == coverSwitchSeq, !closing else { return }
            if dir < 0 { player.next() }
            else { player.previous(force: forcePrevious) }
            var transaction = Transaction()
            transaction.animation = nil
            withTransaction(transaction) {
                coverDragX = -dir * off
            }
            // 等一帧让新封面在屏外先画好再弹簧进来，
            // 进来不卡一下；临界阻尼结尾不闪
            try? await Task.sleep(nanoseconds: 17_000_000)
            guard switchSeq == coverSwitchSeq, !closing else { return }
            withAnimation(.spring(response: 0.38,
                                  dampingFraction: 1)) {
                coverDragX = 0
            }
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard switchSeq == coverSwitchSeq else { return }
            coverPrewarmSongs.removeAll { $0.key == player.current?.key }
        }
    }

    var body: some View {
        // 克隆封面和整页同层并排，不挂整页 overlay：overlay 挂在
        // 整页位移/缩放后面，克隆坐标会被整页 offset/scale 再带
        // 一遍，首帧不在控件位、落点还要二次调整。整页自己动，
        // 克隆层钉整屏左上按屏幕坐标一步到播放页封面位。
        GeometryReader { geo in
            // 排版尺寸钉打开前量好的窗口尺寸，不跟 geo 变：
            // 全屏呈现第一帧 geo 可能还是安全区大小，下一帧
            // 才全屏，封面/控件就整体位移一下、看着抖。
            // 转屏时 screenWidth/Height 按新窗口尺寸更新。
            let layoutW = screenWidth > 0 ? screenWidth : geo.size.width
            let layoutH = screenHeight > 0 ? screenHeight : geo.size.height
            let landscape = layoutW > layoutH
            // 横屏第一帧整页抬高、下方空隙露背后，呈现落稳
            // 又突然下移：呈现容器第一帧原点不在真屏左上，
            // 整页跟着偏。横屏把整页+克隆封面按 geo 全局
            // 原点反向钉回真屏左上，第一帧就是正确位置，
            // 封面回落也正好落控件位。竖屏不加这个偏移。
            ZStack(alignment: .topLeading) {
            // 背景单独一层钉死铺满，不挂在整页缩放/下移
            // 里面：缩放时背景不动、只变透明，边角永远在
            // 屏外，不进屏幕成框、没有割裂线。
            playerBackdrop
                .frame(width: layoutW, height: layoutH)
                .modifier(morphModifier(.backdrop))
            // 目标封面预备层：藏在屏外只把大图解好，
            // 切过去直接摆现成的，进来不卡解码那一下
            ForEach(coverPrewarmSongs, id: \.key) { prewarm in
                SongCoverImage(
                    song: prewarm,
                    size: landscape ? layoutH
                        : minimal ? layoutW
                        : min(272, layoutW * 0.72),
                    cornerRadius: 0, onDark: true)
                    .frame(width: 1, height: 1)
                    .clipped()
                    .opacity(0)
                    .offset(x: -2000, y: -2000)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            ZStack {
                if minimal, !landscape, !showLyrics, let song = player.current, !song.cover.isEmpty {
                    // 极简清晰封面：贴边铺满宽，上下渐隐融进虚化背景，无硬边
                    PlayerCover(song: song, size: layoutW, cornerRadius: 0)
                        .frame(width: layoutW, height: layoutW)
                        .mask {
                            // 渐隐照网页多段曲线
                            LinearGradient(stops: [
                                .init(color: .clear, location: 0),
                                .init(color: .black.opacity(0.05), location: 0.05),
                                .init(color: .black.opacity(0.16), location: 0.11),
                                .init(color: .black.opacity(0.36), location: 0.17),
                                .init(color: .black.opacity(0.62), location: 0.23),
                                .init(color: .black.opacity(0.85), location: 0.28),
                                .init(color: .black, location: 0.33),
                                .init(color: .black, location: 0.50),
                                .init(color: .black.opacity(0.86), location: 0.64),
                                .init(color: .black.opacity(0.62), location: 0.75),
                                .init(color: .black.opacity(0.38), location: 0.84),
                                .init(color: .black.opacity(0.18), location: 0.92),
                                .init(color: .black.opacity(0.06), location: 0.97),
                                .init(color: .clear, location: 1),
                            ], startPoint: .top, endPoint: .bottom)
                        }
                        // 封面顶照网页：安全区 + clamp(26, 屏高6.5%, 60)。
                        // 全屏是整页全屏，封面不贴顶，上面留取色过渡区。
                        .frame(width: layoutW, height: layoutH,
                               alignment: .top)
                        .offset(x: coverDragX,
                                y: geo.safeAreaInsets.top
                                   + min(max(layoutH * 0.065, 26), 60))
                        .opacity(coverHiddenForFly ? 0 : 1)
                        .allowsHitTesting(false)
                }

                if landscape, state.landStyle == "空间" {
                    SpacePlayerView(onQueue: { showQueue = true },
                                    onClose: { closePlayer() })
                } else if landscape, state.landStyle == "蒙太奇" {
                    MontagePlayerView(
                        initialCover: player.current.flatMap {
                            state.selectedSources.contains($0.source)
                                ? $0.cover : nil
                        } ?? "",
                        onQueue: { showQueue = true },
                        onClose: { closePlayer() })
                } else if landscape {
                    landscapePlayer(geo)
                        .modifier(morphModifier(.landscapeContent))
                } else {
                VStack(spacing: 0) {
                    // 顶行照网页恒高 44（上边距 10 + 安全区）：封面页不放
                    // “译”，只留空高，封面位置才和网页对得上；歌词页右上角
                    // 一个“译”字，无框，关细开粗。沉浸时整行淡出上退。
                    HStack {
                        Spacer()
                        if showLyrics, hasTranslation {
                            Button {
                                pokeImmersive()
                                player.showTranslation.toggle()
                            } label: {
                                Text("译")
                                    .font(.system(size: 22,
                                                  weight: player.showTranslation ? .heavy : .light))
                                    .foregroundStyle(.white)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("歌词翻译")
                        } else {
                            Color.clear.frame(width: 44, height: 44)
                        }
                    }
                    // 译字位置照网页：顶行在安全区下 10、盒 44，
                    // 字中心离屏右经典 42 / 极简 44，不压状态栏电量
                    .padding(.leading, 12)
                    .padding(.trailing, minimal ? 22 : 20)
                    // 唱片封面页整屏场景：顶行不占高，
                    // 唱机底贴屏底，不留底部黑边
                    .frame(height: vinyl && !showLyrics ? 0 : 44)
                    .clipped()
                    // 译字沉浸只渐隐不位移（照网页玻璃版 p-top transform:none）
                    .opacity(immersive ? 0 : 1)
                    .allowsHitTesting(!immersive)

                    if showLyrics {
                        LyricsView(minimal: minimal,
                                   screenHeight: layoutH,
                                   anchorY: lyricAnchorY(geo, landscape: false),
                                   anchorOffset: lyricAnchorOffset(geo, landscape: false),
                                   immersive: immersive,
                                   onInteract: { pokeImmersive() },
                                   onBlankTap: {
                                       if immersive { wakeImmersive() }
                                       else { pokeImmersive(); withAnimation(.spring(response: 0.38, dampingFraction: 1)) { showLyrics = false } }
                                   })
                            .frame(maxHeight: .infinity)
                            .transition(.opacity.combined(
                                with: .offset(y: 28)))
                            // 经典沉浸歌词往下延进藏起来的控件那截（照网页 -116）
                            .padding(.bottom, immersive && !minimal ? -116 : 0)
                    } else if let song = player.current {
                        if vinyl {
                            // 唱片样式：黑胶场景占满封面区，点唱片
                            // 暂停/播放，左右滑切歌走整页手势，
                            // 切歌专辑/歌词/盘心封面有切换动画
                            VinylPlayerScene(song: song,
                                             dragX: coverDragX,
                                             onTapDisc: {
                                                 pokeImmersive()
                                                 player.toggle()
                                             },
                                             onTapAlbum: {
                                                 pokeImmersive()
                                                 openQueueAlbum(song)
                                             })
                                .frame(maxWidth: .infinity,
                                       maxHeight: .infinity)
                                // 点专辑镜头拉近：整景放大推近，
                                // 列表盖上来方便选歌；点空白退出
                                // 镜头回到正常视角
                                .scaleEffect(vinylAlbum == nil ? 1 : 1.22)
                                .blur(radius: 0)
                                .animation(.spring(response: 0.4,
                                                   dampingFraction: 0.86),
                                           value: vinylAlbum?.id)
                                .contentShape(Rectangle())
                                .modifier(CoverTapModifier {
                                    handleCoverTap(at: $0)
                                })
                                .transition(.opacity.combined(
                                    with: .scale(scale: 0.97)))
                        } else if minimal {
                            // 歌词贴歌名上方：不再按封面底锚定（那样
                            // 歌词在中下、下面空一大截）。上方整块是
                            // 点封面进歌词页的区域，歌词底边离底部
                            // 控件组 26，离歌名顶约 35（刚挪太低，
                            // 再略上移 12）；长句换行
                            // 往上长、完整显示，短句恢复两行，底边
                            // 位置不变。沉浸藏歌名时歌词原地不动。
                            Color.clear
                                .frame(maxHeight: .infinity)
                                .contentShape(Rectangle())
                                .modifier(CoverTapModifier { handleCoverTap(at: $0) })
                            CoverLyrics(minimal: true, screenHeight: layoutH,
                                        screenWidth: layoutW,
                                        immersive: immersive,
                                        onInteract: { pokeImmersive() },
                                        onCoverTap: { handleCoverTap(at: $0) })
                                .padding(.bottom, 26)
                        } else {
                            // 经典封面页平时只有封面，没有歌词。沉浸动画
                            // 照网页 FLIP：布局尺寸不动，封面只用缩放+
                            // 位移从居中大图顺滑到贴上小图（540ms 同
                            // 曲线），唤醒原路回落；歌词常驻在封面下，
                            // 不插入/移除硬切。
                            // 歌词任何一帧都不许压到封面上，进出分先后：
                            // 进——封面先缩小上移，340ms 时封面底边已经
                            // 升过歌词顶（各屏高算过，最紧的也要 91%
                            // 进度，340ms 曲线已到 96%），歌词这才在
                            // 封面下方淡入上浮；出——歌词先 180ms 淡出
                            // 下沉完，封面延迟 200ms 才放大回落。
                            // 层级上歌词也在封面下面，就算哪帧挨上，
                            // 也是歌词钻到封面底下，不压在封面上。
                            // 位置照网页算：平时封面区居中、区底留 64；
                            // 沉浸封面顶距区顶 14、边长 min(228,60vw)，
                            // 歌词在封面下 16，往下延进控件那截 116。
                            // 当前句第二行、已播只留一行、后面越远越淡。
                            // 封面后面不加遮罩。
                            let baseSide = min(272, layoutW * 0.72)
                            let immSide = min(228, layoutW * 0.60)
                            // 封面区高 = 屏高 - 安全区 - 顶行(10+44)
                            // - 控件组 134 - 底距 28（控件整体上移后）
                            // 区真高：顶距(安全区+10)+顶行44+控件134
                            // +底距48 全扣掉，和 coverFrame 同一套数
                            let areaH = max(layoutH
                                            - layoutSafeInsets(geo).top - 236, 1)
                            let coverCenterY = immersive
                                ? 14 + immSide / 2
                                : (areaH - 64) / 2
                            let lyricsTop = 14 + immSide + 16
                            let lyricsH = max(areaH + 116 - lyricsTop, 0)
                            ZStack {
                                Group {
                                    // 飞的时候沉浸歌词本来就透明，
                                    // 干脆不画，少一层拖帧；落稳
                                    // 后照常在，进沉浸淡入不变
                                    if !flyVisible || immersive {
                                        ImmersiveLyrics(
                                            onInteract: { pokeImmersive() })
                                    } else {
                                        Color.clear
                                    }
                                }
                                    .frame(width: layoutW,
                                           height: lyricsH, alignment: .top)
                                    .clipped()
                                    .opacity(immersive ? 1 : 0)
                                    .offset(y: immersive ? 0 : 20)
                                    .position(x: layoutW / 2,
                                              y: lyricsTop + lyricsH / 2)
                                    .allowsHitTesting(immersive)
                                    // 进：等封面升过歌词顶（340ms）才
                                    // 淡入上浮 380ms；出：先 180ms
                                    // 淡出下沉，赶在封面回落之前没
                                    .animation(reduceMotion ? nil
                                               : immersive
                                                   ? .easeOut(duration: 0.38)
                                                       .delay(0.34)
                                                   : .easeIn(duration: 0.18),
                                               value: immersive)
                                PlayerCover(song: song, size: baseSide,
                                            cornerRadius: immersive
                                                ? 20 * baseSide / immSide : 20)
                                    .scaleEffect(immersive
                                                 ? immSide / baseSide : 1)
                                    .position(x: layoutW / 2 + coverDragX,
                                              y: coverCenterY)
                                    // 点封面由外层整块接，封面本身不
                                    // 抢点，沉浸歌词第一行才点得到字
                                    .opacity(coverHiddenForFly ? 0 : 1)
                                    .allowsHitTesting(false)
                                    // 进：立刻缩小上移 540ms；出：等
                                    // 歌词退完（200ms）才放大回落，
                                    // 回落途中不压到歌词
                                    .animation(reduceMotion ? nil
                                               : immersive
                                                   ? .timingCurve(0.32, 0.72,
                                                                  0.24, 1,
                                                                  duration: 0.54)
                                                   : .timingCurve(0.32, 0.72,
                                                                  0.24, 1,
                                                                  duration: 0.54)
                                                       .delay(0.20),
                                               value: immersive)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                            .modifier(CoverTapModifier { handleCoverTap(at: $0) })
                        }
                    } else {
                        Spacer()
                    }

                    if minimal {
                        // 极简底部照网页绝对位置叠放：播放键盒 64x64、
                        // 右 12、盒底离屏底小白条+22，图标 56；
                        // 歌名左 22、歌手行底离屏底小白条+34；
                        // 进度线左端和歌名左对齐（22）、右端和
                        // 播放图标右缘对齐（离屏右 16）；轨道
                        // 本身两头内收 12，外边距相应扣掉，
                        // 线底离屏底小白条+4。
                        // 沉浸只藏歌名和进度，播放键原地留着能按。
                        ZStack(alignment: .bottom) {
                            // 空白点按层垫底，不和歌名抢宽度
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    guard showLyrics else { return }
                                    if immersive { wakeImmersive() }
                                    else { pokeImmersive(); withAnimation(.spring(response: 0.38, dampingFraction: 1)) { showLyrics = false } }
                                }
                            progressBar(height: 40, line: 4, bottomPad: 2)
                                .padding(.leading, 10)
                                .padding(.trailing, 4)
                                .opacity(immersive ? 0 : 1)
                                .offset(y: immersive ? 14 : 0)
                                .allowsHitTesting(!immersive)
                            HStack(alignment: .bottom, spacing: 12) {
                                titleBlock(size: 17, sub: 13,
                                           titleLine: 23.75, subLine: 18, spacing: 3)
                                    .padding(.bottom, 10)
                                    .opacity(immersive ? 0 : 1)
                                    .offset(y: immersive ? 10 : 0)
                                Button {
                                    if !immersive { pokeImmersive() }
                                    player.toggle()
                                } label: {
                                    PlayPauseIcon(isPlaying: player.isPlaying, size: 56)
                                        .foregroundStyle(.white)
                                        .frame(width: 64, height: 64)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(RelayPressStyle())
                            }
                            .padding(.leading, 22).padding(.trailing, 12)
                            .padding(.bottom, 20)
                            // 播放键上方安全区：宽同播放键盒 64，
                            // 高为按钮高的 80%（51.2），紧贴按钮
                            // 上边。点这里只切换封面页/歌词页，
                            // 不跳歌词行、不走封面单击等双击那套；
                            // 沉浸时照旧只唤醒。按钮和进度条在
                            // 安全区外，照旧能按能拖。
                            HStack {
                                Spacer()
                                Button {
                                    guard !closing else { return }
                                    cancelCoverTapPending()
                                    if immersive { wakeImmersive() }
                                    else {
                                        pokeImmersive()
                                        withAnimation(.spring(response: 0.38, dampingFraction: 1)) { showLyrics.toggle() }
                                    }
                                } label: {
                                    Color.clear
                                        .frame(width: 64, height: 64 * 0.8)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("切换封面页歌词页")
                            }
                            .padding(.trailing, 12)
                            // 底栏高 84、按钮底距 20、按钮高 64，
                            // 按钮顶正好在底栏顶；安全区底边钉
                            // 按钮顶，整块往上延进歌词/封面区。
                            .offset(y: -84)
                        }
                        .frame(height: 84)
                    } else if vinyl {
                        // 唱片样式不要音量/播放按钮/进度条/常规
                        // 播放列表：点唱片暂停播放，左右滑切歌，
                        // 上滑专辑架选歌，底部只留一点边距
                        Color.clear.frame(height: 0)
                    } else {
                        // 经典控件照网页逐项对齐：整排居中、间距 10；
                        // 爱心盒 44x58 图标 30，上一首/下一首盒 58x58
                        // 图标 35，播放盒 78x78 图标 43，队列盒 44x58
                        // 图标 26，五盒同高居中对齐。进度区高 50、
                        // 线高 6、线底离进度区底 10，左右 20；
                        // 控件离进度区 4，整组离屏底 14 + 安全区。
                        // 歌名左 22、歌手行底离屏底 136 + 安全区，
                        // 叠在进度区上方，不占封面区的高度。
                        ZStack(alignment: .bottomLeading) {
                            VStack(spacing: 0) {
                                progressBar(height: 50, line: 6)
                                    .padding(.horizontal, 20)
                                    .padding(.top, 2)
                                HStack(spacing: 10) {
                                    if let song = player.current {
                                        Button {
                                            cancelCoverTapPending()
                                            pokeImmersive()
                                            state.toggleFavorite(song)
                                        } label: {
                                            WebHeartIcon(on: state.isFavorite(song), size: 30)
                                                .foregroundStyle(.white)
                                                .frame(width: 44, height: 58)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(PressScaleStyle())
                                        .accessibilityLabel(state.isFavorite(song) ? "取消收藏" : "收藏这首歌")
                                    }
                                    Button {
                                        pokeImmersive()
                                        // 控件切歌也走滑动封面动画；
                                        // 播过 3 秒回开头不切歌，不滑
                                        if player.currentTime > 3
                                            || showLyrics || closing
                                            || (landscapeNow
                                                && state.landStyle != "跟随") {
                                            player.previous()
                                        } else {
                                            switchCover(dir: 1,
                                                        forcePrevious: false)
                                        }
                                    } label: {
                                        PrevNextIcon(next: false, size: 35).foregroundStyle(.white)
                                            .frame(width: 58, height: 58).contentShape(Rectangle())
                                    }
                                    .buttonStyle(RelayPressStyle(direction: -1))
                                    Button { pokeImmersive(); player.toggle() } label: {
                                        PlayPauseIcon(isPlaying: player.isPlaying, size: 43)
                                            .foregroundStyle(.white)
                                            .frame(width: 78, height: 78).contentShape(Rectangle())
                                    }
                                    .buttonStyle(RelayPressStyle())
                                    Button {
                                        pokeImmersive()
                                        if showLyrics || closing
                                            || (landscapeNow
                                                && state.landStyle != "跟随") {
                                            player.next()
                                        } else {
                                            switchCover(dir: -1,
                                                        forcePrevious: false)
                                        }
                                    } label: {
                                        PrevNextIcon(next: true, size: 35).foregroundStyle(.white)
                                            .frame(width: 58, height: 58).contentShape(Rectangle())
                                    }
                                    .buttonStyle(RelayPressStyle(direction: 1))
                                    Button { pokeImmersive(); showQueue = true } label: {
                                        WebQueueIcon(size: 26)
                                            .foregroundStyle(.white)
                                            .frame(width: 44, height: 58).contentShape(Rectangle())
                                    }
                                    .accessibilityLabel("打开播放列表")
                                }
                                .buttonStyle(.plain)
                                .frame(height: 78)
                                .padding(.top, 4)
                            }
                            titleBlock(size: 15, sub: 12,
                                       titleLine: 21.25, subLine: 16, spacing: 2)
                                .padding(.leading, 22)
                                .padding(.bottom, 122)
                            if !player.message.isEmpty
                                || player.loading {
                                HStack {
                                    Spacer()
                                    Text(player.message.isEmpty
                                         ? "加载中" : player.message)
                                        .font(.system(size: 13))
                                        .foregroundStyle(.white.opacity(0.72))
                                        .multilineTextAlignment(.trailing)
                                }
                                .padding(.trailing, 22)
                                .padding(.bottom, 122)
                            }
                        }
                        // 歌名/播放键之间空白区：歌词页点它切封面页，
                        // 按钮和进度条在上面照旧能按能拖
                        .background {
                            if showLyrics {
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        pokeImmersive(); withAnimation(.spring(response: 0.38, dampingFraction: 1)) { showLyrics = false }
                                    }
                            }
                        }
                        .frame(height: 134)
                        .opacity(immersive ? 0 : 1)
                        .offset(y: immersive ? 14 : 0)
                        .allowsHitTesting(!immersive)
                        // 退出沉浸：歌词先退完，歌名/控件才回来，
                        // 不和还没淡没的歌词叠字（歌词页没封面，
                        // 不用等）
                        .animation(reduceMotion ? nil
                                   : immersive || showLyrics
                                       ? .timingCurve(0.32, 0.72, 0.24, 1,
                                                      duration: 0.54)
                                       : .timingCurve(0.32, 0.72, 0.24, 1,
                                                      duration: 0.54)
                                           .delay(0.20),
                                   value: immersive)
                    }
                }
                .padding(.top, vinyl && !showLyrics
                         ? 0 : layoutSafeInsets(geo).top + 10)
                // 经典歌名/进度/按钮整体上移照网页：离屏底留足，
                // 安全区报 0 时也不贴小白条（之前太靠下）
                .padding(.bottom, vinyl && !showLyrics ? 0 : minimal
                         ? 2 + max(layoutSafeInsets(geo).bottom, 18)
                         : 28 + max(layoutSafeInsets(geo).bottom, 20))
                .frame(width: layoutW, height: layoutH)
                }
            }
            .onAppear {
                if openPrepared {
                    // 尺寸/安全区/方向 init 已一步定好，这里
                    // 一个排版状态都不写，只开飞；写任何一个
                    // 都可能让封面/控件打开途中位移一下。
                    openPrepared = false
                    startPreparedOpen(landscape: landscape,
                                      height: layoutH)
                } else {
                    landscapeNow = landscape
                    screenHeight = layoutH
                    screenWidth = layoutW
                    openAnimation(landscape: landscape,
                                  height: layoutH)
                }
            }
            // 转屏动画中 geo 尺寸每帧变，逐帧写状态会整页
            // 重算（背景虚化+歌词全刷）卡死；只在尺寸落稳
            // （等于窗口最终尺寸）时写一次
            .onChange(of: geo.size) { size in
                let win = UIApplication.shared.connectedScenes
                    .compactMap { $0 as? UIWindowScene }
                    .flatMap { $0.windows }
                    .first { $0.isKeyWindow }?.bounds.size ?? size
                if abs(size.width - win.width) < 1,
                   abs(size.height - win.height) < 1 {
                    if screenWidth != size.width { screenWidth = size.width }
                    if screenHeight != size.height { screenHeight = size.height }
                }
            }
            .onChange(of: landscape) { isLand in
                landscapeNow = isLand
                // 转屏后切换界面按新方向居中，拖动位置作废；
                // 还在切换中就留在切换中，样式选项换成横屏那套
                styleDragX = 0
                styleExiting = false
                stylePickProgress = stylePicking ? 1 : 0
                styleBackdropShown = stylePicking
                if isLand { withAnimation(.spring(response: 0.38, dampingFraction: 1)) { showLyrics = false } }
                // 排版尺寸按新方向窗口最终尺寸一次定好，不拿
                // 转屏半路的 geo 尺寸，不然控件转完还要跳一下
                let winBounds = UIApplication.shared.connectedScenes
                    .compactMap { $0 as? UIWindowScene }
                    .flatMap { $0.windows }
                    .first { $0.isKeyWindow }?.bounds
                screenWidth = winBounds?.width ?? geo.size.width
                screenHeight = winBounds?.height ?? geo.size.height
                // 转屏安全区换了方向，重新读，不然封面落点和
                // 竖屏歌词区还按旧方向的安全区算，整页偏一截
                let winSafe = windowSafeInsets
                safeTop = winSafe.top
                safeBottom = winSafe.bottom
                safeLeft = winSafe.left
                safeRight = winSafe.right
                // 冻住的起落点是旧方向的，作废，关闭时按新方向重冻；
                // 量到的横屏封面位也作废，落稳后重测
                frozenMiniFrame = nil
                frozenBigFrame = nil
                frozenLandscape = nil
                measuredLandscapeCoverFrame = nil
                measuredCoverScreenSize = .zero
                // 转屏两个位置都作废：照网页 resize 直接落稳，
                // 不拿旧方向的位置继续飞
                // 转屏一律落稳：飞/关/下滑的半截状态全清，
                // 不然 morphP 停在 1 整页透明、或关闭回调被
                // 作废，留黑屏卡住出不去。关一半转屏就取消
                // 关闭，页留着，用户再关一次。
                flySeq += 1
                MorphFrameRateDriver.shared.stop()
                flyVisible = false
                flyClosing = false
                flyOpening = false
                flySettling = false
                closing = false
                lyricTopClose = false
                morphP = 0
                pageOpacity = 1
                dragDown = 0
                coverDragX = 0
                MiniCoverFlyState.shared.hidden = false
            }
            // 播放页屏内：整页钳在屏幕里，封面/歌词/背景都不出边不被切。
            // 钉左上不居中：第一帧容器矮一截时居中会把整页
            // 抬高、下方留空隙，落稳再突然下移。
            .frame(width: layoutW, height: layoutH, alignment: .topLeading)
            .modifier(ClipUnlessLandscape(landscape: landscape))
            .modifier(morphModifier(.page))
            flyingCover
            }
            .offset(x: landscape ? -geo.frame(in: .global).minX : 0,
                    y: landscape ? -geo.frame(in: .global).minY : 0)
        }
        // 先裁大圆角再缩放：以前先缩放再裁，裁的是整屏框，
        // 缩小后的卡片边角根本没被裁到、还是直角。细边和
        // 阴影也在缩放前，中间卡压在两边卡前面有前后关系
        .clipShape(RoundedRectangle(
            cornerRadius: styleCornerRadius,
            style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: styleCornerRadius,
                             style: .continuous)
                .stroke(Color.white.opacity(
                            0.16 * stylePickProgress),
                        lineWidth: 1.2)
                .allowsHitTesting(false)
        }
        .shadow(color: Color.black.opacity(
                    0.5 * stylePickProgress),
                radius: 36 * stylePickProgress,
                y: 20 * stylePickProgress)
        .scaleEffect(landscapeNow && stylePicking
                     ? 1 : styleCenterScale)
        .offset(x: stylePicking && !landscapeNow
                ? styleDragX : 0,
                y: landscapeNow && stylePicking
                    ? 0 : styleCardYOffset)
        // 横屏真页与预览卡同帧换手，不淡入淡出：
        // 两层半透明叠着就是双影和闪的来源
        .opacity(landscapeNow && stylePicking ? 0 : 1)
        .ignoresSafeArea()
        // 整屏都是播放页的触摸面：同层覆盖时空白处
        // 不漏到底下歌单，打开时歌单不会被误滑；
        // 退出时覆盖层整层放行（playerClosing）
        .contentShape(Rectangle())
        .onAppear { scheduleImmersive() }
        .onDisappear {
            MorphFrameRateDriver.shared.stop()
            cancelCoverTapPending()
            favPopTask?.cancel()
            favPopTask = nil
            favPopOn = nil
            immersiveTask?.cancel()
            immersiveTask = nil
            immersive = false
            // 关完彻底清掉，下次打开从原位开始，不叠旧遮罩
            dragDown = 0
            coverDragX = 0
            stylePicking = false
            styleDragX = 0
            stylePickProgress = 0
            styleBackdropShown = false
            styleExiting = false
            closing = false
            lyricTopClose = false
            flyVisible = false
            flyClosing = false
            flyOpening = false
            morphP = 0
            pageOpacity = 0
            frozenMiniFrame = nil
            frozenBigFrame = nil
            frozenLandscape = nil
            measuredLandscapeCoverFrame = nil
            measuredCoverScreenSize = .zero
            if !state.playerPresented {
                MiniCoverFlyState.shared.hidden = false
            }
        }
        .onChange(of: showQueue) { open in
            // 播放列表开着不进沉浸；关掉重新计时
            if open {
                immersiveTask?.cancel()
                immersiveTask = nil
            } else {
                scheduleImmersive()
            }
        }
        // 全屏后没有 sheet 的下滑关闭，封面页自己下滑关闭（跟手，松手过 90 关闭）。
        // 封面左右滑切歌：左滑下一首、右滑上一首，无极跟手
        // 一比一一直拉不封顶，松手过 46 切歌；上滑过 56 呼出播放列表。
        // 歌词页不挂这个手势，免得和歌词滚动打架；点空白回封面页再滑。
        // 沉浸时上下左右滑直接触发，不先唤醒控件再滑第二次。
        .ignoresSafeArea()
        // 歌词页顶部涂红那块高度（状态栏+顶行一截）往下滑：
        // 整页照关闭蒙太奇滑走，不缩放封面回落。只挂顶部，
        // 下面歌词滚动/点字照旧；右边留出“译”按钮不挡。
        .overlay(alignment: .topLeading) {
            if showLyrics, !landscapeNow, !closing {
                Color.clear
                    .frame(width: max(screenWidth - 80, 0),
                           height: safeTop + 64)
                    .contentShape(Rectangle())
                    // 点顶部算空白区切封面页，不让系统把歌词滚回顶部
                    .onTapGesture {
                        if immersive { wakeImmersive() }
                        else { pokeImmersive(); withAnimation(.spring(response: 0.38, dampingFraction: 1)) { showLyrics = false } }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 12)
                            .onChanged { v in
                                let dy = v.translation.height
                                guard dy > 0,
                                      abs(dy) > abs(v.translation.width)
                                else { return }
                                cancelCoverTapPending()
                                if !immersive { scheduleImmersive() }
                                lyricTopClose = true
                                flyVisible = false
                                flyOpening = false
                                MiniCoverFlyState.shared.hidden = false
                                pageOpacity = 1
                                coverDragX = 0
                                dragDown = dy
                                MorphFrameRateDriver.shared
                                    .run(seconds: 0.3)
                            }
                            .onEnded { v in
                                let dy = v.translation.height
                                if dy >= 70
                                    || v.predictedEndTranslation.height > 220 {
                                    closePlayer()
                                } else {
                                    withAnimation(.easeOut(duration: 0.18)) {
                                        dragDown = 0
                                    }
                                    lyricTopClose = false
                                }
                            }
                    )
            }
        }
        .background {
            if styleBackdropShown {
                // 照效果图：底是封面虚化压暗，两边是整页预览卡，
                // 在中间卡后面被遮挡、只露外侧一截，主题名在
                // 露出那截的下方。拖动时三张卡一起跟手走
                ZStack {
                    Color.black
                    if let song = player.current, !song.cover.isEmpty {
                        backdropLayer(song: song,
                                      w: max(screenWidth, 320),
                                      h: max(screenHeight, 320))
                            .opacity(0.55)
                    }
                    Color.black.opacity(0.42)
                    ForEach(landscapeNow ? [] : [-1, 1],
                            id: \.self) { side in
                        let offset = CGFloat(side) * styleCardSpacing
                            + styleDragX
                        let scale = styleScale(forOffset: offset)
                        StylePreviewCard(
                            name: styleName(side: side),
                            followStyle: state.playerStyle,
                            width: max(screenWidth, 320),
                            height: max(screenHeight, 320),
                            cornerRadius: (landscapeNow ? 36 : 46)
                                / max(scale, 0.01),
                            dim: 0.34 * min(
                                abs(offset)
                                    / max(styleCardSpacing, 1), 1))
                            .environmentObject(player)
                            .environmentObject(player.clock)
                            .scaleEffect(scale)
                            .offset(x: offset, y: styleCardYOffset)
                        Text(styleName(side: side))
                            .font(.system(size: 17,
                                          weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .shadow(color: .black.opacity(0.45),
                                    radius: 6, y: 2)
                            .position(
                                x: max(screenWidth, 320) / 2
                                    + CGFloat(side)
                                        * (max(screenWidth, 320) / 2 - 46)
                                    + styleDragX,
                                y: styleNameY(scale: scale))
                            // 卡不在侧位时名字淡掉，换卡途中
                            // 不和中间卡的名字叠在一起；
                            // 进出时随进度一起走，不单独跳
                            .opacity(stylePickProgress * (1 - min(
                                abs(abs(offset) - styleCardSpacing)
                                    / max(styleCardSpacing * 0.65, 1),
                                1)))
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity,
                       maxHeight: .infinity)
                .ignoresSafeArea(landscapeNow ? .all : [])
                .allowsHitTesting(false)
                // 不淡入淡出：进入前先铺满被全屏页盖住，
                // 退出后才撤，过渡全程背景都在、不漏底下
            }
        }
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.45)
                .onEnded { _ in
                    guard !closing, !showQueue,
                          !stylePicking else { return }
                    cancelCoverTapPending()
                    immersiveTask?.cancel()
                    styleDragX = 0
                    styleExiting = false
                    styleEnterSeq += 1
                    let seq = styleEnterSeq
                    // 竖屏记住长按前那一页，预览只摆封面页
                    styleSavedLyrics = showLyrics
                    // 第一帧不带动画：模糊背景先铺满（被全屏
                    // 页盖着）、横屏预览卡同位置同大小接手，
                    // 不交叉淡就没有双影；下一帧才开弹簧缩小
                    stylePickProgress = 0
                    styleBackdropShown = true
                    stylePicking = true
                    UIImpactFeedbackGenerator(style: .light)
                        .impactOccurred()
                    MorphFrameRateDriver.shared.run(seconds: 0.8)
                    DispatchQueue.main.async {
                        guard seq == styleEnterSeq,
                              stylePicking, !styleExiting
                        else { return }
                        withAnimation(styleSpring) {
                            immersive = false
                            stylePickProgress = 1
                            // 竖屏歌词页随缩小收起，只留封面页
                            if !landscapeNow {
                                showLyrics = false
                            }
                        }
                    }
                })
        // 切样式时整页本体不接触摸：播放键/歌词/封面都
        // 防误触，只剩下面这层手势（横滑换、点中间卡回全屏）
        .allowsHitTesting(!stylePicking)
        .overlay {
            if stylePicking {
                // 两边露出另一个样式的卡；左右滑直接换，
                // 点中间卡回全屏，没有应用按钮。点背后卡和
                // 背景不算数，防误触
                GeometryReader { geo in
                    ZStack {
                        if landscapeNow {
                            // 横屏三卡全在这层：尺寸就是真屏，
                            // 中心钉屏幕中心，朝中心缩小，
                            // 不向左上角缩、不漏背景
                            let w = geo.size.width
                            let h = geo.size.height
                            let spacing = max(
                                w * (0.5 - styleSideScale / 2)
                                    - 10, 44)
                            let yOff = -h * 0.04
                                * stylePickProgress
                            ForEach([-1, 0, 1], id: \.self) { side in
                                let offset = CGFloat(side) * spacing
                                    + styleDragX
                                let p = min(abs(offset)
                                            / max(spacing, 1), 1)
                                // 中间卡从全屏 1 连续缩到卡片态，
                                // 和侧卡大小同一套平滑交接公式
                                let target = styleScale(
                                    forOffset: offset)
                                let scale = side == 0
                                    ? 1 + (target - 1)
                                        * stylePickProgress
                                    : target
                                let x = w / 2 + offset
                                    + (side == 0 ? 0
                                       : CGFloat(side) * 60
                                           * (1 - stylePickProgress))
                                StylePreviewCard(
                                    name: side == 0
                                        ? currentStyleName
                                        : styleName(side: side),
                                    followStyle: state.playerStyle,
                                    width: w, height: h,
                                    cornerRadius: (side == 0
                                        ? 36 * stylePickProgress
                                        : 36) / max(scale, 0.01),
                                    dim: side == 0 ? 0
                                        : 0.34 * p)
                                    .environmentObject(player)
                                    .environmentObject(player.clock)
                                    .shadow(
                                        color: .black.opacity(
                                            (side == 0 ? 0.5 : 0.35)
                                                * stylePickProgress),
                                        radius: 30
                                            * stylePickProgress,
                                        y: 16 * stylePickProgress)
                                    .scaleEffect(scale)
                                    .position(x: x,
                                              y: h / 2 + yOff)
                                    // 侧卡随缩小被中间卡让出来，
                                    // 透明度跟同一进度，不单独淡
                                    .opacity(side == 0 ? 1
                                             : stylePickProgress)
                                    .zIndex(side == 0 ? 2 : 1)
                                    .allowsHitTesting(false)
                                Text(side == 0
                                     ? currentStyleName
                                     : styleName(side: side))
                                    .font(.system(size: 17,
                                                  weight: .semibold))
                                    .foregroundStyle(
                                        .white.opacity(
                                            side == 0 ? 1 : 0.85))
                                    .shadow(color: .black
                                                .opacity(0.45),
                                            radius: 6, y: 2)
                                    .position(
                                        // 侧卡名字写在露出的
                                        // 那截下方，不压中间卡
                                        x: side == 0 ? x
                                            : w / 2
                                                + CGFloat(side)
                                                    * (w / 2 - 46)
                                                + styleDragX,
                                        y: h / 2 + yOff
                                            + scale * h / 2 + 24)
                                    // 主题名随卡一起动、随进度
                                    // 出现，侧名离侧位越远越淡
                                    .opacity(stylePickProgress
                                        * (side == 0 ? 1
                                           : 1 - min(
                                               abs(abs(offset)
                                                   - spacing)
                                               / max(spacing
                                                     * 0.65, 1),
                                               1)))
                                    .zIndex(3)
                                    .allowsHitTesting(false)
                            }
                        } else {
                        // 当前卡片下方写主题名，贴着卡片底边，
                        // 拖动/换卡时跟着卡一起走
                        Text(currentStyleName)
                            .font(.system(size: 17,
                                          weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.45),
                                    radius: 6, y: 2)
                            .position(
                                x: max(screenWidth, 320) / 2
                                    + styleDragX,
                                y: styleNameY(
                                    scale: styleCenterScale))
                            .opacity(stylePickProgress)
                            .allowsHitTesting(false)
                        }
                    }
                    .frame(width: geo.size.width,
                           height: geo.size.height)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in
                                guard !styleExiting else { return }
                                // 只认横滑：明显竖滑不带动卡片，
                                // 免得误触把样式换掉
                                let dx = v.translation.width
                                let dy = v.translation.height
                                guard abs(dx) >= abs(dy) * 0.8
                                        || abs(dx) >= 24
                                else { return }
                                // 从 0 连续跟手：扣掉 4pt 滞回
                                // 但不跳变（以前满 12 才动、
                                // 一动跳 12，就是不自然的来源），
                                // 拉远平滑加阻力不封顶硬停
                                let eff = (dx > 0 ? 1 : -1)
                                    * max(abs(dx) - 4, 0)
                                styleDragX = styleRubberBand(eff)
                            }
                            .onEnded { v in
                                let dx = v.translation.width
                                let dy = v.translation.height
                                // 点按：只点中间卡才回全屏，
                                // 点背后卡/背景不误触退出
                                if abs(dx) < 12, abs(dy) < 12 {
                                    let cardW = geo.size.width
                                        * styleCenterScale
                                    let cardH = geo.size.height
                                        * styleCenterScale
                                    let cx = geo.size.width / 2
                                        + styleDragX
                                    let cy = geo.size.height / 2
                                        + styleCardYOffset
                                    if abs(v.startLocation.x - cx)
                                        <= cardW / 2,
                                       abs(v.startLocation.y - cy)
                                        <= cardH / 2 + 48,
                                       !styleExiting {
                                        // 进来怎么缩、退出怎么长：
                                        // 同一进度原路返回，卡长回
                                        // 全屏、背景全程留着，长满
                                        // 了才撤背景/换回真页，
                                        // 起止帧不闪、背景不消失
                                        styleExiting = true
                                        styleEnterSeq += 1
                                        let seq = styleEnterSeq
                                        MorphFrameRateDriver.shared
                                            .run(seconds: 0.8)
                                        withAnimation(styleSpring) {
                                            stylePickProgress = 0
                                            styleDragX = 0
                                            // 竖屏恢复长按前那一页
                                            if !landscapeNow {
                                                showLyrics =
                                                    styleSavedLyrics
                                            }
                                        }
                                        Task { @MainActor in
                                            try? await Task.sleep(
                                                nanoseconds:
                                                    520_000_000)
                                            guard seq
                                                    == styleEnterSeq,
                                                  stylePicking,
                                                  styleExiting
                                            else { return }
                                            stylePicking = false
                                            styleBackdropShown = false
                                            styleExiting = false
                                        }
                                        scheduleImmersive()
                                    }
                                    return
                                }
                                guard !styleExiting else { return }
                                // 手指速度由动量投影反推，松手
                                // 弹簧继承它，不在松手那帧顿住
                                let velocity =
                                    (v.predictedEndTranslation.width
                                     - dx) * 4
                                guard abs(dx) > abs(dy) else {
                                    withAnimation(
                                        styleReleaseAnimation(
                                            velocity: velocity,
                                            distance: -styleDragX)) {
                                        styleDragX = 0
                                    }
                                    return
                                }
                                let predicted =
                                    v.predictedEndTranslation.width
                                // 拖够 48 或快速轻甩按动量投影换卡
                                let shouldSwitch = abs(dx) >= 48
                                    || (abs(dx) >= 18
                                        && abs(predicted) >= 160
                                        && (predicted > 0)
                                            == (dx > 0))
                                if shouldSwitch {
                                    // 迎面那张侧卡就是新样式：
                                    // 换上后让中间卡从它刚才的
                                    // 位置滑进中心，老卡同时退
                                    // 到另一边，不在原地硬切
                                    let side: CGFloat =
                                        dx < 0 ? 1 : -1
                                    switchStyle(dir: dx)
                                    var reset = Transaction()
                                    reset.animation = nil
                                    withTransaction(reset) {
                                        styleDragX = side
                                            * styleCardSpacing
                                            + styleDragX
                                    }
                                }
                                MorphFrameRateDriver.shared
                                    .run(seconds: 0.7)
                                withAnimation(
                                    styleReleaseAnimation(
                                        velocity: velocity,
                                        distance: -styleDragX)) {
                                    styleDragX = 0
                                }
                            })
                }
                // 不整层淡入淡出：卡和名字各自随进度走，
                // 整层淡就是双影
            }
        }
         .overlay { favPopOverlay }
        .overlay {
            if showVinylShelf {
                VinylShelfView(onPick: { song in
                    // 选中专辑展开列表选歌，播了自然过渡回播放器
                    withAnimation(.spring(response: 0.5,
                                          dampingFraction: 0.88)) {
                        showVinylShelf = false
                    }
                    openQueueAlbum(song)
                }, onClose: {
                    withAnimation(.spring(response: 0.5,
                                          dampingFraction: 0.88)) {
                        showVinylShelf = false
                    }
                })
                .environmentObject(state)
                .environmentObject(player)
                .environmentObject(player.clock)
                .transition(.move(edge: .bottom)
                    .combined(with: .opacity))
            }
        }
        .overlay {
            if let album = vinylAlbum {
                ZStack {
                    Color.black.opacity(0.45)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.spring(response: 0.5,
                                                  dampingFraction: 0.88)) {
                                vinylAlbum = nil
                            }
                        }
                    VinylAlbumListView(album: album, onClose: {
                        withAnimation(.spring(response: 0.5,
                                              dampingFraction: 0.88)) {
                            vinylAlbum = nil
                        }
                    })
                    .environmentObject(state)
                    .environmentObject(player)
                    .environmentObject(player.clock)
                    .ignoresSafeArea()
                }
                .transition(.scale(scale: 0.72, anchor: .center)
                    .combined(with: .opacity))
            }
        }
        .gesture(
            DragGesture(minimumDistance: 24)
                .onChanged { v in
                    do {
                        // 滑起来了（切歌/下滑收起）就取消等双击，
                        // 松手那下不切歌词（照网页 coverSuppressClick）
                        cancelCoverTapPending()
                        scheduleImmersive()
                        let dx = v.translation.width
                        let dy = v.translation.height
                        if abs(dx) > abs(dy) * 1.15 {
                            // 横向：封面无极跟手一比一，
                            // 一直拉一直走，不打折不封顶。
                            // 拖动途中就备好目标封面大图，
                            // 切过去进来不现解码卡一下
                            prewarmAdjacentCover(dir: dx < 0 ? -1 : 1)
                            coverDragX = dx
                            if flyVisible, !bottomSlide {
                                morphSettleBack()
                            } else {
                                dragDown = 0
                            }
                        } else {
                            coverDragX = 0
                            // 纵向下滑：封面跟手往迷你控件飞（照
                            // 网页 paintDrag），整页由同一进度算；
                            // 上滑页面不动，松手开列表
                            if dy > 0 {
                                morphDrag(dy: dy)
                            } else if flyVisible, !bottomSlide {
                                morphSettleBack()
                            } else {
                                dragDown = 0
                            }
                        }
                    }
                }
                .onEnded { v in
                    let dx = v.translation.width
                    let dy = v.translation.height
                    if (abs(dx) >= 46
                        || abs(v.predictedEndTranslation.width) >= 140),
                       abs(dx) > abs(dy) {
                        // 左滑下一首、右滑上一首（上一首不看播了几秒）；
                        // 快速轻甩按动量投影也切，不用拖满 46
                        // 沉浸时直接切，不唤醒控件
                        if !immersive { pokeImmersive() }
                        switchCover(dir: dx < 0 ? -1 : 1,
                                    forcePrevious: true)
                    } else if dy <= -56, abs(dy) > abs(dx) {
                        // 上滑直接开列表，沉浸时不先唤醒；
                        // 唱片样式上滑视角上移进专辑架选歌
                        if !immersive { pokeImmersive() }
                        coverDragX = 0
                        dragDown = 0
                        if vinyl, vinylAlbum == nil {
                            withAnimation(.spring(response: 0.4,
                                                  dampingFraction: 0.88)) {
                                showVinylShelf = true
                            }
                        } else {
                            showQueue = true
                        }
                    } else if (dy > 80 || v.predictedEndTranslation.height > 220),
                              abs(dy) > abs(dx) {
                        closePlayer()
                    } else {
                        // 没拖够：封面从当前进度顺滑飞回大图
                        morphSettleBack()
                    }
                },
            including: (closing || showLyrics || stylePicking || (landscapeNow && state.landStyle != "跟随")) ? .none : .all
        )
        .sheet(isPresented: $showQueue) {
            NavigationStack {
                // 列表铺满整页，底部模式按钮悬浮玻璃盖在上面：
                // 歌曲滚到按钮后面、透过玻璃看得见，不在按钮
                // 上方截断。列表底留够空，最后一首能滚到按钮上方。
                ScrollViewReader { proxy in
                ScrollView {
                    // 随机播放列表摆打乱顺序，顺序播放回默认排序；
                    // 点歌按打乱顺序对应的原下标跳。切模式不整单
                    // 一次全画：先摆当前歌附近，滚动提前补，
                    // 后台静默依次补完（见 QueueWindowList）。
                    QueueWindowList(
                        songs: player.queue,
                        order: player.queueOrder,
                        currentPos: player.queueOrder
                            .firstIndex(of: player.index) ?? 0,
                        version: player.queueOrderVersion,
                        onTapIndex: { i in
                            let order = player.queueOrder
                            if order.indices.contains(i) {
                                player.jump(to: order[i])
                            }
                            showQueue = false
                        },
                        onOrderReset: {
                            scrollQueueToCurrent(proxy)
                        })
                        .padding(.horizontal, 16).padding(.top, 12)
                        .padding(.bottom, 84)
                }
                .background(G.bg)
                .overlay(alignment: .bottomTrailing) {
                    // 定位小圆：滚远了点一下回正在播那首
                    LocateCurrentButton {
                        let order = player.queueOrder
                        if let pos = order.firstIndex(
                            of: player.index) {
                            withAnimation(.easeInOut(duration: 0.35)) {
                                proxy.scrollTo(pos, anchor: .center)
                            }
                        }
                    }
                    .padding(.trailing, 16)
                    // 高一点，和下面模式按钮留开，不重叠；
                    // 右边和模式按钮右边缘对齐
                    .padding(.bottom, 84)
                }
                .overlay(alignment: .bottom) {
                    // 播放模式在播放列表底部悬浮（照网页位置），
                    // 系统真玻璃，播放页控件栏不放模式键；
                    // 模式旁三点更多：定时关闭、音质、收藏、艺人、专辑、分享
                    HStack(alignment: .center, spacing: 10) {
                        Button {
                            player.cycleMode()
                        } label: {
                            Text(player.mode.rawValue)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(G.ink)
                                // 玻璃按钮自带上下内边距：内高 32
                                // 加内边距正好 48，和更多按钮一样高
                                .frame(maxWidth: .infinity).frame(height: 32)
                        }
                        .systemGlassButton()
                        .frame(height: 48)
                        // 更多用系统原生 UIMenu（UIKit），不用
                        // SwiftUI Menu：SwiftUI 菜单内容跟着
                        // 页面重画反复重建，打开/进二级时
                        // 文字重影闪烁（她视频里那样）。原生
                        // 菜单只在快照变了才重建，打开期间
                        // 文字不动。音质/定时是折叠二级，
                        // 点开才展开，不平铺（平铺太高要滚，
                        // 滚动时玻璃菜单文字也重影）。
                        QueueMoreButton(
                            snapshot: "\(player.current?.key ?? "-")"
                                + "|\(state.audioQuality)"
                                + "|\(player.sleepDeadline?.timeIntervalSince1970 ?? 0)",
                            makeMenu: { queueMoreMenu() })
                            .frame(width: 48, height: 48)
                    }
                    // 模式和更多两个一起往下一点（她截图定的），
                    // 定位小圆位置不动、和它们不重叠
                    .padding(.horizontal, 16).padding(.bottom, 2)
                }
                .navigationTitle("播放列表").navigationBarTitleDisplayMode(.inline)
                // 打开定位当前歌居中，上一首下一首都能看到；
                // 切模式顺序变了，由列表重摆好附近后回调定位
                .onAppear {
                    // 下一帧就定位当前歌，不等 80 毫秒先露空白
                    DispatchQueue.main.async {
                        scrollQueueToCurrent(proxy)
                    }
                }
                }
            }
            .environmentObject(state).environmentObject(player)
            .environmentObject(player.clock)
            .presentationDetents([.medium, .large])
            .modifier(SheetTopCornerRadius(radius: 32))
        }
        .sheet(item: $queueArtist) { artist in
            NavigationStack {
                ArtistView(artist: artist,
                           showPlayer: .constant(true))
            }
            .environmentObject(state).environmentObject(player)
            .environmentObject(player.clock)
        }
        .sheet(item: $queueAlbum) { album in
            NavigationStack {
                if state.playerStyle == "唱片" {
                    VinylAlbumListView(album: album)
                } else {
                    AlbumDetailView(album: album,
                                    showPlayer: .constant(true))
                }
            }
            .environmentObject(state).environmentObject(player)
            .environmentObject(player.clock)
        }
        .sheet(item: $queueFavSong) { song in
            FavoritePlaylistPicker(song: song)
                .environmentObject(state)
        }
    }

    /// 更多里查看艺人：按当前歌歌手名查真艺人页
    private func openQueueArtist(_ song: Song) {
        let name = song.artist.split(separator: "/").first
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            ?? song.artist
        Task { @MainActor in
            let hits = await API.searchArtists(name)
            if let hit = hits.first(where: {
                API.normalizeName($0.name)
                    == API.normalizeName(name)
            }) ?? hits.first {
                showQueue = false
                queueArtist = hit
            } else {
                state.showToast("没找到艺人")
            }
        }
    }

    /// 定时关闭哪一档正生效：更多菜单打勾用
    private func sleepSelected(_ minutes: Int) -> Bool {
        guard let d = player.sleepDeadline else { return false }
        return abs(d.timeIntervalSinceNow
                   - Double(minutes * 60)) < 90
    }

    /// 播放列表更多菜单（原生 UIMenu，折叠二级）：
    /// 分享/查看专辑/查看艺人/收藏到歌单/音质选择/定时关闭。
    /// 不放三种播放模式，模式点旁边按钮切换。
    private func queueMoreMenu() -> UIMenu {
        var items: [UIMenuElement] = []
        if let song = player.current {
            items.append(UIAction(title: "分享") { _ in
                // 等菜单收完再弹分享面板，两个动画不叠
                DispatchQueue.main.asyncAfter(
                    deadline: .now() + 0.4) {
                    presentSongShare(song)
                }
            })
            items.append(UIAction(title: "查看专辑") { _ in
                openQueueAlbum(song)
            })
            items.append(UIAction(title: "查看艺人") { _ in
                openQueueArtist(song)
            })
            let queueBinding = $showQueue
            let favBinding = $queueFavSong
            items.append(UIAction(title: "收藏到歌单") { _ in
                // 先收播放列表，菜单收完再摆收藏弹窗
                queueBinding.wrappedValue = false
                DispatchQueue.main.asyncAfter(
                    deadline: .now() + 0.4) {
                    favBinding.wrappedValue = song
                }
            })
        }
        let qualityItems: [UIMenuElement] =
            AudioQuality.allCases.map { q in
                UIAction(
                    title: q.rawValue,
                    state: state.audioQuality == q.rawValue
                        ? .on : .off) { _ in
                    state.audioQuality = q.rawValue
                    state.persist()
                    API.clearSourceCaches()
                    state.showToast("音质：\(q.rawValue)")
                }
            }
        items.append(UIMenu(title: "音质选择",
                            children: qualityItems))
        var sleepItems: [UIMenuElement] =
            [10, 15, 30, 45, 60].map { min in
                UIAction(
                    title: "\(min) 分钟后",
                    state: sleepSelected(min) ? .on : .off) { _ in
                    player.setSleepTimer(minutes: min)
                    state.showToast("\(min) 分钟后暂停")
                }
            }
        if player.sleepDeadline != nil {
            sleepItems.append(UIAction(
                title: "取消定时",
                attributes: .destructive) { _ in
                player.setSleepTimer(minutes: nil)
                state.showToast("已取消定时")
            })
        }
        items.append(UIMenu(title: "定时关闭",
                            children: sleepItems))
        return UIMenu(title: "", children: items)
    }

    /// 更多里查看专辑：直接跳这首歌所在的那张专辑，
    /// 不摆艺人的专辑列表让她自己找
    private func openQueueAlbum(_ song: Song) {
        Task { @MainActor in
            if let album = await resolveSongAlbum(song) {
                showQueue = false
                if vinyl {
                    withAnimation(.spring(response: 0.4,
                                          dampingFraction: 0.86)) {
                        vinylAlbum = album
                    }
                } else {
                    queueAlbum = album
                }
            } else {
                state.showToast("没找到专辑")
            }
        }
    }

    /// 播放列表定位当前歌：按当前摆的顺序找位置，滚到居中，
    /// 上一首下一首都能看到。没摆到的地方有等高空位顶着，
    /// 总高度一开始就准，一次滚到位，不再补滚抢用户滑动。
    private func scrollQueueToCurrent(_ proxy: ScrollViewProxy) {
        let order = player.queueOrder
        guard let pos = order.firstIndex(of: player.index) else { return }
        var transaction = Transaction()
        transaction.animation = nil
        withTransaction(transaction) {
            proxy.scrollTo(pos, anchor: .center)
        }
    }

    /// 横屏照网页：左封面、右歌词同屏，歌名在右列左下，进度条贴底。
    /// 经典：封面在左半屏正中，收藏/播放键在歌名行右边，进度条整行铺满贴底边。
    /// 横屏不要播放列表键（照网页，竖屏保留）。
    /// 极简：清晰封面贴左、上、下（方形高=屏高）往右渐隐，进度条只在右半屏，
    /// 右下只有一个大播放键。
    /// 当前句锚点离歌词区顶边的距离：屏高 46% 减歌词区顶。
    /// 沉浸时歌词区往下延、高度变了，这个距离不变，当前句
    /// 和每行淡出都原地不动，下方多露几行（照网页按屏幕算）。
    private func lyricAnchorOffset(_ geo: GeometryProxy,
                                   landscape: Bool) -> CGFloat {
        let top = landscape ? 6 + layoutSafeInsets(geo).top
            : layoutSafeInsets(geo).top + 54
        return max((screenHeight > 0 ? screenHeight : geo.size.height) * 0.46 - top, 0)
    }

    /// 当前句锚点照网页：屏高 46% 处，不在歌词区正中。
    /// 换算成歌词区内的比例给 scrollTo 用。
    private func lyricAnchorY(_ geo: GeometryProxy, landscape: Bool) -> CGFloat {
        let h = screenHeight > 0 ? screenHeight : geo.size.height
        let top: CGFloat
        let reserved: CGFloat
        if landscape {
            top = 6 + layoutSafeInsets(geo).top
            // 歌词区底：经典歌名行 38 + 行距 6 + 进度 46；
            // 极简歌名行 38 + 行距 6 + 进度 40 + 底距
            // 2 + max(底部安全区, 18)（照网页 padding-bottom）。
            // 经典歌词平时往下延 44、沉浸延 78，锚点仍按屏高 46% 算。
            reserved = minimal
                ? 38 + 6 + 40 + 2 + max(layoutSafeInsets(geo).bottom, 18)
                : (immersive ? 12 : 46)
        } else {
            top = layoutSafeInsets(geo).top + 54
            reserved = minimal ? 84 : (immersive ? 32 : 134 + 14)
        }
        // 横屏极简的 reserved 已含底部安全区，不再重复减，
        // 不然歌词区高度算矮、当前句锚点往下偏。
        let viewH = max(h - top - reserved
                        - (landscape && minimal ? 0 : layoutSafeInsets(geo).bottom), 1)
        let y = (h * 0.46 - top) / viewH
        return min(max(y, 0.1), 0.9)
    }

    /// 播放页背景遮罩：底色 + 封面虚化 + 渐变，正好一屏高。
    /// 单独一层钉死铺满，不跟内容缩放/下移，只变透明，
    /// 边角不进屏幕；关闭后不残留。经典/极简共用。
    @ViewBuilder
    private func backdropLayer(song: Song, w: CGFloat,
                               h: CGFloat) -> some View {
        // 虚化背景只用 240 小图：放大后本来就糊，
        // 360 图整屏虚化合成贵一倍，样子看不出差
        SongCoverImage(song: song,
                       size: 240,
                       cornerRadius: 0, onDark: true,
                       maxPixelCap: 320, minPixel: 240)
            .blur(radius: minimal ? 26 : 18)
            .drawingGroup()
            .id(song.key)
            .scaleEffect(max(w, h) * 1.15 / 240)
            .frame(width: w, height: h)
            .clipped()
    }

    private func transitionBackdrop() {
        let new = player.current
        guard new?.key != backdropSong?.key else { return }
        // 上一层已经淡过一半就拿它打底，连切时
        // 不从旧色跳回去；没过一半保留原底色
        if backdropFade > 0.5 {
            backdropOldSong = backdropSong
        }
        backdropTask?.cancel()
        // 换层和归零不带动画：连切时上一段淡化还没完，
        // 带动画归零会让背景先跳一下再淡
        var reset = Transaction()
        reset.animation = nil
        withTransaction(reset) {
            backdropSong = new
            backdropFade = 0
        }
        withAnimation(.timingCurve(0.3, 0, 0.2, 1, duration: 4.2)) {
            backdropFade = 1
        }
        backdropTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_600_000_000)
            guard !Task.isCancelled else { return }
            backdropOldSong = nil
        }
    }

    @ViewBuilder
    private var playerBackdrop: some View {
        GeometryReader { g in
            let w = screenWidth > 0 ? screenWidth : g.size.width
            let h = screenHeight > 0 ? screenHeight : g.size.height
            ZStack {
                (vinyl ? Color.black
                       : minimal ? Color(red: 0.08, green: 0.09, blue: 0.11)
                         : Color(red: 0.17, green: 0.18, blue: 0.21))
                if !vinyl {
                    // 背景只用小图虚化，不拿原图大图虚化（爆内存闪退）
                    // 固定小尺寸虚化。切歌双层交叉淡入：旧背景
                    // 留着打底，新背景 4.2 秒慢慢盖上，新图没
                    // 下好时旧虚化透出来，不闪黑屏
                    if let old = backdropOldSong, !old.cover.isEmpty {
                        // 旧层随新层淡入同步淡出：以前两层
                        // 都摆满透明度叠着，结束撤旧层时
                        // 画面突然暗一下（结尾闪）；现在旧层
                        // 淡到 0 才撤，撤不撤都一样
                        backdropLayer(song: old, w: w, h: h)
                            .opacity((minimal ? 0.75 : 0.6)
                                     * (1 - backdropFade))
                    }
                    if let song = backdropSong, !song.cover.isEmpty {
                        backdropLayer(song: song, w: w, h: h)
                            .opacity((minimal ? 0.75 : 0.6)
                                     * backdropFade)
                    }
                    if backdropSong == nil,
                       let song = player.current,
                       !song.cover.isEmpty {
                        backdropLayer(song: song, w: w, h: h)
                            .opacity(minimal ? 0.75 : 0.6)
                    }
                    // 极简过渡拉长多段缓曲线，封面边融进背景
                    // 不出一道线；经典照旧三段
                    LinearGradient(stops: minimal
                        ? [.init(color: .black.opacity(0.04), location: 0),
                           .init(color: .black.opacity(0.10), location: 0.22),
                           .init(color: .black.opacity(0.20), location: 0.45),
                           .init(color: .black.opacity(0.34), location: 0.68),
                           .init(color: .black.opacity(0.50), location: 0.86),
                           .init(color: .black.opacity(0.62), location: 1)]
                        : [.init(color: .black.opacity(0.12), location: 0),
                           .init(color: .black.opacity(0.28), location: 0.5),
                           .init(color: .black.opacity(0.58), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
            // 横屏背景往四边多铺 32：多铺的框左上对齐，
            // 再往左上挪 32，四边才都盖过屏边。以前只
            // 加大不挪，多铺的全在右下，左边上边露一条
            // 背后 UI。竖屏正好一屏，不挪。
            .frame(width: landscapeNow ? w + 64 : w,
                   height: landscapeNow ? h + 64 : h)
            .clipped()
            .offset(x: landscapeNow ? -32 : 0,
                    y: landscapeNow ? -32 : 0)
            .allowsHitTesting(false)
        }
        .onChange(of: player.current?.key) { _ in
            transitionBackdrop()
        }
        .task(id: player.current?.key) {
            // 动画落稳后空闲时把上一首/下一首封面大图
            // 都备好：左右切进来直接摆，不现下现解。
            // 以前切歌那一刻才备，160 毫秒根本备不完
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard !Task.isCancelled else { return }
            coverPrewarmSongs.removeAll {
                $0.key == player.current?.key
            }
            prewarmAdjacentCover(dir: -1)
            prewarmAdjacentCover(dir: 1)
        }
        // 不 ignoresSafeArea 往屏外扩：扩出去的那截下拉时
        // 还盖在顶上，就是之前背后黑屏的来源。正好一屏，
        // 跟整页一起走、一起淡。横屏多铺的那截随整页
        // 一起淡出关闭，不残留。
    }

    @ViewBuilder
    private func landscapePlayer(_ geo: GeometryProxy) -> some View {
        if minimal {
            minimalLandscapePlayer(geo)
        } else {
            classicLandscapePlayer(geo)
        }
    }

    /// 极简横屏照网页网格数值绝对定位，不走流式布局：
    /// 以前和经典共用 VStack 流式排，歌词滚动区高度一塌，
    /// 歌名就被顶到屏幕中部、和进度条之间空一大截，暂停键
    /// 也贴到右下角；歌词整列滚动锚点在横屏矮屏上又容易把
    /// 当前句滚出可视区，只剩上一句虚化在顶上。
    /// 现在每块位置按屏宽高算死：封面贴左方形渐隐，右列
    /// 歌词（和经典一样多行整列、当前句居中）/歌名/进度，播放键盒
    /// 56、离右 16、盒底离屏底 34，进度只在右半屏、
    /// 左端屏幕中间、右端离屏右 20、线离屏底底距+2。
    @ViewBuilder
    private func minimalLandscapePlayer(_ geo: GeometryProxy) -> some View {
        let w = screenWidth > 0 ? screenWidth : geo.size.width
        let h = screenHeight > 0 ? screenHeight : geo.size.height
        // 整页 ignoresSafeArea，geo 报的安全区是 0，必须读窗口
        // 真安全区，不然左右留边算少、右列往屏外偏。
        let safe = layoutSafeInsets(geo)
        let insetL = max(56, 22 + safe.leading)
        let insetR = max(56, 22 + safe.trailing)
        let bottomPad = 2 + max(safe.bottom, 18)
        // 网页网格：列 0.92fr/1.08fr、列距 22；行 歌词1fr/歌名38/
        // 进度40、行距 6、顶距 6+安全区、底距 bottomPad。
        // 右列宽度算死：右缘钉在 w-insetR，歌词/歌名宽度都
        // 从这个右缘往回减，长句只能在列内换行，不许出屏。
        let innerW = max(w - insetL - insetR - 22, 0)
        let leftW = innerW * 0.46
        let rightX = insetL + leftW + 22
        let rightW = max(w - insetR - rightX, 0)
        let progressTop = h - bottomPad - 40
        let titleTop = progressTop - 6 - 38
        let lyricsTop = 6 + safe.top
        // 歌词区底边延到进度条顶，和经典横屏一样高、一样多行，
        // 下方几行在歌名行后面渐隐（LyricsView 上下渐隐带）；
        // 当前句锚在屏高正中
        let lyricsBottom = progressTop
        ZStack(alignment: .topLeading) {
            if let song = player.current {
                PlayerCover(song: song, size: h, cornerRadius: 0)
                    .frame(width: h, height: h)
                    .offset(x: coverDragX)
                    // 量位置挂在 offset 后面：挂前面量到的是
                    // 没位移的框，收回第一帧就跳一截
                    .background {
                        coverFrameReporter(expected: h, screenW: w, screenH: h)
                    }
                    .mask {
                        LinearGradient(stops: [
                            .init(color: .black, location: 0.44),
                            .init(color: .black.opacity(0.92), location: 0.56),
                            .init(color: .black.opacity(0.76), location: 0.67),
                            .init(color: .black.opacity(0.55), location: 0.77),
                            .init(color: .black.opacity(0.34), location: 0.86),
                            .init(color: .black.opacity(0.16), location: 0.93),
                            .init(color: .black.opacity(0.05), location: 0.97),
                            .init(color: .clear, location: 1),
                        ], startPoint: .leading, endPoint: .trailing)
                    }
                    .opacity(coverHiddenForFly ? 0 : 1)
                    .allowsHitTesting(false)
            }
            // 左半屏空白：点按唤醒/重新计时，左右滑切歌走外层手势
            Color.clear
                .frame(width: rightX, height: h)
                .contentShape(Rectangle())
                .onTapGesture {
                    if immersive { wakeImmersive() } else { pokeImmersive() }
                }
            // 歌词：和经典横屏一样多行整列滚动，当前句居中，
            // 不再只显示两句（竖屏极简两句规矩不动）。
            // LyricsView 自带左距 14、右距 12，所以这里给整列宽，
            // 左缘对齐右列左缘，文字位置和以前一致、不出屏。
            // 当前句锚在屏高正中：anchorY 换算成区内比例，
            // 淡出锚点同步取屏高一半离区顶的距离；
            // 沉浸时区高不变，当前句原地不动。
            LyricsView(minimal: true, landscape: true,
                       screenHeight: h,
                       anchorY: min(max((h / 2 - lyricsTop)
                                        / max(lyricsBottom - lyricsTop, 1),
                                        0.1), 0.9),
                       anchorOffset: max(h / 2 - lyricsTop, 0),
                       immersive: immersive,
                       onInteract: { pokeImmersive() },
                       onBlankTap: {
                           if immersive { wakeImmersive() }
                           else { pokeImmersive() }
                       })
                .frame(width: rightW,
                       height: max(lyricsBottom - lyricsTop, 0))
                .clipped()
                .offset(x: rightX, y: lyricsTop)
            // 歌名行：左距 18、给右下播放键留 88，行高 38，
            // 歌名 16/行高20、歌手 12/行高16
            HStack(alignment: .center, spacing: 6) {
                titleBlock(size: 16, sub: 12, titleLine: 20, subLine: 16,
                           spacing: 2)
                if (!player.message.isEmpty
                    || player.loading), !immersive {
                    Text(player.message.isEmpty
                         ? "加载中" : player.message)
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.72))
                }
            }
            // 歌名右缘离播放键盒左缘至少留 16，不压控件
            .frame(width: max(min(rightW - 18 - 88,
                                  w - 16 - 56 - 16 - (rightX + 18)), 0),
                   height: 38, alignment: .leading)
            .clipped()
            .offset(x: rightX + 18, y: titleTop)
            .opacity(immersive ? 0 : 1)
            .allowsHitTesting(!immersive)
            // 进度条只在右半屏：左端屏幕中间、右端离屏右 20，
            // 高 40、线 4、线底离进度区底 2
            progressBar(height: 40, line: 4, bottomPad: 2)
                .frame(width: max(w / 2 - 20, 0), height: 40)
                .offset(x: w / 2, y: progressTop)
                .opacity(immersive ? 0 : 1)
                .allowsHitTesting(!immersive)
            // 译：右上角和播放键同列，盒 56、离右 16、
            // 顶距 10+顶部安全区，无框关细开粗
            if hasTranslation {
                Button {
                    pokeImmersive()
                    player.showTranslation.toggle()
                } label: {
                    Text("译")
                        .font(.system(size: 22,
                                      weight: player.showTranslation ? .heavy : .light))
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("歌词翻译")
                .offset(x: w - 16 - 56, y: 10 + layoutSafeInsets(geo).top)
                .opacity(immersive ? 0 : 1)
                .allowsHitTesting(!immersive)
            }
            // 播放键：盒 56x56、图标 48、离右 16、盒底离屏底 34，
            // 在进度线之上不压线；沉浸时留着能按，不唤醒
            Button {
                if !immersive { pokeImmersive() }
                player.toggle()
            } label: {
                PlayPauseIcon(isPlaying: player.isPlaying, size: 48)
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .contentShape(Rectangle())
            }
            .buttonStyle(RelayPressStyle())
            .offset(x: w - 16 - 56, y: h - 34 - 56)
        }
        // 必须钉左上：子视图全是 offset，ZStack 本身只有最宽
        // 子视图那么宽，frame 默认居中会把整块往右推两百多，
        // 右边歌词就截断出屏（真机截图就是这个）。
        .frame(width: w, height: h, alignment: .topLeading)
        .clipped()
    }

    @ViewBuilder
    private func classicLandscapePlayer(_ geo: GeometryProxy) -> some View {
        let w = screenWidth > 0 ? screenWidth : geo.size.width
        let h = screenHeight > 0 ? screenHeight : geo.size.height
        // 网页左右留边照 --land-inset-l/r：max(56, 22 + 安全区)。
        // 整页 ignoresSafeArea，geo 报的安全区全是 0，照它算
        // 左右恒 56，有灵动岛时左右各少留一截，封面列、歌词列、
        // 歌名整列往外偏进岛和圆角里，和“译”的真安全区位置
        // 对不上。改读窗口真安全区，和极简横屏同一套。
        let safe = layoutSafeInsets(geo)
        let insetL = max(56, 22 + safe.leading)
        let insetR = max(56, 22 + safe.trailing)
        // 极简横屏底距照网页：2 + max(底部安全区, 18)。
        // 进度行、歌名行、歌词区底边都按这个算，不写死 20。
        let minimalBottomPad = 2 + max(safe.bottom, 18)
        let leftW = max((w - insetL - insetR - 22) * 0.46, 0)
        ZStack(alignment: .topLeading) {
            if minimal, let song = player.current {
                PlayerCover(song: song, size: h, cornerRadius: 0)
                    .frame(width: h, height: h)
                    .offset(x: coverDragX)
                    .mask {
                        LinearGradient(stops: [
                            .init(color: .black, location: 0.52),
                            .init(color: .black.opacity(0.90), location: 0.63),
                            .init(color: .black.opacity(0.70), location: 0.73),
                            .init(color: .black.opacity(0.44), location: 0.82),
                            .init(color: .black.opacity(0.20), location: 0.90),
                            .init(color: .black.opacity(0.06), location: 0.96),
                            .init(color: .clear, location: 1),
                        ], startPoint: .leading, endPoint: .trailing)
                    }
                    .allowsHitTesting(false)
            }
            VStack(spacing: 6) {
                HStack(spacing: 22) {
                    // 左列：经典封面居中；极简封面已贴左铺满，这里只占位
                    Group {
                        if minimal {
                            Color.clear
                        } else if let song = player.current {
                            let side = min(300, w * 0.44, max(h - 132, 120))
                            // 封面后面不加遮罩/阴影板；往下挪 23，
                            // 中心落在左半屏上下正中（照网页）
                            PlayerCover(song: song, size: side,
                                        cornerRadius: 20)
                                .opacity(coverHiddenForFly ? 0 : 1)
                                .offset(x: coverDragX, y: 23 - safe.top / 2)
                                // 量位置时把下移量补回去（见
                                // coverFrameReporter）：不补，
                                // 量到的框比真封面高这一截，
                                // 回弹落偏高位、换手再跳下来
                                .background {
                                    coverFrameReporter(
                                        expected: side,
                                        screenW: w, screenH: h,
                                        yOffset: 23 - safe.top / 2)
                                }
                        } else {
                            Color.clear
                        }
                    }
                    .frame(width: leftW)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if immersive { wakeImmersive() } else { pokeImmersive() }
                    }

                    VStack(spacing: 6) {
                        LyricsView(minimal: minimal, landscape: true,
                                       screenHeight: h,
                                       anchorY: lyricAnchorY(geo, landscape: true),
                                       anchorOffset: lyricAnchorOffset(geo, landscape: true),
                                       immersive: immersive,
                                       onInteract: { pokeImmersive() },
                                       onBlankTap: {
                                           if immersive { wakeImmersive() }
                                           else { pokeImmersive() }
                                       })
                            .frame(maxHeight: .infinity)
                            // 经典横屏歌词平时延进歌名行 -44，
                            // 沉浸延到离屏底约 12（-78），照网页
                            .padding(.bottom, minimal ? 0 : (immersive ? -78 : -44))
                        // 歌名行高 38：经典歌名 14/行高 20、歌手 12/行高 16，
                        // 爱心盒 44x38 图标 30、播放盒 46x38 图标 34，
                        // 间距 6、整组离右列右缘 20，三者中心同一条线。
                        // 横屏不放播放列表键。极简歌名 16、播放键不在
                        // 这一行，单独钉右下（见下面 overlay）。
                        HStack(alignment: .center, spacing: 6) {
                            titleBlock(size: minimal ? 16 : 14, sub: 12,
                                       titleLine: 20,
                                       subLine: 16, spacing: 2)
                                .opacity(immersive ? 0 : 1)
                                .offset(y: immersive && minimal ? 10 : 0)
                            if (!player.message.isEmpty
                                || player.loading), !immersive {
                                Text(player.message.isEmpty
                                     ? "加载中" : player.message)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.white.opacity(0.72))
                            }
                            if !minimal {
                                if let song = player.current {
                                    Button {
                                        pokeImmersive()
                                        state.toggleFavorite(song)
                                    } label: {
                                        WebHeartIcon(on: state.isFavorite(song), size: 30)
                                            .foregroundStyle(.white)
                                            .frame(width: 44, height: 38)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(PressScaleStyle())
                                    .accessibilityLabel(state.isFavorite(song) ? "取消收藏" : "收藏这首歌")
                                }
                                Button { pokeImmersive(); player.toggle() } label: {
                                    PlayPauseIcon(isPlaying: player.isPlaying, size: 34)
                                        .foregroundStyle(.white)
                                        .frame(width: 46, height: 38)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(RelayPressStyle())
                            }
                        }
                        .buttonStyle(.plain)
                        .frame(height: 38)
                        .padding(.leading, 18)
                        .padding(.trailing, minimal ? 88 : 20)
                        .opacity(!minimal && immersive ? 0 : 1)
                        .allowsHitTesting(minimal || !immersive)
                    }
                }
                .padding(.leading, insetL)
                .padding(.trailing, insetR)

                if minimal {
                    // 进度条只在右半屏，左端收到屏幕中间，离底留一点
                    HStack(spacing: 0) {
                        Color.clear.frame(width: w / 2)
                        progressBar(height: 40, line: 4, bottomPad: 2)
                    }
                    .padding(.trailing, 20)
                    .padding(.bottom, minimalBottomPad)
                    .opacity(immersive ? 0 : 1)
                    .allowsHitTesting(!immersive)
                } else {
                    // 进度条整行铺满、贴屏幕底边；横屏沉浸封面和
                    // 歌词不动，歌名/爱心/播放/译只渐隐，进度条
                    // 渐隐并下退 14（照网页）
                    progressBar(height: 46, line: 6, bottomPad: 0)
                        .opacity(immersive ? 0 : 1)
                        .offset(y: immersive ? 14 : 0)
                        .allowsHitTesting(!immersive)
                }
            }
            .padding(.top, 6 + safe.top)
            .frame(width: w, height: h)

            // 横屏歌词同屏，“译”在右上角（照网页），无框、关细开粗
            if hasTranslation {
                HStack {
                    Spacer()
                    Button {
                        pokeImmersive()
                        player.showTranslation.toggle()
                    } label: {
                        Text("译")
                            .font(.system(size: 22,
                                          weight: player.showTranslation ? .heavy : .light))
                            .foregroundStyle(.white)
                            .frame(width: minimal ? 56 : 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("歌词翻译")
                }
                // 译字照网页横屏：离顶 10+顶部安全区；经典盒 44、
                // 离屏右 18+右侧安全区（让开状态栏电量，以前只留
                // 42，字压到电量上）；极简盒 56、离屏右 16，
                // 和右下播放键同列
                .padding(.top, 10 + layoutSafeInsets(geo).top)
                .padding(.trailing, minimal ? 16
                         : 18 + max(layoutSafeInsets(geo).trailing, 40))
                .opacity(immersive ? 0 : 1)
                .allowsHitTesting(!immersive)
            }

            // 极简横屏播放键单独钉右下：盒 56x56、图标 48、
            // 离屏右 16、盒底离屏底 34。沉浸时留着能按，不唤醒。
            if minimal {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button {
                            if !immersive { pokeImmersive() }
                            player.toggle()
                        } label: {
                            PlayPauseIcon(isPlaying: player.isPlaying, size: 48)
                                .foregroundStyle(.white)
                                .frame(width: 56, height: 56)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(RelayPressStyle())
                    }
                    .padding(.trailing, 16)
                    .padding(.bottom, 34)
                }
            }
        }
    }

    @ViewBuilder
    /// 歌名/歌手行高照网页写死，底边才和控件对得齐：
    /// 经典竖屏 15/21.25 + 2 + 12/16，极简竖屏 17/23.75 + 3 + 13/18，
    /// 经典横屏 14/20 + 2 + 12/16（整行 38），极简横屏 16/20 + 2 + 12/16
    /// （整行也是 38，照网页玻璃横屏行高；以前写 22.5，歌名在 38 行里偏下）。
    private func titleBlock(size: CGFloat, sub: CGFloat,
                            titleLine: CGFloat, subLine: CGFloat,
                            spacing: CGFloat) -> some View {
        if let song = player.current {
            VStack(alignment: .leading, spacing: spacing) {
                // 播放页信息不缩小字：字号固定，放不下横向滚动
                MiniMarqueeText(
                    text: song.title,
                    font: .system(size: size, weight: .bold),
                    color: .white, height: titleLine,
                    playing: player.isPlaying)
                MiniMarqueeText(
                    text: song.artist,
                    font: .system(size: sub),
                    color: .white.opacity(0.72), height: subLine,
                    playing: player.isPlaying)
            }
            .id(song.key)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 网页进度条：白色已播、半透明白未播，没有圆钮、没有时间字；拖动跳转。
    /// 单独一个小视图只观察进度时钟，进度变只刷这一条，不刷整个播放页。
    private func progressBar(height: CGFloat, line: CGFloat, bottomPad: CGFloat? = nil) -> some View {
        ProgressBarView(height: height, line: line,
                        bottomPad: bottomPad ?? (minimal ? 2 : 10)) {
            pokeImmersive()
            player.seek(to: $0)
        }
    }
}

struct ProgressBarView: View {
    @EnvironmentObject var clock: PlaybackClock
    let height: CGFloat
    let line: CGFloat
    let bottomPad: CGFloat
    let onSeek: (Double) -> Void
    @State private var scrubbing: Double? = nil
    // 照 Mof APK ElasticSeekBar：按下整条上抬 6（lift，
    // 弹簧阻尼 .55），线宽 2→4.5，手指处高斯鼓包
    // 高 7、sigma 26（bulge，阻尼 .4），圆钮 r 3.5→9
    // 并按拖动滞后拉伸。不是上下拉弯。
    @State private var grabbing = false
    @State private var lift: CGFloat = 0
    @State private var bulge: CGFloat = 0
    @State private var shownFrac: CGFloat = 0

    var body: some View {
        GeometryReader { g in
            let upper = max(clock.duration.isFinite ? clock.duration : 0, 1)
            let value = min(max(scrubbing ?? clock.time, 0), upper)
            let frac = CGFloat(value / upper)
            let baseY = g.size.height - bottomPad - line / 2
            Canvas { ctx, size in
                let y = baseY - 6 * lift
                let strokeW = 2 + 2.5 * lift
                // 两头小半圆：线端往里收，圆帽和圆钮光晕都
                // 留在画布内，不被遮罩/边缘切掉。固定内收
                // 12，抬升变粗时轨道长度不跳。
                let cap: CGFloat = 12
                let trackW = max(size.width - cap * 2, 1)
                let x = cap + trackW * frac
                let bump = 7 * bulge
                var path = Path()
                var played = Path()
                for i in 0...90 {
                    let px = cap + CGFloat(i) * trackW / 90
                    let d = (px - x) / 26
                    let py = y - exp(-d * d) * bump
                    if i == 0 { path.move(to: CGPoint(x: px, y: py)) }
                    else { path.addLine(to: CGPoint(x: px, y: py)) }
                    if px <= x {
                        if played.isEmpty {
                            played.move(to: CGPoint(x: px, y: py))
                        } else {
                            played.addLine(to: CGPoint(x: px, y: py))
                        }
                    }
                }
                // 已播末端也收成小半圆，不用裁剪切成方头
                if played.isEmpty {
                    played.move(to: CGPoint(x: cap, y: y))
                }
                played.addLine(to: CGPoint(x: x, y: y - bump))
                let style = StrokeStyle(lineWidth: strokeW,
                                        lineCap: .round,
                                        lineJoin: .round)
                ctx.stroke(path, with: .color(.white.opacity(0.25)),
                           style: style)
                ctx.stroke(played, with: .color(.white.opacity(0.9)),
                           style: style)
                // 圆钮：滞后拉伸成椭圆，带一圈光晕
                let lag = min(max((frac - shownFrac) * size.width,
                                  -30), 30)
                let r = 3.5 + 5.5 * lift
                let stretch = abs(lag) / 140 + 1
                let cy = y - bump
                if lift > 0.01 {
                    ctx.fill(Path(ellipseIn: CGRect(
                        x: x - r * 1.5, y: cy - r * 1.5,
                        width: r * 3, height: r * 3)),
                        with: .color(.white.opacity(lift * 0.18)))
                }
                ctx.fill(Path(ellipseIn: CGRect(
                    x: x - r * stretch + 0.15 * lag,
                    y: cy - r / min(stretch, 1.3),
                    width: 2 * r * stretch,
                    height: 2 * r / min(stretch, 1.3))),
                    with: .color(.white))
            }
            .allowsHitTesting(false)
            .overlay(alignment: .bottom) {
                Color.clear
                    .frame(height: 30)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in
                                if !grabbing {
                                    grabbing = true
                                    shownFrac = frac
                                    UIImpactFeedbackGenerator(style: .light)
                                        .impactOccurred()
                                    withAnimation(.spring(
                                        response: 0.38,
                                        dampingFraction: 0.86)) {
                                        lift = 1
                                    }
                                    withAnimation(.spring(
                                        response: 0.46,
                                        dampingFraction: 0.82)) {
                                        bulge = 1
                                    }
                                }
                                let f = min(max((v.location.x - 12) / max(g.size.width - 24, 1), 0), 1)
                                scrubbing = Double(f) * upper
                                // 直接跟手，不套弹簧追赶，拉动不抽搐
                                shownFrac = CGFloat(f)
                            }
                            .onEnded { _ in
                                if let s = scrubbing { onSeek(s); scrubbing = nil }
                                grabbing = false
                                withAnimation(.spring(
                                    response: 0.42,
                                    dampingFraction: 0.88)) {
                                    lift = 0
                                }
                                withAnimation(.spring(
                                    response: 0.5,
                                    dampingFraction: 0.85)) {
                                    bulge = 0
                                }
                            }
                    )
            }
        }
        .frame(height: height)
    }
}

/// 文字实际宽度布局：短句只占字那么宽，长句在给的宽度里折行。
/// 沉浸时靠它分清点字（跳转）和点字旁空白（唤醒）。
struct WrapWidthLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews,
                      cache: inout ()) -> CGSize {
        guard let v = subviews.first else { return .zero }
        let measured = v.sizeThatFits(proposal)
        // 长句钳在给的宽度里折行，不许把整列撑出屏外；超宽时
        // 必须按钳住的宽度重新量高，不然高度还是一行，字被
        // 截成省略号（极简长句截成 h... 就是这个）
        if let maxW = proposal.width, maxW.isFinite, measured.width > maxW {
            let wrapped = v.sizeThatFits(ProposedViewSize(width: maxW,
                                                          height: nil))
            return CGSize(width: maxW, height: wrapped.height)
        }
        return measured
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}


/// 唱片样式底图（黑胶唱机原图，内嵌）
enum VinylSceneImage {
    static let uiImage: UIImage? = {
        let b64 = [
        "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMU",
        "FRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQU",
        "FBQUFBQUFBT/wAARCAlgBDgDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUF",
        "BAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVW",
        "V1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi",
        "4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAEC",
        "AxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVm",
        "Z2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq",
        "8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD8qqKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKK",
        "KACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKUnd2oASiiigAooooAKKMUUAFFOVuKKAG0U7d9Kdu9hQBHRUm72FJv9APyoAZ",
        "RTlO3kinNNntQBHRTmfNJu9hQAlFLu9hRu9hQAlFLnPajdQAlFLu9hRu9hQAlFLu9hRu9hQAlFLuo3c8UAJRRRQAUUUUAFFFFABR",
        "RRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQA",
        "UUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUU",
        "AFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUA4oooAKKKKAClXpSUUAFFFFABRRRQAUu2kpd1ACUUUUAFFL70lABS47",
        "UD5qXrzQAUUn8VLQAUUe9IzZoAXPvSLSUUAB60UUUAFFFFABRRRQAUUUUAFBGKPpRQAUUUUAAGaKKKACiiigApdtJSk0AJRRS8Yo",
        "ASijvxRQAUUU7HtQA2ig9aKACiiigAooooAKKKKACilK80lABRRS/wANACUUUoHFACUUDrSnFACUUvGKOM0AJTuPamnrRQArdaSi",
        "l28e9ACUUUUAL96koooAKKKKACiiigAooooACMUUrc80lABS7aNtLQAm2kpWpKACiiigAooooAKKKKACiiigAooooAKKVqSgAooo",
        "oAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKK",
        "KKACiil20AJRRRQAUUUUAFFFFABRRS7aAEooooAXdSUu2koAKKKXbQAlLupAM0u2gBKKXbSUAGKKXdSUAFFKtJQAUq0baQjFABRi",
        "il3UAJRRRQAYNFLuo+9QAlKvWjbR93mgBT3puDSg5oJoASjFFFABilbpSZ4xRQAq0h60UUAKTxQtG2haAA/NQTR7UlABRQBmigAp",
        "VpKVaAD71JS520lABRmiigBd3HvSUUAZoAKKKKACjFFAOKADBpdpo3Uo6UANxzil20fxUtADT1pVozk0tACN1oWhutC0ADdaCaOp",
        "xSUAFFAGaKAFahaSigBeWpKM8YooAKKKKAFbpQtJRQAp+akpd1JQAoNJRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFF",
        "FABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFAC7",
        "aPWj+GhehoATFFFKRQAlFFFACkcUnHvRSrQAlB60HrRQAq0h60vrSUAL940cUN0oWgAA4pD1oPWlXrQAA0buPehqF6UAJSrRuoBo",
        "ANtHGaQ9aUnigA+7SUUUALu59qSilWgBKKD1owaACl4xQOOtH3jQAcUZApB1pd1ABu496M5NKOlIvWgA+7R96hqOMUAIOtKcUfdN",
        "G6gAA4pKdSN0oASl4xR60lACk0lLto20AHbJo4zRy1JQAq0uPak9aOWoAOMULSnpSLQAHFJSleaG6UAJRRSr0oASlWkooAD1pfvG",
        "gelBNABxSUvrSHrQAUq0ufeigBG60maKdn3oAbShuaWigBG60tFJuoAWkbrRu496SgAopVpKACiiigAooooAKKMGigApVpKKAA9a",
        "KKXdQAlFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABQOtFFACtSUUUAFFFFABRRRQAUUUUAFFFFABRRRQA",
        "UUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUoHFAC02nY9qTigBKdScYpM0AKRSUu7j3pKACiiigAopfejbQA",
        "lFKcUlABSrSUq0AJSr1o4o4zQAlGeMUvFHGKAEopSOKSgAopeMUdsigBKKUfNSHrQAUUvGKSgBdtLSL0paAEakpWpKAF20baN3PF",
        "G6gA28e9G2gtzR96gA696Sl4zS49qAG9TQRil+7RuoATPGKX+GkpdtAAtJS/dpPegApfvUlKDQAHgUH3NH3qQ9aAClXpSce9Lu9K",
        "AFpFpKKAF3UEUlOoAbRnjFB60UAFAOKKVaAEooPWigBVpKKKAF20NSZNKOetACUuMd6Q9aX7xoAAM96Sl+7SUALtpKUmkoAKKKKA",
        "CiiigAooooAKKKKAFJpKKKAClWkooAKMUUu7n2oAQjFFOpp60AFFFFABRRRQAUUUUAFFFFABRRRQAu00DjrS0UCuNPWilakoGFFF",
        "FABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAKOOtLSf",
        "eo28e9AC0UnQUA5oAOaSl3UbaAEwaKU5o/hoAG6UlOptABRRRQAUUUUAFL60lFABS8UbaNtAB9KSl20baAEHWlPPSkpfu0AKOlI1",
        "G6j+GgBKUelJRQArccUlLtpKAD2px6U2nUAIPlo+9SnvSe1ACYNLtNLSbufagBD1oHWil20AC0HNH8VLQAUUUm7n2oAGpaaetLu4",
        "96AFz70n3qFozjigA3UnWl20LQAc4pKdSbaAEopT8tJQAUUUUAFA60UUAK1JRRQAv3qSiigAoxRRQAYNFLzmkPWgApVo20lAC7uf",
        "akpdtJQAUv3aQHFFACk0lFFABRRRQAUUAZpSKAEopdtJQAYpWoXpSUAFFFFAAOtLupKKACjBop1ACD5aSl+9SUAFFFFABRRRQAUU",
        "UUAFFFFABRRRQA6iiigBp60UpNJQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFF",
        "GKKACiiigAooooAKKKKAClGKSigBfu0Z70lFADj0pFpaRaAEPWl3UHFIetAC7uPekzRijFAC/eNBxSUYNABRTh0ptABRRRQAvGaD",
        "ikxRQAq9KN1JS/doAN1A9aN3pRuoAN3PtQOetLSY70AIetLto5ahulACUvGKSigAPWlWkpVoAQ9aMmg9aMUAOVqQ4oWkPWgBQ3ND",
        "UBeaWgBtKG5oJobpQAE0L0pKVelAB1OaCQaG6UlAC+9JRS7efagABpKMGigBfvGlx7UjHPShaAF+7Sbufalz70jUADUlFFABRSnF",
        "C0AJS8YpD1ooAKKKMUALtpKKKACiigdaAFBo9zR64o5agAJpKXdR1zQAmaU8jNJRQAUUUUAFFFFABRRSk0AG70pKKKAF+8aQ9aKK",
        "ADNFFFABS8YpKKACilXrQ1ACUpNJSk0AC0h60oNJQAUUUUAFFFFABRRRQAUUUUAFFFFADs+9I1JRQAUUUUAFFFFABRRRQAUUUUAF",
        "FFFABRRRQAUUUUAFFFFABQOtFFABRRRQAUUUUAFFFFABRSgcUg60AOx7UhFL92kJoAWkIo3Gg5oASiiigAooooAKKKKACiil+7QA",
        "baNtG6lHSgBG6Ug60UUAB60UUUAL/FS02jNAC7efagtzS0jUAG6jbSUHrQAUv40lKBxQAmeMUUUUAFK3SkpfvGgBKKXikoAXbSUr",
        "dKSgBd3HvQ3SgDijOTQALSUp46UlABRRRQAuM80dutH8NHFACUUv3aSgBQeKPvUcUtADaKdj2pOM0AIBmlzjig8dKO2TQAlKtHGa",
        "MgUAG2jbz7UmTS7ufagBT3ptOpp60ALjbR+NDdKSgAooooAKAM0UUABGKKD1oHWgBdtJTse1JxQAhOaM8YpdtIetABQDil4xSDrQ",
        "AretJTse1JtoASl3UbaNtAXEopdvPtRtoANtJTqbQAUu2kpd3HvQAlFA60vFACUu2kPWigBVpD1pVpD1oAKKKKACiilI4oAQDNFF",
        "FABR1opVoASlIoIoJoAQDNFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUU",
        "AFFFFABRRRQAUUYpV60AJSgUfdpaACkalpG60AJRRRQAUUUUAFFFFABRRRQAUUUq0AKOlIc0bqN1AAtBzRzmloARqSlI96SgBV6U",
        "tJuo+7zQAtNPWjPOaXGeaAEooooAKKXbRtoAQHFLy1IRilB46UAJRRQBmgBV6UmKXO2j7vNAAPlo+9R96joKADdQDSUUALxSnpTa",
        "UGgBMGinUjUAJg0YNOpM5NACYNLzilooAbg0u3j3paQmgBaRqWk+9QAc4obpR0FBHvQAlGDSrQTQAfSkPWil+9QAmKOhpfajHegB",
        "KKXG6koAKKKKACiiigApV6UlKBQANSUuc8UbaABelJS7aNtACUv1o+7R940AJTlWiigAooooAKKKKACiiigVwpP4qWkJxQMU96bQ",
        "TmigAopdtIBmgApWo20nU0AL60lKflpKAFJ4pKKKACjFFGeMUAFFA60HrQArelA+WkpSaAD71H3TRupKAHU09aVaSgAooooAKKKK",
        "ACiiigAooooAKKKKAF3UnHvR70UAFKRxSUvBoASiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooHWgApdtH3TS0AFI1LRQA3",
        "POaUmkooAUHij7xpKKAFakoooAKKKKACiiigAooooAKMmil6CgAUZ60o7U2nUAFFFFACEUlOPSm0AFLy1Jil+7QAlL/DS009aACi",
        "ilWgAXrS0n8VLQAm00o7UbhRQA2ilakoAKVulH40g60AKDR96jbQ3SgA/ioaj7pox3oANtJ9KcOlGfegBN3HvQBxR96jdQAcGjIF",
        "DdKSgBw6UUnOKU9KACmnrSrS0AJ96j6UtFADaX7xpD1owaAFyBR96haWgBtKDR900tACdsmlpCvNJigBeM0HFJS7efagAI4pKMUU",
        "AFFFGKAFWj7tC0FeaAE+lLupKKAF+7Q3rSYpeaAEpV60mDSgUALRRRQAUUUUAFFFFABRRRQKwUhFLRQMTbSU6kagBaT6UmDRQAUf",
        "SiigApQOKSigApVpKKAA9aB1oooAVqAOKSl3ce9ABtpCMU6k3UAAAxSd+KOppW6UAJRRRigAooooAKKKKACiiigAooooAKKKKAF3",
        "ce9JRRQAAZpQKF60tACNSU6kIoASiiigAooooAKKKKACiiigAooooAKKKKACiiigBeo60lFFABml3UlFABRRRQAUUUUAFFFFABRR",
        "RQAUUUUAFFFKBxQAbaNtG7n2paAE20tFFAAe9J7UtNPWgBScUfeobpQDQAe1HUUdsmkHWgBdtIetOZqbQAu2kpW6UlAC7qB70lL9",
        "40ABHvSA4pfSkoAX7xpCMUDrStQAbaPu0cYpD1oAUGjG6kozQAu2jbQvWgmgBabTh0puaAFPy0lFFAC/w0LSDrSn5aADdS0gHFLQ",
        "AUM1FGPagBN1LRj2ooAQiloooAKTdS0nFABtoWjdRuoACaG6UlKeRmgBAcUu6kooAXbQq5oJoBoANtC9aUdKb9KAHUUm6jdQAlOp",
        "tOoAKKKKACiiigAooooFYKKKKBhRRRQK4UUUUDCiiigAooooFcKRqWjaKBjaKVutJQAUUU7HtQA2inY9qTbQAlKBSU7aKAE20baW",
        "igAz70m2looAQ8ClPSkbpQTQAbaPakyaKACiiigAooooAKKKKACiiigAooooAMUYpV6UtACAUtFFABQe9FI3WgBKKKKACiiigAoo",
        "ooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiil20AJRRRQAUUu2jbQAlFLtoxjmgBMGjBpd3PtS0AFFFJ96gA+8aG6UnQ0",
        "vbGaAEopdtDUAKelItLSHg0ADUg60UuMc0AG00mKOfel/hoAG9KPu0fd5pCc0AFKxz0pKKACil+9SUAFFFFABRRQOtACjjrSHrSk",
        "ZpKACiignNACg8UmKKVulACUUq0lADqQ/NRt496Pu0AJg06kJpKAHUgNBNJQA7PvRTaVaAFpvOfel3UbqAAZpaQGjdQAufeim0UA",
        "Ly1HtR/DR93mgAWkPWlBzRtoATBpR8tLSde9ABy1HQ4ozto+6aAEPWignNAGaAHUUm2loAKKKKACiiigAooooAKKKKACiiigAooo",
        "oAKKKKACiiigAooooARulJTqKAEWloooAKKKKBIKQClooGFFFFABRRRQAjUE0tIV5oASil+7SUAFFFFABRRRQAUUUUAFFFFABRRR",
        "QAU6m0A4oAdRTaXdQAbfWkPWl3UlABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUvFG2gBKKXb60bfSgBKKMUq0AJRmlK80",
        "fdoASinUUAFFFFABSN0paKAEWj7tLSFeaAFpFp3PvTVoADij71LRQAm6kpWpKAF3UlFKtAABxR96lpMYNABwKQ9aX71HLUABNC0c",
        "YoWgBD1ooPWjFACrSHrRRQAUq0lKtACHrS/dpD1pWoAN1H3qFpM0ALxRxmjnpQPloAOKWm0rUAHFG2haQ9aAHUUi9cUtADT1oHWi",
        "igBTijjFA+WjqKADjFANDccULQAfepKX71DelACUoHFA+WkPWgBeM0fdpT0pFoAP4aX71IV5paACiiigBPvGhaWigBp60UUUAFKv",
        "SkoxQA6ik3elLn3oAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooEwooooGFFFFABRRRQAUZ",
        "96KRqAEPWiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKVaQ9aAF+6aQnNOp",
        "DigBKdScYo/hoACM0ZxxQDS49qAE20tJ96g/LQArNRSfeo3c+1AC0UK1FABRSbuPejdQAbefajbRu59qWgAz70hNHHSjigBaQcml",
        "pFoAVmpN1IetFADj3pCKTJpe2TQAbaFpce1JkCgA6Cj2o9zSUALtoPAo3UlAC7aNtLSbqADbR260bqG6UAG2jbSUZNAC7aAaM5NB",
        "xQANRuoA4pO/FABRRRQAu3n2oOaN3HvRuoASlHIo4xSDrQAYop1JxQAL1pT3pP4qCaADbSUv8NJQAZpd1JRQAu2jbRuoBoAWkXrQ",
        "3WkoAU/WkpfrRtoAN1G6looATdR0FJRQAu6jdSUUALuoJpKKACl20lK3SgBAM0uccUlFABTqbS7qAFooz70UAFFFFABRRRQAUUUU",
        "CuFFFFAwooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigTCiiigYUjdaWkbrQAgGaVulANJmgAooooAKKKKACiiigA",
        "ooooAKKKKACiiigAooooAKKKKACigjFFABRRRQAUUUUAGDSj5aXdzQe9ACfeoC80ZxxR/DQAtFIDmjdQAN6UD5aWkJoAWj2pP4aS",
        "gBdvHvSe1KDSHrQAUuPalVaKAE5xQF5paKBXCm06igYHpTcU6igBuDRTqKAEWlox7UjUAKelItLRQAU3FOooARaCaNtJQArdKFo6",
        "CkoAUmjd6UbaF60AG00L0o/io3UALSEUtJzmgBMGnUhNJQA6mnrQTmigAHWnUmMHrSUAFFFHU0AKtH3qD8tH8NACe1FFFABRRRQA",
        "UUUrUAG00bTRuoBzQAD0pKVqSgAowaVaN1AA1JR1NLjHegBKVetDdaWgAooooAKKKKACiiigAooooATbS0UUAJtpKdQelADaVelJ",
        "RQArULSUAZoAcOlFJnHFLQJhRRRQMKKKKBMKKKKBhRRRQAUUUUAFFFFAmFFFFAwooooAKKKKACiiigAooooAKKKKACiiigAooooA",
        "KRutLSNQAlFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFKTxSUAFFFFABRRx70vsKAEzRRiigAoooxQAUUUUAOx7UUHpSLQAuPajHt",
        "RRQAn3aPc0tFAB96k4zS0UAJnBpKdTaAClXrRt4zQvSgBaKKKACiiigAooooAKKKKACkLc0tFAkJuo3UtFAxN3PtRu59qWigAoop",
        "GoAWk20lFAC/eoOKG6UlACr0paRelJigB1JxRytJQAobmgmkooAUDijikooAXbRxSUYNAAetFFL60AAHFH8VHLUlAC8Zob0pKKAA",
        "daXig5pMGgAooooAXIxR70lKM4oASlBAo3c+1DUABxSUq9KMZ60AJRTse1FADaOtLtpD1oAOhp1Np1ABRRTttAmNooooBBRRRQMK",
        "KTdz7UtABRRRQAUUUh6c0ADNmkoooAUjigGjdQtACUv3jRuob0oAOM0tJg5paACijPvRQKwUUUUDCiiigAooooAKKKKACiiigAoo",
        "ooAKKKKACiiigAooooAKKKKACiiigAooooAKRulLRn3oAbRTqKAG0U6m0AFFFFABRRRQAUUUUAFFFFABRRRQAUUUrdaAEAzS9BQt",
        "G7j3oAM7qSiigAooooACc0UUUAOpOc0p6UK1ACbqPeg4paAEBzS0UUAJ0FJml4NIetAC7qSl4xRxmgBaKKKACiiigAooooAKKKKB",
        "bhRRRQMKKKKABVpGo3c+1Lj2oAKT71L96k+7QAtJjvR/DRnJoAPvUEUfdpKAF6CjG6j71LQAntR070HFIetAC/epKXdR7mgA20ba",
        "M5NGQKADbRto3ce9L96gBtKvShqTNABSrSUoNABnHFJRS8YoASilWkPWgBR70E0uPak4oASilA4pKAFWj2pKKACl20LS0AFFFFAB",
        "RRRQAUY9qKKAE28+1LRRjAoAKXNJRQKwUUUUDCiiigAx7UUUUAFFFFABSN60tI3SgBKKKKAClWkzRQAUq9aSl3c+1AC0Um6kzQA6",
        "k+6aU9KbQA6im049KACihWooAKKKKACiiigAopGpMmgB1FJ940H5aAFopA3NG7n2oAWiiigAooooFcKKKKBhRSbqWgAopp60DrQA",
        "6iiigAooooAKaetOooAbRRRQAUUUUAFFFFABRRRQAu2l25oooAMe1IV5paKAG0UUUAFFFFABSk0lFABSr0pKXdQANQtJSrQAtFIT",
        "SZ4xQArUlKtG2gA3c+1LSbaWgBp60oFLt5ooAKKKKACiiigAooooAKKKKACiiigVgooooGJ60fepT3pPagA56UD5aO/NHXvQAfeo",
        "b0o9qNvPtQALS0Um6gA3c+1LTaAcUAO6jmik6ijdQALR96kpV6UAJRRS/eoASlJ4paaRigA496KKMUAFFLtoAoASil20baAEpSOM",
        "UtFADaKXoKFoASinUY9qAG0YpdtLQAUUUUAFFFFABRRRQAY9qKdupoO2gApS3FJRQAUUUUAFFFFABRRRQAUUUUAFFFFACe9GTilp",
        "tABRRRQAYpfu0g60u2gBM0u3n2pKXHPWgA20mDTqQmgBaToKN1B+agBMUrUmeMUUAFOHSmgZpfagBc+9FN596AcUAO3Cim0vTvQF",
        "gwc0lKDSHrQArdKSl20fdoAPu0HNJTqAE2mjd60LSHrQAu40fw0lFACg8UnWilxtoAPu0lK1JQAUoFJTh0oAKKKKACiiigAooooA",
        "RqSlbpSUAFFFL+FACYNFOHXvSEZoASilZcUUALRSN0o5agBaD0pOaSgAxRS84oB4oASilJpKACgdaVelAXmgBKXbS0UAJggdqSnU",
        "UCuJto20tFAwooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKT1oAWijPvSbufagA3c+1IetK1JQAHrSrQ3HFJQApxRu59qN1",
        "JQArUlLupOpoAB1pWoGKWgBBmjbS0m3n2oASlB4o20tACbaAMUtFABRRRQAm30paKKACiiigAooooAKKKdxigBtFFFABRRRQAUUU",
        "UAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFADtvHvTaKKACiiigAooooAKT+KlptAAetFKtBXmgBPpS7qTBooAKX+KkpSeKAD",
        "dz7UNSUUAFKtJSrQAcUlKV5pKAFBpKVaCaAEzS8YoahaAEpW6Uh60rdKABaNtC0tACbufahqN3PtS0ANp1ITQc0AHFJS7aSgA78U",
        "vTNJg0q0AJS5yaQ9aKAFakopV6UAIOtKflpMUu6gADc0pziikbpQAbqTJpVpaAG5NLk5pKKAF/ipaRetLQAUUUUAFFFFABRRRQAm",
        "c+1LSbaWgBN1BGBS49qKACiiigVwooooGFFFFABRRRQAUUUUC3CiiigYUUUUAFFFFABRRRQAUUUUAFFFITQAtFJu496G9aADbSUZ",
        "NKBxQAbqSl4zQcUAJRRRQAv3qSlGaNvuKADbRto5zS0AJto20bufaj71ACU6kPy0o6UAJtpaUdaRloAKKKKACiiigAooooAKKKKA",
        "CiiigAooooAKKKKACiiigApy02igBT1pKKKACiiigAooooAKKKKACiiigAooooAKKKd92gBtFFFABRRRQAUUUUAFFFFABRSbefal",
        "oAKKKKAEC80tFFABSbaWigBNtG2loPSgBtLtpKdQA2gHFOx7U2gBd1JRSr0oAWm0rUAcUAJS/epKKAF20D3oBo/ioAB1NBNLSHFA",
        "BtoWj71GdtACHrTqTtk0feNAB96kpcgUdsmgAJxQtJRQAHrS7aSjNACrSUq0h60ALupKB1peKAEopQOKSgApW6UlLuoANtJRRQAq",
        "0tA6UUAFFFFABRRRQAUUUUCsFFFFAwooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoopG9aAFopN1G6gAbrQPlo",
        "75oJoAWik3ce9H3eaAFpp60oOaGoAQdaUmkp1ACL0oC80tFACNQM4paKAG0Uv4UlABRTse1JtoAOWoC80LS0AFFFFABRRRQAUUUU",
        "AFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABSluKSigAooooAKKKCd1ABRRRQAUUf",
        "e7UUAFFFFABRSNnNC9aAFooooAKKKKACkIpWak3UAJ0pRmkooAdTaVWxRxQAc0bjRupKAF3GjlqGpKAClWhutC0ALTcGlJpaAEHy",
        "0ctSZozxigBx6Ug+WlpGoAPvUlGeMUu2gBMGlXpSHrS7qAEooooAKVqSlI96AD1o5akpd1ACUq9DSUUAFGKKKACiiigBd3PtSHrS",
        "kUlACr0pabTqACiiigAooooAKKKKViBN1LSN6Uo7UywooooAKKKKACiiigAooooEgopN1LQMKM+9I3WkoAXdRupKMUAOz70m7n2o",
        "2+tJ7UALupOtGKB1oAMUv3qC3NJQArUlFFABRRSrQAlOpp60relAAeOlH3qGoXrQAbSKX71FFABRRRQAUUUUAFJtpaKAAdKKKKAC",
        "iijHtQApXikoooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKAClC8UlFABRRRQAUUUUAFFFFABRRRQAUU",
        "UUAFFFFACjrStTaKAFC8UDrSUUAL0NJRRQAUbsUUHpQAn3qUdqRaODQAtFItLQAUUUUAGPak20tIc0AJRRg0oFAAV5pKXbSUAFLu",
        "496SlJoAGpKKKAClWjdx70etABxR1FJRQAUUUYNAC7qBz1ob0oHy0AIetOpPvUNQAHFG2kpw6UANop1FACEcUlOptABRRRQAUUre",
        "lJQAUUv8NJQAUUq0bfSgA+9RtpKVaADbQvSj71C0ALRRRQAUUUUAFFH0opWATbz7UtItH8VMBaKKQZoAWiikXOaAFoz70m6gfNQA",
        "ufekajikHWgAAzS520fdpKAF20lOPSm0AKBQT6ULSDrQAu7j3pKD1ooAXbQflpMmigBSaSilGKAExS7aWkagBKKKXbQAlFLt59qN",
        "tAB96kpfu0uPagBF6UtFFArhRRRQMKKKKACgHbRRQAUUUUAFO3U2igAooooAKKKKACiiigAooooAKKKKACiiigAopxFG2gBtFKV4",
        "pKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKO2KKKACiinfw0ANooooACO1FFFABRRRQAUUUU",
        "ADfLRRRQAUjdKWigBP4aSnUUANopeOlHbmgBKKVaQ9aACilI4pKACl28e9JSt0oAPWkoooAKX71IOtKfloAM7aSigdaAAdadScUt",
        "ABRRRQAUUUUAJto+6aWigBPfNJS8Yo28+1AB25pKce9NoAKVelJRQAu2kpc5NHFABupKKKAF3UbqSigBd1L1FNpV6UAKOlFFFABS",
        "NRuoagBKUcikooAVqSndRTaACl9aSigAxRS520lABSr0pKAM0AKMUHFG2jbQAlLto6HpS0AJto6ClooAQLzQc0tFACbaAvNLRQAU",
        "UUUAJzmloooAKKKKACiiigAooooAKKKKBWCiiigYUUUUAFFFFABRRRQAUUUUAFFFFABTsnFN+72ooAd96kwacvy0UANwadRRQAUU",
        "UUAFFFFACNTaee9J+FADaKdtptABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABj2oo3cUU",
        "AFFFFABRRRQAUUUUAFOZRTaduoAFpD1pfu0fe5oAbRRRQAUm70paT3oADmkpfvUbaAE60YNLjHekoAKXdz7UlLtoAGpKXbSYoAKK",
        "KVqAEpeVpKVulAB6UtNHWnUAGPainbqbQAUUUUAG3FFFFACcCjdRjdRtoAWm0vK0lACrSUUu2gAIoWjdQtAAV5o28+1G6jp3oATB",
        "opfWkoAVvSjnFJRnnNACheaKWigBtFKV5o20AJRS7fShaABaG6UNSUAFFFFABRRTse1ADaUClooAKKKc1ADaKKMe1ABTttA+X2oK",
        "80ANpy02nLQAh60FeKSigAooooAUrxSUUUAFKOtJRQA5qbRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQApG04pKKKACjPvRTgaA",
        "BeetLj2oooAKKKKACiiigAooooAKKKKACiiigAooooATbTce1PooATbRtpaKAE202n0UAMopxFLQAyinAUEUANoop3FADaKKKACi",
        "iigAooooAKKKKACiiigApQvFJRQAo60h70UUAFKV4pKKAHLSHrSUUAFFFFABRRRQAUUUUAFFFFABRRSHNACdDRmjBoxQApINC0lL",
        "toAMccUuPaiigAooooATbSU6jHtQA2l+9RtoXrQAbfSloz70UAFFFFABRRRQAUUUnOKAFopuDS8rQAp703HOKfz70lACbaOcUbef",
        "aloAbRS9+aQ9aACl+8aTFFADqQDihaBmgBKKKKAFXpRSUUAOopQvFJQAUUUUAFJtpaKAEWgijjNLQAnbpS0UUAFFFFADt3HvTaUd",
        "aXbQA2nZ20h60FeKAFJo3U2igAoB20UUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFO20ANop22jbz7UAN",
        "op9JtoAbTttLj2ooAKKKKACiiinYAoooosAUUUUWAKKKdtosA2il4zRtosAlFLtpdtUAm2kx7Uq9c0496AGUu2jbx706gBhG2in7",
        "c03bUAJRQRtooAKKKKADHtTMe1PooAZRT8e1JzQA2in49qTbQA2ijbiigAoopePegBKKKKACiiigAooooAKKKKACiiigAooooAKK",
        "KKACiiigAoB20UUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRQq0p60AJRRRQAUUUUAFC/NRRQAUUUUAFFFFABRRRQAm7n",
        "NITmlbrSUAGeMUpHvQBxSUAFLupKUDigBKKKVWxQAnPvRTqKAHLQ3PSm9sU5aAG0U7bTaACiiigBcGkp27n2ppO6gAooooAKKAN1",
        "FACjrStTaKACjHtRTvuigBtFFFACluKSiigAopeppdvHvQA2iiigAooooAKKKKACihVooAKKKKACiiigBcGjBpVpaAE28e9HFLRQ",
        "Ai9KWiigAoooosAUUUU7AFFFFUAu2l4/2qTO6gCgBy/McCg5zQg2sDmnfxZNADdm2k49qf8AfNCptNADaKkKDNNZOcj8qAEwRzSc",
        "ml3fLQM570ACqO/ShQWHHSlfC9AM0btvRaAG0beM0rc9qFcYxigBKVRuNDfNzilSgAI2cigOc805+QKbtAHUGgAYFu1CKQeaOfWh",
        "frQK4mw46Uzbyc1JzjGaQrxQO43bSbadt5ooAZg0U/uciigBp4GKSlIpMe1ABRRRQAUm3n2paKgBNtNp9FADT1pKD3o7ZoAKKKKA",
        "CiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAx7UUbuKKACiiigAooooAKKKKACiiig",
        "AooooAKKKKACiiigBCvNJS7ufakoAKKKKACiiigBSeKSilWgAHpRQ3rRQA4daXhaNvHvTaAH0m2m49qXBoASilwaUdKAG0U+igBo",
        "Xikp9MoAKKKKAHbaFpB1pWoAGxQ3Sm0uDQAlO28e9NooAKKKUdaAEp3OKVvak/hoIDbSr8tIBS0AJtptO4o+9QAc5xRznrQ1L3xQ",
        "Ah+WjjFG3n2paCkMop9Jt59qBiBeKXjNG2loAKKKKACiijdinYAoooqgCin03jNACUq0Y+XNC4oAGwp45FG2nqdppPvUAN20o6Ut",
        "FAC7eM0m7NOJ9KFUZ5oAapx0qUnaM01+lICFOB0oAfRSbqa+TQA2pF6UufemNknpQA7aGNC570tJnI4oAacfNj8aTHORS7sUUCuJ",
        "yBRjpilooJuG5vWmjrTqKCrhRRS4NBImPaiiigA2iiijPvQAh680YyeKXbmhF2mgpDaa1SbfnyKMBs460DI/vULindDRQAyil/io",
        "PWpsAlFFFIApntT6QrzQA2iiigAoopy0ANopxNNoAKKKXBoASilHWlagBtFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFOJoAbRRR",
        "QAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQA2nUn3aGoASijFOoAbx70U6kagBKXikooAX71FLj2ooAdu4zR96",
        "hfSloATdjijdSHrS7ePegA3UbuPem07+GgAZsUbqT7xpdvPtQAbqbRTv4aAG0U5aQ9aAEoJ3UUUAFO3U2igAopy0baAG07G2m596",
        "fQAUUbu1FBLE+7QtLRQITbS49qKXj3oASijvxRQAUUUo60FiUUUUCuFFFFAwI20U/wC9TdvPtTsAlKBRtNOX5aoApu2nUqrlfegB",
        "gFOopV245FAC+VSMuKkqNuWwfWgAVNwznFDLj8qk+7SbTjBoAjp33eMZoKgUUCuG4Ef0ooooJDhh1xSbdp65paB0oKuFFFFBIo60",
        "rdKbRQVcOcdaO3Siigkdxt6U2ij3oAKKXj3pKBXCjtminbaAsNop22jbQMNtNp9G0UAMopxFNoAKKKKAFHWk+6TTtvHvTaAEbnnP",
        "4UlOx7Um2gpMRlopfrRxQFxm2kp9NapYxKKXt0puDmkAEU2n0dRQAUm2lpdtFgG7aPwpaKdgEVcUtFFFgEAo+9S0UWAZRT8e1Jtp",
        "ANop230pce1ADKKdt9KNvrQAbabTtvpRtNABto207n3o596AI6Kc2aNtADaKdtpce1ADKKcRRtoAbRTttNoAKKdxim0AFFFFABRR",
        "RQAUMtFGfegAoopCQaAFpNtH3aTNAC7aGo3UmaACl3UlKvWgBT3ptOooARaWiigApG6UtFADSMUoFG3n2paACiiigB23j3ptO3ce",
        "9G6gA+7TaKdu496AG0UUUAFFFFABRRRQAUUUUAFFFFABRRSjrQAlFOam0AO2mlpN1H3qAFooooAKKUCnKpx0ppAMx7Uo60/ZzikZ",
        "dp6UJANPWgA5p1FFhWBvlo3ccUPz2pAvNFgSEOG6Ufd60Y20feqrDEpwXmm49qfUoAoDYNFGD6VQBS84Bx0pdm1fWgHcpHpQA3Ht",
        "Tl+Uc0i9KOT2oAOGJzQyhaNuDSHP8VADkz+FPpN204Ao3+1AC01utDZYf3aSgTYUUUUEhRRRQAUUUUAFFFFABRSkcYpKBJ3D71G3",
        "mnLS0DE28+1LRRQAUm2looFzCbaWij7vagLoGWil+9SUCuGPailbrSUDuFJtpaKAvcTbRtpduaMGgLhSbaXHtS7aAuIq0MtL07Uf",
        "eFAXG7Qabj2p+PajHtQMj20fhT9tNx7UFXGtmmVI3WjAzUsYzb607HtTse1FVYVxNtJj2p1O207BcZsoK8VLx7038qLE3I8e1Gyp",
        "ce1JtosVcjowacqbT1p9FguR7T6UzbU2054NG2iwXIdh7U7BYYxUm2m7eaVibke2jb6VJj2ooKuR7fWjbUmPajPtQTzEe30oZD6V",
        "Jj2pMexoaKuR0VKygdhRgelTYLkWDRg+lS49qMe1FguR7TQPl9qkx7U1lqrDTGUU9ef4abtqbANbFH8NKy0UgGUU7bTaACiiigAo",
        "oooATilz70gFDelACUq0lFABSt1pKKAFWlpP4aAaAFooooAKKKKACiiigAooooAKKKKAHL0ptFOWgBtFPz70ygBy0h60q0h60AJR",
        "SluKSgAoop9ADKKKKACiiigAooooActIetJTt1ADafRRQAoFOx7UzBp9OwBSjOODShQ3el28cVQCbjj/AGqRst1pce1FAribaXjt",
        "RRQSI1AXvS0crzTSAQgelJgA08daTvimVcazDPFK23HApc+9G3caVhggp9MX5TQfvZFILg7EHinKOPrTNtK3zACgBxwo6Uc59qZt",
        "PSjbTsAHr0peW60m2lpEXCjjPeiigLjiabRyTRQAUUUL7UAO29qNtB6UtADMe1OZc0tH3adgGbcUDpTmoAosA3BPOafRRTFYKKKK",
        "kVwpQBijbTqCUJtpMHNOooKsGPam84p1FAWCmtTqKAsN5pD3p+PajHtQTYZSgU6igLBRTlWigobRj2p+DS7aAI6FXinY9qMe1ADa",
        "KXbRtoKGbaQ9cVJtoIoLItoFG2pNlMwaaIYUUu2kZaYBRRj2ooFdAe9IF5paKAuFFGDRg0DuKOtIy0u2haAEpdvHNOooAZRT6aRQ",
        "A3bz7UFRmncYpD3oATbS0UUAFJtBpaKADHtSbaWigLDQvFOx7UUUAJto28YNLRSsAiqVprKPSn596Q/N70mVchbrSVIymmMoWpYx",
        "vFIetOopAMoox7UUAFKV4pKKACkK80tFACc4pKdSHNACUDrS7aNvrQAh60Uq0tABRRRQAUUUUAFFFFADtvPtTT3oooAULxRSr6UU",
        "AN7ZoB205fSmstABTttNoz70AFFFFABRSleKVaAG0Up60lABRTlo9qAG0U7bQtADaO2adt59qNvHvQA2n49qNoooAKVaAKdn2qwC",
        "lDDHSgLzS0CuC+1Lz70lFBI5sY602iigAooooFcKKKKaBMKKKKdxibaWiipE2Jyx+lLRRQMMe1FGPeimguFB705WFBIxTAbR0FC/",
        "NQfSpAKdtpQNtFACY203bxT6KBXE20bcGloqguFL96kz707dQFxNtK3Sk3UFuKLiuJSc7qWl20mCYlFH3qUCkNtCU9VpNtLQIKKK",
        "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",
        "x7UwChevFGD6Uu2gCRfmHNJso3ce9O3YWs2iGRN1pKVue1JV2L6DWzQBTqbt496LAG2heOtH3ac3zUwCiiiiwBxupfp81JRSsAUq",
        "HaeaSipsAUu04zSUZPrU2JsN203bUlB70CISlNZam20jLxjFAXIqYy1Iy89KRloNLjKRlzTttJ92gYm00baOaOcU0CGnvTXFOb5q",
        "R6TBEdFKetJUFibaPu0tNPWgBKKKKACiiigAooooAKFaiigB33qKN1FADh1pzKMUqrilp2Fcbg9aFQ06iqsTcKO2KXBpR0oJe4An",
        "NLRRQCuGPakVdvWlooHdsKF+ailC96AQbaXbS0UDtcbt59qcq0u2gLzQVYTHtRTqcVK0DIttG2nEUlBnLcbto206igiwUoXijae1",
        "PQcUFAE4zTgBg0p6U3BoIbF7c0pbmk20lALUKKKKCA25o24p9FBVhlFLt4zS7R60XBDaUCnL8poouO4m2lopQx6etAAo3GlCetCK",
        "QeafQAUUUUAFFGDS7aAEopdtJ7UAFNbOetOoz7UARkHNJUtJtqrjuR0VLspFHai4XI6Kc4pFzVlC854NOHzfhTWxTl6VEkSxaKXi",
        "jbUiEopSwUVGzc00rgh9G3NM3YpyvTs0OwrKKByetLvFGQBS1YtQ20jIWpwO6lpbCuQ9eaAwp+3saCnpWiZVxq9aN3HFJRztp2KD",
        "605cZpq+9G3nNAB70vU0q0tACqvHSjjOaPShhjINAA2aA4U8imc4IFOC+2frRZALuNIScUu04NG00tAsN20xs5qRgWFJkcVSAaqn",
        "2oZafu+tJy30qgGbaXbxTlG0U2gBMHNKy80DtT6gCPbz7UlO2807+KnYBm2lop3HGKLANopzrTaLAOAphY5607n3pu3nmlYABOaQ",
        "9aKKACkLc0tMoAXdTt3FMopXAXdRuoHWj72aaYDqKKKADdim7ufanHvTV60AOpv3qdn3opWAauc06gMKPu1DRLCmM1SHkUw8ikJj",
        "WXNNZal20mOtAJkNNK8VI6mm49qDRMZQe9K1JQDGKvNI/FP/AIabuxQNEZFJTy2TTWoLEpCKWioAZRT6GWgBlFOX0ptABRRRQAUK",
        "tFFADttFG3j3ooAsAUbaQdaX0rUgNvHvTadxijaFNK4C0UUUhbIKXbRt496dVDGN8tHPpS7fWj2qRMSl9qdRQCWgUv3qSlHy+1Ba",
        "DmlpOGpe+KBhS5NJRQJiEUbaWighibefajbS0Y9qBDgKWhVo/joJeugu6nUzt70D73NArMXdTecZqQgZoxz7UDuR7qFpfunilPWg",
        "d0JTx2pu2lHVaCELRTinpTmUHrQMjopxT0oVQwoARhtNCDJp7KD1oVQOlAC0N8tFHU0AFKBRtp1ArhRRRQSFFFFADd1JS+tG2gsS",
        "inbabQAq06mbsU+gBuN1Jsp9FAriFeaYy7KN5oZs1SRoOXGM01n3Uv8ABTCpzxQkSkFJtyetOwaSrKG8+9OpvfmlagBaKb14p23d",
        "xVgO3UmT60gU0hyKjQBW+anByBijbz7UYGafKAZHXFDUinaaXjvVANp20/hShe+KXYeueKgQlKtHln2p2w+tK4rjWpz9RQvynml+",
        "+KZSI6KVlKjpSZ4GKAFVvenbA3emtjtSc9ifeiwCs2DikONvSiigLibqVceuKOe1IQc80ANA3HjNTLEMc0Km006k2A3y+etATcPS",
        "nUUXARUHfmkdd3NOoqbgRbe+KVgMD/Cn7RjFLVXAj2nOcUzbzipmz2qPac5NNAMPeg8DNPZf8aZ14q0A2igrg0VABTKfTWYUAJSe",
        "1LRUAA7Uq8dqB1p1UgGseelOopdtMBMe1FLzjik284oAMe1N/DdTqKAG/wAVG6gikpMBd3HvRu4xSUVID1wwzRTKXJzSsTYdtFRO",
        "u0+tSFuaRsY96RRERTGqU9aaRQBHTG47ZqamtRYoi20bafto207Bcj2UeX71JtptJoGxvl+9NIqbbTCKLFJkdIRTiKSoGMopxFNo",
        "AKKKKAHbuPeim0UAW6KFairM2FFFFAkmhVp1FNZsUGojZal28e9Oop3IEHSlooz70wCiiipAKXdSUUBcXdQ3zDFJR909KA5heeKO",
        "aWigm4UUUUAGPapAnOKSn0EsatDLmj+KnUCIT3py07v0pdtA0wXpS0celKyEH1oEJRTwox0o2DOaAEVQwp2wZpaKAEZc0tFFABRR",
        "RQAUUUUAFKOtJT1WgTCiiigkKKKazCguwfWjeKXj2pm6mlcaHcNTqaF706kIY7elMoz704fN71paxaQnPvSbmxT/AOLrTQvFPcA5",
        "96XvzRu9hQfpQALTadto28e9ADactNooAcy+lJg0c+9JzuoAVk4yaTacU88jFHZaAGL70qjnNOx7UqpxQA0im49qk20jL/wGi4DP",
        "anhTSKOetPHShuxEnYbspdnNPXrRtqOYjmYKopaB2oqSRNtLRRQA103U3btHPWpKaUJ71ojZMQ4xgd6RRzjFSYHpSY+bNFyhFUqa",
        "FXnJp1FFwE5z7UqnPSiipAQjcaWiigAooooAKKFWnd+lADaKKKACiiigAqNlHINSUbRQBFxgfrSMualwGHGKTYFzzVpgQbfSkIK9",
        "ak75oZc1dgI66rSvAUV/8NNd8XTeIdJsm068trGDRppj9uvnlBJeOMfwRhMsx45x1rl1T3p3lbuQOfpUtAQhDzxTtpWpUipWix71",
        "QEajsTThH705U3U5YtpzSugGbTjJNAXJqXHtSbOc1NwE2DFR7STxU+DTQm00kwIvu0xflzUrJg8800geuKaAj96aV4qRlHak284p",
        "2Ajop+Pam7efapaASil20mPaiwBRRRUgFJtpaKAGMtNZakZc0xhz1oAZto20/bRtoGmR0U9lpmPagYnOOaTBp1FKwdbiKoHSoWqZ",
        "mx0FRnpikyxlIRS0VADKKG+WigAooooAtcLS0n3hR93pVkDgvFH3aSl/ioATJpcbqdRQAUU3nvTqCkFGPailC80AxKNuKXbz7UKu",
        "KCGJtFFOooC4m2l2inbaNpoENopdp9Kcq9qCbibefanBQTSY9qULxQK47aPb86KFXsKUKWoASlUbjTx0paAI/KPtQy4qSigCPHyg",
        "1JRRQAUUUUAFFFFABRRRQAUUUUAFKtJRQAu3n2p1NXNOz70AFFNBp2fegiw1s03aacSMUlaI0Q1s4pQvNG2lplDl6Uh60bTSdDSS",
        "JsJsOe2KADmhgVPIpQCwplBj2o+8OKMe1L94UrgN2mjnFO2mkwc4pgGPailZDz6Uir6UAIRRtpce1LtpXARVpVXFKOlBXmi5NxNp",
        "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",
        "vD2sXOupNpfiKxji1iz2ecjc7lIyrg9SDXgXijxv4q0yz8R6FrVmbCbXNRtNXuJ3h2uZbfOwow4Kkndx3r2qy8XWnjv4h219pjGU",
        "RaFDDfTAfKJ8g7c9yDmspIzZ6J8OfBugS+K4Z30q3MqnzFymQCOhxXtN3ynWvKvh0nleILdgeRnP5V6jeEsgFNIaKEw34X1q/qFx",
        "LqF4WdywHyjngAVmtfWcWrWdhNcIl7cI80Nv1kdUxubA6KCQMnjJA61qxoE/+vWkdjWOxJHGEQADpT87aiaTYcdaFl3HJqiieJDI",
        "4UdScCpNYvBbW4gjPTj6022kFvC9w/HZao2gN/eGV/uqf1oA1NNg+zWyKfvH5j9avg9qqo2DVgHt70AXIcqMVMvTFQRHgVKjc0AS",
        "xr5siIP4jipPETifVIrZDlLCER/9tW5b8htFSaWyWomvZRmO2Uvj1PYficCqFujtGZJTumkYyOfVicmgACbelVrn+Krr8Lms64bI",
        "JoAz5+9ZV33rUlbg1l3XQ0AUJD81SwxtLIiqMljgVGwyav6Wwt3ku2GUt18znuew/PFAEWsSrPqsiqcxQAQr/wABGP55qFuvFV7b",
        "MhdieScmrB5OKALto33a1Lbr+FZFtkMB1rVj449qALikEU6dvL06Z+7sIx/WolPGak1BdsNlFnkqZmH1OB+goAhjT5EHtVtAQBUa",
        "L04q5FFkZ/pQBH0FQyZJq2Yz0xnNReQ0kyRjqTQBZu1FvpNnF32GQj3Y8foKw5v4q39ekBuNi4AGEH0UY/xrCl+nWgCButUX4q6/",
        "U1SlJ60AU52+Yiqkzcc1amcM3AqlLl2246nAoA6bT0EOlQ9vlzVxvkthnriofLKW8cSnoAKXUH8qMAegoA6jwXdR6XZ3OozHENrD",
        "JcsfZFLH+VFc94vuDpHwd8SSgkS3FkbRO3zSsI//AGY0UCbseDOMtTWWrJQEnikCYzxQMh7Zq5qCb9L0xz/CJY8/Rs/1qDYK0vIM",
        "nh4n/nhdZ/Bl/wAVoAxkSn+WT3qx5ROMA0ohJOO9AEPlinKCOamEBzyKGjx0FAD9XjBvmcdJArj8RWcU4rWvl822tZfRTGT9Dx+h",
        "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"
        ].joined()
        guard let data = Data(base64Encoded: b64) else { return nil }
        return UIImage(data: data)
    }()
}

/// 唱片样式：直接用底图做场景（黑胶唱机原图占满），
/// 唱片在原位置：盘色从封面取色发光叠在原盘上，
/// 盘心封面在原黑心位置跟着旋转（先转再压扁贴合透视）；
/// 左侧立体专辑由在播封面构成、不发光，上方歌词和
/// 专辑同朝向 3D 倾斜、整齐左对齐。
/// 点唱片暂停/播放；左右滑切歌走整页手势；切歌时专辑、
/// 歌词、盘心封面滑入淡入切换。
struct VinylPlayerScene: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    let song: Song
    var dragX: CGFloat = 0
    var onTapDisc: () -> Void = {}
    var onTapAlbum: () -> Void = {}
    @State private var baseAngle: Double = 0
    @State private var spinStart = Date()
    @State private var switchOffset: CGFloat = 0
    @State private var switchOpacity: Double = 1

    private var tint: Color {
        guard let e = MontageColorCache.seed(cover: song.cover)
        else { return Color(red: 0.62, green: 0.92, blue: 0.86) }
        // 发光色提饱和：原色偏灰时盘面发光不显色
        var hue: CGFloat = 0, sat: CGFloat = 0
        var bri: CGFloat = 0, alpha: CGFloat = 0
        UIColor(red: e.r, green: e.g, blue: e.b, alpha: 1)
            .getHue(&hue, saturation: &sat, brightness: &bri,
                    alpha: &alpha)
        return Color(hue: Double(hue),
                     saturation: min(max(Double(sat), 0.55), 0.95),
                     brightness: min(max(Double(bri), 0.72), 0.98))
    }
    private func angle(at date: Date) -> Double {
        baseAngle + (player.isPlaying
                     ? date.timeIntervalSince(spinStart) * 120 : 0)
    }
    private var lyricLines: [(text: String, current: Bool)] {
        let lines = player.lyrics.filter { !$0.text.isEmpty }
        guard !lines.isEmpty else {
            return [(song.title, true), (song.artist, false)]
        }
        let idx = lines.lastIndex { $0.time <= clock.time } ?? 0
        return (0..<3).compactMap { i in
            let j = idx + i
            guard j < lines.count else { return nil }
            return (lines[j].text, i == 0)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            // 底图 1080x2400 按宽铺满、底边对齐：顶部大片
            // 黑底可裁，底部唱机底座必须完整显示（照效果图），
            // 不能上下居中裁切把底座切掉
            let imgAspect: CGFloat = 1080.0 / 2400.0
            let scale = w / imgAspect
            let imgW = imgAspect * scale
            let imgH = scale
            let imgX = (w - imgW) / 2
            let imgY = h - imgH
            let px: (CGFloat) -> CGFloat = { imgX + imgW * $0 }
            let py: (CGFloat) -> CGFloat = { imgY + imgH * $0 }
            // 原盘中心 (0.50, 0.798)，黑心 (0.50, 0.790)
            let discW = imgW * 1.02
            let discH = imgH * 0.274
            let album = imgW * 0.40
            ZStack {
                Group {
                    if let bg = VinylSceneImage.uiImage {
                        Image(uiImage: bg).resizable()
                    } else {
                        Color.black
                    }
                }
                    .frame(width: imgW, height: imgH)
                    .position(x: px(0.5), y: py(0.5))
                // 背景图已去掉唱片；只有发光唱片和立体
                // 专辑是真 3D 模型，叠在背景图上
                Vinyl3DObjects(cover: song.cover,
                               tint: UIColor(tint),
                               playing: player.isPlaying)
                    .frame(width: w, height: h)
                    .allowsHitTesting(false)
                Ellipse()
                    .fill(.clear)
                    .frame(width: discW, height: discH)
                    .contentShape(Ellipse())
                    .position(x: px(0.50), y: py(0.798))
                    .highPriorityGesture(TapGesture().onEnded {
                        onTapDisc()
                    })
                    .accessibilityLabel(player.isPlaying
                                        ? "暂停" : "播放")
                // 左侧立体专辑盒 + 上方歌词，同朝向一个平面
                let depth = album * 0.085
                let frontH = album * 1.16
                let slope = album * 0.10
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(lyricLines.enumerated()),
                                id: \.offset) { _, line in
                            Text(line.text)
                                .font(.system(
                                    size: line.current ? 18 : 15,
                                    weight: line.current
                                        ? .semibold : .regular))
                                .foregroundStyle(.white.opacity(
                                    line.current ? 0.96 : 0.45))
                                .shadow(color: .white.opacity(
                                    line.current ? 0.45 : 0),
                                        radius: 8)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(height: 24, alignment: .leading)
                        }
                    }
                    .frame(width: album * 1.55, alignment: .leading)
                    .padding(.leading, depth)
                    // 歌词和专辑正面同平面：基线随盒顶边上斜，
                    // 左边同透视压缩，不平铺在左上
                    .rotationEffect(.degrees(-3.5),
                                    anchor: .bottomLeading)
                    .rotation3DEffect(.degrees(13),
                                      axis: (x: 0.25, y: 1, z: 0),
                                      anchor: .bottomLeading,
                                      perspective: 0.55)
                    Color.clear
                        .frame(width: album + depth, height: frontH + 8)
                        .contentShape(Rectangle())
                        .highPriorityGesture(TapGesture().onEnded {
                            onTapAlbum()
                        })
                        .accessibilityLabel("展开专辑")
                }
                .offset(x: switchOffset + dragX * 0.5)
                .opacity(switchOpacity)
                .frame(width: w, alignment: .leading)
                .padding(.leading, 18)
                .position(x: w / 2, y: py(0.44))
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .onAppear { spinStart = Date() }
        .onChange(of: player.isPlaying) { playing in
            if playing {
                spinStart = Date()
            } else {
                baseAngle = angle(at: Date())
            }
        }
        .onChange(of: song.key) { _ in
            switchOffset = dragX < 0 ? 46 : -46
            switchOpacity = 0
            withAnimation(.spring(response: 0.45,
                                  dampingFraction: 0.86)) {
                switchOffset = 0
                switchOpacity = 1
            }
        }
        .animation(.easeInOut(duration: 0.35), value: song.key)
    }
}

/// 前奏/间奏三点：照 MelismaKit 的间奏呼吸细节自己写。
/// 三颗按这段空白的进度一颗一颗亮，亮的那颗轻轻呼吸
/// （缩放），唱到下一句正好全亮；暂停就停住不呼吸。
/// 进度靠锚点逐帧推算，不等 0.5 秒一次的真时间跳格。
struct LyricBreathingDots: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    let start: Double
    let end: Double
    var dotSize: CGFloat = 9
    @State private var anchorTime: Double = 0
    @State private var anchorDate = Date()
    var body: some View {
        TimelineView(.animation(
            minimumInterval: nil,
            paused: !player.isPlaying
                || clock.time < start || clock.time > end)) { ctx in
            let now = player.isPlaying
                ? anchorTime + ctx.date.timeIntervalSince(anchorDate)
                : clock.time
            let span = max(end - start, 0.001)
            let progress = min(max((now - start) / span, 0), 1)
            let phase = ctx.date.timeIntervalSinceReferenceDate
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { i in
                    dot(index: i, progress: progress, phase: phase)
                }
            }
            // 还没到这段空白/已经唱过去时整体压暗，
            // 不抢当前句；正在间奏里才全亮呼吸
            .opacity(progress <= 0 ? 0.45 : progress >= 1 ? 0.35 : 1)
        }
        .onAppear {
            anchorTime = clock.time
            anchorDate = Date()
        }
        .onChange(of: clock.time) { newTime in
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
    // 单颗点拆出来标注类型，免得整表达式类型推断超时
    private func dot(index i: Int, progress: Double,
                     phase: Double) -> some View {
        let fill: Double = min(max(progress * 3 - Double(i), 0), 1)
        let breath: Double = player.isPlaying
            ? sin(phase * 3.9 - Double(i) * 1.05) : 0
        let alpha: Double = 0.28 + 0.72 * fill
        let scale: CGFloat = CGFloat(
            1 + 0.16 * breath * (0.35 + 0.65 * fill))
        return Circle()
            .fill(Color.white.opacity(alpha))
            .frame(width: dotSize, height: dotSize)
            .scaleEffect(scale)
    }
}

/// 极简封面页歌词：平时就显示当前句 + 下一句（经典封面页平时
/// 没有歌词，沉浸后才出，见 ImmersiveLyrics）。
/// 字号 clamp(22, 屏高3.2%, 28)，长句小一号、再长再小一号；
/// 竖屏规矩（横屏已改多行列，不受影响）：量当前句在实际字号下的换行行数，
/// 超过 2 行只展示这一句、换行完整显示不截断，
/// 不超过 2 行就展示当前+下一句两句。
/// 句距 clamp(14, 屏高2.2%, 22)，下一句同大白 .48，
/// 译文 .48em，左右 22。沉浸时点字跳转不唤醒，平时点歌词进歌词页。
struct CoverLyrics: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    var minimal: Bool = true
    var screenHeight: CGFloat = 852
    var screenWidth: CGFloat = 393
    var immersive: Bool = false
    var onInteract: () -> Void = {}
    var onCoverTap: (CGPoint?) -> Void = { _ in }
    private func weightedLength(_ text: String) -> Double {
        text.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) }
    }
    private func fontSize(for text: String, translation: String) -> CGFloat {
        var n = weightedLength(text)
        if player.showTranslation { n += weightedLength(translation) * 0.6 }
        // 长句只展示一句、利用空间，字号不用缩太小
        if n > 40 { return min(max(screenHeight * 0.024, 18), 22) }
        if n > 26 { return min(max(screenHeight * 0.027, 20), 25) }
        return min(max(screenHeight * 0.032, 22), 28)
    }
    /// 用真字体量当前句原文在可用宽（屏宽-左右 22）、
    /// 实际字号下折几行。只量原文，译文不算进 2 行规矩；
    /// 不按字数估，英文词和标点宽度估不准。
    private func measuredLines(_ line: LyricLine) -> Int {
        let size = fontSize(for: line.text, translation: line.translation)
        let font = UIFont.systemFont(ofSize: size, weight: .heavy)
        let rect = (line.text as NSString).boundingRect(
            with: CGSize(width: max(screenWidth - 44, 1),
                         height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font], context: nil)
        return max(Int(ceil(rect.height / font.lineHeight - 0.01)), 1)
    }
    var body: some View {
        let idx = player.lyrics.lastIndex { $0.time <= clock.time }
        VStack(alignment: state.lyricLeft ? .leading : .center,
               spacing: min(max(screenHeight * 0.022, 14), 22)) {
            if idx == nil {
                // 前奏：第一行三点，第一句放第二行等着，
                // 不留一片空白看着像卡住。三点按前奏进度
                // 一颗一颗亮并呼吸，唱到第一句正好全亮。
                LyricBreathingDots(
                    start: 0,
                    end: max(player.lyrics.first?.time ?? 0, 0.001))
                .frame(height: fontSize(for: player.lyrics.first?.text ?? "",
                                        translation: ""))
                if let first = player.lyrics.first {
                    lineView(first, active: false)
                }
            } else if let idx {
                let cur = player.lyrics[idx]
                // 当前句超过 2 行只展示这一句，完整显示；
                // 不超过 2 行展示当前+下一句（竖屏规矩）
                let hideNext = measuredLines(cur) > 2
                lineView(cur, active: true)
                if !hideNext, idx + 1 < player.lyrics.count {
                    lineView(player.lyrics[idx + 1], active: false)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: state.lyricLeft ? .leading : .center)
        .padding(.horizontal, 22)
        // 底边对齐：内容不满 96 时也贴歌名，不在歌词下留空
        .frame(minHeight: 96, alignment: .bottom)
        // 换句不套动画：拉进度大跳时新旧两句一起动会
        // 交叉重叠闪一下，直接换字落位
        .animation(nil, value: idx)
    }
    @ViewBuilder
    private func lineView(_ line: LyricLine, active: Bool) -> some View {
        let size = fontSize(for: line.text, translation: line.translation)
        WrapWidthLayout {
            VStack(alignment: state.lyricLeft ? .leading : .center, spacing: 6) {
                if line.words.count > 1 {
                    // 封面页当前句也逐字跟唱（有逐字才扫，
                    // 没唱到的 .48 和下一句一个淡度）；当前/
                    // 下一句同一种视图，换句不切换类型闪字
                    WordLyricText(line: line, size: size,
                                  weight: .heavy,
                                  alignment: state.lyricLeft
                                      ? .leading : .center,
                                  active: active,
                                  dimOpacity: 0.48,
                                  inactiveOpacity: 0.48)
                } else {
                    Text(line.text)
                        .font(.system(size: size, weight: .heavy))
                        .foregroundStyle(.white.opacity(active ? 1 : 0.48))
                        .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if player.showTranslation && !line.translation.isEmpty {
                    Text(line.translation)
                        .font(.system(size: size * 0.48, weight: .bold))
                        .foregroundStyle(.white.opacity(0.48))
                        .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                }
            }
            .contentShape(Rectangle())
            .modifier(CoverTapModifier { point in
                if immersive {
                    player.seek(to: line.time)
                } else {
                    onCoverTap(point)
                }
            })
        }
        // 身份按行号：当前句变下一句时还是它自己往上挪，
        // 不和新当前句共用一个位置叠字
        .id(line.id)
    }
}

/// 经典沉浸歌词：封面下方九行，当前句在第二行，已播只留上面
/// 一行，后面七行越远越淡（照网页）。平时不显示，沉浸才出。
/// 行高至少 56、上下内距 7、左右 8，整块最宽 340 居中；
/// 长句完整换行，行高按实际折行自适应，不截断、不出省略号，
/// 后面的行顺着往下排。当前句 27 粗体白，邻句 21，远句 15，
/// 译文 .62em。点字跳转不唤醒，点空白由外层唤醒。
struct ImmersiveLyrics: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    var onInteract: () -> Void = {}
    /// 上一句行号和上次跳转号：正常唱到下一句才上滚动画，
    /// 拉进度大跳直接落位，不然九行在路上交叉重叠
    @State private var lastIdx: Int?
    @State private var lastSeekSerial: Int?
    /// 短句的最小占位高；长句按量出来的折行高长高。
    private let rowH: CGFloat = 56
    var body: some View {
        GeometryReader { geo in
            let idx = player.lyrics.lastIndex { $0.time <= clock.time } ?? 0
            // 文字可用宽：整块最宽 340，再扣左右内距 8；
            // 窄屏按实际宽度量，量宽了会少算一行又截断
            let textW = max(min(geo.size.width, 340) - 16, 1)
            // 先量每行自适应高，再累加排位置：长句占几行，
            // 下一行就从它下面开始，不重叠、不压字
            let heights: [Int: CGFloat] = {
                var h: [Int: CGFloat] = [:]
                for k in (idx - 2)...(idx + 8)
                where k >= 0 && k < player.lyrics.count {
                    h[k] = rowHeight(player.lyrics[k],
                                     offset: k - idx, width: textW)
                }
                return h
            }()
            // 身份按歌词行号定：换句时每行还是它自己，
            // 位置/大小/淡度一起动画上滚，顶行淡出、底行淡入
            ZStack(alignment: .top) {
                // 前奏：第一行三点，第一句在第二行，
                // 三点按前奏进度一颗一颗亮
                if player.lyrics.lastIndex(where: { $0.time <= clock.time }) == nil,
                   let first = player.lyrics.first {
                    LyricBreathingDots(start: 0,
                                       end: max(first.time, 0.001))
                        .frame(height: rowH)
                }
                ForEach(Array((idx - 2)...(idx + 8)), id: \.self) { k in
                    if k >= 0, k < player.lyrics.count {
                        lineView(player.lyrics[k], offset: k - idx,
                                 height: heights[k] ?? rowH)
                            .offset(y: topY(k, idx: idx, heights: heights))
                    }
                }
            }
            // 换句上滚用先快后慢的曲线，结尾慢慢落位，
            // 不在最后一帧突然停住闪一下
            .animation(lastIdx != nil
                       && abs(idx - (lastIdx ?? idx)) <= 1
                       && lastSeekSerial == clock.seekSerial
                       ? .timingCurve(0.22, 1, 0.36, 1,
                                      duration: 0.55) : nil,
                       value: idx)
            .onChange(of: idx) { newIdx in
                lastIdx = newIdx
                lastSeekSerial = clock.seekSerial
            }
            .onAppear {
                lastIdx = idx
                lastSeekSerial = clock.seekSerial
            }
            .frame(maxWidth: 340)
            .frame(maxWidth: .infinity, maxHeight: .infinity,
                   alignment: .top)
        }
        // 填满外层给的高度并贴上，渐隐带按可见高度算，
        // 不按九行总高算，底边才慢慢淡没不被切断
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .clipped()
        .mask {
            LinearGradient(stops: [
                .init(color: .black, location: 0),
                .init(color: .black, location: 0.78),
                .init(color: .black.opacity(0.45), location: 0.92),
                .init(color: .clear, location: 1),
            ], startPoint: .top, endPoint: .bottom)
        }
    }
    /// 上一句贴顶（没有上一句时当前句仍在第二行位置），
    /// 再往上的行排在顶外淡出，往下的行按自适应高依次累加。
    private func topY(_ k: Int, idx: Int,
                      heights: [Int: CGFloat]) -> CGFloat {
        if k == idx - 2 { return -(heights[k] ?? rowH) }
        if k < idx { return 0 }
        var y: CGFloat = heights[idx - 1] ?? rowH
        for j in idx..<k { y += heights[j] ?? rowH }
        return y
    }
    private func scale(for offset: Int) -> CGFloat {
        offset == 0 ? 1 : abs(offset) == 1 ? 21.0 / 27.0 : 15.0 / 27.0
    }
    /// 用真字体量这一句折几行：原文 27、译文 .62em，
    /// 加句距 1 和上下内距 14，再乘缩放（邻句字小占高也小）。
    /// 量出来比最小行高大就用量的，长句完整显示。
    private func rowHeight(_ line: LyricLine, offset: Int,
                           width: CGFloat) -> CGFloat {
        func textHeight(_ text: String, size: CGFloat,
                        weight: UIFont.Weight) -> CGFloat {
            guard !text.isEmpty else { return 0 }
            let font = UIFont.systemFont(ofSize: size, weight: weight)
            let rect = (text as NSString).boundingRect(
                with: CGSize(width: width,
                             height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: font], context: nil)
            return ceil(rect.height)
        }
        let fs = 27 * scale(for: offset)
        var content = textHeight(line.text, size: fs,
                                 weight: offset == 0 ? .bold : .semibold)
        if player.showTranslation && !line.translation.isEmpty {
            content += 1 + textHeight(line.translation, size: fs * 0.62,
                                       weight: .semibold)
        }
        return max(rowH * scale(for: offset), content + 14)
    }
    @ViewBuilder
    private func lineView(_ line: LyricLine, offset: Int,
                          height: CGFloat) -> some View {
        let dist = abs(offset)
        // 字号用缩放动画：当前 27、邻句 21、远句 15，
        // 换句时大小慢慢变，不跳字号
        let scale = scale(for: offset)
        let opacity: Double = offset == 0 ? 1
            : offset < -1 || offset > 7 ? 0
            : dist == 1 ? 0.30
            : dist == 2 ? 0.16
            : dist == 3 ? 0.10
            : dist == 4 ? 0.07
            : dist == 5 ? 0.055
            : dist == 6 ? 0.04 : 0.025
        WrapWidthLayout {
            VStack(alignment: .center, spacing: 1) {
                if line.words.count > 1 {
                    // 沉浸当前句也逐字跟唱，没唱到的压到 .42；
                    // 各行同一种视图换句不闪，非当前行整行
                    // 纯白、靠外层淡度分远近
                    WordLyricText(line: line, size: 27 * scale,
                                  weight: offset == 0 ? .bold : .semibold,
                                  alignment: .center,
                                  active: offset == 0,
                                  dimOpacity: 0.42,
                                  inactiveOpacity: 1)
                } else {
                    Text(line.text)
                        .font(.system(size: 27 * scale,
                                      weight: offset == 0 ? .bold : .semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        // 长句完整换行：不限行数、高度按折行长，
                        // 不许压成一行出省略号
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if player.showTranslation && !line.translation.isEmpty {
                    Text(line.translation)
                        .font(.system(size: 27 * scale * 0.62, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.40))
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { player.seek(to: line.time) }
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, alignment: .center)
        // 行高自适应：短句 56，长句按量出的折行高，
        // 内容居中缩放后正好填满这一行，不截断
        .frame(height: height, alignment: .center)
        // 真字号不用 scaleEffect：缩放量宽和显示宽对不上，
        // 邻句缩成一小团、行高也不准；逐行 blur 还拖帧卡死。
        // 只变淡，照网页。
        .opacity(opacity)
    }
}

/// 歌词页照网页：行至少 62 高、上下内距 8，居左时左距 14；
/// 当前句锚在屏高 46%（anchorY 换算），离当前句越远越淡
/// （上方/下方淡出速度照网页），译文 .60em。
struct LyricsView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    var minimal: Bool = false
    var landscape: Bool = false
    var screenHeight: CGFloat = 852
    var anchorY: CGFloat = 0.5
    var anchorOffset: CGFloat = 0
    var immersive: Bool = false
    var onInteract: () -> Void = {}
    var onBlankTap: () -> Void = {}
    @State private var lastInteract = Date.distantPast
    @State private var viewportHeight: CGFloat = 0
    /// 上次见过的跳转号：变了说明刚拉进度/点歌词，
    /// 歌词直接定位不滚过去，免得整列飞过重叠闪烁
    @State private var lastSeekSerial: Int?
    /// 切歌 5 秒内不显示「暂无歌词」：只是还没加载
    /// 出来，不是真没歌词。5 秒后还空才显示。
    @State private var showNoLyrics = false
    /// 手动滑歌词：手指还在滑/停手 4 秒内不自动滚走，
    /// 停手满 4 秒平滑归位当前句（照规矩）
    @State private var manualDragging = false
    @State private var lastManualEnd: Date?
    @State private var manualReturnSerial = 0
    var body: some View {
        if player.lyrics.isEmpty {
            VStack {
                Spacer()
                if showNoLyrics {
                    Text("暂无歌词")
                        .foregroundStyle(.white.opacity(0.62))
                }
                Spacer()
            }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { onBlankTap() }
                .task(id: player.current?.key ?? "") {
                    showNoLyrics = false
                    let since = player.lyricsEmptySince ?? Date()
                    let remain = 5 - Date().timeIntervalSince(since)
                    if remain > 0 {
                        try? await Task.sleep(
                            nanoseconds: UInt64(remain * 1_000_000_000))
                    }
                    guard !Task.isCancelled,
                          player.lyrics.isEmpty else { return }
                    showNoLyrics = true
                }
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: state.lyricLeft ? .leading : .center, spacing: 0) {
                        Color.clear.frame(height: 320)
                            .contentShape(Rectangle())
                            .onTapGesture { onBlankTap() }
                        ForEach(Array(player.lyrics.enumerated()), id: \.offset) { i, line in
                            lyricRow(i, line)
                        }
                        Color.clear.frame(height: 320)
                            .contentShape(Rectangle())
                            .onTapGesture { onBlankTap() }
                    }
                }
                .scrollIndicators(.hidden)
                // 上下慢慢消失，不被边切断：整块歌词上下各留约两成
                // 渐隐带，字滚到边上一点点淡没，没有硬线（照她说的）
                .mask {
                    // 羽化分档更细：上下边缘慢慢化开，
                    // 没有一档跳一档的色阶
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black.opacity(0.18), location: 0.04),
                        .init(color: .black.opacity(0.45), location: 0.09),
                        .init(color: .black.opacity(0.75), location: 0.15),
                        .init(color: .black, location: 0.22),
                        .init(color: .black, location: 0.78),
                        .init(color: .black.opacity(0.75), location: 0.85),
                        .init(color: .black.opacity(0.45), location: 0.91),
                        .init(color: .black.opacity(0.18), location: 0.96),
                        .init(color: .clear, location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                }
                .coordinateSpace(name: "lyricScroll")
                .background {
                    GeometryReader { g in
                        Color.clear
                            .onAppear { viewportHeight = g.size.height }
                            .onChange(of: g.size.height) { viewportHeight = $0 }
                    }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { _ in
                            if !manualDragging { manualDragging = true }
                            // 滑动歌词算操作：没沉浸重新计时，
                            // 沉浸时滑动直接唤醒（照网页）
                            guard Date().timeIntervalSince(lastInteract) > 1 else { return }
                            lastInteract = Date()
                            onInteract()
                        }
                        .onEnded { _ in
                            // 停手开始计 4 秒，满了归位当前句；
                            // 这 4 秒里唱到下一句也不把人拽走
                            manualDragging = false
                            lastManualEnd = Date()
                            manualReturnSerial += 1
                        }
                )
                .task(id: manualReturnSerial) {
                    guard manualReturnSerial > 0 else { return }
                    try? await Task.sleep(
                        nanoseconds: 4_000_000_000)
                    guard !Task.isCancelled, !manualDragging,
                          let id = currentLineId
                              ?? player.lyrics.first?.id
                    else { return }
                    lastManualEnd = nil
                    withAnimation(.timingCurve(0.22, 1, 0.36, 1,
                                               duration: 0.55)) {
                        proxy.scrollTo(id,
                                       anchor: UnitPoint(x: 0.5,
                                                         y: anchorY))
                    }
                }
                .onAppear {
                    lastSeekSerial = clock.seekSerial
                    // 前奏还没唱到第一句也先滚到第一句，
                    // 不停在顶部空白像卡住
                    if let id = currentLineId ?? player.lyrics.first?.id {
                        proxy.scrollTo(id, anchor: UnitPoint(x: 0.5, y: anchorY))
                    }
                }
                .onChange(of: currentLineId) { id in
                    guard let id else { return }
                    if lastSeekSerial != clock.seekSerial {
                        // 拉进度大跳：直接定位，不带动画整列飞，
                        // 也不让字号变大那帧和滚动叠在一起闪。
                        // 懒加载行落稳后再补定位一次，锚点不漂
                        lastSeekSerial = clock.seekSerial
                        lastManualEnd = nil
                        var tx = Transaction()
                        tx.disablesAnimations = true
                        withTransaction(tx) {
                            proxy.scrollTo(id, anchor: UnitPoint(x: 0.5, y: anchorY))
                        }
                        DispatchQueue.main.async {
                            guard currentLineId == id else { return }
                            var tx2 = Transaction()
                            tx2.disablesAnimations = true
                            withTransaction(tx2) {
                                proxy.scrollTo(id, anchor: UnitPoint(x: 0.5, y: anchorY))
                            }
                        }
                    } else if manualDragging
                        || (lastManualEnd.map {
                            Date().timeIntervalSince($0) < 4
                        } ?? false) {
                        // 正在手动看歌词/停手还没满 4 秒：
                        // 不自动滚走，满 4 秒由归位任务带回
                    } else {
                        // 先快后慢落位，结尾不突然停住闪一下
                        withAnimation(.timingCurve(0.22, 1, 0.36, 1,
                                                   duration: 0.55)) {
                            proxy.scrollTo(id, anchor: UnitPoint(x: 0.5, y: anchorY))
                        }
                    }
                }
                // 沉浸进/出只延展歌词区底部，当前句锚点按屏幕算
                // 原地不动，这里不能跟着 anchorY 变化重滚，不然
                // 唤醒那一下歌词会抽搐跳位（照网页）。转屏走
                // 横/竖分支重建，onAppear 会重新落锚点。
            }
        }
    }
    @ViewBuilder
    private func lyricRow(_ i: Int, _ line: LyricLine) -> some View {
        let active = line.id == currentLineId
        let size: CGFloat = landscape ? (active ? 26 : 19)
            : active ? (minimal ? 30 : 29)
            : (minimal ? 23 : 21)
        // 点字跳转，点字旁空白唤醒/回封面（照网页）：
        // 文字只占实际宽度，行其余地方是空白热区
        WrapWidthLayout {
            VStack(alignment: state.lyricLeft ? .leading : .center, spacing: 3) {
                if line.words.count > 1 {
                    // 有逐字一直用逐字视图，当前/非当前
                    // 只换 active：换句时切换视图类型会
                    // 交叉淡入淡出，部分字短暂消失
                    WordLyricText(line: line, size: size,
                                  weight: minimal ? .heavy : .bold,
                                  alignment: state.lyricLeft ? .leading : .center,
                                  active: active,
                                  dimOpacity: minimal ? 0.48 : 0.34,
                                  inactiveOpacity: minimal ? 0.48 : 0.38)
                } else {
                    Text(line.text)
                        .font(.system(size: size,
                                      weight: minimal ? .heavy : .bold))
                        .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if player.showTranslation && !line.translation.isEmpty {
                    Text(line.translation)
                        .font(.system(size: size * 0.54, weight: .semibold))
                        // 翻译都用未播颜色
                        .foregroundStyle(.white.opacity(minimal ? 0.48 : 0.38))
                        .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let gap = interlude(after: i) {
                    // 间奏三点：这句唱完到下一句
                    // 空 8 秒以上才有，位置固定
                    // 不随出现/消失顶动整列；
                    // 没到/唱过去时压暗，间奏里呼吸
                    LyricBreathingDots(
                        start: gap.start, end: gap.end)
                        .frame(height: 26)
                        .padding(.top, 4)
                }
            }
            // 已播/未播照网页：经典 .38，极简 .48；当前句纯白
            .foregroundStyle(active ? .white : .white.opacity(minimal ? 0.48 : 0.38))
            // 字号不做动画（照网页）：放大过程里
            // 每帧重新折行，字会抽搐、部分短暂消失；
            // 换句字号直接到位，整列平滑滚动
            // 虚化照网页：按行在可视区的位置淡，
            // 手动滚动时字滚到上下边自己变淡，
            // 只变淡不用模糊（模糊会漏色边）
            .modifier(LyricFadeModifier(
                anchorOffset: anchorOffset,
                screenHeight: screenHeight,
                viewportHeight: viewportHeight,
                fallbackOpacity: fade(index: i),
                scaleAnchor: state.lyricLeft
                    ? .leading : .center))
            .contentShape(Rectangle())
            .onTapGesture {
                if !immersive { onInteract() }
                player.seek(to: line.time)
            }
        }
        .padding(.vertical, 8)
        .padding(.leading, state.lyricLeft ? 14 : 10)
        .padding(.trailing, landscape ? 12 : 10)
        .frame(maxWidth: .infinity, minHeight: 62,
               alignment: state.lyricLeft ? .leading : .center)
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { onBlankTap() }
        }
        .id(line.id)
    }
    /// 这句唱完到下一句的间奏：有逐字才知道这句何时
    /// 唱完，空 8 秒以上才算间奏；没逐字不编结束时间
    private func interlude(after i: Int) -> (start: Double, end: Double)? {
        guard i + 1 < player.lyrics.count,
              let end = player.lyrics[i].words
                  .map({ $0.start + $0.duration }).max()
        else { return nil }
        let next = player.lyrics[i + 1].time
        guard next - end >= 8 else { return nil }
        return (end, next)
    }
    private var currentIndex: Int? {
        player.lyrics.lastIndex { $0.time <= clock.time }
    }
    private var currentLineId: Int? {
        currentIndex.map { player.lyrics[$0].id }
    }
    /// 离当前句越远越淡，照网页：半程 = 屏高 35%，一行约 62，
    /// 下方 pow(d,1.7)*0.97，上方 pow(d,1.2)。
    private func fade(index: Int) -> Double {
        // 前奏按第一句还没到算，越往下越淡，不整列一样亮
        let cur = currentIndex ?? -1
        let lines = abs(index - cur)
        if lines == 0 { return 1 }
        let d = min(1.0, Double(lines) * 62.0 / 298.0)
        let p = index > cur ? pow(d, 1.7) * 0.97 : pow(d, 1.2)
        return max(0, 1 - p)
    }
}


/// 歌词虚化：按行中心离锚点（屏高 46%）的距离慢慢变淡、慢慢糊，
/// 淡出距离 = 屏高 35%，下方 pow(d,1.7)*0.97、上方 pow(d,1.2)，
/// 和网页 updateLyricFade 一样；原生再加一层 blur，字是糊着消失的，
/// 不是被遮罩切掉的（网页怕 Safari 漏色边才只变淡，原生没这问题）。
/// iOS 17+ 用 visualEffect 跟滚动位置走，不刷状态、不卡列表；
/// 旧系统退回按行距淡。
struct LyricFadeModifier: ViewModifier {
    // 锚点用离歌词区顶的绝对距离，不用比例：沉浸延展高度时
    // 比例会先变、高度后变，乘积瞬时漂移，每行淡出跟着跳
    let anchorOffset: CGFloat
    let screenHeight: CGFloat
    let viewportHeight: CGFloat
    let fallbackOpacity: Double
    var scaleAnchor: UnitPoint = .center
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *), viewportHeight > 0 {
            content.visualEffect { effect, proxy in
                let center = proxy.frame(in: .named("lyricScroll")).midY
                let anchor = anchorOffset
                let half = max(screenHeight * 0.35, 1)
                let d = min(1.0, Double(abs(center - anchor) / half))
                let p = center > anchor ? pow(d, 1.7) * 0.97 : pow(d, 1.2)
                // 景深：离当前句越远越淡、也略缩小一点，
                // 只做变换不重新排版、不逐行模糊（模糊拖帧，
                // 以前卡过），跟滚动位置连续变不跳档
                let scale = 1 - 0.055 * pow(d, 1.5)
                return effect.opacity(max(0, 1 - p))
                    .scaleEffect(CGFloat(scale), anchor: scaleAnchor)
            }
        } else {
            content.opacity(fallbackOpacity)
        }
    }
}

// MARK: - 长按语音点歌
// 入口是长按右下角搜索：开始听写、松手结束并执行。
// 没歌时播放控件隐藏，触发播放后才出现。
// 背景变暗盖住瀑布，识别什么实时显示什么：黑底大字逐词、
// 底部白波形随声音动。自动搜索播放，不跳播放页，后台静默。

@MainActor
final class VoiceInput: ObservableObject {
    static let shared = VoiceInput()
    @Published var active = false
    @Published var text = ""
    /// 按住上滑进入取消区：松手不执行，滑回来恢复
    @Published var cancelArmed = false
    /// 音量不走 @Published：录音回调一秒四十多次，
    /// 发布会把整个岛连同瀑布一起重排，长按那下就卡。
    /// 波纹驱动和眼睛自己按帧读这个值。
    var levels: [CGFloat] = Array(repeating: 0.08, count: 28)
    /// 松手后的反馈字（如「开始播放」）：非空时岛停留不关，
    /// 歌加载出声了才清掉关岛
    @Published var feedback = ""
    /// Logo 岛内动作：listening 倾听 / waitingOK 回 OK
    /// 等加载出声 / thinking 思考 / executing 执行，
    /// 空就是岛关着
    @Published var phase = ""
    private var feedbackTask: Task<Void, Never>?
    /// 网络通不通（系统路径监听）：加载不出来时分清
    /// 是网络错误还是加载失败，Logo 动作不一样
    private(set) var networkOK = true
    private let pathMonitor = NWPathMonitor()

    init() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.networkOK = path.status == .satisfied
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "mof.voice.path"))
        refreshVocabulary()
    }

    /// 听不懂/没找到：岛里 Logo 做困惑动作，字换成原因
    func markConfused(_ message: String = "没听懂") {
        guard phase == "thinking" || phase == "executing"
            || phase == "waitingOK" else { return }
        phase = "confused"
        feedback = message
        text = message
    }

    private let engine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var wasPlaying = false
    private var stopping = false
    private var wakeListening = false
    private var wakeSilenceTask: Task<Void, Never>?
    /// 这次语音是唤醒开的（不是长按）：一字不执行靠它分
    private var wakeSession = false
    private var wakeExtendCount = 0
    /// 同步歌单（我喜欢等）的歌，后台备好做语音词表，
    /// 长按时不等它，备好了下一次就用上
    private(set) var cachedSyncedSongs: [Song] = []
    private var refreshingVocabulary = false
    private var cachedHints: [String] = []


    /// 歌单歌手歌名做词表：同步歌单先读本机缓存，
    /// 没缓存后台拿一次存下来，不堵长按唤醒
    func refreshVocabulary() {
        if refreshingVocabulary { return }
        refreshingVocabulary = true
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            defer { self.refreshingVocabulary = false }
            var songs: [Song] = []
            for playlist in AppState.shared.syncedPlaylists {
                if let cached = await PlaylistCache.load(
                    "pl-\(playlist.id)") {
                    songs += cached.songs
                } else {
                    let fresh = await API.playlistSongs(id: playlist.id)
                    if !fresh.songs.isEmpty {
                        PlaylistCache.save(
                            key: "pl-\(playlist.id)",
                            name: fresh.name.isEmpty
                                ? playlist.name : fresh.name,
                            cover: fresh.cover, songs: fresh.songs)
                        songs += fresh.songs
                    }
                }
            }
            if !songs.isEmpty {
                self.cachedSyncedSongs = songs
                self.cachedHints = []
            }
        }
    }

    /// 唤醒已取消：不再前台常听喊「Mof Mof」，
    /// 只留长按搜索的语音。入口留着，各处调用自动空转。
    func startWakeListening() {
        // 取消唤醒：直接返回，不开常听
        guard false else { return }
        if active || wakeListening { return }
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            guard status == .authorized else { return }
            AVAudioSession.sharedInstance().requestRecordPermission { ok in
                guard ok else { return }
                Task { @MainActor [weak self] in
                    guard let self = self, !self.active,
                          !self.wakeListening else { return }
                    self.wakeListening = true
                    self.beginListening()
                }
            }
        }
    }

    func start() {
        if active { return }
        wakeSession = false
        wakeExtendCount = 0
        if wakeListening { wakeListening = false; teardown() }
        // 词表刷新挪到岛展开落稳后，不抢长按那几帧
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            self?.refreshVocabulary()
        }
        feedbackTask?.cancel()
        feedbackTask = nil
        active = true
        phase = "listening"
        feedback = ""
        stopping = false
        cancelArmed = false
        text = ""
        levels = Array(repeating: 0.08, count: 28)
        let state = AppState.shared
        wasPlaying = state.player.isPlaying
        if wasPlaying { state.player.toggle() }
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor [weak self] in
                guard let self = self, self.active, !self.stopping else { return }
                if status != .authorized {
                    self.text = "没有语音识别权限"
                    return
                }
                AVAudioSession.sharedInstance().requestRecordPermission { [weak self] ok in
                    Task { @MainActor [weak self] in
                        guard let self = self else { return }
                        guard self.active, !self.stopping else { return }
                        if !ok {
                            self.text = "没有麦克风权限"
                            return
                        }
                        self.beginListening()
                    }
                }
            }
        }
    }

    private func beginListening() {
        recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
        guard let recognizer = recognizer, recognizer.isAvailable else {
            text = "语音识别不可用"
            return
        }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default,
                                    options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true)
        } catch {
            text = "麦克风打不开"
            return
        }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.requiresOnDeviceRecognition = false
        // 歌单歌手歌名做词表给识别器（系统上限 100 个，
        // 按歌手出现次数和最近歌名排，见 VoiceCommand.hints）
        if cachedHints.isEmpty {
            cachedHints = VoiceCommand.hints(
                songs: VoiceCommand.playlistSongs())
        }
        // 常听唤醒时把唤醒词放词表最前，不然识别器
        // 根本不会把「莫夫莫夫」写出来，唤醒就是无效
        req.contextualStrings = wakeListening
            ? ["冒附冒附", "ma fu ma fu", "Mof Mof", "moff moff",
               "莫夫莫夫", "摸夫摸夫", "莫福莫福"] + cachedHints
            : cachedHints
        request = req
        // 长按闪退杜绝：引擎先停、格式验过再装 tap。
        // 路由切换时格式采样率/声道可能是 0，拿它装 tap
        // 系统直接抛异常闪退；格式不对就提示不硬装
        if engine.isRunning { engine.stop() }
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            text = "麦克风打不开"
            request = nil
            return
        }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) {
            [weak self] buffer, _ in
            req.append(buffer)
            guard let channel = buffer.floatChannelData?[0] else { return }
            let count = Int(buffer.frameLength)
            if count <= 0 { return }
            var sum: Float = 0
            for i in 0..<count {
                let v = channel[i]
                sum += v * v
            }
            let rms = sqrt(sum / Float(count))
            let level = min(1.0, max(0.08, CGFloat(rms) * 6.0))
            Task { @MainActor [weak self] in
                guard let self = self, self.active else { return }
                var next = self.levels
                if next.isEmpty {
                    next = Array(repeating: 0.08, count: 28)
                }
                next.removeFirst()
                next.append(level)
                self.levels = next
            }
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            text = "麦克风打不开"
            return
        }
        task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            if error != nil || result?.isFinal == true {
                // 常听一轮结束自动续下一轮，唤醒不中断
                Task { @MainActor [weak self] in
                    guard let self = self, self.wakeListening else { return }
                    self.teardown(keepSession: true)
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    if self.wakeListening { self.beginListening() }
                }
            }
            guard let result = result else { return }
            let heard = result.bestTranscription.formattedString
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                // 显示就按歌单词表纠正：Asen 不写 Eason，
                // GALI 不写咖喱，歌单里的歌手歌名写回真名
                if self.wakeListening {
                    let flat = heard.lowercased()
                        .replacingOccurrences(of: " ", with: "")
                    let wakeDoubled = ["冒附冒附", "冒付冒付",
                                       "毛附毛附", "猫附猫附",
                                       "冒夫冒夫", "mafumafu",
                                       "mofmof", "moffmoff",
                                       "莫夫莫夫", "摸夫摸夫",
                                       "莫福莫福", "摸福摸福",
                                       "魔夫魔夫", "末夫末夫",
                                       "莫腐莫腐", "摸腐摸腐",
                                       "mo腐mo腐", "moremore"]
                    if wakeDoubled.contains(where: flat.contains) {
                        self.wakeListening = false
                        self.teardown()
                        UIImpactFeedbackGenerator(style: .medium)
                            .impactOccurred()
                        self.start()
                        self.wakeSession = true
                        self.wakeExtendCount = 0
                        // 唤醒后没人按住：先等 10 秒开口，
                        // 说话后停 4 秒才执行，听久一点
                        self.wakeSilenceTask?.cancel()
                        self.wakeSilenceTask = Task { @MainActor [weak self] in
                            try? await Task.sleep(nanoseconds: 10_000_000_000)
                            guard let self = self, self.active else { return }
                            self.stopAndRun()
                        }
                    }
                    return
                }
                if self.active {
                    self.text = VoiceCommand.corrected(
                        heard, songs: VoiceCommand.playlistSongs())
                    // 唤醒模式下每次有新字就续 4 秒静默计时
                    if self.wakeSilenceTask != nil {
                        self.wakeSilenceTask?.cancel()
                        self.wakeSilenceTask = Task { @MainActor [weak self] in
                            try? await Task.sleep(nanoseconds: 4_000_000_000)
                            guard let self = self, self.active else { return }
                            self.wakeSilenceTask = nil
                            self.stopAndRun()
                        }
                    }
                }
            }
        }
    }

    /// 上滑取消：不执行，刚才在播的恢复播
    func cancel() {
        if !active { return }
        stopping = true
        teardown()
        feedbackTask?.cancel()
        // 上滑取消也要反馈：Logo 摇头打叉「已取消」停 0.9 秒再关
        feedback = "已取消"
        phase = "cancel"
        active = false
        cancelArmed = false
        text = "已取消"
        if wasPlaying && !AppState.shared.player.isPlaying {
            AppState.shared.player.toggle()
        }
        feedbackTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard let self = self, !Task.isCancelled,
                  self.phase == "cancel" else { return }
            self.feedback = ""
            self.phase = ""
            self.text = ""
            self.startWakeListening()
        }
    }

    func stopAndRun() {
        if !active { return }
        // 唤醒后只听出一个字别执行：继续听，
        // 续两次还是一个字就按没听懂关岛
        let rawHeard = text.trimmingCharacters(
            in: .whitespacesAndNewlines)
        let heardChars = rawHeard.filter {
            !$0.isWhitespace && !$0.isPunctuation
        }
        if wakeSession && heardChars.count == 1 {
            if wakeExtendCount < 2 {
                wakeExtendCount += 1
                wakeSilenceTask?.cancel()
                wakeSilenceTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                    guard let self = self, self.active else { return }
                    self.stopAndRun()
                }
                return
            }
        }
        stopping = true
        let heard = (wakeSession && heardChars.count <= 1)
            ? "" : rawHeard
        let manualRun = !wakeSession
        wakeSession = false
        wakeExtendCount = 0
        teardown()
        cancelArmed = false
        if heard.isEmpty || heard.hasPrefix("没有") || heard.hasSuffix("不可用")
            || heard.hasSuffix("打不开") {
            // 没听清不直接关岛：Logo 困惑动作停 1.2 秒再关
            feedback = "没听懂"
            phase = "confused"
            active = false
            text = "没听懂"
            if wasPlaying && !AppState.shared.player.isPlaying {
                AppState.shared.player.toggle()
            }
            feedbackTask?.cancel()
            feedbackTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard let self = self, !Task.isCancelled,
                      self.phase == "confused" else { return }
                self.feedback = ""
                self.phase = ""
                self.text = ""
            }
            return
        }
        // 反馈停留：松手岛不马上关，居中显示反馈字
        // （如「开始播放」），波纹落平；歌加载出声后关岛。
        // 先设反馈再关听写，岛不会闪一下
        let player = AppState.shared.player
        let startKey = player.current?.key
        let startTime = player.currentTime
        feedback = Self.feedbackText(heard)
        // 要等歌加载的，先回「OK」在岛里等，
        // 不再做思考三点和点头；真出声了再换「开始播放」
        let waitsForSound = feedback.hasPrefix("好的")
            || feedback.hasPrefix("好，")
            || feedback.hasPrefix("来点")
            || feedback.hasPrefix("给你放")
            || feedback.hasSuffix("播放")
        phase = waitsForSound ? "waitingOK" : "thinking"
        // 回话自然一点，不只回 OK：岛上直接说在放什么
        text = feedback
        levels = Array(repeating: 0.08, count: 28)
        active = false
        VoiceCommand.run(heard, wasPlaying: wasPlaying)
        feedbackTask?.cancel()
        feedbackTask = Task { @MainActor [weak self] in
            guard let self = self, !Task.isCancelled else { return }
            if !waitsForSound {
                // 不等加载的反馈照旧：思考一小拍进入执行动作
                try? await Task.sleep(nanoseconds: 750_000_000)
                guard !Task.isCancelled else { return }
                if self.phase == "thinking" { self.phase = "executing" }
                try? await Task.sleep(nanoseconds: 450_000_000)
            }
            var sawReset = startTime <= 0.3
            var didLoad = self.feedback == "已暂停" || self.feedback.hasPrefix("搜索")
            // 最多等约 15 秒出声：风格组队列/换源找歌
            // 常要几秒，6 秒就报加载失败是误报，歌随后
            // 明明播了。等满才走网络错误/加载失败动作
            for _ in 0..<(waitsForSound ? 150 : 90) {
                guard !Task.isCancelled else { return }
                let player = AppState.shared.player
                if self.feedback == "已暂停" { break }
                // 没找到已换困惑动作：别再挂着 OK 等满
                if self.phase == "confused" { break }
                if player.currentTime < 0.3
                    || player.currentTime < startTime - 0.5 {
                    sawReset = true
                }
                let loaded = player.isPlaying
                    && player.currentTime > 0.3
                    && (player.current?.key != startKey || sawReset
                        || player.currentTime > startTime + 0.3)
                if loaded { didLoad = true; break }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            guard !Task.isCancelled else { return }
            // 等到真出声才从「OK」换「开始播放」，
            // 停一下就消失；其他手动反馈停 1.2 秒看清
            if didLoad && (waitsForSound || self.feedback == "开始播放") {
                self.phase = "executing"
                self.text = "开始播放"
                try? await Task.sleep(nanoseconds: 600_000_000)
                guard !Task.isCancelled else { return }
            } else if didLoad && manualRun {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard !Task.isCancelled else { return }
            }
            if !didLoad && self.phase == "confused" {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard !Task.isCancelled else { return }
            }
            if !didLoad && self.phase != "confused" {
                // 等满还没出声：断网是网络错误动作，
                // 有网是加载失败动作，各停 1.3 秒再关岛
                let offline = !self.networkOK
                self.phase = offline ? "network" : "loadFailed"
                self.feedback = offline ? "网络错误" : "加载失败"
                self.text = self.feedback
                try? await Task.sleep(nanoseconds: 1_300_000_000)
                guard !Task.isCancelled else { return }
            }
            self.feedback = ""
            self.phase = ""
            self.text = ""
            self.startWakeListening()
        }
    }

    /// 天气/心情的回话摆岛里停久一点能看完，
    /// 不走等出声那套计时
    func showSmartReply(_ reply: String, seconds: Double) {
        feedbackTask?.cancel()
        feedback = reply
        text = reply
        phase = "executing"
        feedbackTask = Task { @MainActor [weak self] in
            try? await Task.sleep(
                nanoseconds: UInt64(seconds * 1_000_000_000))
            guard let self = self, !Task.isCancelled else { return }
            self.feedback = ""
            self.phase = ""
            self.text = ""
        }
    }

    /// 智能层判完要放歌：岛回到 OK 等出声，
    /// 出声换「开始播放」照旧
    func markSmartPlaying() {
        guard phase == "thinking" || phase == "executing" else { return }
        feedback = "开始播放"
        phase = "waitingOK"
        text = "OK"
    }

    /// 松手后岛上显示的反馈字
    private static func feedbackText(_ heard: String) -> String {
        if heard.contains("暂停") || heard == "停"
            || heard.contains("停止") {
            return "已暂停"
        }
        if heard.contains("下一") || heard.contains("切歌")
            || heard.contains("换一首") {
            return "好，下一首"
        }
        if heard.contains("上一") || heard.contains("前一首")
            || heard.contains("前一曲") {
            return "好，上一首"
        }
        for (alias, name) in [("网易云", "网易云"), ("QQ音乐", "QQ音乐"),
                              ("酷狗", "酷狗"), ("汽水", "汽水"),
                              ("波点", "波点"), ("酷我", "酷我")]
        where heard.contains(alias)
            && (heard.contains("播放") || heard.contains("放")) {
            return name + "播放"
        }
        for prefix in ["搜索一下", "搜一下", "查找", "搜索", "搜"] {
            if heard.hasPrefix(prefix) {
                let q = String(heard.dropFirst(prefix.count))
                    .trimmingCharacters(in: .whitespaces)
                return q.isEmpty ? "打开搜索" : "搜索" + q
            }
        }
        if heard.contains("上一") || heard.contains("前一") {
            return "好，上一首"
        }
        if heard.contains("下一") || heard.contains("换一首") {
            return "好，下一首"
        }
        let lower = heard.lowercased()
        let genres = ["旋律说唱", "摇滚", "民谣", "电子", "爵士",
                      "古风", "粤语歌", "英文歌", "韩语歌",
                      "日语歌", "情歌", "纯音乐", "钢琴曲",
                      "说唱", "饶舌"]
        for genre in genres {
            if heard.contains(genre) {
                return "来点" + genre
            }
        }
        if lower.contains("emo") || lower.contains("rap") {
            return "来点说唱"
        }
        if heard.contains("惬意") || heard.contains("随便") {
            return "给你放点惬意的"
        }
        if VoiceCommand.isAppCommandText(heard) {
            return heard.trimmingCharacters(in: .whitespaces)
        }
        if VoiceCommand.needsSmart(heard) { return "想一想" }
        var q = heard.trimmingCharacters(in: .whitespaces)
        for prefix in ["请播放一下", "播放一下", "请播放",
                       "我想听", "播放", "放", "听"]
        where q.hasPrefix(prefix) {
            q = String(q.dropFirst(prefix.count))
                .trimmingCharacters(in: .whitespaces)
            break
        }
        return q.isEmpty ? "好的" : "好的，放" + q
    }

    private func teardown(keepSession: Bool = false) {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        if keepSession { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
    }
}

@MainActor
enum VoiceCommand {
    /// 歌手名纠正：说 Asen 识别成 Eason、说 GALI 识别成咖喱、
    /// 说 SASIOVERLXRD 识别成 size overall，显示和执行都换回真名。
    /// 英文前后不能再连英文字母，不碰 Galil 这种像的名字；
    /// 紧贴中文也换（中文算词字，用 \b 会换不到）。
    /// 歌单词表来源：最近播放、我喜欢、本地歌单（Mof/自建/导入）、
    /// 同步歌单（我喜欢的音乐等，后台备好的）。同一首只算一次。
    static func playlistSongs() -> [Song] {
        let state = AppState.shared
        var seen = Set<String>()
        var out: [Song] = []
        let groups = [state.recent, state.favorites,
                      state.localPlaylists.flatMap { $0.songs },
                      VoiceInput.shared.cachedSyncedSongs]
        for group in groups {
            for song in group where seen.insert(song.key).inserted {
                out.append(song)
            }
        }
        return out
    }

    /// 歌手名拆开认：合作曲「A / B」拆成 A、B，保留真写法
    nonisolated private static func artistNames(
        _ songs: [Song]) -> [String] {
        var counts: [String: Int] = [:]
        var firstSeen: [String: Int] = [:]
        var order = 0
        for song in songs {
            var text = song.artist.replacingOccurrences(of: "\\&", with: "/")
            for sep in [" feat. ", " feat ", " ft. ", " featuring "] {
                text = text.replacingOccurrences(
                    of: sep, with: "/", options: .caseInsensitive)
            }
            for part in text.components(
                separatedBy: CharacterSet(charactersIn: "/&、,，;；+")) {
                let name = part.trimmingCharacters(in: .whitespaces)
                if name.isEmpty { continue }
                counts[name, default: 0] += 1
                if firstSeen[name] == nil {
                    firstSeen[name] = order
                    order += 1
                }
            }
        }
        return counts.keys.sorted {
            let a = counts[$0] ?? 0, b = counts[$1] ?? 0
            if a != b { return a > b }
            return (firstSeen[$0] ?? 0) < (firstSeen[$1] ?? 0)
        }
    }

    /// 给识别器的词表：系统上限 100 个。先固定指令和点名的
    /// 三个歌手，再按出现次数排歌单歌手，最后按最近顺序补歌名。
    nonisolated static func hints(songs: [Song]) -> [String] {
        var hints = ["播放", "播放我喜欢的音乐", "下一首", "上一首",
                     "下一曲", "上一曲", "前一首", "暂停",
                     "随机播放", "单曲循环", "顺序播放",
                     "打开设置", "打开账号", "定时关闭",
                     "收藏这首", "查看艺人", "查看专辑", "分享"]
        var seen = Set(hints.map { API.normalizeName($0) })
        func add(_ word: String) {
            let key = API.normalizeName(word)
            if !key.isEmpty && seen.insert(key).inserted {
                hints.append(word)
            }
        }
        for artist in artistNames(songs) where hints.count < 60 {
            add(artist)
        }
        for song in songs where hints.count < 100 {
            let title = song.title.trimmingCharacters(in: .whitespaces)
            if title.count <= 24 { add(title) }
        }
        return Array(hints.prefix(100))
    }

    nonisolated static func corrected(_ text: String,
                                      songs: [Song] = []) -> String {
        // 切歌指令最优先：先认指令，再纠错、再搜歌。
        // 「播放上一首」「上一首歌」「前一首」和同音听错的
        // 「上一手/上一搜」都直接切上一首，绝不当歌名搜，
        // 也不许歌单词表把它们改成某个相近歌名。
        let plain = text.trimmingCharacters(in: .whitespaces)
        var compact = plain
        for mark in [" ", "　", "。", "，", ",", ".", "！", "!",
                     "？", "?", "、", "吧", "啊", "呀"] {
            compact = compact.replacingOccurrences(of: mark, with: "")
        }
        let previousCommands = [
            "上一首", "上一曲", "上一首歌", "上一曲歌", "前一首",
            "前一曲", "上首", "上一手", "上一搜", "上一守",
            "切上一首", "切回上一首", "回上一首", "回到上一首",
            "播放上一首", "放上一首", "听上一首", "播放前一首",
            "放前一首", "切到上一首", "换上一首", "换回上一首"]
        if previousCommands.contains(compact) { return "上一首" }
        let nextCommands = [
            "下一首", "下一曲", "下一首歌", "下一曲歌", "切下一首",
            "播放下一首", "放下一首", "听下一首", "下一手",
            "下一搜", "下首"]
        if nextCommands.contains(compact) { return "下一首" }
        // 软件功能指令原样过，不拿歌单词表纠正、不当歌名
        let appPrefixes = ["打开", "关闭", "开启", "切换", "切到",
                           "换成", "定时", "收藏", "把这首",
                           "查看", "分享", "新建歌单", "创建歌单",
                           "清除", "清空", "只用", "快进", "快退"]
        if appPrefixes.contains(where: plain.hasPrefix)
            || plain.contains("分钟后") || plain.contains("音质")
            || plain.contains("音源") || plain.contains("缓存上限") {
            return plain
        }
        // 其他指令词原样过，不拿歌单词表纠正
        if ["切歌", "换一首", "随机播放", "单曲循环", "顺序播放",
            "打开设置", "设置", "查看艺人", "查看专辑", "分享",
            "收藏", "取消收藏", "重播",
            "暂停", "继续播放", "随机播放", "单曲循环", "顺序播放",
            "打开搜索", "打开主页", "打开歌单", "打开我的"].contains(plain) {
            return plain
        }
        // 英文原样过：「all right」不许认成 Asen
        if plain.lowercased().contains("all right")
            || plain.lowercased().contains("allright") {
            return text
        }
        var out = text
        for (pattern, name) in [
            ("(?<![A-Za-z])size\\s*overall(?![A-Za-z])", "SASIOVERLXRD"),
            ("(?<![A-Za-z])Eason(?![A-Za-z])", "Asen"),
            ("(?<![A-Za-z])Asen(?![A-Za-z])", "Asen"),
            ("(?<![A-Za-z])Gali(?![A-Za-z])", "GALI")] {
            if let regex = try? NSRegularExpression(
                pattern: pattern, options: [.caseInsensitive]) {
                out = regex.stringByReplacingMatches(
                    in: out, range: NSRange(out.startIndex..., in: out),
                    withTemplate: name)
            }
        }
        // 数字歌名照字面播：「播放123」「播放1」就是数字，
        // 不许改成才二十三、更不许认成 Asen。
        // 只有明确说「才23」才写回「才二十三」。
        for verb in ["播放", "放", "搜索", "搜"] {
            out = out.replacingOccurrences(of: verb + "才23",
                                           with: verb + "才二十三")
        }
        // 纯数字查询不走词表纠正，原样返回
        let digitRest = ["播放", "放", "搜索", "搜"].first {
            out.hasPrefix($0)
        }.map { String(out.dropFirst($0.count))
            .trimmingCharacters(in: .whitespaces) } ?? ""
        if !digitRest.isEmpty,
           digitRest.allSatisfy({ $0.isNumber }) {
            return out
        }
        out = out.replacingOccurrences(of: "咖喱", with: "GALI")
            .replacingOccurrences(of: "咖哩", with: "GALI")
        if songs.isEmpty { return out }
        // 再按歌单词表纠正：歌手、歌名听差一个字也写回真名
        let artists = artistNames(songs)
        var seenTitles = Set<String>()
        let titles = songs.compactMap { song -> String? in
            let title = song.title.trimmingCharacters(in: .whitespaces)
            if title.isEmpty || !seenTitles.insert(
                API.normalizeName(title)).inserted { return nil }
            return title
        }
        return vocabularyCorrected(out, artists: artists, titles: titles)
    }

    /// 按指令样子拆开纠正：「播放X的歌」X 认歌手，
    /// 「播放X的Y」X 认歌手、Y 认歌名，「播放Y」歌手歌名一起认。
    /// 只认差得很少、且只有一个最像的，不乱改。
    nonisolated private static func vocabularyCorrected(
        _ text: String, artists: [String], titles: [String]) -> String {
        let prefixes = ["请播放一下", "我想听一下", "播放一下", "请播放",
                        "我想听", "听一下", "播放歌曲", "播放歌", "点歌",
                        "来一首", "放一首", "来点", "放点", "播放", "放", "听"]
        var prefix = ""
        var rest = text.trimmingCharacters(in: .whitespaces)
        for candidate in prefixes where rest.hasPrefix(candidate) {
            prefix = candidate
            rest = String(rest.dropFirst(candidate.count))
                .trimmingCharacters(in: .whitespaces)
            break
        }
        if rest.isEmpty { return text }
        if let range = rest.range(of: "的", options: .backwards) {
            let left = String(rest[..<range.lowerBound])
                .trimmingCharacters(in: .whitespaces)
            let right = String(rest[range.upperBound...])
                .trimmingCharacters(in: .whitespaces)
            if ["歌", "歌曲", "音乐", "歌儿"].contains(right) {
                let artist = bestMatch(left, in: artists) ?? left
                return prefix + artist + "的" + right
            }
            if !left.isEmpty && !right.isEmpty {
                let artist = bestMatch(left, in: artists) ?? left
                let title = bestMatch(right, in: titles) ?? right
                return prefix + artist + "的" + title
            }
        }
        // 没「的」但以歌单歌手名开头：后面那截认歌名
        if let artist = artists.filter({ rest.hasPrefix($0) })
            .max(by: { $0.count < $1.count }),
           rest.count > artist.count {
            let tail = String(rest.dropFirst(artist.count))
                .trimmingCharacters(in: .whitespaces)
            if !tail.isEmpty {
                return prefix + artist + (bestMatch(tail, in: titles) ?? tail)
            }
        }
        // 单说一个词优先认歌名，歌名对不上再认歌手
        let fixed = bestMatch(rest, in: titles)
            ?? bestMatch(rest, in: artists) ?? rest
        return prefix + fixed
    }

    /// 词表里找最像的真名：完全对上直接用真写法；
    /// 中文只认同字数差一个字，英文长名可差两个字母，
    /// 且最像的只有一个才换，两个一样像就不动。
    nonisolated private static func bestMatch(
        _ segment: String, in candidates: [String]) -> String? {
        let want = API.normalizeName(segment)
        if want.isEmpty { return nil }
        for candidate in candidates
        where API.normalizeName(candidate) == want {
            return candidate
        }
        if want.count < 3 { return nil }
        let hasChinese = want.unicodeScalars.contains {
            (0x4E00...0x9FFF).contains(Int($0.value))
        }
        let limit = !hasChinese && want.count >= 6 ? 2 : 1
        var best: String?
        var bestDistance = Int.max
        var secondDistance = Int.max
        for candidate in candidates {
            let key = API.normalizeName(candidate)
            if hasChinese && key.count != want.count { continue }
            if abs(key.count - want.count) > limit { continue }
            let distance = editDistance(want, key)
            if distance < bestDistance {
                secondDistance = bestDistance
                bestDistance = distance
                best = candidate
            } else if distance < secondDistance {
                secondDistance = distance
            }
        }
        if bestDistance <= limit && secondDistance > bestDistance {
            return best
        }
        return nil
    }

    nonisolated private static func editDistance(
        _ a: String, _ b: String) -> Int {
        let left = Array(a), right = Array(b)
        if left.isEmpty { return right.count }
        if right.isEmpty { return left.count }
        var previous = Array(0...right.count)
        var current = [Int](repeating: 0, count: right.count + 1)
        for i in 1...left.count {
            current[0] = i
            for j in 1...right.count {
                let cost = left[i - 1] == right[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1,
                                 previous[j - 1] + cost)
            }
            swap(&previous, &current)
        }
        return previous[right.count]
    }

    static func run(_ raw: String, wasPlaying: Bool,
                    allowSmart: Bool = true) {
        let state = AppState.shared
        var cmd = corrected(raw, songs: playlistSongs())
            .trimmingCharacters(in: .whitespacesAndNewlines)
        for mark in ["。", "，", ",", ".", "！", "!", "？", "?"] {
            cmd = cmd.replacingOccurrences(of: mark, with: "")
        }
        cmd = cmd.trimmingCharacters(in: .whitespaces)
        if cmd.isEmpty { return }
        if cmd == "暂停" || cmd == "停" || cmd == "停止播放" {
            if state.player.isPlaying { state.player.toggle() }
            return
        }
        if ["下一首", "下一曲", "切歌", "换一首", "切下一首",
            "下一首歌"].contains(cmd) {
            state.player.next()
            return
        }
        if ["上一首", "上一曲", "切上一首"].contains(cmd) {
            state.player.previous(force: true)
            return
        }
        // 软件功能指令优先于搜歌/大模型：打开设置、随机播放、
        // 单曲循环、定时关闭、改设置都在这里直接执行
        if appCommand(cmd) {
            if wasPlaying && !state.player.isPlaying
                && state.player.current != nil
                && !cmd.contains("暂停") {
                // 说话时暂停的那首，指令执行完恢复播
                // （切歌类指令自己会起播，不重复按）
                let playsNew = cmd.hasPrefix("播放")
                    || cmd.hasPrefix("播")
                if !playsNew { state.player.toggle() }
            }
            return
        }
        if cmd.contains("我喜欢") && !cmd.hasPrefix("搜索")
            && !cmd.hasPrefix("搜") {
            playLiked()
            return
        }
        // 「播放每日推荐」和只说「每日推荐」都播
        // 网易云每日推荐（登录态那份，拿不到退推荐接口）
        if ["每日推荐", "播放每日推荐", "今日推荐", "播放今日推荐",
            "播放推荐", "推荐歌曲", "播放推荐歌曲"].contains(cmd) {
            Task { @MainActor in
                var songs: [Song] = []
                if let account = AccountStore.account(for: "netease") {
                    songs = await NeteaseDirect.dailySongs(
                        account: account)
                }
                if songs.isEmpty {
                    songs = await API.recommendSongs()
                }
                if !songs.isEmpty {
                    state.player.play(songs: songs, startAt: 0)
                }
            }
            return
        }
        // 指定音源搜索：「用QQ搜索xxx」「在酷狗搜xxx」
        for lead in ["用", "在", ""] {
            var done = false
            for (alias, source) in [("网易云音乐", "netease"),
                                    ("网易云", "netease"),
                                    ("QQ音乐", "qq"), ("QQ", "qq"),
                                    ("酷狗音乐", "kugou"), ("酷狗", "kugou"),
                                    ("汽水音乐", "qishui"), ("汽水", "qishui"),
                                    ("波点音乐", "bodian"), ("波点", "bodian"),
                                    ("Apple Music", "apple"),
                                    ("苹果音乐", "apple"), ("苹果", "apple"),
                                    ("酷我音乐", "kuwo"), ("酷我", "kuwo")]
            where cmd.hasPrefix(lead + alias) {
                var rest = String(cmd.dropFirst(lead.count + alias.count))
                    .trimmingCharacters(in: .whitespaces)
                for prefix in ["搜索一下", "搜一下", "查找", "搜索", "搜"]
                where rest.hasPrefix(prefix) {
                    rest = String(rest.dropFirst(prefix.count))
                        .trimmingCharacters(in: .whitespaces)
                    if !state.selectedSources.contains(source) {
                        state.selectedSources.append(source)
                        state.persist()
                    }
                    state.pendingSearchSource = source
                    state.pendingSearchQuery = rest.isEmpty ? nil : rest
                    state.pendingTab = 3
                    if wasPlaying && !state.player.isPlaying {
                        state.player.toggle()
                    }
                    done = true
                    break
                }
                break
            }
            if done { return }
        }
        // 「搜索xxx」：唤醒搜索页并直接出结果，不自动播放
        for prefix in ["搜索一下", "搜一下", "查找", "搜索", "搜"] {
            if cmd.hasPrefix(prefix) {
                let q = String(cmd.dropFirst(prefix.count))
                    .trimmingCharacters(in: .whitespaces)
                state.pendingSearchQuery = q.isEmpty ? nil : q
                state.pendingTab = 3
                if wasPlaying && !state.player.isPlaying {
                    state.player.toggle()
                }
                return
            }
        }
        // 指定音源：「用QQ音乐播放xxx」「在酷狗放xxx」
        // 「网易云播放xxx」，只去那个源找，不改设置里的音源
        var onlySource: String? = nil
        let sourceAliases: [(String, String)] = [
            ("网易云音乐", "netease"), ("网易云", "netease"),
            ("QQ音乐", "qq"), ("qq音乐", "qq"), ("QQ", "qq"),
            ("酷狗音乐", "kugou"), ("酷狗", "kugou"),
            ("汽水音乐", "qishui"), ("汽水", "qishui"),
            ("波点音乐", "bodian"), ("波点", "bodian"),
            ("Apple Music", "apple"), ("苹果音乐", "apple"),
            ("苹果", "apple"),
            ("酷我音乐", "kuwo"), ("酷我", "kuwo")]
        var cmdBody = cmd
        for lead in ["用", "在", ""] {
            var matched = false
            for (alias, source) in sourceAliases
            where cmdBody.hasPrefix(lead + alias) {
                let rest = String(cmdBody.dropFirst(
                    lead.count + alias.count))
                    .trimmingCharacters(in: .whitespaces)
                if rest.hasPrefix("播放") || rest.hasPrefix("放")
                    || rest.hasPrefix("听") {
                    onlySource = source
                    cmdBody = rest
                    matched = true
                }
                break
            }
            if matched { break }
        }
        var query = cmdBody
        let prefixes = ["请播放一下", "我想听一下", "播放一下", "请播放",
                        "我想听", "听一下", "播放歌曲", "播放歌", "点歌",
                        "来一首", "放一首", "来点", "放点", "播放", "放", "听"]
        for prefix in prefixes {
            if query.hasPrefix(prefix) {
                query = String(query.dropFirst(prefix.count))
                break
            }
        }
        query = query.trimmingCharacters(in: .whitespaces)
        if query.isEmpty || query == "歌曲" || query == "音乐" {
            if state.player.current != nil {
                if !state.player.isPlaying { state.player.toggle() }
            } else {
                playLiked()
            }
            return
        }
        if query == "继续" || query == "继续播放" {
            if state.player.current != nil && !state.player.isPlaying {
                state.player.toggle()
            }
            return
        }
        // 说法绕、天气、心情：让大模型判，判不出退回本地
        if allowSmart && needsSmart(cmd) {
            runSmart(cmd, onlySource: onlySource,
                     wasPlaying: wasPlaying)
            return
        }
        // 风格说法本地兜底：「来点emo rap」「旋律说唱」
        // 按风格搜一队歌放，不当歌名找一首
        let genres = ["旋律说唱", "emo rap", "emo", "说唱",
                      "rap", "饶舌", "R&B", "rnb", "摇滚",
                      "民谣", "电子", "爵士", "古风", "粤语歌",
                      "英文歌", "韩语歌", "日语歌", "情歌",
                      "儿歌", "纯音乐", "钢琴曲"]
        if let genre = genres.first(where: {
            cmd.lowercased().contains($0.lowercased())
        }), cmd.contains("来点") || cmd.contains("来一首")
            || cmd.contains("放") || cmd.contains("听")
            || cmd.count <= genre.count + 4 {
            playGenre(genre)
            return
        }
        // 心情/氛围说法本地兜底（大模型没回也懂）：
        // 「随便来点惬意的歌」从我喜欢挑安静的放，不当歌名搜
        let moodWords = ["惬意", "随便来点", "随便放", "轻松",
                         "舒缓", "慵懒", "放松", "悠闲", "安静",
                         "治愈", "睡前", "慢歌", "抒情"]
        if moodWords.contains(where: cmd.contains) {
            playSlowFromLiked()
            return
        }
        // 播放Asen的歌：按歌手播他的歌，不把「歌」当歌名搜
        if let artist = artistOnlyName(query) {
            searchArtistAndPlay(artist, wasPlaying: wasPlaying, onlySource: onlySource)
            return
        }
        searchAndPlay(query, onlySource: onlySource)
    }

    /// 是不是软件功能指令（反馈显示/不走大模型用）
    static func isAppCommandText(_ raw: String) -> Bool {
        let cmd = raw.trimmingCharacters(in: .whitespaces)
        let exact = ["随机播放", "单曲循环", "顺序播放", "设置",
                     "打开设置", "打开账号", "查看艺人", "查看专辑",
                     "分享", "分享这首", "收藏", "收藏这首",
                     "取消收藏", "重播", "极简模式", "经典模式",
                     "瀑布模式", "默认主页", "取消定时", "关闭定时",
                     "标准音质", "高品质", "无损", "打开播放列表",
                     "播放列表", "打开主页", "打开歌单", "打开我的",
                     "打开播放页", "关闭播放页", "最近播放"]
        if exact.contains(cmd) { return true }
        let prefixes = ["打开", "关闭", "开启", "切换", "切到",
                        "换成", "定时", "收藏", "把这首", "查看",
                        "分享", "新建歌单", "创建歌单", "清除",
                        "清空", "只用", "快进", "快退", "加到"]
        if prefixes.contains(where: cmd.hasPrefix) { return true }
        return cmd.contains("分钟后") || cmd.contains("音质")
            || cmd.contains("音源") || cmd.contains("缓存上限")
    }

    /// 应用内功能：打开页面/设置/账号、改设置、播放模式、
    /// 定时关闭、播歌单、收藏、快进快退。语音能调用软件
    /// 所有功能，认出来就执行回 true，不认回 false 走点歌。
    private static func appCommand(_ cmd: String) -> Bool {
        if cmd.isEmpty { return false }
        let state = AppState.shared
        func go(_ tab: Int, _ name: String) -> Bool {
            state.pendingPlayerVisible = false
            state.pendingTab = tab
            state.showToast(name)
            return true
        }
        switch cmd {
        case "打开搜索", "搜索", "去搜索", "打开搜索页":
            return go(3, "搜索")
        case "打开主页", "回主页", "主页", "打开首页":
            return go(0, "主页")
        case "打开歌单", "歌单", "打开歌单页", "我的歌单":
            return go(1, "歌单")
        case "打开我的", "我的":
            return go(2, "我的")
        case "打开设置", "设置", "去设置", "打开设置页":
            state.pendingPlayerVisible = false
            state.pendingTab = 2
            state.pendingSettings = true
            state.showToast("设置")
            return true
        case "打开账号", "账号", "切换账号", "登录", "打开登录",
             "添加账号", "我的账号":
            state.pendingPlayerVisible = false
            state.pendingTab = 2
            state.pendingAccounts = true
            state.showToast("账号")
            return true
        case "随机播放", "打开随机", "开启随机播放", "随机":
            state.player.setMode(.shuffle)
            state.showToast("随机播放")
            return true
        case "单曲循环", "打开单曲循环", "开启单曲循环", "单曲":
            state.player.setMode(.single)
            state.showToast("单曲循环")
            return true
        case "顺序播放", "打开顺序播放", "关闭随机", "关闭单曲循环":
            state.player.setMode(.sequence)
            state.showToast("顺序播放")
            return true
        case "取消定时", "关闭定时", "取消定时关闭":
            state.player.setSleepTimer(minutes: nil)
            state.showToast("已取消定时")
            return true
        case "打开播放页", "正在播放", "打开播放器":
            state.pendingPlayerVisible = true
            return true
        case "关闭播放页", "收起播放页", "关播放页":
            state.pendingPlayerVisible = false
            return true
        case "播放最近播放", "最近播放", "播最近播放":
            if !state.recent.isEmpty {
                state.player.play(songs: state.recent, startAt: 0)
            } else {
                state.showToast("还没有最近播放")
            }
            return true
        case "播放推荐", "今日推荐", "播放今日推荐":
            Task { @MainActor in
                let songs = await API.recommendSongs()
                if !songs.isEmpty {
                    state.player.play(songs: songs, startAt: 0)
                }
            }
            return true
        case "收藏这首", "收藏当前", "收藏", "喜欢这首":
            if let song = state.player.current,
               !state.isFavorite(song) {
                state.toggleFavorite(song)
                state.showToast("已收藏到" + state.favTargetName)
            }
            return true
        case "取消收藏", "不喜欢这首":
            if let song = state.player.current,
               state.isFavorite(song) {
                state.toggleFavorite(song)
                state.showToast("已取消收藏")
            }
            return true
        case "极简模式", "极简播放器", "换极简":
            state.playerStyle = "极简"; state.persist()
            state.showToast("极简")
            return true
        case "经典模式", "经典播放器", "换经典":
            state.playerStyle = "经典"; state.persist()
            state.showToast("经典")
            return true
        case "唱片模式", "唱片播放器", "换唱片", "黑胶模式":
            state.showToast("唱片样式暂未开放")
            return true
        case "瀑布主页", "瀑布模式", "打开瀑布":
            state.homeStyle = "瀑布"; state.persist()
            return go(0, "瀑布")
        case "默认主页", "关瀑布", "关闭瀑布":
            state.homeStyle = "默认"; state.persist()
            return go(0, "默认主页")
        case "横屏空间", "空间模式":
            state.landStyle = "空间"; state.persist()
            state.showToast("横屏空间")
            return true
        case "横屏蒙太奇", "蒙太奇模式":
            state.landStyle = "蒙太奇"; state.persist()
            state.showToast("横屏蒙太奇")
            return true
        case "横屏跟随", "跟随模式":
            state.landStyle = "跟随"; state.persist()
            state.showToast("横屏跟随")
            return true
        case "打开翻译", "显示翻译":
            state.player.showTranslation = true
            return true
        case "关闭翻译", "隐藏翻译":
            state.player.showTranslation = false
            return true
        case "快进", "快进十五秒", "往后十五秒":
            state.player.seek(to: state.player.currentTime + 15)
            return true
        case "快退", "快退十五秒", "往前十五秒", "后退十五秒":
            state.player.seek(to: max(0, state.player.currentTime - 15))
            return true
        case "打开强制全屏", "强制全屏":
            state.forceFullscreen = true; state.persist()
            return true
        case "关闭强制全屏":
            state.forceFullscreen = false; state.persist()
            return true
        case "打开歌词居左", "歌词居左":
            state.lyricLeft = true; state.persist()
            state.showToast("歌词居左")
            return true
        case "关闭歌词居左", "歌词居中":
            state.lyricLeft = false; state.persist()
            state.showToast("歌词居中")
            return true
        case "打开歌单封面", "显示歌单封面", "打开歌曲封面":
            state.songCoverOn = true; state.persist()
            state.showToast("歌单内歌曲封面已打开")
            return true
        case "关闭歌单封面", "隐藏歌单封面", "关闭歌曲封面":
            state.songCoverOn = false; state.persist()
            state.showToast("歌单内歌曲封面已关闭")
            return true
        case "打开无缝衔接", "开启无缝衔接", "切歌无缝衔接":
            state.gaplessOn = true; state.persist()
            state.player.refreshGapless()
            state.showToast("切歌无缝衔接已打开")
            return true
        case "关闭无缝衔接":
            state.gaplessOn = false; state.persist()
            state.player.refreshGapless()
            state.showToast("切歌无缝衔接已关闭")
            return true
        case "打开自动缓存", "开启自动缓存":
            state.autoDownload = true; state.persist()
            state.showToast("自动缓存已打开")
            return true
        case "关闭自动缓存":
            state.autoDownload = false; state.persist()
            state.showToast("自动缓存已关闭")
            return true
        case "打开灵动岛团子", "显示团子":
            state.islandMascotOn = true; state.persist()
            state.showToast("灵动岛团子已打开")
            return true
        case "关闭灵动岛团子", "隐藏团子", "去掉团子":
            state.islandMascotOn = false; state.persist()
            state.showToast("灵动岛团子已关闭")
            return true
        case "团子大眼睛", "大眼睛":
            state.islandEyeSize = "大眼睛"; state.persist()
            state.showToast("大眼睛")
            return true
        case "团子小眼睛", "小眼睛":
            state.islandEyeSize = "小眼睛"; state.persist()
            state.showToast("小眼睛")
            return true
        case "每日推荐模式", "首页每日推荐":
            state.homeRecommendMode = "每日推荐"; state.persist()
            state.showToast("每日推荐")
            return true
        case "无限推荐", "无限推荐模式", "首页无限推荐":
            state.homeRecommendMode = "无限"; state.persist()
            state.showToast("无限推荐")
            return true
        case "清除下载", "清空下载", "清除歌曲缓存":
            state.player.songCache.clearAll()
            state.showToast("已清除下载")
            return true
        case "清除封面", "清除封面缓存", "清空封面缓存":
            state.coverCache.clearAll()
            state.showToast("已清除封面")
            return true
        case "标准音质", "音质标准", "切换标准音质":
            state.audioQuality = "标准"; state.persist()
            API.clearSourceCaches()
            state.showToast("音质：标准")
            return true
        case "高品质音质", "音质高品质", "切换高品质", "高品质":
            state.audioQuality = "高品质"; state.persist()
            API.clearSourceCaches()
            state.showToast("音质：高品质")
            return true
        case "无损音质", "音质无损", "切换无损", "无损":
            state.audioQuality = "无损"; state.persist()
            API.clearSourceCaches()
            state.showToast("音质：无损")
            return true
        case "查看艺人", "打开艺人", "艺人页", "这个歌手":
            state.pendingVoiceArtist = true
            return true
        case "查看专辑", "打开专辑", "专辑页", "这张专辑":
            state.pendingVoiceAlbums = true
            return true
        case "分享", "分享这首", "分享歌曲":
            if let song = state.player.current {
                presentSongShare(song)
            }
            return true
        case "打开播放列表", "播放列表", "查看播放列表":
            state.pendingPlayerVisible = true
            state.showToast("播放列表")
            return true
        case "重播", "再来一遍", "重新播放这首", "从头播放":
            if state.player.current != nil {
                state.player.seek(to: 0)
                if !state.player.isPlaying { state.player.toggle() }
            }
            return true
        default:
            break
        }
        // 定时关闭：「10分钟后关闭」「定时30分钟」「半小时后暂停」
        if let minutes = sleepMinutes(cmd) {
            state.player.setSleepTimer(minutes: minutes)
            state.showToast("\(minutes) 分钟后暂停")
            return true
        }
        // 快进/快退带秒数：「快进30秒」「往前10秒」
        if let delta = seekDelta(cmd) {
            state.player.seek(
                to: max(0, state.player.currentTime + delta))
            return true
        }
        // 音源开关：「打开酷狗音源」「关闭QQ音源」「只用网易云」
        if sourceCommand(cmd) { return true }
        // 缓存上限：「歌曲缓存上限3G」「封面缓存2G」
        if cacheCommand(cmd) { return true }
        // 切换账号：「切到酷狗账号」「换成QQ账号」
        if accountCommand(cmd) { return true }
        // 新建歌单：「新建歌单叫旅行」
        for prefix in ["新建歌单叫", "新建歌单", "创建歌单叫",
                       "创建歌单"] where cmd.hasPrefix(prefix) {
            let name = String(cmd.dropFirst(prefix.count))
                .trimmingCharacters(in: .whitespaces)
            if !name.isEmpty {
                state.localPlaylists.append(LocalPlaylist(
                    id: "voice-\(Int(Date().timeIntervalSince1970))",
                    name: name, songs: []))
                state.persist()
                state.showToast("已新建歌单\(name)")
                return true
            }
        }
        // 把这首加到某歌单 / 收藏到某歌单设为默认
        if addToPlaylistCommand(cmd) { return true }
        // 播放<歌单名>：本地歌单和同步歌单都认
        for prefix in ["播放歌单", "播放"] where cmd.hasPrefix(prefix) {
            let name = String(cmd.dropFirst(prefix.count))
                .trimmingCharacters(in: .whitespaces)
            if let pl = state.localPlaylists.first(where: {
                API.normalizeName($0.name) == API.normalizeName(name)
            }), !pl.songs.isEmpty {
                state.player.play(songs: pl.songs, startAt: 0)
                return true
            }
            if let pl = state.syncedPlaylists.first(where: {
                API.normalizeName($0.name) == API.normalizeName(name)
            }) {
                Task { @MainActor in
                    if let cached = PlaylistCache.cached("pl-\(pl.id)"),
                       !cached.songs.isEmpty {
                        state.player.play(songs: cached.songs, startAt: 0)
                        return
                    }
                    let fetched = await API.playlistSongs(id: pl.id)
                    if !fetched.songs.isEmpty {
                        state.player.play(songs: fetched.songs, startAt: 0)
                    }
                }
                return true
            }
        }
        return false
    }

    /// 语音分享：弹系统分享面板
    private static func presentShare(_ items: [Any]) {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).first,
              let root = scene.windows.first(
                where: { $0.isKeyWindow })?.rootViewController
        else { return }
        var top = root
        while let presented = top.presentedViewController {
            top = presented
        }
        let vc = UIActivityViewController(
            activityItems: items, applicationActivities: nil)
        vc.popoverPresentationController?.sourceView = top.view
        top.present(vc, animated: true)
    }

    /// 中文数字转整数（定时/快进秒数用）
    private static func chineseNumber(_ s: String) -> Int? {
        if let n = Int(s) { return n }
        let digits: [Character: Int] = [
            "零": 0, "一": 1, "二": 2, "两": 2, "三": 3,
            "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
        if s == "十" { return 10 }
        if let i = s.firstIndex(of: "十") {
            let left = String(s[..<i])
            let right = String(s[s.index(after: i)...])
            let tens = left.isEmpty ? 1 : (digits[left.first ?? " "] ?? 0)
            let ones = right.isEmpty ? 0 : (digits[right.first ?? " "] ?? 0)
            return tens * 10 + ones
        }
        if s.count == 1, let d = digits[s.first ?? " "] { return d }
        return nil
    }

    /// 「10分钟后关闭/定时30分钟/半小时后暂停/1小时后关」
    private static func sleepMinutes(_ cmd: String) -> Int? {
        let verbs = ["关闭", "暂停", "停止", "关掉", "定时"]
        guard verbs.contains(where: cmd.contains) else { return nil }
        if cmd.contains("半小时") { return 30 }
        for unit in ["分钟", "分", "小时"] {
            guard let r = cmd.range(of: unit) else { continue }
            let before = String(cmd[..<r.lowerBound])
            let tail = String(before.suffix(4))
            for len in stride(from: min(4, tail.count),
                              through: 1, by: -1) {
                if let n = chineseNumber(String(tail.suffix(len))),
                   n > 0 {
                    return unit == "小时" ? n * 60 : n
                }
            }
        }
        return nil
    }

    /// 「快进30秒/往后10秒/快退十五秒/往前5秒」
    private static func seekDelta(_ cmd: String) -> Double? {
        let forward = ["快进", "往后", "向后"]
        let backward = ["快退", "往前", "向前", "后退"]
        let isF = forward.contains(where: cmd.hasPrefix)
        let isB = backward.contains(where: cmd.hasPrefix)
        guard isF || isB else { return nil }
        var rest = cmd
        for p in forward + backward where rest.hasPrefix(p) {
            rest = String(rest.dropFirst(p.count))
            break
        }
        rest = rest.replacingOccurrences(of: "秒", with: "")
        let seconds = chineseNumber(rest) ?? 15
        return Double(isF ? seconds : -seconds)
    }

    private static let sourceAliases: [(String, String)] = [
        ("网易云", "netease"), ("QQ音乐", "qq"), ("QQ", "qq"),
        ("酷狗", "kugou"), ("汽水", "qishui"), ("波点", "bodian"),
        ("Apple Music", "apple"), ("苹果音乐", "apple"),
        ("苹果", "apple")]

    /// 音源开关/只用某源/全部音源
    private static func sourceCommand(_ cmd: String) -> Bool {
        let state = AppState.shared
        if ["打开全部音源", "全部音源", "开启全部音源"].contains(cmd) {
            for s in MusicSource.all {
                state.setSource(s, enabled: true)
            }
            state.showToast("全部音源已打开")
            return true
        }
        for (alias, source) in sourceAliases {
            if cmd == "只用\(alias)" || cmd == "只用\(alias)音源"
                || cmd == "只听\(alias)" {
                for s in MusicSource.all {
                    state.setSource(s, enabled: s == source)
                }
                state.showToast("只用\(MusicSource.name(source))")
                return true
            }
            if ["打开\(alias)音源", "开启\(alias)音源",
                "打开\(alias)"].contains(cmd) {
                state.setSource(source, enabled: true)
                state.showToast("\(MusicSource.name(source))音源已打开")
                return true
            }
            if ["关闭\(alias)音源", "关掉\(alias)音源",
                "关闭\(alias)"].contains(cmd) {
                state.setSource(source, enabled: false)
                state.showToast("\(MusicSource.name(source))音源已关闭")
                return true
            }
        }
        return false
    }

    /// 缓存上限：「歌曲缓存上限3G」「封面缓存2G」
    private static func cacheCommand(_ cmd: String) -> Bool {
        let state = AppState.shared
        let isCover = cmd.contains("封面缓存")
        let isSong = cmd.contains("歌曲缓存")
            || cmd.contains("下载上限") || cmd.contains("缓存上限")
        guard isCover || isSong else { return false }
        let digits = cmd.filter { $0.isNumber || $0 == "." }
        guard let gb = Double(digits), gb >= 0.1, gb <= 20
        else { return false }
        if isCover {
            state.coverCacheGB = gb
            state.coverCacheCustom = ![1, 2, 3, 4, 5].contains(gb)
            state.applyCoverCacheLimit()
            state.showToast("封面缓存上限 \(Int(gb))G")
        } else {
            state.cacheGB = gb
            state.cacheCustom = ![1, 2, 3, 4, 5].contains(gb)
            state.applyCacheLimit()
            state.showToast("歌曲缓存上限 \(Int(gb))G")
        }
        state.persist()
        return true
    }

    /// 切账号：「切到酷狗账号」「换成QQ账号」，
    /// 没那个账号就打开账号页让她登
    private static func accountCommand(_ cmd: String) -> Bool {
        let state = AppState.shared
        for lead in ["切到", "换成", "切换到", "换到"]
        where cmd.hasPrefix(lead) {
            let rest = String(cmd.dropFirst(lead.count))
            for (alias, source) in sourceAliases
            where rest.hasPrefix(alias) {
                if let account = state.accounts.first(
                    where: { $0.platform == source }) {
                    state.switchAccount(account)
                } else {
                    state.pendingPlayerVisible = false
                    state.pendingTab = 2
                    state.pendingAccounts = true
                    state.showToast(
                        "还没登录\(MusicSource.name(source))")
                }
                return true
            }
        }
        return false
    }

    /// 「把这首加到旅行歌单」「收藏到Mof歌单」
    private static func addToPlaylistCommand(
        _ cmd: String) -> Bool {
        let state = AppState.shared
        for prefix in ["把这首收藏到", "把这首歌收藏到",
                       "收藏这首到", "收藏这首歌到",
                       "把这首加到", "把这首歌加到", "加到",
                       "收藏到"] where cmd.hasPrefix(prefix) {
            var name = String(cmd.dropFirst(prefix.count))
                .trimmingCharacters(in: .whitespaces)
            if name.hasSuffix("歌单") {
                name = String(name.dropLast(2))
            }
            if name == "我喜欢" || name == "我喜欢的音乐" {
                state.favTarget = "liked"
                state.persist()
                if let song = state.player.current,
                   !state.isFavorite(song) {
                    state.toggleFavorite(song)
                }
                state.showToast("已收藏到我喜欢的音乐")
                return true
            }
            if let pl = state.localPlaylists.first(where: {
                API.normalizeName($0.name)
                    == API.normalizeName(name)
                    || API.normalizeName($0.name)
                    == API.normalizeName(name + "歌单")
            }) {
                if let song = state.player.current {
                    state.addToLocalPlaylist(pl.id, song: song)
                }
                return true
            }
        }
        return false
    }

    // MARK: - 智能层（大模型只判绕的说法/天气/心情，GLM-4.7-Flash，免费额度）

    /// 清楚指令本地马上执行；带场景、情绪、天气，
    /// 或说法绕的才问大模型。判错了也只是多等一秒，
    /// 大模型没回就退回本地原来的路。
    static func needsSmart(_ raw: String) -> Bool {
        var cmd = corrected(raw, songs: playlistSongs())
            .trimmingCharacters(in: .whitespacesAndNewlines)
        for mark in ["。", "，", ",", ".", "！", "!", "？", "?"] {
            cmd = cmd.replacingOccurrences(of: mark, with: "")
        }
        if cmd.isEmpty { return false }
        let clear = ["暂停", "停", "停止播放", "下一首", "下一曲",
                     "切歌", "换一首", "上一首", "上一曲",
                     "每日推荐", "播放每日推荐", "今日推荐",
                     "播放今日推荐"]
        if clear.contains(cmd) { return false }
        if isAppCommandText(cmd) { return false }
        // 风格/心情来点歌本地组队列播，不问大模型、
        // 不开搜索页：播一首，其余进播放列表
        let genreMood = ["旋律说唱", "emo", "说唱", "rap",
                         "饶舌", "摇滚", "民谣", "电子", "爵士",
                         "古风", "粤语歌", "英文歌", "韩语歌",
                         "日语歌", "情歌", "纯音乐", "钢琴曲",
                         "惬意", "随便来点", "轻松", "舒缓"]
        if genreMood.contains(where: {
            cmd.lowercased().contains($0.lowercased())
        }) { return false }
        if cmd.hasPrefix("搜索") || cmd.hasPrefix("搜") { return false }
        let markers = ["天气", "下雨吗", "冷不冷", "热不热", "带伞",
                       "心情", "开心", "难过", "不高兴", "想哭",
                       "好累", "累了", "烦死", "无聊", "你好",
                       "你是谁", "晚安", "早上好", "笑话",
                       "不要现场", "不要live", "不要Live", "录音室版",
                       "慢一点", "快一点", "适合", "那首", "那个",
                       "安静", "治愈", "下雨天", "雨天", "睡前", "惬意",
                       "随便", "轻松", "舒缓", "慵懒", "放松",
                       "舒服", "悠闲", "慢歌", "抒情", "温柔", "emo",
                       "说唱", "rap", "旋律说唱", "饶舌",
                       "开车", "运动", "刚才", "再来一遍", "重播",
                       "换个", "类似", "氛围", "轻快", "伤感",
                       "热血", "怀旧", "别放", "不要放"]
        if markers.contains(where: cmd.contains) { return true }
        // 没点歌动词的整句话（我今天……/能不能……）多半是闲聊
        let verbs = ["播放", "放", "听", "来一首", "来点", "点歌"]
        if !verbs.contains(where: cmd.hasPrefix),
           ["我", "今天", "能不能", "有没有", "怎么样", "吗"]
            .contains(where: cmd.contains), cmd.count >= 4 {
            return true
        }
        return false
    }

    private struct SmartIntent: Decodable {
        var action: String
        var artist: String?
        var title: String?
        var query: String?
        var source: String?
        var excludeLive: Bool?
        var reply: String?
        var mood: String?
    }

    /// 只发识别文字、当前歌曲、常听歌手名，
    /// 不发账号凭证、不发歌单全量。9 秒没回就作废
    /// （实测模型常 4 秒多才回，4 秒作废等于白问）。
    private static func fetchSmartIntent(
        _ cmd: String) async -> SmartIntent? {
        let state = AppState.shared
        var body: [String: Any] = [
            "text": String(cmd.prefix(80)),
            "candidates": Array(artistNames(playlistSongs()).prefix(15)),
            "hasLiked": !state.accountLikedSongs.isEmpty
                || !state.favorites.isEmpty,
        ]
        if let current = state.player.current {
            body["current"] = ["title": current.title,
                               "artist": current.artist]
        }
        guard let url = URL(
            string: "https://mmmmmof.us.ci/api/voice-intent"),
              let data = try? JSONSerialization.data(
                withJSONObject: body) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json",
                     forHTTPHeaderField: "Content-Type")
        req.httpBody = data
        req.timeoutInterval = 9
        guard let (out, resp) = try? await URLSession.shared
            .data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return try? JSONDecoder().decode(SmartIntent.self, from: out)
    }

    private static func runSmart(_ cmd: String,
                                 onlySource: String?,
                                 wasPlaying: Bool) {
        let state = AppState.shared
        Task { @MainActor in
            guard let intent = await fetchSmartIntent(cmd) else {
                // 大模型没回/没额度：退回本地，不卡播放
                VoiceInput.shared.markSmartPlaying()
                run(cmd, wasPlaying: wasPlaying, allowSmart: false)
                return
            }
            let source = (intent.source?.isEmpty == false)
                ? intent.source : onlySource
            let excludeLive = intent.excludeLive == true
            switch intent.action {
            case "weather":
                VoiceInput.shared.showSmartReply(
                    intent.reply ?? "天气没查到，等下再问我。",
                    seconds: 5.5)
                if wasPlaying && state.player.current != nil
                    && !state.player.isPlaying {
                    state.player.toggle()
                }
            case "chat":
                VoiceInput.shared.showSmartReply(
                    intent.reply ?? "嗯，我在听。", seconds: 4.5)
                if intent.mood == "slow" {
                    playSlowFromLiked()
                } else if wasPlaying && state.player.current != nil
                            && !state.player.isPlaying {
                    state.player.toggle()
                }
            case "replay":
                VoiceInput.shared.markSmartPlaying()
                if state.player.current != nil {
                    state.player.seek(to: 0)
                    if !state.player.isPlaying {
                        state.player.toggle()
                    }
                } else {
                    run(cmd, wasPlaying: wasPlaying,
                        allowSmart: false)
                }
            case "search":
                let q = intent.query ?? intent.title ?? ""
                state.pendingSearchQuery = q.isEmpty ? nil : q
                state.pendingTab = 3
                VoiceInput.shared.showSmartReply(
                    q.isEmpty ? "打开搜索" : "搜索" + q, seconds: 1.5)
                if wasPlaying && !state.player.isPlaying {
                    state.player.toggle()
                }
            case "play":
                VoiceInput.shared.markSmartPlaying()
                let artist = intent.artist ?? ""
                let title = intent.title ?? ""
                let query = intent.query ?? ""
                if !artist.isEmpty && !title.isEmpty {
                    searchAndPlay(artist + "的" + title,
                                  onlySource: source,
                                  excludeLive: excludeLive)
                } else if !artist.isEmpty {
                    searchArtistAndPlay(artist,
                                        wasPlaying: wasPlaying,
                                        onlySource: source,
                                        excludeLive: excludeLive)
                } else if !title.isEmpty {
                    searchAndPlay(title, onlySource: source,
                                  excludeLive: excludeLive)
                } else if !query.isEmpty {
                    moodSearch(query, onlySource: source)
                } else if excludeLive,
                          let current = state.player.current {
                    // 只说不要现场版：同一首换录音室版
                    var name = current.title
                    for mark in ["(Live)", "（Live）", "Live版",
                                 "现场版", "(现场)"] {
                        name = name.replacingOccurrences(
                            of: mark, with: "",
                            options: .caseInsensitive)
                    }
                    searchAndPlay(
                        current.artist + "的"
                            + name.trimmingCharacters(
                                in: .whitespaces),
                        onlySource: source, excludeLive: true)
                } else {
                    run(cmd, wasPlaying: wasPlaying,
                        allowSmart: false)
                }
            default:
                if let reply = intent.reply, !reply.isEmpty {
                    VoiceInput.shared.showSmartReply(
                        reply, seconds: 3.5)
                    if wasPlaying && state.player.current != nil
                        && !state.player.isPlaying {
                        state.player.toggle()
                    }
                } else {
                    VoiceInput.shared.markSmartPlaying()
                    run(cmd, wasPlaying: wasPlaying,
                        allowSmart: false)
                }
            }
        }
    }

    /// 心情不好顺手放她喜欢里的慢歌：先挑标题看着安静的，
    /// 没有就从我喜欢第一首放，不乱放外面的歌。
    private static func playSlowFromLiked() {
        let state = AppState.shared
        Task { @MainActor in
            var songs = state.accountLikedSongs
            if songs.isEmpty { songs = state.favorites }
            if songs.isEmpty { songs = state.recent }
            songs = songs.filter { !isLiveTitle($0) }
            if songs.isEmpty {
                songs = await API.recommendSongs()
                    .filter { !isLiveTitle($0) }
            }
            guard !songs.isEmpty else { return }
            let calm = ["安静", "夜", "雨", "梦", "月", "慢",
                        "治愈", "温柔", "星", "海", "风"]
            let index = songs.firstIndex { song in
                calm.contains(where: song.title.contains)
            } ?? 0
            state.player.play(songs: songs, startAt: index)
        }
    }

    /// 按风格找歌组队列：「emo rap」「旋律说唱」
    private static func playGenre(_ genre: String) {
        moodSearch(genre, onlySource: nil)
    }

    /// 场景/风格点歌：按词搜，只留非 Live/非 DJ/非翻唱
    /// 的整队列播。只搜选中的音源。
    private static func moodSearch(_ query: String,
                                   onlySource: String?) {
        let state = AppState.shared
        Task { @MainActor in
            let order = ["netease", "qq", "kugou", "qishui",
                         "bodian"]
            for source in (onlySource.map { [$0] }
                           ?? order.filter {
                               state.selectedSources.contains($0)
                           }) {
                let hits = await API.search(query, source: source,
                                            timeout: 6)
                let songs = hits.filter { song in
                    let t = song.title.lowercased()
                    return !isLiveTitle(song)
                        && !t.contains("dj") && !t.contains("remix")
                        && !t.contains("翻唱") && !t.contains("伴奏")
                }
                if !songs.isEmpty {
                    state.player.play(songs: songs, startAt: 0)
                    return
                }
            }
            state.showToast("没找到合适的")
            VoiceInput.shared.markConfused("没找到")
        }
    }

    private static func isLiveTitle(_ song: Song) -> Bool {
        let t = song.title.lowercased()
        return t.contains("live") || t.contains("现场")
            || t.contains("演唱会")
    }

    /// 「Asen的歌 / Asen的歌曲 / 歌手Asen的歌」认成只说歌手；
    /// 单说 Asen / GALI 也按歌手播。带具体歌名的不走这里。
    private static func artistOnlyName(_ query: String) -> String? {
        var name = query.trimmingCharacters(in: .whitespaces)
        if name == "Asen" || name == "GALI" || name == "SASIOVERLXRD" {
            return name
        }
        if name.hasPrefix("歌手") {
            name = String(name.dropFirst(2))
                .trimmingCharacters(in: .whitespaces)
        }
        for suffix in ["的歌曲", "的音乐", "的歌儿", "的歌", "歌曲"] {
            guard name.hasSuffix(suffix) else { continue }
            let artist = String(name.dropLast(suffix.count))
                .trimmingCharacters(in: .whitespaces)
            if !artist.isEmpty && artist.count <= 20
                && !artist.contains("的") {
                return corrected(artist)
            }
            return nil
        }
        return nil
    }

    /// 歌手整名对上才算他的歌；他是主唱排前面，
    /// 只是合作/feat 的排后面，不混别人的歌。
    private static func artistRank(_ song: Song, want: String) -> Int? {
        let tokens = API.artistTokens(song.artist)
        if let first = tokens.first,
           first == want
            || (want.count >= 3 && first.hasSuffix(want)) {
            return 0
        }
        if tokens.contains(where: {
            $0 == want || (want.count >= 3 && $0.hasSuffix(want))
        }) {
            return 1
        }
        return nil
    }

    private static func rankedArtistSongs(_ songs: [Song],
                                          want: String) -> [Song] {
        // 不优先 Live：非 Live 先，主唱再排合作前面，
        // 同一档里保持原来的热门顺序
        func liveRank(_ song: Song) -> Int {
            let title = song.title.lowercased()
            return title.contains("live") || title.contains("演唱会")
                || title.contains("现场") || title.contains("demo")
                ? 1 : 0
        }
        return songs.enumerated()
            .compactMap { item -> (Int, Int, Int, Song)? in
                guard let rank = artistRank(item.element, want: want)
                else { return nil }
                return (liveRank(item.element), rank,
                        item.offset, item.element)
            }
            .sorted { ($0.0, $0.1, $0.2) < ($1.0, $1.1, $1.2) }
            .map { $0.3 }
    }

    /// 「播放xxx的歌」酷我热门优先：酷我搜歌手回来的顺序
    /// 就是热门顺序（周杰伦发如雪、晴天在前），认准歌手
    /// 整名对上（艾志恒Asen 这种名字尾巴对上也算）就播，
    /// 主唱排前面、合作排后面，热门顺序不打乱。
    /// 以前先认网易云艺人：Asen 只认整名对上的那个小号，
    /// 艾志恒Asen 被漏掉，播出来是别人的歌。
    /// 酷我认不到再认艺人（整名/尾巴/别名对上里挑歌最多
    /// 的）、再她歌单、再网易云、QQ。
    private static func searchArtistAndPlay(_ rawArtist: String,
                                            wasPlaying: Bool,
                                            onlySource: String? = nil,
                                            excludeLive: Bool = false) {
        let state = AppState.shared
        let artist = corrected(rawArtist)
            .trimmingCharacters(in: .whitespaces)
        let want = API.normalizeName(artist)
        func ranked(_ songs: [Song]) -> [Song] {
            let out = rankedArtistSongs(songs, want: want)
            return excludeLive ? out.filter { !isLiveTitle($0) } : out
        }
        Task { @MainActor in
            if let onlySource {
                let hits = await API.search(artist, source: onlySource,
                                            timeout: 6)
                let songs = ranked(hits)
                if !songs.isEmpty {
                    state.player.play(songs: songs, startAt: 0)
                    return
                }
                state.showToast("没找到" + artist + "的歌")
                VoiceInput.shared.markConfused("没找到")
                return
            }
            let kuwoHits = await API.search(artist, source: "kuwo",
                                            timeout: 6)
            let kuwoSongs = ranked(kuwoHits)
            if !kuwoSongs.isEmpty {
                state.player.play(songs: kuwoSongs, startAt: 0)
                return
            }
            let artists = await API.searchArtists(artist)
            let exact = artists.enumerated().filter {
                let name = API.normalizeName($0.element.name)
                return name == want
                    || (want.count >= 3 && name.hasSuffix(want))
                    || API.normalizeName($0.element.alias) == want
            }
            if let match = exact.max(by: {
                ($0.element.musicSize, -$0.offset)
                    < ($1.element.musicSize, -$1.offset)
            })?.element {
                let result = await API.artistSongs(
                    id: match.id, name: match.name, alias: match.alias)
                let songs = ranked(result.songs)
                if !songs.isEmpty {
                    state.player.play(songs: songs, startAt: 0)
                    return
                }
                let rest = excludeLive
                    ? result.songs.filter { !isLiveTitle($0) }
                    : result.songs
                if !rest.isEmpty {
                    state.player.play(songs: rest, startAt: 0)
                    return
                }
            }
            let mine = ranked(playlistSongs())
            if !mine.isEmpty {
                state.player.play(songs: mine, startAt: 0)
                return
            }
            for source in ["netease", "qq"] {
                let hits = await API.search(artist, source: source,
                                            timeout: 6)
                let songs = ranked(hits)
                if !songs.isEmpty {
                    state.player.play(songs: songs, startAt: 0)
                    return
                }
            }
            state.showToast("没找到" + artist + "的歌")
            VoiceInput.shared.markConfused("没找到")
            if wasPlaying && state.player.current != nil
                && !state.player.isPlaying {
                state.player.toggle()
            }
        }
    }

    private static func playLiked() {
        let state = AppState.shared
        Task { @MainActor in
            // 语音我喜欢也跟账号换：有账号播当前账号那份，
            // 还没拉到就现拉这个账号的，不播 UID/本地那份
            var songs: [Song] = []
            if let account = state.activeAccount {
                songs = state.accountLikedSongs
                if songs.isEmpty {
                    let pls = await ProviderAPI.playlists(
                        account: account)
                    if let liked = pls.first(where: { $0.liked }) {
                        songs = await ProviderAPI.playlistSongs(
                            account: account, playlist: liked)
                    }
                }
            } else {
                songs = state.favorites
                if let playlist = state.likedPlaylist {
                    let result = await API.playlistSongs(
                        id: playlist.id)
                    if !result.songs.isEmpty { songs = result.songs }
                }
            }
            if songs.isEmpty {
                state.showToast("先同步我喜欢的音乐")
                VoiceInput.shared.markConfused("没找到")
                return
            }
            state.player.play(songs: songs, startAt: 0)
        }
    }

    /// 「播放xxx」优先歌名；「播放xxx的xx」歌手是硬条件：
    /// 歌名对上但歌手不对的一律不播（GALI《悬浮术》、
    /// 罗言《红》都栽在这：酷我先回来一首同名别人的，
    /// 旧逻辑歌名满分就停、不再查别的源）。
    /// 先她歌单、再艺人曲库、再三源，都只认歌手整名对上。
    private static func searchAndPlay(_ query: String, onlySource: String? = nil,
                                      excludeLive: Bool = false) {
        let state = AppState.shared
        var artist = ""
        var title = query
        if let range = query.range(of: "的") {
            let before = String(query[..<range.lowerBound])
                .trimmingCharacters(in: .whitespaces)
            let after = String(query[range.upperBound...])
                .trimmingCharacters(in: .whitespaces)
            if !before.isEmpty && !after.isEmpty && before.count <= 12 {
                artist = before
                title = after
            }
        }
        let wantTitle = API.normalizeName(title)
        let wantArtist = API.normalizeName(artist)
        func titleScore(_ song: Song) -> Int {
            let songTitle = API.normalizeName(song.title)
            if songTitle.isEmpty || wantTitle.isEmpty { return 0 }
            if songTitle == wantTitle { return 100 }
            // 《红》这种一两个字的歌名，只认完全对上，
            // 不认《红色》之类沾边的
            if wantTitle.count <= 2 { return 0 }
            if songTitle.hasPrefix(wantTitle)
                || wantTitle.hasPrefix(songTitle) { return 40 }
            if songTitle.contains(wantTitle)
                || wantTitle.contains(songTitle) { return 25 }
            return 0
        }
        func score(_ song: Song) -> Int {
            var value = titleScore(song)
            if !artist.isEmpty, let rank = artistRank(song,
                                                       want: wantArtist) {
                value += rank == 0 ? 40 : 30
            }
            let raw = song.title.lowercased()
            let asked = query.lowercased()
            for mark in ["live", "dj", "remix", "翻唱", "伴奏", "现场版"]
            where raw.contains(mark) && !asked.contains(mark) {
                value -= 25
            }
            return value
        }
        // 说了歌手就只认这个歌手的；没说歌手只认歌名
        func eligible(_ song: Song) -> Bool {
            if excludeLive && isLiveTitle(song) { return false }
            if titleScore(song) == 0 { return false }
            if artist.isEmpty { return true }
            return artistRank(song, want: wantArtist) != nil
        }
        Task { @MainActor in
            if !artist.isEmpty && onlySource == nil {
                // 先她自己的歌单：歌手歌名都对上就是那首
                let mine = rankedArtistSongs(playlistSongs(),
                                             want: wantArtist)
                if let hit = mine.first(where: {
                    API.normalizeName($0.title) == wantTitle
                        && !(excludeLive && isLiveTitle($0))
                }), let index = mine.firstIndex(where: {
                    $0.key == hit.key
                }) {
                    state.player.play(songs: mine, startAt: index)
                    return
                }
                // 再艺人曲库：认准艺人，在他的歌里找这首
                let artists = await API.searchArtists(artist)
                let exact = artists.enumerated().filter {
                    API.normalizeName($0.element.name) == wantArtist
                        || API.normalizeName($0.element.alias)
                            == wantArtist
                }
                if let match = exact.max(by: {
                    ($0.element.musicSize, -$0.offset)
                        < ($1.element.musicSize, -$1.offset)
                })?.element {
                    let result = await API.artistSongs(
                        id: match.id, name: match.name,
                        alias: match.alias)
                    if let index = result.songs.firstIndex(where: {
                        API.normalizeName($0.title) == wantTitle
                            && artistRank($0, want: wantArtist) != nil
                            && !(excludeLive && isLiveTitle($0))
                    }) {
                        state.player.play(songs: result.songs,
                                          startAt: index)
                        return
                    }
                }
            }
            var bestHits: [Song] = []
            var bestIndex = 0
            var bestScore = -1
            for source in (onlySource.map { [$0] } ?? ["kuwo", "netease", "qq"]) {
                // 先「歌手 歌名」搜，没认准的再只搜歌名过滤歌手
                let queries = artist.isEmpty
                    ? [title] : [artist + " " + title, title]
                for text in queries {
                    let hits = await API.search(text, source: source,
                                                timeout: 6)
                    for (i, song) in hits.enumerated()
                    where eligible(song) {
                        let value = score(song)
                        if value > bestScore {
                            bestScore = value
                            // 说了歌手，队列只留认准的，
                            // 下一首不混进同名别人的
                            bestHits = artist.isEmpty ? hits
                                : hits.filter { eligible($0) }
                                    .sorted { score($0) > score($1) }
                            bestIndex = artist.isEmpty ? i : 0
                        }
                    }
                    // 歌名歌手都对上才停；只有歌名对上不停
                    if bestScore >= (artist.isEmpty ? 100 : 130) {
                        break
                    }
                }
                if bestScore >= (artist.isEmpty ? 100 : 130) { break }
            }
            if bestScore >= 25 {
                state.player.play(songs: bestHits, startAt: bestIndex)
                return
            }
            if artist.isEmpty {
                searchArtistAndPlay(title, wasPlaying: false)
                return
            }
            // 认不到这个歌手的这首就不播别人的
            state.showToast("没找到" + artist + "的" + title)
            VoiceInput.shared.markConfused("没找到")
        }
    }
}

/// 语音文字照小样：左对齐大字，词一个个从模糊到清晰、
/// 从下面 8pt 浮上来，0.55 秒；已出的词不动，新词才动。
/// 字号 clamp(31, 屏宽 8.6%, 43)，800 粗，字距 -1.5%。
struct VoiceOverlay: View {
    let mascotOn: Bool
    let smallEyes: Bool
    @ObservedObject var voice = VoiceInput.shared
    /// 松手后岛先缩回真岛大小再消失，照视频开关闭画
    @State private var shown = false
    @State private var closing = false

    /// 照小样分词：英文按词、中文按词段；词之间的空格标点
    /// 跟在前一个词后面，识别什么显示什么，不丢字。
    private var tokens: [String] {
        if voice.cancelArmed { return ["松手取消"] }
        let text = voice.text
        if text.isEmpty { return [] }
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        var result: [String] = []
        var cursor = text.startIndex
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) {
            range, _ in
            if cursor < range.lowerBound {
                let gap = String(text[cursor..<range.lowerBound])
                if result.isEmpty { result.append(gap) }
                else { result[result.count - 1] += gap }
            }
            result.append(String(text[range]))
            cursor = range.upperBound
            return true
        }
        if cursor < text.endIndex {
            let tail = String(text[cursor..<text.endIndex])
            if result.isEmpty { result.append(tail) }
            else { result[result.count - 1] += tail }
        }
        return result.isEmpty ? [text] : result
    }

    /// 岛顶离屏顶多远，按安全区认机型
    private func islandTopOffset(safeTop: CGFloat) -> CGFloat {
        let wantTop: CGFloat
        if safeTop >= 50 { wantTop = 11 }
        else if safeTop >= 40 { wantTop = safeTop + 8 }
        else { wantTop = 12 }
        // VStack 本身在安全区里、已垫 11，补差到想要的位置
        return wantTop - safeTop - 11
    }

    var body: some View {
        Group {
        if shown {
            GeometryReader { geo in
                ZStack {
                    // 背景不变黑，岛下半玻璃直接透出底下内容
                    Color.clear
                    VStack {
                        // 语音字和波形都在展开的岛里面，
                        // 不再在屏幕下方另摆一套
                        VoiceIslandView(
                            tokens: tokens,
                            maxWidth: geo.size.width - 16,
                            closing: closing,
                            mascotOn: mascotOn,
                            smallEyes: smallEyes)
                            .padding(.top, 11)
                            // 按机型适配岛位置：灵动岛机型
                            // （安全区约 59）顶对准真岛屏顶 11
                            // 贴硬件；刘海机型（约 47）摆刘海
                            // 下方；无刘海摆屏顶 12
                            .offset(y: islandTopOffset(
                                safeTop: geo.safeAreaInsets.top))
                        Spacer()
                    }
                }
            }
            .allowsHitTesting(false)
        }
        }
        .transaction { $0.disablesAnimations = false }
        .onChange(of: voice.active) { _ in updateShown() }
        .onChange(of: voice.feedback) { _ in updateShown() }
    }

    /// 听写中或反馈停留时岛都开着；反馈清掉
    /// （歌加载出声了）才缩回关岛
    private func updateShown() {
        if voice.active || !voice.feedback.isEmpty {
            closing = false
            shown = true
        } else if shown {
            closing = true
            DispatchQueue.main.asyncAfter(
                deadline: .now() + 0.44) {
                if !voice.active && voice.feedback.isEmpty {
                    shown = false
                    closing = false
                }
            }
        }
    }
}

/// 一个词的入场：模糊 14、透明、下沉 8，到清晰实心原位，
/// 0.55 秒 cubic-bezier(.22,1,.36,1)，和小样一模一样。
private struct VoiceWordView: View {
    let token: String
    let fontSize: CGFloat
    var index: Int = 0
    var total: Int = 1
    /// 反馈字（如「开始播放」）四字一样大一样亮，不分层级
    var uniform: Bool = false
    @State private var shown = false
    /// 层级：最新词最大最亮，往前逐层变小变淡；
    /// 只缩放不变排版尺寸，位置不跳
    private var tierScale: CGFloat {
        if uniform { return 1 }
        let back = total - 1 - index
        if back <= 0 { return 1.05 }
        if back == 1 { return 1.0 }
        if back == 2 { return 0.92 }
        return 0.85
    }
    private var tierOpacity: Double {
        if uniform { return 1 }
        let back = total - 1 - index
        if back <= 0 { return 1 }
        if back == 1 { return 0.82 }
        if back == 2 { return 0.62 }
        return 0.45
    }
    /// 每个词四周留的空：入场模糊 14、放大 1.14、影子
    /// 都要地方散开。词框贴着字时，模糊会被框边切成
    /// 直边，看着割裂。排版时 VoiceFlowLayout 把这圈
    /// 空扣掉，字的位置和间距一点不变。
    static let bleed: CGFloat = 20
    var body: some View {
        // 只一层实心白字，不加错位影、不闪烁；
        // 层级只靠大小和浓淡分
        Text(token)
            .foregroundColor(.white)
        .font(.system(size: fontSize, weight: .heavy))
        .tracking(-fontSize * 0.015)
        .padding(Self.bleed)
        // 识别反馈：居中缩放，新词出来放大最亮，
        // 旧词逐层退小变淡；弹簧走，岛开着时
        // 波纹驱动把刷新率抬到 120 帧，字跟着 120 帧动
        .scaleEffect(tierScale, anchor: .center)
        .opacity(shown ? tierOpacity : 0)
        .blur(radius: shown ? 0 : 14)
        .offset(y: shown ? 0 : 8)
        .animation(.spring(response: 0.32,
                           dampingFraction: 0.72), value: total)
        .onAppear {
            withAnimation(.timingCurve(0.22, 1, 0.36, 1,
                                       duration: 0.55)) {
                shown = true
            }
        }
    }
}

/// 词流式排版：每行居中一行行排，排不下折行，行距照小样 1.22 倍行高。
/// 每个词自带一圈空（VoiceWordView.bleed）给模糊散开，
/// 排版按扣掉这圈空后的真字尺寸算，摆的时候再往左上
/// 挪回这圈空：字的位置不变，模糊左边下边都不被切。
private struct VoiceFlowLayout: Layout {
    var lineSpacing: CGFloat
    private func textSize(_ sub: LayoutSubview) -> CGSize {
        let size = sub.sizeThatFits(.unspecified)
        let bleed = VoiceWordView.bleed * 2
        return CGSize(width: max(0, size.width - bleed),
                      height: max(0, size.height - bleed))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews,
                      cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowH: CGFloat = 0
        for sub in subviews {
            let size = textSize(sub)
            if x > 0, x + size.width > maxW {
                x = 0
                y += rowH + lineSpacing
                rowH = 0
            }
            x += size.width
            rowH = max(rowH, size.height)
        }
        return CGSize(width: maxW, height: y + rowH)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout ()) {
        // 先分行量出每行多宽，再整行居中摆：
        // 识别字在波形上方居中，不再靠左
        var rows: [[(LayoutSubview, CGSize, CGSize)]] = [[]]
        var rowW: CGFloat = 0
        for sub in subviews {
            let full = sub.sizeThatFits(.unspecified)
            let size = textSize(sub)
            if rowW > 0, rowW + size.width > bounds.width {
                rows.append([])
                rowW = 0
            }
            rows[rows.count - 1].append((sub, size, full))
            rowW += size.width
        }
        var y = bounds.minY
        for row in rows {
            let width = row.reduce(CGFloat(0)) { $0 + $1.1.width }
            let rowH = row.map { $0.1.height }.max() ?? 0
            var x = bounds.minX + max(0, (bounds.width - width) / 2)
            for (sub, size, full) in row {
                sub.place(at: CGPoint(
                    x: x - VoiceWordView.bleed,
                    y: y - VoiceWordView.bleed),
                          proposal: ProposedViewSize(full))
                x += size.width
            }
            y += rowH + lineSpacing
        }
    }
}

/// 灵动岛展开：和系统音乐岛展开一样大（整宽留 11 边），
/// 上半实黑贴住硬件，下半自然过渡到透明液态玻璃，
/// 中间没有分割线。语音字和波形都在岛里面。
private struct VoiceIslandView: View {
    let tokens: [String]
    let maxWidth: CGFloat
    let closing: Bool
    let mascotOn: Bool
    let smallEyes: Bool
    @ObservedObject var voice = VoiceInput.shared
    @State private var expanded = false
    @State private var contentShown = false
    @State private var glassShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var width: CGFloat { expanded ? maxWidth : 126 }
    private var height: CGFloat { expanded ? 174 : 37 }
    private var corner: CGFloat { expanded ? 48 : 18 }

    /// 岛底照开源液态玻璃规范：原生清透玻璃打底，
    /// 黑羽化渐变叠在上面；不用毛玻璃材质，
    /// 毛玻璃在浅色页上会发白、不是玻璃。
    @ViewBuilder
    private var glassBase: some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            Color.clear
                .glassEffect(.clear, in: RoundedRectangle(
                    cornerRadius: corner, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(.ultraThinMaterial)
        }
#else
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(.ultraThinMaterial)
#endif
    }

    var body: some View {
        ZStack {
            // 真液态玻璃打底：下半透明、边缘折射身后内容；
            // 上半叠实黑贴硬件，往下羽化到全透，
            // 中间没有分割线、没有白边。
            // 玻璃等展开落稳再淡入：展开那几帧瀑布还在滑，
            // 这时上折射采样最卡；落稳后玻璃照样在
            glassBase
                .frame(width: width, height: height)
                .opacity(glassShown ? 1 : 0)
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black, location: 0.34),
                        .init(color: .black.opacity(0.78), location: 0.52),
                        .init(color: .black.opacity(0.34), location: 0.68),
                        .init(color: .black.opacity(0.08), location: 0.84),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom))
            // 玻璃边缘高光：只在下半和两侧亮，
            // 折射感靠真玻璃 + 这圈细高光，不画分割线
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .white.opacity(0.10), location: 0.45),
                        .init(color: .white.opacity(0.42), location: 0.82),
                        .init(color: .white.opacity(0.58), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom),
                    lineWidth: 1)
            content
                .frame(width: maxWidth, height: 174)
                .opacity(contentShown ? 1 : 0)
                .offset(y: contentShown ? 0 : 6)
            // Logo 眼睛连贯进岛：缩着时是真岛里一对小眼，
            // 展开时跟着岛长大上移；倾听随声、思考看向一侧
            // 带三点、执行点头。关岛缩回小眼再消失。
            if mascotOn {
                LogoEyesView(expanded: expanded, closing: closing,
                             maxWidth: maxWidth,
                             smallEyes: smallEyes)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: corner,
                                    style: .continuous))
        .onAppear {
            if reduceMotion {
                expanded = true
                contentShown = true
                glassShown = true
            } else {
                withAnimation(.spring(response: 0.54,
                                      dampingFraction: 0.78)) {
                    expanded = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    withAnimation(.easeOut(duration: 0.18)) {
                        contentShown = true
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    withAnimation(.easeOut(duration: 0.25)) {
                        glassShown = true
                    }
                }
            }
        }
        .onChange(of: closing) { isClosing in
            guard isClosing else { return }
            if reduceMotion {
                contentShown = false
                expanded = false
            } else {
                withAnimation(.easeOut(duration: 0.1)) {
                    contentShown = false
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                    withAnimation(.spring(response: 0.44,
                                          dampingFraction: 0.86)) {
                        expanded = false
                    }
                }
            }
        }
    }

    /// 字多就缩小字号，保证最多两行塞进字区，
    /// 不往上压 Logo、不往下压波形
    private var tokenFontSize: CGFloat {
        let chars = tokens.joined().count
        if chars > 22 { return 18 }
        if chars > 14 { return 21 }
        return 25
    }

    private var content: some View {
        // 分区不重叠：Logo 眼睛在左上（overlay），
        // 语音字居中在波形上方独占一区，
        // 波形底部正中独占一区，中间留空隔开
        VStack(alignment: .center, spacing: 6) {
            VoiceFlowLayout(lineSpacing: 4) {
                ForEach(Array(tokens.enumerated()), id: \.offset) {
                    index, token in
                    VoiceWordView(token: token,
                                  fontSize: tokenFontSize,
                                  index: index, total: tokens.count,
                                  uniform: !voice.feedback.isEmpty)
                }
            }
            // 识别字在波形上方居中。不加 clipped：
            // 加了左边下边会被框切出直边
            .frame(maxWidth: .infinity)
            .frame(height: 62, alignment: .center)
            ZStack {
                // 白波纹在底部正中间，随声音动，120 帧走
                VoiceWaveformView()
            }
            .frame(maxWidth: .infinity)
            .frame(height: 28, alignment: .center)
        }
        .padding(.horizontal, 24)
        .padding(.top, 52)
        .padding(.bottom, 12)
        .shadow(color: .black.opacity(0.32), radius: 2, x: 0, y: 0.5)
    }
}


/// Logo 两只白椭圆眼：倾听时随音量胀、会眨眼；
/// 等加载回 OK 时右眼眨一下带对勾、轻轻浮动等出声；
/// 思考时看向右上、三点依次亮；执行时压扁点头。
/// 位置大小跟着岛展开/缩回同一根弹簧，连贯进出岛。
private struct LogoEyesView: View {
    let expanded: Bool
    let closing: Bool
    let maxWidth: CGFloat
    let smallEyes: Bool
    @ObservedObject var voice = VoiceInput.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 120.0)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let phase = voice.cancelArmed ? "cancel" : voice.phase
            let level = voice.levels.last ?? 0.08
            // 眨眼：每 3.4 秒压扁 0.12 秒（思考/执行不眨）
            let blinkCycle = t.truncatingRemainder(dividingBy: 3.4)
            let blinking = phase == "listening" && blinkCycle < 0.12
            // 小眼睛是默认档，大眼睛是原来那档
            let eyeW: CGFloat = expanded
                ? (smallEyes ? 12 : 17) : (smallEyes ? 5 : 7)
            let eyeH: CGFloat = expanded
                ? (smallEyes ? 19 : 27) : (smallEyes ? 8 : 11)
            let gap: CGFloat = expanded
                ? (smallEyes ? 22 : 30) : (smallEyes ? 10 : 14)
            let symbolX: CGFloat = eyeW + gap / 2 + 18
            let scaleY: CGFloat = blinking ? 0.12
                : phase == "executing" ? 0.62
                : phase == "network" ? 0.38
                : phase == "loadFailed" ? 0.5
                : phase == "cancel" ? 0.45 : 1
            let swell: CGFloat = phase == "listening"
                ? 1 + level * 0.16 : 1
            // 思考看右上左右瞟；执行点头上下弹
            let lookX: CGFloat = !expanded ? 0
                : phase == "thinking" ? CGFloat(sin(t * 2.4)) * 7
                : phase == "confused" ? CGFloat(sin(t * 9)) * 5
                : phase == "loadFailed" ? CGFloat(sin(t * 6)) * 3
                : phase == "cancel" ? CGFloat(sin(t * 10)) * 5 : 0
            let nodY: CGFloat = !expanded ? 0
                : phase == "executing"
                    ? CGFloat(abs(sin(t * 5.2))) * -5
                : phase == "waitingOK"
                    ? CGFloat(sin(t * 2.6)) * 1.6
                : phase == "network" || phase == "loadFailed" ? 5 : 0
            // 等加载的 OK 动作：右眼每 1.6 秒眨一下，
            // 左眼睁着，不再左右瞟、不点头
            let okWink = phase == "waitingOK"
                && t.truncatingRemainder(dividingBy: 1.6) < 0.16
            // 困惑两眼反向歪、加载失败两眼交叉，网络错误垂眼
            let tilt: Double = phase == "confused" && expanded ? 18 : 0
            ZStack {
                HStack(spacing: gap) {
                    Ellipse().fill(.white)
                        .frame(width: eyeW, height: eyeH)
                        .rotationEffect(.degrees(tilt))
                    Ellipse().fill(.white)
                        .frame(width: eyeW, height: eyeH)
                        .scaleEffect(x: 1, y: okWink ? 0.16 : 1,
                                     anchor: .center)
                        .rotationEffect(.degrees(-tilt))
                }
                .scaleEffect(x: swell, y: scaleY * swell,
                             anchor: .center)
                if phase == "waitingOK" && expanded {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(.white)
                        .offset(x: symbolX, y: -14)
                }
                if phase == "thinking" && expanded {
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { i in
                            Circle().fill(.white)
                                .frame(width: 5, height: 5)
                                .opacity(0.25 + 0.75 * max(0,
                                    sin(t * 4.2 - Double(i) * 0.9)))
                        }
                    }
                    .offset(x: symbolX + 2, y: -14)
                }
                if expanded && phase == "cancel" {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(x: symbolX, y: -14)
                }
                if expanded && phase == "confused" {
                    Text("?")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundStyle(.white)
                        .offset(x: symbolX, y: -16)
                        .rotationEffect(.degrees(sin(t * 6) * 10))
                }
                if expanded && phase == "network" {
                    Image(systemName: "wifi.slash")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(x: symbolX + 4, y: -12)
                        .opacity(0.55 + 0.45 * abs(sin(t * 3.4)))
                }
                if expanded && phase == "loadFailed" {
                    Text("!")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundStyle(.white)
                        .offset(x: symbolX, y: -16)
                }
            }
            // 展开后 Logo 在岛左侧，缩着时在真岛正中，
            // 跟着岛展开连贯滑到左边
            .offset(x: (expanded ? -maxWidth / 2 + 58 : 0) + lookX,
                    y: (expanded ? -62 : 0) + nodY)
            .opacity(closing && !expanded ? 0.9 : 1)
            .animation(reduceMotion ? nil
                       : .spring(response: 0.54,
                                 dampingFraction: 0.78),
                       value: expanded)
        }
        .allowsHitTesting(false)
    }
}

/// 岛底白波纹 120 帧驱动：录音回调一秒只来四十多次，
/// 波纹直接跟着它跳就是四十多帧、看着一顿一顿。
/// 这里挂 CADisplayLink 要 120 帧（preferred 120，
/// Info.plist 已放开上限），每帧把 12 根柱子往最新
/// 音量值上靠：涨得快、落得慢一点，按真实帧间隔算，
/// 60 帧屏上速度也一样。样子没变：还是底部正中间
/// 12 根白柱子，宽 3、间距 3、高 4 + 音量 * 16。
/// 岛关掉视图消失就撤驱动，不常驻耗电。
private final class VoiceWaveDriver: ObservableObject {
    @Published var shown: [CGFloat] =
        Array(repeating: 0.08, count: 12)
    private var link: CADisplayLink?
    private var lastTime: CFTimeInterval = 0

    func start() {
        guard link == nil else { return }
        lastTime = 0
        let link = CADisplayLink(target: self,
                                 selector: #selector(tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(
            minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        lastTime = 0
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let dt = lastTime == 0 ? 1.0 / 120
            : min(max(now - lastTime, 1.0 / 240), 1.0 / 30)
        lastTime = now
        // 驱动在主 RunLoop 上跑，读最新音量不用跳线程
        let levels = MainActor.assumeIsolated {
            VoiceInput.shared.levels
        }
        var target = Array(levels.suffix(12))
        while target.count < 12 { target.insert(0.08, at: 0) }
        var next = shown
        var moved = false
        for i in next.indices {
            // 涨 35ms、落 90ms 的时间常数：跟手又不跳
            let tau = target[i] > next[i] ? 0.035 : 0.09
            let alpha = CGFloat(1 - exp(-dt / tau))
            let value = next[i] + (target[i] - next[i]) * alpha
            if abs(value - next[i]) > 0.0005 { moved = true }
            next[i] = value
        }
        // 静下来就不刷视图，驱动只在岛开着时挂着
        if moved { shown = next }
    }
}

/// 岛底白波纹：只观察自己的 120 帧驱动，
/// 每帧只重画这 12 根柱子，不带动整个岛。
private struct VoiceWaveformView: View {
    @StateObject private var driver = VoiceWaveDriver()

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(Array(driver.shown.enumerated()),
                    id: \.offset) { _, level in
                Capsule()
                    .fill(.white.opacity(0.9))
                    .frame(width: 3,
                           height: 4 + level * 16)
            }
        }
        .frame(height: 20)
        .onAppear { driver.start() }
        .onDisappear { driver.stop() }
    }
}

// MARK: - 五平台账号（登录 / 多账号切换）


struct AccountsView: View {
    @EnvironmentObject var state: AppState
    /// 还没加过的平台才摆添加入口：已经加了的
    /// 下面不再显示，退出该账号后入口再出来
    private var addablePlatforms: [String] {
        MusicSource.all.filter { platform in
            !state.accounts.contains { $0.platform == platform }
        }
    }
    @State private var loginPlatform: String? = nil
    @State private var removeTarget: MusicAccount? = nil
    @State private var showSync = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    if !state.accounts.isEmpty {
                        group("已登录账号") {
                            ForEach(Array(state.accounts.enumerated()),
                                    id: \.element.id) { i, account in
                                if i > 0 { divider }
                                HStack(spacing: 12) {
                                    AccountAvatarView(
                                        account: account, size: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(account.nickname.isEmpty
                                             ? MusicSource.name(account.platform)
                                             : account.nickname)
                                            .font(.system(size: 16, weight: .medium))
                                            .foregroundStyle(G.ink).lineLimit(1)
                                        Text(MusicSource.name(account.platform))
                                            .font(.system(size: 13))
                                            .foregroundStyle(G.inkSoft)
                                    }
                                    Spacer()
                                    if state.activeAccount?.id == account.id {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(G.blue)
                                    }
                                }
                                .padding(.horizontal, 16).padding(.vertical, 10)
                                .contentShape(Rectangle())
                                .onTapGesture { state.switchAccount(account) }
                                .contextMenu {
                                    Button("退出该账号", role: .destructive) {
                                        removeTarget = account
                                    }
                                }
                            }
                        }
                    }
                    if !addablePlatforms.isEmpty {
                    group("添加账号") {
                        ForEach(Array(addablePlatforms.enumerated()),
                                id: \.element) { i, platform in
                            if i > 0 { divider }
                            Button { loginPlatform = platform } label: {
                                HStack {
                                    Text(MusicSource.name(platform))
                                        .font(.system(size: 17))
                                        .foregroundStyle(G.ink)
                                    Spacer()
                                    Image(systemName: "plus")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(G.inkFaint)
                                }
                                .padding(.horizontal, 16).frame(height: 54)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    }
                    VStack(spacing: 0) {
                        Button { showSync = true } label: {
                            HStack {
                                Text(state.isSynced ? "网易云 UID 同步" : "网易云 UID 同步（免登录）")
                                    .font(.system(size: 17))
                                    .foregroundStyle(G.ink)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(G.inkFaint)
                            }
                            .padding(.horizontal, 16).frame(height: 54)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .background(G.groupedCard)
                    .clipShape(RoundedRectangle(cornerRadius: 28,
                                                style: .continuous))
                }
                .padding(.horizontal, 16).padding(.top, 16)
                .padding(.bottom, 32)
            }
            .background { G.groupedBg.ignoresSafeArea() }
            .navigationTitle("账号")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: Binding(
                get: { loginPlatform.map { LoginTarget(platform: $0) } },
                set: { loginPlatform = $0?.platform })) { target in
                LoginSheet(platform: target.platform)
                    .environmentObject(state)
                    .environmentObject(state.player)
                    .environmentObject(state.player.clock)
            }
            .sheet(isPresented: $showSync) {
                SyncView()
                    .environmentObject(state)
                    .environmentObject(state.player)
                    .environmentObject(state.player.clock)
            }
            .confirmationDialog("退出后只删除本机登录，本地歌单保留。",
                                isPresented: Binding(
                                    get: { removeTarget != nil },
                                    set: { if !$0 { removeTarget = nil } })) {
                Button("退出该账号", role: .destructive) {
                    if let target = removeTarget {
                        state.removeAccount(target)
                    }
                    removeTarget = nil
                }
                Button("取消", role: .cancel) { removeTarget = nil }
            }
        }
    }
    private var divider: some View {
        Divider().overlay(G.line).padding(.leading, 16)
    }
    @ViewBuilder
    private func group<Content: View>(_ title: String,
                                       @ViewBuilder content: () -> Content)
        -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 13)).foregroundStyle(G.inkSoft)
                .padding(.horizontal, 20)
            VStack(spacing: 0) { content() }
                .background(G.groupedCard)
                .clipShape(RoundedRectangle(cornerRadius: 28,
                                            style: .continuous))
        }
    }
}

private struct LoginTarget: Identifiable {
    let platform: String
    var id: String { platform }
}

final class SpotifyAuthPresenter: NSObject,
    ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(
        for session: ASWebAuthenticationSession)
        -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
            ?? ASPresentationAnchor()
    }
}

/// Spotify 网页登录的回环接回：先在本机 127.0.0.1
/// 上绑好监听并等它就绪，再开系统浏览器授权页。
/// 点继续后 Spotify 跳回 http://127.0.0.1:端口/login，
/// 这里接住 code，再 302 跳 mofmusic:// 把授权页关掉。
/// 监听只绑回环，不走局域网，不用本地网络权限；
/// 端口被占就换下一个，跳回地址跟着实际端口走。
final class SpotifyLoopbackLogin: NSObject,
    ASWebAuthenticationPresentationContextProviding {
    var onCode: ((String, String, String) -> Void)? = nil
    var onError: ((String) -> Void)? = nil
    var onCancel: (() -> Void)? = nil
    private var listener: NWListener? = nil
    private var session: ASWebAuthenticationSession? = nil
    private var captured = false
    private var opened = false
    private var clientId = ""
    private var verifier = ""
    private var stateValue = ""
    private var redirect = ""
    private var bgTask: UIBackgroundTaskIdentifier = .invalid
    private let queue = DispatchQueue(
        label: "mofmusic.spotify.loopback")
    private let ports: [UInt16] =
        [8898, 8989, 5588, 4381, 8899, 8900]

    func presentationAnchor(
        for session: ASWebAuthenticationSession)
        -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
            ?? ASPresentationAnchor()
    }

    func start(clientId: String) {
        cancel()
        captured = false
        opened = false
        self.clientId = clientId
        let chars = Array(
            "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        verifier = String((0..<64).map { _ in
            chars[Int.random(in: 0..<chars.count)] })
        stateValue = String((0..<24).map { _ in
            chars[Int.random(in: 0..<chars.count)] })
        tryPort(0)
    }

    func cancel() {
        listener?.cancel()
        listener = nil
        session?.cancel()
        session = nil
        endBackground()
    }

    private func endBackground() {
        if bgTask != .invalid {
            UIApplication.shared.endBackgroundTask(bgTask)
            bgTask = .invalid
        }
    }

    private func fail(_ message: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.cancel()
            self.onError?(message)
        }
    }

    private func tryPort(_ index: Int) {
        guard index < ports.count,
              let port = NWEndpoint.Port(
                rawValue: ports[index]) else {
            fail("登录没打开，再试一次")
            return
        }
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        params.includePeerToPeer = false
        params.requiredLocalEndpoint = .hostPort(
            host: .ipv4(IPv4Address("127.0.0.1")!),
            port: port)
        guard let listener = try? NWListener(using: params)
        else {
            tryPort(index + 1)
            return
        }
        self.listener = listener
        let settled = Flag()
        listener.stateUpdateHandler = { [weak self] state in
            guard let self, !settled.value else { return }
            switch state {
            case .ready:
                settled.value = true
                DispatchQueue.main.async {
                    self.openAuth(port: self.ports[index])
                }
            case .failed, .cancelled:
                settled.value = true
                if !self.opened {
                    self.tryPort(index + 1)
                }
            case .waiting:
                // 回环监听不该等网络；等太久多半是端口
                // 或权限问题，换下一个端口再试。
                self.queue.asyncAfter(
                    deadline: .now() + 2) { [weak self] in
                    guard let self, !settled.value,
                          !self.opened else { return }
                    settled.value = true
                    listener.cancel()
                    self.tryPort(index + 1)
                }
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] conn in
            self?.handle(conn)
        }
        listener.start(queue: queue)
    }

    private func openAuth(port: UInt16) {
        guard !opened, !captured else { return }
        opened = true
        redirect = "http://127.0.0.1:\(port)/login"
        let digest = SHA256.hash(data: Data(verifier.utf8))
        let challenge = Data(digest).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let scope = [
            "user-library-read", "user-library-modify",
            "playlist-read-private",
            "playlist-read-collaborative",
            "user-read-recently-played", "user-top-read",
            "user-read-private",
            "user-read-playback-state",
            "user-modify-playback-state",
            "user-read-currently-playing",
        ].joined(separator: " ")
        var comps = URLComponents(
            string: "https://accounts.spotify.com/authorize")!
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: redirect),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "state", value: stateValue),
            URLQueryItem(name: "code_challenge_method",
                         value: "S256"),
            URLQueryItem(name: "code_challenge",
                         value: challenge),
        ]
        guard let url = comps.url else {
            fail("登录没打开，再试一次")
            return
        }
        // 切去谷歌或 Spotify 确认时，别让系统把本机
        // 监听挂掉，点继续跳回来还要靠它接。
        bgTask = UIApplication.shared.beginBackgroundTask(
            withName: "spotify-login") { [weak self] in
            self?.endBackground()
        }
        let session = ASWebAuthenticationSession(
            url: url, callbackURLScheme: "mofmusic"
        ) { [weak self] _, err in
            DispatchQueue.main.async {
                guard let self else { return }
                self.listener?.cancel()
                self.listener = nil
                self.session = nil
                self.endBackground()
                if self.captured { return }
                if let err = err as NSError?,
                   err.domain
                       == ASWebAuthenticationSessionErrorDomain,
                   err.code == ASWebAuthenticationSessionError
                       .canceledLogin.rawValue {
                    self.onCancel?()
                } else {
                    self.onError?("登录没完成，再试一次")
                }
            }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        self.session = session
        if !session.start() {
            fail("登录页没打开，再试一次")
        }
    }

    private final class Buffer { var data = Data() }
    private final class Flag { var value = false }

    private func handle(_ conn: NWConnection) {
        let buffer = Buffer()
        conn.start(queue: queue)
        receive(conn, buffer: buffer)
    }

    private func receive(_ conn: NWConnection,
                         buffer: Buffer) {
        conn.receive(minimumIncompleteLength: 1,
                     maximumLength: 16384) {
            [weak self] data, _, isComplete, _ in
            guard let self else { conn.cancel(); return }
            if let data { buffer.data.append(data) }
            let text = String(data: buffer.data,
                              encoding: .utf8) ?? ""
            let headerDone = text.contains("\r\n\r\n")
            if !headerDone, !isComplete,
               buffer.data.count < 65536 {
                self.receive(conn, buffer: buffer)
                return
            }
            self.respond(conn, request: text)
        }
    }

    private func respond(_ conn: NWConnection,
                         request: String) {
        let path = request.split(separator: " ")
            .dropFirst().first.map(String.init) ?? ""
        let comps = URLComponents(
            string: "http://127.0.0.1" + path)
        guard comps?.path == "/login" else {
            send(conn, status: "404 Not Found", location: nil)
            return
        }
        let items = comps?.queryItems ?? []
        let code = items.first(
            where: { $0.name == "code" })?.value
        let backState = items.first(
            where: { $0.name == "state" })?.value
        let hasError = items.contains(
            where: { $0.name == "error" })
        // 先把授权页关掉回到软件，再换凭证；
        // 接没接到、状态对不对，都当场说清，不装成功。
        captured = true
        send(conn, status: "302 Found",
             location: "mofmusic://spotify-auth")
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.listener?.cancel()
            self.listener = nil
            self.endBackground()
            if hasError || code == nil
                || backState != self.stateValue {
                self.onError?("没接到凭证，再试一次")
            } else if let code {
                self.onCode?(code, self.verifier,
                             self.redirect)
            }
        }
    }

    private func send(_ conn: NWConnection, status: String,
                      location: String?) {
        var reply = "HTTP/1.1 \(status)\r\n"
        if let location {
            reply += "Location: \(location)\r\n"
        }
        reply += "Content-Length: 0\r\n"
            + "Connection: close\r\n\r\n"
        conn.send(content: Data(reply.utf8),
                  completion: .contentProcessed { _ in
            conn.cancel()
        })
    }
}

struct LoginSheet: View {
    let platform: String
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) var dismiss
    @State private var method: String = ""
    @State private var qrKey = ""
    @State private var qrURL = ""
    @State private var qrStatus = ""
    @State private var phone = ""
    @State private var code = ""
    @State private var cookieText = ""
    @State private var busy = false
    @State private var error = ""
    @State private var pollTask: Task<Void, Never>? = nil
    @AppStorage("spotifyClientId") private var spotifyClientId = ""
    @State private var authSession: ASWebAuthenticationSession? = nil
    @State private var authPresenter = SpotifyAuthPresenter()
    @State private var spotifyLogin = SpotifyLoopbackLogin()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if ProviderAPI.loginMethods(platform).count > 1 {
                        Picker("登录方式", selection: $method) {
                            ForEach(ProviderAPI.loginMethods(platform),
                                    id: \.self) { m in
                                Text(m).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: method) { _ in start() }
                    }
                    if platform == "apple" {
                        appleArea
                    } else if platform == "spotify",
                              method == "网页登录" {
                        spotifyWebArea
                    } else if method == "授权登录" {
                        spotifyAuthArea
                    } else if method == "网页扫码" || method == "网页登录" {
                        WebLoginView(platform: platform) { cookies in
                            finish(cookies: cookies)
                        }
                        .frame(height: 520)
                        .clipShape(RoundedRectangle(cornerRadius: 20,
                                                    style: .continuous))
                    } else if method.contains("扫码") {
                        qrArea
                    } else if method == "短信登录" {
                        smsArea
                    } else {
                        cookieArea
                    }
                    if !error.isEmpty {
                        Text(error).font(.system(size: 13))
                            .foregroundStyle(.red)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 16)
                .padding(.bottom, 32)
            }
            .background { G.groupedBg.ignoresSafeArea() }
            .navigationTitle("\(MusicSource.name(platform))登录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                if method.isEmpty {
                    // 只设值，onChange 会 start，避免双开两张二维码
                    method = ProviderAPI.loginMethods(platform).first ?? ""
                }
            }
            .onDisappear { pollTask?.cancel(); spotifyLogin.cancel() }
        }
        // 网页里滑动/点登录面板不能把整个登录页拖收掉，
        // 只能点取消或登录成功后关
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .interactiveDismissDisabled(true)
    }
    @ViewBuilder private var appleArea: some View {
        VStack(spacing: 14) {
            Button(busy ? "授权中…" : "授权同步") {
                Task {
                    busy = true
                    let auth = await AppleDirect.requestAuthorization()
                    busy = false
                    if auth == .authorized {
                        state.addAccount(MusicAccount(
                            id: "apple:library", platform: "apple",
                            userId: "library", nickname: "Apple Music",
                            avatar: "", cookies: [:]))
                        dismiss()
                    } else {
                        error = "没授权，歌单同步不了"
                    }
                }
            }
            .disabled(busy)
            .font(.system(size: 16, weight: .semibold))
            .frame(maxWidth: .infinity).frame(height: 50)
            .systemGlassButton(prominent: true)
        }
    }
    @ViewBuilder private var spotifyWebArea: some View {
        VStack(spacing: 14) {
            Button(busy ? "登录中…" : "网页登录") {
                startSpotifyWebLogin()
            }
            .disabled(busy)
            .font(.system(size: 16, weight: .semibold))
            .frame(maxWidth: .infinity).frame(height: 50)
            .systemGlassButton(prominent: true)
            Text("点开后在系统浏览器里登录，谷歌登录也能用")
                .font(.system(size: 13))
                .foregroundStyle(G.inkSoft)
        }
    }
    // 谷歌不让在软件内嵌网页里登录，换 UA 也没用。
    // 网页登录走系统浏览器授权：不用填编号，点继续
    // 后跳回本机回环地址，软件自己接住换凭证同步。
    // 旧版监听没绑回环、没等就绪就开登录页，点继续
    // 跳回来时没人接，凭证就丢了。现在先绑好回环
    // 监听、等它真就绪，再开登录页。
    private func startSpotifyWebLogin() {
        error = ""
        busy = true
        let clientId = "65b708073fc0480ea92a077233ca87bd"
        spotifyLogin.onCancel = {
            busy = false
        }
        spotifyLogin.onError = { (message: String) in
            busy = false
            error = message
        }
        spotifyLogin.onCode = {
            (code: String, verifier: String,
             redirect: String) in
            Task { @MainActor in
                let cookies = await SpotifyDirect.oauthCookies(
                    code: code, verifier: verifier,
                    clientId: clientId, redirect: redirect)
                busy = false
                if let cookies {
                    finish(cookies: cookies)
                } else {
                    error = "凭证换不到，再试一次"
                }
            }
        }
        spotifyLogin.start(clientId: clientId)
    }
    @ViewBuilder private var spotifyAuthArea: some View {
        VStack(spacing: 14) {
            TextField("Spotify Client ID", text: $spotifyClientId)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .font(.system(size: 15)).settingsRow()
                .background(G.groupedCard)
                .clipShape(RoundedRectangle(cornerRadius: 28,
                                            style: .continuous))
            Text("回调地址填 mofmusic://spotify-auth")
                .font(.system(size: 13))
                .foregroundStyle(G.inkSoft)
            Button(busy ? "授权中…" : "授权同步") {
                startSpotifyAuth()
            }
            .disabled(busy || spotifyClientId
                .trimmingCharacters(in: .whitespaces).isEmpty)
            .font(.system(size: 16, weight: .semibold))
            .frame(maxWidth: .infinity).frame(height: 50)
            .systemGlassButton(prominent: true)
        }
    }
    private func startSpotifyAuth() {
        let clientId = spotifyClientId
            .trimmingCharacters(in: .whitespaces)
        guard !clientId.isEmpty else { return }
        error = ""
        let chars = Array(
            "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let verifier = String((0..<64).map { _ in
            chars[Int.random(in: 0..<chars.count)] })
        let digest = SHA256.hash(data: Data(verifier.utf8))
        let challenge = Data(digest).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let scope = [
            "user-library-read", "user-library-modify",
            "playlist-read-private",
            "playlist-read-collaborative",
            "user-read-recently-played", "user-top-read",
            "user-read-playback-state",
            "user-modify-playback-state",
            "user-read-currently-playing",
        ].joined(separator: " ")
        var comps = URLComponents(
            string: "https://accounts.spotify.com/authorize")!
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri",
                         value: "mofmusic://spotify-auth"),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "code_challenge_method",
                         value: "S256"),
            URLQueryItem(name: "code_challenge",
                         value: challenge),
        ]
        guard let url = comps.url else { return }
        busy = true
        let session = ASWebAuthenticationSession(
            url: url, callbackURLScheme: "mofmusic"
        ) { callback, _ in
            Task { @MainActor in
                guard let callback,
                      let code = URLComponents(
                        url: callback,
                        resolvingAgainstBaseURL: false)?
                        .queryItems?.first(
                            where: { $0.name == "code" })?.value
                else {
                    busy = false
                    error = "没授权，歌单同步不了"
                    return
                }
                if let cookies = await SpotifyDirect
                    .oauthCookies(code: code,
                                  verifier: verifier,
                                  clientId: clientId) {
                    busy = false
                    finish(cookies: cookies)
                } else {
                    busy = false
                    error = "没授权上，检查 Client ID 和回调地址"
                }
            }
        }
        session.presentationContextProvider = authPresenter
        session.prefersEphemeralWebBrowserSession = false
        authSession = session
        if !session.start() {
            busy = false
            error = "授权页没打开，再试一次"
        }
    }
    @ViewBuilder private var qrArea: some View {
        VStack(spacing: 14) {
            if qrURL.isEmpty {
                ProgressView().frame(height: 220)
            } else if let image = qrImage(qrURL) {
                Image(uiImage: image)
                    .interpolation(.none).resizable()
                    .frame(width: 220, height: 220)
                    .padding(16).background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 20,
                                                style: .continuous))
            }
            Text(qrStatus.isEmpty
                 ? "用\(MusicSource.name(platform))扫码登录" : qrStatus)
                .font(.system(size: 14)).foregroundStyle(G.inkSoft)
            Button("刷新二维码") { start() }
                .font(.system(size: 14, weight: .medium))
                .systemGlassButton()
        }
        .frame(maxWidth: .infinity)
    }
    @ViewBuilder private var smsArea: some View {
        VStack(spacing: 12) {
            TextField("手机号", text: $phone)
                .keyboardType(.phonePad).autocorrectionDisabled()
                .font(.system(size: 17)).settingsRow()
                .background(G.groupedCard)
                .clipShape(RoundedRectangle(cornerRadius: 28,
                                            style: .continuous))
            HStack(spacing: 12) {
                TextField("验证码", text: $code)
                    .keyboardType(.numberPad).autocorrectionDisabled()
                    .font(.system(size: 17)).settingsRow()
                    .background(G.groupedCard)
                    .clipShape(RoundedRectangle(cornerRadius: 28,
                                                style: .continuous))
                Button("获取验证码") {
                    Task {
                        busy = true
                        let ok = await ProviderAPI.smsSend(
                            platform: platform, phone: phone)
                        busy = false
                        error = ok ? "" : "验证码没发出去，稍后再试"
                    }
                }
                .disabled(busy || phone.count < 11)
                .systemGlassButton()
            }
            Button(busy ? "登录中…" : "登录") {
                Task {
                    busy = true
                    let account = await ProviderAPI.smsLogin(
                        platform: platform, phone: phone, code: code)
                    busy = false
                    if let account {
                        state.addAccount(account); dismiss()
                    } else {
                        error = "没登录上，检查手机号和验证码"
                    }
                }
            }
            .disabled(busy || phone.count < 11 || code.isEmpty)
            .font(.system(size: 16, weight: .semibold))
            .frame(maxWidth: .infinity).frame(height: 50)
            .systemGlassButton(prominent: true)
        }
    }
    @ViewBuilder private var cookieArea: some View {
        VStack(spacing: 12) {
            TextEditor(text: $cookieText)
                .font(.system(size: 14)).frame(height: 140)
                .padding(8).background(G.groupedCard)
                .clipShape(RoundedRectangle(cornerRadius: 20,
                                            style: .continuous))
            Button(busy ? "校验中…" : "登录") {
                finish(cookies: CookieBox.parse(cookieText))
            }
            .disabled(busy || cookieText.isEmpty)
            .font(.system(size: 16, weight: .semibold))
            .frame(maxWidth: .infinity).frame(height: 50)
            .systemGlassButton(prominent: true)
        }
    }
    private func finish(cookies: [String: String]) {
        // 同一份凭证别叠着校验，后到的失败会盖掉先到的
        guard !busy else { return }
        busy = true
        Task {
            let account = await ProviderAPI.validate(
                platform: platform, cookies: cookies)
            busy = false
            if let account {
                state.addAccount(account); dismiss()
            } else {
                error = "没登录上，凭证可能已失效"
            }
        }
    }
    private func start() {
        pollTask?.cancel()
        error = ""
        guard method.contains("扫码"), method != "网页扫码" else { return }
        qrURL = ""; qrStatus = ""
        let currentMethod = method
        pollTask = Task {
            guard let started = await ProviderAPI.qrStart(
                platform: platform, method: currentMethod) else {
                if !Task.isCancelled { error = "二维码没拿到，点刷新再试" }
                return
            }
            if Task.isCancelled { return }
            qrKey = started.key
            qrURL = started.url
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                if Task.isCancelled { return }
                let (result, account) = await ProviderAPI.qrPoll(
                    platform: platform, method: currentMethod,
                    key: started.key)
                switch result {
                case 1:
                    qrStatus = "已扫码，在手机上确认"
                case 2:
                    qrStatus = "二维码已过期，点刷新"
                    return
                case 3:
                    if let account {
                        state.addAccount(account); dismiss()
                    } else {
                        error = "没登录上，再试一次"
                    }
                    return
                case 4:
                    qrStatus = "要安全验证，换短信或网页登录"
                    return
                default:
                    break
                }
            }
        }
    }
    private func qrImage(_ text: String) -> UIImage? {
        // QQ 扫码给的是二维码图片本身（data URL），直接显示
        if text.hasPrefix("data:image"),
           let comma = text.firstIndex(of: ","),
           let data = Data(base64Encoded:
               String(text[text.index(after: comma)...])),
           let image = UIImage(data: data) {
            return image
        }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(
            by: CGAffineTransform(scaleX: 12, y: 12))
        let context = CIContext()
        guard let cg = context.createCGImage(scaled, from: scaled.extent)
        else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// 网页登录：官方页面里登录，读回本站 cookie 校验后保存。
struct WebLoginView: UIViewRepresentable {
    let platform: String
    let onCookies: ([String: String]) -> Void
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: WebLoginView
        var sent = false
        var timer: Timer? = nil
        var lastHash = ""
        var lastSentAt = Date.distantPast
        var spotifyRedirected = false
        // QQ 登录点开是弹窗，WKWebView 默认拦掉，
        // 不接住就在本页打开，登录页永远出不来
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
        init(_ parent: WebLoginView) { self.parent = parent }
        func webView(_ webView: WKWebView,
                     didFinish navigation: WKNavigation!) {
            check(webView)
        }
        // Spotify 登录成功会跳 open.spotify.com，系统
        // 会把这个跳转接走、直接打开 Spotify app，
        // 登录页就没了、凭证也没读回来。拦住这次跳转
        // 留在登录页里，这时凭证已经写好，直接读。
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy)
                -> Void) {
            if parent.platform == "spotify",
               let url = navigationAction.request.url,
               url.host == "open.spotify.com"
                || url.scheme == "spotify" {
                decisionHandler(.cancel)
                spotifyRedirected = true
                check(webView, force: true)
                return
            }
            decisionHandler(.allow)
        }
        func check(_ webView: WKWebView, force: Bool = false) {
            // Spotify 还在登录页（输账号密码那步）时就
            // 已经有 sp_dc 了，那是没登录的凭证，提前拿
            // 去校验必失败、还会当场报凭证失效。等页面
            // 真跳回 open.spotify.com 再读凭证校验。
            if parent.platform == "spotify", !force,
               !spotifyRedirected,
               webView.url?.host != "open.spotify.com" {
                return
            }
            webView.configuration.websiteDataStore.httpCookieStore
                .getAllCookies { [weak self] cookies in
                    guard let self else { return }
                    var jar: [String: String] = [:]
                    for cookie in cookies {
                        let domain = cookie.domain.trimmingCharacters(
                            in: CharacterSet(charactersIn: "."))
                        let ok: Bool
                        switch self.parent.platform {
                        case "netease":
                            ok = domain == "music.163.com"
                                || domain.hasSuffix(".163.com")
                        case "qq":
                            ok = domain == "qq.com"
                                || domain.hasSuffix(".qq.com")
                        case "qishui":
                            ok = domain == "qishui.com"
                                || domain.hasSuffix(".qishui.com")
                        case "spotify":
                            ok = domain == "spotify.com"
                                || domain.hasSuffix(".spotify.com")
                        default:
                            ok = false
                        }
                        if ok { jar[cookie.name] = cookie.value }
                    }
                    let ready: Bool
                    switch self.parent.platform {
                    case "netease": ready = jar["MUSIC_U"] != nil
                    case "qq":
                        ready = jar["qm_keyst"] != nil
                            || jar["qqmusic_key"] != nil
                            || jar["musickey"] != nil
                    case "qishui":
                        ready = jar["sessionid"] != nil
                            || jar["sessionid_ss"] != nil
                    case "spotify":
                        ready = jar["sp_dc"] != nil
                    default: ready = false
                    }
                    if ready {
                        // 校验失败不锁死：cookie 变了或隔 15 秒再送一次
                        let hash = jar.keys.sorted()
                            .map { "\($0)=\(jar[$0] ?? "")" }
                            .joined(separator: ";")
                        let stale = Date().timeIntervalSince(
                            self.lastSentAt) > 15
                        guard hash != self.lastHash || stale
                        else { return }
                        self.lastHash = hash
                        self.lastSentAt = Date()
                        self.sent = true
                        DispatchQueue.main.async {
                            self.parent.onCookies(jar)
                        }
                    }
                }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        if platform == "spotify" {
            // Spotify 里点 Google 登录，桌面 Chrome 的
            // UA 和 iPhone 的 WebKit 对不上，Google 会
            // 拦「此浏览器或应用可能不安全」。换成和
            // 本机系统版本一致的 iPhone Safari UA。
            let version = UIDevice.current.systemVersion
            let os = version.replacingOccurrences(
                of: ".", with: "_")
            let major = version.split(separator: ".")
                .first.map(String.init) ?? "18"
            view.customUserAgent =
                "Mozilla/5.0 (iPhone; CPU iPhone OS \(os) "
                + "like Mac OS X) AppleWebKit/605.1.15 "
                + "(KHTML, like Gecko) Version/\(major).0 "
                + "Mobile/15E148 Safari/604.1"
        } else {
            view.customUserAgent =
                "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36"
        }
        let address: String
        switch platform {
        case "netease": address = "https://music.163.com/m/login"
        case "qq": address = "https://y.qq.com/n/ryqq/profile"
        case "qishui": address = "https://www.qishui.com/"
        case "spotify":
            address = "https://accounts.spotify.com/login"
                + "?continue=https%3A%2F%2Fopen.spotify.com%2F"
        default: address = "about:blank"
        }
        if let url = URL(string: address) {
            view.load(URLRequest(url: url))
        }
        // 登录后页面不一定整页跳转，定时查一次 cookie
        context.coordinator.timer = Timer.scheduledTimer(
            withTimeInterval: 2, repeats: true) { [weak view] _ in
            if let view { context.coordinator.check(view) }
        }
        return view
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }
    static func dismantleUIView(_ uiView: WKWebView,
                                coordinator: Coordinator) {
        coordinator.timer?.invalidate()
        coordinator.timer = nil
        uiView.stopLoading()
    }
}

/// Apple 真卡详情：照艺人页样式。头图铺满宽、到屏顶，
/// 下半段渐变化进底色，标题左下大字，播放按钮紧跟标题下，
/// 随机/加号是标题下同一行的小圆钮，不再居中摆大按钮，
/// 上方也不留白条。电台/精选集没头图，用它们自己的
/// 红橙/紫渐变铺满当头图；艺人/专辑/歌单用真图铺满。
struct AppleCardDetailView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    let card: AppleDirect.HomeCard
    @Binding var showPlayer: Bool
    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let heroH = landscape ? geo.size.height * 0.72
                : geo.size.width * 1.02
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    StretchyHero(width: geo.size.width,
                                 height: heroH,
                                 token: "\(card.title)|\(card.subtitle)|\(card.songs.count)|\(card.kind)") { h in
                        ZStack(alignment: .bottomLeading) {
                            heroBackground(width: geo.size.width,
                                           height: h,
                                           heroH: heroH)
                            HeroFade()
                                .frame(width: geo.size.width,
                                       height: h)
                            VStack(alignment: .leading,
                                   spacing: 10) {
                                Text(card.title)
                                    .font(.system(size: 34,
                                                  weight: .heavy))
                                    .foregroundStyle(.white)
                                    .shadow(color: .black
                                        .opacity(0.45),
                                            radius: 6, y: 2)
                                    .lineLimit(2)
                                if !card.subtitle.isEmpty {
                                    Text(card.subtitle)
                                        .font(.system(size: 14))
                                        .foregroundStyle(.white
                                            .opacity(0.9))
                                        .shadow(color: .black
                                            .opacity(0.4),
                                                radius: 4, y: 1)
                                        .lineLimit(2)
                                }
                                HStack(spacing: 10) {
                                    Button {
                                        player.playAllSequential(
                                            songs: card.songs)
                                        showPlayer = true
                                    } label: {
                                        HStack(spacing: 5) {
                                            PlayPauseIcon(
                                                isPlaying: false,
                                                size: 16)
                                            Text("播放全部")
                                        }
                                        .font(.system(
                                            size: 14,
                                            weight: .semibold))
                                        .foregroundStyle(G.bg)
                                    }
                                    .tint(G.ink)
                                    .systemGlassButton(
                                        prominent: true)
                                    .disabled(card.songs.isEmpty)
                                    Button {
                                        player.playRandom(
                                            songs: card.songs)
                                        showPlayer = true
                                    } label: {
                                        Image(systemName: "shuffle")
                                            .font(.system(
                                                size: 15,
                                                weight: .semibold))
                                            .foregroundStyle(G.ink)
                                            .frame(width: 36,
                                                   height: 36)
                                    }
                                    .systemGlassButton(circle: true)
                                    .disabled(card.songs.isEmpty)
                                    .accessibilityLabel("随机播放")
                                    Button {
                                        if let target = state
                                            .localPlaylists.first {
                                            for song in card.songs {
                                                state
                                                  .addToLocalPlaylist(
                                                    target.id,
                                                    song: song)
                                            }
                                            state.showToast(
                                                "已添加到歌单")
                                        }
                                    } label: {
                                        Image(systemName: "plus")
                                            .font(.system(
                                                size: 15,
                                                weight: .semibold))
                                            .foregroundStyle(G.ink)
                                            .frame(width: 36,
                                                   height: 36)
                                    }
                                    .systemGlassButton(circle: true)
                                    .accessibilityLabel("添加到歌单")
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 18)
                        }
                        .frame(width: geo.size.width, height: h)
                        .clipped()
                    }
                    if !card.detail.isEmpty {
                        Text(card.detail)
                            .font(.system(size: 13))
                            .foregroundStyle(G.inkSoft)
                            .frame(maxWidth: .infinity,
                                   alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.top, 14)
                            .padding(.bottom, 4)
                    }
                    HStack(alignment: .firstTextBaseline,
                           spacing: 8) {
                        Text("全部歌曲")
                            .font(.system(size: 17,
                                          weight: .semibold))
                            .foregroundStyle(G.ink)
                        if !card.songs.isEmpty {
                            Text("\(card.songs.count) 首")
                                .font(.system(size: 13))
                                .foregroundStyle(G.inkFaint)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16).padding(.bottom, 10)
                    SongCardList(songs: card.songs,
                                 numbered: card.numbered,
                                 showPlayer: $showPlayer)
                        .padding(.horizontal, 16)
                    Color.clear.frame(height: 120)
                }
            }
            .background(G.bg)
            .ignoresSafeArea(edges: .top)
        }
        .iosGlassBack()
    }
    @ViewBuilder
    private func heroBackground(width: CGFloat,
                                height h: CGFloat,
                                heroH: CGFloat) -> some View {
        switch card.kind {
        case "favorites", "station":
            LinearGradient(
                colors: card.kind == "favorites"
                    ? [Color(red: 0.16, green: 0.10, blue: 0.75),
                       Color(red: 0.55, green: 0.12, blue: 0.85),
                       Color(red: 0.95, green: 0.30, blue: 0.55)]
                    : [Color(red: 0.98, green: 0.36, blue: 0.05),
                       Color(red: 0.92, green: 0.05, blue: 0.28)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing)
                .frame(width: width, height: h)
        default:
            ZStack {
                Color(hex: card.bgHex)
                CoverImage(url: card.mainArt.isEmpty
                               ? card.cover : card.mainArt,
                           size: max(width, heroH), cornerRadius: 0,
                           onDark: true)
                    .frame(width: width, height: heroH)
                    .clipped()
                    .scaleEffect(h / heroH, anchor: .top)
                    .frame(width: width, height: h,
                           alignment: .top)
                    .clipped()
            }
            .frame(width: width, height: h)
            .clipped()
        }
    }
}

extension Color {
    init(hex: String) {
        let clean = hex.trimmingCharacters(
            in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xff) / 255
        let g = Double((value >> 8) & 0xff) / 255
        let b = Double(value & 0xff) / 255
        self.init(red: clean.count == 6 ? r : 0.11,
                  green: clean.count == 6 ? g : 0.16,
                  blue: clean.count == 6 ? b : 0.42)
    }
}

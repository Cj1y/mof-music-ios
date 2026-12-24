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
    /// 播放页打开/关闭动画全在播放页自己里面管，系统呈现不带动画。
    /// 所有入口都走这个 binding，免得哪条路漏了又带系统动画。
    private var playerBinding: Binding<Bool> {
        Binding(get: { showPlayer }, set: { setPlayerVisible($0) })
    }
    private func setPlayerVisible(_ visible: Bool) {
        // 先停迷你位置测量再呈现：呈现动画里迷你栏被系统
        // 盖住/移走，量到的框会漂会变形，不能覆盖真位置
        if visible, !showPlayer {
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
            state.miniCoverHiddenForFly = !special
                && !UIAccessibility.isReduceMotionEnabled
        } else if !visible {
            // 收回落稳才走到这里：克隆封面正好在控件位置，
            // 同一帧撤播放页、露控件自己的封面，不跳不闪。
            state.miniCoverHiddenForFly = false
        }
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
        // 独立全屏一层盖住主页/底栏/迷你栏，底下页面不参与
        // 它的排版，横屏安全区不对称也不会把两页挤得重叠错位。
        // 系统呈现动画关掉（playerBinding），打开/关闭还是
        // 播放页自己原来的动画；呈现底透明，飞的时候能看见
        // 底下迷你栏，落稳后播放页实底整屏盖住。
        .fullScreenCover(isPresented: playerBinding) {
            playerLayer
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
        let player = PlayerView(onDismiss: { setPlayerVisible(false) })
            .environmentObject(state).environmentObject(state.player)
            .environmentObject(state.player.clock)
            .statusBarHidden(state.forceFullscreen)
            .overlay(alignment: .top) { toastView }
            .id(playerPresentationID)
        if #available(iOS 16.4, *) {
            player.presentationBackground(.clear)
        } else {
            player
        }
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
        containerWidth > 0 && textWidth > containerWidth + 2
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
            .onChange(of: geo.size.width) {
                containerWidth = $0
                startedAt = Date()
            }
            .onChange(of: text) { _ in startedAt = Date() }
            .onChange(of: playing) { _ in startedAt = Date() }
            .onChange(of: textWidth) { _ in startedAt = Date() }
        }
        .frame(height: height)
    }
}

struct MiniPlayer: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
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
                    .opacity(state.miniCoverHiddenForFly ? 0 : 1)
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
                        playing: player.isPlaying)
                    MiniMarqueeText(
                        text: song.artist,
                        font: .system(size: 13),
                        color: G.inkSoft, height: 16,
                        playing: player.isPlaying)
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
                .buttonStyle(.plain)
                Button { player.next() } label: {
                    PrevNextIcon(next: true, size: 21)
                        .foregroundStyle(G.ink)
                        .frame(width: 40, height: 40).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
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
                                response: 0.32, dampingFraction: 0.86)) {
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
            }
        }
        .frame(width: size, height: size)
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
    var minPixel: CGFloat = 600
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
    /// 解码下限：默认 600 大图；瀑布小格传显示尺寸×3，
    /// 不然每格解 600px，内存顶掉、滑动解码拖帧率
    var minPixel: CGFloat = 600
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
struct SongCardList: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    let songs: [Song]
    var numbered = false
    @Binding var showPlayer: Bool
    var onTapIndex: ((Int) -> Void)? = nil
    var onLastAppear: (() -> Void)? = nil
    @State private var downloadedKeys: Set<String> = []
    @State private var favSong: Song? = nil
    var body: some View {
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
                        Button("收藏到歌单") { favSong = song }
                    }
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(G.card))
        .sheet(item: $favSong) { song in
            FavoritePlaylistPicker(song: song)
                .environmentObject(state)
        }
        // 主页/搜索/艺人列表也提前备前 12 首（歌单页本来就有）：
        // 冷启动打开主页第一首点下去，地址和开头已在备，
        // 不等点下去才现拿。备过的去重，不重复发。
        .task(id: "warm|\(songs.count)|\(songs.first?.key ?? "")") {
            await API.prefetchPlayURLs(Array(songs.prefix(12)))
        }
        .task(id: "\(songs.count)|\(songs.first?.key ?? "")|\(songs.last?.key ?? "")") {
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
        c.countLimit = 600
        c.totalCostLimit = 24 * 1024 * 1024
        return c
    }()

    private var key: String { CoverMemory.normalize(url) }

    var body: some View {
        Group {
            if let shown = (loadedURL == url ? image : nil)
                ?? Self.thumbs.object(forKey: key as NSString) {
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
        let img = await CoverMemory.task(for: memKey + "|q156") {
            await Task.detached(priority: .userInitiated) { () -> UIImage? in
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
                        .contextMenu {
                            Button("收藏到歌单") { favSong = song }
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
                    VStack(alignment: .leading, spacing: 0) {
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
                            SectionHead(title: pl.liked ? "我喜欢的音乐" : pl.name,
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
                        bigCardLabel(title: pl.name, cover: pl.cover)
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
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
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
                                player.play(
                                    songs: sortedSongs,
                                    startAt: 0)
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
                VStack(alignment: .leading, spacing: 0) {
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
                if !songs.isEmpty {
                    if found.isEmpty {
                        Text("歌单里没找到")
                            .font(.subheadline).foregroundStyle(G.inkSoft)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                    } else {
                        SongCardList(
                            songs: found.map(\.1), numbered: numbered,
                            showPlayer: $showPlayer,
                            onTapIndex: { i in
                                // 队列还是整张歌单，从点中那首播
                                player.play(songs: sortedSongs,
                                            startAt: found[i].0)
                                showPlayer = true
                            })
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
                } else if let onRetry {
                    Button("重新加载") { onRetry() }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(G.ink)
                        .systemGlassButton()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                }
                Color.clear.frame(height: 56)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
        }
        .ignoresSafeArea(edges: .top)
        // 歌单内搜索：滑动列表就收起输入法
        .scrollDismissesKeyboard(.immediately)
        // 定位钮位置固定：按屏底算位置，播放控件展开/折叠
        // 安全区变高变低都不跟着上下跳
        .overlay {
            GeometryReader { geo in
                if let key = player.current?.key,
                   found.contains(where: { $0.1.key == key }) {
                    LocateCurrentButton {
                        if let i = found.firstIndex(
                            where: { $0.1.key == key }) {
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
                Button { player.play(songs: sortedSongs, startAt: 0); showPlayer = true } label: {
                    Label("播放全部", systemImage: "play.fill")
                }
                Button {
                    if player.mode != .shuffle { player.setMode(.shuffle) }
                    player.play(songs: sortedSongs, startAt: 0); showPlayer = true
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
    // 排列：歌单列表页切两列大图（横屏四列），歌单名在图下，
    // 照专辑展示页样子；选择记本机，下次打开还是这个排列
    @AppStorage("playlistGridLayout") private var gridLayout = false

    private enum PlaylistDestination {
        case remote(PlaylistInfo)
        case local(LocalPlaylist)
    }
    private struct PlaylistEntryItem: Identifiable {
        let key: String
        let cover: String
        var localCoverId: String? = nil
        let name: String
        let sub: String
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
    private func remoteKey(_ pl: PlaylistInfo) -> String {
        "remote|\(pl.source ?? "netease")|\(pl.remoteId ?? String(pl.id))"
    }
    private var allGroups: [PlaylistGroup] {
        var groups: [PlaylistGroup] = []
        if let account = state.activeAccount, !state.accountPlaylists.isEmpty {
            groups.append(PlaylistGroup(
                title: "\(MusicSource.name(account.platform)) · \(account.nickname)",
                items: state.accountPlaylists.map { pl in
                    PlaylistEntryItem(
                        key: remoteKey(pl), cover: pl.cover,
                        name: pl.liked ? "我喜欢的音乐" : pl.name,
                        sub: "\(pl.subtitle ?? MusicSource.name(account.platform)) · \(pl.count) 首",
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
                            key: remoteKey(pl), cover: pl.cover,
                            name: pl.liked ? "我喜欢的音乐" : pl.name,
                            sub: "网易云导入 · \(pl.count) 首",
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
                    sub: "\(state.isSynced ? "已同步" : "未同步") · \(pl.songs.count) 首",
                    destination: .local(pl))
            }))
        return groups
    }
    private var visibleGroups: [PlaylistGroup] {
        allGroups.compactMap { group in
            let items = group.items.filter { !foldedKeys.contains($0.key) }
            return items.isEmpty ? nil : PlaylistGroup(title: group.title, items: items)
        }
    }
    private var foldedItems: [PlaylistEntryItem] {
        var seen: Set<String> = []
        return allGroups.flatMap(\.items).filter {
            foldedKeys.contains($0.key) && seen.insert($0.key).inserted
        }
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
            ScrollViewReader { proxy in
                // 和主页/搜索/我的一样用 ScrollView，不用 List：
                // List 自带顶部留白，会把大标题往下推，和其他页不在同一高度。
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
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
                                    GlassCircleMenu {
                                        Button {
                                            selecting = true
                                            selectedKeys = []
                                        } label: {
                                            Label("选择", systemImage: "checkmark.circle")
                                        }
                                        Button {
                                            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                                                gridLayout.toggle()
                                            }
                                        } label: {
                                            Label("排列", systemImage: gridLayout
                                                  ? "checkmark"
                                                  : "square.grid.2x2")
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
                            }
                        }
                        .id("top")
                        ForEach(visibleGroups) { group in
                            groupHead(group.title)
                            if gridLayout {
                                playlistGrid(group.items, cell: cell, cols: cols)
                            } else {
                                groupCard {
                                    ForEach(Array(group.items.enumerated()), id: \.offset) { i, item in
                                        playlistEntry(item)
                                        if i < group.items.count - 1 { rowDivider }
                                    }
                                }
                            }
                        }
                        if !foldedItems.isEmpty {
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
                                            Text("\(foldedItems.count) 个歌单")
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
                                    if gridLayout {
                                        playlistGrid(foldedItems,
                                                     cell: cell - 24 / CGFloat(cols),
                                                     cols: cols)
                                            .padding(.horizontal, 12)
                                            .padding(.bottom, 12)
                                    } else {
                                        rowDivider
                                        ForEach(Array(foldedItems.enumerated()), id: \.offset) { i, item in
                                            playlistEntry(item)
                                            if i < foldedItems.count - 1 { rowDivider }
                                        }
                                    }
                                }
                            }
                            .padding(.top, 22)
                        }
                        Color.clear.frame(height: 56)
                    }
                    .padding(.horizontal, 16)
                }
                .background(G.bg)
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
                        .padding(.top, 14).padding(.trailing, 16)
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
    @ViewBuilder
    private func playlistEntry(_ item: PlaylistEntryItem,
                               gridCell: CGFloat? = nil) -> some View {
        if selecting {
            Button {
                if selectedKeys.contains(item.key) {
                    selectedKeys.remove(item.key)
                } else {
                    selectedKeys.insert(item.key)
                }
            } label: {
                playlistEntryLabel(item, gridCell: gridCell, selecting: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.name)，\(selectedKeys.contains(item.key) ? "已选" : "未选")")
        } else {
            switch item.destination {
            case .remote(let pl):
                NavigationLink {
                    RemotePlaylistView(playlist: pl, showPlayer: $showPlayer)
                } label: {
                    playlistEntryLabel(item, gridCell: gridCell)
                }
                .buttonStyle(.plain)
            case .local(let pl):
                NavigationLink {
                    LocalPlaylistDetailView(playlistId: pl.id,
                                            showPlayer: $showPlayer)
                } label: {
                    playlistEntryLabel(item, gridCell: gridCell)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("删除歌单", role: .destructive) { deleteLocal(pl) }
                }
            }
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
                        name: item.name, sub: item.sub,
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
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                playlistEntry(item, gridCell: cell)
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
            Text(item.sub)
                .font(.system(size: 12))
                .foregroundStyle(G.inkFaint)
                .lineLimit(1)
                .frame(width: cell, alignment: .leading)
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
        state.persist(); state.pushCloud()
    }
    private func groupHead(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13)).foregroundStyle(G.inkSoft)
            .padding(.top, 22).padding(.bottom, 8)
    }
    private func groupCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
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
                             name: String, sub: String,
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
                CoverImage(url: cover, size: 52)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(G.ink).lineLimit(1)
                Text(sub)
                    .font(.system(size: 13)).foregroundStyle(G.inkSoft)
            }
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
        SongListView(title: playlist.liked ? "我喜欢的音乐" : playlist.name,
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
                songs = cached.songs
                if cover.isEmpty { cover = cached.cover }
                loaded = true
            }
        }
        // 缓存先摆，后台每次打开都刷新一遍：歌单加了新歌，
        // 列表、首数、顶部大封面要跟着变，不能等缓存过期
        // （15 分钟）才换。拿到空的留旧版，不清空。
        _ = cached
        if let accountId = playlist.accountId,
           let account = AccountStore.all().first(where: { $0.id == accountId }) {
            let fresh = await ProviderAPI.playlistSongs(
                account: account, playlist: playlist)
            if !fresh.isEmpty {
                if fresh != songs { songs = fresh }
                // 我喜欢大封面跟第一首走（平台封面更新慢，
                // 还摆上一首的图）；别的歌单封面等账号刷新
                if playlist.liked, let c = fresh.first?.cover,
                   !c.isEmpty { cover = c }
                PlaylistCache.save(key: key, name: playlist.name,
                                   cover: cover, songs: fresh)
                state.updatePlaylistMeta(playlist, cover: cover,
                                         count: fresh.count)
            }
            loaded = true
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
                cover = c
            } else if !fresh.cover.isEmpty {
                cover = fresh.cover
            }
            PlaylistCache.save(key: key, name: fresh.name.isEmpty ? playlist.name : fresh.name,
                               cover: cover,
                               songs: fresh.songs)
            state.updatePlaylistMeta(playlist, cover: cover,
                                     count: fresh.songs.count)
        }
        loaded = true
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
                    VStack(alignment: .leading, spacing: 0) {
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
                                    Text(MusicSource.names[src] ?? src).tag(src)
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
                                     ? "Apple Music 没找到，或网络没通，换个词重试"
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
                }

                settingsGroup("播放音源") {
                    ForEach(Array(MusicSource.all.enumerated()),
                            id: \.element) { i, source in
                        if i > 0 { rowDivider }
                        Toggle(MusicSource.names[source] ?? source,
                               isOn: Binding(
                                get: { state.selectedSources.contains(source) },
                                set: { state.setSource(source, enabled: $0) }))
                            .font(.system(size: 17))
                            .settingsRow()
                    }
                }

                settingsGroup("播放页和歌词") {
                    choiceRow("播放器样式", value: state.playerStyle,
                              options: [("极简", "极简"), ("经典", "经典"), ("唱片", "唱片")],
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
                                    Toggle(pl.liked ? "我喜欢的音乐" : pl.name, isOn: Binding(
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

/// 按下缩到 .9，照网页 fav-heart:active
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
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
        // 打开回落都一样；模糊量按屏幕像素算，不随缩放变
        let blur = CGFloat(sin(Double(pp) * .pi) * 13
                           * min(max(blurScale, 0), 1)
                           / max(Double(sx), 0.08))
        return content
            .frame(width: big.width, height: big.height)
            .blur(radius: min(blur, 70))
            .clipShape(RoundedRectangle(cornerRadius: radius,
                                        style: .continuous))
            .modifier(FlyingCoverMaskModifier(
                minimal: minimal, landscape: landscape, p: pp))
            // 不带阴影：真封面、控件封面都没阴影，克隆层带了
            // 落稳换手就会闪一下
            .scaleEffect(sx, anchor: .topLeading)
            .offset(x: x, y: y)
            // 极简歌词页下滑：克隆封面边缩边淡入（照网页）
            .opacity(showLyrics && minimal
                     ? min(max(p * 2.4, 0), 1) : 1)
            .frame(width: max(screenWidth, 1),
                   height: max(screenHeight, 1),
                   alignment: .topLeading)
    }
}

struct PlayerView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var player: Player
    /// 关闭动画放完才回调把播放页撤掉（不用系统 dismiss 动画）
    var onDismiss: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var queueArtist: ArtistInfo? = nil
    @State private var queueAlbum: AlbumInfo? = nil
    @State private var vinylAlbum: AlbumInfo? = nil
    @State private var showVinylShelf = false
    @State private var queueFavSong: Song? = nil
    @State private var dragDown: CGFloat = 0
    @State private var coverDragX: CGFloat = 0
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
    init(onDismiss: @escaping () -> Void = {}) {
        self.onDismiss = onDismiss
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
        flyOpening = false
        immersiveTask?.cancel()
        immersiveTask = nil
        flySeq += 1
        let seq = flySeq
        if reduceMotion {
            flyVisible = false
            state.miniCoverHiddenForFly = false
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
            state.miniCoverHiddenForFly = false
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
        if !state.miniCoverHiddenForFly {
            state.miniCoverHiddenForFly = true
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
        if !state.miniCoverHiddenForFly {
            state.miniCoverHiddenForFly = true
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
    private var vinyl: Bool { state.playerStyle == "唱片" }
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
                withAnimation(.easeInOut(duration: 0.28)) { showLyrics = true }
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
            withAnimation(.easeInOut(duration: 0.28)) { showLyrics = true }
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
                    .frame(height: 44)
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
                                       else { pokeImmersive(); withAnimation(.easeInOut(duration: 0.28)) { showLyrics = false } }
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
                                .blur(radius: vinylAlbum == nil ? 0 : 3)
                                .animation(.spring(response: 0.55,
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
                        // 进度线左右 20、线底离屏底小白条+4。
                        // 沉浸只藏歌名和进度，播放键原地留着能按。
                        ZStack(alignment: .bottom) {
                            // 空白点按层垫底，不和歌名抢宽度
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    guard showLyrics else { return }
                                    if immersive { wakeImmersive() }
                                    else { pokeImmersive(); withAnimation(.easeInOut(duration: 0.28)) { showLyrics = false } }
                                }
                            progressBar(height: 40, line: 4, bottomPad: 2)
                                .padding(.horizontal, 20)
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
                                .buttonStyle(.plain)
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
                                        withAnimation(.easeInOut(duration: 0.28)) { showLyrics.toggle() }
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
                        Color.clear.frame(height: 12)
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
                                    Button { pokeImmersive(); player.previous() } label: {
                                        PrevNextIcon(next: false, size: 35).foregroundStyle(.white)
                                            .frame(width: 58, height: 58).contentShape(Rectangle())
                                    }
                                    Button { pokeImmersive(); player.toggle() } label: {
                                        PlayPauseIcon(isPlaying: player.isPlaying, size: 43)
                                            .foregroundStyle(.white)
                                            .frame(width: 78, height: 78).contentShape(Rectangle())
                                    }
                                    Button { pokeImmersive(); player.next() } label: {
                                        PrevNextIcon(next: true, size: 35).foregroundStyle(.white)
                                            .frame(width: 58, height: 58).contentShape(Rectangle())
                                    }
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
                                        pokeImmersive(); withAnimation(.easeInOut(duration: 0.28)) { showLyrics = false }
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
                .padding(.top, layoutSafeInsets(geo).top + 10)
                // 经典歌名/进度/按钮整体上移照网页：离屏底留足，
                // 安全区报 0 时也不贴小白条（之前太靠下）
                .padding(.bottom, minimal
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
                if isLand { withAnimation(.easeInOut(duration: 0.28)) { showLyrics = false } }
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
                state.miniCoverHiddenForFly = false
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
        .ignoresSafeArea()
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
                state.miniCoverHiddenForFly = false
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
        // 封面左右滑切歌照网页：左滑下一首、右滑上一首，封面跟手打六折
        // 最多 ±48 封面不出屏，松手过 46 切歌弹回；上滑过 56 呼出播放列表，页面不动。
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
                        else { pokeImmersive(); withAnimation(.easeInOut(duration: 0.28)) { showLyrics = false } }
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
                                state.miniCoverHiddenForFly = false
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
                    .clipShape(RoundedRectangle(cornerRadius: 28,
                                                style: .continuous))
                    .shadow(color: .black.opacity(0.65),
                            radius: 30, y: 18)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 36)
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
                            // 横向：只动封面，整页不动
                            coverDragX = min(max(dx * 0.6, -48), 48)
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
                    if abs(dx) >= 46, abs(dx) > abs(dy) {
                        // 左滑下一首、右滑上一首（上一首不看播了几秒）
                        // 沉浸时直接切，不唤醒控件
                        if !immersive { pokeImmersive() }
                        // 切歌动画自然：旧封面顺滑动方向移出
                        // 画面外，新封面从另一边画面外进入
                        // 目标位置，背景颜色慢慢过渡（见背景层）
                        let dir: CGFloat = dx < 0 ? -1 : 1
                        let off = max(screenWidth, 320)
                        dragDown = 0
                        withAnimation(.easeIn(duration: 0.16)) {
                            coverDragX = dir * off
                        }
                        Task { @MainActor in
                            try? await Task.sleep(
                                nanoseconds: 160_000_000)
                            if dir < 0 { player.next() }
                            else { player.previous(force: true) }
                            coverDragX = -dir * off
                            withAnimation(.spring(response: 0.34,
                                                  dampingFraction: 0.88)) {
                                coverDragX = 0
                            }
                        }
                    } else if dy <= -56, abs(dy) > abs(dx) {
                        // 上滑直接开列表，沉浸时不先唤醒；
                        // 唱片样式上滑视角上移进专辑架选歌
                        if !immersive { pokeImmersive() }
                        coverDragX = 0
                        dragDown = 0
                        if vinyl, vinylAlbum == nil {
                            withAnimation(.spring(response: 0.55,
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
            including: (closing || showLyrics || (landscapeNow && state.landStyle != "跟随")) ? .none : .all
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
                    HStack(spacing: 10) {
                        Button {
                            player.cycleMode()
                        } label: {
                            Text(player.mode.rawValue)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(G.ink)
                                .frame(maxWidth: .infinity).frame(height: 48)
                        }
                        .systemGlassButton()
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
                    withAnimation(.spring(response: 0.55,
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
    private var playerBackdrop: some View {
        GeometryReader { g in
            let w = screenWidth > 0 ? screenWidth : g.size.width
            let h = screenHeight > 0 ? screenHeight : g.size.height
            ZStack {
                (vinyl ? Color.black
                       : minimal ? Color(red: 0.08, green: 0.09, blue: 0.11)
                         : Color(red: 0.17, green: 0.18, blue: 0.21))
                if !vinyl, let song = player.current, !song.cover.isEmpty {
                    // 背景只用小图虚化，不拿原图大图虚化（爆内存闪退）
                    // 固定小尺寸虚化：以前按屏宽高算，转屏每帧
                    // 换尺寸重解码+整屏 blur55 重画，整页卡死黑屏
                    SongCoverImage(song: song,
                                   size: 360,
                               cornerRadius: 0, onDark: true,
                               maxPixelCap: 480, minPixel: 360)
                        .blur(radius: minimal ? 38 : 26)
                        .drawingGroup()
                        // 切歌先换封面，背景渐变填充慢慢
                        // 从当前颜色自然过渡到目标色
                        .id(song.key)
                        .transition(.opacity)
                        .animation(.easeInOut(duration: 0.9),
                                   value: song.key)
                        // 小图放大铺满屏，虚化后看不出
                        .scaleEffect(max(w, h) * 1.15 / 360)
                        .opacity(minimal ? 0.75 : 0.6)
                        .frame(width: w, height: h)
                        .clipped()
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
            .buttonStyle(.plain)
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
                        .buttonStyle(.plain)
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
        "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAQDAwMDAgQDAwMEBAQFBgoGBgUFBgwICQcKDgwPDg4MDQ0PERYTDxAVEQ0NExoTFRcY",
        "GRkZDxIbHRsYHRYYGRj/2wBDAQQEBAYFBgsGBgsYEA0QGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgY",
        "GBgYGBgYGBj/wAARCAlgBDgDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUF",
        "BAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVW",
        "V1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi",
        "4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAEC",
        "AxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVm",
        "Z2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq",
        "8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD8/wCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACi",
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
        "ooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo",
        "AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiilJz2oASiiigAooooAKKMUUAFFOB4ooAbRTs+wpc+woAZRT8+wpN3oB+VADa",
        "KcDjkilMme1ADKKcWzSZ9hQAlFLn2FGfYUAJRS5z2oz7UAJRS59hRn2FACUUufYUZ9hQAlFLkUZ54oASiiigAooooAKKKKACiiig",
        "AooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooo",
        "oAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKK",
        "KKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoHFFFABRRRQAUo6UlFABRRRQAUUUUAFLikpc0AJR2oooAPxo/Gl96SgApcd",
        "qBzS9eaACik70tABRR70hOaAFzSCkooAD1ooooAKKKKACiiigAooooAKCMUfSigAooooAAKKKKACiiigApcUlKTQAlFFLxigBKKO",
        "/FFABRRTsUANooNFABRRRQAUUUUAFFFFABRSkc0lABRRS9qAEoopQOKAEooHWlOKAEopeMUcZoATvS8e1IaKAFPWkopccUAJRRRQ",
        "AvWkoooAKKKKACiiigAooooADxRSnnmkoAKXFGKWgBMe9JSmkoAKKKKACiiigAooooAKKKKACiiigAopTSUAFFFFABRRRQAUUUUA",
        "FFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUuPegBK",
        "KKKACiiigAooooAKO1FLigBKKKKAFzSUuKSgAoopcUAJS5pAM0uKAEopce9JQAYopc0lABRSikoAO1KKMe9IRigAoxRS5oASiijt",
        "QAYNFLmjrQAlKOtGKOnNACmm4NKDmgmgBKMUUUAGKU9KTPFFACikPWiigBSeKBRigUAB5oJo9qSgAooAzRQAUopKUUAHWkpc4pKA",
        "CjNFFAC54pKKAM0AFFFFABRiigGgAwaXBozSjpQA3HNLijvS0ANNKKM5NLQAh60Cg9aBQAHrQTR1OKSgAooAooAU0CkooAXk0lGe",
        "KKACiijtQAp6UCkooAU80lLmkoAUGkoooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKK",
        "KKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigBcUDvR2oHQ0AJiijtSkUAJRRRQAp",
        "HFJxRSigBKDQetFACikPWlHekoAXqaOKD0oFAABxSGg9aUdaAAGjPFBoHSgBKUUZoBoAMCjjNIetKTxQAdKSiigBc80lFKKAEooP",
        "WjBoAKXjFA460dTQAcUZApB1pcigAzxRnJpR0pB1oAOlHWg0cYoAQdaU4o6GjIoAAOKSnUh6UAJS8YoHekoAUmkpcCjFAB2yaOM0",
        "cmkoAUUuKQd6OTQAcYoFKelIKAA4pKUjmg9KAEoopR0oASlFJRQAHrS9TQPSgmgA4pKUd6Q9aAClFLmigBD1pM0U7NADaUHmlooA",
        "Q9aWikyKAFpD1ozxSUAFFKKSgAooooAKKKKACijBooAKUUlFAAetFFLmgBKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiig",
        "AooooAKKKKACgdaKKAFNJRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFAB",
        "RRSgcUAFJTsUnFACU6k4xSZoAUikpc8UlABRRRQAUUvvRgUAJRSnFJ2oAKUUlKKAEpR1o4o4zQAlGeKXijjFACUUpHFJQAdqKXjF",
        "HbIoASilHNIetABRS8YpKAFxS0g6UtACGkpTSUALijFGeeKM0AGOKMe9BPNHWgA696Sl4zS4oAb1NBGKXpRkUAJnil7UlLgUAApK",
        "XpSe9AB3petJSg0AB4FH1NHWkNABSjpScUufSgBaQUlFAC5oIpKdQA2jPFBooAKAcUdqUUAJ3ooPWigBRSUUUALig0mTSjnrQAlL",
        "jHekPWl6mgAHPek/Gl6UlAC496SlJpKACiiigAooooAKKKKACiiigBSaSiigApRSUUAFGKKXPNACEYop1NPWgAooooAKKKKACiii",
        "gAooooAKKKKAFwaBx1paKAuNPWilNJQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUU",
        "AFFFFABRRRQAUUUUAFFFFABRRRQAo460tJ1oxxQAtFJ0FAOaADmkpc0YoATBopTmjtQAHpSUtJQAdqKKKACiiigApR3pKKACl4ox",
        "RigA+lJS496Me9ACDrSnnpSd6XpQAo6UhozR2oASlHpSUd6AFPHFJS496SgA9qcelNp1ACDijrSmk9qAEwaXBpaTPNACHrQOtFLi",
        "gAFBzR3paACiikzzQAGlpp60ueKAFzSdaBRnHFABmk60uKBQAc4pKdSYoASilPFJQAUUUUAFA60UUAKaSiigBetJRRQAUYo7Ud6A",
        "DBopec0h60AFKKMe9JQAueaSlxSUAFL0pAcUUAKTSUUUAHaiiigAooAzSkUAJRS4pKADFKaB0pKACiiigAHWlyKSigAowaKdQAg4",
        "pKXrSUAFFFFABRRRQAUUUUAFFFFABRRRQA6iiigQ09aKUmkoGFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFF",
        "FABRRRQAUUUUAFFFFABRRiigAooooAKKKKACiiigApRikooAXpRnvSUdqAHHpSClpBQAh60uaDikNAC54pM0YoxQAvU0HFJRg0AF",
        "FOHSm0AFFFFAC8ZoOKTFFACjpRmkpelABmgetGfSjNABnmgc9aXvSY70AIetLijk0HpQAlLxikooADSikpRQAh60ZNB60YoAcDSH",
        "FApD1oAUHmg0Ac0tADaUHmgmg9KAAmgdKSlHSgA6nNBIoPSkoAX3pKKXHNAADSUYNFAC9TS4pCc9KBQAvSkzzS5pDQAGkoooAKKU",
        "4oFACUvGKQ9aKACiijFAC4pKKKACiigdaAFBo9zR64o5NAATSUuaOuaAEzSnkZpKKACiiigAooooAKKKUmgAz6UlFFAC9TSGiigA",
        "zRRRQAUvGKSigAopR1oNACUpNJSk0AApD1pQaSgAooooAKKKKACiiigAooooAKKKKAHZpDSUUAFFFFABRRRQAUUUUAFFFFABRRRQ",
        "AUUUUAFFFFABRRRQAUCiigAooooAKKKKACiiigAopQOKQdaAHYpCKXpSE0ALSEUZNBzQAlFFFABRRRQAUUUUAFFFL0oAMUYozSjp",
        "QAh6Ug60UUAB60UUUAL3pabRmgBcc0E80tIaADNGKSg0AFL+NJSgcUAJniiiigApT0pKXqaAEopeKSgBce9JSnpSUALnig9KAOKM",
        "5NAAKSlPHSkoAKKKKAFxnmjt1o7UcUAJRS9KSgBQeKOtHFLQA2inYpOM0AIBmlzjig8dKO2TQAlKKOM0ZAoAMUY5pMmlzzQAppv4",
        "06mnrQAuMUfjQelJQAUUUUAFA5oooADxRQaBQAuKSnYpOKAEJzRnilwKQ9aACgHFLxikFACn1pKdikwKAEpc0YFGBQFxKKXHNGBQ",
        "AYpKdTaAClxSUueKAEooHWl4oASlxSHrRQAopD1pRSHrQAUUUUAFFFKRxQAgFFFFAB3o60UooASlIoIoJoAQDNFFFABRRRQAUUUU",
        "AFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUYpR1oASlAo6UtABSGlpD1o",
        "ASiiigAooooAKKKKACiiigAoopRQAo6UhzRmjPtQACg5o5zS0AIaSlI96SgBR0paTNHTmgBaaetGeaXGeaAEooooAKKXFGPegBM4",
        "peTSEUoPHSgBKKKAKAFHSkxS5xR05oABxR1o60dBQAZoBpKKAF4pT0ptKDQAmDRTqQ0AJg0YNOpM5NACYNLzilooAbg0uOKWkJoA",
        "WkNLSdaADnFB6UdBQR70AJRg0ooJoAPpSGil60AJijoaX2ox3oASilxmkoAKKKKACiiigApR0pKUCgANJS5zxRigAHSkpce9GPeg",
        "BKX60dKOpoASnAUUUAFFFFABRRRQIKKKKAuFJ3paQnFAxTTaCc0UAFFLikAoAKU0YpOpoAUd6SlPFJQApPFJRRQAUYoozxQAUUDr",
        "QetACn0oHFJ3pSaADrR0NGaSgB1NPWlFJQAUUUUAFFFFABRRRQAUUUUAFFFFAC5FJxR70UAFKRxSUvBoASiiigAooooAKKKKACii",
        "igAooooAKKKKACiiigAoooFABS4o6GloAKQ0tFADc80pNJRQAoPFHU0lFACmkoooAKKKKACiiigAooooAKMmil6CgAAz1pRTadQA",
        "UUUUCEIpKcelNoGFLyaTFL0oASl7UtNPWgAoopRQADrS0neloATBpRRkUUANopTSUAFKelH40g60AKDR1oxQelAB3oNHQ0Y70AGB",
        "SfSnDpRmgBM8UAcUdaMigA4NGQKD0pKAHDpRSc4pT0oAKaetKKWgBOtH0paKAG0vU0h60YNAC5Ao60CloAbSg0dDS0AJ2yaWkI5p",
        "MUALxmg4pKXHNAARxSUYooAKKKMUAKKOlAoI5oAT6UuaSigBelB9aTFLzQAlKOtJg0oFAC0UUUAFFFFAgooooAKKKKAsFIRS0UAJ",
        "ikp1IaBi0n0pMGigAo+lFFABSgcUlFABSikooAD1oHWiigBTQBxSUueKADFJjFOpM0AAAxSd+KOppT0oASiijFABRRRQAUUUUAFF",
        "FFABRRRQAUUUUALnikoooABzSgUDrS0AIaSnUhFACUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAL1HWkoooAM0uaSigAooooA",
        "KKKKACiiigAooooAKKKKACiilA4oAMUY96M80tACYpaKKAA0ntS009aAFJxR1oPSgGgA9qOoo7ZNIOtAC496Q9acTTaAFxSUp6Ul",
        "AC5oHvSUvU0ABHvSA0p7UlAC9TSEYoHWlNABj3o6UcYpDQAoNGM0lGaAFx70Y96B1oJoAWm96cOlNzQAp4pKKKAF7UCkHWlPFABm",
        "lpAOKWgAoJooxQAmaWjFFACEUtFFABSZpaTigAxQKM0ZoACaD0pKU8jNACA4pc0lFAC496AM0E0A0AGKB1pR0pv0oAdRSZozQAlO",
        "ptOoAKKKKBBRRRQAUUUUBYKKKKACiiigLhRRRQAUUUUAFFFFAXCkNLRgUDG9qO1KetJQAUUd6digBtFOxSYFACUoFJTsCgBMUYpa",
        "KADNJilooAQ8ClPSkPSgmgAxR7UmTRQAUUUUAFFFFABRRRQAUUUUAFFFFABijFKOlFAABS0UUAFBopD1oASiiigAooooAKKKKACi",
        "iigAooooAKKKKACiiigAooooAKKKKACiiigAoopcUAJRRRQAUUuKMUAJRS4oxjmgBMGjBpc80tAB3oopOtAB1NB6UnQ0vbGaAEop",
        "ce9BoAU9KQUtIeDQAGkHWilxjmgAwaTFHNL2oAD6UdKOnNITmgApSc9KSigAopetJQAUUUUAFFFA60AKOOtIetKRmkoAKKKCc0AK",
        "DxSYopT0oASilFJQA6kPNGOKOlACYNOpCaTvQA6kBoJpKAHZoptKKAFpvOaXNGaAAZpaQGjNAC5o7U2igBeTR7UdqOnNAAKQ9aUH",
        "NGKAEwaUcUtJ170AHJo6HFGcUdDQAh60UE5oHNADqKTHvS0CCiiigYUUUUCCiiigYUUUUCCiiigAooooAKKKKBhRRRQIKKKKAEPS",
        "kp1FAxBS0UUAFFFFAkFIBS0UAFFFFAwooooEIaCaWkI5oGJRS9KSgAooooAKKKKACiiigAooooAKKKKACnU2jOKAHUU2lzQAY9aQ",
        "9aXNJQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFLxRigBKKXHrRj0oASijFKKAEozSkc0dKAEop1FABRRRQAUh6UtFACC",
        "jpS0hHNAC0gpeaQUABxR1paSgAzSUppKAFzSUUooAAOKOtLSYwaADgUh60vWjk0ABNAo4xQKAEPWig9aMUAKKQ9aKKAClFJSigBD",
        "1pelIetKaADNHWgUmaAF4o4zRz0oHFABxS02lNABxRgUCkPWgB1FIOuKWgBp60DrRRQApxRxigcUdRQAcYoBoPHFAoAOtJS9aD6U",
        "AJSgcUDikPWgBeM0dKU9KQUAHal60hHNLQAUUUUAJ1NApaKAGnrRRRQAUo6UlGKAHUUmfSlzQAUUUUAFFFFABRRRQIKKKKACiiig",
        "AooooAKKKKACiiigAooooGFFFFAgooooAKKKKAYUUUUAFFFFABRRRQMKM0UhoAQ0UUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUA",
        "FFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRSikPWgBehpCc06kOKAEp1JxijtQAEZozjigGlxQAmPelpOtB4oAUmik60Z5oA",
        "WigGigAopM8UZoAMc0Y96M80tABmkJo46UcUALSDk0tIKAFJpM0h60UAONIRSZNL2yaADFApcUmQKADoKPaj3NJQAuPeg8CjNJQA",
        "uKMUtJmgAxR260ZoPSgAxRikoyaAFxQDRnJoOKAA0ZoA4pO/FABRRRQAuOaDmjPFGaAE7Uo5FHGKQdaADFFOpOKAAdaU0negmgAx",
        "70lL2pKADNLmkooAXHvRj3ozQDQAtIOtB60lACn60lL9aMCgAz7UZpaKAEzR0FJRQAuaM0lFAC5oJpKKAClxSUp6UAIBmlzjikoo",
        "AKWkpc0ALRRmigAooooEFFFFAwooooFcKKKKACiiigAooooAKKKKACiiigAooooGFFFFAgooooAKKKKQBRRRTBhRRRQAUh60tIet",
        "AxAM0p6UA0maACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKCKKACiiigAooooAMGlHFLnmg0AJ1oA5ozjijtQAtFI",
        "DmjNAAfSgcUtITQAtHtSdqTvQAuOKT2pQaQ9aAClx7UoFFACc4oA5paKBXCm06igYHpTcU6igBuDRTqKAEFLRikNACnpSClooAKb",
        "inUUAIKCaMUn40AKelAo6CkoAUmjPpRigdaADBoHSjvRmgBe9IRS0nOaAEwad3pCaTvQA6mnrQTmigAHWnUmMHrSUAFFFHU0AKKO",
        "tB4o/hoAT2ooooAKKKKACiilNABg0YNGaAc0AA9KSlNJQAUYNKKM0ABpKOppcY70AJSjrQetLQAUUUUAFFFFABRRRQAUUUUAJilo",
        "ooATFJTqD0oAbSjpSUUAKaBSUAZoAcOlFJnHFLQJhRRRQAUUUUAwooooGFFFFAgooooAKKKKAYUUUUAFFFFABRRRQAUUUUAFFFFA",
        "BRRRQAUUUUAFFFFAwpD1paQ0AJRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRSk8UlABRRRQAUUcUvsKAEzRRiigAoooxQAUUUUAOx",
        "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",
        "FFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFKBxSUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAA60ppKKAFA4pB1",
        "oooAOhooooAKM4ooPSgBOtKKQUcGgBaKQUtABRRRQAYpMClpDmgBKKMGlAoACOaSlwKSgApc8UlKTQAGkoooAKUUZ4oHegA4o6ik",
        "ooAKKKMGgBc0DnrQfSgcUAIetOpOtBoADijFJTh0oAbRTqKAEI4pKdTaACiiigAopT6UlABRS/w0lABRSijHpQAdaMCkpRQAYFA6",
        "UdaBQAtFFFAgooooAKKPpRSsMTHNLSCjvTAWiikGaAFoopBnNAC0ZpM0DmgBc0ho4pB1oAAKXOKOlJQAuKSnHpTaAFAoJ9KBSDrQ",
        "AueKSg0UALig8UmTRQApNJRSjFACYpce9LSGgBKKKXFACUd6XHNGKADrSUvSlxQAg6UtFFArhRRRQMKO1FFABQDiiigAooooAKXN",
        "JRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRR2oAKKUijFACUUpHFJQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABR2oo",
        "oAKKKKACiiigAo7Yoo7UAFFFL2oASiiigAI7UUUUAFFFFABRRRQAHiiiigApD0paKAE7UlOooAbRS8dKO3NACUUopD1oAKKUjiko",
        "AKXHFJSnpQADvSfjRRQAd6XrSDrSnigAzikooHWgAHWnd6TiloAKKKKACiijvQAmKOhpaKAE980lLxijHNAB25pKcabQAUo6UlFA",
        "C4pKXOTRxQAZpKKKAFzRn2pKKAFzS9RTaUdKAFHSiiigApDRn2oNACdqUcikooAU0lO6im0AFL2NJRQAYopc4pKAClHSkoHNACjF",
        "BxRijFACUuKOh6UUAGKOgpaKAEA5oOaWigBMUAc0tFABR3oooATnNLRRQAUUUUAFFFFABRRRQIKKKKAsFFFFABRRRQMKKKKACiii",
        "gAooooAKKKKAClycUnTtRQAvWkwacOKKAG4NOoooAKO9FFABRRRQAhpKcaT8KAEopcUlABRRRQAUUUUAFFFFABRRRQAUUUUAFFFF",
        "ABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABiijPFFABRRRQAUUUUAFFFFABSkCkpc0AApD1pelHXmgBKKKKADvSZ9KWk96AA5pKXr",
        "Rj3oATrRg0uMd6SgApc80lLj3oADSUuPekxQAUUUpoASl5FJSnpQAelLTR1p1ABiilzSUAFFFFABjFFFFACcCjIoxmjFAC02l5FJ",
        "QAopKKXFAARQKM0CgAI5oxzRmjp3oATBopR3pKAFPpRzik70Z5oAUDmilooAbRSkc0YoASilx6UCgAFB6UGkoAKKO1FABRR2p2KA",
        "G0oFLRQAUUUpoASiijFABS4oHFBHNACUopKUUAIetKRxSUUAFFFFACkcUlFFABQOtFFACmkoooAKKKKACiiigAooooAKKKKACiii",
        "gAooooACMHFFFFABRmjtSg0AA560uKKKACiiigAooooAKKKKACiiigAooooAKKKKAExSYp1FACYoxS0UAJikp1FADaKUiigBKKUC",
        "gigBKKKXigBKKKKACiiigAooooAKKKKACiiigApQOKSigAHWg0UUAFKRxSUUAKKQ9aKKACiiigAooooAKKKKACiiigAoopDmgBOh",
        "ozRg0YoAUkUCkpcUAGOOKXFFFABRRRQAmKTvTqMUANpetGKB1oAMelLRmigAooooAKKKKACiik5xQAtFNwaXkUAKabjmnc0UAJij",
        "nFGOaWgBtFL35pDQAUvU0mKKAFoA4oFAzQAlFFFACjpRSUUAOopQOKSgAooooAKTFLRQAgoIo4zS0AJ26UtFFABRRRQAueKSgdaX",
        "AoASlzikPWlI4oACaM0lFABQDiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoopcUAJRS4oxzQAlFOpMCg",
        "BKXFLiigAooooAKKKKdgCiiiiwBRRRRYAoopcCiwCUUvGaMUWASilxRgUwDFJilHXNKaAG0uKMcUtIBpGKKdjNJikAlFBGKKACii",
        "igAxTcU6jtQA2inYpOaAEop2KTFACUUYxRQAUUd6OKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKAcUUUAFFFFABR",
        "RRQAUUUUAFFFFABRRRQAUUUUAFFFFABRQBQetABRRRQAUUUUAFA5oooAKKKKACiiigAooooATPOaQnNKetJQAZ4pSPegDikoAKXN",
        "JSgcUAJRRSg4oATminUUAKKDz0pO2KUUAJRS4pKACiiigAwaKXPNITmgAooooAKKAM0UAA60ppKKACjFFL0FACUUUUAKTxSUUUAF",
        "FHU0uOKAEooooAKKKKACiiigAooAooAKKKKACiijtQAYNGDSil70AJjijilooAQdKWiigAoooosAUUUU7AFFFFMBcUce9Gc0AUAK",
        "OTgUHOaFGGBzTv4smgBu3FHHoKd940BcGgBtFPKjNIV5yPyoATBHNJyaXPy0DOe9AAAO/SgAkcdKVsDoBmjOOi0ANoxxmlPPagMM",
        "YxQAlKBk0HnnFKtAARt5FAY55pW5ApMADqDQAEE9qFBB5o59aB9aBXE2nHSm45OafzjGaQjigdxuBRilxzRQA3Bop3c5FFACHgYp",
        "KUikxQAUUUUgCkxzS0UgExSd6dRQA09aKDR2zQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRR",
        "RQAUUUUAFFFFABiijPFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAhHNJS55pKACiiigAooooAUnikopRQAD0ooPrRQAo6",
        "0vAoxxSUAOpMCkxRg0AHeijBpw6UANop1FACAcUlOptABRRRQAuBQKQdaU0ABxQelJRg0AFLjikooAKKKB1oAKXnFKfak7UEhilH",
        "FIBS0AJikpeKOtABznFHOetBpe+KAEPFHGKMc0tA0Nop1JjmgYAcUcZowKWgAooooAKKKM4p2AKKKKYBRTu1JxmgBKUUY+XNAxQA",
        "HAPHIoxTgcGk60AJilHSiigBccZpM5pxPpQAM80ANBx0qQnAzTW6UAgHA6UAOopMikbJoAbTx0pc005J6UALgE0DPelpM5HFACcc",
        "4/GkxzkUucUUCuJyBRjpil70UCuGW9aaOtOooHcKKKMGgQYooooAMCiijNACHrzRjJ4pcZoUYNA0NpDT8fPkUYBzjrQMZ1oGKXoa",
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
            // 原盘：中心 (0.482, 0.806)，宽约图宽 1.0，
            // 高约图高 0.257；黑心中心 (0.482, 0.790)
            let discW = imgW * 1.0
            let discH = imgH * 0.257
            let album = imgW * 0.42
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
                // 盘体先去色：原薄荷绿盘面抽成浅灰透明，
                // 再以取色做盘体本身上色（渐变+纹路），
                // 不是在绿盘上叠一层颜色
                Ellipse()
                    .fill(Color(white: 0.82))
                    .frame(width: discW, height: discH)
                    .blendMode(.saturation)
                    .position(x: px(0.482), y: py(0.806))
                    .allowsHitTesting(false)
                Ellipse()
                    .fill(LinearGradient(
                        colors: [tint.opacity(0.92),
                                 tint.opacity(0.62),
                                 tint.opacity(0.88)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing))
                    .frame(width: discW, height: discH)
                    .position(x: px(0.482), y: py(0.806))
                    .allowsHitTesting(false)
                // 盘面纹路圈
                ForEach(0..<7, id: \.self) { i in
                    Ellipse()
                        .stroke(.white.opacity(0.20), lineWidth: 1)
                        .frame(width: discW * (0.96 - Double(i) * 0.09),
                               height: discH * (0.96 - Double(i) * 0.09))
                        .position(x: px(0.482), y: py(0.806))
                        .allowsHitTesting(false)
                }
                Ellipse()
                    .fill(tint.opacity(0.35))
                    .frame(width: discW * 0.98, height: discH * 0.96)
                    .blur(radius: 26)
                    .position(x: px(0.482), y: py(0.806))
                    .allowsHitTesting(false)
                // 唱臂压回盘面上（盘体上色后重画，不被盖住）
                Path { p in
                    p.move(to: CGPoint(x: px(0.748), y: py(0.735)))
                    p.addLine(to: CGPoint(x: px(0.718), y: py(0.868)))
                }
                .stroke(Color(white: 0.08),
                        style: StrokeStyle(lineWidth: 7,
                                           lineCap: .round))
                .allowsHitTesting(false)
                Circle().fill(Color(white: 0.10))
                    .frame(width: 34, height: 34)
                    .overlay(Circle().stroke(.white.opacity(0.35),
                                             lineWidth: 2)
                        .frame(width: 18, height: 18))
                    .position(x: px(0.748), y: py(0.735))
                    .allowsHitTesting(false)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(white: 0.08))
                    .frame(width: 20, height: 34)
                    .rotationEffect(.degrees(14))
                    .position(x: px(0.716), y: py(0.872))
                    .allowsHitTesting(false)
                // 盘心封面跟着唱片旋转 + 转动光纹
                TimelineView(.animation(minimumInterval: 1.0 / 30.0,
                                        paused: !player.isPlaying)) { ctx in
                    ZStack {
                        SongCoverImage(song: song,
                                       size: discW * 0.34,
                                       cornerRadius: discW * 0.17,
                                       onDark: true)
                            .id(song.key)
                            .transition(.opacity)
                        // 转动光纹：一道弧跟着转，看得出在转
                        Circle()
                            .trim(from: 0.02, to: 0.30)
                            .stroke(.white.opacity(0.30),
                                    style: StrokeStyle(
                                        lineWidth: discW * 0.05,
                                        lineCap: .round))
                            .frame(width: discW * 0.80,
                                   height: discW * 0.80)
                            .blur(radius: 6)
                    }
                    .frame(width: discW, height: discW)
                    .rotationEffect(.degrees(angle(at: ctx.date)))
                    .scaleEffect(y: discH / discW)
                }
                .position(x: px(0.482), y: py(0.790))
                .allowsHitTesting(false)
                // 点唱片暂停/播放（原盘位置）
                Ellipse()
                    .fill(.clear)
                    .frame(width: discW, height: discH)
                    .contentShape(Ellipse())
                    .position(x: px(0.482), y: py(0.806))
                    .highPriorityGesture(TapGesture().onEnded {
                        onTapDisc()
                    })
                    .accessibilityLabel(player.isPlaying
                                        ? "暂停" : "播放")
                // 左侧立体专辑 + 上方歌词，同朝向
                VStack(alignment: .leading, spacing: 18) {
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
                    .frame(width: album * 1.5, alignment: .leading)
                    // 真立体包装盒：正面封面 + 左侧书脊面 +
                    // 顶面，厚度错位画出盒体，塑封斜光扫过正面
                    let depth = album * 0.10
                    let dy = depth * 0.62
                    ZStack(alignment: .topLeading) {
                        // 顶面
                        Path { p in
                            p.move(to: CGPoint(x: 0, y: 0))
                            p.addLine(to: CGPoint(x: album, y: 0))
                            p.addLine(to: CGPoint(x: album + depth, y: dy))
                            p.addLine(to: CGPoint(x: depth, y: dy))
                            p.closeSubpath()
                        }
                        .fill(LinearGradient(
                            colors: [.white.opacity(0.55),
                                     .white.opacity(0.16)],
                            startPoint: .top, endPoint: .bottom))
                        // 左侧书脊面（盒厚）
                        Path { p in
                            p.move(to: CGPoint(x: 0, y: 0))
                            p.addLine(to: CGPoint(x: depth, y: dy))
                            p.addLine(to: CGPoint(x: depth,
                                                  y: dy + album))
                            p.addLine(to: CGPoint(x: 0, y: album))
                            p.closeSubpath()
                        }
                        .fill(LinearGradient(
                            colors: [.white.opacity(0.34),
                                     .black.opacity(0.42)],
                            startPoint: .leading, endPoint: .trailing))
                        // 正面封面
                        ZStack {
                            Rectangle().fill(Color(white: 0.12))
                                .frame(width: album, height: album)
                            SongCoverImage(song: song, size: album,
                                           cornerRadius: 2, onDark: true)
                            // 塑封斜光
                            LinearGradient(
                                colors: [.clear,
                                         .white.opacity(0.20), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing)
                                .frame(width: album, height: album)
                                .allowsHitTesting(false)
                            Rectangle()
                                .stroke(.white.opacity(0.28),
                                        lineWidth: 1)
                                .frame(width: album, height: album)
                        }
                        .frame(width: album, height: album)
                        .offset(x: depth, y: dy)
                    }
                    .frame(width: album + depth, height: album + dy)
                    .shadow(color: .black.opacity(0.65),
                            radius: 16, x: 8, y: 12)
                    .contentShape(Rectangle())
                    .highPriorityGesture(TapGesture().onEnded {
                        onTapAlbum()
                    })
                    .accessibilityLabel("展开专辑")
                }
                .rotation3DEffect(.degrees(10),
                                  axis: (x: 0, y: 1, z: 0),
                                  perspective: 0.55)
                .offset(x: switchOffset + dragX * 0.5)
                .opacity(switchOpacity)
                // 左边留边，歌词和专辑不被屏边裁掉
                .frame(width: w, alignment: .leading)
                .padding(.leading, 22)
                .position(x: w / 2, y: py(0.50))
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
    /// 前奏三点第 i 颗亮不亮：按播到第一句的进度三等分
    private func introDotLit(_ i: Int) -> Bool {
        guard let first = player.lyrics.first, first.time > 0 else {
            return true
        }
        return clock.time >= first.time * Double(i + 1) / 3
    }
    var body: some View {
        let idx = player.lyrics.lastIndex { $0.time <= clock.time }
        VStack(alignment: state.lyricLeft ? .leading : .center,
               spacing: min(max(screenHeight * 0.022, 14), 22)) {
            if idx == nil {
                // 前奏：第一行三点，第一句放第二行等着，
                // 不留一片空白看着像卡住。三点按前奏进度
                // 一颗一颗亮，唱到第一句正好全亮。
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .fill(.white.opacity(
                                introDotLit(i) ? 1 : 0.32))
                            .frame(width: 9, height: 9)
                    }
                }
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
                Text(line.text)
                    .font(.system(size: size, weight: .heavy))
                    .foregroundStyle(.white.opacity(active ? 1 : 0.48))
                    .multilineTextAlignment(state.lyricLeft ? .leading : .center)
                    .fixedSize(horizontal: false, vertical: true)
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
                    HStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { i in
                            Circle()
                                .fill(.white.opacity(
                                    first.time <= 0
                                        || clock.time >= first.time
                                            * Double(i + 1) / 3
                                        ? 1 : 0.32))
                                .frame(width: 9, height: 9)
                        }
                    }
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
            .animation(lastIdx != nil
                       && abs(idx - (lastIdx ?? idx)) <= 1
                       && lastSeekSerial == clock.seekSerial
                       ? .easeInOut(duration: 0.45) : nil,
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
                Text(line.text)
                    .font(.system(size: 27 * scale,
                                  weight: offset == 0 ? .bold : .semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    // 长句完整换行：不限行数、高度按折行长，
                    // 不许压成一行出省略号
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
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
    var body: some View {
        if player.lyrics.isEmpty {
            VStack { Spacer(); Text("暂无歌词").foregroundStyle(.white.opacity(0.62)); Spacer() }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { onBlankTap() }
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: state.lyricLeft ? .leading : .center, spacing: 0) {
                        Color.clear.frame(height: 320)
                            .contentShape(Rectangle())
                            .onTapGesture { onBlankTap() }
                        ForEach(Array(player.lyrics.enumerated()), id: \.offset) { i, line in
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
                                    fallbackOpacity: fade(index: i)))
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
                        Color.clear.frame(height: 320)
                            .contentShape(Rectangle())
                            .onTapGesture { onBlankTap() }
                    }
                }
                .scrollIndicators(.hidden)
                // 上下慢慢消失，不被边切断：整块歌词上下各留约两成
                // 渐隐带，字滚到边上一点点淡没，没有硬线（照她说的）
                .mask {
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black.opacity(0.35), location: 0.06),
                        .init(color: .black.opacity(0.75), location: 0.12),
                        .init(color: .black, location: 0.20),
                        .init(color: .black, location: 0.80),
                        .init(color: .black.opacity(0.75), location: 0.88),
                        .init(color: .black.opacity(0.35), location: 0.94),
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
                            // 滑动歌词算操作：没沉浸重新计时，
                            // 沉浸时滑动直接唤醒（照网页）
                            guard Date().timeIntervalSince(lastInteract) > 1 else { return }
                            lastInteract = Date()
                            onInteract()
                        }
                )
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
                    } else {
                        withAnimation(.easeInOut(duration: 0.4)) {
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
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *), viewportHeight > 0 {
            content.visualEffect { effect, proxy in
                let center = proxy.frame(in: .named("lyricScroll")).midY
                let anchor = anchorOffset
                let half = max(screenHeight * 0.35, 1)
                let d = min(1.0, Double(abs(center - anchor) / half))
                let p = center > anchor ? pow(d, 1.7) * 0.97 : pow(d, 1.2)
                return effect.opacity(max(0, 1 - p))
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
            state.playerStyle = "唱片"; state.persist()
            state.showToast("唱片")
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
            .onDisappear { pollTask?.cancel() }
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
        Task {
            busy = true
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
        func check(_ webView: WKWebView) {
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
        view.customUserAgent =
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36"
        let address: String
        switch platform {
        case "netease": address = "https://music.163.com/m/login"
        case "qq": address = "https://y.qq.com/n/ryqq/profile"
        case "qishui": address = "https://www.qishui.com/"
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
                VStack(alignment: .leading, spacing: 0) {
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
                                        player.play(
                                            songs: card.songs,
                                            startAt: 0)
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
                                        player.setMode(.shuffle)
                                        player.play(
                                            songs: card.songs,
                                            startAt: 0)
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

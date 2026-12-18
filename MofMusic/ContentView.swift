import SwiftUI

struct ContentView: View {
    var body: some View {
        // 真站已按真屏高度 + env(safe-area-inset-*) 适配（viewport-fit=cover）。
        // 这里 WebView 铺满全屏、忽略安全区，让网页自己处理灵动岛 / 小白条，
        // wrapper 不再加边距，避免底栏被顶起来或双重留白。
        WebView(url: URL(string: "https://mmmmmof.us.ci/")!)
            .ignoresSafeArea(.all)
    }
}

import SwiftUI

@main
struct ShanhaiApp: App {
    @State private var controller: GlobeController? = {
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        do { return GlobeController(geo: try GeoData(device: device)) } catch {
            NSLog("Shanhai geo load failed: \(error)")
            return nil
        }
    }()

    init() {
        // 只有一个地球（相机、渲染器都是共享的），不让窗口合并成标签页，也就没有标签栏上的「＋」
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    var body: some Scene {
        WindowGroup {
            if let controller {
                ContentView(controller: controller)
                    .frame(minWidth: 900, minHeight: 600)
                    // 全屏时工具栏是一条不透明的白条压在地球上方；改成鼠标移到顶部才出现（同「地图」）
                    .windowToolbarFullScreenVisibility(.onHover)
            } else {
                Text("地理数据加载失败").padding(40)
            }
        }
        .defaultSize(width: 1280, height: 820)
        .commands {
            // 去掉「新建窗口」：第二个窗口会抢走共享的视图和渲染器，旧窗口就不动了
            CommandGroup(replacing: .newItem) {}
            // 「文件」菜单空了会整个消失，里面的「关闭」也跟着没了，补到「窗口」菜单
            CommandGroup(before: .windowSize) {
                Button("关闭") { NSApp.keyWindow?.performClose(nil) }.keyboardShortcut("w")
            }
            if let c = controller {
                CommandMenu("地图") {
                    Button("普通") { c.mode = .political }.keyboardShortcut("1")
                    Button("地形") { c.mode = .terrain }.keyboardShortcut("2")
                    Button("复古") { c.mode = .vintage }.keyboardShortcut("3")
                    Button("黑金") { c.mode = .blackgold }.keyboardShortcut("4")
                    Divider()
                    Button("搜索…") { c.searchRequest += 1 }.keyboardShortcut("f")
                    Button("回到整个地球") { c.home() }.keyboardShortcut("0")
                    Button("3D 视角") { c.toggle3D() }.keyboardShortcut("d")
                    Button(c.climateOn ? "关闭季风" : "季风") { c.toggleClimate() }.keyboardShortcut("j")
                    Button("放大") { c.zoomAnimated(0.5) }.keyboardShortcut("=")
                    Button("缩小") { c.zoomAnimated(2) }.keyboardShortcut("-")
                    Divider()
                    Button("关闭介绍") { c.clearSelection() }.keyboardShortcut(.escape, modifiers: [])
                }
            }
        }
        .windowToolbarStyle(.unified(showsTitle: false))
    }
}

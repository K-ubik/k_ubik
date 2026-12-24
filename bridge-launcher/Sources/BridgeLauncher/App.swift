import SwiftUI
import UIKit

struct AppItem: Identifiable {
    let id: String // bundle id
    let name: String
    let icon: UIImage?
}

enum AppCatalog {
    static func load() -> [AppItem] {
        var items: [AppItem] = []
        if let wsClass = NSClassFromString("LSApplicationWorkspace") as? NSObject.Type,
           let ws = wsClass.perform(NSSelectorFromString("defaultWorkspace"))?.takeUnretainedValue() as? NSObject,
           let proxies = ws.perform(NSSelectorFromString("allApplications"))?.takeUnretainedValue() as? [NSObject] {
            for p in proxies {
                guard let bid = p.value(forKey: "bundleIdentifier") as? String,
                      bid != "com.kubik.bridge.launcher" else { continue }
                let type = (p.value(forKey: "applicationType") as? String) ?? ""
                if type == "System" {
                    // keep only visible system apps: those with an icon name / not hidden
                    if let tags = p.value(forKey: "appTags") as? [String], tags.contains("hidden") { continue }
                }
                let name = (p.value(forKey: "localizedName") as? String) ?? bid
                items.append(AppItem(id: bid, name: name, icon: icon(for: bid)))
            }
        }
        if items.isEmpty { items = fallback }
        return items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func icon(for bid: String) -> UIImage? {
        let sel = NSSelectorFromString("_applicationIconImageForBundleIdentifier:format:scale:")
        guard UIImage.responds(to: sel) else { return nil }
        let imp = UIImage.method(for: sel)
        typealias Fn = @convention(c) (AnyClass, Selector, NSString, Int, CGFloat) -> UIImage?
        let fn = unsafeBitCast(imp, to: Fn.self)
        return fn(UIImage.self, sel, bid as NSString, 2, UIScreen.main.scale)
    }

    static func launch(_ bid: String) {
        if let wsClass = NSClassFromString("LSApplicationWorkspace") as? NSObject.Type,
           let ws = wsClass.perform(NSSelectorFromString("defaultWorkspace"))?.takeUnretainedValue() as? NSObject {
            _ = ws.perform(NSSelectorFromString("openApplicationWithBundleID:"), with: bid)
        }
    }

    static let fallback: [AppItem] = [
        ("com.apple.mobilephone","Telefon"),("com.apple.MobileSMS","Wiadomości"),
        ("com.apple.mobilesafari","Safari"),("com.apple.camera","Aparat"),
        ("com.apple.mobileslideshow","Zdjęcia"),("com.apple.Preferences","Ustawienia"),
        ("com.apple.Music","Muzyka"),("com.apple.AppStore","App Store"),
        ("org.coolstar.SileoStore","Sileo"),("xyz.willy.Zebra","Zebra"),
        ("com.tigisoftware.Filza","Filza"),("ws.hbang.Terminal","Terminal"),
    ].map { AppItem(id: $0.0, name: $0.1, icon: icon(for: $0.0)) }
}

struct HoneycombView: View {
    @State private var apps: [AppItem] = []
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1

    // honeycomb positions: hex rings around center
    func positions(count: Int, spacing: CGFloat) -> [CGPoint] {
        var pts: [CGPoint] = [.zero]
        var ring = 1
        while pts.count < count {
            for side in 0..<6 {
                for i in 0..<ring {
                    if pts.count >= count { break }
                    let angle = Double(side) * .pi / 3
                    let a2 = Double(side + 1) * .pi / 3
                    let x1 = cos(angle) * Double(ring), y1 = sin(angle) * Double(ring)
                    let x2 = cos(a2) * Double(ring), y2 = sin(a2) * Double(ring)
                    let t = Double(i) / Double(ring)
                    pts.append(CGPoint(x: (x1 + (x2 - x1) * t) * Double(spacing),
                                       y: (y1 + (y2 - y1) * t) * Double(spacing) * 0.92))
                }
            }
            ring += 1
        }
        return pts
    }

    var body: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 86
            let pts = positions(count: apps.count, spacing: spacing)
            ZStack {
                Color.black.ignoresSafeArea()
                ForEach(Array(apps.enumerated()), id: \.element.id) { idx, app in
                    let p = pts[idx]
                    let dx = (p.x * scale + offset.width) / max(geo.size.width / 2, 1)
                    let dy = (p.y * scale + offset.height) / max(geo.size.height / 2, 1)
                    let dist = min(sqrt(dx * dx + dy * dy), 1.4)
                    let s = max(0.35, 1.15 - dist * 0.55) * scale
                    Button { AppCatalog.launch(app.id) } label: {
                        VStack(spacing: 2) {
                            Group {
                                if let icon = app.icon {
                                    Image(uiImage: icon).resizable().scaledToFill()
                                } else {
                                    ZStack {
                                        Color.gray.opacity(0.4)
                                        Text(String(app.name.prefix(1))).foregroundColor(.white).font(.title2.bold())
                                    }
                                }
                            }
                            .frame(width: 62, height: 62)
                            .clipShape(Circle())
                            Text(app.name).font(.system(size: 9)).foregroundColor(.white)
                                .lineLimit(1).frame(width: 76)
                        }
                    }
                    .scaleEffect(s)
                    .position(x: geo.size.width / 2 + p.x * scale + offset.width,
                              y: geo.size.height / 2 + p.y * scale + offset.height)
                }
            }
            .gesture(DragGesture()
                .onChanged { v in offset = CGSize(width: lastOffset.width + v.translation.width,
                                                  height: lastOffset.height + v.translation.height) }
                .onEnded { _ in lastOffset = offset })
            .gesture(MagnificationGesture()
                .onChanged { v in scale = min(max(lastScale * v, 0.45), 1.6) }
                .onEnded { _ in lastScale = scale })
            .onTapGesture(count: 2) {
                withAnimation(.spring()) { offset = .zero; lastOffset = .zero; scale = 1; lastScale = 1 }
            }
        }
        .onAppear { if apps.isEmpty { apps = AppCatalog.load() } }
    }
}

@main
struct BridgeLauncherApp: App {
    var body: some Scene { WindowGroup { HoneycombView() } }
}

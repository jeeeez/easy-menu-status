import AppKit
import SwiftUI
import WebKit

private struct WebViewContainer: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        if nsView.url != url {
            nsView.load(URLRequest(url: url))
        }
    }
}

final class BrowserWindowManager {
    static let shared = BrowserWindowManager()

    private var windows: [String: (window: NSWindow, controller: BrowserWindowContent)] = [:]

    func open(key: String, url: URL, title: String, size: WindowSizeConfig?) {
        let normalizedKey = key.lowercased()
        let frame = calculateFrame(size: size)

        if let existing = windows[normalizedKey] {
            existing.controller.url = url
            existing.window.title = title
            existing.window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let content = BrowserWindowContent(url: url)
        let hosting = NSHostingView(rootView: BrowserWindowView(content: content))
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.contentView = hosting
        window.isReleasedWhenClosed = false
        window.setFrame(frame, display: true)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            self?.windows.removeValue(forKey: normalizedKey)
        }

        windows[normalizedKey] = (window, content)
    }

    private func calculateFrame(size: WindowSizeConfig?) -> NSRect {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        guard let size else {
            let w = min(1100, screen.width * 0.8)
            let h = min(760, screen.height * 0.8)
            return NSRect(x: screen.midX - w / 2, y: screen.midY - h / 2, width: w, height: h)
        }
        switch size {
        case .custom(let width, let height, let x, let y, _):
            let w = CGFloat(width)
            let h = CGFloat(height)
            let fx = x.map { CGFloat($0) } ?? (screen.midX - w / 2)
            let fy = y.map { CGFloat($0) } ?? (screen.midY - h / 2)
            return NSRect(x: fx, y: fy, width: w, height: h)
        case .preset(let name):
            switch name {
            case "left":
                return NSRect(x: screen.minX, y: screen.minY, width: screen.width / 2, height: screen.height)
            case "right":
                return NSRect(x: screen.midX, y: screen.minY, width: screen.width / 2, height: screen.height)
            case "top":
                return NSRect(x: screen.minX, y: screen.midY, width: screen.width, height: screen.height / 2)
            case "bottom":
                return NSRect(x: screen.minX, y: screen.minY, width: screen.width, height: screen.height / 2)
            default:
                return screen
            }
        }
    }
}

private final class BrowserWindowContent: ObservableObject {
    @Published var url: URL
    init(url: URL) { self.url = url }
}

private struct BrowserWindowView: View {
    @ObservedObject var content: BrowserWindowContent
    var body: some View {
        WebViewContainer(url: content.url)
            .frame(minWidth: 480, minHeight: 360)
    }
}

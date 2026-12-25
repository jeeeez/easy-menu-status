import AppKit
import SwiftUI

final class QuickCommandPanel: NSPanel {
    static let panelWidth: CGFloat = 760
    static let panelHeight: CGFloat = 450

    private let viewState = QuickCommandViewState()
    private unowned let controller: AppController

    init(controller: AppController) {
        self.controller = controller
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Self.panelWidth, height: Self.panelHeight),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isMovableByWindowBackground = false
        becomesKeyOnlyIfNeeded = false

        let rootView = QuickCommandView(controller: controller, state: viewState)
        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = contentView?.bounds ?? .zero
        hosting.autoresizingMask = [.width, .height]
        contentView = hosting
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func applyTheme(_ theme: TideTheme) {
        appearance = theme.nsAppearance
    }

    @discardableResult
    func present(theme: TideTheme) -> NSScreen? {
        applyTheme(theme)
        viewState.reset()
        let targetScreen = positionNearCursorScreen()
        makeKeyAndOrderFront(nil)
        orderFrontRegardless()
        DispatchQueue.main.async { [weak self] in
            self?.viewState.focusTrigger += 1
        }
        return targetScreen
    }

    override func resignKey() {
        super.resignKey()
        controller.hideQuickCommand()
    }

    override func cancelOperation(_ sender: Any?) {
        controller.hideQuickCommand()
    }

    private func positionNearCursorScreen() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return nil }
        let w = min(Self.panelWidth, visible.width * 0.85)
        let h = Self.panelHeight
        let x = visible.origin.x + (visible.width - w) / 2
        let y = visible.origin.y + visible.height * 0.82 - h
        setFrame(NSRect(x: round(x), y: round(y), width: round(w), height: round(h)), display: true)
        return screen
    }
}

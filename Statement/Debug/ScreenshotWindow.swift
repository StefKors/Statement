//
//  ScreenshotWindow.swift
//  Statement
//
//  Prepares a window for Scripts/screenshots. Nothing in this file exists in a Release build.
//

#if DEBUG
import AppKit

/// Shows one window in a known size on a plain backdrop and tells the script when to capture it.
@MainActor
enum ScreenshotWindow {
    private static var backdrop: NSWindow?

    /// Light or dark for the whole app, whatever the Mac itself uses.
    static func setAppearance() {
        switch ProcessInfo.processInfo.environment["SCREENSHOT_APPEARANCE"] {
        case "light": NSApplication.shared.appearance = NSAppearance(named: .aqua)
        case "dark": NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        default: break
        }
    }

    static func present(size: CGSize, prepare: (NSWindow) -> Void = { _ in }) async {
        var window: NSWindow?
        while window == nil {
            try? await Task.sleep(for: .milliseconds(100))
            window = NSApp.windows.first { $0.isVisible && $0.canBecomeMain }
        }
        guard let window, let screen = NSScreen.screens.max(by: { $0.backingScaleFactor < $1.backingScaleFactor }) else { return }

        let area = screen.visibleFrame
        window.setFrame(CGRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2, width: size.width, height: size.height), display: true)

        prepare(window)

        await showOnBackdrop(window)
        print("SCREENSHOT_WINDOW \(window.windowNumber) \(ProcessInfo.processInfo.processIdentifier)")
        fflush(stdout)
    }

    /// Translucent parts of a window show what is behind it. Make that a plain colour, never the desktop
    /// or another app.
    static func showOnBackdrop(_ window: NSWindow) async {
        backdrop?.orderOut(nil)
        let dark = window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let backdrop = NSWindow(contentRect: window.frame.insetBy(dx: -120, dy: -120), styleMask: .borderless, backing: .buffered, defer: false)
        backdrop.isReleasedWhenClosed = false
        backdrop.backgroundColor = dark ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.93, alpha: 1)
        self.backdrop = backdrop

        window.orderFrontRegardless()
        backdrop.order(.below, relativeTo: window.windowNumber)
        drawAsActive(window)

        try? await Task.sleep(for: .seconds(1.5))
    }

    /// Draws the window as if it were in front, with coloured buttons and full contrast.
    /// Really activating the app would take the keyboard away from whoever is using the Mac.
    private static func drawAsActive(_ window: NSWindow) {
        let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
        for name in ["isKeyWindow", "isMainWindow", "_hasActiveAppearance", "_hasActiveControls", "_hasKeyAppearance", "hasKeyAppearance", "hasMainAppearance",
                     "_isKeyWindow", "_hasMainAppearance", "_forceMainAppearance", "_hasActiveAppearanceIgnoringKeyFocus", "_isKeyWindowIgnoringFocus",
                     "_hasActiveAppearanceForStandardWindowButton:"] {
            guard let method = class_getInstanceMethod(type(of: window), Selector((name))) else { continue }
            class_replaceMethod(type(of: window), Selector((name)), imp_implementationWithBlock(yes), method_getTypeEncoding(method))
        }
        if let frame = window.contentView?.superview, let method = class_getInstanceMethod(type(of: frame), Selector(("_currentThemeStateIsActive"))) {
            class_replaceMethod(type(of: frame), Selector(("_currentThemeStateIsActive")), imp_implementationWithBlock(yes), method_getTypeEncoding(method))
        }
        if let method = class_getInstanceMethod(NSApplication.self, #selector(getter: NSApplication.isActive)) {
            method_setImplementation(method, imp_implementationWithBlock(yes))
        }
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        NotificationCenter.default.post(name: NSWindow.didBecomeMainNotification, object: window)
        // Tell the window buttons and the shadow about it.
        for name in ["acquireKeyAppearance", "acquireMainAppearance", "_setShadowActiveState", "_sendForcedWindowChangedKeyState"] {
            let selector = Selector((name))
            if window.responds(to: selector) { window.perform(selector) }
        }
        window.contentView?.superview?.needsDisplay = true
    }
}

extension NSView {
    func firstDescendant<View: NSView>(_ type: View.Type) -> View? {
        for subview in subviews {
            if let match = subview as? View ?? subview.firstDescendant(type) { return match }
        }
        return nil
    }
}
#endif

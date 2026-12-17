import AppKit
import SwiftUI

/// Puts the floating Cleat on screen while the setting and the Runs say so, and opens its menu.
/// It shows on the active display only and remembers where it sits on each.
@MainActor
final class QuickAccessController {
    private let model: QuickAccessViewModel
    private var handle: HandlePanel?
    private var hosting: HandleHostingView?
    private var menuPanel: QuickMenuPanel?
    private var screenID: String?
    private var monitors: [Any] = []
    private var displayTimer: Timer?
    private var collapse: Task<Void, Never>?

    private var metrics: HandleMetrics { model.metrics }
    private static let displayCheck: TimeInterval = 1
    private static let layoutPass = Duration.milliseconds(40)

    init(model: QuickAccessViewModel) {
        self.model = model
    }

    func start() {
        track()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.replace() } }
        sync()
        #if DEBUG
        applyDebugState()
        #endif
    }

    #if DEBUG
    /// `--quick-access-state=hover|menu`: shows the handle in that state without the pointer.
    private func applyDebugState() {
        switch LaunchOptions.current.quickAccessState {
        case "hover": hover(true)
        case "pulse":
            // Hover on for 3 s, off for 3 s, to watch the cable in motion.
            Task {
                var inside = true
                while true {
                    hover(inside)
                    inside.toggle()
                    try? await Task.sleep(for: .seconds(3))
                }
            }
        case "menu", "menu-hover", "menu-tab-hover":
            // Waits for the handle, which may only appear once a Run starts.
            Task {
                while !model.isVisible { try? await Task.sleep(for: .milliseconds(300)) }
                try? await Task.sleep(for: .seconds(1))
                model.isMenuOpen = true
            }
        default: break
        }
    }
    #endif

    // MARK: State

    private func track() {
        withObservationTracking {
            _ = model.isVisible
            _ = model.isMenuOpen
            _ = model.metrics
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.sync()
                self?.replace()
                self?.track()
            }
        }
    }

    private func sync() {
        guard model.isVisible else { return hide() }
        show()
        if model.isMenuOpen && menuPanel == nil { openMenu() }
        if !model.isMenuOpen && menuPanel != nil { closeMenu() }
    }

    // MARK: Handle

    private func show() {
        guard handle == nil else { return }
        let view = HandleHostingView(rootView: QuickHandleView(model: model))
        view.onHover = { [weak self] in self?.hover($0) }
        view.onClick = { [weak self] in self?.model.isMenuOpen.toggle() }
        view.onDrag = { [weak self] in self?.drag() }
        view.onDragEnd = { [weak self] in self?.drop() }
        let panel = HandlePanel()
        panel.contentView = view
        handle = panel
        hosting = view
        place(on: NSScreen.active)
        panel.orderFrontRegardless()
        displayTimer = Timer.scheduledTimer(withTimeInterval: Self.displayCheck, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.followActiveDisplay() }
        }
    }

    private func hide() {
        closeMenu()
        displayTimer?.invalidate()
        displayTimer = nil
        handle?.orderOut(nil)
        handle = nil
        hosting = nil
        model.isHovering = false
        model.isMenuOpen = false
    }

    private func followActiveDisplay() {
        guard let screen = NSScreen.active, screen.displayUUID != screenID, !isDragging, menuPanel == nil else { return }
        place(on: screen)
    }

    /// Puts the handle where it sits on `screen`.
    private func place(on screen: NSScreen?) {
        guard let screen else { return }
        screenID = screen.displayUUID
        let placement = model.preferences.placement(onDisplay: screen.displayUUID)
        model.edge = placement.edge
        let rest = restFrame(for: placement, on: screen)
        // The cable stays out across a move to another display.
        let extent = model.isHovering ? metrics.outExtent : metrics.restExtent
        handle?.setFrame(HandleDocking.grown(rest, edge: placement.edge, extent: extent), display: true)
    }

    private func replace() {
        guard handle != nil, !isDragging else { return }
        place(on: NSScreen.active)
    }

    private func restFrame(for placement: DockPlacement, on screen: NSScreen) -> CGRect {
        HandleDocking.frame(
            for: placement, size: metrics.size(on: placement.edge, extent: metrics.restExtent),
            in: screen.visibleFrame)
    }

    /// The handle at rest on its display, wherever the panel is while the cable is out.
    private var restingFrame: CGRect? {
        guard let screen = NSScreen.screens.first(where: { $0.displayUUID == screenID }) else { return nil }
        return restFrame(for: model.preferences.placement(onDisplay: screen.displayUUID), on: screen)
    }

    // MARK: Hover

    private func hover(_ isInside: Bool) {
        guard !isDragging else { return }
        collapse?.cancel()
        if isInside {
            resize(toExtent: metrics.outExtent)
            // The panel is wide with the cable still at rest for one layout pass, so the cable
            // grows from the Cleat outward instead of appearing already out.
            collapse = Task { [weak self] in
                try? await Task.sleep(for: Self.layoutPass)
                guard !Task.isCancelled, let self else { return }
                model.isHovering = true
            }
        } else {
            model.isHovering = false
            // The cable takes a moment to go back before the panel shrinks around it.
            collapse = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled, let self, !model.isHovering else { return }
                resize(toExtent: metrics.restExtent)
            }
        }
    }

    /// Changes how far the panel reaches in from its edge, keeping the side on the edge where it is.
    private func resize(toExtent extent: CGFloat) {
        guard let handle, let rest = restingFrame else { return }
        handle.setFrame(HandleDocking.grown(rest, edge: model.edge, extent: extent), display: true)
    }

    // MARK: Drag

    private var isDragging = false
    /// Where the pointer took hold of the handle, from the panel's corner.
    private var grabOffset = CGSize.zero

    private func drag() {
        guard let handle else { return }
        if !isDragging {
            isDragging = true
            collapse?.cancel()
            model.isHovering = false
            model.isMenuOpen = false
            resize(toExtent: metrics.restExtent)
            let pointer = NSEvent.mouseLocation
            grabOffset = CGSize(width: pointer.x - handle.frame.origin.x, height: pointer.y - handle.frame.origin.y)
        }
        let pointer = keepPointerAwayFromEdges()
        handle.setFrameOrigin(CGPoint(x: pointer.x - grabOffset.width, y: pointer.y - grabOffset.height))
    }

    /// While dragging, the pointer never touches an outer edge of a display: there macOS would
    /// reveal the Dock or fire a hot corner. Returns where the pointer is after.
    private func keepPointerAwayFromEdges() -> CGPoint {
        let pointer = NSEvent.mouseLocation
        let screens = NSScreen.screens
        guard let primary = screens.first,
              let safe = PointerGuard.safePoint(for: pointer, screens: screens.map(\.frame))
        else { return pointer }
        // Quartz counts y down from the top of the primary display; AppKit counts up from its bottom.
        CGWarpMouseCursorPosition(CGPoint(x: safe.x, y: primary.frame.height - safe.y))
        return safe
    }

    /// Snaps to the nearest edge of the display the handle was dropped on, and remembers it.
    private func drop() {
        defer { isDragging = false }
        guard let handle else { return }
        let center = CGPoint(x: handle.frame.midX, y: handle.frame.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.active
        guard let screen else { return }
        let placement = HandleDocking.placement(droppedAt: center, in: screen.visibleFrame)
        model.preferences.setPlacement(placement, onDisplay: screen.displayUUID)
        place(on: screen)
    }

    // MARK: Menu

    private func openMenu() {
        guard let rest = restingFrame else { return }
        let view = NSHostingView(rootView: QuickMenuView(model: model) { [weak self] in self?.layoutMenu(height: $0) })
        let panel = QuickMenuPanel()
        panel.contentView = view
        panel.onCancel = { [weak self] in self?.model.isMenuOpen = false }
        menuPanel = panel
        layoutMenu(height: view.fittingSize.height, anchor: rest)
        panel.makeKeyAndOrderFront(nil)
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                MainActor.assumeIsolated { self?.model.isMenuOpen = false }
            },
            NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
                if let self, event.window !== menuPanel, event.window !== handle { model.isMenuOpen = false }
                return event
            },
        ].compactMap { $0 }
    }

    private func closeMenu() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        menuPanel?.orderOut(nil)
        menuPanel = nil
    }

    private func layoutMenu(height: CGFloat, anchor: CGRect? = nil) {
        guard let panel = menuPanel, let rest = anchor ?? restingFrame, height > 0,
              let screen = NSScreen.screens.first(where: { $0.displayUUID == screenID }) else { return }
        let frame = HandleDocking.menuFrame(
            anchoredTo: rest, edge: model.edge, size: CGSize(width: LayoutSize.quickMenuWidth, height: height),
            gap: LayoutSize.quickMenuGap, in: screen.visibleFrame)
        panel.setFrame(frame, display: true)
        panel.invalidateShadow()
    }
}

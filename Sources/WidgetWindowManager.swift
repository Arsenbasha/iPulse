import SwiftUI
import AppKit

// MARK: - Borderless Non-Activating Draggable Desktop Widget Window

final class WidgetHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
    override var mouseDownCanMoveWindow: Bool {
        true
    }
}

final class DesktopWidgetPanel: NSPanel {
    var onOriginChanged: ((CGPoint) -> Void)?
    var onDoubleClick: (() -> Void)?

    private var dragStartMouse: NSPoint = .zero
    private var dragStartOrigin: NSPoint = .zero
    private var isDraggingPanel: Bool = false

    private var forwardedDownToControls: Bool = false

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if ignoresMouseEvents {
            super.sendEvent(event)
            return
        }

        switch event.type {
        case .leftMouseDown:
            dragStartMouse = NSEvent.mouseLocation
            dragStartOrigin = frame.origin
            isDraggingPanel = false
            let loc = event.locationInWindow
            let inTopRightControls = (loc.x > frame.width - 132) && (loc.y > frame.height - 40)
            forwardedDownToControls = inTopRightControls
            if inTopRightControls {
                super.sendEvent(event)
            } else {
                NSCursor.openHand.set()
            }

        case .leftMouseDragged:
            let cur = NSEvent.mouseLocation
            let dx = cur.x - dragStartMouse.x
            let dy = cur.y - dragStartMouse.y
            if isDraggingPanel || !forwardedDownToControls || hypot(dx, dy) > 3.0 {
                isDraggingPanel = true
                NSCursor.closedHand.set()
                setFrameOrigin(NSPoint(x: dragStartOrigin.x + dx, y: dragStartOrigin.y + dy))
                return
            }
            super.sendEvent(event)

        case .leftMouseUp:
            if isDraggingPanel {
                isDraggingPanel = false
                NSCursor.arrow.set()
                onOriginChanged?(frame.origin)
                if forwardedDownToControls {
                    forwardedDownToControls = false
                    super.sendEvent(event)
                }
                return
            }
            NSCursor.arrow.set()
            if forwardedDownToControls {
                forwardedDownToControls = false
                super.sendEvent(event)
            } else if event.clickCount == 2 {
                onDoubleClick?()
            }

        default:
            super.sendEvent(event)
        }
    }
}

// MARK: - Widget Window Manager

@MainActor
final class WidgetWindowManager: NSObject, NSWindowDelegate {
    private var windows: [DesktopWidgetKind: DesktopWidgetPanel] = [:]
    private var windowToKind: [ObjectIdentifier: DesktopWidgetKind] = [:]
    private weak var viewModel: AppViewModel?
    private var isUpdatingFrameProgrammatically = false

    var hasVisibleWidgets: Bool {
        windows.values.contains { $0.isVisible }
    }

    func attach(viewModel: AppViewModel) {
        self.viewModel = viewModel
        syncAllWidgets()
    }

    func syncAllWidgets() {
        guard let vm = viewModel else { return }
        for kind in DesktopWidgetKind.allCases {
            let cfg = vm.widgetConfig(for: kind)
            if cfg.enabled {
                showOrUpdateWidget(kind: kind, config: cfg, vm: vm)
            } else {
                hideWidget(kind: kind)
            }
        }
    }

    private func showOrUpdateWidget(kind: DesktopWidgetKind, config: DesktopWidgetConfig, vm: AppViewModel) {
        let targetSize = config.size.dimensions
        let isPinnedOnTop = config.pinned || vm.widgetsFloatingHUD
        // When pinned: .floating keeps the widget overlaid above all normal app windows (and full-screen spaces).
        // When unpinned: Layer -1 sits cleanly on the Desktop above Wallpaper/Icons/WindowServer strips, below normal windows.
        let level: NSWindow.Level = isPinnedOnTop
            ? .floating
            : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.normalWindow)) - 1)
        let behavior: NSWindow.CollectionBehavior = isPinnedOnTop
            ? [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            : [.canJoinAllSpaces, .stationary, .ignoresCycle]

        if let existing = windows[kind] {
            existing.level = level
            existing.collectionBehavior = behavior
            existing.ignoresMouseEvents = vm.widgetsClickThrough
            existing.isMovableByWindowBackground = !vm.widgetsClickThrough

            // Resize anchored to top-right if placed on right half of screen, else top-left
            let curFrame = existing.frame
            if abs(curFrame.width - targetSize.width) > 1 || abs(curFrame.height - targetSize.height) > 1 {
                let screenFrame = (existing.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
                let isRightHalf = curFrame.midX > screenFrame.midX
                var newX = isRightHalf ? (curFrame.maxX - targetSize.width) : curFrame.minX
                var newY = curFrame.maxY - targetSize.height
                newX = min(max(screenFrame.minX + 8, newX), screenFrame.maxX - targetSize.width - 8)
                newY = min(max(screenFrame.minY + 8, newY), screenFrame.maxY - targetSize.height - 8)

                isUpdatingFrameProgrammatically = true
                existing.setFrame(NSRect(x: newX, y: newY, width: targetSize.width, height: targetSize.height), display: true, animate: true)
                isUpdatingFrameProgrammatically = false
                vm.updateWidgetOrigin(kind, x: newX, y: newY)
            }

            if !existing.isVisible {
                existing.orderFrontRegardless()
            }
            return
        }

        // Create new widget panel
        let origin = resolvedOrigin(for: kind, config: config, size: targetSize)
        let rect = NSRect(origin: origin, size: targetSize)
        let panel = DesktopWidgetPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = level
        panel.ignoresMouseEvents = vm.widgetsClickThrough
        panel.isMovableByWindowBackground = !vm.widgetsClickThrough
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = behavior
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.delegate = self

        let hosting = WidgetHostingView(rootView: DesktopWidgetRootView(kind: kind, vm: vm, feed: vm.widgetFeed))
        hosting.sizingOptions = []
        hosting.frame = NSRect(origin: .zero, size: targetSize)
        panel.contentView = hosting
        panel.onOriginChanged = { [weak self, weak vm] newOrigin in
            guard let self, !self.isUpdatingFrameProgrammatically else { return }
            vm?.updateWidgetOrigin(kind, x: newOrigin.x, y: newOrigin.y)
        }
        panel.onDoubleClick = { [weak vm] in
            vm?.openDashboard()
        }

        windows[kind] = panel
        windowToKind[ObjectIdentifier(panel)] = kind
        panel.orderFrontRegardless()
    }

    private func hideWidget(kind: DesktopWidgetKind) {
        guard let win = windows[kind] else { return }
        win.orderOut(nil)
    }

    func resetPositionsToDesktopGrid() {
        guard let vm = viewModel else { return }
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var cursorY = screen.maxY - 18

        for kind in DesktopWidgetKind.allCases {
            let cfg = vm.widgetConfig(for: kind)
            guard cfg.enabled else { continue }
            let sz = cfg.size.dimensions
            let x = screen.maxX - sz.width - 18
            var y = cursorY - sz.height
            if y < screen.minY + 18 {
                y = screen.minY + 18
            }
            cursorY = y - 14
            vm.updateWidgetOrigin(kind, x: x, y: y)

            if let win = windows[kind] {
                isUpdatingFrameProgrammatically = true
                win.setFrame(NSRect(x: x, y: y, width: sz.width, height: sz.height), display: true, animate: true)
                isUpdatingFrameProgrammatically = false
            }
        }
    }

    private func resolvedOrigin(for kind: DesktopWidgetKind, config: DesktopWidgetConfig, size: CGSize) -> CGPoint {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        if let x = config.originX, let y = config.originY {
            let clampedX = min(max(screen.minX + 6, CGFloat(x)), screen.maxX - size.width - 6)
            let clampedY = min(max(screen.minY + 6, CGFloat(y)), screen.maxY - size.height - 6)
            return CGPoint(x: clampedX, y: clampedY)
        }

        // Default neat right-edge stack offsets per widget kind
        let index = DesktopWidgetKind.allCases.firstIndex(of: kind) ?? 0
        let x = screen.maxX - size.width - 18
        let y = max(screen.minY + 20, screen.maxY - size.height - 18 - CGFloat(index) * 198)
        return CGPoint(x: x, y: y)
    }

    func windowDidMove(_ notification: Notification) {
        guard !isUpdatingFrameProgrammatically,
              let win = notification.object as? NSWindow,
              let kind = windowToKind[ObjectIdentifier(win)],
              let vm = viewModel else {
            return
        }
        vm.updateWidgetOrigin(kind, x: win.frame.origin.x, y: win.frame.origin.y)
    }
}

// MARK: - Interactive Widget Gallery UI (for Dashboard & Popover)

struct WidgetGalleryCard: View, Equatable {
    let vm: AppViewModel
    var compact: Bool = false
    private let snapshotConfigs: [DesktopWidgetKind: DesktopWidgetConfig]
    private let snapshotFloating: Bool
    private let snapshotClickThrough: Bool

    init(vm: AppViewModel, compact: Bool = false) {
        self.vm = vm
        self.compact = compact
        self.snapshotConfigs = vm.widgetConfigs
        self.snapshotFloating = vm.widgetsFloatingHUD
        self.snapshotClickThrough = vm.widgetsClickThrough
    }

    static func == (lhs: WidgetGalleryCard, rhs: WidgetGalleryCard) -> Bool {
        lhs.compact == rhs.compact &&
        lhs.snapshotConfigs == rhs.snapshotConfigs &&
        lhs.snapshotFloating == rhs.snapshotFloating &&
        lhs.snapshotClickThrough == rhs.snapshotClickThrough
    }

    var body: some View {
        GlassCard(padding: compact ? 11 : 16) {
            VStack(alignment: .leading, spacing: compact ? 8 : 12) {
                // Header + Global Mode Controls
                HStack(spacing: 8) {
                    Label(L10n.widgetsTitle, systemImage: "square.grid.2x2.fill")
                        .font(.system(size: compact ? 11 : 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Spacer()

                    // Desktop vs Floating HUD Toggle
                    Button {
                        vm.toggleWidgetsFloatingHUD()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: vm.widgetsFloatingHUD ? "macwindow.on.rectangle" : "desktopcomputer")
                            Text(vm.widgetsFloatingHUD ? L10n.widgetFloating : L10n.widgetDesktop)
                        }
                        .font(.system(size: compact ? 9.5 : 10.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(vm.widgetsFloatingHUD ? PulseTheme.purple.opacity(0.28) : PulseTheme.cyan.opacity(0.2))
                        )
                        .foregroundStyle(vm.widgetsFloatingHUD ? PulseTheme.purple : PulseTheme.cyan)
                    }
                    .buttonStyle(.plain)
                    .help("Alternar entre pegados al fondo de pantalla (Escritorio) o flotando encima de todo (HUD)")

                    // Click-through lock Toggle
                    Button {
                        vm.toggleWidgetsClickThrough()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: vm.widgetsClickThrough ? "lock.fill" : "hand.draw.fill")
                            Text(vm.widgetsClickThrough ? L10n.widgetClickThrough : L10n.widgetMovable)
                        }
                        .font(.system(size: compact ? 9.5 : 10.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(vm.widgetsClickThrough ? PulseTheme.amber.opacity(0.24) : Color.white.opacity(0.08))
                        )
                        .foregroundStyle(vm.widgetsClickThrough ? PulseTheme.amber : .white.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                    .help("Cuando está en Clic-a-través, los clics pasan a través de los widgets y no estorban")

                    if !compact {
                        Button {
                            vm.arrangeWidgetsOnDesktop()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "sparkles.rectangle.stack")
                                Text(L10n.widgetAlign)
                            }
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                            .foregroundStyle(.white.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                        .help("Alinear widgets activos ordenadamente a la derecha del escritorio")
                    }
                }

                // 4 Widget Selector Cards
                if compact {
                    VStack(spacing: 6) {
                        ForEach(DesktopWidgetKind.allCases) { kind in
                            widgetRowItem(kind: kind, compact: true)
                        }
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                        ForEach(DesktopWidgetKind.allCases) { kind in
                            widgetTileItem(kind: kind)
                        }
                    }
                }
            }
        }
    }

    private func widgetRowItem(kind: DesktopWidgetKind, compact: Bool) -> some View {
        let cfg = vm.widgetConfig(for: kind)
        return HStack(spacing: 8) {
            Button {
                vm.setWidgetEnabled(kind, enabled: !cfg.enabled)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: cfg.enabled ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(cfg.enabled ? kind.accentColor : .white.opacity(0.35))
                    Image(systemName: kind.iconName)
                        .font(.system(size: 10.5))
                        .foregroundStyle(kind.accentColor)
                    Text(kind.title)
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(cfg.enabled ? .white : .white.opacity(0.65))
                }
            }
            .buttonStyle(.plain)

            Spacer()

            // Per-widget Pin toggle in Popover gallery
            Button {
                if !cfg.enabled {
                    vm.setWidgetEnabled(kind, enabled: true)
                }
                vm.toggleWidgetPinned(kind)
            } label: {
                Image(systemName: cfg.pinned ? "pin.fill" : "pin")
                    .font(.system(size: 9.5, weight: .bold))
                    .frame(width: 20, height: 18)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(cfg.pinned && cfg.enabled ? kind.accentColor.opacity(0.32) : Color.white.opacity(0.06))
                    )
                    .foregroundStyle(cfg.pinned && cfg.enabled ? kind.accentColor : .white.opacity(0.48))
            }
            .buttonStyle(.plain)
            .help("Fijar este widget encima de todas las ventanas (Pin)")

            // Size Pills S / M / L
            HStack(spacing: 3) {
                ForEach(DesktopWidgetSize.allCases) { sz in
                    let selected = (cfg.size == sz)
                    Button {
                        if !cfg.enabled {
                            vm.setWidgetEnabled(kind, enabled: true)
                        }
                        vm.setWidgetSize(kind, size: sz)
                    } label: {
                        Text(sz.rawValue)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .frame(width: 20, height: 18)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(selected && cfg.enabled ? kind.accentColor.opacity(0.32) : Color.white.opacity(0.06))
                            )
                            .foregroundStyle(selected && cfg.enabled ? kind.accentColor : .white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(cfg.enabled ? kind.accentColor.opacity(0.09) : Color.white.opacity(0.03))
        )
    }

    private func widgetTileItem(kind: DesktopWidgetKind) -> some View {
        let cfg = vm.widgetConfig(for: kind)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(kind.accentColor.opacity(0.18))
                        .frame(width: 28, height: 28)
                    Image(systemName: kind.iconName)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(kind.accentColor)
                }
                Spacer()
                Button {
                    if !cfg.enabled {
                        vm.setWidgetEnabled(kind, enabled: true)
                    }
                    vm.toggleWidgetPinned(kind)
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: cfg.pinned ? "pin.fill" : "pin")
                        if cfg.pinned {
                            Text("PIN")
                        }
                    }
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(cfg.pinned ? kind.accentColor.opacity(0.28) : Color.white.opacity(0.08))
                    )
                    .foregroundStyle(cfg.pinned ? kind.accentColor : .white.opacity(0.6))
                }
                .buttonStyle(.plain)
                .help(cfg.pinned ? "Quitar sobreposicionamiento (Pin)" : "Fijar siempre visible encima de las ventanas (Pin)")

                Button {
                    vm.setWidgetEnabled(kind, enabled: !cfg.enabled)
                } label: {
                    Text(cfg.enabled ? "ACTIVO" : "AÑADIR")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(cfg.enabled ? kind.accentColor : Color.white.opacity(0.09))
                        )
                        .foregroundStyle(cfg.enabled ? .black : .white.opacity(0.8))
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(kind.subtitle)
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }

            // Size Selector S / M / L
            HStack(spacing: 4) {
                ForEach(DesktopWidgetSize.allCases) { sz in
                    let selected = (cfg.size == sz)
                    Button {
                        if !cfg.enabled {
                            vm.setWidgetEnabled(kind, enabled: true)
                        }
                        vm.setWidgetSize(kind, size: sz)
                    } label: {
                        Text("\(sz.rawValue) • \(sz.label)")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(selected ? kind.accentColor.opacity(0.28) : Color.white.opacity(0.06))
                            )
                            .foregroundStyle(selected ? kind.accentColor : .white.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(cfg.enabled ? kind.accentColor.opacity(0.08) : Color.white.opacity(0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(cfg.enabled ? kind.accentColor.opacity(0.45) : Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }
}

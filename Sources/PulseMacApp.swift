import SwiftUI
import AppKit

// MARK: - Dedicated Per-Surface Telemetry Feed (0% CPU when surface is hidden, zero teardown crashes)

@MainActor
final class TelemetryFeed: ObservableObject {
    @Published var snapshot: SystemSnapshot = SystemSnapshot()
}

// MARK: - Dashboard Tabs

enum DashboardTab: String, CaseIterable, Identifiable {
    case overview
    case cpu
    case gpu
    case memory
    case network
    case disks

    var id: Self { self }

    @MainActor
    var title: String {
        switch self {
        case .overview: return L10n.tabOverview
        case .cpu: return L10n.tabCPU
        case .gpu: return L10n.tabGPU
        case .memory: return L10n.tabMemory
        case .network: return L10n.tabNetwork
        case .disks: return L10n.tabDisks
        }
    }

    var icon: String {
        switch self {
        case .overview: return "rectangle.3.group.fill"
        case .cpu: return "cpu.fill"
        case .gpu: return "sparkles.tv.fill"
        case .memory: return "memorychip.fill"
        case .network: return "antenna.radiowaves.left.and.right"
        case .disks: return "internaldrive.fill"
        }
    }
}

// MARK: - Shared ViewModel

@MainActor
final class AppViewModel: ObservableObject {
    let dashboardFeed = TelemetryFeed()
    let popoverFeed = TelemetryFeed()
    let widgetFeed = TelemetryFeed()

    @Published var selectedTab: DashboardTab = .overview
    @Published var hoveredCoreID: Int? = nil
    @Published var hoveredGPUInspector: Bool = false
    @Published var hoveredRendererInspector: Bool = false
    @Published var hoveredTilerInspector: Bool = false
    @Published var hoveredPowerInspector: Bool = false
    @Published var hoveredMemorySegment: String? = nil
    @Published var hoveredNetSide: String? = nil // "down" | "up"
    @Published var hoveredVolumePath: String? = nil
    @Published var expandedDiskTopologyPath: String? = nil
    @Published var diskTopologyCache: [String: DiskTopologyInfo] = [:]
    @Published var formattingVolume: DiskVolumeMetric? = nil
    @Published var diskOperationRunning: Bool = false
    @Published var diskOperationOutput: String? = nil
    @Published var fmtModePartitionDisk: Bool = false
    @Published var fmtVolumeName: String = ""
    @Published var fmtSelectedFS: DiskFormatFilesystem = .exfat
    @Published var fmtSelectedScheme: DiskPartitionScheme = .gpt
    @Published var fmtPartitionCount: Int = 2
    @Published var fmtP1Name: String = "Datos"
    @Published var fmtP1FS: DiskFormatFilesystem = .exfat
    @Published var fmtP1Percent: Int = 50
    @Published var fmtP2Name: String = "MacBackup"
    @Published var fmtP2FS: DiskFormatFilesystem = .apfs
    @Published var fmtConfirmationText: String = ""
    @Published var speedTest: SpeedTestState = SpeedTestState()
    @Published var cpuFilterText: String = ""
    @Published var memFilterText: String = ""
    @Published var menuBarStyle: MenuBarDisplayStyle = .full
    @Published var refreshInterval: Double = 1.0
    @Published var alwaysOnTop: Bool = false
    @Published var popoverSortByCPU: Bool = true
    @Published var dashboardSortByCPU: Bool = true
    @Published var groupProcessesByOrigin: Bool = true
    @Published var detectBrowserTabs: Bool = false
    @Published var browserTabsByGroup: [String: [BrowserDomainGroup]] = [:]
    @Published var hoveredProcessGroupKey: String? = nil
    @Published var searchText: String = ""
    @Published var statusFeedback: String? = nil

    // Widgets & Pro Visual Theme State
    @Published var widgetConfigs: [DesktopWidgetKind: DesktopWidgetConfig] = [:]
    @Published var widgetsFloatingHUD: Bool = false
    @Published var widgetsClickThrough: Bool = false
    @Published var widgetsOpacity: Double = 0.88
    @Published var showPopoverWidgets: Bool = false
    @Published var visualSettings: ProVisualSettings = ProVisualSettings()
    @Published var appLanguage: AppLanguage = .auto
    @Published var showStudioPanel: Bool = false

    fileprivate weak var delegate: AppDelegate?
    private let sampler = TelemetrySampler()
    private let tabScanner = BrowserTabScanner()
    private let speedTestEngine = SpeedTestEngine()
    private var tabScanTick = 0
    private let defaultsKey = "com.pulsemac.widgets.v1"
    private let themeDefaultsKey = "com.ipulse.visualSettings.v1"
    private let tabsDefaultsKey = "com.ipulse.detectBrowserTabs.v1"
    private let langDefaultsKey = "com.ipulse.language.v1"

    init() {
        loadLanguage()
        loadVisualSettings()
        loadWidgetPreferences()
        detectBrowserTabs = UserDefaults.standard.bool(forKey: tabsDefaultsKey)
        speedTestEngine.onUpdate = { [weak self] st in
            Task { @MainActor [weak self] in
                self?.speedTest = st
            }
        }
    }

    func toggleSpeedTest() {
        if speedTest.isRunning {
            speedTestEngine.cancel()
        } else {
            speedTestEngine.start()
        }
    }

    var activeWidgetCount: Int {
        widgetConfigs.values.filter { $0.enabled }.count
    }

    func start(delegate: AppDelegate) {
        self.delegate = delegate
        sampler.onSnapshot = { [weak self] snap in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.delegate?.handleNewSnapshot(snap)
            }
        }
        sampler.start(interval: refreshInterval)
    }

    func setLanguage(_ lang: AppLanguage) {
        appLanguage = lang
        L10n.selected = lang
        UserDefaults.standard.set(lang.rawValue, forKey: langDefaultsKey)
        delegate?.pushSnapshotToVisibleSurfaces()
    }

    private func loadLanguage() {
        if let raw = UserDefaults.standard.string(forKey: langDefaultsKey),
           let parsed = AppLanguage(rawValue: raw) {
            appLanguage = parsed
            L10n.selected = parsed
        }
    }

    func toggleBrowserTabDetection() {
        detectBrowserTabs.toggle()
        UserDefaults.standard.set(detectBrowserTabs, forKey: tabsDefaultsKey)
        if detectBrowserTabs {
            refreshBrowserTabsNow()
        } else {
            browserTabsByGroup = [:]
        }
    }

    func refreshBrowserTabsIfNeeded() {
        guard detectBrowserTabs else { return }
        tabScanTick += 1
        if tabScanTick == 1 || tabScanTick % 4 == 0 {
            refreshBrowserTabsNow()
        }
    }

    func refreshBrowserTabsNow() {
        tabScanner.scanAsync { [weak self] map in
            Task { @MainActor [weak self] in
                self?.browserTabsByGroup = map
            }
        }
    }

    func setInterval(_ interval: Double) {
        refreshInterval = interval
        sampler.updateInterval(interval)
    }

    func setMenuBarStyle(_ style: MenuBarDisplayStyle) {
        menuBarStyle = style
        if let del = delegate {
            del.refreshStatusBarImage(with: del.currentSnapshot)
        }
    }

    func openDashboard() {
        DispatchQueue.main.async { [weak self] in
            self?.delegate?.showDashboardWindow()
        }
    }

    func toggleDiskTopology(for vol: DiskVolumeMetric) {
        if expandedDiskTopologyPath == vol.mountPath {
            expandedDiskTopologyPath = nil
            return
        }
        expandedDiskTopologyPath = vol.mountPath
        DiskManagerService.inspectTopologyAsync(mountPath: vol.mountPath) { [weak self] info in
            Task { @MainActor [weak self] in
                if let info {
                    self?.diskTopologyCache[vol.mountPath] = info
                }
            }
        }
    }

    func openFormatAssistant(for vol: DiskVolumeMetric) {
        diskOperationOutput = nil
        fmtVolumeName = vol.name
        fmtConfirmationText = ""
        fmtModePartitionDisk = false
        formattingVolume = vol
        DiskManagerService.inspectTopologyAsync(mountPath: vol.mountPath) { [weak self] info in
            Task { @MainActor [weak self] in
                if let info {
                    self?.diskTopologyCache[vol.mountPath] = info
                }
            }
        }
    }

    func toggleAlwaysOnTop() {
        alwaysOnTop.toggle()
        delegate?.setDashboardFloating(alwaysOnTop)
    }

    func terminateProcess(_ proc: ProcessMetric) {
        let res = kill(proc.pid, SIGTERM)
        if res == 0 {
            statusFeedback = "Señal enviada a \(proc.name) (\(proc.pid))"
        } else {
            statusFeedback = "No se pudo cerrar \(proc.name)"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.statusFeedback = nil
        }
    }

    // MARK: - Widget Actions & Persistence

    func widgetConfig(for kind: DesktopWidgetKind) -> DesktopWidgetConfig {
        widgetConfigs[kind] ?? DesktopWidgetConfig(enabled: false, size: kind.defaultSize, originX: nil, originY: nil)
    }

    func setWidgetEnabled(_ kind: DesktopWidgetKind, enabled: Bool) {
        var cfg = widgetConfig(for: kind)
        cfg.enabled = enabled
        widgetConfigs[kind] = cfg
        saveWidgetPreferences()
        delegate?.syncWidgets()
    }

    func setWidgetSize(_ kind: DesktopWidgetKind, size: DesktopWidgetSize) {
        var cfg = widgetConfig(for: kind)
        cfg.size = size
        widgetConfigs[kind] = cfg
        saveWidgetPreferences()
        delegate?.syncWidgets()
    }

    func toggleWidgetPinned(_ kind: DesktopWidgetKind) {
        var cfg = widgetConfig(for: kind)
        cfg.pinned.toggle()
        // If user unpins a specific widget while global HUD mode was on, turn global override off so individual pin states rule
        if !cfg.pinned && widgetsFloatingHUD {
            widgetsFloatingHUD = false
            UserDefaults.standard.set(false, forKey: "\(defaultsKey).floating")
        }
        widgetConfigs[kind] = cfg
        saveWidgetPreferences()
        delegate?.syncWidgets()
    }

    func updateWidgetOrigin(_ kind: DesktopWidgetKind, x: CGFloat, y: CGFloat) {
        var cfg = widgetConfig(for: kind)
        cfg.originX = Double(x)
        cfg.originY = Double(y)
        widgetConfigs[kind] = cfg
        saveWidgetPreferences()
    }

    func toggleWidgetsFloatingHUD() {
        widgetsFloatingHUD.toggle()
        UserDefaults.standard.set(widgetsFloatingHUD, forKey: "\(defaultsKey).floating")
        // Sync per-widget pinned flag with global toggle so the Pin icon on every widget reflects its live overlay state
        for kind in DesktopWidgetKind.allCases {
            var cfg = widgetConfig(for: kind)
            cfg.pinned = widgetsFloatingHUD
            widgetConfigs[kind] = cfg
        }
        saveWidgetPreferences()
        delegate?.syncWidgets()
    }

    func toggleWidgetsClickThrough() {
        widgetsClickThrough.toggle()
        UserDefaults.standard.set(widgetsClickThrough, forKey: "\(defaultsKey).clickThrough")
        delegate?.syncWidgets()
    }

    func arrangeWidgetsOnDesktop() {
        delegate?.arrangeWidgets()
    }

    // MARK: - Pro Visual Theme Actions

    func selectThemePreset(_ preset: ThemePresetID) {
        if preset != .custom {
            visualSettings.customPalette = ThemePalette.preset(preset)
        }
        visualSettings.preset = preset
        applyAndSaveVisualSettings()
    }

    func updateCustomColor(_ mutate: (inout ThemePalette) -> Void) {
        if visualSettings.preset != .custom {
            visualSettings.customPalette = visualSettings.activePalette
            visualSettings.preset = .custom
        }
        mutate(&visualSettings.customPalette)
        applyAndSaveVisualSettings()
    }

    func updateVisualSettings(_ mutate: (inout ProVisualSettings) -> Void) {
        mutate(&visualSettings)
        applyAndSaveVisualSettings()
    }

    func setGlassOpacity(_ val: Double) {
        widgetsOpacity = val
        visualSettings.cardGlassOpacity = val
        UserDefaults.standard.set(val, forKey: "\(defaultsKey).opacity")
        applyAndSaveVisualSettings()
    }

    func resetVisualSettings() {
        visualSettings = ProVisualSettings()
        widgetsOpacity = 0.88
        UserDefaults.standard.set(0.88, forKey: "\(defaultsKey).opacity")
        applyAndSaveVisualSettings()
    }

    private func loadVisualSettings() {
        if let data = UserDefaults.standard.data(forKey: themeDefaultsKey),
           let decoded = try? JSONDecoder().decode(ProVisualSettings.self, from: data) {
            visualSettings = decoded
            widgetsOpacity = decoded.cardGlassOpacity
            PulseTheme.settings = decoded
        }
    }

    private func applyAndSaveVisualSettings() {
        PulseTheme.settings = visualSettings
        MenuBarRenderer.invalidateCache()
        if let data = try? JSONEncoder().encode(visualSettings) {
            UserDefaults.standard.set(data, forKey: themeDefaultsKey)
        }
        if let del = delegate {
            del.applyThemeToWindows()
            del.refreshStatusBarImage(with: del.currentSnapshot)
            // Trigger redraw on active feeds so Canvas charts & bars immediately reflect new palette/style
            del.pushSnapshotToVisibleSurfaces()
        }
    }

    private func loadWidgetPreferences() {
        let ud = UserDefaults.standard
        widgetsFloatingHUD = ud.bool(forKey: "\(defaultsKey).floating")
        widgetsClickThrough = ud.bool(forKey: "\(defaultsKey).clickThrough")
        if ud.object(forKey: "\(defaultsKey).opacity") != nil {
            widgetsOpacity = ud.double(forKey: "\(defaultsKey).opacity")
        }

        if let data = ud.data(forKey: "\(defaultsKey).configs"),
           let rawMap = try? JSONDecoder().decode([String: DesktopWidgetConfig].self, from: data) {
            var parsed: [DesktopWidgetKind: DesktopWidgetConfig] = [:]
            for kind in DesktopWidgetKind.allCases {
                parsed[kind] = rawMap[kind.rawValue] ?? DesktopWidgetConfig(enabled: false, size: kind.defaultSize, originX: nil, originY: nil)
            }
            widgetConfigs = parsed
        } else {
            // Default first-run setup: enable All-in-One Medium widget on Desktop
            var initial: [DesktopWidgetKind: DesktopWidgetConfig] = [:]
            for kind in DesktopWidgetKind.allCases {
                initial[kind] = DesktopWidgetConfig(
                    enabled: kind == .allInOne,
                    size: kind.defaultSize,
                    originX: nil,
                    originY: nil
                )
            }
            widgetConfigs = initial
            saveWidgetPreferences()
        }
    }

    private func saveWidgetPreferences() {
        var rawMap: [String: DesktopWidgetConfig] = [:]
        for (k, v) in widgetConfigs {
            rawMap[k.rawValue] = v
        }
        if let data = try? JSONEncoder().encode(rawMap) {
            UserDefaults.standard.set(data, forKey: "\(defaultsKey).configs")
        }
    }
}

// MARK: - AppDelegate (Menu Bar + Popover + Dashboard + Desktop Widgets)

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let viewModel = AppViewModel()
    let widgetManager = WidgetWindowManager()
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var dashboardWindow: NSWindow?
    private(set) var currentSnapshot = SystemSnapshot()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        setupMainMenu()
        setupStatusItem()
        setupPopover()
        viewModel.start(delegate: self)
        widgetManager.attach(viewModel: viewModel)

        showDashboardWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showDashboardWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        let openDashItem = NSMenuItem(title: "Abrir Dashboard", action: #selector(openDashboardFromMenu), keyEquivalent: "1")
        openDashItem.target = self
        appMenu.addItem(openDashItem)
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "Salir de iPulse", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appMenuItem.submenu = appMenu

        // Window / Edit Menu (enables Cmd+W, Cmd+M, Copy/Paste in search field)
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edición")
        editMenu.addItem(NSMenuItem(title: "Cortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Pegar", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "Seleccionar todo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editMenuItem.submenu = editMenu

        let winMenuItem = NSMenuItem()
        mainMenu.addItem(winMenuItem)
        let winMenu = NSMenu(title: "Ventana")
        winMenu.addItem(NSMenuItem(title: "Cerrar ventana", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        winMenu.addItem(NSMenuItem(title: "Minimizar", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        winMenuItem.submenu = winMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func openDashboardFromMenu() {
        showDashboardWindow()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = MenuBarRenderer.renderStatusImage(snapshot: currentSnapshot, style: viewModel.menuBarStyle)
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    private func setupPopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.appearance = NSAppearance(named: .darkAqua)
        let size = NSSize(width: 416, height: 610)
        popover.contentSize = size
        let hosting = NSHostingController(rootView: PopoverView(vm: viewModel, feed: viewModel.popoverFeed))
        hosting.sizingOptions = []
        hosting.preferredContentSize = size
        hosting.view.frame = NSRect(origin: .zero, size: size)
        popover.contentViewController = hosting
    }

    func handleNewSnapshot(_ snap: SystemSnapshot) {
        currentSnapshot = snap
        refreshStatusBarImage(with: snap)

        // Only push updates to surfaces that are actually visible on screen!
        if popover.isShown {
            viewModel.popoverFeed.snapshot = snap
        }
        if let win = dashboardWindow, win.isVisible, !win.isMiniaturized {
            viewModel.dashboardFeed.snapshot = snap
            viewModel.refreshBrowserTabsIfNeeded()
        }
        if widgetManager.hasVisibleWidgets {
            viewModel.widgetFeed.snapshot = snap
        }
    }

    func syncWidgets() {
        viewModel.widgetFeed.snapshot = currentSnapshot
        widgetManager.syncAllWidgets()
    }

    func applyThemeToWindows() {
        dashboardWindow?.backgroundColor = viewModel.visualSettings.activePalette.canvasBg.nsColor
    }

    func pushSnapshotToVisibleSurfaces() {
        if popover.isShown {
            viewModel.popoverFeed.snapshot = currentSnapshot
        }
        if let win = dashboardWindow, win.isVisible, !win.isMiniaturized {
            viewModel.dashboardFeed.snapshot = currentSnapshot
        }
        if widgetManager.hasVisibleWidgets {
            viewModel.widgetFeed.snapshot = currentSnapshot
        }
    }

    func arrangeWidgets() {
        widgetManager.resetPositionsToDesktopGrid()
    }

    func refreshStatusBarImage(with snap: SystemSnapshot) {
        guard let button = statusItem?.button else { return }
        let img = MenuBarRenderer.renderStatusImage(snapshot: snap, style: viewModel.menuBarStyle)
        if button.image !== img {
            button.image = img
        }
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            viewModel.popoverFeed.snapshot = currentSnapshot
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func showDashboardWindow() {
        if popover.isShown {
            popover.performClose(nil)
        }
        viewModel.dashboardFeed.snapshot = currentSnapshot

        if let win = dashboardWindow {
            if win.isMiniaturized {
                win.deminiaturize(nil)
            }
            if win.frame.width < 860 || win.frame.height < 620 {
                win.setContentSize(NSSize(width: 1100, height: 780))
                win.center()
            }
            NSApp.activate(ignoringOtherApps: true)
            win.makeKeyAndOrderFront(nil)
            win.orderFrontRegardless()
            return
        }

        let initialSize = NSSize(width: 1100, height: 780)
        let hosting = NSHostingController(rootView: DashboardView(vm: viewModel, feed: viewModel.dashboardFeed))
        hosting.sizingOptions = []
        hosting.view.autoresizingMask = [.width, .height]

        let win = NSWindow(
            contentRect: NSRect(origin: .zero, size: initialSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "iPulse — Monitor de Rendimiento & Widgets en Tiempo Real"
        win.titlebarAppearsTransparent = true
        win.backgroundColor = viewModel.visualSettings.activePalette.canvasBg.nsColor
        win.appearance = NSAppearance(named: .darkAqua)
        win.collectionBehavior = [.moveToActiveSpace]
        win.delegate = self
        win.contentViewController = hosting
        win.setFrameAutosaveName("iPulseDashboardWindow")
        win.minSize = NSSize(width: 860, height: 620)
        win.maxSize = NSSize(width: 10000, height: 10000)
        win.contentMinSize = NSSize(width: 860, height: 620)
        win.contentMaxSize = NSSize(width: 10000, height: 10000)
        if win.frame.width < 860 || win.frame.height < 620 {
            win.setContentSize(initialSize)
            win.center()
        }
        win.isReleasedWhenClosed = false
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        dashboardWindow = win
    }

    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        if sender === dashboardWindow {
            return NSSize(width: max(860, frameSize.width), height: max(620, frameSize.height))
        }
        return frameSize
    }

    func setDashboardFloating(_ floating: Bool) {
        dashboardWindow?.level = floating ? .floating : .normal
    }
}

// MARK: - Main Entry Point

@main
struct PulseMacEntry {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}

import SwiftUI
import AppKit

// MARK: - Serializable RGBA Color

struct RGBAColor: Codable, Equatable, Sendable {
    var r: Double
    var g: Double
    var b: Double
    var a: Double = 1.0

    var color: Color {
        Color(red: r, green: g, blue: b, opacity: a)
    }

    var nsColor: NSColor {
        NSColor(calibratedRed: r, green: g, blue: b, alpha: a)
    }

    init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    init(nsColor: NSColor) {
        let conv = nsColor.usingColorSpace(.sRGB) ?? nsColor
        self.r = Double(conv.redComponent)
        self.g = Double(conv.greenComponent)
        self.b = Double(conv.blueComponent)
        self.a = Double(conv.alphaComponent)
    }

    init(color: Color) {
        self.init(nsColor: NSColor(color))
    }
}

// MARK: - Pro Theme Presets & Chart Styles

enum ThemePresetID: String, CaseIterable, Identifiable, Codable {
    case cyberpunk = "cyberpunk"
    case graphite = "graphite"
    case matrix = "matrix"
    case synthwave = "synthwave"
    case nord = "nord"
    case crimson = "crimson"
    case custom = "custom"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cyberpunk: return "Cyberpunk Neon"
        case .graphite:  return "Apple Graphite"
        case .matrix:    return "Matrix Phosphor"
        case .synthwave: return "Sunset Synth"
        case .nord:      return "Arctic Nord"
        case .crimson:   return "ROG Crimson"
        case .custom:    return "Personalizado"
        }
    }

    var icon: String {
        switch self {
        case .cyberpunk: return "bolt.horizontal.fill"
        case .graphite:  return "apple.logo"
        case .matrix:    return "terminal.fill"
        case .synthwave: return "sun.horizon.fill"
        case .nord:      return "snowflake"
        case .crimson:   return "flame.fill"
        case .custom:    return "paintpalette.fill"
        }
    }
}

enum ChartRenderStyle: String, CaseIterable, Identifiable, Codable {
    case smooth = "Curva Suave"
    case sharp  = "Línea Técnica"
    case bars   = "Barras Digitales"

    var id: String { rawValue }
}

struct MenuBarComponentsConfig: Codable, Equatable {
    var showMiniBars: Bool = true
    var showCPU: Bool = true
    var showGPU: Bool = true
    var showRAM: Bool = true
    var showPower: Bool = true
    var showNetwork: Bool = true
}

struct ThemePalette: Codable, Equatable {
    var canvasBg: RGBAColor
    var cardBg: RGBAColor
    var primary: RGBAColor      // CPU, Download, P-Cores
    var primaryAlt: RGBAColor   // CPU gradient end
    var secondary: RGBAColor    // GPU, Compressed
    var secondaryAlt: RGBAColor // GPU gradient end / Disk Write
    var positive: RGBAColor     // Healthy RAM, E-Cores, Disk Read
    var warning: RGBAColor      // Moderate load, Watts, Wired, Upload
    var critical: RGBAColor     // High load / Critical pressure

    static func preset(_ id: ThemePresetID) -> ThemePalette {
        switch id {
        case .cyberpunk, .custom:
            return ThemePalette(
                canvasBg:     RGBAColor(0.05, 0.06, 0.09),
                cardBg:       RGBAColor(0.09, 0.10, 0.15),
                primary:      RGBAColor(0.05, 0.88, 0.99),
                primaryAlt:   RGBAColor(0.23, 0.51, 0.98),
                secondary:    RGBAColor(0.68, 0.34, 0.98),
                secondaryAlt: RGBAColor(0.95, 0.27, 0.62),
                positive:     RGBAColor(0.16, 0.85, 0.58),
                warning:      RGBAColor(0.98, 0.68, 0.16),
                critical:     RGBAColor(0.98, 0.30, 0.36)
            )
        case .graphite:
            return ThemePalette(
                canvasBg:     RGBAColor(0.07, 0.07, 0.08),
                cardBg:       RGBAColor(0.13, 0.13, 0.15),
                primary:      RGBAColor(0.39, 0.82, 1.00),
                primaryAlt:   RGBAColor(0.04, 0.52, 1.00),
                secondary:    RGBAColor(0.58, 0.56, 0.96),
                secondaryAlt: RGBAColor(0.75, 0.35, 0.95),
                positive:     RGBAColor(0.19, 0.82, 0.35),
                warning:      RGBAColor(1.00, 0.80, 0.04),
                critical:     RGBAColor(1.00, 0.27, 0.23)
            )
        case .matrix:
            return ThemePalette(
                canvasBg:     RGBAColor(0.02, 0.05, 0.03),
                cardBg:       RGBAColor(0.05, 0.10, 0.07),
                primary:      RGBAColor(0.00, 1.00, 0.53),
                primaryAlt:   RGBAColor(0.06, 0.72, 0.45),
                secondary:    RGBAColor(0.45, 0.95, 0.25),
                secondaryAlt: RGBAColor(0.00, 0.85, 0.75),
                positive:     RGBAColor(0.20, 0.95, 0.55),
                warning:      RGBAColor(0.92, 0.85, 0.20),
                critical:     RGBAColor(0.98, 0.32, 0.28)
            )
        case .synthwave:
            return ThemePalette(
                canvasBg:     RGBAColor(0.08, 0.04, 0.12),
                cardBg:       RGBAColor(0.14, 0.08, 0.20),
                primary:      RGBAColor(1.00, 0.42, 0.21),
                primaryAlt:   RGBAColor(1.00, 0.18, 0.58),
                secondary:    RGBAColor(0.72, 0.29, 0.96),
                secondaryAlt: RGBAColor(0.00, 0.90, 0.96),
                positive:     RGBAColor(0.05, 0.92, 0.75),
                warning:      RGBAColor(1.00, 0.82, 0.28),
                critical:     RGBAColor(1.00, 0.20, 0.40)
            )
        case .nord:
            return ThemePalette(
                canvasBg:     RGBAColor(0.11, 0.13, 0.17),
                cardBg:       RGBAColor(0.16, 0.19, 0.25),
                primary:      RGBAColor(0.53, 0.75, 0.82),
                primaryAlt:   RGBAColor(0.37, 0.51, 0.67),
                secondary:    RGBAColor(0.71, 0.56, 0.68),
                secondaryAlt: RGBAColor(0.51, 0.63, 0.76),
                positive:     RGBAColor(0.64, 0.75, 0.55),
                warning:      RGBAColor(0.92, 0.80, 0.55),
                critical:     RGBAColor(0.75, 0.38, 0.42)
            )
        case .crimson:
            return ThemePalette(
                canvasBg:     RGBAColor(0.04, 0.04, 0.05),
                cardBg:       RGBAColor(0.10, 0.08, 0.10),
                primary:      RGBAColor(1.00, 0.18, 0.33),
                primaryAlt:   RGBAColor(0.98, 0.45, 0.12),
                secondary:    RGBAColor(0.95, 0.55, 0.18),
                secondaryAlt: RGBAColor(0.85, 0.20, 0.45),
                positive:     RGBAColor(0.92, 0.93, 0.95),
                warning:      RGBAColor(1.00, 0.62, 0.15),
                critical:     RGBAColor(1.00, 0.12, 0.22)
            )
        }
    }
}

struct ProVisualSettings: Codable, Equatable {
    var preset: ThemePresetID = .cyberpunk
    var customPalette: ThemePalette = ThemePalette.preset(.cyberpunk)
    var chartStyle: ChartRenderStyle = .smooth
    var showChartGrid: Bool = true
    var neonGlow: Bool = true
    var cardGlassOpacity: Double = 0.88
    var processTotalSystemScale: Bool = false // false = 100% per core (Activity Monitor), true = 100% total Mac
    var menuBarConfig: MenuBarComponentsConfig = MenuBarComponentsConfig()

    var activePalette: ThemePalette {
        preset == .custom ? customPalette : ThemePalette.preset(preset)
    }
}


// MARK: - Studio Customizer Panel (Equatable -> 0% CPU overhead on telemetry ticks)

struct StudioCustomizerCard: View, Equatable {
    let vm: AppViewModel
    private let settingsSnapshot: ProVisualSettings
    private let widgetsOpacitySnapshot: Double
    private let languageSnapshot: AppLanguage

    init(vm: AppViewModel) {
        self.vm = vm
        self.settingsSnapshot = vm.visualSettings
        self.widgetsOpacitySnapshot = vm.widgetsOpacity
        self.languageSnapshot = vm.appLanguage
    }

    static func == (lhs: StudioCustomizerCard, rhs: StudioCustomizerCard) -> Bool {
        lhs.settingsSnapshot == rhs.settingsSnapshot &&
        abs(lhs.widgetsOpacitySnapshot - rhs.widgetsOpacitySnapshot) < 0.005 &&
        lhs.languageSnapshot == rhs.languageSnapshot
    }

    var body: some View {
        let s = settingsSnapshot
        let pal = s.activePalette

        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                // Header
                HStack {
                    Label("Estudio Visual Pro — Paletas, Gráficas & Barra de Menú", systemImage: "paintpalette.fill")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        vm.resetVisualSettings()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.counterclockwise")
                            Text("Restaurar")
                        }
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                        .foregroundStyle(.white.opacity(0.75))
                    }
                    .buttonStyle(.plain)

                    Button {
                        vm.showStudioPanel = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }

                // 0. Language Selector Row (5 Languages + Auto)
                HStack(spacing: 8) {
                    Label(L10n.lblLanguage.uppercased(), systemImage: "globe")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))

                    HStack(spacing: 4) {
                        ForEach(AppLanguage.allCases) { lang in
                            let active = (languageSnapshot == lang)
                            Button {
                                vm.setLanguage(lang)
                            } label: {
                                Text(lang == .auto ? lang.shortCode : "\(lang.shortCode) • \(lang.displayName)")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(active ? PulseTheme.cyan.opacity(0.28) : Color.white.opacity(0.06)))
                                    .foregroundStyle(active ? PulseTheme.cyan : .white.opacity(0.65))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Spacer()
                }

                // 1. Preset Swatch Strip
                VStack(alignment: .leading, spacing: 7) {
                    Text("PALETAS DE COLOR")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))

                    HStack(spacing: 8) {
                        ForEach(ThemePresetID.allCases) { preset in
                            let isSelected = (s.preset == preset)
                            let pColors = preset == .custom ? s.customPalette : ThemePalette.preset(preset)
                            Button {
                                vm.selectThemePreset(preset)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 5) {
                                        Image(systemName: preset.icon)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(pColors.primary.color)
                                        Text(preset.displayName)
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                    }
                                    HStack(spacing: 4) {
                                        Circle().fill(pColors.primary.color).frame(width: 10, height: 10)
                                        Circle().fill(pColors.secondary.color).frame(width: 10, height: 10)
                                        Circle().fill(pColors.positive.color).frame(width: 10, height: 10)
                                        Circle().fill(pColors.warning.color).frame(width: 10, height: 10)
                                        Spacer(minLength: 0)
                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 11))
                                                .foregroundStyle(pColors.primary.color)
                                        }
                                    }
                                }
                                .padding(9)
                                .frame(maxWidth: .infinity)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(pColors.cardBg.color.opacity(0.95))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(
                                                    isSelected ? pColors.primary.color : Color.white.opacity(0.08),
                                                    lineWidth: isSelected ? 1.5 : 1
                                                )
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // 2. Custom Color Pickers Row
                HStack(spacing: 14) {
                    Text("COLORES A MEDIDA:")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))

                    customColorWell("CPU / Red", current: pal.primary) { c in
                        vm.updateCustomColor { $0.primary = c }
                    }
                    customColorWell("Gradiente", current: pal.primaryAlt) { c in
                        vm.updateCustomColor { $0.primaryAlt = c }
                    }
                    customColorWell("GPU / Comp", current: pal.secondary) { c in
                        vm.updateCustomColor { $0.secondary = c }
                    }
                    customColorWell("Salud / RAM", current: pal.positive) { c in
                        vm.updateCustomColor { $0.positive = c }
                    }
                    customColorWell("Vatios / Subida", current: pal.warning) { c in
                        vm.updateCustomColor { $0.warning = c }
                    }
                    customColorWell("Alerta Crítica", current: pal.critical) { c in
                        vm.updateCustomColor { $0.critical = c }
                    }
                    customColorWell("Fondo App", current: pal.canvasBg) { c in
                        vm.updateCustomColor {
                            $0.canvasBg = c
                            $0.cardBg = RGBAColor(min(1, c.r + 0.05), min(1, c.g + 0.05), min(1, c.b + 0.07))
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.035)))

                // 3. Chart Styles, Opacity & Menu Bar Modules
                HStack(spacing: 16) {
                    // Chart Style
                    VStack(alignment: .leading, spacing: 5) {
                        Text("ESTILO DE GRÁFICAS")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.5))
                        HStack(spacing: 4) {
                            ForEach(ChartRenderStyle.allCases) { st in
                                let active = (s.chartStyle == st)
                                Button {
                                    vm.updateVisualSettings { $0.chartStyle = st }
                                } label: {
                                    Text(st.rawValue)
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(active ? PulseTheme.cyan.opacity(0.28) : Color.white.opacity(0.06)))
                                        .foregroundStyle(active ? PulseTheme.cyan : .white.opacity(0.65))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Visual Effects & Process Scale
                    VStack(alignment: .leading, spacing: 5) {
                        Text("EFECTOS & ESCALA")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.5))
                        HStack(spacing: 5) {
                            miniToggleChip("Grid", on: s.showChartGrid) {
                                vm.updateVisualSettings { $0.showChartGrid.toggle() }
                            }
                            miniToggleChip("Glow Neón", on: s.neonGlow) {
                                vm.updateVisualSettings { $0.neonGlow.toggle() }
                            }
                            miniToggleChip(s.processTotalSystemScale ? "CPU: % Mac Total" : "CPU: % 1-Núcleo", on: s.processTotalSystemScale) {
                                vm.updateVisualSettings { $0.processTotalSystemScale.toggle() }
                            }
                        }
                    }

                    // Glass Opacity Slider
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("OPACIDAD CRISTAL / WIDGETS")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.5))
                            Spacer()
                            Text(String(format: "%.0f%%", widgetsOpacitySnapshot * 100))
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(PulseTheme.cyan)
                        }
                        Slider(
                            value: Binding(
                                get: { widgetsOpacitySnapshot },
                                set: { vm.setGlassOpacity($0) }
                            ),
                            in: 0.40...1.0
                        )
                        .tint(PulseTheme.cyan)
                        .frame(width: 150)
                    }

                    Spacer()

                    // Menu Bar Modules
                    VStack(alignment: .leading, spacing: 5) {
                        Text("MÓDULOS EN BARRA DE MENÚ (MODO COMPLETO)")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.5))
                        HStack(spacing: 4) {
                            miniToggleChip("Barras", on: s.menuBarConfig.showMiniBars) {
                                vm.updateVisualSettings { $0.menuBarConfig.showMiniBars.toggle() }
                            }
                            miniToggleChip("CPU", on: s.menuBarConfig.showCPU) {
                                vm.updateVisualSettings { $0.menuBarConfig.showCPU.toggle() }
                            }
                            miniToggleChip("GPU", on: s.menuBarConfig.showGPU) {
                                vm.updateVisualSettings { $0.menuBarConfig.showGPU.toggle() }
                            }
                            miniToggleChip("RAM", on: s.menuBarConfig.showRAM) {
                                vm.updateVisualSettings { $0.menuBarConfig.showRAM.toggle() }
                            }
                            miniToggleChip("Vatios", on: s.menuBarConfig.showPower) {
                                vm.updateVisualSettings { $0.menuBarConfig.showPower.toggle() }
                            }
                            miniToggleChip("Red", on: s.menuBarConfig.showNetwork) {
                                vm.updateVisualSettings { $0.menuBarConfig.showNetwork.toggle() }
                            }
                        }
                    }
                }
            }
        }
    }

    private func customColorWell(_ label: String, current: RGBAColor, onChange: @escaping (RGBAColor) -> Void) -> some View {
        HStack(spacing: 5) {
            ColorPicker(
                "",
                selection: Binding(
                    get: { current.color },
                    set: { onChange(RGBAColor(color: $0)) }
                ),
                supportsOpacity: false
            )
            .labelsHidden()
            Text(label)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.78))
        }
    }

    private func miniToggleChip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(on ? PulseTheme.emerald.opacity(0.24) : Color.white.opacity(0.06))
                )
                .foregroundStyle(on ? PulseTheme.emerald : .white.opacity(0.45))
        }
        .buttonStyle(.plain)
    }
}

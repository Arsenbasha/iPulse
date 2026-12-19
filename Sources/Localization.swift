import Foundation

// MARK: - Supported Languages (Auto + 5 Core Languages)

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case auto = "auto"
    case es = "es"
    case en = "en"
    case fr = "fr"
    case zh = "zh"
    case ru = "ru"

    var id: String { rawValue }

    var shortCode: String {
        switch self {
        case .auto: return "AUTO"
        case .es: return "ES"
        case .en: return "EN"
        case .fr: return "FR"
        case .zh: return "中文"
        case .ru: return "RU"
        }
    }

    var displayName: String {
        switch self {
        case .auto: return "Auto (Sistema)"
        case .es: return "Español"
        case .en: return "English"
        case .fr: return "Français"
        case .zh: return "中文 (简体)"
        case .ru: return "Русский"
        }
    }

    static func systemResolved() -> AppLanguage {
        for lang in Locale.preferredLanguages {
            let low = lang.lowercased()
            if low.hasPrefix("es") { return .es }
            if low.hasPrefix("fr") { return .fr }
            if low.hasPrefix("zh") { return .zh }
            if low.hasPrefix("ru") { return .ru }
            if low.hasPrefix("en") { return .en }
        }
        return .en
    }
}

// MARK: - Zero-Overhead Compile-Time Verified Localization

@MainActor
enum L10n {
    static var selected: AppLanguage = .auto

    static var active: AppLanguage {
        selected == .auto ? AppLanguage.systemResolved() : selected
    }

    static func tr(es: String, en: String, fr: String, zh: String, ru: String) -> String {
        switch active {
        case .es, .auto: return es
        case .en: return en
        case .fr: return fr
        case .zh: return zh
        case .ru: return ru
        }
    }

    // MARK: - Tabs & Header
    static var tabOverview: String { tr(es: "Vista General", en: "Overview", fr: "Vue générale", zh: "概览", ru: "Обзор") }
    static var tabCPU: String { tr(es: "CPU & Núcleos", en: "CPU & Cores", fr: "CPU & Cœurs", zh: "CPU 与核心", ru: "CPU и ядра") }
    static var tabGPU: String { tr(es: "GPU & Energía", en: "GPU & Power", fr: "GPU & Énergie", zh: "GPU 与能耗", ru: "GPU и питание") }
    static var tabMemory: String { tr(es: "Memoria & Swap", en: "Memory & Swap", fr: "Mémoire & Swap", zh: "内存与交换", ru: "Память и Swap") }
    static var tabNetwork: String { tr(es: "Red", en: "Network", fr: "Réseau", zh: "网络", ru: "Сеть") }
    static var tabDisks: String { tr(es: "Discos", en: "Disks", fr: "Disques", zh: "磁盘", ru: "Диски") }

    static var btnThemes: String { tr(es: "Temas", en: "Themes", fr: "Thèmes", zh: "主题", ru: "Темы") }
    static var btnPin: String { tr(es: "Fijar", en: "Pin", fr: "Épingler", zh: "置顶", ru: "Закрепить") }
    static var btnPinned: String { tr(es: "Fijo", en: "Pinned", fr: "Épinglé", zh: "已置顶", ru: "Закреплено") }
    static var lblUptime: String { tr(es: "Activo", en: "Uptime", fr: "Actif", zh: "运行时间", ru: "Аптайм") }
    static var lblLoad: String { tr(es: "Carga", en: "Load", fr: "Charge", zh: "负载", ru: "Нагрузка") }
    static var openTabHint: String { tr(es: "Abrir pestaña →", en: "Open tab →", fr: "Ouvrir l'onglet →", zh: "打开详情 →", ru: "Открыть →") }
    static var lblLanguage: String { tr(es: "Idioma", en: "Language", fr: "Langue", zh: "语言", ru: "Язык") }

    // MARK: - Overview Cards
    static var cpuTitle: String { tr(es: "Procesador & Núcleos en Tiempo Real", en: "Processor & Cores Live", fr: "Processeur & Cœurs en direct", zh: "处理器与核心实时状态", ru: "Процессор и ядра") }
    static var gpuTitle: String { tr(es: "GPU & Energía del Sistema", en: "GPU & System Power", fr: "GPU & Énergie système", zh: "GPU 与系统功耗", ru: "GPU и питание") }
    static var memTitle: String { tr(es: "Memoria Unificada & Swap", en: "Unified Memory & Swap", fr: "Mémoire unifiée & Swap", zh: "统一内存与交换空间", ru: "Объединенная память и Swap") }
    static var netTitle: String { tr(es: "Tráfico de Red en Tiempo Real", en: "Live Network Traffic", fr: "Trafic réseau en direct", zh: "实时网络流量", ru: "Сетевой трафик") }
    static var diskTitle: String { tr(es: "Almacenamiento & Disco I/O", en: "Storage & Disk I/O", fr: "Stockage & Disque E/S", zh: "存储与磁盘 I/O", ru: "Диски и ввод-вывод") }
    static var procTitle: String { tr(es: "Monitor de Procesos en Tiempo Real", en: "Live Process Monitor", fr: "Moniteur de processus", zh: "实时进程监控", ru: "Монитор процессов") }

    // MARK: - CPU / Memory / Net / Disk Labels
    static var lblUser: String { tr(es: "Usuario", en: "User", fr: "Utilisateur", zh: "用户", ru: "Польз.") }
    static var lblSystem: String { tr(es: "Sistema", en: "System", fr: "Système", zh: "系统", ru: "Сист.") }
    static var lblIdle: String { tr(es: "Libre", en: "Idle", fr: "Inactif", zh: "空闲", ru: "Своб.") }
    static var lblUsed: String { tr(es: "USADA", en: "USED", fr: "UTILISÉE", zh: "已用", ru: "ЗАНЯТО") }
    static var lblAvailable: String { tr(es: "Disponible", en: "Available", fr: "Disponible", zh: "可用", ru: "Доступно") }
    static var lblPressure: String { tr(es: "Presión", en: "Pressure", fr: "Pression", zh: "内存压力", ru: "Давление") }
    static var lblPressureOpt: String { tr(es: "Óptima", en: "Optimal", fr: "Optimale", zh: "正常", ru: "Норма") }
    static var lblPressureMod: String { tr(es: "Moderada", en: "Moderate", fr: "Modérée", zh: "中等", ru: "Средне") }
    static var lblPressureCrit: String { tr(es: "Crítica", en: "Critical", fr: "Critique", zh: "严重", ru: "Критич.") }

    static var memApps: String { tr(es: "Memoria de Apps", en: "App Memory", fr: "Mémoire des apps", zh: "应用内存", ru: "Память приложений") }
    static var memWired: String { tr(es: "Memoria Wired (Kernel)", en: "Wired Memory (Kernel)", fr: "Mémoire résidente (Wired)", zh: "联动内存 (内核)", ru: "Зарезервировано (Wired)") }
    static var memCompressed: String { tr(es: "Comprimida", en: "Compressed", fr: "Compressée", zh: "已压缩", ru: "Сжато") }
    static var memCached: String { tr(es: "Caché Purgable (Reclamable)", en: "Purgeable Cache", fr: "Cache purgeable", zh: "可清除缓存", ru: "Очищаемый кэш") }
    static var memPureFree: String { tr(es: "RAM Libre (Sin asignar)", en: "Free RAM (Unallocated)", fr: "RAM libre (non allouée)", zh: "空闲内存 (未分配)", ru: "Свободная ОЗУ") }
    static var memSwapSSD: String { tr(es: "Swap en SSD", en: "SSD Swap", fr: "Swap sur SSD", zh: "SSD 交换空间", ru: "Swap на SSD") }

    static var netDownNow: String { tr(es: "BAJADA ACTUAL", en: "DOWNLOAD", fr: "TÉLÉCHARGEMENT", zh: "当前下载", ru: "ЗАГРУЗКА") }
    static var netUpNow: String { tr(es: "SUBIDA ACTUAL", en: "UPLOAD", fr: "ENVOI", zh: "当前上传", ru: "ОТДАЧА") }
    static var netPeak: String { tr(es: "Pico", en: "Peak", fr: "Pic", zh: "峰值", ru: "Пик") }
    static var netSession: String { tr(es: "Sesión", en: "Session", fr: "Session", zh: "会话", ru: "Сессия") }
    static var speedTestTitle: String { tr(es: "Test de Velocidad de Internet", en: "Internet Speed Test", fr: "Test de débit Internet", zh: "网络测速", ru: "Тест скорости интернета") }
    static var speedStart: String { tr(es: "Iniciar Test", en: "Start Test", fr: "Lancer le test", zh: "开始测速", ru: "Начать тест") }
    static var speedStop: String { tr(es: "Detener", en: "Stop", fr: "Arrêter", zh: "停止", ru: "Стоп") }
    static var speedRepeat: String { tr(es: "Repetir Test", en: "Run Again", fr: "Relancer", zh: "重新测速", ru: "Повторить") }

    static var diskRead: String { tr(es: "Lectura", en: "Read", fr: "Lecture", zh: "读取", ru: "Чтение") }
    static var diskWrite: String { tr(es: "Escritura", en: "Write", fr: "Écriture", zh: "写入", ru: "Запись") }
    static var diskInternal: String { tr(es: "Interno", en: "Internal", fr: "Interne", zh: "内置", ru: "Внутр.") }
    static var diskExternal: String { tr(es: "Externo", en: "External", fr: "Externe", zh: "外置", ru: "Внешн.") }
    static var diskOpenFinder: String { tr(es: "Abrir en Finder", en: "Open in Finder", fr: "Ouvrir dans le Finder", zh: "在访达中打开", ru: "Открыть в Finder") }
    static var diskEject: String { tr(es: "Expulsar", en: "Eject", fr: "Éjecter", zh: "推出", ru: "Извлечь") }
    static var diskPartitions: String { tr(es: "Particiones", en: "Partitions", fr: "Partitions", zh: "分区", ru: "Разделы") }
    static var diskFormat: String { tr(es: "Formatear", en: "Format", fr: "Formater", zh: "格式化", ru: "Форматировать") }

    static var procFilter: String { tr(es: "Filtrar proceso...", en: "Filter process...", fr: "Filtrer...", zh: "筛选进程...", ru: "Поиск процесса...") }
    static var procGrouped: String { tr(es: "Agrupado", en: "Grouped", fr: "Groupé", zh: "分组", ru: "Группы") }
    static var procIndividual: String { tr(es: "Individual", en: "Individual", fr: "Individuel", zh: "单独", ru: "Отдельно") }
    static var procTabsOn: String { tr(es: "🌐 Pestañas: ON", en: "🌐 Tabs: ON", fr: "🌐 Onglets : ON", zh: "🌐 标签页: 开", ru: "🌐 Вкладки: ВКЛ") }
    static var procTabsOff: String { tr(es: "🌐 Ver Pestañas", en: "🌐 Show Tabs", fr: "🌐 Voir onglets", zh: "🌐 显示标签页", ru: "🌐 Вкладки") }

    // MARK: - Thermal & Popover / Widgets
    static var thermalNominal: String { tr(es: "Nominal", en: "Nominal", fr: "Nominal", zh: "正常", ru: "Норма") }
    static var thermalFair: String { tr(es: "Templado", en: "Fair", fr: "Tiède", zh: "微热", ru: "Тепло") }
    static var thermalSerious: String { tr(es: "Caliente", en: "Serious", fr: "Chaud", zh: "较热", ru: "Горячо") }
    static var thermalCritical: String { tr(es: "Crítico", en: "Critical", fr: "Critique", zh: "过热", ru: "Критично") }

    static var widgetsTitle: String { tr(es: "Widgets de Escritorio en Vivo", en: "Live Desktop Widgets", fr: "Widgets de bureau en direct", zh: "实时桌面小组件", ru: "Виджеты рабочего стола") }
    static var widgetDesktop: String { tr(es: "Escritorio", en: "Desktop", fr: "Bureau", zh: "桌面", ru: "Рабочий стол") }
    static var widgetFloating: String { tr(es: "Flotante (HUD)", en: "Floating (HUD)", fr: "Flottant (HUD)", zh: "悬浮 (HUD)", ru: "Поверх окон") }
    static var widgetClickThrough: String { tr(es: "Clic-a-través", en: "Click-through", fr: "Clic traversant", zh: "点击穿透", ru: "Сквозной клик") }
    static var widgetMovable: String { tr(es: "Movibles", en: "Movable", fr: "Déplaçables", zh: "可拖动", ru: "Перемещаемые") }
    static var widgetAlign: String { tr(es: "Alinear", en: "Align", fr: "Aligner", zh: "对齐", ru: "Выровнять") }
    static var btnQuit: String { tr(es: "Salir", en: "Quit", fr: "Quitter", zh: "退出", ru: "Выход") }

    // MARK: - Battery & Desktop AC Power
    static var powerACDirect: String { tr(es: "Alimentación CA Directa", en: "Direct AC Power", fr: "Alimentation secteur (CA)", zh: "交流电直连供电", ru: "Питание от сети (AC)") }
    static var powerNoBattery: String { tr(es: "Mac de escritorio (sin batería)", en: "Desktop Mac (no battery)", fr: "Mac de bureau (sans batterie)", zh: "台式 Mac (无电池)", ru: "Настольный Mac (без АКБ)") }
    static var batTitle: String { tr(es: "Batería", en: "Battery", fr: "Batterie", zh: "电池", ru: "Батарея") }
    static var batHealth: String { tr(es: "Salud", en: "Health", fr: "Santé", zh: "健康度", ru: "Здоровье") }
    static var batCycles: String { tr(es: "ciclos", en: "cycles", fr: "cycles", zh: "次循环", ru: "циклов") }
    static var batCharging: String { tr(es: "Cargando", en: "Charging", fr: "En charge", zh: "充电中", ru: "Зарядка") }
    static var batOnBattery: String { tr(es: "En batería", en: "On battery", fr: "Sur batterie", zh: "使用电池", ru: "От батареи") }
}

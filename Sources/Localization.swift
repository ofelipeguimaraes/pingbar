import Foundation

/// Interface language chosen in Settings.
enum AppLanguage: String, CaseIterable {
    case system
    case english = "en"
    case portuguese = "pt-BR"

    /// The language actually used, resolving `.system` from the user's preferred languages.
    static func resolved(
        setting: AppLanguage = current,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> AppLanguage {
        switch setting {
        case .english, .portuguese:
            return setting
        case .system:
            let first = preferredLanguages.first?.lowercased() ?? "en"
            return first.hasPrefix("pt") ? .portuguese : .english
        }
    }

    static var current: AppLanguage {
        let raw = UserDefaults.standard.string(forKey: UserDefaultsKey.appLanguage) ?? ""
        return AppLanguage(rawValue: raw) ?? .system
    }
}

/// All user-facing strings, in English and Brazilian Portuguese.
/// UI code never hard-codes text: it asks `L10n.text(.someKey)`.
enum L10n {
    enum Key: String, CaseIterable {
        // Menu
        case menuSettings
        // Settings window and tabs
        case settingsTitle, tabStatus, tabAppearance, tabNetwork, tabDNS, tabAbout
        // Status tab
        case statusTrend, statusStats, statusLoss, statusLossCollecting, statusInterfaces
        case statusNoInterfaces, statusCurrentDNS, statusUnavailable, statusMore, statusQuit
        case statusModePassive, statusModeActive
        // Appearance tab
        case appearanceIconStyle, appearanceIconDial, appearanceIconClassic
        case appearanceDialColors, appearanceColorMono, appearanceColorProgress, appearanceColorFull
        case appearanceLanguage, appearanceLanguageSystem, appearanceHint
        // Network tab (upstream preferences form)
        case netPingSection, netInterval, netHost, netHighPing, netCustomDNS
        case netLossSection, netLossMode, netProbeInterval, netBurstSize, netWindowSize
        case netWarnThreshold, netBadThreshold, netInterfacesSection, netShowInterfaces
        case netDNSSection, netRevertDNS, netRestoreDNS, netSystemSection, netLaunchAtLogin
        case netApply, netSaved, netModePassive, netModeActive, netExample, netCustomDNSPlaceholder
        case netInvalidHostTitle, netInvalidHostMessage, netInvalidDNSTitle, netInvalidDNSMessage
        case netInvalidThresholdTitle, netInvalidThresholdMessage
        // DNS tab
        case dnsIntro, dnsCurrent, dnsSystemDefault, dnsFailed
        // About tab
        case aboutText
        // Hover label
        case hoverChecking, hoverFast, hoverGood, hoverSlow, hoverVerySlow
        case hoverNoLoss, hoverLosing, hoverMeasuringLoss, hoverOffline, hoverCaptive
    }

    static func text(_ key: Key, language: AppLanguage = AppLanguage.resolved()) -> String {
        let table = language == .portuguese ? portuguese : english
        return table[key] ?? english[key] ?? key.rawValue
    }

    static func format(_ key: Key, _ args: CVarArg..., language: AppLanguage = AppLanguage.resolved()) -> String {
        String(format: text(key, language: language), arguments: args)
    }

    /// Formats a percentage with the language's decimal separator (5.4 / 5,4).
    static func percent(_ value: Double, language: AppLanguage = AppLanguage.resolved()) -> String {
        let s = String(format: "%.1f", value)
        return language == .portuguese ? s.replacingOccurrences(of: ".", with: ",") : s
    }

    static let english: [Key: String] = [
        .menuSettings: "Settings…",
        .settingsTitle: "PingBar Settings",
        .tabStatus: "Status",
        .tabAppearance: "Appearance",
        .tabNetwork: "Network",
        .tabDNS: "DNS",
        .tabAbout: "About",
        .statusTrend: "Trend",
        .statusStats: "avg %d ms · median %d ms · min %d ms · max %d ms",
        .statusLoss: "Packet loss %@%% · %@ · %d/%d samples",
        .statusLossCollecting: "Packet loss: measuring · %@ · %d/%d samples",
        .statusInterfaces: "Network interfaces",
        .statusNoInterfaces: "No active interfaces",
        .statusCurrentDNS: "DNS servers",
        .statusUnavailable: "Unavailable",
        .statusMore: "+%d more",
        .statusQuit: "Quit PingBar",
        .statusModePassive: "passive",
        .statusModeActive: "active",
        .appearanceIconStyle: "Menu bar icon:",
        .appearanceIconDial: "Dial",
        .appearanceIconClassic: "Classic (original PingBar)",
        .appearanceDialColors: "Dial colors:",
        .appearanceColorMono: "None (like macOS)",
        .appearanceColorProgress: "Colored progress",
        .appearanceColorFull: "Full color",
        .appearanceLanguage: "Language:",
        .appearanceLanguageSystem: "System",
        .appearanceHint: "The needle shows latency: right is fast, left is slow. A warning triangle appears when packets are being lost. Hover over the icon to read it in words.",
        .netPingSection: "Ping",
        .netInterval: "Ping interval (seconds):",
        .netHost: "Target host (URL):",
        .netHighPing: "High ping threshold (ms):",
        .netCustomDNS: "Custom DNS (optional):",
        .netLossSection: "Packet loss",
        .netLossMode: "Loss measurement mode:",
        .netProbeInterval: "Active probe interval (s):",
        .netBurstSize: "Active burst size:",
        .netWindowSize: "Loss window size:",
        .netWarnThreshold: "Warning threshold (%):",
        .netBadThreshold: "Bad threshold (%):",
        .netInterfacesSection: "Network interfaces",
        .netShowInterfaces: "Show network interfaces in the Status tab",
        .netDNSSection: "DNS management",
        .netRevertDNS: "Revert DNS to System Default when network is unreachable",
        .netRestoreDNS: "Restore my custom DNS after passing captive portal",
        .netSystemSection: "System",
        .netLaunchAtLogin: "Launch PingBar at login",
        .netApply: "Apply",
        .netExample: "e.g. %@",
        .netCustomDNSPlaceholder: "e.g. 1.1.1.1 or 1.1.1.1 My Server",
        .netSaved: "Saved",
        .netModePassive: "Passive",
        .netModeActive: "Active",
        .netInvalidHostTitle: "Invalid target host",
        .netInvalidHostMessage: "Please enter a valid URL such as https://www.google.com",
        .netInvalidDNSTitle: "Invalid DNS server",
        .netInvalidDNSMessage: "Please enter a valid IP address for the custom DNS server. Examples:\n• 1.1.1.1\n• 8.8.8.8 Google\n• 192.168.1.1 Home Router",
        .netInvalidThresholdTitle: "Invalid packet loss thresholds",
        .netInvalidThresholdMessage: "The bad packet loss threshold must be higher than the warning threshold.",
        .dnsIntro: "Choose the DNS servers for the current network. macOS asks for your administrator password.",
        .dnsCurrent: "In use: %@",
        .dnsSystemDefault: "System default",
        .dnsFailed: "Failed to change DNS settings",
        .aboutText: "PingBar by Frank Denis, MIT license.\nThis is Felipe Guimarães's fork, with a minimal menu, a dial icon and Brazilian Portuguese.",
        .hoverChecking: "Checking connection…",
        .hoverFast: "Fast connection",
        .hoverGood: "Good connection",
        .hoverSlow: "Slow connection",
        .hoverVerySlow: "Very slow connection",
        .hoverNoLoss: "no packet loss",
        .hoverLosing: "losing %@%% of packets",
        .hoverMeasuringLoss: "measuring packet loss",
        .hoverOffline: "Offline · no response for %d s",
        .hoverCaptive: "Wi-Fi login page detected · sign in to browse",
    ]

    static let portuguese: [Key: String] = [
        .menuSettings: "Configurações…",
        .settingsTitle: "Configurações do PingBar",
        .tabStatus: "Status",
        .tabAppearance: "Aparência",
        .tabNetwork: "Rede",
        .tabDNS: "DNS",
        .tabAbout: "Sobre",
        .statusTrend: "Tendência",
        .statusStats: "média %d ms · mediana %d ms · mín %d ms · máx %d ms",
        .statusLoss: "Perda de pacotes %@%% · %@ · %d/%d amostras",
        .statusLossCollecting: "Perda de pacotes: medindo · %@ · %d/%d amostras",
        .statusInterfaces: "Interfaces de rede",
        .statusNoInterfaces: "Nenhuma interface ativa",
        .statusCurrentDNS: "Servidores DNS",
        .statusUnavailable: "Indisponível",
        .statusMore: "+%d outros",
        .statusQuit: "Sair do PingBar",
        .statusModePassive: "passivo",
        .statusModeActive: "ativo",
        .appearanceIconStyle: "Ícone na barra de menus:",
        .appearanceIconDial: "Mostrador",
        .appearanceIconClassic: "Clássico (PingBar original)",
        .appearanceDialColors: "Cores do mostrador:",
        .appearanceColorMono: "Sem cor (como o macOS)",
        .appearanceColorProgress: "Avanço colorido",
        .appearanceColorFull: "Totalmente colorido",
        .appearanceLanguage: "Idioma:",
        .appearanceLanguageSystem: "Sistema",
        .appearanceHint: "O ponteiro mostra a latência: à direita é rápido, à esquerda é lento. Um triângulo de alerta aparece quando há perda de pacotes. Passe o mouse sobre o ícone para ler em palavras.",
        .netPingSection: "Ping",
        .netInterval: "Intervalo do ping (segundos):",
        .netHost: "Endereço de destino (URL):",
        .netHighPing: "Limite de ping alto (ms):",
        .netCustomDNS: "DNS personalizado (opcional):",
        .netLossSection: "Perda de pacotes",
        .netLossMode: "Modo de medição:",
        .netProbeInterval: "Intervalo das sondas (s):",
        .netBurstSize: "Tamanho da rajada:",
        .netWindowSize: "Janela de amostras:",
        .netWarnThreshold: "Limite de alerta (%):",
        .netBadThreshold: "Limite crítico (%):",
        .netInterfacesSection: "Interfaces de rede",
        .netShowInterfaces: "Mostrar as interfaces de rede na aba Status",
        .netDNSSection: "Gerenciamento de DNS",
        .netRevertDNS: "Voltar ao DNS padrão do sistema quando a rede cair",
        .netRestoreDNS: "Restaurar meu DNS depois do portal de login do Wi-Fi",
        .netSystemSection: "Sistema",
        .netLaunchAtLogin: "Abrir o PingBar ao iniciar a sessão",
        .netApply: "Aplicar",
        .netExample: "ex.: %@",
        .netCustomDNSPlaceholder: "ex.: 1.1.1.1 ou 1.1.1.1 Meu Servidor",
        .netSaved: "Salvo",
        .netModePassive: "Passivo",
        .netModeActive: "Ativo",
        .netInvalidHostTitle: "Endereço de destino inválido",
        .netInvalidHostMessage: "Informe uma URL válida, como https://www.google.com",
        .netInvalidDNSTitle: "Servidor DNS inválido",
        .netInvalidDNSMessage: "Informe um endereço IP válido para o DNS personalizado. Exemplos:\n• 1.1.1.1\n• 8.8.8.8 Google\n• 192.168.1.1 Roteador de casa",
        .netInvalidThresholdTitle: "Limites de perda de pacotes inválidos",
        .netInvalidThresholdMessage: "O limite crítico precisa ser maior que o limite de alerta.",
        .dnsIntro: "Escolha os servidores DNS da rede atual. O macOS pede a senha de administrador.",
        .dnsCurrent: "Em uso: %@",
        .dnsSystemDefault: "Padrão do sistema",
        .dnsFailed: "Não foi possível alterar o DNS",
        .aboutText: "PingBar, de Frank Denis, licença MIT.\nEste é o fork do Felipe Guimarães, com menu enxuto, ícone de mostrador e português do Brasil.",
        .hoverChecking: "Verificando a conexão…",
        .hoverFast: "Conexão rápida",
        .hoverGood: "Conexão boa",
        .hoverSlow: "Conexão lenta",
        .hoverVerySlow: "Conexão muito lenta",
        .hoverNoLoss: "sem perda de pacotes",
        .hoverLosing: "perdendo %@%% dos pacotes",
        .hoverMeasuringLoss: "medindo a perda de pacotes",
        .hoverOffline: "Sem internet · sem resposta há %d s",
        .hoverCaptive: "Página de login do Wi-Fi detectada · entre para navegar",
    ]
}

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
        case statusLossShort, settingsTitle, tabStatus, tabAppearance, tabNetwork, tabDNS
        case tabAbout, statusLatency, statusNoData, statusAverage, statusMedian
        case statusMin, statusMax, statusLoss, statusNetwork, statusNoInterfaces
        case statusDNS, statusUnavailable, statusMore, statusQuit, statusTesting
        case appearanceIconSection, appearanceStyle, appearanceIconDial, appearanceIconClassic, appearanceColors
        case appearanceColorMono, appearanceColorProgress, appearanceColorFull, appearancePreview, appearanceHint
        case appearanceGeneralSection, appearanceLanguage, appearanceLanguageSystem, appearanceLaunchAtLogin, appearanceShowInterfaces
        case netTabPing, netTabLoss, netTestSection, netInterval, netHost
        case netHostHint, netHighPing, netHighPingHint, netMeasureSection, netLossMode
        case netModePassive, netModeActive, netModeHint, netProbeInterval, netBurstSize
        case netWindowSize, netLimitsSection, netWarnThreshold, netBadThreshold, netInvalidHost
        case netInvalidThreshold, netAutoSave, unitSeconds, unitMs, unitPercent
        case dnsInUseSection, dnsChooseSection, dnsChooseHint, dnsUse, dnsSystemDefault
        case dnsAutoSection, dnsRevert, dnsRestore, dnsCustomSection, dnsCustomAddress
        case dnsCustomPlaceholder, dnsInvalid, dnsFailed, aboutText, hoverChecking
        case hoverFast, hoverGood, hoverSlow, hoverVerySlow, hoverNoLoss
        case hoverLosing, hoverOffline, hoverOfflineDetail, hoverCaptive, hoverCaptiveDetail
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
        .settingsTitle: "PingBar Settings",
        .tabStatus: "Status",
        .tabAppearance: "Appearance",
        .tabNetwork: "Network",
        .tabDNS: "DNS",
        .tabAbout: "About",
        .statusLatency: "Latency",
        .statusNoData: "No measurements yet",
        .statusAverage: "Average",
        .statusMedian: "Median",
        .statusMin: "Lowest",
        .statusMax: "Highest",
        .statusLoss: "Packet loss",
        .statusLossShort: "Loss",
        .statusNetwork: "Network",
        .statusNoInterfaces: "No active interfaces",
        .statusDNS: "DNS servers",
        .statusUnavailable: "Unavailable",
        .statusMore: "+%d more",
        .statusQuit: "Quit PingBar",
        .statusTesting: "Testing %@",
        .appearanceIconSection: "Menu bar icon",
        .appearanceStyle: "Style",
        .appearanceIconDial: "Dial",
        .appearanceIconClassic: "Classic (original PingBar)",
        .appearanceColors: "Colors",
        .appearanceColorMono: "System default",
        .appearanceColorProgress: "Colored progress",
        .appearanceColorFull: "Full color",
        .appearancePreview: "Preview",
        .appearanceHint: "The needle shows latency: right is fast, left is slow. A warning triangle appears when packets are lost.",
        .appearanceGeneralSection: "General",
        .appearanceLanguage: "Language",
        .appearanceLanguageSystem: "System default",
        .appearanceLaunchAtLogin: "Open at login",
        .appearanceShowInterfaces: "Show network interfaces in Status",
        .netTabPing: "Ping",
        .netTabLoss: "Packet loss",
        .netTestSection: "Connection test",
        .netInterval: "Test every",
        .netHost: "Test address",
        .netHostHint: "A web page fetched on each test.",
        .netHighPing: "Slow above",
        .netHighPingHint: "Latency shown as high in the Status tab.",
        .netMeasureSection: "Measurement",
        .netLossMode: "Method",
        .netModePassive: "Regular tests",
        .netModeActive: "Extra probes",
        .netModeHint: "Extra probes send short bursts of requests to measure loss faster.",
        .netProbeInterval: "Probe every",
        .netBurstSize: "Probes per burst",
        .netWindowSize: "Tests considered",
        .netLimitsSection: "Limits",
        .netWarnThreshold: "Warning from",
        .netBadThreshold: "Critical from",
        .netInvalidHost: "Enter a full address, like https://www.google.com",
        .netInvalidThreshold: "Must be higher than the warning.",
        .netAutoSave: "Changes are saved automatically.",
        .unitSeconds: "s",
        .unitMs: "ms",
        .unitPercent: "%",
        .dnsInUseSection: "In use now",
        .dnsChooseSection: "Choose a DNS server",
        .dnsChooseHint: "macOS asks for your administrator password.",
        .dnsUse: "Use",
        .dnsSystemDefault: "System default",
        .dnsAutoSection: "Automatic",
        .dnsRevert: "Use the system DNS when the network is down",
        .dnsRestore: "Restore my DNS after a Wi-Fi login page",
        .dnsCustomSection: "Custom server",
        .dnsCustomAddress: "Address and name",
        .dnsCustomPlaceholder: "e.g. 192.168.1.1 Home router",
        .dnsInvalid: "Enter a valid IPv4 address, optionally followed by a name.",
        .dnsFailed: "Failed to change DNS settings",
        .aboutText: "PingBar by Frank Denis, MIT license.\nThis is Felipe Guimarães's fork, with a dial icon, a simpler interface and Brazilian Portuguese.",
        .hoverChecking: "Checking connection…",
        .hoverFast: "Fast connection",
        .hoverGood: "Good connection",
        .hoverSlow: "Slow connection",
        .hoverVerySlow: "Very slow connection",
        .hoverNoLoss: "No packet loss",
        .hoverLosing: "Losing %@%% of packets",
        .hoverOffline: "Offline",
        .hoverOfflineDetail: "No response for %d s",
        .hoverCaptive: "Wi-Fi login page detected",
        .hoverCaptiveDetail: "Sign in to browse",
    ]
    static let portuguese: [Key: String] = [
        .settingsTitle: "Configurações do PingBar",
        .tabStatus: "Status",
        .tabAppearance: "Aparência",
        .tabNetwork: "Rede",
        .tabDNS: "DNS",
        .tabAbout: "Sobre",
        .statusLatency: "Latência",
        .statusNoData: "Ainda sem medições",
        .statusAverage: "Média",
        .statusMedian: "Mediana",
        .statusMin: "Mínima",
        .statusMax: "Máxima",
        .statusLoss: "Perda de pacotes",
        .statusLossShort: "Perda",
        .statusNetwork: "Rede",
        .statusNoInterfaces: "Nenhuma interface ativa",
        .statusDNS: "Servidores DNS",
        .statusUnavailable: "Indisponível",
        .statusMore: "+%d outros",
        .statusQuit: "Sair do PingBar",
        .statusTesting: "Testando %@",
        .appearanceIconSection: "Ícone na barra de menus",
        .appearanceStyle: "Estilo",
        .appearanceIconDial: "Mostrador",
        .appearanceIconClassic: "Clássico (PingBar original)",
        .appearanceColors: "Cores",
        .appearanceColorMono: "Padrão do sistema",
        .appearanceColorProgress: "Avanço colorido",
        .appearanceColorFull: "Totalmente colorido",
        .appearancePreview: "Pré-visualização",
        .appearanceHint: "O ponteiro mostra a latência: à direita é rápido, à esquerda é lento. Um triângulo de alerta aparece quando há perda de pacotes.",
        .appearanceGeneralSection: "Geral",
        .appearanceLanguage: "Idioma",
        .appearanceLanguageSystem: "Padrão do sistema",
        .appearanceLaunchAtLogin: "Abrir ao iniciar a sessão",
        .appearanceShowInterfaces: "Mostrar interfaces de rede no Status",
        .netTabPing: "Ping",
        .netTabLoss: "Perda de pacotes",
        .netTestSection: "Teste de conexão",
        .netInterval: "Testar a cada",
        .netHost: "Endereço testado",
        .netHostHint: "Página acessada a cada teste.",
        .netHighPing: "Lenta acima de",
        .netHighPingHint: "Latência considerada alta.",
        .netMeasureSection: "Medição",
        .netLossMode: "Método",
        .netModePassive: "Testes normais",
        .netModeActive: "Sondas extras",
        .netModeHint: "Sondas extras enviam rajadas curtas de testes para medir a perda mais rápido.",
        .netProbeInterval: "Sondar a cada",
        .netBurstSize: "Testes por rajada",
        .netWindowSize: "Testes considerados",
        .netLimitsSection: "Limites",
        .netWarnThreshold: "Alerta a partir de",
        .netBadThreshold: "Crítico a partir de",
        .netInvalidHost: "Informe um endereço completo, como https://www.google.com",
        .netInvalidThreshold: "Precisa ser maior que o alerta.",
        .netAutoSave: "As alterações são salvas automaticamente.",
        .unitSeconds: "s",
        .unitMs: "ms",
        .unitPercent: "%",
        .dnsInUseSection: "Em uso agora",
        .dnsChooseSection: "Escolher servidor DNS",
        .dnsChooseHint: "O macOS pede a senha de administrador.",
        .dnsUse: "Usar",
        .dnsSystemDefault: "Padrão do sistema",
        .dnsAutoSection: "Automático",
        .dnsRevert: "Usar o DNS do sistema quando a rede cair",
        .dnsRestore: "Restaurar meu DNS após a página de login do Wi-Fi",
        .dnsCustomSection: "Servidor personalizado",
        .dnsCustomAddress: "Endereço e nome",
        .dnsCustomPlaceholder: "ex.: 192.168.1.1 Roteador de casa",
        .dnsInvalid: "Informe um IPv4 válido, seguido de um nome se quiser.",
        .dnsFailed: "Não foi possível alterar o DNS",
        .aboutText: "PingBar, de Frank Denis, licença MIT.\nEste é o fork do Felipe Guimarães, com ícone de mostrador, interface simplificada e português do Brasil.",
        .hoverChecking: "Verificando a conexão…",
        .hoverFast: "Conexão rápida",
        .hoverGood: "Conexão boa",
        .hoverSlow: "Conexão lenta",
        .hoverVerySlow: "Conexão muito lenta",
        .hoverNoLoss: "Sem perda de pacotes",
        .hoverLosing: "Perdendo %@%% dos pacotes",
        .hoverOffline: "Sem internet",
        .hoverOfflineDetail: "Sem resposta há %d s",
        .hoverCaptive: "Página de login do Wi-Fi detectada",
        .hoverCaptiveDetail: "Entre para navegar",
    ]
}

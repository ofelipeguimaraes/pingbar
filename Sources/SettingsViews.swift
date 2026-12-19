import Charts
import SwiftUI

// MARK: - Building blocks (grouped sections in the style of System Settings)

private let paneWidth: CGFloat = 600

struct SettingsPane<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 18) { content }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(width: paneWidth, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SettingsSection<Content: View>: View {
    var title: String?
    var footer: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 6)
            }
            VStack(spacing: 0) { content }
                .padding(.horizontal, 14)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.045))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08))
                )
            if let footer {
                Text(footer)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct SettingsRow<Trailing: View>: View {
    var title: String
    var subtitle: String?
    var showsDivider = true
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13))
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 12)
                trailing
            }
            .padding(.vertical, 9)
            if showsDivider { Divider() }
        }
    }
}

/// A number field with its unit, right-aligned like System Settings.
struct NumberField<Value: BinaryFloatingPoint>: View {
    @Binding var value: Value
    var unit: String
    var width: CGFloat = 64

    var body: some View {
        HStack(spacing: 6) {
            TextField("", value: Binding(
                get: { Double(value) }, set: { value = Value($0) }
            ), format: .number.precision(.fractionLength(0...1)))
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .frame(width: width)
            Text(unit).foregroundStyle(.secondary).frame(minWidth: 18, alignment: .leading)
        }
    }
}

struct IntField: View {
    @Binding var value: Int
    var unit: String = ""
    var width: CGFloat = 64

    var body: some View {
        HStack(spacing: 6) {
            TextField("", value: $value, format: .number)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .frame(width: width)
            Text(unit).foregroundStyle(.secondary).frame(minWidth: 18, alignment: .leading)
        }
    }
}

struct DialImage: View {
    var input: DialIconRenderer.Input
    var colors: DialColors
    var height: CGFloat

    var body: some View {
        Image(nsImage: DialIconRenderer.render(input, colors: colors))
            .renderingMode(colors == .mono ? .template : .original)
            .resizable()
            .interpolation(.high)
            .aspectRatio(DialIconRenderer.imageSize, contentMode: .fit)
            .frame(height: height)
            .foregroundStyle(.primary)
    }
}

/// The original PingBar ring icon, for the Appearance preview.
struct ClassicImage: View {
    var input: DialIconRenderer.Input
    var height: CGFloat

    var body: some View {
        Image(nsImage: StatusIconRenderer.render(
            latencyMs: input.latencyMs,
            lossLevel: input.lossLevel,
            pingStatus: input.pingStatus,
            hasEnoughLossSamples: input.hasEnoughLossSamples
        ))
        .resizable()
        .interpolation(.high)
        .aspectRatio(1, contentMode: .fit)
        .frame(width: height * DialIconRenderer.imageSize.width / DialIconRenderer.imageSize.height,
               height: height)
    }
}

// MARK: - Status

struct StatusView: View {
    @ObservedObject var model: StatusModel
    var quit: () -> Void
    @State private var graph: Graph = .ping
    @State private var destination: String?

    private enum Graph { case ping, web, destinations }

    private var snapshot: StatusSnapshot { model.snapshot }

    var body: some View {
        SettingsPane {
            header
            latencyCard
            statTiles
            networkSection
            footer
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            DialImage(input: snapshot.icon, colors: DialColors.current, height: 40)
                .frame(width: 64)
            VStack(alignment: .leading, spacing: 3) {
                Text(snapshot.headline.title)
                    .font(.system(size: 17, weight: .semibold))
                if let detail = snapshot.headline.detail {
                    Text(detail).font(.system(size: 13)).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: snapshot.headline.dotColor).opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color(nsColor: snapshot.headline.dotColor).opacity(0.25))
        )
    }

    private var latencyCard: some View {
        SettingsSection {
            Picker("", selection: $graph) {
                Text(L10n.text(.statusLatency)).tag(Graph.ping)
                Text(L10n.text(.statusWeb)).tag(Graph.web)
                Text(L10n.text(.statusDestinations)).tag(Graph.destinations)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.top, 10)

            switch graph {
            case .ping:
                chart(snapshot.pings)
            case .web:
                if let grade = snapshot.web.grade, let value = snapshot.web.referenceMilliseconds {
                    HStack {
                        Text(L10n.text(webGradeKey(grade)))
                        Spacer()
                        Text("\(Int(value.rounded())) ms").monospacedDigit()
                    }
                    .font(.system(size: 12))
                    .padding(.top, 10)
                }
                chart(snapshot.webHistory)
            case .destinations:
                destinationDetails
            }
        }
    }

    private func webGradeKey(_ grade: WebRound.Grade) -> L10n.Key {
        switch grade {
        case .fast: return .webGradeFast
        case .normal: return .webGradeNormal
        case .slow: return .webGradeSlow
        }
    }

    private func chart(_ series: [Int?]) -> some View {
        Group {
            if series.isEmpty {
                Text(L10n.text(.statusNoData)).foregroundStyle(.secondary)
            } else {
                LatencyChart(pings: series)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 134, maxHeight: 134)
        .padding(.vertical, 12)
    }

    private var destinationDetails: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let selected = snapshot.destinations.first(where: { $0.target.id == destination }) {
                Button(L10n.text(.statusAllDestinations)) { destination = nil }
                    .buttonStyle(.link)
                HStack {
                    Text(selected.target.address)
                    Spacer()
                    if let jitter = selected.jitterMs { Text(L10n.format(.statusJitter, jitter)) }
                    if selected.sent > 0 { Text(L10n.format(.statusPackets, selected.lost, selected.sent)) }
                }
                .foregroundStyle(.secondary)
                chart(selected.history)
            } else {
                ForEach(snapshot.destinations, id: \.target.id) { item in
                    HStack {
                        Button(item.target.name) { destination = item.target.id }
                            .buttonStyle(.link)
                        if item.target.name != item.target.address {
                            Text(item.target.address).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(value(item.latestMs))
                        if item.sent > 0 { Text(L10n.format(.statusPackets, item.lost, item.sent)) }
                    }
                }
                if !snapshot.webTargets.isEmpty {
                    Divider()
                    ForEach(snapshot.webTargets) { target in
                        HStack {
                            Text(target.url.absoluteString)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Text(value(snapshot.web.readings[target.id].map { Int($0.rounded()) }))
                        }
                    }
                }
            }
        }
        .font(.system(size: 11))
        .padding(.vertical, 12)
    }

    private func value(_ milliseconds: Int?) -> String {
        milliseconds.map { "\($0) ms" } ?? L10n.text(.statusNoReply)
    }

    private var statTiles: some View {
        let stats = PingStats(snapshot.pings.compactMap { $0 })
        func ms(_ value: Int?) -> String { value.map { "\($0) ms" } ?? "—" }
        return HStack(spacing: 10) {
            StatTile(title: L10n.text(.statusAverage), value: ms(stats?.average))
            StatTile(title: L10n.text(.statusMedian), value: ms(stats?.median))
            StatTile(title: L10n.text(.statusMin), value: ms(stats?.min))
            StatTile(title: L10n.text(.statusMax), value: ms(stats?.max))
            StatTile(
                title: L10n.text(.statusLossShort),
                value: snapshot.lossSamples > 0 ? "\(L10n.percent(snapshot.lossPercent))%" : "—"
            )
        }
    }

    private var networkSection: some View {
        SettingsSection(title: L10n.text(.statusNetwork)) {
            if let interfaces = snapshot.interfaces {
                if interfaces.isEmpty {
                    SettingsRow(title: L10n.text(.statusNoInterfaces)) { EmptyView() }
                }
                ForEach(Array(interfaces.enumerated()), id: \.offset) { _, item in
                    SettingsRow(title: item.name) {
                        Text(item.address)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            }
            SettingsRow(title: L10n.text(.statusDNS), showsDivider: false) {
                Text(snapshot.dnsServers)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
    }

    private var footer: some View {
        HStack {
            if snapshot.lossSamples > 0 {
                Text(L10n.format(.statusPackets, snapshot.lostPackets, snapshot.lossSamples))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: quit) {
                Label(L10n.text(.statusQuit), systemImage: "power")
            }
            .controlSize(.regular)
        }
    }
}

struct StatTile: View {
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            Text(value).font(.system(size: 15, weight: .semibold).monospacedDigit()).lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.08))
        )
    }
}

struct LatencyChart: View {
    var pings: [Int?]

    var body: some View {
        let color = Color(nsColor: DialIconRenderer.latencyColor(pings.compactMap { $0 }.last ?? 0))
        let points = pings.enumerated().filter { $0.element != nil }
        let stats = PingStats(points.compactMap(\.element))
        let slots = max(1, pings.count - 1)
        Chart {
            ForEach(points, id: \.offset) { index, value in
                if let value {
                    LineMark(x: .value(L10n.text(.statusLatency), index), y: .value(L10n.text(.unitMs), value),
                             series: .value(L10n.text(.statusLatency), pings.prefix(index).filter { $0 == nil }.count))
                        .foregroundStyle(color)
                    PointMark(x: .value(L10n.text(.statusLatency), index), y: .value(L10n.text(.unitMs), value))
                        .symbolSize(8)
                        .foregroundStyle(color)
                }
            }
            ForEach(pings.indices.filter { pings[$0] == nil }, id: \.self) { index in
                RuleMark(x: .value(L10n.text(.statusNoReply), index))
                    .foregroundStyle(Color.orange.opacity(0.3))
            }
            if let stats {
                RuleMark(y: .value(L10n.text(.statusAverage), stats.average))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(Color.secondary.opacity(0.6))
            }
        }
        .chartXScale(domain: 0...slots)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(Color.primary.opacity(0.1))
                AxisValueLabel {
                    if let ms = value.as(Int.self) { Text("\(ms) ms").font(.system(size: 10)) }
                }
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
    }
}

// MARK: - Appearance

struct AppearanceView: View {
    @AppStorage(UserDefaultsKey.iconStyle) private var iconStyle = IconStyle.dial.rawValue
    @AppStorage(UserDefaultsKey.dialColors) private var dialColors = DialColors.mono.rawValue
    @AppStorage(UserDefaultsKey.appLanguage) private var language = AppLanguage.system.rawValue
    @AppStorage(UserDefaultsKey.launchAtLogin) private var launchAtLogin = false
    @AppStorage(UserDefaultsKey.showNetworkInterfaces) private var showInterfaces = true
    var appearanceChanged: () -> Void
    var languageChanged: () -> Void

    private var colors: DialColors { DialColors(rawValue: dialColors) ?? .mono }

    var body: some View {
        SettingsPane {
            SettingsSection(title: L10n.text(.appearanceIconSection), footer: L10n.text(.appearanceHint)) {
                SettingsRow(title: L10n.text(.appearanceStyle)) {
                    Picker("", selection: $iconStyle) {
                        Text(L10n.text(.appearanceIconDial)).tag(IconStyle.dial.rawValue)
                        Text(L10n.text(.appearanceIconClassic)).tag(IconStyle.classic.rawValue)
                    }
                    .labelsHidden().fixedSize()
                }
                SettingsRow(title: L10n.text(.appearanceColors)) {
                    Picker("", selection: $dialColors) {
                        Text(L10n.text(.appearanceColorMono)).tag(DialColors.mono.rawValue)
                        Text(L10n.text(.appearanceColorProgress)).tag(DialColors.progress.rawValue)
                        Text(L10n.text(.appearanceColorFull)).tag(DialColors.full.rawValue)
                    }
                    .labelsHidden().fixedSize()
                    .disabled(iconStyle != IconStyle.dial.rawValue)
                }
                SettingsRow(title: L10n.text(.appearancePreview), showsDivider: false) {
                    HStack(spacing: 18) {
                        ForEach(Array(previews.enumerated()), id: \.offset) { _, input in
                            if iconStyle == IconStyle.classic.rawValue {
                                ClassicImage(input: input, height: 22)
                            } else {
                                DialImage(input: input, colors: colors, height: 22)
                            }
                        }
                    }
                }
            }
            SettingsSection(title: L10n.text(.appearanceGeneralSection)) {
                SettingsRow(title: L10n.text(.appearanceLanguage)) {
                    Picker("", selection: $language) {
                        Text(L10n.text(.appearanceLanguageSystem)).tag(AppLanguage.system.rawValue)
                        Text("English").tag(AppLanguage.english.rawValue)
                        Text("Português (Brasil)").tag(AppLanguage.portuguese.rawValue)
                    }
                    .labelsHidden().fixedSize()
                }
                SettingsRow(title: L10n.text(.appearanceLaunchAtLogin)) {
                    Toggle("", isOn: $launchAtLogin).toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(title: L10n.text(.appearanceShowInterfaces), showsDivider: false) {
                    Toggle("", isOn: $showInterfaces).toggleStyle(.switch).labelsHidden()
                }
            }
        }
        .onChange(of: iconStyle) { _ in appearanceChanged() }
        .onChange(of: dialColors) { _ in appearanceChanged() }
        .onChange(of: showInterfaces) { _ in appearanceChanged() }
        .onChange(of: launchAtLogin) { enabled in LaunchAgentManager.setLaunchAtLogin(enabled: enabled) }
        .onChange(of: language) { _ in DispatchQueue.main.async { languageChanged() } }
    }

    private var previews: [DialIconRenderer.Input] {
        [
            .init(latencyMs: 30, pingStatus: .good, lossLevel: .good, hasEnoughLossSamples: true),
            .init(latencyMs: 150, pingStatus: .good, lossLevel: .good, hasEnoughLossSamples: true),
            .init(latencyMs: 320, pingStatus: .warning, lossLevel: .bad, hasEnoughLossSamples: true),
            .init(latencyMs: nil, pingStatus: .bad, lossLevel: .good, hasEnoughLossSamples: true),
        ]
    }
}

// MARK: - Network

struct NetworkView: View {
    enum Page: Hashable { case ping, loss }
    @ObservedObject var model: NetworkSettingsModel
    @State private var page: Page = .ping

    var body: some View {
        SettingsPane {
            Picker("", selection: $page) {
                Text(L10n.text(.netTabPing)).tag(Page.ping)
                Text(L10n.text(.netTabLoss)).tag(Page.loss)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .frame(maxWidth: .infinity)

            // Both pages stay laid out so the pane keeps the taller one's height:
            // switching sub-tabs never resizes the window.
            ZStack(alignment: .top) {
                pingPage
                    .opacity(page == .ping ? 1 : 0)
                    .allowsHitTesting(page == .ping)
                    .accessibilityHidden(page != .ping)
                lossPage
                    .opacity(page == .loss ? 1 : 0)
                    .allowsHitTesting(page == .loss)
                    .accessibilityHidden(page != .loss)
            }

            Text(L10n.text(.netAutoSave))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private var pingPage: some View {
        SettingsSection(title: L10n.text(.netTestSection)) {
            SettingsRow(title: L10n.text(.netInterval)) {
                NumberField(value: $model.values.interval, unit: L10n.text(.unitSeconds))
            }
            SettingsRow(
                title: L10n.text(.netTargets),
                subtitle: model.problems.contains(.targets) ? L10n.text(.netInvalidTargets) : L10n.text(.netTargetsHint)
            ) {
                TextField("", text: $model.values.pingTargets)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 240)
            }
            SettingsRow(
                title: L10n.text(.netHost),
                subtitle: model.problems.contains(.host) ? L10n.text(.netInvalidHost) : L10n.text(.netHostHint)
            ) {
                TextField("", text: $model.values.host)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 240)
                    .foregroundStyle(model.problems.contains(.host) ? Color.red : Color.primary)
            }
            SettingsRow(title: L10n.text(.netHighPing), subtitle: L10n.text(.netHighPingHint), showsDivider: false) {
                IntField(value: $model.values.highPing, unit: L10n.text(.unitMs))
            }
        }
    }

    private var lossPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsSection(title: L10n.text(.netMeasureSection), footer: L10n.text(.netModeHint)) {
                SettingsRow(title: L10n.text(.netLossMode)) {
                    Picker("", selection: $model.values.activeLoss) {
                        Text(L10n.text(.netModePassive)).tag(false)
                        Text(L10n.text(.netModeActive)).tag(true)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
                SettingsRow(title: L10n.text(.netProbeInterval)) {
                    NumberField(value: $model.values.probeInterval, unit: L10n.text(.unitSeconds))
                }
                .disabled(!model.values.activeLoss)
                .opacity(model.values.activeLoss ? 1 : 0.45)
                SettingsRow(title: L10n.text(.netBurstSize)) {
                    IntField(value: $model.values.burstSize)
                }
                .disabled(!model.values.activeLoss)
                .opacity(model.values.activeLoss ? 1 : 0.45)
                SettingsRow(title: L10n.text(.netWindowSize), showsDivider: false) {
                    IntField(value: $model.values.windowSize)
                }
            }
            SettingsSection(title: L10n.text(.netLimitsSection)) {
                SettingsRow(title: L10n.text(.netWarnThreshold)) {
                    NumberField(value: $model.values.warnThreshold, unit: L10n.text(.unitPercent))
                }
                SettingsRow(
                    title: L10n.text(.netBadThreshold),
                    subtitle: model.problems.contains(.thresholds) ? L10n.text(.netInvalidThreshold) : nil,
                    showsDivider: false
                ) {
                    NumberField(value: $model.values.badThreshold, unit: L10n.text(.unitPercent))
                }
            }
        }
    }
}

// MARK: - DNS

@MainActor
final class DNSModel: ObservableObject {
    @Published var resolvers: [String] = []
    /// The server PingBar last set, nil for the system default.
    @Published var selected: String?
    let options: [(title: String, address: String?)]
    private let apply: (String?) -> Void
    private let readResolvers: () -> [String]

    init(options: [(title: String, address: String?)], apply: @escaping (String?) -> Void,
         readResolvers: @escaping () -> [String]) {
        self.options = options
        self.apply = apply
        self.readResolvers = readResolvers
        refresh()
    }

    func refresh() {
        resolvers = readResolvers()
        selected = UserDefaults.standard.string(forKey: UserDefaultsKey.lastCustomDNS)
    }

    func use(_ address: String?) {
        apply(address)
        refresh()
    }

    func isCurrent(_ address: String?) -> Bool { selected == address }
}

struct DNSView: View {
    @ObservedObject var model: DNSModel
    @AppStorage(UserDefaultsKey.revertDNSOnCaptivePortal) private var revert = false
    @AppStorage(UserDefaultsKey.restoreCustomDNSAfterCaptive) private var restore = false
    @AppStorage(UserDefaultsKey.customDNSServer) private var custom = ""
    @State private var customDraft = ""
    var currentSummary: () -> String

    var body: some View {
        SettingsPane {
            SettingsSection(title: L10n.text(.dnsInUseSection)) {
                SettingsRow(title: currentSummary(), showsDivider: false) {
                    Button { model.refresh() } label: { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.borderless)
                }
            }
            SettingsSection(title: L10n.text(.dnsChooseSection), footer: L10n.text(.dnsChooseHint)) {
                ForEach(Array(model.options.enumerated()), id: \.offset) { index, option in
                    SettingsRow(title: option.title, showsDivider: index < model.options.count - 1) {
                        if model.isCurrent(option.address) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                        } else {
                            Button(L10n.text(.dnsUse)) { model.use(option.address) }
                                .controlSize(.small)
                        }
                    }
                }
            }
            SettingsSection(title: L10n.text(.dnsAutoSection)) {
                SettingsRow(title: L10n.text(.dnsRevert)) {
                    Toggle("", isOn: $revert).toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(title: L10n.text(.dnsRestore), showsDivider: false) {
                    Toggle("", isOn: $restore).toggleStyle(.switch).labelsHidden()
                }
            }
            SettingsSection(title: L10n.text(.dnsCustomSection)) {
                SettingsRow(
                    title: L10n.text(.dnsCustomAddress),
                    subtitle: CustomDNSValidator.isValid(customDraft) ? nil : L10n.text(.dnsInvalid),
                    showsDivider: false
                ) {
                    TextField(L10n.text(.dnsCustomPlaceholder), text: $customDraft)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 240)
                        .onSubmit(saveCustom)
                }
            }
        }
        .onAppear { customDraft = custom; model.refresh() }
        .onChange(of: customDraft) { _ in saveCustom() }
    }

    private func saveCustom() {
        let trimmed = customDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if CustomDNSValidator.isValid(trimmed) { custom = trimmed }
    }
}

// MARK: - About

struct AboutView: View {
    var body: some View {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        SettingsPane {
            HStack(spacing: 16) {
                DialImage(
                    input: .init(latencyMs: 40, pingStatus: .good, lossLevel: .good, hasEnoughLossSamples: true),
                    colors: .full, height: 38
                )
                .frame(width: 60)
                VStack(alignment: .leading, spacing: 4) {
                    Text("PingBar \(version)").font(.system(size: 17, weight: .semibold))
                    Text(L10n.text(.aboutText))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

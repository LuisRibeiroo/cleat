/// Tells Run Configurations apart by platform, mode and flavor, so that one is composed from a few
/// choices instead of picked from a list.
struct RunComposer {
    enum Axis: CaseIterable, Sendable {
        case platform, mode, flavor, configuration
    }

    private static let modeOrder = ["Debug", "Profile", "Release"]

    /// The ones that build and start an app. Commands stay outside.
    let candidates: [RunConfiguration]
    let selected: RunConfiguration

    /// `nil` when there is nothing to compose.
    init?(configurations: [RunConfiguration], selected id: RunConfiguration.ID?) {
        let composable = configurations.filter(\.isComposable)
        // What the user wrote in `launch.json` comes before what Cleat derived.
        let ordered = composable.filter { $0.source == .launch } + composable.filter { $0.source != .launch }
        guard let first = ordered.first else { return nil }
        candidates = ordered
        selected = ordered.first { $0.id == id } ?? first
    }

    /// What can be picked on an axis, around the selected one. A configuration is given by its id.
    func values(_ axis: Axis) -> [String] {
        let kept: [Axis] = switch axis {
        case .platform: []
        case .mode, .flavor: [.platform]
        case .configuration: [.platform, .mode, .flavor]
        }
        let found = candidates.filter { matches($0, on: kept) }.map { $0.value(on: axis) }.uniqued()
        guard axis == .mode else { return found }
        let rank = { (mode: String) in Self.modeOrder.firstIndex(of: mode) ?? Self.modeOrder.count }
        return found.sorted { (rank($0), $0) < (rank($1), $1) }
    }

    func value(_ axis: Axis) -> String { selected.value(on: axis) }

    /// The one to select when `value` is picked: of those that have it, the one that keeps the most
    /// of the current choices.
    func picking(_ value: String, on axis: Axis) -> RunConfiguration.ID {
        let pool = candidates.filter {
            $0.value(on: axis) == value && (axis == .platform || matches($0, on: [.platform]))
        }
        return pool.max { closeness($0) < closeness($1) }?.id ?? selected.id
    }

    private func matches(_ configuration: RunConfiguration, on axes: [Axis]) -> Bool {
        axes.allSatisfy { configuration.value(on: $0) == value($0) }
    }

    private func closeness(_ configuration: RunConfiguration) -> Int {
        (matches(configuration, on: [.mode]) ? 4 : 0) + (matches(configuration, on: [.flavor]) ? 2 : 0)
            + (configuration.source == selected.source ? 1 : 0)
    }
}

extension RunConfiguration {
    var isComposable: Bool {
        guard unavailableReason == nil else { return false }
        return switch kind {
        case .flutter, .android, .ios: true
        case .command, .tasksOnly: false
        }
    }

    func value(on axis: RunComposer.Axis) -> String {
        switch axis {
        case .platform: platformValue
        case .mode: modeValue
        case .flavor: flavorValue
        case .configuration: id
        }
    }

    private var platformValue: String {
        switch kind {
        case .flutter: "Flutter"
        case .android: "Android"
        case .ios: "iOS"
        case .command, .tasksOnly: ""
        }
    }

    private var modeValue: String {
        switch kind {
        case let .flutter(launch): launch.attaches ? "Attach" : launch.effectiveMode.rawValue.capitalized
        case let .android(_, variant): Self.split(variant: variant).buildType
        case let .ios(_, _, _, configuration): configuration
        case .command, .tasksOnly: ""
        }
    }

    /// Empty for none. An iOS scheme plays the part of the flavor.
    private var flavorValue: String {
        switch kind {
        case let .flutter(launch): launch.effectiveFlavor ?? ""
        case let .android(module, variant):
            [module == "app" ? "" : module, Self.split(variant: variant).flavor]
                .filter { !$0.isEmpty }.joined(separator: " · ")
        case let .ios(_, _, scheme, _): scheme
        case .command, .tasksOnly: ""
        }
    }

    /// `alphaRelease` is the flavor `alpha` and the build type `Release`.
    private static func split(variant: String) -> (flavor: String, buildType: String) {
        for type in ["Debug", "Profile", "Release"] {
            if variant == type.lowercased() { return ("", type) }
            if variant.hasSuffix(type) { return (String(variant.dropLast(type.count)), type) }
        }
        return ("", variant)
    }
}

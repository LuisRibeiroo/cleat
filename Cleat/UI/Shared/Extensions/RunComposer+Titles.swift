extension RunComposer {
    func title(of axis: Axis) -> String {
        switch axis {
        case .platform: "Platform"
        case .mode: "Mode"
        case .flavor: value(.platform) == "iOS" ? "Scheme" : "Flavor"
        case .configuration: "Configuration"
        }
    }

    func title(of value: String, on axis: Axis) -> String {
        switch axis {
        case .flavor: value.isEmpty ? "No flavor" : value
        case .configuration: candidates.first { $0.id == value }?.name ?? value
        case .platform, .mode: value
        }
    }

    /// What a mode is for.
    func note(ofMode mode: String) -> String {
        switch mode {
        case "Debug": value(.platform) == "Flutter" ? "Hot reload" : "For debugging"
        case "Attach": "Connect to the app that is running"
        case "Profile": "Measure performance"
        case "Release": "Final build"
        default: ""
        }
    }

    func symbol(ofMode mode: String) -> String {
        switch mode {
        case "Debug": "bolt.fill"
        case "Attach": "link"
        case "Profile": "gauge.with.needle"
        case "Release": "shippingbox"
        default: "hammer"
        }
    }

    /// The axes that have something to pick, or something to say.
    var steps: [Axis] {
        Axis.allCases.filter { axis in
            switch axis {
            case .mode: true
            case .platform, .configuration: values(axis).count > 1
            case .flavor: values(axis).count > 1 || !value(axis).isEmpty
            }
        }
    }
}

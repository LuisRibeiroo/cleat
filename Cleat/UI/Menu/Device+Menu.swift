/// What clicking a Device's row in the popover does.
enum MenuRowTap {
    case boot, showWindow, openCleat
}

/// How the popover words a Device.
extension Device {
    /// What its row says, and in which tone. `progress` is a Device Action under way.
    func menuStatus(progress: String?) -> (title: String, tone: StatusTone) {
        if let progress { return (progress, .pending) }
        if isReady { return (state.title, .active) }
        return (state.title, state == .booting || state == .shuttingDown ? .pending : .inactive)
    }

    /// What its button does: Boot or Shut Down. Nil for a Physical Device, which is not ours to
    /// shut down.
    var menuAction: DeviceAction? { DeviceAction.available(for: self).first }

    /// What clicking its row does. Shutting down is left to the button.
    var menuRowTap: MenuRowTap {
        switch menuAction {
        case .boot: .boot
        case nil: .openCleat
        default: .showWindow
        }
    }

    /// The line under a Run: where it runs.
    var runLine: String {
        let link = kind == .physical ? connection?.title : nil
        return [name, osVersion, link].compactMap { $0 }.joined(separator: " · ")
    }
}

/// How the popover words a Device.
extension Device {
    /// What its row says, and in which tone. `progress` is a Device Action under way.
    func menuStatus(progress: String?) -> (title: String, tone: StatusTone) {
        if let progress { return (progress, .pending) }
        if isReady { return (state.title, .active) }
        return (state.title, state == .booting || state == .shuttingDown ? .pending : .inactive)
    }

    /// What its row does: Boot or Shut Down. Nil for a Physical Device, which is not ours to
    /// shut down.
    var menuAction: DeviceAction? { DeviceAction.available(for: self).first }

    /// The line under a Run: where it runs.
    var runLine: String {
        let link = kind == .physical ? connection?.title : nil
        return [name, osVersion, link].compactMap { $0 }.joined(separator: " · ")
    }
}

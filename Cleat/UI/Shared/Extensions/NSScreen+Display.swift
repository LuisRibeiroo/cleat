import AppKit

extension NSScreen {
    /// A stable id of the display, to remember where the floating Cleat sits on it.
    var displayUUID: String {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue(),
              let text = CFUUIDCreateString(nil, uuid) as String?
        else { return localizedName }
        return text
    }

    /// The display the user is working on: the one with the window that has the keyboard focus.
    static var active: NSScreen? {
        #if DEBUG
        if LaunchOptions.current.quickAccessDisplay == "builtin", let builtin = screens.first(where: \.isBuiltIn) { return builtin }
        #endif
        return main ?? screens.first
    }

    var isBuiltIn: Bool {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { return false }
        return CGDisplayIsBuiltin(number) != 0
    }
}

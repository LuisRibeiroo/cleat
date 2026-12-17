import ServiceManagement

/// Cleat among the Login Items of System Settings. macOS keeps the choice, so Cleat saves none.
struct LoginItemService {
    var status: () -> LoginItemStatus = {
        switch SMAppService.mainApp.status {
        case .enabled: .on
        case .requiresApproval: .needsApproval
        default: .off
        }
    }
    var setEnabled: (Bool) throws -> Void = { enabled in
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
    var openSystemSettings: () -> Void = { SMAppService.openSystemSettingsLoginItems() }
}

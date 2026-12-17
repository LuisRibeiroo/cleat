import Foundation
import Testing
@testable import Cleat

@MainActor
struct LoginItemTests {
    /// Stands for what macOS remembers.
    private final class System {
        var status = LoginItemStatus.off
        var fails = false
    }

    @Test func followsWhatMacOSKeepsAndSaysWhenItRefuses() {
        let system = System()
        let folder = TemporaryFolder()
        let settings = SettingsRepository(directory: folder.url)
        let service = LoginItemService(
            status: { system.status },
            setEnabled: { enabled in
                if system.fails { throw CocoaError(.featureUnsupported) }
                system.status = enabled ? .on : .off
            })
        let model = PreferencesViewModel(settings: settings, logs: LogRepository(settings: settings), loginItems: service)
        #expect(!model.opensAtLogin)

        model.opensAtLogin = true
        #expect(model.opensAtLogin && system.status == .on && model.loginItemError == nil)

        system.fails = true
        model.opensAtLogin = false
        #expect(model.opensAtLogin && model.loginItemError != nil)
    }
}

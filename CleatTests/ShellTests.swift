import Testing
@testable import Cleat

struct ShellTests {
    @Test func sidebarHasExactlyThreeSections() {
        #expect(SidebarSection.allCases.map(\.title) == ["Devices", "Projects", "Logs"])
    }

    @Test func launchOptionsReadDebugArguments() {
        let options = LaunchOptions(arguments: ["Cleat", "--open-window", "--appearance=dark"])
        #expect(options.opensWindow)
        #expect(options.appearance == "dark")
    }

    @Test func launchOptionsIgnoreAppearanceWithoutValue() {
        #expect(LaunchOptions(arguments: ["Cleat", "--appearance"]).appearance == nil)
    }
}

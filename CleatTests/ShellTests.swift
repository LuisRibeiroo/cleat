import Testing
@testable import Cleat

struct ShellTests {
    @Test func launchOptionsReadDebugArguments() {
        let options = LaunchOptions(arguments: ["Cleat", "--open-window", "--appearance=dark"])
        #expect(options.opensWindow && options.appearance == "dark")
        #expect(LaunchOptions(arguments: ["Cleat", "--appearance"]).appearance == nil)
    }
}

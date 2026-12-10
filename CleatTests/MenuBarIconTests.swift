import AppKit
import Testing
@testable import Cleat

@MainActor
struct MenuBarIconTests {
    @Test func everyStateHasATemplateImageAndABadgeWidensIt() {
        let idle = NSImage.menuBarIcon(badge: MenuViewModel.Icon.idle.badge)
        #expect(NSImage(named: "MenuBarIcon") != nil)
        #expect(idle.isTemplate)
        for icon in MenuViewModel.Icon.allCases where icon != .idle {
            let image = NSImage.menuBarIcon(badge: icon.badge)
            #expect(image.isTemplate)
            #expect(image.size.width > idle.size.width)
        }
    }
}

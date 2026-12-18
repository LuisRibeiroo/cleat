import SwiftUI
import Testing
@testable import Cleat

struct MotionTests {
    @Test func movementKeepsItsAnimationUnlessTheUserAsksForLessMotion() {
        #expect(Motion.resolve(Motion.list, reduced: false) == Motion.list)
        #expect(Motion.resolve(Motion.list, reduced: true) == nil)
    }
}

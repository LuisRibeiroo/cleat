import Testing
@testable import Cleat

struct LogarithmicScaleTests {
    @Test func givesEveryOrderOfMagnitudeTheSameRoomAndStaysInTheRange() {
        let scale = LogarithmicScale(range: 1...1024)
        #expect(scale.value(at: 0) == 1 && scale.value(at: 0.5) == 32 && scale.value(at: 1) == 1024)
        #expect(scale.value(at: scale.position(of: 50)) == 50)
        #expect(scale.position(of: 0) == 0 && scale.value(at: 2) == 1024)
    }
}

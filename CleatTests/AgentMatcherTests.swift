import Foundation
import Testing
@testable import Cleat

struct AgentMatcherTests {
    private func device(_ id: String, _ name: String, kind: Device.Kind = .simulator, state: Device.State = .booted) -> Device {
        Device(id: id, name: name, platform: .ios, kind: kind, state: state)
    }

    private func configuration(_ name: String, reason: String? = nil) -> RunConfiguration {
        RunConfiguration(name: name, source: .launch, kind: .tasksOnly, unavailableReason: reason)
    }

    @Test func aDeviceIsFoundByIdNamePartOfItOrAsTheLastOne() throws {
        let list = [device("A1", "iPhone 17"), device("B2", "iPhone 18 Pro")]
        #expect(try DeviceMatcher.resolve(list, query: "A1", last: nil).get().name == "iPhone 17")
        #expect(try DeviceMatcher.resolve(list, query: "Pro", last: nil).get().id == "B2")
        #expect(try DeviceMatcher.resolve(list, query: "last", last: "B2").get().id == "B2")
        guard case let .failure(error) = DeviceMatcher.resolve(list, query: "iPhone", last: nil) else {
            Issue.record("expected an ambiguous query to fail")
            return
        }
        #expect(error.code == .usage && error.message.contains("iPhone 17"))
    }

    @Test func readinessSeparatesBootFromTheUser() {
        #expect(DeviceMatcher.readiness(of: device("A", "A", state: .booted)) == .ready)
        #expect(DeviceMatcher.readiness(of: device("A", "A", state: .shutdown)) == .needsBoot)
        guard case .needsUser = DeviceMatcher.readiness(of: device("P", "P", kind: .physical, state: .unauthorized)) else {
            Issue.record("an unauthorized Physical Device is the user's to fix")
            return
        }
    }

    @Test func theOnlyRunnableConfigurationIsTheDefaultAndOneThatCannotRunSaysWhy() throws {
        let list = [configuration("Main"), configuration("Attach", reason: "needs a debugger")]
        #expect(try ConfigurationMatcher.resolve(list, query: nil).get().name == "Main")
        guard case let .failure(error) = ConfigurationMatcher.resolve(list, query: "attach") else {
            Issue.record("expected a failure")
            return
        }
        #expect(error.code == .unsupported && error.message.contains("needs a debugger"))
    }

    @Test func aRunIsTheNewestOrTheOneWithTheIdPrefix() throws {
        let older = RunReference.Entry(id: UUID(), startedAt: Date(timeIntervalSince1970: 1))
        let newer = RunReference.Entry(id: UUID(), startedAt: Date(timeIntervalSince1970: 2))
        #expect(try RunReference.resolve([older, newer], query: nil).get() == newer.id)
        let prefix = String(older.id.uuidString.prefix(8))
        #expect(try RunReference.resolve([older, newer], query: prefix).get() == older.id)
        #expect(throws: AgentError.self) { try RunReference.resolve([], query: "latest").get() }
    }
}

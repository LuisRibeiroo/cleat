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

    // MARK: Devices

    @Test func aDeviceIsFoundByIdNameOrPartOfItsName() throws {
        let list = [device("A1", "iPhone 17"), device("B2", "iPhone 18 Pro")]
        #expect(try DeviceMatcher.resolve(list, query: "A1", last: nil).get().name == "iPhone 17")
        #expect(try DeviceMatcher.resolve(list, query: "iphone 17", last: nil).get().id == "A1")
        #expect(try DeviceMatcher.resolve(list, query: "Pro", last: nil).get().id == "B2")
    }

    @Test func anAmbiguousOrUnknownDeviceListsTheChoices() {
        let list = [device("A1", "iPhone 17"), device("B2", "iPhone 18")]
        for query in ["iPhone", "tablet"] {
            guard case let .failure(error) = DeviceMatcher.resolve(list, query: query, last: nil) else {
                Issue.record("expected a failure for \(query)")
                continue
            }
            #expect(error.code == .usage)
            #expect(error.message.contains("iPhone 17"))
        }
    }

    @Test func lastIsTheRememberedDeviceWhenItIsListed() throws {
        let list = [device("A1", "iPhone 17"), device("B2", "iPhone 18")]
        #expect(try DeviceMatcher.resolve(list, query: "last", last: "B2").get().id == "B2")
        #expect(throws: AgentError.self) { try DeviceMatcher.resolve(list, query: "last", last: nil).get() }
        #expect(throws: AgentError.self) { try DeviceMatcher.resolve(list, query: "last", last: "gone").get() }
    }

    @Test func readinessSeparatesBootFromTheUser() {
        #expect(DeviceMatcher.readiness(of: device("A", "A", state: .booted)) == .ready)
        #expect(DeviceMatcher.readiness(of: device("A", "A", state: .shutdown)) == .needsBoot)
        #expect(DeviceMatcher.readiness(of: device("A", "A", state: .booting)) == .needsBoot)
        for state in [Device.State.unauthorized, .offline, .unavailable] {
            guard case .needsUser = DeviceMatcher.readiness(of: device("P", "Phone", kind: .physical, state: state)) else {
                Issue.record("a Physical Device in \(state) is the user's to fix")
                continue
            }
        }
    }

    // MARK: Run Configurations

    @Test func theOnlyRunnableConfigurationIsTheDefault() throws {
        let list = [configuration("Main"), configuration("Attach", reason: "needs a debugger")]
        #expect(try ConfigurationMatcher.resolve(list, query: nil).get().name == "Main")
    }

    @Test func severalRunnableOrNoneAsksForTheFlag() {
        let two = [configuration("Debug"), configuration("Release")]
        guard case let .failure(many) = ConfigurationMatcher.resolve(two, query: nil) else {
            Issue.record("expected a failure")
            return
        }
        #expect(many.code == .usage)
        #expect(many.message.contains("Release"))
        guard case let .failure(none) = ConfigurationMatcher.resolve([], query: nil) else {
            Issue.record("expected a failure")
            return
        }
        #expect(none.message.contains("no Run Configuration"))
    }

    @Test func aConfigurationThatCannotRunSaysWhy() {
        let list = [configuration("Attach", reason: "needs a debugger")]
        guard case let .failure(error) = ConfigurationMatcher.resolve(list, query: "attach") else {
            Issue.record("expected a failure")
            return
        }
        #expect(error.code == .unsupported)
        #expect(error.message.contains("needs a debugger"))
    }

    // MARK: Run ids

    @Test func latestIsTheNewestRunAndAPrefixNeedsFourCharacters() throws {
        let older = RunReference.Entry(id: UUID(), startedAt: Date(timeIntervalSince1970: 1))
        let newer = RunReference.Entry(id: UUID(), startedAt: Date(timeIntervalSince1970: 2))
        #expect(try RunReference.resolve([older, newer], query: nil).get() == newer.id)
        #expect(try RunReference.resolve([older, newer], query: "LATEST").get() == newer.id)
        let prefix = String(older.id.uuidString.prefix(8))
        #expect(try RunReference.resolve([older, newer], query: prefix).get() == older.id)
        #expect(throws: AgentError.self) { try RunReference.resolve([older, newer], query: "ab").get() }
    }

    @Test func noRunsIsAUsageError() {
        guard case let .failure(error) = RunReference.resolve([], query: "latest") else {
            Issue.record("expected a failure")
            return
        }
        #expect(error.code == .usage)
    }
}

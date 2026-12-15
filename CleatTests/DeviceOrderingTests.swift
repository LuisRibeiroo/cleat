import Foundation
import Testing
@testable import Cleat

@MainActor
struct DeviceOrderingTests {
    private func device(_ name: String, _ state: Device.State = .shutdown) -> Device {
        Device(id: name, name: name, platform: .ios, kind: .simulator, state: state)
    }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func theMostRecentlyUsedComesFirst() {
        let list = [device("A"), device("B"), device("C")]
        let order = DeviceOrdering.byRecentUse(list, lastUsed: ["A": now - 300, "B": now, "C": now - 60])
        #expect(order.map(\.name) == ["B", "C", "A"])
    }

    @Test func devicesNeverUsedComeAfterInTheirOwnOrder() {
        let list = [device("A"), device("B"), device("C"), device("D")]
        let order = DeviceOrdering.byRecentUse(list, lastUsed: ["C": now])
        #expect(order.map(\.name) == ["C", "A", "B", "D"])
    }

    @Test func noUsageKeepsTheOrderAndEmptyStaysEmpty() {
        let list = [device("Z"), device("M"), device("A")]
        #expect(DeviceOrdering.byRecentUse(list, lastUsed: [:]).map(\.name) == ["Z", "M", "A"])
        #expect(DeviceOrdering.byRecentUse([], lastUsed: ["A": now]).isEmpty)
    }

    @Test func theSameInstantFallsBackToTheGivenOrder() {
        let list = [device("B"), device("A")]
        let order = DeviceOrdering.byRecentUse(list, lastUsed: ["A": now, "B": now]) { $0.name < $1.name }
        #expect(order.map(\.name) == ["A", "B"])
    }

    @Test func theDevicesScreenPutsUsedOnesFirstThenReadyThenByName() {
        let list = [device("Pixel", .shutdown), device("iPhone", .booted), device("iPad", .shutdown), device("Watch", .shutdown)]
        let rows = DevicesViewModel.rows(list, filter: .all, search: "", lastUsed: ["Watch": now - 500, "iPad": now])
        #expect(rows.map(\.name) == ["iPad", "Watch", "iPhone", "Pixel"])
    }

    @Test func theFilterAndSearchStillApplyToTheUsedOrder() {
        let list = [device("Alpha"), device("Beta"), device("Alphabet")]
        let rows = DevicesViewModel.rows(list, filter: .all, search: "alpha", lastUsed: ["Alphabet": now])
        #expect(rows.map(\.name) == ["Alphabet", "Alpha"])
    }
}

@MainActor
struct DeviceUsageRepositoryTests {
    private struct Listed: DeviceSource {
        let title = "Listed"
        let found: [Device]
        func devices() async -> Result<[Device], ToolError> { .success(found) }
    }

    private func phone(_ id: String) -> Device {
        Device(id: id, name: id, platform: .ios, kind: .simulator, state: .booted)
    }

    @Test func startsWithNoUsage() {
        let folder = TemporaryFolder()
        let repository = DeviceRepository(sources: [Listed(found: [])], directory: folder.url)
        #expect(repository.lastUsed.isEmpty)
    }

    @Test func markingADeviceMovesItToTheTop() {
        let folder = TemporaryFolder()
        let repository = DeviceRepository(sources: [Listed(found: [])], directory: folder.url)
        let list = [phone("A"), phone("B")]
        repository.markUsed("B", at: Date(timeIntervalSince1970: 100))
        #expect(repository.byRecentUse(list).map(\.name) == ["B", "A"])
        repository.markUsed("A", at: Date(timeIntervalSince1970: 200))
        #expect(repository.byRecentUse(list).map(\.name) == ["A", "B"])
    }

    @Test func theUsageSurvivesARestart() {
        let folder = TemporaryFolder()
        DeviceRepository(sources: [Listed(found: [])], directory: folder.url)
            .markUsed("A", at: Date(timeIntervalSince1970: 100))
        let reopened = DeviceRepository(sources: [Listed(found: [])], directory: folder.url)
        #expect(reopened.lastUsed["A"] == Date(timeIntervalSince1970: 100))
    }

    @Test func aBrokenUsageFileStartsEmptyInsteadOfFailing() throws {
        let folder = TemporaryFolder(["device-usage.json": "not json"])
        let repository = DeviceRepository(sources: [Listed(found: [])], directory: folder.url)
        #expect(repository.lastUsed.isEmpty)
    }
}

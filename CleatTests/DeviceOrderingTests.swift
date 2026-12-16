import Foundation
import Testing
@testable import Cleat

@MainActor
struct DeviceOrderingTests {
    private func device(_ name: String, _ state: Device.State = .shutdown) -> Device {
        Device(id: name, name: name, platform: .ios, kind: .simulator, state: state)
    }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func theMostRecentlyUsedComeFirstAndTheOthersKeepTheirOrder() {
        let list = [device("A"), device("B"), device("C"), device("D")]
        let order = DeviceOrdering.byRecentUse(list, lastUsed: ["B": now - 60, "C": now])
        #expect(order.map(\.name) == ["C", "B", "A", "D"])
    }

    @Test func theDevicesScreenPutsUsedOnesFirstThenReadyThenByName() {
        let list = [device("Pixel", .shutdown), device("iPhone", .booted), device("iPad", .shutdown), device("Watch", .shutdown)]
        let rows = DevicesViewModel.rows(list, filter: .all, search: "", lastUsed: ["Watch": now - 500, "iPad": now])
        #expect(rows.map(\.name) == ["iPad", "Watch", "iPhone", "Pixel"])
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

    @Test func aUsedDeviceMovesToTheTopAndStaysThereAfterARestart() {
        let folder = TemporaryFolder()
        let repository = DeviceRepository(sources: [Listed(found: [])], directory: folder.url)
        repository.markUsed("B", at: Date(timeIntervalSince1970: 100))
        #expect(repository.byRecentUse([phone("A"), phone("B")]).map(\.name) == ["B", "A"])
        let reopened = DeviceRepository(sources: [Listed(found: [])], directory: folder.url)
        #expect(reopened.lastUsed["B"] == Date(timeIntervalSince1970: 100))
    }

    @Test func aBrokenUsageFileStartsEmptyInsteadOfFailing() throws {
        let folder = TemporaryFolder(["device-usage.json": "not json"])
        let repository = DeviceRepository(sources: [Listed(found: [])], directory: folder.url)
        #expect(repository.lastUsed.isEmpty)
    }
}

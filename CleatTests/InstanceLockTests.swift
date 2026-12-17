import Testing
@testable import Cleat

struct InstanceLockTests {
    @Test func onlyOneHolderAtATime() {
        let folder = TemporaryFolder()
        let path = folder.url.appending(path: "instance.lock").path(percentEncoded: false)
        var first: InstanceLock? = try? InstanceLock.acquire(path: path).get()
        #expect(first != nil)
        #expect(throws: InstanceLock.Failure.taken) { try InstanceLock.acquire(path: path).get() }
        first = nil
        #expect(throws: Never.self) { try InstanceLock.acquire(path: path).get() }
    }
}

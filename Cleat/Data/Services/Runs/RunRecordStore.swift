import Darwin
import Foundation

/// A process a Run started. The start time tells it apart from a later process
/// that was given the same PID.
struct RunRecord: Codable, Hashable, Sendable {
    var pid: pid_t
    var startedAt: Int
    var name: String
}

/// The PIDs of the Runs, on disk, so a crash cannot lose them (US-028).
@MainActor
final class RunRecordStore {
    private let store: JSONStore<[RunRecord]>
    private var records: [RunRecord]
    var grace: Duration = .seconds(5)

    init(directory: URL) {
        store = JSONStore(directory: directory, name: "run-processes")
        records = (try? store.load()) ?? []
    }

    func add(_ pid: pid_t, name: String) {
        guard let startedAt = Self.startTime(of: pid) else { return }
        records.append(RunRecord(pid: pid, startedAt: startedAt, name: name))
        save()
    }

    func remove(_ pid: pid_t) {
        records.removeAll { $0.pid == pid }
        save()
    }

    /// The recorded processes still alive; the others are forgotten.
    func leftovers() -> [RunRecord] {
        records = records.filter(isStillRunning)
        save()
        return records
    }

    /// Never signals a process that only reuses the PID.
    func stop(_ record: RunRecord) async {
        defer { remove(record.pid) }
        guard isStillRunning(record) else { return }
        await ProcessTree.terminate(record.pid, grace: grace)
    }

    private func isStillRunning(_ record: RunRecord) -> Bool {
        Self.startTime(of: record.pid) == record.startedAt
    }

    private func save() {
        // Losing the file only loses the offer to stop leftovers.
        try? store.save(records)
    }

    /// Microseconds since 1970, from the kernel.
    static func startTime(of pid: pid_t) -> Int? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var query = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&query, u_int(query.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let time = info.kp_proc.p_starttime
        return time.tv_sec * 1_000_000 + Int(time.tv_usec)
    }
}

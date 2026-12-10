import Darwin

/// Stops a process together with everything it started. Its process group is not enough:
/// version-manager shims run the real tool in a group of its own.
enum ProcessTree {
    private static let pollInterval: Duration = .milliseconds(50)

    /// SIGTERM to every group, then SIGKILL after `grace`.
    static func terminate(_ root: pid_t, grace: Duration) async {
        // Read before signalling, while the parents still link the tree together.
        let groups = groups(of: root)
        guard groups.contains(where: isAlive) else { return }
        groups.forEach { _ = killpg($0, SIGTERM) }
        let deadline = ContinuousClock.now + grace
        while groups.contains(where: isAlive), ContinuousClock.now < deadline {
            // A cancelled sleep must not skip the grace period.
            await Task.detached { try? await Task.sleep(for: pollInterval) }.value
        }
        groups.filter(isAlive).forEach { _ = killpg($0, SIGKILL) }
    }

    private static func isAlive(_ group: pid_t) -> Bool {
        killpg(group, 0) == 0
    }

    /// The groups of `root` and of its descendants. A descendant that started its own
    /// session is a daemon, such as Gradle's, and is meant to survive.
    static func groups(of root: pid_t) -> Set<pid_t> {
        let children = Dictionary(grouping: processes(), by: \.parent)
        let session = getsid(root)
        var groups: Set<pid_t> = [root]
        var pending = [root]
        while let parent = pending.popLast() {
            for child in children[parent] ?? [] where getsid(child.pid) == session {
                groups.insert(child.group)
                pending.append(child.pid)
            }
        }
        // Never Cleat's own group, nor the kernel's.
        return groups.subtracting([getpgrp(), 0, 1])
    }

    private static func processes() -> [(pid: pid_t, parent: pid_t, group: pid_t)] {
        var query = [CTL_KERN, KERN_PROC, KERN_PROC_ALL]
        var size = 0
        guard sysctl(&query, u_int(query.count), nil, &size, nil, 0) == 0 else { return [] }
        let stride = MemoryLayout<kinfo_proc>.stride
        // Room for processes started between the two calls.
        var list = [kinfo_proc](repeating: kinfo_proc(), count: size / stride + 32)
        size = list.count * stride
        guard sysctl(&query, u_int(query.count), &list, &size, nil, 0) == 0 else { return [] }
        return list.prefix(size / stride).map { ($0.kp_proc.p_pid, $0.kp_eproc.e_ppid, $0.kp_eproc.e_pgid) }
    }
}

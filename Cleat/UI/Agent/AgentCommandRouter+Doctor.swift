import Foundation

extension AgentCommandRouter {
    /// Checks what the agent needs before the first Run. A required check that only the user can
    /// fix comes back as a handoff, with every check in `data`.
    func doctor(_ args: AgentArguments) async -> AgentResult {
        let current = try? await project(args).get()
        var checks = [DoctorCheck(name: "Cleat", ok: true, isRequired: true, detail: "running", fix: nil, handoff: nil)]
        checks += DoctorChecks.tools(
            sources.settings.settings, project: current, exists: { FileManager.default.fileExists(atPath: $0) })
        checks.append(projectCheck(current, args))
        await sources.devices.refresh()
        checks.append(devicesCheck())
        let data: JSONValue = [
            "ok": .bool(!checks.contains { !$0.ok && $0.isRequired }),
            "project": current.map(Self.json) ?? .null,
            "checks": .array(checks.map(Self.json)),
        ]
        if let handoff = DoctorChecks.firstHandoff(checks) { return .handoff(handoff, data: data) }
        return .data(data)
    }

    private func projectCheck(_ current: Project?, _ args: AgentArguments) -> DoctorCheck {
        if let current {
            return DoctorCheck(name: "Project", ok: true, isRequired: false, detail: current.name, fix: nil, handoff: nil)
        }
        let folder = args.workingFolder ?? "<folder>"
        return DoctorCheck(
            name: "Project", ok: false, isRequired: false, detail: "no Project holds the working folder",
            fix: "cleat projects add \(folder)", handoff: nil)
    }

    private func devicesCheck() -> DoctorCheck {
        let devices = sources.devices.devices
        let ready = devices.filter(\.isReady).count
        return DoctorCheck(
            name: "Devices", ok: !devices.isEmpty, isRequired: false,
            detail: "\(devices.count) listed, \(ready) ready", fix: nil, handoff: nil)
    }

    private static func json(_ check: DoctorCheck) -> JSONValue {
        var value: [String: JSONValue] = [
            "name": .string(check.name), "ok": .bool(check.ok), "required": .bool(check.isRequired),
            "detail": .string(check.detail),
        ]
        if let fix = check.fix { value["fix"] = .string(fix) }
        if let handoff = check.handoff {
            value["handoff"] = [
                "where": .string(handoff.where), "why": .string(handoff.why), "then": JSONValue(handoff.then),
                "open": JSONValue(handoff.open),
            ]
        }
        return .object(value)
    }
}

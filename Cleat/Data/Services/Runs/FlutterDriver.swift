struct FlutterDriver: RunDriver {
    let launch: FlutterLaunch
    let tools: any ToolInvoking

    func drive(_ run: Run) async throws(RunFailure) {
        // `dart.flutterSdkPath` is a setting of the Project, wherever `cwd` points.
        let tool = EditorConfig(root: run.project.path).flutterTool
        var arguments = launch.commandArguments(deviceID: run.device?.toolID) + (try run.extraWords())
        var attempt = try await self.attempt(run, tool, arguments)
        if attempt.deviceNotFound, let longer = FlutterDeviceSearch.secondTry(of: arguments, on: run.device) {
            let seconds = FlutterDeviceSearch.longTimeout
            run.stream.note("Trying once more, waiting up to \(seconds) s for the Device over Wi-Fi.", level: .warning)
            arguments = longer
            attempt = try await self.attempt(run, tool, arguments)
        }
        guard attempt.code != 0 else { return }
        if attempt.deviceNotFound { throw FlutterDeviceSearch.failure(for: run.device, exitCode: attempt.code) }
        throw RunSession.exited(attempt.request, code: attempt.code)
    }

    private struct Attempt {
        var request: ProcessRequest
        var code: Int32
        var deviceNotFound: Bool
    }

    /// One `flutter run`, from spawn until it exits.
    private func attempt(_ run: Run, _ tool: Tool, _ arguments: [String]) async throws(RunFailure) -> Attempt {
        var request = try await tools.runRequest(tool, arguments, in: launch.workingDirectory)
        request.environment.merge(launch.environment) { _, new in new }
        run.stream.note("$ flutter \(arguments.joined(separator: " "))")
        let process = try run.session.spawn(request)
        let daemon = FlutterDaemon(process: process, run: run)
        let code = await run.session.follow(process, transform: daemon.handle)
        daemon.close()
        return Attempt(request: request, code: code, deviceNotFound: daemon.deviceNotFound)
    }
}

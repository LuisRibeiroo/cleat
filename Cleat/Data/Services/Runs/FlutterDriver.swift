struct FlutterDriver: RunDriver {
    let launch: FlutterLaunch
    let tools: any ToolInvoking

    func drive(_ run: Run) async throws(RunFailure) {
        // `dart.flutterSdkPath` is a setting of the Project, wherever `cwd` points.
        let tool = EditorConfig(root: run.project.path).flutterTool
        let arguments = launch.commandArguments(deviceID: run.device?.toolID)
        var request = try await tools.runRequest(tool, arguments, in: launch.workingDirectory)
        request.environment.merge(launch.environment) { _, new in new }
        run.stream.note("$ flutter \(arguments.joined(separator: " "))")
        let process = try run.session.spawn(request)
        let daemon = FlutterDaemon(process: process, run: run)
        let code = await run.session.follow(process, transform: daemon.handle)
        daemon.close()
        guard code == 0 else { throw RunSession.exited(request, code: code) }
    }
}

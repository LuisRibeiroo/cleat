import SwiftUI

/// Active and failed Runs, and "Run again". Every action is one click from the open menu.
struct MenuRunsSection: View {
    let model: MenuViewModel
    let openWindow: () -> Void

    var body: some View {
        ForEach(model.activeRuns) { run in
            Section("\(run.title) · \(run.state.title)") {
                if run.canReload {
                    Button("Hot Reload", systemImage: "bolt.fill") { Task { await run.reload(fullRestart: false) } }
                        .disabled(run.isReloading)
                    Button("Hot Restart", systemImage: "bolt.circle") { Task { await run.reload(fullRestart: true) } }
                        .disabled(run.isReloading)
                }
                Button("Stop", systemImage: "stop.fill") { Task { await model.sources.runsModel.stop(run) } }
                Button("Show Log", systemImage: "text.alignleft") {
                    model.showLog(of: run)
                    openWindow()
                }
            }
        }
        ForEach(model.failedRuns) { run in
            Section("\(run.title) · \(run.state.title)") {
                Button("Show Log", systemImage: "text.alignleft") {
                    model.showLog(of: run)
                    openWindow()
                }
                Button("Dismiss", systemImage: "xmark") { run.markSeen() }
            }
        }
        if let last = model.lastRun {
            Section {
                let device = last.deviceName.map { " on \($0)" } ?? ""
                Button("Run \(last.title) Again\(device)", systemImage: "arrow.clockwise") {
                    Task { if await !model.runAgain() { openWindow() } }
                }
            }
        }
    }
}

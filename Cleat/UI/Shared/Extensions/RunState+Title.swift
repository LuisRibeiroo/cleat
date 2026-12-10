import SwiftUI

extension RunState {
    var title: String {
        switch self {
        case .starting: "Starting"
        case .running: "Running"
        case .stopped(nil): "Stopped"
        case let .stopped(code?): "Stopped (exit \(code))"
        case let .failed(_, code?): "Failed (exit \(code))"
        case .failed: "Failed"
        }
    }

    var symbol: String {
        switch self {
        case .starting: "hourglass"
        case .running: "play.circle.fill"
        case .stopped: "stop.circle"
        case .failed: "xmark.octagon.fill"
        }
    }

    var style: Color {
        switch self {
        case .starting: StateStyle.pending
        case .running: StateStyle.active
        case .stopped: StateStyle.inactive
        case .failed: StateStyle.failed
        }
    }
}

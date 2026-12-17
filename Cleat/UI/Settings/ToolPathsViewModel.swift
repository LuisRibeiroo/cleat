import Foundation
import Observation

enum ToolCheckState: Equatable {
    case unchecked
    case checking
    case ok(String)
    case failed(String)
}

/// The Tool Path rows of Onboarding and Settings.
@MainActor
@Observable
final class ToolPathsViewModel {
    enum Mode {
        /// Detected values are filled in and saved by "Continue".
        case onboarding
        /// Every edit is saved at once; detection only suggests.
        case settings
    }

    let mode: Mode
    private(set) var values: [ToolKind: String] = [:]
    private(set) var sources: [ToolKind: String] = [:]
    private(set) var suggestions: [ToolKind: ToolDetection] = [:]
    private(set) var checks: [ToolKind: ToolCheckState] = [:]
    private(set) var saveError: String?
    private(set) var isDetecting = false

    private let repository: SettingsRepository
    private let detector: ToolDetectionService
    private let checker: ToolCheckService

    init(mode: Mode, repository: SettingsRepository, detector: ToolDetectionService, checker: ToolCheckService) {
        self.mode = mode
        self.repository = repository
        self.detector = detector
        self.checker = checker
        values = repository.settings.toolPaths
    }

    func value(_ kind: ToolKind) -> String { values[kind] ?? "" }

    /// The tools that are not set or do not work.
    var problems: [ToolKind] {
        ToolKind.allCases.filter { kind in
            if value(kind).isEmpty { return true }
            if case .failed = checks[kind] { return true }
            return false
        }
    }

    var isChecking: Bool { checks.values.contains(.checking) }

    func load() async {
        saveError = repository.loadError?.message
        switch mode {
        case .settings:
            values = repository.settings.toolPaths
        case .onboarding:
            isDetecting = true
            let found = await detector.detect()
            for (kind, detection) in found where value(kind).isEmpty {
                values[kind] = detection.path
                sources[kind] = detection.source
            }
            isDetecting = false
        }
        await checkAll()
    }

    /// Offers detected values next to each row without changing any (US-003).
    func detectAgain() async {
        isDetecting = true
        let found = await detector.detect()
        suggestions = found.filter { kind, detection in detection.path != value(kind) }
        isDetecting = false
    }

    func accept(_ kind: ToolKind) async {
        guard let suggestion = suggestions[kind] else { return }
        await setValue(kind, suggestion.path)
        sources[kind] = suggestion.source
    }

    func setValue(_ kind: ToolKind, _ path: String) async {
        let path = path.trimmed
        let previous = value(kind)
        guard path != previous else { return }
        values[kind] = path
        sources[kind] = nil
        suggestions[kind] = nil
        if mode == .settings { save() }
        if kind == .androidSDK { await followSDK(from: previous, to: path) }
        await check(kind)
    }

    /// True once the values are saved and authoritative.
    @discardableResult
    func finishOnboarding() -> Bool {
        save()
        return saveError == nil
    }

    func check(_ kind: ToolKind) async {
        let path = value(kind)
        guard !path.isEmpty else {
            checks[kind] = .unchecked
            return
        }
        checks[kind] = .checking
        var settings = AppSettings(toolPaths: values)
        settings.toolPaths[kind] = path
        let result = await checker.check(kind, settings: settings)
        guard value(kind) == path else { return }
        switch result {
        case let .success(version): checks[kind] = .ok(version)
        case let .failure(error): checks[kind] = .failed(error.localizedDescription)
        }
    }

    private func checkAll() async {
        await withTaskGroup(of: Void.self) { group in
            for kind in ToolKind.allCases {
                group.addTask { await self.check(kind) }
            }
        }
    }

    /// Moves the tools that live inside the SDK along with it. Saved values are only
    /// suggested a replacement, never changed.
    private func followSDK(from old: String, to new: String) async {
        let found = detector.toolsInside(sdk: new)
        for kind in ToolKind.allCases {
            guard let relative = kind.pathInAndroidSDK, let detection = found[kind] else { continue }
            let derived = value(kind).isEmpty || value(kind) == "\(old)/\(relative)"
            if mode == .onboarding, derived {
                values[kind] = detection.path
                sources[kind] = detection.source
                await check(kind)
            } else if detection.path != value(kind) {
                suggestions[kind] = detection
            }
        }
    }

    private func save() {
        var settings = repository.settings
        settings.toolPaths = values.filter { !$0.value.isEmpty }
        switch repository.save(settings) {
        case .success: saveError = nil
        case let .failure(error): saveError = error.message
        }
    }
}

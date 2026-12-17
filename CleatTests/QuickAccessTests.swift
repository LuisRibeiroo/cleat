import CoreGraphics
import Foundation
import Synchronization
import SwiftUI
import Testing
@testable import Cleat

struct HandleDockingTests {
    /// A display whose visible area starts below a 25 pt menu bar; y grows upward.
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 775)
    private let tall = CGSize(width: 38, height: 84)
    private let wide = CGSize(width: 84, height: 38)

    @Test func droppedNearAnEdgeItDocksToThatEdge() {
        #expect(HandleDocking.placement(droppedAt: CGPoint(x: 5, y: 400), in: screen).edge == .left)
        #expect(HandleDocking.placement(droppedAt: CGPoint(x: 995, y: 400), in: screen).edge == .right)
        #expect(HandleDocking.placement(droppedAt: CGPoint(x: 500, y: 770), in: screen).edge == .top)
        #expect(HandleDocking.placement(droppedAt: CGPoint(x: 500, y: 4), in: screen).edge == .bottom)
    }

    @Test func thePlacedHandleStaysWhereItWasDroppedAndInsideTheDisplay() {
        let placement = HandleDocking.placement(droppedAt: CGPoint(x: 120, y: 300), in: screen)
        let frame = HandleDocking.frame(for: placement, size: tall, in: screen)
        #expect(placement.edge == .left && frame.minX == screen.minX)
        #expect(abs(frame.midY - 300) < 0.0001)
        let outside = HandleDocking.placement(droppedAt: CGPoint(x: 5_000, y: -5_000), in: screen)
        #expect(screen.contains(HandleDocking.frame(for: outside, size: wide, in: screen)))
    }

    @Test func theMenuOpensInsideTheDisplayOnTheInnerSideOfTheHandle() {
        let handle = HandleDocking.frame(for: DockPlacement(edge: .right, fraction: 0.5), size: tall, in: screen)
        let menu = HandleDocking.menuFrame(
            anchoredTo: handle, edge: .right, size: CGSize(width: 340, height: 250), gap: 8, in: screen)
        #expect(menu.maxX == screen.maxX - tall.width - 8)
        #expect(screen.contains(menu))
    }
}

struct QuickAccessSettingsTests {
    @Test func eachVisibilityOptionDecidesFromTheActiveRuns() {
        #expect(QuickAccessVisibility.whileRunning.isShown(hasActiveRun: true))
        #expect(!QuickAccessVisibility.whileRunning.isShown(hasActiveRun: false))
        #expect(QuickAccessVisibility.always.isShown(hasActiveRun: false))
        #expect(!QuickAccessVisibility.off.isShown(hasActiveRun: true))
    }

    @Test func theChoicesSurviveASaveAndOldSettingsKeepTheDefaults() throws {
        let old = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"logBufferMegabytes":50}"#.utf8))
        #expect(old.quickAccess == .whileRunning && old.quickAccessSize == .large)
        var settings = old
        settings.quickAccess = .always
        settings.quickAccessSize = .small
        settings.dockPlacements["display"] = DockPlacement(edge: .left, fraction: 0.25)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.quickAccess == .always && decoded.quickAccessSize == .small)
        #expect(decoded.dockPlacements["display"] == DockPlacement(edge: .left, fraction: 0.25))
    }

    @Test func theCleatGlyphIsDrawnFromItsPathData() {
        #expect(Path(svg: "M10 10 L30 10 L30 20 Z").boundingRect == Path(svg: "m10 10 l20 0 l0 10 z").boundingRect)
        #expect(Path(svg: "X 1 2").isEmpty)
        let metrics = HandleMetrics.large
        let box = CleatGlyph.parts.map { $0.path.applying(CleatGlyph.transform(metrics)).boundingRect }
            .reduce(CGRect.null) { $0.union($1) }
        #expect(abs(box.width - metrics.depth) < 0.01 && abs(box.height - metrics.length) < 0.01)
    }
}

@MainActor
struct QuickAccessModelTests {
    private let folder = TemporaryFolder()
    private let environment: AppEnvironment
    private let model: QuickAccessViewModel

    init() {
        environment = AppEnvironment(dataDirectory: folder.url)
        model = QuickAccessViewModel(menu: environment.menu, preferences: environment.preferences)
    }

    private func rememberLastRun() {
        environment.lastRun.remember(.init(
            projectID: UUID(), configurationID: "x", title: "simple_fit · main", deviceID: nil, deviceName: nil))
    }

    @Test func theMenuSwitchGoesBetweenAlwaysAndTheModeBeforeIt() {
        #expect(!model.isVisible && !model.isSwitchedOn)
        model.isSwitchedOn = true
        #expect(model.preferences.quickAccess == .always && model.isVisible)
        model.isSwitchedOn = false
        #expect(model.preferences.quickAccess == .whileRunning && !model.isVisible)

        model.preferences.quickAccess = .off
        model.isSwitchedOn = true
        model.isSwitchedOn = false
        #expect(model.preferences.quickAccess == .off)
    }

    @Test func theMenuActsOnTheLastRunWhenNoneIsActive() {
        guard case .none = model.target else {
            Issue.record("expected no target")
            return
        }
        #expect(model.status == .idle && model.logPreview.isEmpty && model.projectID == nil)
        rememberLastRun()
        guard case let .last(last) = model.target else {
            Issue.record("expected the last Run")
            return
        }
        #expect(last.title == "simple_fit · main" && model.projectID != nil)
    }

    @Test func eachPlacementIsRememberedPerDisplay() {
        let preferences = environment.preferences
        preferences.setPlacement(DockPlacement(edge: .left, fraction: 0.2), onDisplay: "a")
        #expect(preferences.placement(onDisplay: "a").edge == .left)
        #expect(preferences.placement(onDisplay: "b") == DockPlacement())
        #expect(SettingsRepository(directory: folder.url).settings.dockPlacements["a"]?.fraction == 0.2)
    }

    @Test func anOpenMenuSeesTheNewLastRun() {
        let changed = Mutex(false)
        withObservationTracking { _ = environment.lastRun.last } onChange: { changed.withLock { $0 = true } }
        rememberLastRun()
        #expect(changed.withLock { $0 })
    }

    private func start(_ command: String, of project: Project) -> Run {
        let step = CommandStep(label: command, line: .shell(command), workingDirectory: folder.path)
        return environment.runsModel.begin(
            RunConfiguration(name: command, source: .tasks, kind: .command(step)), of: project, on: nil)
    }

    /// Waits for something a child process does.
    private func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<200 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(25))
        }
        return false
    }

    @Test func aFailedRunKeepsItsTabUntilDismissedAndRunsAgainInPlace() async {
        model.isSwitchedOn = false
        let project = Project(path: folder.path)
        let server = start("sleep 30", of: project)
        let build = start("exit 3", of: project)
        #expect(await eventually { build.isUndismissedFailure })

        model.showLog()
        model.select(build)
        model.showLog()
        #expect(model.listedRuns.map(\.id) == [server.id, build.id] && model.status == .failed)

        model.isMenuOpen = true
        await model.rerun(build)
        await model.rerun(build)
        let again = model.listedRuns.last
        #expect(model.listedRuns.count == 2 && again?.id != build.id && model.shownRun?.id == again?.id)

        #expect(await eventually { again?.isUndismissedFailure == true })
        await model.stop(server)
        #expect(!model.hasTabs && model.isVisible)
        if let again { model.dismiss(again) }
        #expect(model.listedRuns.isEmpty && !model.isVisible)
    }
}

struct QuickMenuContentTests {
    @Test func aFewTabsShareTheWidthAndMoreScrollToShowTheShownOne() {
        #expect(RunTabLayout(count: 3).maxOffset == 0)
        let many = RunTabLayout(count: 6)
        #expect(many.offset(revealing: 5, from: 0) == many.maxOffset)
        #expect(many.offset(revealing: 0, from: many.maxOffset) == 0)
        #expect(many.isAhead(5, offset: 0) && many.isBehind(0, offset: many.maxOffset))
    }

    @Test func elapsedTimeReadsAsMinutesAndSecondsThenHours() {
        let now = Date(timeIntervalSince1970: 10_000)
        #expect(now.addingTimeInterval(-134).elapsedText(now: now) == "2:14")
        #expect(now.addingTimeInterval(-3_734).elapsedText(now: now) == "1:02:14")
    }

    @Test func theLogPreviewKeepsTheLastLinesThatAreNotBlank() {
        var buffer = LogBuffer(capacity: 1_000_000)
        #expect(buffer.tail(5).isEmpty)
        buffer.append(["a", "", "b", "  ", "c"].map { ParsedLine(text: $0, level: nil) })
        #expect(buffer.tail(2).map(\.text) == ["b", "c"])
    }

    @Test func aProjectFolderWithALogFileHasHistory() throws {
        let root = TemporaryFolder()
        #expect(!LogFileStore.hasFiles(in: root.url.path, folder: "simple_fit"))
        root.write("line", to: "simple_fit/\(UUID().uuidString).log")
        #expect(LogFileStore.hasFiles(in: root.url.path, folder: "simple_fit"))
    }
}

struct PointerGuardTests {
    /// The built-in display to the left of the ultrawide one, as on this Mac; y grows upward.
    private let wide = CGRect(x: 0, y: 0, width: 3440, height: 1440)
    private let left = CGRect(x: -1800, y: 80, width: 1800, height: 1169)

    @Test func insideTheDisplayThePointerIsLeftAlone() {
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1000, y: 700), screens: [wide]) == nil)
        #expect(PointerGuard.safePoint(for: .zero, screens: []) == nil)
    }

    @Test func atAnOuterEdgeOrCornerItIsHeldAMarginInside() {
        let margin = PointerGuard.margin
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1000, y: 0), screens: [wide]) == CGPoint(x: 1000, y: margin))
        #expect(PointerGuard.safePoint(for: CGPoint(x: 3440, y: 1440), screens: [wide])
                == CGPoint(x: 3440 - margin, y: 1440 - margin))
    }

    @Test func onlyASideSharedWithAnotherDisplayCanBeCrossed() {
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1, y: 700), screens: [wide, left]) == nil)
        // Below y = 80 the left display has no pixels, so the wide display's left side is outer there.
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1, y: 40), screens: [wide, left])
                == CGPoint(x: PointerGuard.margin, y: 40))
    }
}

@MainActor
struct PanelLevelTests {
    @Test func theHandleIsAboveOverlaysAndItsMenuAboveIt() {
        #expect(PanelLevel.handle.rawValue > Int(CGWindowLevelForKey(.overlayWindow)))
        #expect(PanelLevel.menu > PanelLevel.handle)
        #expect(HandlePanel().level == PanelLevel.handle)
        #expect(QuickMenuPanel().level == PanelLevel.menu)
    }
}

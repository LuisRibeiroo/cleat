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

    @Test func aTieBetweenEdgesGoesToTheRightThenLeftThenTopThenBottom() {
        #expect(HandleDocking.placement(droppedAt: CGPoint(x: 500, y: 387.5), in: screen).edge == .top)
        let square = CGRect(x: 0, y: 0, width: 100, height: 100)
        #expect(HandleDocking.placement(droppedAt: CGPoint(x: 50, y: 50), in: square).edge == .right)
    }

    @Test func alongTheSideEdgesTheFractionCountsFromTheTop() {
        // Near a corner the top or bottom edge is closer, so these stay a little inside.
        let high = HandleDocking.placement(droppedAt: CGPoint(x: 5, y: 700), in: screen)
        #expect(high.edge == .left && abs(high.fraction - 75.0 / 775.0) < 0.0001)
        let low = HandleDocking.placement(droppedAt: CGPoint(x: 995, y: 75), in: screen)
        #expect(low.edge == .right && abs(low.fraction - 700.0 / 775.0) < 0.0001)
        let middle = HandleDocking.placement(droppedAt: CGPoint(x: 10, y: 387.5), in: screen).fraction
        #expect(abs(middle - 0.5) < 0.0001)
    }

    @Test func alongTheTopAndBottomEdgesTheFractionCountsFromTheLeft() {
        let top = HandleDocking.placement(droppedAt: CGPoint(x: 250, y: 770), in: screen)
        #expect(top.edge == .top && abs(top.fraction - 0.25) < 0.0001)
        let bottom = HandleDocking.placement(droppedAt: CGPoint(x: 900, y: 3), in: screen)
        #expect(bottom.edge == .bottom && abs(bottom.fraction - 0.9) < 0.0001)
    }

    @Test func droppedOutsideTheDisplayTheFractionIsClamped() {
        let above = HandleDocking.placement(droppedAt: CGPoint(x: -50, y: 5_000), in: screen)
        #expect(above.edge == .top && above.fraction == 0)
        let below = HandleDocking.placement(droppedAt: CGPoint(x: 5_000, y: -5_000), in: screen)
        #expect(below.edge == .bottom && below.fraction == 1)
        #expect(HandleDocking.placement(droppedAt: CGPoint(x: 5_000, y: 387.5), in: screen).edge == .right)
    }

    @Test func aDisplayWithoutAreaGivesTheDefaultPlacement() {
        #expect(HandleDocking.placement(droppedAt: .zero, in: .zero) == DockPlacement())
    }

    @Test func theHandleIsFlushWithItsEdge() {
        func frame(_ edge: DockEdge) -> CGRect {
            let size = edge.isVertical ? tall : wide
            return HandleDocking.frame(for: DockPlacement(edge: edge, fraction: 0.5), size: size, in: screen)
        }
        #expect(frame(.right).maxX == screen.maxX)
        #expect(frame(.left).minX == screen.minX)
        #expect(frame(.top).maxY == screen.maxY)
        #expect(frame(.bottom).minY == screen.minY)
    }

    @Test func theHandleIsCenteredOnTheFraction() {
        let side = HandleDocking.frame(for: DockPlacement(edge: .right, fraction: 0.5), size: tall, in: screen)
        #expect(side.midY == 387.5)
        let top = HandleDocking.frame(for: DockPlacement(edge: .top, fraction: 0.5), size: wide, in: screen)
        #expect(top.midX == 500)
    }

    @Test func theHandleNeverLeavesTheVisibleArea() {
        for edge in DockEdge.allCases {
            for fraction in [-1.0, 0, 0.001, 0.999, 1, 7] {
                let size = edge.isVertical ? tall : wide
                let frame = HandleDocking.frame(for: DockPlacement(edge: edge, fraction: fraction), size: size, in: screen)
                #expect(screen.contains(frame))
            }
        }
    }

    @Test func onADisplayWithAnOffsetTheFrameFollowsIt() {
        let second = CGRect(x: -1800, y: 80, width: 1800, height: 1089)
        let right = HandleDocking.frame(for: DockPlacement(edge: .right, fraction: 0), size: tall, in: second)
        #expect(right.maxX == second.maxX && right.maxY == second.maxY)
        let bottom = HandleDocking.frame(for: DockPlacement(edge: .bottom, fraction: 1), size: wide, in: second)
        #expect(bottom.minY == second.minY && bottom.maxX == second.maxX)
    }

    @Test func aDisplayShorterOrNarrowerThanTheHandleKeepsItAtTheStartOfTheEdge() {
        let short = CGRect(x: 0, y: 0, width: 500, height: 40)
        #expect(HandleDocking.frame(for: DockPlacement(), size: tall, in: short).minY == short.minY)
        let narrow = CGRect(x: 0, y: 0, width: 40, height: 500)
        #expect(HandleDocking.frame(for: DockPlacement(edge: .top, fraction: 1), size: wide, in: narrow).minX == narrow.minX)
    }

    @Test func droppingThenPlacingRoundTrips() {
        let placement = HandleDocking.placement(droppedAt: CGPoint(x: 120, y: 300), in: screen)
        let frame = HandleDocking.frame(for: placement, size: tall, in: screen)
        #expect(placement.edge == .left)
        #expect(abs(frame.midY - 300) < 0.0001)
    }

    @Test func theCableGrowsInwardFromTheEdge() {
        let rest = CGRect(x: 100, y: 200, width: 40, height: 40)
        let right = HandleDocking.grown(rest, edge: .right, extent: 100)
        #expect(right.maxX == rest.maxX && right.width == 100)
        let left = HandleDocking.grown(rest, edge: .left, extent: 100)
        #expect(left.minX == rest.minX && left.width == 100)
        let top = HandleDocking.grown(rest, edge: .top, extent: 100)
        #expect(top.maxY == rest.maxY && top.height == 100)
        let bottom = HandleDocking.grown(rest, edge: .bottom, extent: 100)
        #expect(bottom.minY == rest.minY && bottom.height == 100)
    }

    @Test func theMenuOpensOnTheInnerSideOfEachEdge() {
        let menu = CGSize(width: 340, height: 250)
        func frame(_ edge: DockEdge) -> CGRect {
            let handle = HandleDocking.frame(
                for: DockPlacement(edge: edge, fraction: 0.5), size: edge.isVertical ? tall : wide, in: screen)
            return HandleDocking.menuFrame(anchoredTo: handle, edge: edge, size: menu, gap: 8, in: screen)
        }
        #expect(frame(.right).maxX == screen.maxX - tall.width - 8)
        #expect(frame(.left).minX == screen.minX + tall.width + 8)
        #expect(frame(.top).maxY == screen.maxY - wide.height - 8)
        #expect(frame(.bottom).minY == screen.minY + wide.height + 8)
        for edge in DockEdge.allCases { #expect(screen.contains(frame(edge))) }
    }

    @Test func theMenuIsKeptInsideTheDisplayNearACorner() {
        let handle = HandleDocking.frame(
            for: DockPlacement(edge: .top, fraction: 0), size: wide, in: screen)
        let frame = HandleDocking.menuFrame(
            anchoredTo: handle, edge: .top, size: CGSize(width: 340, height: 250), gap: 8, in: screen)
        #expect(frame.minX == screen.minX)
        #expect(screen.contains(frame))
    }
}

struct HandleSizeTests {
    @Test func theLargeSizeIsTheDefaultAndTheReference() {
        #expect(AppSettings().quickAccessSize == .large)
        #expect(HandleSize.large.scale == 1)
        #expect(HandleMetrics.large.length == 84)
    }

    @Test func eachSizeIsSmallerThanTheNext() {
        let lengths = HandleSize.allCases.map { HandleMetrics(size: $0).length }
        #expect(lengths == lengths.sorted())
        #expect(Set(lengths).count == 3)
    }

    @Test func settingsSavedBeforeTheOptionAreLarge() throws {
        let old = Data(#"{"logBufferMegabytes":50}"#.utf8)
        #expect(try JSONDecoder().decode(AppSettings.self, from: old).quickAccessSize == .large)
    }

    @Test func theChoiceSurvivesASaveAndLoad() throws {
        var settings = AppSettings()
        settings.quickAccessSize = .small
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.quickAccessSize == .small)
    }

    @Test func theCableAlwaysShowsAPastTheDotAndTheFullReachHoldsThePlug() {
        for size in HandleSize.allCases {
            let metrics = HandleMetrics(size: size)
            #expect(metrics.cableRest >= metrics.dot + metrics.tipMargin)
            #expect(metrics.cableReach >= metrics.cableRest + metrics.plugLength)
            #expect(metrics.outExtent > metrics.restExtent)
            #expect(metrics.dot >= 8)
        }
    }

    @Test func thePanelIsTallOnTheSideEdgesAndWideOnTheOthers() {
        let metrics = HandleMetrics.large
        let side = metrics.size(on: .left, extent: metrics.restExtent)
        let top = metrics.size(on: .top, extent: metrics.restExtent)
        #expect(side.height == metrics.along && side.width == metrics.restExtent)
        #expect(top.width == metrics.along && top.height == metrics.restExtent)
    }
}

struct QuickAccessVisibilityTests {
    @Test func theDefaultIsWhileARunIsActive() {
        #expect(AppSettings().quickAccess == .whileRunning)
    }

    @Test func eachOptionDecidesFromTheActiveRuns() {
        #expect(QuickAccessVisibility.whileRunning.isShown(hasActiveRun: true))
        #expect(!QuickAccessVisibility.whileRunning.isShown(hasActiveRun: false))
        #expect(QuickAccessVisibility.always.isShown(hasActiveRun: false))
        #expect(!QuickAccessVisibility.off.isShown(hasActiveRun: true))
    }

    @Test func settingsSavedBeforeTheOptionKeepTheDefaults() throws {
        let old = Data(#"{"logBufferMegabytes":50}"#.utf8)
        let settings = try JSONDecoder().decode(AppSettings.self, from: old)
        #expect(settings.quickAccess == .whileRunning)
        #expect(settings.dockPlacements.isEmpty)
    }

    @Test func theChoiceAndThePlacementsSurviveASaveAndLoad() throws {
        var settings = AppSettings()
        settings.quickAccess = .always
        settings.dockPlacements["display"] = DockPlacement(edge: .left, fraction: 0.25)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.quickAccess == .always)
        #expect(decoded.dockPlacements["display"] == DockPlacement(edge: .left, fraction: 0.25))
    }

    @Test func everyOptionHasATitle() {
        for option in QuickAccessVisibility.allCases { #expect(!option.title.isEmpty) }
    }
}

struct SVGPathTests {
    @Test func absoluteAndRelativeCommandsReachTheSamePoint() {
        let absolute = Path(svg: "M10 10 L30 10 L30 20 Z").boundingRect
        let relative = Path(svg: "m10 10 l20 0 l0 10 z").boundingRect
        #expect(absolute == relative)
        #expect(absolute == CGRect(x: 10, y: 10, width: 20, height: 10))
    }

    @Test func horizontalAndVerticalLinesAndCurvesAreRead() {
        #expect(Path(svg: "M0 0 H10 V5 h-10 Z").boundingRect == CGRect(x: 0, y: 0, width: 10, height: 5))
        let curve = Path(svg: "M0 0 c0 10 10 10 10 0").boundingRect
        #expect(curve.width == 10)
        #expect(curve.height > 0)
    }

    @Test func numbersWithoutSeparatorsAreSplit() {
        // "-.5" and "1.5.5" are two numbers each, as SVG allows.
        let path = Path(svg: "M1.5.5L-.5-.5")
        #expect(path.boundingRect == CGRect(x: -0.5, y: -0.5, width: 2, height: 1))
    }

    @Test func emptyOrBrokenDataGivesAnEmptyPathInsteadOfACrash() {
        #expect(Path(svg: "").isEmpty)
        #expect(Path(svg: "M10").isEmpty)
        #expect(Path(svg: "X 1 2").isEmpty)
    }

    @Test func theGlyphFillsItsBoxWithTheBaseAgainstTheEdge() {
        for size in HandleSize.allCases {
            let metrics = HandleMetrics(size: size)
            #expect(!CleatGlyph.parts.isEmpty)
            #expect(metrics.depth > 0 && metrics.depth < metrics.length)
            let box = CleatGlyph.parts.map { $0.path.applying(CleatGlyph.transform(metrics)).boundingRect }
                .reduce(CGRect.null) { $0.union($1) }
            #expect(abs(box.width - metrics.depth) < 0.01)
            #expect(abs(box.height - metrics.length) < 0.01)
            // Room is left around the drawing for its outline, so no tip is cut.
            #expect(abs(box.minY - metrics.inset) < 0.01)
            // The base is against the right edge: the box ends at the depth.
            #expect(abs(box.maxX - metrics.depth) < 0.01)
        }
    }
}

@MainActor
struct QuickAccessModelTests {
    private func model() -> (QuickAccessViewModel, AppEnvironment, TemporaryFolder) {
        let folder = TemporaryFolder()
        let environment = AppEnvironment(dataDirectory: folder.url)
        let model = QuickAccessViewModel(menu: environment.menu, preferences: environment.preferences)
        return (model, environment, folder)
    }

    @Test func theMenuSwitchSetsAlwaysOrOffAndShowsWhatIsOnScreen() {
        let (model, _, _) = model()
        #expect(!model.isSwitchedOn)
        model.isSwitchedOn = true
        #expect(model.preferences.quickAccess == .always)
        #expect(model.isSwitchedOn)
        model.isSwitchedOn = false
        #expect(model.preferences.quickAccess == .off)
        #expect(!model.isSwitchedOn)
    }

    @Test func switchingMapsToTheTwoExplicitChoices() {
        #expect(QuickAccessVisibility.forSwitch(on: true) == .always)
        #expect(QuickAccessVisibility.forSwitch(on: false) == .off)
    }

    @Test func withNothingRunningItIsHiddenByDefaultAndShownWhenAlways() {
        let (model, _, _) = model()
        #expect(!model.isVisible)
        model.visibilityOverride = .always
        #expect(model.isVisible)
        model.visibilityOverride = .off
        #expect(!model.isVisible)
    }

    @Test func theChoiceInSettingsDecidesWhenThereIsNoOverride() {
        let (model, environment, _) = model()
        environment.preferences.quickAccess = .always
        #expect(model.visibility == .always)
        #expect(model.isVisible)
    }

    @Test func withoutAnyRunTheMenuOffersToOpenCleat() {
        let (model, _, _) = model()
        guard case .none = model.target else {
            Issue.record("expected no target")
            return
        }
        #expect(model.status == .idle)
    }

    @Test func afterARunWithNoneActiveTheMenuActsOnTheLastOne() {
        let (model, environment, _) = model()
        environment.lastRun.remember(.init(
            projectID: UUID(), configurationID: "flutter|alpha", title: "slide · alpha",
            deviceID: nil, deviceName: "Work iPhone"))
        guard case let .last(last) = model.target else {
            Issue.record("expected the last Run")
            return
        }
        #expect(last.title == "slide · alpha")
    }

    @Test func eachPlacementIsRememberedPerDisplay() {
        let (_, environment, folder) = model()
        let preferences = environment.preferences
        #expect(preferences.placement(onDisplay: "a") == DockPlacement())
        preferences.setPlacement(DockPlacement(edge: .left, fraction: 0.2), onDisplay: "a")
        #expect(preferences.placement(onDisplay: "a").edge == .left)
        #expect(preferences.placement(onDisplay: "b") == DockPlacement())
        #expect(SettingsRepository(directory: folder.url).settings.dockPlacements["a"]?.fraction == 0.2)
    }

    @Test func theSwitchRunActionDoesNothingWithoutSeveralRuns() {
        let (model, _, _) = model()
        model.nextRun()
        guard case .none = model.target else {
            Issue.record("expected no target")
            return
        }
    }
}

@MainActor
struct QuickAccessLiveTests {
    @Test func theLastRunIsObservedSoAnOpenMenuNeverShowsAStaleOne() {
        let folder = TemporaryFolder()
        let repository = LastRunRepository(directory: folder.url)
        let changed = Mutex(false)
        withObservationTracking { _ = repository.last } onChange: { changed.withLock { $0 = true } }
        repository.remember(.init(
            projectID: UUID(), configurationID: "x", title: "simple_fit · main", deviceID: nil, deviceName: nil))
        #expect(changed.withLock { $0 })
        #expect(repository.last?.title == "simple_fit · main")
    }

    @Test func elapsedTimeReadsAsMinutesAndSecondsThenHours() {
        let now = Date(timeIntervalSince1970: 10_000)
        #expect(now.addingTimeInterval(-134).elapsedText(now: now) == "2:14")
        #expect(now.addingTimeInterval(-3_734).elapsedText(now: now) == "1:02:14")
        #expect(now.addingTimeInterval(20).elapsedText(now: now) == "0:00")
    }
}

struct LogBufferTailTests {
    private func buffer(_ texts: [String]) -> LogBuffer {
        var buffer = LogBuffer(capacity: 1_000_000)
        buffer.append(texts.map { ParsedLine(text: $0, level: nil) })
        return buffer
    }

    @Test func itKeepsTheLastLinesOldestFirst() {
        let tail = buffer((1...9).map { "line \($0)" }).tail(5)
        #expect(tail.map(\.text) == ["line 5", "line 6", "line 7", "line 8", "line 9"])
    }

    @Test func fewerLinesThanAskedGivesAllOfThem() {
        #expect(buffer(["a", "b"]).tail(5).map(\.text) == ["a", "b"])
    }

    @Test func blankLinesAreSkippedAndDoNotCountTowardsTheTotal() {
        let tail = buffer(["a", "", "  ", "b", "\t", "c"]).tail(2)
        #expect(tail.map(\.text) == ["b", "c"])
    }

    @Test func anEmptyBufferOrAZeroCountGivesNothing() {
        #expect(buffer([]).tail(5).isEmpty)
        #expect(buffer(["a"]).tail(0).isEmpty)
        #expect(buffer(["", " "]).tail(5).isEmpty)
    }
}

@MainActor
struct QuickMenuLogTests {
    @Test func withoutAnyRunThereIsNoLogToPreviewAndNoIcon() {
        let folder = TemporaryFolder()
        let environment = AppEnvironment(dataDirectory: folder.url)
        let model = QuickAccessViewModel(menu: environment.menu, preferences: environment.preferences)
        #expect(model.logPreview.isEmpty)
        #expect(model.icon == nil)
        #expect(model.projectID == nil)
    }

    @Test func aLastRunWithoutALogInThisSessionHasNothingToPreview() {
        let folder = TemporaryFolder()
        let environment = AppEnvironment(dataDirectory: folder.url)
        environment.lastRun.remember(.init(
            projectID: UUID(), configurationID: "x", title: "simple_fit · main", deviceID: nil, deviceName: nil))
        let model = QuickAccessViewModel(menu: environment.menu, preferences: environment.preferences)
        #expect(model.logPreview.isEmpty)
        #expect(model.projectID != nil)
    }
}

struct LogHistoryTests {
    @Test func aProjectFolderWithALogFileHasHistory() throws {
        let root = TemporaryFolder()
        let folder = root.url.appending(path: "simple_fit")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "line".write(to: folder.appending(path: "\(UUID().uuidString).log"), atomically: true, encoding: .utf8)
        #expect(LogFileStore.hasFiles(in: root.url.path, folder: "simple_fit"))
    }

    @Test func noFolderAnEmptyFolderOrOtherFilesMeanNoHistory() throws {
        let root = TemporaryFolder()
        #expect(!LogFileStore.hasFiles(in: root.url.path, folder: "missing"))
        let folder = root.url.appending(path: "empty")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #expect(!LogFileStore.hasFiles(in: root.url.path, folder: "empty"))
        // Only files named like Cleat names them count, so a folder with other logs is not history.
        try "x".write(to: folder.appending(path: "notes.log"), atomically: true, encoding: .utf8)
        #expect(!LogFileStore.hasFiles(in: root.url.path, folder: "empty"))
    }

    @MainActor
    @Test func withoutAProjectTheMenuHasNoLogHistory() async {
        let folder = TemporaryFolder()
        let environment = AppEnvironment(dataDirectory: folder.url)
        let model = QuickAccessViewModel(menu: environment.menu, preferences: environment.preferences)
        await model.loadLogHistory()
        #expect(!model.hasLogHistory)
    }

    @MainActor
    @Test func aLastRunOfAnUnknownProjectWithNoRunThisSessionHasNoLogHistory() async {
        let folder = TemporaryFolder()
        let environment = AppEnvironment(dataDirectory: folder.url)
        environment.lastRun.remember(.init(
            projectID: UUID(), configurationID: "x", title: "simple_fit · main", deviceID: nil, deviceName: nil))
        let model = QuickAccessViewModel(menu: environment.menu, preferences: environment.preferences)
        await model.loadLogHistory()
        #expect(!model.hasLogHistory)
    }
}

struct PointerGuardTests {
    /// The built-in display to the left of the ultrawide one, as on this Mac; y grows upward.
    private let wide = CGRect(x: 0, y: 0, width: 3440, height: 1440)
    private let left = CGRect(x: -1800, y: 80, width: 1800, height: 1169)

    @Test func insideTheDisplayThePointerIsLeftAlone() {
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1000, y: 700), screens: [wide]) == nil)
        #expect(PointerGuard.safePoint(for: CGPoint(x: 4, y: 4), screens: [wide]) == nil)
    }

    @Test func atAnOuterEdgeItIsHeldAMarginInside() {
        let margin = PointerGuard.margin
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1000, y: 0), screens: [wide]) == CGPoint(x: 1000, y: margin))
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1000, y: 1440), screens: [wide]) == CGPoint(x: 1000, y: 1440 - margin))
        #expect(PointerGuard.safePoint(for: CGPoint(x: 3440, y: 700), screens: [wide]) == CGPoint(x: 3440 - margin, y: 700))
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1, y: 700), screens: [wide]) == CGPoint(x: margin, y: 700))
    }

    @Test func aCornerIsHeldOnBothSidesSoNoHotCornerFires() {
        let margin = PointerGuard.margin
        #expect(PointerGuard.safePoint(for: CGPoint(x: 0, y: 0), screens: [wide]) == CGPoint(x: margin, y: margin))
        #expect(PointerGuard.safePoint(for: CGPoint(x: 3440, y: 1440), screens: [wide])
                == CGPoint(x: 3440 - margin, y: 1440 - margin))
    }

    @Test func aSideSharedWithAnotherDisplayCanBeCrossed() {
        // The seam at x = 0 between the two displays is not an outer edge.
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1, y: 700), screens: [wide, left]) == nil)
        #expect(PointerGuard.safePoint(for: CGPoint(x: -1, y: 700), screens: [wide, left]) == nil)
        // The bottom of the ultrawide is still an outer edge.
        #expect(PointerGuard.safePoint(for: CGPoint(x: 1000, y: 0), screens: [wide, left]) != nil)
    }

    @Test func whereTheOtherDisplayDoesNotReachTheSeamIsAnOuterEdge() {
        // Below y = 80 the left display has no pixels, so the wide display's left side is outer there.
        let safe = PointerGuard.safePoint(for: CGPoint(x: 1, y: 40), screens: [wide, left])
        #expect(safe == CGPoint(x: PointerGuard.margin, y: 40))
    }

    @Test func noDisplaysOrAPointFarOutsideDoNothing() {
        #expect(PointerGuard.safePoint(for: .zero, screens: []) == nil)
        #expect(PointerGuard.safePoint(for: CGPoint(x: 99_999, y: 99_999), screens: [wide]) == nil)
    }
}

@MainActor
struct PanelLevelTests {
    @Test func theHandleIsAboveAlwaysOnTopWindowsAndOverlays() {
        #expect(PanelLevel.handle > .floating)
        #expect(PanelLevel.handle.rawValue > Int(CGWindowLevelForKey(.overlayWindow)))
    }

    @Test func theMenuIsAboveTheHandle() {
        #expect(PanelLevel.menu > PanelLevel.handle)
    }

    @Test func theHandlePanelUsesItsLevel() {
        #expect(HandlePanel().level == PanelLevel.handle)
        #expect(QuickMenuPanel().level == PanelLevel.menu)
    }
}

import SwiftUI

/// A tab for each active or failed Run, on the petrol above the header. Past a few they scroll
/// sideways, with a button on the side that has more.
struct QuickMenuTabStripView: View {
    let model: QuickAccessViewModel
    @State private var position = ScrollPosition()
    @State private var offset: CGFloat = 0

    var body: some View {
        let runs = model.listedRuns
        let layout = RunTabLayout(count: runs.count)
        ScrollView(.horizontal) {
            HStack(spacing: LayoutSize.quickMenuTabGap) {
                ForEach(runs) { run in
                    QuickMenuTabView(
                        run: run, icon: model.icon(of: run), width: layout.tabWidth,
                        isSelected: run.id == model.shownRun?.id,
                        select: { model.select(run) },
                        rerun: { Task { await model.rerun(run) } },
                        dismiss: { model.dismiss(run) })
                    .transition(Motion.item)
                }
            }
            .padding(.horizontal, LayoutSize.quickMenuTabPadding)
            .motion(Motion.list, value: runs.map(\.id))
        }
        .scrollIndicators(.never)
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { offset = $1 }
        .overlay(alignment: .leading) {
            if layout.canScrollBack(from: offset) {
                scrollButton(forward: false, runs: runs, layout: layout)
            }
        }
        .overlay(alignment: .trailing) {
            if layout.canScrollForward(from: offset) {
                scrollButton(forward: true, runs: runs, layout: layout)
            }
        }
        .padding(.top, LayoutSize.quickMenuTabPadding)
        .background(Palette.petrol)
        .onChange(of: model.shownRun?.id, initial: true) { _, id in
            guard let index = runs.firstIndex(where: { $0.id == id }) else { return }
            position.scrollTo(x: layout.offset(revealing: index, from: offset))
        }
    }

    private func scrollButton(forward: Bool, runs: [Run], layout: RunTabLayout) -> some View {
        let hidesFailure = runs.enumerated().contains { index, run in
            run.isUndismissedFailure
                && (forward ? layout.isAhead(index, offset: offset) : layout.isBehind(index, offset: offset))
        }
        return QuickMenuTabScrollView(forward: forward, hidesFailure: hidesFailure) {
            let target = offset + (forward ? layout.step : -layout.step)
            withAnimation { position.scrollTo(x: min(max(target, 0), layout.maxOffset)) }
        }
    }
}

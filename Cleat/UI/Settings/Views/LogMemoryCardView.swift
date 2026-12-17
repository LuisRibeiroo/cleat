import SwiftUI

/// The cap of each Log Buffer: typed, or picked on a slider.
struct LogMemoryCardView: View {
    @Bindable var model: PreferencesViewModel
    /// Where the slider was dragged to, not saved yet: a smaller cap drops lines at once.
    @State private var dragged: Double?
    @State private var isDragging = false
    @FocusState private var isTyping: Bool

    private let scale = LogarithmicScale(range: AppSettings.logBufferRange)

    var body: some View {
        PaneSectionView(title: "Memory per Log Stream") {
            VStack(alignment: .leading, spacing: Spacing.small) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.tiny) {
                    TextField("Megabytes", value: megabytes, format: .number)
                        .labelsHidden()
                        .textFieldStyle(.plain)
                        .font(.largeTitle.weight(.bold))
                        .fixedSize()
                        .focused($isTyping)
                    Text("MB").foregroundStyle(.secondary)
                }
                Slider(value: position, in: 0...1) { editing in
                    isDragging = editing
                    if !editing { commit() }
                }
                .accessibilityLabel("Memory per Log Stream")
                .accessibilityValue("\(megabytes.wrappedValue) megabytes")
                HStack {
                    Text(verbatim: "\(AppSettings.logBufferRange.lowerBound) MB")
                    Spacer()
                    Text(verbatim: "\(AppSettings.logBufferRange.upperBound) MB")
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
        // Keyboard and VoiceOver move the slider without ever starting a drag.
        .task(id: dragged) {
            try? await Task.sleep(for: .milliseconds(500))
            if !Task.isCancelled, !isDragging { commit() }
        }
        // The window hands the focus to the only field: the number should not open selected.
        .onAppear { Task { isTyping = false } }
        .onDisappear(perform: commit)
    }

    private var megabytes: Binding<Int> {
        Binding(get: { dragged.map(scale.value) ?? model.bufferMegabytes },
                set: { model.bufferMegabytes = $0 })
    }

    private var position: Binding<Double> {
        Binding(get: { dragged ?? scale.position(of: model.bufferMegabytes) }, set: { dragged = $0 })
    }

    private func commit() {
        guard let dragged else { return }
        model.bufferMegabytes = scale.value(at: dragged)
        self.dragged = nil
    }
}

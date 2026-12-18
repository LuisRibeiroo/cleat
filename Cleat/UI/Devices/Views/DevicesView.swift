import SwiftUI

struct DevicesView: View {
    @Bindable var model: DevicesViewModel
    @Bindable var actions: DeviceActionsViewModel
    let newSimulator: CreateSimulatorViewModel
    let newEmulator: CreateEmulatorViewModel
    let tools: DeviceToolsViewModel

    @State private var selection: Device.ID?
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case simulator, emulator
        var id: String { rawValue }
    }

    var body: some View {
        content
            .animation(Motion.state, value: model.isEmpty)
            .background { LogoBackdropView() }
            .searchable(text: $model.searchText, placement: .toolbar, prompt: "Search Devices")
            .toolbar { toolbar }
            .task {
                sheet = LaunchOptions.current.sheet.flatMap(Sheet.init)
                await model.refresh()
            }
            .sheet(item: $sheet) { sheet in
                NavigationStack {
                    switch sheet {
                    case .simulator: NewSimulatorView(model: newSimulator)
                    case .emulator: NewEmulatorView(model: newEmulator)
                    }
                }
            }
            .confirmationDialog(
                "Are you sure?", isPresented: isConfirming, presenting: actions.confirmation
            ) { confirmation in
                Button("\(confirmation.action == .wipe ? "Wipe" : "Delete") \(confirmation.device.name)", role: .destructive) {
                    Task { await actions.confirm(confirmation) }
                }
            } message: { confirmation in
                Text(confirmation.action.warning(for: confirmation.device))
            }
    }

    private var isConfirming: Binding<Bool> {
        Binding(get: { actions.confirmation != nil }, set: { if !$0 { actions.confirmation = nil } })
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem {
            Picker("Platform", selection: $model.filter) {
                ForEach(DevicesViewModel.Filter.allCases) { filter in
                    Text("\(filter.title) \(model.count(filter))").tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .help("Show Devices of one platform")
        }
        ToolbarItemGroup {
            if model.isRefreshing {
                ProgressView().controlSize(.small)
            }
            Button("Install App…", systemImage: "square.and.arrow.down") { tools.chooseBuild() }
                .help("Install an .apk, .aab, .app or .ipa")
            Button("Connect over Wi-Fi…", systemImage: "wifi") { tools.sheet = .wireless }
                .help("Pair and connect an Android phone over Wi-Fi")
            Menu("New", systemImage: "plus") {
                Button("New Simulator…") { sheet = .simulator }
                Button("New Emulator…") { sheet = .emulator }
            }
            .help("New Simulator or Emulator")
            Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.refresh() } }
                .disabled(model.isRefreshing)
                .help("Refresh Devices")
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.isEmpty && model.failures.isEmpty {
            if model.isRefreshing {
                DeviceListSkeletonView().transition(.opacity)
            } else {
                ContentUnavailableView(
                    "No Devices",
                    systemImage: "iphone.slash",
                    description: Text("Create a Simulator or Emulator, or connect a phone, then refresh.")
                )
            }
        } else {
            list.transition(.opacity)
        }
    }

    private var list: some View {
        List(selection: $selection) {
            ForEach(model.rows) { device in
                row(device)
            }
            if !model.failures.isEmpty {
                Section("Not listed") {
                    ForEach(model.failures, id: \.self) { failure in
                        Label(failure, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            }
        }
        // No surface of its own: the logo behind it shows through.
        .scrollContentBackground(.hidden)
        .overlay {
            if model.rows.isEmpty && !model.isEmpty {
                ContentUnavailableView.search(text: model.searchText)
            }
        }
    }

    private func row(_ device: Device) -> some View {
        DeviceRowView(device: device, actions: actions, tools: tools)
            .tag(device.id)
            .contextMenu {
                Button("Copy ID") { ClipboardService.copy(device.copyableID) }
                Button("Copy Name") { ClipboardService.copy(device.name) }
            }
    }
}

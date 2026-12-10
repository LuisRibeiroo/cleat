import Observation

@MainActor
@Observable
final class CreateEmulatorViewModel {
    var name = ""
    var profile = ""
    var imageID = ""
    private(set) var profiles: [String] = []
    private(set) var images: [SystemImage] = []
    private(set) var loadError: String?
    private(set) var createError: String?
    private(set) var needsJDK = false
    private(set) var isLoading = false
    private(set) var isCreating = false

    private let service: VirtualDeviceService
    private let repository: DeviceRepository
    private let settings: SettingsRepository

    init(service: VirtualDeviceService, repository: DeviceRepository, settings: SettingsRepository) {
        self.service = service
        self.repository = repository
        self.settings = settings
    }

    /// AVD names allow letters, digits, `.`, `_` and `-`.
    var isNameValid: Bool {
        !name.isEmpty && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }
    }

    var canCreate: Bool {
        isNameValid && !profile.isEmpty && images.contains { $0.id == imageID } && !isCreating
    }

    func load() async {
        createError = nil
        needsJDK = settings.settings.path(.jdk) == nil
        guard !needsJDK else { return }
        isLoading = true
        defer { isLoading = false }
        images = settings.settings.path(.androidSDK).map { SystemImageCatalog.images(inSDK: $0) } ?? []
        imageID = images.first?.id ?? ""
        switch await service.deviceProfiles() {
        case let .success(found):
            profiles = found
            profile = Self.defaultProfile(in: found)
            loadError = images.isEmpty ? "No system image for this Mac is installed in the Android SDK." : nil
        case let .failure(error):
            loadError = error.localizedDescription
        }
    }

    /// The newest plain Pixel phone, e.g. `pixel_9`.
    static func defaultProfile(in profiles: [String]) -> String {
        let phones = profiles.filter { $0.hasPrefix("pixel_") && Int($0.dropFirst("pixel_".count)) != nil }
        return phones.max { $0.compare($1, options: .numeric) == .orderedAscending } ?? profiles.first ?? ""
    }

    /// True when the Emulator was created.
    func create() async -> Bool {
        guard canCreate, let image = images.first(where: { $0.id == imageID }) else { return false }
        isCreating = true
        defer { isCreating = false }
        if case let .failure(error) = await service.createEmulator(name: name, profile: profile, image: image) {
            createError = error.localizedDescription
            return false
        }
        name = ""
        await repository.refresh()
        return true
    }
}

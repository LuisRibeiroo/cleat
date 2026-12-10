/// An installed Android system image, e.g. `system-images;android-36;google_apis;arm64-v8a`.
struct SystemImage: Identifiable, Hashable, Sendable {
    var api: String
    var tag: String
    var abi: String

    var id: String { "system-images;\(api);\(tag);\(abi)" }
    var title: String { "\(api.replacingOccurrences(of: "android-", with: "Android API ")) · \(tag) · \(abi)" }
}

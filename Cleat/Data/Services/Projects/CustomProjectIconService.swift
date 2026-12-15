import AppKit

/// The app icons the user chose for Projects. Cleat keeps its own copy, so an icon survives
/// the original file moving or going away.
struct CustomProjectIconService: Sendable {
    /// The longest side kept. A bigger image only adds weight.
    static let maxPixels = 1024

    let directory: URL

    enum Failure: Error, LocalizedError {
        case notAnImage(String)
        case cannotSave(String)

        var errorDescription: String? {
            switch self {
            case let .notAnImage(name): "\(name) is not an image Cleat can read."
            case let .cannotSave(reason): "Could not save the icon: \(reason)"
            }
        }
    }

    func url(for project: Project) -> URL? {
        guard let name = project.customIcon else { return nil }
        let url = directory.appending(path: name)
        return FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) ? url : nil
    }

    /// Copies the image in as a PNG and returns its file name.
    func save(_ source: URL, for id: Project.ID) throws -> String {
        guard let image = NSImage(contentsOf: source), let png = Self.png(of: image) else {
            throw Failure.notAnImage(source.lastPathComponent)
        }
        let name = "\(id.uuidString).png"
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try png.write(to: directory.appending(path: name), options: .atomic)
        } catch {
            throw Failure.cannotSave(error.localizedDescription)
        }
        return name
    }

    func remove(_ project: Project) {
        guard let name = project.customIcon else { return }
        try? FileManager.default.removeItem(at: directory.appending(path: name))
    }

    /// The image as a PNG no larger than `maxPixels`, or `nil` when it has no pixels.
    private static func png(of image: NSImage) -> Data? {
        guard let rep = image.representations.max(by: { $0.pixelsWide < $1.pixelsWide }),
              rep.pixelsWide > 0, rep.pixelsHigh > 0 else { return nil }
        let scale = min(1, Double(maxPixels) / Double(max(rep.pixelsWide, rep.pixelsHigh)))
        let width = max(1, Int(Double(rep.pixelsWide) * scale)), height = max(1, Int(Double(rep.pixelsHigh) * scale))
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        rep.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
        return bitmap.representation(using: .png, properties: [:])
    }
}

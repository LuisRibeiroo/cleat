extension Array {
    /// Moves the elements at `offsets` so they sit before the element now at `destination`, as a
    /// SwiftUI list reports a drag.
    mutating func moveElements(at offsets: some Collection<Int>, to destination: Int) {
        let valid = offsets.filter(indices.contains).sorted()
        guard !valid.isEmpty, (0...count).contains(destination) else { return }
        let moved = valid.map { self[$0] }
        for offset in valid.reversed() { remove(at: offset) }
        insert(contentsOf: moved, at: destination - valid.count { $0 < destination })
    }
}

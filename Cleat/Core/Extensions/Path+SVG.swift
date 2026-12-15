import SwiftUI

extension Path {
    /// A path from the `d` attribute of an SVG `<path>`. It reads absolute and relative
    /// `M L H V C S Z`, which is all the Cleat glyph uses; anything else ends the path there.
    init(svg data: String) {
        var reader = SVGPathReader(data)
        self = reader.read()
    }
}

private struct SVGPathReader {
    private let tokens: [Token]
    private var index = 0
    private var path = Path()
    private var current = CGPoint.zero
    private var start = CGPoint.zero
    private var lastControl: CGPoint?

    private enum Token {
        case command(Character)
        case number(CGFloat)
    }

    init(_ data: String) {
        var tokens: [Token] = []
        var number = ""
        func flush() {
            if let value = Double(number) { tokens.append(.number(CGFloat(value))) }
            number = ""
        }
        for character in data {
            if character.isLetter && character != "e" {
                flush()
                tokens.append(.command(character))
            } else if character == "-" {
                if !number.isEmpty && number.last != "e" { flush() }
                number.append(character)
            } else if character == "." {
                if number.contains(".") { flush() }
                number.append(character)
            } else if character.isNumber || character == "e" {
                number.append(character)
            } else {
                flush()
            }
        }
        flush()
        self.tokens = tokens
    }

    mutating func read() -> Path {
        var command: Character = "M"
        while index < tokens.count {
            if case let .command(next) = tokens[index] {
                command = next
                index += 1
                if "Zz".contains(command) { close(); continue }
            }
            guard apply(command) else { break }
            // More numbers after a move are lines.
            if command == "M" { command = "L" } else if command == "m" { command = "l" }
        }
        return path
    }

    private mutating func number() -> CGFloat? {
        guard index < tokens.count, case let .number(value) = tokens[index] else { return nil }
        index += 1
        return value
    }

    private mutating func apply(_ command: Character) -> Bool {
        let relative = command.isLowercase
        let base = relative ? current : .zero
        switch command {
        case "M", "m":
            guard let x = number(), let y = number() else { return false }
            current = CGPoint(x: base.x + x, y: base.y + y)
            start = current
            path.move(to: current)
        case "L", "l":
            guard let x = number(), let y = number() else { return false }
            line(to: CGPoint(x: base.x + x, y: base.y + y))
        case "H", "h":
            guard let x = number() else { return false }
            line(to: CGPoint(x: base.x + x, y: current.y))
        case "V", "v":
            guard let y = number() else { return false }
            line(to: CGPoint(x: current.x, y: base.y + y))
        case "C", "c", "S", "s":
            return curve(command, base: base)
        default:
            return false
        }
        if !"CcSs".contains(command) { lastControl = nil }
        return true
    }

    private mutating func line(to point: CGPoint) {
        path.addLine(to: point)
        current = point
    }

    private mutating func curve(_ command: Character, base: CGPoint) -> Bool {
        let smooth = "Ss".contains(command)
        var values: [CGFloat] = []
        for _ in 0..<(smooth ? 4 : 6) {
            guard let value = number() else { return false }
            values.append(value)
        }
        let first: CGPoint
        if smooth {
            first = lastControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
        } else {
            first = CGPoint(x: base.x + values[0], y: base.y + values[1])
        }
        let offset = smooth ? 0 : 2
        let second = CGPoint(x: base.x + values[offset], y: base.y + values[offset + 1])
        let end = CGPoint(x: base.x + values[offset + 2], y: base.y + values[offset + 3])
        path.addCurve(to: end, control1: first, control2: second)
        lastControl = second
        current = end
        return true
    }

    private mutating func close() {
        path.closeSubpath()
        current = start
        lastControl = nil
    }
}

# Swift 6 and SwiftUI, macOS 26 minimum

The app is written in Swift 6 with SwiftUI and requires macOS 26 or later. Swift follows from reusing launchdot's core device code (ADR-0001). macOS 26 is one release behind the developer's own Mac (27.2), which gives the current SwiftUI menu bar and window APIs and the current system look without availability checks. The cost is that building the open-source code needs a recent macOS and Xcode, acceptable for a personal tool (ADR-0003).

## Considered Options

- macOS 14+ (launchdot's floor): wider reach, but more availability branches and older SwiftUI, for a tool with no distribution.

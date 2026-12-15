# Nautical visual style: petrol sidebar, sand content, adaptive tokens

The app takes the Nautical style: a solid petrol sidebar, sand content with paper cards, a petrol accent and a rope green for "active". It applies to the whole app: the window, Devices, Projects, Logs, Settings, Onboarding, sheets and the menu bar popover, so the popover and the window read as one product. The app icon keeps its metallic cleat on a petrol background.

This replaces the "native macOS utility, not a branded dashboard" direction of PRD §6. The standard SwiftUI controls, SF Symbols, system fonts and the `NavigationSplitView` stay; only color, shape and grouping are ours.

Every color is a token in `Core/Design/Palette.swift`, built with `Color(light:dark:)`, a dynamic color that resolves per appearance. Light and dark keep parity: dark derives from the same roles on near-black petrol. Views never write a hex literal (the rule of PRD §6 stands). Radii and sizes are tokens too (`Radius`, `LayoutSize`).

The popover is a `MenuBarExtra` in window style, not a native menu: cards, platform tiles and chips cannot be drawn in a menu. The cost is that the window style has no menu-tracking hook, so Devices refresh when the popover's window becomes key (`PopoverOpenObserver`), and the old menu dump for debugging became a state dump.

## Considered Options

- Keep the native look, only tint it: cheapest, but the popover stays a plain menu and the app keeps no identity.
- Other styles prototyped in Figma (Tahoe Glass, Petrol Dark, Compact Pro, Soft Cards): rejected by the developer in favor of Nautical.
- Single appearance (light only): rejected, the dark parity of PRD §6 is kept.

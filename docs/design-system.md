# Cleat design system

The rules for how Cleat looks and moves. The code is the source of truth for every value; this page says what each token is for and when to use it. Colors, shapes and grouping come from the Nautical style ([ADR-0008](adr/0008-nautical-visual-style.md)). Names follow [`CONTEXT.md`](../CONTEXT.md).

## Principles

- Native first: standard SwiftUI controls, SF Symbols and system fonts. Only color, shape, grouping and motion are ours.
- One accent. Petrol is the app's; rope green says "active".
- State is never carried by color alone: a shape and a text say it, the color repeats it.
- Light and Dark keep parity.
- Every color, font, spacing, radius, size and duration is a token or a system semantic style. A View never writes a literal.

## Tokens

All live in `Cleat/Core/Design/`.

| Token | File | What it is for |
|---|---|---|
| `Palette` | `Palette.swift` | Every color, built with `Color(light:dark:)`: surfaces (sand, paper, line, field), petrol, accent, states (good, warn, bad and their text variants), platforms, the floating Cleat |
| `StateStyle`, `StatusTone` | `StateStyle.swift` | The four states (active, pending, failed, inactive) as a fill and the text color over that fill |
| `Tint` | `StateStyle.swift` | How strongly a color washes a surface |
| `Spacing` | `LayoutSize.swift` | `tiny` 4, `small` 8, `medium` 12, `large` 20. Half steps are written `Spacing.small - 2` |
| `Radius` | `Radius.swift` | `tile`, `control`, `card`, `popover` |
| `LayoutSize` | `LayoutSize.swift` | Window, sheet, popover, tile and icon sizes |
| `Motion` | `Motion.swift` | Durations, curves and transitions. See [Motion](#motion) |

## Building blocks

Modifiers, in `UI/Shared/Extensions/`:

- `nauticalList`, `nauticalSidebar`, `nauticalSidebarRow`, `nauticalSurface`, `nauticalCard`, `nauticalChoice`: the surfaces of the style.
- `hoverHighlight`: the accent wash under the pointer, also while Cleat is not the active app.
- `onRowTap`: the whole area of a row or card does its action; buttons inside keep their own.
- `motion`, `feedbackBounce`: movement that respects Reduce Motion.
- Button styles (`ButtonStyle+Hover.swift`): every button answers the pointer, also while Cleat is not the active app. They wrap the native style, so the look stays the system's.

  | Style | Use | Hover |
  |---|---|---|
  | `.hoverBordered`, `.hoverProminent` | Actions with a bezel | The bezel lightens in Dark and darkens in Light (`Tint.hoverLift`) |
  | `.hoverBorderless` | Icon buttons with no bezel | The accent wash |
  | `.hoverPlain(in: shape)` | A card, chip or row drawn by us; pass its shape | The accent wash over `shape` |
  | `.hoverAutomatic` | A container of buttons with no explicit style | As the system draws them, lightened or darkened |

  Never write `.bordered`, `.borderedProminent`, `.borderless` or `.plain` in a View. A row that already has `hoverHighlight` keeps `.plain`. A disabled button does not answer. Buttons in a sheet's toolbar and the ones of an alert stay native.

Views used by more than one feature, in `UI/Shared/Views/`: `PaneHeaderView`, `PaneSectionView`, `PaneRowView`, `ChoiceCardView`, `PlatformTileView`, `AppIconTileView`, `StatusDotView`, `DeviceStateView`, `RunRowView`, `RunActionsView` and the banners.

Loading: a page or section is a skeleton, the final layout with placeholder data and `.redacted(reason: .placeholder)`. A `ProgressView` appears only inline, on the button or item in progress.

## Motion

Source: Apple's [Human Interface Guidelines, Motion](https://developer.apple.com/design/human-interface-guidelines/motion), read on 2026-12-18. The page has no durations, curves or springs, and no macOS rule of its own; the numbers below are Cleat's.

### What Apple asks, and how Cleat applies it

| Apple | Cleat rule |
|---|---|
| **Purpose.** Add motion purposefully, supporting the experience without overshadowing it. Gratuitous or excessive animation distracts and can make people physically uncomfortable. | Motion answers a change the person should notice: a state, a result, something arriving or leaving. No decoration, nothing that moves without a cause. |
| **Optional.** Make motion optional; it is never the only way to say something important. | Every motion repeats what a shape and a text already say. With Reduce Motion, movement is instant. See [Reduce Motion](#reduce-motion). |
| **Realistic feedback.** Motion follows gestures and expectations; what is revealed one way is dismissed the same way. | Things leave the way they came: a banner slides in from the top and out to the top, the cable grows out and goes back along the same path. |
| **Brevity and precision.** Brief, precise feedback feels lightweight. | Fades run 0.15 to 0.25 s, movement 0.2 to 0.3 s. Nothing but a waiting state repeats. |
| **Restraint for frequent interactions.** Avoid motion on UI interactions that happen often. | Switching a section, selecting a row, scrolling and the stream of log lines do not move. Hover and selection only fade. |
| **Let people cancel.** Do not make people wait for an animation to finish. | No animation blocks input. Every animation is a transition of state, so a new change interrupts and replaces it. |
| **Animated symbols.** Consider them where they make sense. | A symbol that changes state is replaced with a transition; a pending one pulses; a result bounces once. |

### Tokens

| Token | Kind | Value | Use |
|---|---|---|---|
| `Motion.hover` | fade | ease out, 0.15 s | The pointer entering or leaving a row, card or hint |
| `Motion.state` | fade | ease in-out, 0.25 s | A state, selection or tint changing in place |
| `Motion.expand` | movement | ease in-out, 0.2 s | A section of the popover opening or closing, and the popover growing with it |
| `Motion.list` | movement | snappy spring, 0.28 s, no bounce | An item entering or leaving a list, and its neighbors making room |
| `Motion.cableOut`, `Motion.cableIn` | movement | ease out 0.3 s, ease in 0.22 s | The cable of the floating Cleat |
| `Motion.pulse` | repeat | ease in-out, 0.9 s, back and forth | A pending dot breathing down to `Motion.dimmed` |
| `Motion.item` | transition | fade and scale from 0.96 | An item of a list |
| `Motion.banner` | transition | fade and slide from the top | A notice over a pane |

A spring has no bounce: Cleat is a tool, not a toy. The one place with overshoot is the tilt of the floating Cleat, which is its identity (see the Quick Access PRD).

### Where it plays

| Where | What moves | Token |
|---|---|---|
| Any row or card with `hoverHighlight`, any button with a hover style | The wash or bezel fades in and out | `hover` |
| Sidebar rows, `nauticalChoice` | The selected wash and outline fade | `state` |
| `StatusDotView` | Fades to the next color; breathes while pending | `state`, `pulse` |
| Run card band, Device row in the popover | The band, tint and title fade when the state changes | `state` |
| Run and Device state symbols | Replaced with a transition; pulse while starting, booting or shutting down | `state` |
| Run cards, Device rows, Quick menu tabs | Fade and settle in; fade and shrink out | `list`, `item` |
| Banners (leftover Runs, missing Tool Path, capture notice) | Slide in from the top, pushing the pane down | `list`, `banner` |
| Hot Reload | The button swaps with a spinner; the symbol bounces once when the result arrives; the result line fades in | `list`, `feedbackBounce` |
| Devices list | The skeleton crossfades to the list | `state` |
| Boot section of the popover | Opens and closes under its row; the chevron turns | `expand` |
| Floating Cleat | Tilts once on hover; the cable grows out and back | `cableOut`, `cableIn` |

### Reduce Motion

Two kinds of change, two rules:

- **A fade** only changes color or opacity. It plays with Reduce Motion, with `.animation(Motion.state, value:)`.
- **Movement, resizing and repetition** go through `View.motion(_:value:)`, `Motion.resolve(_:reduced:)` or `View.feedbackBounce(on:)`, which drop the animation when `accessibilityReduceMotion` is on. Symbol effects and pulses are gated the same way.

With Reduce Motion the floating Cleat still runs its cable out, with no tilt and no animation.

### Adding motion

1. Say what change the person should notice. If none, do not animate.
2. Pick the token by kind. A new curve or duration is a new token in `Motion.swift`, with a line here; a View never writes `.easeIn(duration:)`.
3. Is it a fade or movement? Movement goes through `motion`, never a bare `.animation` or `withAnimation`.
4. Check the frequency. If the person does it many times a day, use a fade or nothing.
5. Check that a second change interrupts the first without a jump, and that nothing waits on it.
6. Turn Reduce Motion on (System Settings › Accessibility › Display) and look again.

Haptics and sound are the other ways Apple names to supplement motion. Cleat uses neither yet.

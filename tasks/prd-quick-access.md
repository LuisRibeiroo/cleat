# PRD: Quick Access (floating Cleat)

Status: built (first version). Decisions are settled; see section 7 for what was checked and what was not.
Design: Figma file, page "Floating Cleat" (https://www.figma.com/design/o2NaDPEEYs3EIgtUqvJ5aT).

## 1. What and why

A small flat Cleat icon that stays pinned to a screen edge, over every app, so the commands of the app being worked on are one click away without bringing Cleat forward. Clicking it opens a quick menu. The menu bar item stays; this complements it for the moments when the editor or the Simulator is full screen or the menu bar is far away.

## 2. Behavior

- **Handle:** a flat 2D Cleat (no depth, no gradient), with its base against the screen edge, as if it held on to it: turned a quarter counter-clockwise on the right edge, clockwise on the left. The body is petrol, the rope green (like the cable), with a white outline under the fills so it reads over light and dark windows; the box leaves room for the outline, so no tip is cut. 84 pt along the edge. It can sit on any of the four edges of the display. It is drawn for the right edge and turned for the others: on the top edge it hangs upside down with the cable running down, on the bottom edge it stands upright with the cable running up. It can be dragged along the edge and to another one; it snaps to the nearest edge on release (a tie goes right, left, top, bottom) and remembers its place per display, as an edge and how far along it. The menu opens on the inner side of the handle, centered on it.
- **Hover:** the Cleat tilts once about its base (-9° then +6° then rest, 0.45 s), and the green USB cable that leaves it grows outward from the Cleat toward the window (the panel is already wide, with the cable still at rest, when the growth starts), and goes back into it on exit, from a stub of about 28 pt to 78 pt. The status dot sits on the cable, with a margin past it so its ring and the shadow are not cut, and a USB-C plug seen from above slides out in front of it: a dark overmold and a collar at the tip, both with the white outline of the Cleat so they read over dark windows. Nothing else moves. With Reduce Motion: the cable still runs out, with no tilt and no animation.
- **Never subject to the system's edge behavior:** while the handle is dragged, the pointer is held 4 pt inside every outer edge of the displays (a side shared with another display can still be crossed), and the panel follows the pointer, so the Dock set to auto-hide never slides in and no hot corner fires because of the handle. The panels also opt out of window tiling (`fullScreenDisallowsTiling`), whatever the system setting is. The logic is `PointerGuard`, a pure function with a full unit test.
- **Always in front:** the handle sits at the window level just above the overlay level (`PanelLevel.handle`), and the quick menu one above it. At `.floating`, shared with other apps' always-on-top windows (Simulator's "Keep on top", previews), whichever was ordered front last won, and the handle ended up behind them and could not be clicked. Checked with a second app's always-on-top window over the handle (covered before, in front and clickable after) and with another app's full-screen Space (still visible).
- **Click:** opens the quick menu beside the handle, on the inside edge. Esc or a click elsewhere closes it. A click on an action runs it and keeps the menu open for Hot Reload and Hot Restart, and closes it for the others.
- **Status:** a dot on the tip of the cable, so it travels with it when the cable runs out: green while a Run is running, amber while starting, red while a failure is not dismissed, gray otherwise.

### Quick menu target

1. The Run of the shown tab: active, or failed and not dismissed. By default the newest active one, else the newest failure. Its header shows the app, the Run Configuration and the Device, the state and how long it has been up.
2. Otherwise the last Run (from the Last Run record): "Run again" and "Show Log".
3. Otherwise nothing ran yet: "Open Cleat" and "Add a Project".

| Target | Actions |
|---|---|
| Active Flutter Run | Hot Reload, Hot Restart, Stop, Show Log |
| Active command Run | Stop, Show Log |
| Failed Run, not dismissed | Show Log, Run again, Dismiss |
| Last Run, ended | Run again, Show Log |
| None | Open Cleat |

**Tabs:** with more than one Run that is active or failed, a strip above the header has a tab for each: app icon, app, Device (the Run Configuration when there is none) and state. Up to three share the width; more scroll sideways, with a button on each side that has more.

- A failed Run's tab stays until **Dismiss** or **Run again**. Looking at its log does not remove it.
- A failed tab is red, with a "!" on its icon and a button to dismiss it; with the pointer over it, **Run again** too, without switching to it. A dot on a scroll button says a failed tab is out of view that way.
- **Run again** restarts that Run in the same tab. **Dismiss** removes the tab only, and the log stays in the window. When the shown tab goes, the one before it takes its place.
- An open menu keeps its tab: a Run failing or starting does not switch it away.

**Header icon:** the Project's app icon when it has one (the detected one, or the one the user chose), else the Cleat.

**Log:** when the Run the menu is about has log lines (the active Run, the failed one, or the last one while this session still holds its Log Stream), the menu shows its last 5 lines in place of the Show Log button, on a card of fixed height so the menu does not jump as lines arrive; blank lines are skipped; errors and warnings carry a symbol. With the pointer over the card, a "Show full log" button appears over it, and a click anywhere on the card opens the full log in the window. With no lines to show but a log in the Project's history (a Run of it in this session, or a Log File in its folder), Show Log is a full-width button. With no log in the history at all, there is no Show Log button.

Always at the bottom: Open Cleat, Settings…. Reload shows its result ("Reloaded in 0.4 s") on the row, as in the menu bar popover.

## 3. Visibility

Settings › Floating Cleat: **While a Run is active** (the default; a failed Run counts until dismissed), **Always**, **Off**. Next to it, **Size**: Small (0.6), Medium (0.8) and Large (1, the original size, the default); the cleat, cable, plug and dot scale together. By default it is on screen only while a Run is starting or running, so it never sits there for nothing; when the last Run ends, and no failure is left to dismiss, it goes away, and the last Run is then reached from the menu bar popover.

The **Floating Cleat** switch of the menu bar popover is on when the mode is **Always**. Turning it off goes back to the mode saved before Always, **While a Run is active** or **Off**.

It shows on the **active display only**, the one with the window that has the focus, and follows it when the focus changes displays (checked once a second, and when the displays change). The menu stays on the display where it was opened.

## 4. Strategy

- **Window:** an `NSPanel`, borderless and non-activating (`.nonactivatingPanel`), level `.floating`, `collectionBehavior` of `canJoinAllSpaces`, `fullScreenAuxiliary`, `stationary`, `ignoresCycle`, `hidesOnDeactivate = false`. Non-activating matters: a click must not take focus from the editor or the Simulator.
- **Content:** SwiftUI in an `NSHostingView`; the pointer (hover, click, drag) is read by an `NSTrackingArea` with `.activeAlways`, since SwiftUI's hover only reports while the app is active, which Cleat rarely is. The panel is as large as the Cleat and its cable stub at rest, and grows toward the window while the cable is out, so it never covers more of the screen than it draws. The handle and the menu are two small views (one per file); the menu is a second panel anchored to the handle, not an `NSPopover`, so it also works while another app is active.
- **State:** a `QuickAccessViewModel` derived from the existing `MenuViewModel` and `RunsViewModel`. It picks the target (section 2) and exposes the actions; the actions call the commands that exist (`Run.reload`, stop, show log, `runAgain`). No new Run logic.
- **Docking:** a pure function from a drop point and the display's visible frame to an edge and a vertical fraction. It is the part with a full unit test. Position is saved in settings as edge plus fraction, per display. A change of displays re-places the handle.
- **Tokens:** Nautical (ADR-0008): petrol tab, sand menu, `StateStyle` for the dot. The glyph is a vector asset from `assets/statusbar-icon-a.svg`, flat, drawn in the tab's ink color with the rope in the "good" green.
- **Debug (DEBUG builds):** `--quick-access=always|running|off` forces the setting without saving it; `--quick-access-state=hover|menu|menu-tab-hover|pulse` shows the handle with the cable out, the menu open (with failed tabs as under the pointer), or the cable going out and back every 3 s, with no pointer; `--tool=begin:<folder>` adds a folder as a Project and starts its first Run Configuration that needs no Device (`beginall` starts every one); `--fullscreen-test=<folder>` is the check of section 7.

## 5. Out of scope for now

A global keyboard shortcut, per-Project handles, and showing logs inside the menu.

## 6. Tests

Full: docking function (edges, bounds, small and many displays). Smoke: target selection (active, failed, last, none), the visibility setting, the action list per target, and the tabs (kept until dismissed, run again in place, scrolling).

## 7. Checks and open points

- **Full-screen test (macOS 26, built-in and ultrawide displays):** with Cleat's own window in full screen, the handle and the menu stay on screen over it. The window server lists both as on screen, and a capture of that screen region shows them above the full-screen window. Run it with `--open-window --quick-access=always --quick-access-state=menu --fullscreen-test=<folder>`, then run `open` on the app so it takes focus (macOS does not let an app take focus by itself).
- **Not checked:** the same over another app's full-screen Space (an editor, the Simulator), since only Cleat's own window was put in full screen. The mechanism is the same (`canJoinAllSpaces` with `fullScreenAuxiliary`), so it is expected to hold, but it is not proven.
- **Not checked by eye:** Hot Reload and Hot Restart in the menu (they show only for a Flutter Run); the Run in the check was a command Run.
- **Open:** a global keyboard shortcut to open the menu.

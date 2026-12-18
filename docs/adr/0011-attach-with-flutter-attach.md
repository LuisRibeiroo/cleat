# Attach is `flutter attach`, for Flutter only

A Run Configuration can attach to an app that is already running (CONTEXT.md, Attach). Only Flutter has one: `flutter attach --machine` speaks the same protocol as `flutter run --machine`, so hot reload, hot restart and logs reuse the Flutter daemon of the Run. Android and iOS native apps have no equivalent without a debugger (ADR-0005) or without reading the iPhone system log (ADR-0002), so they stay out.

Checked with a macOS app started by `flutter run` and detached with `d`:

- `flutter attach --machine` emits `app.start` (`launchMode: attach`), `app.started`, and answers `app.restart` for both reload and restart.
- On iOS and Android it finds the app on the Device; on macOS and web it needs `--debug-url`.
- SIGTERM to `flutter attach`, which is how a Run stops, leaves the app running. `app.detach` does the same and is not needed.

## Consequences

- Each derived Flutter Run Configuration also offers `<name> · attach` (the Mode "Attach" in the composer), in debug only; the editor's own entries attach only when their `request` says so.
- Stopping an attached Run is detaching, and the buttons say so. Restart is Reattach. Only one attach per app is offered: no "Start New Run".
- With no app running, `flutter attach` waits for one and the Run stays `starting`, with its message in the Log Stream.

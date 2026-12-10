# New app, reusing only launchdot's core device code

We build a new app instead of forking launchdot. Both now run apps and manage devices, but this app differs in shape: a menu bar app with one management view instead of a screen-edge dot, logs as a first-class feature, and Run Configurations imported from the editor's launch and task files. We take only launchdot's core device code (tool wrappers and parsers for simctl, adb, avdmanager, devicectl) under its MIT license and write every feature of our own from scratch. Credit to launchdot is added in a later release.

## Considered Options

- Fork launchdot: rejected, it would mean adapting its dot UI, configuration format and performance tooling to a different product instead of designing ours.
- Contribute to launchdot: rejected, the user wants their own app with its own design.

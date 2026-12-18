# Editor launch configurations are translated into commands, not debugged

`.vscode/launch.json` entries are debugger configurations meant for language debug adapters. We do not run debug adapters or speak the Debug Adapter Protocol. Instead each entry whose `type` we know is translated into the plain command it would start, and becomes a Run Configuration. Debugging (breakpoints, stepping, variables) would turn a simple menu bar manager into a small IDE.

## Translation

| `type` | Command |
|---|---|
| `dart` | `flutter run` with `program` (as `-t`), `args`, `toolArgs`, `flutterMode`, `deviceId`, `env`, `cwd` |
| `node`, `pwa-node` | `runtimeExecutable` + `runtimeArgs` + `program` + `args` |
| `python`, `debugpy` | interpreter + `program` or `-m module` + `args` |

- `preLaunchTask` runs its `tasks.json` task first.
- `${workspaceFolder}`, `${env:NAME}` and `osx` overrides are resolved.
- `dart` entries with `request: attach` become `flutter attach` (ADR-0011); `vmServiceUri` is passed as `--debug-url`, and the Dart extension's `${command:dart.promptForVmService}` is left out so Flutter finds the app itself.
- Entries with any other `request: attach`, `${command:…}` / `${input:…}` variables, unknown `type`s, and `compounds` are shown as not runnable, with the reason. They are never silently dropped.

## Consequences

- No breakpoints from this app. Flutter hot reload and hot restart still work, because `flutter run` provides them without a debugger.
- Supporting a new `type` means adding a translation, not an adapter.

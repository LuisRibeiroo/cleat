---
name: cleat
description: Run an app on a Device with the `cleat` command and read its logs. Use to run or restart an app on an iPhone, Simulator, Android phone or Emulator, to read, follow or wait on its logs, to hot reload a Flutter app, to stop a Run, to set up a project so its agents use Cleat (`/cleat init`), and when `cleat` exits with code 10 (handoff).
---

`cleat` asks the running Cleat app to do the work, so the app owns every Run. `cleat --help` and `cleat <command> --help` list the commands, options and exit codes; read them instead of guessing.

1. **Doctor.** Run `cleat doctor` in the project folder. Done when every required check is `ok`; on exit code `10`, go to step 4.
2. **Run.** Pick the Run Configuration (`cleat configs`) and the Device (`cleat devices --ready`), then `cleat run --config <name> --device <id|name|last>`. Add `--boot` for a shut-down Simulator or Emulator. Done when the answer shows state `running` and a Run id. A failed Run exits `1` with its reason and the `next:` command that reads its logs; use `--grep` for output that has no level.
3. **Read.** Use `cleat logs <run> --wait-for '<regex>' --timeout 60` to wait for a line the task needs, `cleat logs <run> --follow` to stream, `cleat logs <run> -n 100` for the last lines. Done when the line the task needs is seen. For the full history, search the `logFile` path of the answer: the Log Buffer keeps only the latest lines.
4. **Hand back.** On exit code `10` (a **handoff**), return its `NEEDS USER:` text to the user verbatim, run `cleat open <screen>` if it names one, and wait. After the user says it is done, run the command in its `then:` line.

Facts `--help` cannot say:

- A first build can take minutes. `cleat run` waits 300 s (`--timeout` changes it); exit `5` means the Run is still starting and keeps going, so poll `cleat status <run>` until `running`.
- When `cleat` is not found, it is not linked yet: hand back to the user to press Install in Cleat › Settings › Command line (that screen also shows the full path to call).
- A Run belongs to the app and ends when Cleat quits; closing the command leaves it running.
- A Project may have several Worktrees (`git worktree`). The folder you run in picks its Worktree, even outside the Project folder; `--worktree <branch|folder>` on `run` and `configs` chooses one.
- Running the same Run Configuration on the same Device from the same Worktree restarts its Run; `--new` starts another next to it. A restart gives the Run a new id.
- Hot reload (`cleat reload <run>`, `--full` for hot restart) works only on a Flutter Run that is running; other Runs use `cleat restart`.
- To use a Flutter app that is already running, run the configuration named `<name> · attach` (`cleat configs`): it hot reloads and reads logs like any Flutter Run. `cleat stop` detaches and leaves the app running; the Run stays `starting` until an app is found.
- Lines carry no time, and plain command output has no level: filter those with `--grep`.

## `init`: set up a project for agents

Asked to set Cleat up in a project, or invoked with `init`: run `cleat init` in the project folder and follow the instructions it prints. Ask the user where the guide goes before creating or editing a file, and keep what is already there. Done when `cleat init` answers that the project is already set up.

# PRD: Command line for agents (`cleat`)

Status: decisions settled (section 10), ADR-0009 written; built (section 8); what differs from the first draft is noted in section 11. It reverses a v1 non-goal ("CLI or MCP server for agents", prd-cleat-v1.md section 5).

## 1. What and why

A `cleat` command that an agent running in a terminal can find, call and read, to do what the user does in the window: pick an app (Project), a Run Configuration and a Device, start it, and read its logs, live when needed. The app stays the owner of Runs and Log Streams (ADR-0006); the command is a client of the running app.

An agent that cannot finish a step because only the UI can (a macOS prompt, a trust dialog on the phone, a Tool Path) must say so in a form it can hand back to the user (a **handoff**, section 7).

## 2. Items we need (main list)

| # | Item | Gist |
|---|---|---|
| 1 | Find the command | One binary, one pointer, `cleat --help` as the source of truth |
| 2 | Reach the app | A local socket; the command launches Cleat when it is not running |
| 3 | Choose the app | `--project` by name, id or path; the working folder by default |
| 4 | Choose the kind of Run | `--config`; `cleat configs` lists them with what each needs |
| 5 | Choose the Device | `--device` by id, name or `last`; `cleat devices`, most recently used first |
| 6 | Start, restart, stop, reload | `run`, `restart`, `stop`, `reload` |
| 7 | Logs, with a quick link | A path and a ready command in every answer; `logs`, `--follow`, `--wait-for` |
| 8 | Output an agent can parse | `--json`, NDJSON streams, exit codes |
| 9 | Handoff to the UI | A fixed shape, one exit code, `cleat open` to bring the screen up |
| 10 | Agent-facing documents | A pointer line, a skill, no copy of `--help` |

## 3. Decision to settle: how the command talks to Cleat

Runs are child processes of the app and the Log Buffer lives in it (ADR-0006), so the command must ask the running app instead of starting its own Runs.

| Option | Streams logs | Gets answers | Notes |
|---|---|---|---|
| **Unix domain socket in Application Support, JSON lines** (recommended) | yes | yes | Plain POSIX or Network.framework, no dependency. User-only permissions (0600). Local only. |
| Standalone command reusing the app's code | yes | yes | Two owners of the same Devices and processes; a Run would die with the command or outlive the app. Breaks ADR-0006. |
| URL scheme or AppleScript | no | no | Cannot return a Run id or stream. |
| XPC service | yes | yes | Needs a registered service for a client that is not an app bundle; more machinery for the same result. |

ADR-0009 records the choice and replaces the v1 non-goal. The app side is a small server in the `Data` layer that calls the same view models and repositories the UI calls, so the window and the command can never disagree.

Dependency for argument parsing (CLAUDE.md asks for alternatives): **swift-argument-parser** (Apple, generates `--help` and shell completions, one source of truth for the docs); hand-written parsing (no dependency, but `--help` is written and kept by hand); a third-party parser (less maintained). Recommended: swift-argument-parser, in the command's target only, not in the app.

## 4. The commands

Names follow CONTEXT.md: Project, Run Configuration, Run, Device, Log Stream, Log File.

### 4.1 Find it (item 1)

- The binary is built into the app bundle (`Cleat.app/Contents/Helpers/cleat`). **Settings › Command line** has one button, "Install", that links it to `~/.local/bin/cleat` (no administrator password), and says plainly if that folder is not on `PATH`. The same screen shows the full path to call when it is not linked.
- `cleat doctor` is the agent's first call. It checks, and prints for each: the app is reachable, the Tool Paths are set, the working folder is a Project, at least one Device is listed. Each failed check carries its fix or a handoff.
- `cleat --help` and `cleat <command> --help` are complete and carry one example each. They are the only list of commands; no other document repeats it.

### 4.2 Reach the app (item 2)

- The command connects to the socket; if the app is not running it opens it in the menu bar only, with no window (`open -a Cleat`, Q3 settled), and waits up to 15 s. `--no-launch` turns this off and fails with exit code 3 instead.
- A busy or hung app gives exit code 3 after a timeout, with the path of the socket in the message.

### 4.3 Choose the app (item 3)

- `cleat projects` lists Projects: id, name, path, stacks.
- `--project <name|id|path>` on every command that needs one. Without it, the Project whose folder contains the working folder; with none, exit code 2 listing the Projects.
- `--worktree <branch|folder>` on `configs` and `run`: which Worktree of the Project to run from (US-036 of `prd-cleat-v1.md`). Without it, the Worktree that holds the working folder, wherever it is on disk, else the folder added. An unknown one is exit code 2 listing the Worktrees.
- `cleat projects add <path>` adds a Project (Q1, settled: allowed). The user handing the agent the folder is the explicit act. It answers with the Project's id, name and stacks, and a path that is not a folder is exit code 2.

### 4.4 Choose the kind of Run (item 4)

- `cleat configs [--project]` lists the Run Configurations of the Project: id, name, source (`stack`, `tasks`, `launch`), kind (`flutter`, `android`, `ios`, `command`, `tasksOnly`), Flutter mode (`debug`, `profile`, `release`), `needsDevice`, and `unavailableReason` when it cannot run (ADR-0005: listed, never dropped).
- `--config <name|id>`. With one runnable Run Configuration it is the default; with several and no flag, exit code 2 listing them. Choosing one that cannot run gives its `unavailableReason`.
- Later, not in the first version: `--mode`, `--flavor`, `--target` for Flutter, and extra arguments after `--`.

### 4.5 Choose the Device (item 5)

- `cleat devices [--platform ios|android] [--kind physical|simulator|emulator] [--ready]` lists Devices in the same order as the window: most recently used for a Run first (the order of `device-usage.json`).
- `--device <id|name|last>`: an id, a name (an unambiguous match), or `last` for the Device last chosen for that Run Configuration. Not needed when `needsDevice` is false; when it is true and the flag is missing, exit code 2 listing the compatible ready Devices.
- A Virtual Device that is shut down: `--boot` boots it first and waits. A Physical Device that is offline, locked, unauthorized or untrusted is a handoff (section 7).
- Creating a Simulator or Emulator, and Wi-Fi pairing, stay in the UI for the first version (handoff).

### 4.6 Start, restart, stop, reload (item 6)

- `cleat run [--project] [--config] [--device] [--new] [--wait ready|started|none]`. Starting a Run Configuration that already has a Run on the same Device restarts it (CONTEXT.md); `--new` starts one alongside. `--wait ready` (default) returns when the Run is up (Flutter: the app is running; Android and iOS: installed and launched; command: started) or failed; `--wait none` returns at once.
- The answer has the Run's id, state, Project, Run Configuration, Device, `logFile` and `logs` (the command to read it) so the next step needs no lookup (item 7).
- `cleat runs` and `cleat status [run]`: the active Runs and the last one, with state and time up. `latest` is accepted wherever a Run id is.
- `cleat stop <run|--all>`, `cleat restart <run>`, `cleat reload <run> [--full]` (Flutter hot reload, or hot restart with `--full`; a Run that cannot reload says so with exit code 4).
- Closing the command never stops a Run; quitting the app does (ADR-0006), and the documents say so.

### 4.7 Logs, with a quick link (item 7)

- Every answer that names a Run carries `logFile` (the path of its Log File, written as lines arrive, so any tool can `tail -f` it) and `logs` (the exact command to read it). That is the quick link.
- `cleat logs [run] [-n 200] [--level error|warning|info] [--grep <regex>] [--since 5m]` prints the last lines from the Log Buffer. If lines were dropped by the cap it says `truncated` and the number dropped, and points at the Log File for all of it.
- `cleat logs <run> --follow` is the stream: the last `-n` lines, then each new line as it arrives, until the Run ends. It ends with one final record (`run-ended`, state, exit code) and exits with the Run's own result. `--format ndjson` gives one object per line (`time`, `level`, `text`, `source`); `--format text` is the default.
- `cleat logs <run> --wait-for <regex> [--timeout 120s]` waits for a line, and exits 0 on the match, 5 on the timeout, 6 if the Run ended first. An agent waits on "Reloaded" or "Syncing files" instead of polling.
- `cleat logs --path <run>` prints only the Log File path.
- Logs of a Device with no Run (Flutter's log command, logcat, the simulator stream): `cleat logs --device <id> [--app <id>]`, same flags. Later (Q4, settled), not in the first versions.

## 5. Output an agent can parse (item 8)

- A terminal gets plain text; `--json` gives one JSON object with stable keys; streams use `--format ndjson`. Every object has `ok`, and on failure `error.code`, `error.message` and `next` (the command to try).
- Exit codes: `0` done; `1` failed (the Run, or the operation); `2` usage, with the options listed; `3` the app cannot be reached; `4` not possible for this Run or Device (for example reload on a non-Flutter Run); `5` timeout; `6` the Run ended before the wait finished; `10` handoff.
- stdout carries the data and nothing else; messages for the user go to stderr.

## 6. What only the UI can do, and the handoff (item 9)

A **handoff** is the answer that says: the next step belongs to the user, here is where and why, and the command to run afterwards. The command exits with `10` and prints:

```json
{"ok": false, "handoff": {
  "needs": "user",
  "where": "Cleat › Settings › Tool Paths",
  "why": "adb is not set",
  "then": "cleat run --project app --config main --device last"}}
```

In text mode the first line starts with `NEEDS USER:`. `cleat open <devices|projects|logs|settings|onboarding>` brings that screen forward so the user lands on it; the handoff carries the exact `cleat open` call.

What is UI-only in the first version, each one answered with a handoff:

| Case | Where | Why |
|---|---|---|
| First launch, Tool Paths unset or wrong | Onboarding, Settings › Tool Paths | The user confirms the tools it will run (ADR-0004) |
| macOS permission prompts (Local Network, files) | The system dialog | Only the user can answer |
| Physical iPhone: trust, unlock, Developer Mode | The phone | Only the user can answer |
| Android: accept the USB debugging prompt; Wi-Fi pairing code | The phone, Devices › Connect over Wi-Fi | Only the user can answer |
| Create a Simulator or Emulator | Devices › New Simulator / New Emulator | Not in the first version |
| Runs left by a previous instance | The prompt at launch | A choice to stop them (ADR-0006) |
| Quit with active Runs | The quit confirmation | The command never quits the app |
| Project's app icon, Settings (size, visibility, theme) | Settings | Not in the first version |

## 7. Agent-facing documents (item 10)

Written by the rules of `writing-for-agents`:

- **Pointer in `AGENTS.md`**, one line that names the material and its triggers: `cleat`: run an app, pick its Device, read its logs, reload; start with `cleat doctor`. No command list there: `--help` is the environment's own source of truth, and a copy would go stale.
- **A model-invoked skill `cleat`** (the agent must reach it on its own). Its description carries the distinct branches: run an app on a Device, read or follow logs, reload or restart, stop, and what to do at a handoff. Its body is steps, each ending on a completion criterion that can be checked:
  1. Doctor: `cleat doctor` prints every check green, or a handoff is returned to the user.
  2. Run: `cleat run` returns a Run id with state `running`, or its error is read from the logs.
  3. Read: the line the task needs is seen with `cleat logs --wait-for`, or the Log File is searched.
  4. Hand back: on exit code `10`, return the handoff text to the user verbatim and wait.
- The skill states what to do, in positive terms ("return the handoff to the user"), and defines **handoff** once, as a leading word reused in the command output, the doc and the code.
- It carries only what `--help` cannot say: Runs belong to the app and end when it quits; one Run per Run Configuration and Device unless `--new`; the Log File is the full history, the Log Buffer only the latest lines.

## 8. Build plan

1. **Done.** The server in the app and `doctor`, `projects` (+`add`), `configs`, `devices`, `runs` (alias `status`), with the output and exit-code contract (items 1 to 5, 8). The handoff already comes out of `doctor` (exit 10); `cleat open` and the Settings install button are phase 4.
2. **Done.** `run`, `restart`, `stop`, `reload` (item 6).
3. **Done.** `logs`, `--follow`, `--wait-for`, `--path` (item 7).
4. **Done.** Handoff, `open`, the install button in Settings › Command line, the pointer in `AGENTS.md` and the skill `.claude/skills/cleat` (items 9, 10).

## 9. Tests

- Full tests for the contract: argument parsing, exit codes, JSON keys, the `run-ended` record, `--wait-for` match, timeout and early end, handoff shape. These are the parts agents depend on.
- Server tests against the real view models with fake tools (the existing run harness), including a stream that ends and a Run that fails.
- Smoke test of the built binary: `cleat --help`, and `cleat doctor` with the app not running and `--no-launch`.

## 10. Decisions (the open questions, settled)

- **Q1** `cleat projects add <path>` adds a Project.
- **Q2** The command is installed at `~/.local/bin/cleat`, which needs no administrator password.
- **Q3** `cleat run` opens a closed app in the menu bar only, with no window.
- **Q4** Logs of a Device with no Run come later.
- **Q5** An MCP server on top of the same socket goes to `docs/notes/future.md`. The socket protocol keeps its requests and answers as plain JSON so such a server can be a thin layer.

## 11. What the build changed from this draft

- **`--wait`** is `ready` (default) or `none`. `started` was dropped: no tool tells "spawned" apart from "starting" in a way an agent can use.
- **Lines carry no time** (the Log Buffer keeps none), so `--since` and the `time` field of ndjson are not offered. A stream record is `{"event":"line","id","level","text"}`; the last one is `{"event":"run-ended","run":{…}}`, with the Run's result as `exit`.
- **`--wait-for`** tests only lines that arrive after the call; `--from-start` also tests the lines already in the buffer.
- **`--level`** keeps lines that have a level at or above it. Plain command output has none, so it needs `--grep`.
- **Log File:** it is off by default in the app ("Write to file"); a Run started by the command line turns it on, so `logFile` is always in the answer. The file follows the app's Log Files folder and retention.
- **`--device`** is matched among the Devices the Run Configuration supports: id, exact name, or a part of the name that names one Device. A Physical Device that is not ready is a handoff (`then` repeats the `cleat run` call); a shut-down Virtual Device needs `--boot`.
- **`--timeout`** is the wait of the command: 300 s for `run` and `restart`, 120 s for `--wait-for`, 60 s for the rest. The Run keeps going when the wait ends (exit 5).
- **`cleat open onboarding`** shows the window; the first-run setup appears there until the Tool Paths are confirmed.
- **Socket path:** `<data folder>/agent.sock`, or a short name in `/tmp` when the folder would not fit the 103 bytes of a socket path. `CLEAT_SOCKET` or `--socket` points the command at another one.
- **`configs` and `run` wait at most 20 s** for the slow detections (Xcode schemes, Gradle variants). They go on in the background and are saved; the answer says the list may be incomplete (`complete: false`) and to ask again. A second call does not start a second detection.
- **One Cleat per data folder:** a second one finds the socket answering and does not take it over; the command keeps talking to the first.

## 12. `init`: set a project up for agents

`cleat init [folder]` (folder: the nearest one with a `.git`) makes the agents of a project run it and validate it in the logs through Cleat. It replaces, for the generated guide only, the rule of section 7 that no document lists the commands: a test keeps the list complete.

- **Guide:** flow (doctor, run, logs, handoff), every command, what only the window does, and the limits. It goes in a separate `CLEAT.md` or inside a context file; the other context files get a short rule that links to it. The user is always asked which, unless a guide is already there.
- **Context files:** `AGENTS.md`, `CLAUDE.md`, `.claude/CLAUDE.md`, `GEMINI.md`, `.github/copilot-instructions.md`, `.cursorrules`, `.cursor/rules/`, `.windsurfrules`, `.clinerules`, in any case. With none, `AGENTS.md` and a `CLAUDE.md` link to it. A link is edited once and stays a link; one that leaves the project is left alone.
- **Who writes (ADR-0012):** a person at a terminal is asked, and the command writes (`--separate`, `--inline [--file]`, `--update`, `--dry-run`); it also adds the folder as a Project. Inside an LLM agent it writes nothing and prints instructions.
- **Running it again** keeps what is there and adds only what is missing. `--update` replaces only what is between the markers.
- **Old run instructions** (`flutter run`, `xcodebuild`, `adb logcat`…) are pointed out by file and line, never rewritten by the command.
- **Window:** Project header › "Set Up Agents…" opens Claude Code (`/cleat init`) or Gemini CLI in a terminal, or copies the request.
- **Skill:** ships inside the app; "Set Up Agents…" and Settings › Command line › Install link it into Claude Code's folder when no `cleat` skill is there.

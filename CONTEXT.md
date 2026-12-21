# Cleat

A personal macOS menu bar app to open, manage and connect Android and iOS devices, simulators and emulators, to start and stop app runs from projects, and to stream their logs.

## Language

### Devices

**Device**:
One thing the user can pick as a target, as seen by one tool through one connection. The same handset connected over USB and over Wi-Fi is two Devices; both are shown and the user picks.
_Avoid_: Target, handset (when meaning the entry)

**Physical Device**:
A real phone or tablet attached over USB or the network.
_Avoid_: Real device, hardware

**Simulator**:
An iOS virtual device managed by Xcode's simulator tooling.
_Avoid_: iOS emulator

**Emulator**:
An Android virtual device (an AVD) run by the Android emulator.
_Avoid_: Android simulator, AVD (in UI)

**Connection**:
How a Physical Device is currently reached: USB or Wi-Fi. Each Connection yields its own Device.
_Avoid_: Link, transport

**Pairing**:
The one-time trust step between the Mac and a Physical Device that must happen before a Wi-Fi Connection works.
_Avoid_: Authorization, registration

**Virtual Device**:
Umbrella for Simulator and Emulator, used only when a statement holds for both.
_Avoid_: VM, sim

### Projects and runs

**Project**:
A folder on disk the user explicitly adds, by selecting or dropping it, so its apps can be run from the app.
_Avoid_: Workspace, repo

**Stack**:
The kind of app a Project holds, recognized from its files, such as Flutter, native Android or native iOS.
_Avoid_: Framework, platform, tech

**Run Configuration**:
A named recipe for starting something in a Project, either derived from its Stack or imported from the editor's launch and task files.
_Avoid_: Launch config, task, target, scheme

**Extra Arguments**:
Text the user adds to a Run Configuration, appended to the end of the command it starts (`flutter run`, the Gradle install task, `xcodebuild` or its own command) from the next start or restart.
_Avoid_: Parameters, flags, options

**Worktree**:
One checkout of a Project's repository, as git lists it: the folder the Project was added from, or another made with `git worktree`, wherever it is on disk. The user picks which one a Run starts from. Cleat only uses the ones that exist; it does not create, move or remove them, nor switch a branch.
_Avoid_: Branch (a branch with no Worktree is not offered), Checkout, Copy

**Attach**:
A Run Configuration that connects to an app already running on a Device instead of building and starting one, as `flutter attach` does. Its Run has hot reload, hot restart and logs like any Flutter Run. Stopping it detaches: the app keeps running. Only Flutter has one.
_Avoid_: Connect, debug (Cleat has no debugger)

**Run**:
One start of a Run Configuration, on a Device when the Stack needs one, from start until stop (for an Attach, until detach). Starting a Run Configuration that already has a Run on the same Device (or, without a Device, at all) from the same Worktree restarts that Run by default; the user can instead choose to start an additional Run alongside it.
_Avoid_: Session, job, process

### Logs

**Log Source**:
Where a Log Stream's lines come from: a Run's own output, or a developer tool attached to a Device, such as Flutter's log command, Android logcat, or the simulator log stream.
_Avoid_: Logger, provider

**Log Stream**:
The sequence of lines from one Log Source, from the moment it starts until it stops. Each Run has its own Log Stream; a restarted Run gets a new one, and a stopped Log Stream stays readable until the user closes it.
_Avoid_: Session, tail

**Log Scope**:
What a Log Stream not tied to a Run covers: one app on a Device (the default) or the whole Device.
_Avoid_: Filter, level

**Log Buffer**:
The in-memory, size-capped store holding one Log Stream's most recent lines. Oldest lines drop when the cap is reached; each Log Stream has its own cap.
_Avoid_: Cache, history

**Log File**:
A Log Stream written to disk instead of, or in addition to, the Log Buffer.
_Avoid_: Dump

**Export**:
Saving the current contents of a Log Buffer to a file on demand.
_Avoid_: Download, save log

### Setup

**Tool Path**:
The user-configured location of one external developer tool the app drives (Android SDK, emulator, adb, Xcode developer directory, Flutter, JDK, bundletool).
_Avoid_: Binary path, env

**Onboarding**:
The first-run flow where the user confirms or edits suggested Tool Paths. Tool Paths stay editable at any time afterwards.
_Avoid_: Setup wizard

### Command line

**Command line**:
The `cleat` command an agent runs in a terminal. It asks the running app to do the work, so a Run it starts is a Run of the app, and ends when the app quits.
_Avoid_: CLI tool, script

**Agent**:
An LLM coding tool that works in a project from a terminal, such as Claude Code or Gemini CLI. It reads the project's context files and calls the Command line.
_Avoid_: Assistant, bot, LLM (in UI)

**Context File**:
A file of a project that its Agents read for instructions, such as `AGENTS.md`, `CLAUDE.md` or `GEMINI.md`.
_Avoid_: Rules file, prompt file

**Agent Setup**:
Adding Cleat's guide to a project's Context Files (`cleat init`, or "Set Up Agents…"), so its Agents run the app and read logs through Cleat.
_Avoid_: Integration, installation

**Handoff**:
An answer of the command line that says the next step belongs to the user: where to do it, why, and the command to run afterwards. It exits with code 10, and its first line starts with `NEEDS USER:`.
_Avoid_: Error, blocker

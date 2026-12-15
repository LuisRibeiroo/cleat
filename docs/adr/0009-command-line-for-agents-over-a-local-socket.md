# A command line for agents that asks the running app over a local socket

A `cleat` command lets an agent in a terminal pick a Project, a Run Configuration and a Device, start and stop Runs, and read or follow their logs (`tasks/prd-cli.md`). It replaces the v1 non-goal "CLI or MCP server for agents". The command is a client: the running app starts and owns every Run and Log Stream, and the command asks it over a Unix domain socket in Application Support (user-only permissions, JSON lines, local only). If the app is not running, the command opens it in the menu bar only.

Runs are child processes of the app and the Log Buffer lives in it (ADR-0006), so a command that started its own Runs would give one Device and one process two owners, and a Run would die with the command or outlive the app.

## Considered Options

- Standalone command reusing the app's code: rejected, it breaks ADR-0006 as above.
- URL scheme or AppleScript: rejected, it returns neither a Run id nor a stream.
- XPC service: rejected, more machinery for a client that is not an app bundle, with the same result as a socket.
- MCP server first: deferred to `docs/notes/future.md`; an agent with a shell needs only the command.

## Consequences

- The window and the command call the same view models and repositories, so they cannot disagree.
- Quitting the app still stops its Runs (ADR-0006); closing the command never does.
- The command is built into the app bundle and linked to `~/.local/bin/cleat` from Settings, with no administrator password. This stays within ADR-0003 (built and run locally).
- Steps only the UI can do are returned as a handoff with its own exit code, never retried by the command.
- Argument parsing uses swift-argument-parser, in the command's target only.

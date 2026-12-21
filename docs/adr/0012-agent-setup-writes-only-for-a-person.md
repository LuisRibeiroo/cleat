# `cleat init` writes only for a person; an agent gets instructions

`cleat init` sets a project up so its agents run the app and read logs through Cleat (`tasks/prd-cli.md` section 12). It writes the files itself only when a person runs it at a terminal. Inside an LLM agent, or with no terminal, it writes nothing and prints instructions: the agent asks the user where the guide goes and edits the files following the project's own language and structure.

The window's "Set Up Agents…" opens the user's agent in a terminal, in the Project's folder, to do that. The app writes nothing in the Project either.

## Considered Options

- The command writes for everyone: rejected, a template dropped by a program ignores the project's patterns, and the user is not asked.
- The command rewrites old run instructions: rejected, it cannot read prose; it points the lines out and the agent proposes the change.
- The button only copies the request: kept as the fallback when no agent is found.

## Consequences

- An agent is recognized by the environment variables it sets (`CLAUDECODE`, `AI_AGENT`, `GEMINI_CLI`, `CURSOR_AGENT`, `CODEX_*` and others) and by the lack of a terminal. An agent that sets none and gives its shell a terminal would be taken for a person.
- The command the button runs is suggested from the login shell's `PATH`, shown, and saved only when used (ADR-0004).
- The guide lists every command; a test fails when `cleat --help` gains one it lacks.
- Only what is between the `<!-- cleat:start -->` and `<!-- cleat:end -->` markers is ever replaced, and only by `--update`.

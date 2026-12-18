# AGENTS.md

Cleat: personal macOS menu bar app, Swift 6 + SwiftUI.

## Read before working

- [`CONTEXT.md`](CONTEXT.md): glossary. Read before naming a type, a symbol or UI text, and use its terms.
- [`docs/design-system.md`](docs/design-system.md): tokens, building blocks and motion rules. Read before writing or changing a View, and before adding any animation.
- [`tasks/prd-master.md`](tasks/prd-master.md): index of PRDs, screens and open questions. Read before building a feature; for UI, also read the PRD's design considerations.
- [`docs/adr/`](docs/adr/): settled decisions. Read before touching tool lookup, process spawning, logs, Run lifecycle or distribution.
- [`.claude/skills/cleat`](.claude/skills/cleat/SKILL.md): `cleat` command to run an app on a Device, read its logs and reload it; start with `cleat doctor`. Link the folder into `~/.claude/skills` for use in other projects.

## Architecture

MVVM with the Command pattern, in four layers:

- `UI/`: Views render; ViewModels hold state and expose commands.
- `Data/`: Repositories (source of truth for app data) and Services (wrappers around external tools and platform APIs).
- `Domain/`: models, validators, and use cases for logic that spans repositories.
- `Core/`: design tokens, Command primitives, extensions, composition root.

Patterns:

- **Command:** each async operation is a Command object exposing running, error and result.
- **Result:** repositories return `Result<Success, Failure>`; errors cross layers as values, and the UI switches over them.
- **Pending state:** show it on the affected item at once, then reconcile with the tool's result.
- **State:** `@Observable` ViewModels own business state and validation. `@State` holds view-local visual state only.
- **Dependency injection:** pass dependencies through initializers, wired in one composition root.

## Code

- Functions of at most 50 lines with one responsibility.
- Extract repeated logic; where duplication stays, comment why.
- Handle empty input, min/max bounds, invalid states and concurrency races.
- Fail fast: a clear error or safe default beats proceeding on a bad assumption.
- Extensions first: use an existing one in `Core/Extensions/` (Foundation) or `UI/Shared/Extensions/` (SwiftUI). For a recurring operation without one, create it there.

## UI

- One `View` per file. Feature views in `UI/<Feature>/Views/`; views used by more than one feature in `UI/Shared/Views/`. A screen's root file holds only its root view.
- Native SwiftUI controls and SF Symbols.
- Durations, curves and transitions come from `Motion`. Movement respects Reduce Motion (`motion`, `Motion.resolve`).
- Colors, fonts, spacing, radii and sizes come from system semantic styles, or from a token defined once in `Core/Design/`. Never write them as literals in a View.
- A loading page or section is a skeleton: the final layout with placeholder data and `.redacted(reason: .placeholder)`. `ProgressView` only inline, on the button or item in progress.

## Testing

Only critical flows get full tests. Everything else gets basic tests that show it works.

- **Critical** (every branch, edge case and failure): tool output parsers, Run Configuration translation, Run lifecycle, Log Buffer and Log File limits.
- **Everything else** (basic): initial state, happy path and at most one failure through the `Result` contract. No edge-case matrices, no tests of titles, sizes, colors or other constants.
- Outside critical flows, add an edge-case test only to reproduce a real bug.
- Prefer one test that walks a flow over several that each check one value of it.
- Run only the tests covering your change. Run the full suite for cross-cutting changes or on request.
- When a change breaks existing tests, list the affected files and why, and wait for confirmation before editing their assertions.

## Debugging and errors

- Diagnose first: state the likely causes and validate the assumption before changing code.
- Fail visibly: surface each caught error as a user message or fallback, and log the critical ones.

## Dependencies

Propose a new package together with at least one alternative, compare them briefly, then recommend one.

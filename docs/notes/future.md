# Future implementation

Not in v1. Kept so v1 design does not block them.

- **Stack detection for non-mobile stacks (local servers).** Recognize Node (npm/pnpm/vite/next), Python (uvicorn, flask, django) and other local web tools from their files, and derive Run Configurations (dev server command, port, URL to open). v1 already runs such commands when they exist as `tasks.json` tasks; what is future is detecting them without editor config. Implication for v1: a Run must not require a Device, and its Log Stream must work without one.
- **Credit launchdot** in README/About (ADR-0001).
- **Android QR pairing.** Show a QR code like Android Studio; needs the Mac to advertise an mDNS service, and may trigger macOS Local Network permission [unverified].
- **MCP server for agents**, on top of the command line's socket (`prd-cli.md`, ADR-0009). Agents that can run a shell already have `cleat`; an MCP server would serve the ones that cannot. The socket protocol keeps plain JSON requests and answers so it can be a thin layer.
- **Device logs without a Run** in the command line: `cleat logs --device <id> [--app <id>]` for Flutter's log command, logcat and the simulator stream (`prd-cli.md`).
- **More device actions** from launchdot's matrix: set location (+ history), light/dark appearance, Android Wi-Fi/data toggle.

## An update check

`cleat` or the app could tell that a newer release exists (a request to the GitHub API at most once a day) and print the update line for the way it was installed. Not built: it needs a decision on network access, and an update ends the running Runs (ADR-0006, ADR-0010).

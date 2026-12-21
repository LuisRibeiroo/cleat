# Cleat — PRD master tracker

| PRD | Scope | Status |
|---|---|---|
| [prd-cleat-v1.md](prd-cleat-v1.md) | v1: menu bar app, Devices, Projects/Runs, Logs (US-001…US-035) | Draft, not started |
| [prd-quick-access.md](prd-quick-access.md) | Floating Cleat handle with quick actions | Built (first version) |
| [prd-cli.md](prd-cli.md) | `cleat` command line for agents: pick app, Device and Run, read logs, hand back UI-only steps | Built |
| [prd-install.md](prd-install.md) | Install and update Cleat and `cleat` with a curl script or Homebrew, and in-app update check | Built, not published |

Implementation plan: [plan-cleat-v1.md](plan-cleat-v1.md) (waves per Epic).

## Screen registry

| Screen | Where | Stories |
|---|---|---|
| Menu (menu bar) | `MenuBarExtra` | US-001, US-035 |
| Window › Devices | sidebar section | US-004…US-015 |
| Window › Devices › Connect over Wi-Fi | sheet | US-008 |
| Window › Devices › New Simulator / New Emulator | sheets | US-006, US-007 |
| Window › Projects | sidebar section | US-016…US-027 |
| Window › Projects › Set Up Agents | sheet | prd-cli.md §12 |
| Window › Logs (streams + files) | sidebar section | US-029…US-034 |
| Onboarding | window, first launch | US-002 |
| Settings | Settings scene | US-003, US-030, US-034 |
| Quick Access (floating handle and menu) | floating panel | prd-quick-access.md |

## Open questions (carried from PRDs)

See `prd-cleat-v1.md` §9. Blocking before build: Q1 (Flutter shim), Q2 (Local Network), Q3 (`devicectl --console` scope).

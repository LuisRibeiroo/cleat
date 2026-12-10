# Runs stop when the app quits; Virtual Devices survive

Runs are child processes of the app: it owns their input and output. On quit, if any Run is active the app asks for confirmation, then stops each Run (SIGTERM, SIGKILL after 5 s). Virtual Devices are launched detached from the app, so Emulators and Simulators keep running after it quits and are picked up again on next launch.

A Run left behind would have no reader for its Log Stream and no way to send hot reload (Flutter takes it on stdin), so it would only become a stray process holding a port or a Device. Booting a Virtual Device is the slow, costly step, so it is worth keeping.

## Consequences

- If the app crashes, Runs may outlive it. On next launch the app should find Runs left by its previous instance and offer to stop them.

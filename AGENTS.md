# SidecarControl

This project is a native macOS GUI rewrite of [SidecarLauncher](https://github.com/Ocasio-J/SidecarLauncher), building upon its work to provide a graphical interface for managing Apple Sidecar connections.

## Code Style

- Always use Swift 6 language mode.
- Avoid force unwraps (`!`) unless necessary.

## Concurrency

- The project uses `MainActor` as the default actor isolation.
- Prefer Swift Concurrency (async/await) over callback-based and delegate-based APIs.
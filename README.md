# Mac Task Manager

A native macOS Task Manager alternative built with SwiftUI and Swift Charts.

It brings a Windows Task Manager-inspired workflow to macOS with a cleaner live process list, sortable CPU and memory usage, a dedicated Performance view with 60-second charts, and a native menu bar monitor near the system status area.

## Highlights

- Native SwiftUI macOS app
- Live process list with CPU, memory, threads, and network activity
- Fast filtering by app name, bundle ID, or PID
- Clickable column sorting to find the heaviest processes quickly
- Performance dashboard with 60-second history charts
- CPU, memory, swap, network, and disk detail panels
- Native menu bar monitor with a live popover dashboard
- Highest-usage app summary so the hottest process is always visible
- Local-only monitoring with no external services

## Screens

- `Processes`: sortable live usage table with top CPU, RAM, and network summaries
- `Performance`: Task Manager-style CPU, memory, network, and disk graphs with supporting stats
- `Menu Bar Monitor`: compact status view with charts for CPU, memory, network, and disk

## Why This Project Exists

macOS Activity Monitor is powerful, but it does not feel familiar to people who are used to Windows Task Manager.

This project is designed to make that transition easier by offering:

- a more familiar mental model
- cleaner access to the most important numbers
- a stronger focus on live performance visibility

## Tech Stack

- Swift 6
- SwiftUI
- Swift Charts
- Apple system APIs such as `proc_pidinfo`, `host_statistics64`, `getifaddrs`, and `nettop`

## Requirements

- macOS 14 or later
- Xcode 16+ or Apple Swift 6 toolchain

## Getting Started

```bash
git clone https://github.com/abdupattaev/mac-task-manager.git
cd mac-task-manager
```

## Run Locally

```bash
swift run
```

## Build The App Bundle

```bash
./scripts/make-app.sh
open "dist/Mac Task Manager.app"
```

## Open In Xcode

Open `Package.swift` in Xcode and run the app directly.

## How It Works

- Per-process CPU and memory usage are collected through `libproc`
- System CPU and VM statistics are sampled from Mach host APIs
- System and per-process network activity are sampled using built-in macOS tooling and interfaces
- Disk throughput is derived from macOS `iostat` counters
- The Performance tab and menu bar popover store rolling 60-second histories for chart rendering

## Limitations

- Some protected system processes expose limited metadata without elevated privileges
- Per-process network activity depends on `nettop`, so values are sampled rather than event-streamed
- The first refresh after launch may briefly show lower CPU deltas while the app builds its baseline

## Roadmap

- GPU usage support where practical
- Better process actions and detail views
- Exportable diagnostics snapshots
- Menu bar customization options

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

## License

This project is released under the [MIT License](LICENSE).

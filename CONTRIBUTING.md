# Contributing

Thanks for your interest in improving Mac Task Manager.

## Development Setup

```bash
swift build
swift run
```

Or open `Package.swift` in Xcode and run the app there.

## Guidelines

- Keep the app native-first and macOS-focused
- Prefer Apple system APIs and documented behavior
- Preserve responsiveness in the live process list and charts
- Avoid adding third-party dependencies unless there is a strong reason
- Keep UI changes consistent with the Task Manager-inspired design direction

## Pull Requests

- Open a focused PR with one clear goal
- Explain what changed and why
- Include screenshots or short recordings for UI changes when possible
- Mention any known limitations or tradeoffs

## Bug Reports

Please include:

- macOS version
- hardware model if relevant
- reproduction steps
- crash logs or console output if available

## Project Scope

This project aims to be a polished open source utility, not a clone of every Activity Monitor feature. Improvements that make core monitoring faster, clearer, and more reliable are especially valuable.

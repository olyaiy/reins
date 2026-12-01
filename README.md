# Reins

A Mac app to steer your agents and harnesses, built for usability, speed and efficiency.

Reins is a native SwiftUI front end for coding agents. Today it drives [Pi](https://pi.dev) over its RPC mode. Each chat runs its own Pi process, so chats work in parallel and stay in Pi's own session files. The goal is to drive other harnesses from the same window later.

## What it does

- Chats with any model Pi can reach, with a model picker that shows context size, vision support and price.
- Pasted or dropped images go straight to models that can see them.
- Chats are Pi's saved sessions, so ones started in the terminal show up too.
- Agent config shows what the agent is told and what it can use (tools, MCP servers, skills, extensions), each with a switch.
- Appearance: preset themes, light and dark mode, sidebar translucency and grain, and an option to turn animations off.

## Build

Needs macOS 26 and the Swift toolchain (Xcode or the Command Line Tools), plus Pi installed (`~/.local/bin/pi`).

```sh
./scripts/bundle.sh      # builds and installs ~/Applications/Reins.app
open ~/Applications/Reins.app
```

`design/` holds the mock-ups the UI was designed from.

# auto-enter

A lightweight macOS tool that automatically sends a Return keypress after OpenWhisper finishes transcribing and pasting text. This lets you dictate and immediately send messages in Slack, Claude Code, and other apps.

## How it works

OpenWhisper uses the **right Option key** as a toggle: press once to start recording, press again to stop. On stop, it transcribes your speech, copies it to the clipboard, and pastes it into the active app.

This tool monitors right Option key presses via a CGEvent tap, tracks the toggle state, and sends a Return keypress **200ms** after the stop press — just enough time for the paste to land.

## Requirements

- macOS
- Xcode Command Line Tools (`xcode-select --install`)
- **Accessibility permission** for the terminal or binary (System Settings > Privacy & Security > Accessibility)

## Build & run

```sh
make build
./auto-enter
```

Or compile directly:

```sh
swiftc -o auto-enter auto-enter.swift
./auto-enter
```

## Install

```sh
make install
```

This copies the binary to `/usr/local/bin/auto-enter`.

## Auto-start on login

```sh
cp com.joereuter.auto-enter.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.joereuter.auto-enter.plist
```

To stop and remove:

```sh
launchctl unload ~/Library/LaunchAgents/com.joereuter.auto-enter.plist
rm ~/Library/LaunchAgents/com.joereuter.auto-enter.plist
```

Logs are written to `/tmp/auto-enter.log` and `/tmp/auto-enter.err`.

## Uninstall

```sh
make uninstall
launchctl unload ~/Library/LaunchAgents/com.joereuter.auto-enter.plist
rm ~/Library/LaunchAgents/com.joereuter.auto-enter.plist
```

## Notes

- If the toggle state drifts out of sync (e.g., OpenWhisper cancels without a second key press), the worst case is one missed auto-enter or one extra Return. The next full toggle cycle re-syncs automatically.
- The 200ms delay can be adjusted by editing the `0.2` value in `auto-enter.swift`.

# EchoesMac

A lightweight, background macOS menu-bar companion for **Echoes** — bringing live Android call handoff, outbound dialing, and notification mirroring to your Mac over your local network.

## Features

- **Menu-Bar Background App**: Runs with `.accessory` activation policy (no Dock icon) and a status-aware `MenuBarExtra` icon.
- **Zero-Config Discovery**: Advertises `_echoes._tcp` via Bonjour (`Network.framework`) on port `49152` using newline-delimited (`\n`) JSON packets.
- **Floating Call HUD**: Non-activating top-right `NSPanel` with **Accept**, **Decline**, and **Hang Up** controls for incoming, outgoing, and active calls.
- **Outbound Dialer**: Compact floating keypad (`⌘D`) with `+`/digit sanitization, recent dialed numbers (persisted in `UserDefaults`), and one-click calling.
- **Notification Mirroring**: Compact top-right toast displaying app badge, title, and 2-line preview with 5-second auto-dismiss and bidirectional dismissal sync.
- **Bluetooth HFP Bridge**: Looks up and connects paired Hands-Free Profile (`0x111E`) devices via `IOBluetooth` when calls become active.
- **macOS 26+ Liquid Glass**: Uses native `.glassEffect(.regular.tint(...))` on macOS 26+ (Xcode 26 / Swift 6.2+) with a dark obsidian (`#0B0C0E`) translucent fallback on macOS 14–15.
- **Built-in Testing**: Includes **Simulate Incoming Call** and **Simulate Notification** actions directly in the menu-bar menu.

## Requirements

- macOS 14.0+ (Apple Silicon)
- Swift 5.10+ / Xcode Command Line Tools

## Build & Run

```bash
git clone https://github.com/thenoobtheorist/echoes-mac.git
cd echoes-mac
swift build -c release
.build/release/EchoesMac
```

For development:

```bash
swift run
```

## Signaling Protocol (`_echoes._tcp`, Port `49152`)

All messages are UTF-8 JSON objects terminated by `\n`:

| Event `type` | Direction | Description |
| --- | --- | --- |
| `incoming_call` | Phone → Mac | Displays ringing HUD with caller name/number |
| `call_dialing` | Phone → Mac | Confirms outbound call is dialing |
| `call_answered` | Phone → Mac | Transitions HUD to active state & starts timer |
| `call_ended` | Phone → Mac | Resets HUD to idle |
| `accept_call` | Mac → Phone | Answers ringing call |
| `decline_call` | Mac → Phone | Declines ringing call |
| `hangup_call` | Mac → Phone | Ends active or outgoing call |
| `dial_call` | Mac → Phone | Initiates an outbound call to `caller_number` |
| `notification_posted` | Phone → Mac | Shows mirrored notification toast |
| `dismiss_notification` | Bidirectional | Dismisses mirrored notification by `notification_key` |
| `ping` / `pong` | Bidirectional | Connection keepalive |

## License

This project is licensed under the **GNU General Public License v3.0** — see [LICENSE](LICENSE) for details.

# PingBar

> This is Felipe Guimarães's fork of [jedisct1/pingbar](https://github.com/jedisct1/pingbar). See [FORK.md](FORK.md) for what changes here.

[![MIT License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![macOS](https://img.shields.io/badge/macOS-12.0+-green.svg)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-6.1-orange.svg)](https://swift.org)

PingBar is a lightweight, modern, non-intrusive, native macOS menu bar app that continuously monitors network latency, packet loss, and DNS settings.

It provides real-time ping statistics, packet loss monitoring, network interface information, and **one-click DNS management including dnscrypt-proxy control**, all from your menu bar with minimal system resource usage.

## Screenshots

### Main Menu

![PingBar Main Menu](.media/screenshot.png)

The main menu shows real-time network status with:

- Current ping time and status
- Sparkline graph with ping statistics (avg/min/max)
- Packet loss percentage and collection progress
- Active network interfaces with IP addresses
- Current DNS resolver information
- Quick access to DNS management and preferences

### Preferences Window

![PingBar Preferences](.media/screenshot2.png)

The preferences window allows you to configure:
- Ping interval and target host
- High ping threshold for warnings
- Passive or active packet loss measurement
- Packet loss thresholds, window size, and active probe cadence
- DNS auto-revert behavior for captive portals
- Launch at login option

## Features

- **Live Network Status**: Pings three networks (Cloudflare, Google and Quad9 by default) and shows recent latency and observed packet loss in the menu bar. A slow route alone leaves the connection grade unchanged.
- **Packet Loss Monitoring**: Counts ICMP packets sent and replied to, using regular pings or configurable extra bursts.
- **Historical Ping Graph**: Unicode sparkline graph and statistics (avg/min/max) for recent pings.
- **Network Interface Info**: Displays active local IP addresses with interface names.
- **DNS Resolver Display**: Shows current DNS resolvers for your default interface.
- **DNS Management**: Change DNS for your default interface with one click (System Default, Cloudflare, Google, Quad9, 114DNS, dnscrypt-proxy, etc.). **Perfect for controlling dnscrypt-proxy usage from the menu bar.**
- **Captive Portal Detection**: Detects captive portals and can auto-revert DNS to default, restoring your custom DNS after login.
- **Preferences Dialog**: Configure ping interval, target host, high ping threshold, packet loss mode, packet loss thresholds, DNS auto-revert, and launch at login.
- **Auto-Start**: Optionally launch PingBar at login using a LaunchAgent.
- **Lightweight & Native**: Built with Swift, AppKit, and SwiftPM. No Python or Electron, no bloat. Minimal memory footprint.

## Installation

### Homebrew (Recommended)

Install PingBar using a tap that exposes `Casks/pingbar.rb`:

```bash
brew tap jedisct1/pingbar https://github.com/jedisct1/pingbar
brew install --cask jedisct1/pingbar/pingbar
open /Applications/PingBar.app
```

The cask installs the same Apple Silicon build as the Releases page.

### Download

Download the latest release from the [Releases](https://github.com/jedisct1/pingbar/releases) page. The published builds run on Apple Silicon only. On an Intel Mac, build from source instead.

### Build from Source

#### Requirements

- macOS 12.0+ (Monterey) recommended
- Xcode 14+ or Swift 6.1+
- Command line tools: `swift`, `codesign` (for signing)

#### Quick Start

```sh
git clone https://github.com/jedisct1/pingbar.git
cd pingbar
make bundle
make install
```

See [INSTALL.md](INSTALL.md) for detailed installation instructions.

### Uninstall

#### Homebrew Installation
```bash
brew uninstall --cask pingbar
```

#### Manual Installation
To completely remove PingBar from your system:

1. **Quit PingBar**: Click the menu bar icon → "Quit PingBar"
2. **Remove the app**: Drag `PingBar.app` to Trash (usually in `/Applications/` or wherever you placed it)
3. **Remove launch agent** (if enabled):
   ```sh
   rm ~/Library/LaunchAgents/com.pingbar.app.plist
   ```
4. **Remove preferences** (optional):
   ```sh
   defaults delete com.pingbar.app
   ```

That's it! PingBar stores minimal data and leaves no background processes running.

#### Development

```sh
# Clone the repository
git clone https://github.com/jedisct1/pingbar.git
cd pingbar

# Build debug version
swift build

# Build release version
swift build -c release

# Run tests
swift test

# Create app bundle
./bundle_pingbar_app.sh

```

## Usage

### Getting Started

1. **Launch PingBar**: Double-click `PingBar.app` or run from the command line
2. **Menu Bar Icon**: Look for the ring icon in your menu bar. The center shows latency; the ring shows packet loss.
3. **Click the Icon**: View network status, ping statistics, and current settings
4. **Configure Settings**: Select "Preferences…" to customize behavior

### Menu Overview

- **Network Status**: Current ping time and connection status
- **Ping Graph**: Visual sparkline showing recent ping history with statistics
- **Packet Loss**: Current packet loss percentage, mode, and collection progress
- **Network Interfaces**: List of active network interfaces and their IP addresses
- **DNS Servers**: Current DNS resolvers for your default interface
- **DNS Management**: Quick access to change DNS settings
- **Preferences**: Configure all app settings

### DNS Management

PingBar provides one-click DNS switching for your default network interface:

- **System Default**: Use your network's default DNS
- **Cloudflare (1.1.1.1)**: Fast, privacy-focused DNS
- **Google (8.8.8.8)**: Reliable public DNS
- **Quad9 (9.9.9.9)**: Security-focused DNS with malware blocking
- **114DNS (114.114.114.114)**: Popular DNS service in China
- **dnscrypt-proxy (127.0.0.1)**: **Local encrypted DNS proxy - easily toggle dnscrypt-proxy on/off from the menu bar**

⚠️ **Note**: DNS changes require administrator privileges. You'll be prompted for your password.

## Configuration

Access preferences via the menu bar icon → "Preferences…"

### Settings

| Setting                 | Description                                              | Default                |
| ----------------------- | -------------------------------------------------------- | ---------------------- |
| **Ping Interval**       | How often to ping the target (seconds)                   | 5.0                    |
| **Ping targets**        | Three distinct IPv4 or IPv6 addresses                    | Cloudflare, Google and Quad9 |
| **Additional website**  | Supplemental response time in Status                     | https://www.google.com |
| **High Ping Threshold** | Latency threshold for warning state (ms)                 | 200                    |
| **Packet Loss Mode**    | Use the main ping stream (`Passive`) or active bursts (`Active`) for loss measurement | Passive |
| **Active Probe Interval** | How often active packet loss bursts run (seconds)      | 30.0                   |
| **Active Burst Size**   | Number of ICMP echo requests per destination in each active burst            | 5                      |
| **Packet Loss Window**  | Number of recent results kept for packet loss            | 50                     |
| **Loss Warning Threshold** | Packet loss percentage for yellow ring               | 3.0                    |
| **Loss Bad Threshold**  | Packet loss percentage for red ring                      | 10.0                   |
| **DNS Auto-Revert**     | Revert DNS to system default when network is unreachable | false                  |
| **Restore Custom DNS**  | Restore custom DNS after captive portal login            | false                  |
| **Launch at Login**     | Auto-start PingBar when you log in                       | false                  |

### Status Icons

PingBar now uses a combined icon instead of a single four-state dot:

- **Center fill**: latency state
- **Outer ring**: packet loss state

| Element | State | Meaning |
| ------- | ----- | ------- |
| Center fill | Green → Yellow → Orange → Red | Increasing latency severity |
| Center fill | Purple | Captive portal detected |
| Center fill | Dark gray | Network unavailable |
| Outer ring | Green | Packet loss below warning threshold |
| Outer ring | Yellow | Packet loss above warning threshold |
| Outer ring | Red | Packet loss above bad threshold |
| Outer ring | Gray | Still collecting enough packet-loss samples |

### Packet Loss Modes

- **Passive**: Uses only the normal scheduled ping results. This adds no extra traffic.
- **Active**: Runs additional ICMP echo bursts to the three destinations for faster packet loss sampling.

Captive portal detections are excluded from packet loss accounting.

The menu bar grade uses recent per-destination median RTT. At least two destinations
must support the latency grade. The strongest warning also requires instability
across routes or a confirmed web problem. The Status window shows the graph, variation
and packet counts separately.

PingBar measures the time to response headers at three small HTTPS endpoints from
Google, Cloudflare and UOL every 30 seconds. It shares the endpoints, sample count
and 300/800 ms thresholds with NL Speed Test. A Web warning requires two consecutive
slow rounds. Separate reachability checks distinguish an offline network from a
network that still serves HTTPS when ping replies are absent.

### Captive Portal Handling

When enabled, PingBar can automatically:

1. **Detect** captive portals (hotel/airport WiFi login pages)
2. **Revert** your custom DNS to system default to allow portal access
3. **Restore** your custom DNS after successful login

This ensures seamless connectivity while preserving your DNS preferences.

### Testing

```sh
# Run all tests
swift test

# Run specific test
swift test --filter TestName
```

## Troubleshooting

### Common Issues

**PingBar doesn't appear in menu bar**
- Ensure macOS 12.0+ is installed
- Check that the app has accessibility permissions if needed
- Try relaunching the app

**DNS changes don't work**
- Verify you have administrator privileges
- Check that `networksetup` command line tool is available
- Ensure your network interface is active

**App won't launch**
- Check Console.app for error messages
- Verify code signing if you built from source
- Try removing and reinstalling

### Performance Tips

- Choose stable destinations on different networks
- Set reasonable ping intervals (5-10 seconds recommended)
- Use `Passive` packet loss mode if you want zero additional background traffic
- Use `Active` mode only when you need faster or denser packet loss sampling; low intervals and high burst sizes can create substantial traffic
- Enable launch at login for continuous monitoring

## Security

PingBar follows security best practices:

- **Minimal Permissions**: Only requests necessary system access
- **No Data Collection**: All data stays local on your device
- **Open Source**: Code is publicly auditable
- **Code Signing**: Release builds are signed and notarized

### Privacy

PingBar does not:

- Collect or transmit personal data
- Track your browsing habits
- Store sensitive information
- Connect to external services (except for ping tests)

## System Requirements

- **macOS**: 12.0 (Monterey) or later
- **Architecture**: Apple Silicon for the published builds, Intel Macs from source
- **Memory**: 50MB RAM typical usage
- **Permissions**: Administrator access for DNS changes (optional)

## License

PingBar is released under the [MIT License](LICENSE).

## Acknowledgments

- Inspired by classic menu bar network tools like MenuMeters and iStat Menus
- Uses [Apple's AppKit](https://developer.apple.com/documentation/appkit) for native UI
- Built with [Swift Package Manager](https://swift.org/package-manager/)
- DNS management via `networksetup` and AppleScript
- Unicode sparkline graphs for visual ping history

---

**PingBar** — Network and DNS monitoring at a glance, right from your Mac menu bar. 🌐

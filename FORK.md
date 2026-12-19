# Felipe Guimarães's fork of PingBar

This repository is Felipe Guimarães's fork of [PingBar](https://github.com/jedisct1/pingbar) by
Frank Denis (MIT). The fork keeps the original menu bar and DNS tools, with a native settings window and
separate network latency and web response measurements.

## Why this fork exists

- **The menu is too big.** Clicking the original icon opens a long menu with every statistic,
  interface, DNS resolver and DNS switcher. Here a click shows only **Settings…**. Everything else,
  including Quit, moves into the Settings window.
- **The icon does not look like macOS.** The original draws its own colored dot and ring. This fork
  adds a half-dial gauge icon that follows the menu bar appearance, with a single network quality
  grade and a tooltip on hover. The icon style is a setting: the original icon stays available.

## Rules for this fork

- **Everything is in English**: commit messages (title and body), code comments, docs and tests.
  Never any other language. This repository is public.
- **UI text** lives in `Sources/Localization.swift`, in English and Brazilian Portuguese (`pt-BR`).
  UI code only calls `L10n`, never a literal string.
- Every change of ours is its own small commit on `main`, with a test where the code has tests.
- Keep our changes small and isolated, so upstream updates merge cleanly.
- Keep credentials and private infrastructure details out of tracked files.
- The `LICENSE` keeps Frank Denis's copyright notice. Never remove it.

## What this fork changes

| Change | Status | Where |
|---|---|---|
| Fork documentation and agent rules | Done | `FORK.md`, `AGENTS.md`, `CLAUDE.md` |
| Icon style setting: Classic (original) or Dial (half-dial gauge: needle = latency, packet-loss warning triangle; no color, colored progress or full color) | Done | `Sources/DialIconRenderer.swift`, `Sources/PingBarApp.swift` |
| Hover label: a small capsule under the icon that explains it in plain words | Done | `Sources/HoverStatus.swift`, `Sources/HoverLabelController.swift` |
| Language setting: System, English or Português (Brasil), for Settings, menu and hover label | Done | `Sources/Localization.swift` |
| No menu: clicking the icon opens Settings (a second click closes it) | Done | `Sources/PingBarApp.swift` |
| Tabbed Settings window in SwiftUI, grouped like System Settings, no scrolling: Status (latency chart, statistics, network, Quit), Appearance, Network (Ping / Packet loss sub-tabs, saved automatically), DNS, About. Requires macOS 13 | Done | `Sources/SettingsWindowController.swift`, `Sources/SettingsViews.swift`, `Sources/SettingsModels.swift` |
| Own bundle identifier (`net.felipeguimaraes.pingbar`); settings copied from the original on first launch | Done | `Info.plist`, `Sources/SettingsMigration.swift` |
| Launch agent named after the bundle, restarted after a crash but not after Quit | Done | `Sources/LaunchAgentManager.swift` |
| Ad-hoc signed bundle; `make install` replaces the installed app | Done | `bundle_pingbar_app.sh`, `Makefile` |
| ICMP packet counts and a Web response reference shared with NL Speed Test | Done | `Sources/NetworkProbes.swift` |
| Multi-destination connection grade, lightweight Web checks, and per-destination history | Done | `Sources/PingManager.swift`, `Sources/HoverStatus.swift`, `Sources/SettingsViews.swift` |

## Build and install

```bash
swift test          # all tests
make install        # release build, ad-hoc signature, replaces /Applications/PingBar.app
open /Applications/PingBar.app
```

## Remotes

| Remote | Where | Push |
|---|---|---|
| `github` | `github.com/ofelipeguimaraes/pingbar` (public fork) | yes |
| `origin` | Nehemiah Labs GitLab, `nehemiahlabs/pingbar` (private) | yes |
| `upstream` | `github.com/jedisct1/pingbar` | never (`/dev/null`) |

## Syncing with upstream

```bash
git fetch upstream
git merge upstream/main
```

Merge, never rebase, so upstream's history stays intact and each later merge only brings what is
new. Resolve conflicts with fork changes by hand. GitHub Actions is disabled on the GitHub fork.

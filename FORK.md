# Felipe Guimarães's fork of PingBar

This repository is Felipe Guimarães's fork of [PingBar](https://github.com/jedisct1/pingbar) by
Frank Denis (MIT). The original measures latency, packet loss and DNS very well; this fork keeps all
of that and changes only how it looks and feels on the Mac.

## Why this fork exists

- **The menu is too big.** Clicking the original icon opens a long menu with every statistic,
  interface, DNS resolver and DNS switcher. Here a click shows only a short status line,
  **Settings…** and **Quit**. Everything else moves into the Settings window.
- **The icon does not look like macOS.** The original draws its own colored dot and ring. This fork
  adds a half-dial gauge icon that follows the menu bar appearance, with a single network quality
  grade and a tooltip on hover. The icon style is a setting: the original icon stays available.

## Rules for this fork

- **Everything is in English**: commit messages (title and body), code comments, docs and tests.
  Never any other language. This repository is public.
- **UI text** is written in English in the code and translated to Brazilian Portuguese (`pt-BR`)
  through localization files. Never hard-code Portuguese strings in Swift.
- Every change of ours is its own small commit on `main`, with a test where the code has tests.
- Keep our changes small and isolated, so upstream updates merge cleanly.
- Keep credentials and private infrastructure details out of tracked files.
- The `LICENSE` keeps Frank Denis's copyright notice. Never remove it.

## What this fork changes

| Change | Status | Where |
|---|---|---|
| Fork documentation and agent rules | Done | `FORK.md`, `AGENTS.md`, `CLAUDE.md` |
| Icon style setting: Classic (original) or Dial (half-dial gauge: needle = latency, packet-loss mark, mono or color variants) | Planned | `Sources/StatusIconRenderer.swift`, `Sources/PingBarApp.swift` |
| Hover label: a small capsule under the icon that explains it in plain words | Planned | `Sources/PingBarApp.swift` |
| Language setting: System, English or Português (Brasil), for Settings, menu and hover label | Planned | `Sources/`, `Resources/*.lproj` |
| Minimal menu: status line, Settings…, Quit | Planned | `Sources/PingBarApp.swift` |
| Tabbed Settings window holding the statistics, interfaces and DNS controls | Planned | `Sources/PreferencesWindowController.swift` |
| Own bundle identifier, so preferences never mix with the original | Planned | `Info.plist`, bundle scripts |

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

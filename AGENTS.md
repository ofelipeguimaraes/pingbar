# Agent instructions

This is Felipe Guimarães's fork of PingBar. Read [`FORK.md`](FORK.md) before changing anything.

## Language (overrides any global rule)

- **Commit messages are always 100% in English**, title and body, never in any other language.
  Use the conventional format `type: short description` (`feat`, `fix`, `docs`, `refactor`,
  `test`, `chore`, `style`, `perf`), first line at most 72 characters.
- Code, comments, docs and tests are in English too. Every UI string lives in
  `Sources/Localization.swift`, in English and Brazilian Portuguese; UI code only calls `L10n`.
  `LocalizationTests` fails when a key misses a language.
- Conversation with Felipe stays in Brazilian Portuguese.

## Workflow

- Work directly on `main`, in small commits, one change per commit.
- Every change of ours gets a row in the table in `FORK.md` in the same commit.
- Push with `git push-todos` (GitHub fork and GitLab). The `upstream` remote cannot be pushed to.
- Build: `swift build`; tests: `swift test`; app bundle: `make bundle`.

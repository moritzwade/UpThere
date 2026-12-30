# Agent Instructions

Instructions for coding agents working on UpThere, a real-time flight tracker for iOS and macOS.

## Hard Rules (never violate)

1. **No credentials and no personal data in the repo, issues or PRs.** The repo is public. This includes real locations (screenshots, logs, fixtures), Apple team IDs, device UDIDs and device names. Test fixtures are synthetic or contain public flight data only.
2. **Credentials are stored only in the Keychain** (via `SecretStore`) and are never logged: not in app logs, not in tests, not in CI output. For development they may also come from environment variables, which are never committed.
3. **Never commit to `main`, never merge pull requests.** Every change goes through a feature branch and a pull request that references its issue. Opening a PR ends the agent's deliverable: merging, closing and force-pushing PRs, including the agent's own, stay with the user, and so do operations on the user's own open PRs. An explicit instruction for that exact operation is the only exception. Whose PR it is depends on who did the work, not on the author GitHub shows. An agent may push further commits to a PR it opened.
4. **The app must work without an account.** OpenSky works anonymously, and tests never use the network (`MockURLProtocol`). Never make UI work depend on an account.
5. **Keep views thin.** Logic lives in models, services and view models, where it can be unit-tested.
6. **Do not guess API behavior.** If OpenSky or AviationStack behaves differently than documented, do not hard-code hacks: open an issue with the observed details and ask.
7. If a decision is ambiguous, needs an account, or needs a secret: **ask the user** (or create an issue) instead of guessing. See "Asking the User".
8. **Feature notes, roadmap items and product-decision backgrounds live in GitHub issues only.** Committed files describe current behavior, process, constraints and decisions, never "later / planned / upcoming" work. Reference issues by number (`#n`) where helpful.
9. Use the `gh` CLI for all GitHub operations (repo, issues, PRs, checks).
10. **Keep the README current.** A PR that changes something the README describes or shows updates the text and any affected screenshots in the same PR. Ask the user before adding new screenshots to the README.
11. **Show UI changes in the PR description.** A PR that adds or significantly reworks UI contains images of the result for every variant it affects (light/dark, iPhone/iPad/macOS); for a rework, before and after. Use a simulated location, never the user's real one. Link images that are committed on the branch by commit, so that they still load after the branch is deleted: `https://github.com/moritzwade/UpThere/blob/<commit>/<path>?raw=true`. Do not commit images only for the description.

## Asking the User

Agent chats are often read and answered from a phone, where tapping is much easier than typing.

- **Offer options instead of a plain-text question** when a message would end with a question that has a few clear answers: "this or that", yes/no, which one next.
  - In Claude Code, use the `AskUserQuestion` tool, which shows clickable options.
  - In tools without clickable options, end the message with a short numbered list that can be answered with one number.
- **Make the question and its options clear on their own.** The text above may not be visible on a small screen. Use short labels with one line each on what the choice leads to. If you recommend an option, put it first and mark it "(Recommended)".
- **Do not ask more often because of this rule.** Decide or look up what you can yourself, and keep open questions without clear answers as plain text.

## Git Commit Conventions

- **ALWAYS use a gitmoji** at the start of every commit title.
- Format: `<gitmoji> <type>: <description>` or `<gitmoji> <description>`
- Common gitmojis:
  - ✨ `:sparkles:` — new feature
  - 🐛 `:bug:` — bug fix
  - 🔧 `:wrench:` — configuration/tooling
  - 🧪 `:test_tube:` — tests
  - 📝 `:memo:` — documentation
  - 🔒 `:lock:` — security
  - 🎨 `:art:` — UI/style
  - ♻️ `:recycle:` — refactoring
  - 🚀 `:rocket:` — deployment/performance
  - 🗑️ `:wastebasket:` — deprecation/removal

## Project Architecture

### Tech Stack
- **Language**: Swift 5.9
- **UI**: SwiftUI with `@Observable` macro (iOS 17+ / macOS 14.0+)
- **Architecture**: MVVM (Model-View-ViewModel)
- **Project Generator**: XcodeGen — **always run `xcodegen generate` after adding or removing files**

### Directory Structure
```
UpThere/
├── App/              — @main entry point
├── Models/           — Data models (Flight, OpenSkyResponse)
├── Services/         — Network, location, and logging (FlightService, LocationService, Logger)
├── ViewModels/       — @Observable view models (UpThereViewModel)
└── Views/            — SwiftUI views (ContentView, FlightListView, FlightMapView, FlightDetailView)

UpThereTests/
├── TestHelpers/      — Test fixtures (TestData.swift)
└── MockData/         — MockURLProtocol for network mocking
```

### Key Patterns
- `FlightService` is an `actor` for thread-safe concurrent access
- OAuth2 token management with automatic refresh (client credentials flow)
- Platform-conditional compilation with `#if os(macOS)` / `#if os(iOS)`
- Excludes: `*.macos.swift` files from iOS target, `*.ios.swift` files from macOS target

## Testing

### Framework
- **Swift Testing** (`import Testing`), **not** XCTest
- Use `@Test` for test functions, `#expect()` for assertions

### Conventions
- Test files: `UpThereTests/*Tests.swift`
- Test methods: `test*` naming (e.g., `testFetchFlightsSuccess`)
- Group related tests with `// MARK:` comments
- **Always add tests for new features and update tests when behavior changes**

### Mocking
- **Network**: `MockURLProtocol` — set `MockURLProtocol.requestHandler` to intercept URLRequests
- **Services**: Inject custom `URLSession` via `FlightService(credentials:session:)` initializer
- **Test data**: Use `TestData` helpers for JSON fixtures

### Running Tests
```bash
# iOS
xcodebuild -project UpThere.xcodeproj -scheme UpThere \
  -destination 'platform=iOS Simulator,name=iPhone 17' test

# macOS
xcodebuild -project UpThere.xcodeproj -scheme UpThereMac \
  -destination 'platform=macOS,arch=arm64' test
```

## Logging

### Framework
- Apple's `os.Logger` via the centralized `AppLogger` enum (`UpThere/Services/Logger.swift`)
- Subsystem: `com.moritzwade.upthere`
- Categories: `FlightService`, `LocationService`, `ViewModel`

### Rules
- **NEVER use `print()`** — always use `AppLogger`
- **Always add logging to new features** following the established log level strategy
- Use `privacy: .public` for non-sensitive values (counts, status codes, coordinates)
- Use default (private) privacy for sensitive data (tokens, auth details)

### Usage
```swift
AppLogger.flightService.debug("Fetching flights: \(url.absoluteString, privacy: .public)")
AppLogger.viewModel.info("Starting flight tracking")
AppLogger.locationService.error("Location update failed: \(error.localizedDescription, privacy: .public)")
```

### Log Level Guide
| Level | Use Case |
|-------|----------|
| `debug` | Verbose: URLs, coordinates, counts, token expiry, bounding box details |
| `info` | Key events: tracking start/stop, flights fetched, auth granted |
| `warning` | Recoverable: token refresh, rate limits, missing location, unauthorized state |
| `error` | Failures: network errors, auth failures, location failures, parsing errors |

### Viewing Logs
```bash
# All logs
log stream --predicate 'subsystem == "com.moritzwade.upthere"' --level debug

# Errors only
log stream --predicate 'subsystem == "com.moritzwade.upthere" && level == 16' --level error

# By component
log stream --predicate 'subsystem == "com.moritzwade.upthere" && category == "FlightService"' --level debug
```

## Requirements Management

Requirements are documented in `Requirements/` as Markdown files with YAML frontmatter. See [`Requirements/README.md`](Requirements/README.md) for the full specification.

### ID Prefixes

| Prefix | Category | Directory |
|--------|----------|-----------|
| `SYSREQ-*` | System | `core/` |
| `UIREQ-*` | User Interface | `ui/` |
| `NFREQ-*` | Non-Functional | `non-functional/` |

### Keeping Requirements Up to Date

- **When adding or changing a feature**, update the corresponding requirement file to reflect the new behavior
- **When a requirement's behavior changes**, update its scenarios, acceptance criteria, and source file references
- **When adding new functionality not yet covered by a requirement**, create a new requirement file with the next available ID in the appropriate category
- **When deprecating a feature**, update the requirement status to `deprecated`
- **Update `Requirements/README.md`** whenever you add, remove, or rename requirement files (keep the index table in sync)
- Requirements and code should stay in sync — treat outdated requirements as a bug

## Build and Run

`UpThere.xcodeproj` is **generated** and not committed. Run `xcodegen generate` in every new worktree and after adding or removing files or changing `project.yml`.

```bash
# iOS
xcodebuild -project UpThere.xcodeproj -scheme UpThere \
  -destination 'platform=iOS Simulator,name=iPhone 17' build

# macOS
xcodebuild -project UpThere.xcodeproj -scheme UpThereMac \
  -destination 'platform=macOS,arch=arm64' build
```

### Run in the Simulator (command line)

Pick a simulator that is shut down (`xcrun simctl list devices available`) and use its UDID everywhere:

```bash
xcodebuild -project UpThere.xcodeproj -scheme UpThere \
  -destination 'platform=iOS Simulator,id=<UDID>' \
  -derivedDataPath build/xcode build

xcrun simctl bootstatus <UDID> -b
xcrun simctl install <UDID> build/xcode/Build/Products/Debug-iphonesimulator/UpThere.app
xcrun simctl privacy <UDID> grant location com.moritzwade.upthere
xcrun simctl location <UDID> set 50.03,8.57
xcrun simctl launch --terminate-running-process <UDID> com.moritzwade.upthere
xcrun simctl io <UDID> screenshot /tmp/upthere.png
xcrun simctl shutdown <UDID>
```

## Git and GitHub Workflow

- Branch from current `origin/main`, name like `feat/…` or `fix/…`. If your tool already created a branch for the session, keep its name.
- Every agent works in its own worktree, see "Parallel Agents".
- Issues: every feature or bug gets an issue with a label (`enhancement`, `bug`, `technical`, `documentation`) and short acceptance criteria as a checklist.
- PRs: small, one issue each. The body contains a clear summary and `Closes #n` (or `Refs #n` when partial). The title uses the gitmoji format and reads well as a commit message, since PRs are squash-merged unless history matters.
- **Multi-issue instructions deliver open PRs, not merges.** Implement the issues one after another and open one PR per issue, branched off current `main`, or stacked on the previous branch when the issues build on each other. Never wait for a merge and never merge to make room for the next issue. Once the last PR is open, stop for review.
- **Head branches are deleted automatically on merge** (repo setting `delete_branch_on_merge`). Keep it enabled. If a merged PR's branch survived anyway, delete it with `git push origin --delete <branch>`, then run `git fetch --prune`.
- **Definition of done.** A feature is done when it can be reached and was seen working in the running app, not when its code and tests exist. Say in the PR what you checked and how. Name anything you could not check, and use `Refs #n` instead of `Closes #n` while an acceptance criterion is open. Changes without a visible effect are done with tests.

### Parallel Agents

Several agents may work in this repo at the same time.

- **Check where you are before changing files:** `git rev-parse --path-format=absolute --git-dir --git-common-dir` prints two different paths inside a worktree and the same path twice in the main folder.
  - Already in a worktree: stay there. Never create a second one.
  - In the main folder: move into a new worktree first (in Claude Code with the `EnterWorktree` tool, otherwise `git worktree add` under `.claude/worktrees/`). Work in the main folder only if the user asks for it.
- One issue, one worktree, one branch, one PR. Check `git worktree list` first and continue in the issue's worktree if it already has one.
- Stay within the issue's scope. If the fix needs other files, check the open PRs for overlap first and mention it in your PR. Never touch another agent's worktree or branch.
- `project.yml` and `Requirements/README.md` conflict easily. Avoid changing them in several open PRs at once.
- Use your own simulator and pass its UDID to every `simctl` and `xcodebuild` command. `booted` is ambiguous as soon as two are running. Shut down only the one you started, never `all`.
- Worktrees are removed by the tool that created them or by the user.

## CI

- GitHub Actions runs the tests for iOS and macOS on every pull request that targets `main` and on every push to `main`. Stacked PRs get no CI until their base changes to `main`.
- The ruleset on `main` requires the checks `test (iOS, UpThere)` and `test (macOS, UpThereMac)`, a linear history, and a branch that is up to date with `main`. Renaming the job or its matrix values blocks merging.
- **Build both targets and run all tests locally before every push.** Fix failures before pushing, or name them in the PR if they are not caused by the change.
- macOS runners are scarce, and GitHub cancels jobs that wait too long for one. Push when the work is complete instead of after every step, and update only the PR that is merged next, not all open ones. A check that was cancelled for this reason needs a re-run, not a fix.

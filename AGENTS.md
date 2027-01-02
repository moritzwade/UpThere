# AGENTS.md: UpThere

Guidelines for humans and AI agents working on UpThere.

## What this project is

UpThere is a real-time flight tracker for iOS and macOS. It shows flights near the user
with data from OpenSky, and details from AviationStack. The repo is public.

## Project rules (never violate)

1. **The app must work without an account.** OpenSky works anonymously. Tests never use
   the network (`MockURLProtocol`).
2. **Never show or commit a real location**, for example in screenshots, logs or
   fixtures. Test data may contain public flight data.
3. **Credentials are stored only in the Keychain** via `SecretStore`. For development they
   may also come from environment variables, which are never committed.
4. **Never use `print()`.** Use `AppLogger`, and add logging to new features. Mark only
   values that are not sensitive as `privacy: .public`. Levels and commands:
   [docs/development.md](docs/development.md).

Different from the shared rules below:

- **PRs are squash-merged.** `main` requires a linear history and a branch that is up to
  date with `main`.
- **Labels** are `enhancement`, `bug`, `technical` and `documentation`.

<!-- shared-rules:start version=3 modules=parallel-agents,ui checksum=be361d52f298 -->
<!-- Managed by the setup-repo skill. Change these rules in the agent-scaffolding repo,
     not here. Project rules win where the two differ. -->

## Shared rules (never violate)

1. **No credentials and no personal data** in the repo, issues or PRs. This
   includes real locations, device names and IDs, and signing team IDs. Test data
   is synthetic. Write every file as if the repo were public.
2. **Credentials live only in the secure storage of the platform** and are never
   logged: not by the app, not in tests, not in CI.
3. **Never commit to `main`, never merge pull requests.** Every change goes
   through a branch and a PR. Merging, closing and force-pushing stay with the user
   unless they explicitly ask for that exact operation. You may push
   further commits to a PR you opened.
4. **Keep logic apart from input and output**, such as screens or the command line, in
   code that can be tested without starting the program.
5. **Work must be possible without an account or network.** Use mock data, and
   never let tests call a real service.
6. **Do not guess the behavior of external APIs.** If one behaves differently than
   documented, open an issue with what you observed and ask.
7. **Plans live in GitHub issues only.** Committed files describe current
   behavior, constraints, decisions and process, never "later" or "planned".
8. **Keep the documentation true.** A PR that changes something the README or
   another document describes updates it in the same PR.
9. If a decision is ambiguous, needs an account or needs a secret, **ask the
   user** instead of guessing.
10. **Log enough to find a bug from the log alone**, for people and for agents. Log
    important decisions, state changes and every error, with a level and the context
    needed to understand them. Detailed output can be turned on, and the log can be read
    from the command line. Never drop an error silently, and never log personal data.

## Asking the user

- Decide or look up what you can yourself. If there is one clear recommendation,
  follow it and mention it.
- When a question has a few clear answers, offer options instead of plain text (in
  Claude Code: the `AskUserQuestion` tool, otherwise a short numbered list). Put
  the recommended option first and mark it.
- Make the question and its options understandable on their own. They are often
  read on a phone.

## Git and GitHub

- Use the `gh` CLI for all GitHub operations.
- Branch from current `origin/main`, name like `feat/…` or `fix/…`.
  If your tool already created a branch for the session, keep its name.
- Commit messages: `<gitmoji> <verb-based title>`, for example `✨ Add search by name`.
- PR titles look the same and end with the issue: `✨ Add search by name (#12)`. Leave
  the number out only if there is no issue.
- Every feature or bug has an issue with a label (`feature`, `bug`, `later`) and
  short acceptance criteria as a checklist.
- PRs are small and cover one issue each. The body contains `Closes #n`, or
  `Refs #n` while an acceptance criterion is open.
- Several issues in one instruction mean several open PRs, not merges. Branch each
  from `main`, or stack them when they build on each other, then stop for review.
- PRs that build on each other become one GitHub stack, so that the user can merge all
  of them with one click. Base each PR on the branch below it, link them from bottom to
  top, then mark every one ready, so that CI runs for all:
  `gh api repos/<owner>/<repo>/stacks -F 'pull_requests[]=12' -F 'pull_requests[]=13'`.
  Add later PRs with `…/stacks/<number>/add`. If GitHub asks for a rebase of the stack,
  tell the user to click "Rebase stack".
- PRs are merged with a merge commit. Head branches are deleted on merge.
- **Run `scripts/check-local.sh` before every push.** Fix failures, or name them in
  the PR if your change did not cause them.
- **Definition of done:** a feature is done when it was seen working in the running
  program, not when its code and tests exist. Say in the PR what you checked and
  how, and name what you could not check.

## Parallel agents

Several agents may work in this repo at the same time.

- **Check where you are before changing files:**
  `git rev-parse --path-format=absolute --git-dir --git-common-dir` prints two
  different paths inside a worktree and the same path twice in the main folder.
  - Already in a worktree: stay there. Never create a second one.
  - In the main folder: move into a new worktree first (in Claude Code with the
    `EnterWorktree` tool, otherwise `git worktree add` under `.claude/worktrees/`).
    Work in the main folder only if the user asks for it.
- One issue, one worktree, one branch, one PR. Check `git worktree list` first and
  continue in the issue's worktree if there is one.
- Stay within the scope of the issue. If you need files outside it, check the open
  PRs for overlap and mention it in your PR. Never touch another agent's worktree
  or branch.
- Only one open PR at a time should change a file that conflicts easily (the
  project's own list is under "Architecture"). Ask the user if yours is the second.
- Worktrees are removed by the tool that created them or by the user.

## User interface changes

- A PR that adds or reworks UI shows images of the result for every variant it
  affects (light and dark, each platform); for a rework, before and after. Use
  synthetic data only.
- Update screenshots in the README that no longer match. Ask before adding new
  ones.

<!-- shared-rules:end -->

## Architecture

MVVM with SwiftUI and `@Observable` (iOS 17+, macOS 14+), Swift 5.9.

```
UpThere/
├── App/          @main entry point
├── Demo/         synthetic flights for UI tests and images, debug builds only
├── Models/       data models
├── Services/     network, location, logging, credentials
├── ViewModels/   @Observable view models
└── Views/        SwiftUI views, kept thin
UpThereTests/     tests, with TestHelpers/ (fixtures) and MockData/ (MockURLProtocol)
UpThereUITests/   UI tests of the main flows, iOS only
```

- `FlightService` is an `actor`. It gets OAuth2 tokens and refreshes them itself.
- Platform-specific code uses `#if os(macOS)` and `#if os(iOS)`.
- `project.yml` conflicts easily.
- Why things work the way they do, and the limits of the APIs: [docs/behavior.md](docs/behavior.md).

## Build and test

`UpThere.xcodeproj` is generated and not committed. Run `xcodegen generate` in every new
worktree, and after adding or removing files or changing `project.yml`.

```sh
scripts/check-local.sh   # all tests for iOS and macOS, before every push
scripts/ui-tests.sh      # UI tests in the simulator, after changes to screens

xcodebuild -project UpThere.xcodeproj -scheme UpThere \
  -destination 'platform=iOS Simulator,id=<UDID>' test
xcodebuild -project UpThere.xcodeproj -scheme UpThereMac \
  -destination 'platform=macOS' test
```

- Tests use Swift Testing (`@Test`, `#expect`), not XCTest. Inject a `URLSession` through
  `FlightService(credentials:session:)` and use the fixtures in `TestData`.
- UI tests (`UpThereUITests`) are the exception and use XCTest, because XCUITest needs it.
  They run locally only, not in CI, because macOS runners are scarce. Keep them few.
- The launch argument `-demo` starts a debug build with synthetic flights and a fixed
  location. Use it for UI tests and for images in PRs.
- Use your own simulator: one that is shut down, addressed by its UDID. Shut down only the
  one you started, never `all`.
- Running the app in the simulator: [docs/development.md](docs/development.md).

## CI

- GitHub Actions tests iOS and macOS on pull requests to `main`, not again after merging.
  Drafts run nothing. PRs that only change documentation or scripts pass without testing.
- In a stack, CI runs for every PR once it is linked, but linking alone starts no run.
  Open the PRs as drafts, link them, then mark them ready.
- `main` requires the checks `test (iOS, UpThere)` and `test (macOS, UpThereMac)`. Renaming
  the job or its matrix values blocks merging.
- macOS runners are scarce. Push when the work is complete. Outside a stack, update only the
  PR that is merged next. A check that was cancelled while waiting needs a re-run, not a fix.

# NCode Desktop — verification
## What was implemented
AppKit UI targets macOS 10.13 on x86_64. Uses actual local Codex app-server stdio JSON-RPC, not a cloud proxy or model substitute. Authentication and policy stay with Codex. Command and file approvals require an explicit choice; new unsupported request types fail closed.

## Evidence before macOS CI
- Official Codex 0.180.0 Linux x86_64 CLI archive verified against the GitHub release SHA-256 `5e71d014a798f154f0bf569f7b3b580b6506ddc3981fadbe8c7947c9bb8ea008`. Its generated JSON schema was used to verify message, session, model and approval methods.
- Real CLI subprocess, newline JSON: initialize, thread/list, model/list (12 visible anonymous catalog entries, not an account entitlement test), and account/read succeeded. thread/start was attempted under a private temporary home with read-only sandbox and was blocked by the Linux bubblewrap helper (socket-dir ownership/mode check). No sandbox bypass was used, and no live generation was attempted.
- Local deterministic engine and window protocol fixtures exercised synthetic request/response sequences, including UTF-8, command/diff, interruption, session resume, and literal shell-like user text. Syntax and plist/icon structure checks performed on Linux. Markdown regular expression patterns validated with ICU. The Objective-C/AppKit test executables require a real macOS runner.
- No credentials, real transcripts or unrelated personal files are distributed.

## Mac CI acceptance
The workflow compiles with a 10.13 deployment target and treats unguarded new APIs as errors, checks Mach-O and bundle minimum version, runs storage, engine and end-to-end AppKit window tests, then packages the application. Test screenshots show only local synthetic data. Follow the workflow run status and test logs for the actual result.

## Remaining physical-device acceptance
A successful modern Intel macOS CI build is not a physical High Sierra test. Install the separate compatible Codex CLI, open the GUI on an actual 10.13.6 Mac, sign in through the CLI if needed, choose an empty project, send a prompt with an entitled model, confirm stream/history/resume/stop and review a denied permission request. Account access is not enlarged by this GUI. The client cannot repair an incompatible CLI binary itself.

## Previous native CI, 27 December 2026
The preceding version of this same AppKit source was built successfully on the Mac Intel runner: NCode-Codex run 52104911030. All three native test suites and UI smoke passed, and the actual .app ZIP checksum verified. Actual native screenshots from this run are included in docs/images. This 1.0 package updates the app version and standalone repository packaging; its own build must be verified separately.

## 1.1 visual revision
The transcript uses custom native rounded backgrounds around rendered text: cyan user message on the right, graphite Codex message on the left. Additional UI tests inspect the real rendered text role attributes, panel bounds, right/left geometry, colors, visible stream, and compact-window layout. These tests run before the release job.

## 1.2 usability and account widgets
Added a redesigned history sidebar, two visible model switchers backed by the returned server model catalog, optional lightweight native snow animation, local nickname and greeting, and 5-hour / weekly remaining percentages from the Codex app-server response. Rate windows are mapped by their actual durations; missing or invalid values display a dash. The updated UI test uses a synthetic account and exact fixture model/rate-limit responses, verifies both percentages, greeting, visible model controls, and exercises selected-model turns, default-model turns, resume and stop. No real account data is included in screenshots.

## 1.2.1 layout follow-up
Sidebar titles are rendered on one line even when the first prompt contains newlines, leaving space for the project and time metadata. The original conversation title remains in history.

## 1.2.2 navigation follow-up
The active session uses the same cyan accent as a user message, and the top search and sidebar controls remain available while the sidebar is collapsed.

## 1.2.3 monochrome account and navigation
Both remaining-quota arcs share white ink in dark mode (dark charcoal in light mode), preserving separate 5-hour and weekly tracks and unknown states. The account percentages are larger, and the header navigation uses neutral backgrounds and monochrome icons. Rate badge tests verify the theme-aware neutral foreground.

## 1.2.4 focused workspace
Removed duplicate header model selector, welcome suggestions and duplicate workspace labels. Model selection remains in the composer; header navigation is icon-only with accessible labels and tooltips, and the folder remains visible. Existing stream, stop, history and account tests continue to exercise the actual controls.

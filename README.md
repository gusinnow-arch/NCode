<div align="center">

<img src="Resources/NCode.png" width="116" alt="NCode icon">

# Codex NCode

### Native Codex for your Mac.

**A focused workspace for coding with Codex CLI, built with AppKit.**

![macOS 10.13 target](https://img.shields.io/badge/macOS-10.13%2B-24272c?style=flat-square&logo=apple)
![Intel x86_64](https://img.shields.io/badge/Intel-x86__64-5865f2?style=flat-square)
![AppKit](https://img.shields.io/badge/UI-native%20AppKit-a3a6b0?style=flat-square)
![Codex CLI](https://img.shields.io/badge/Codex%20CLI-0.180.0-35b88f?style=flat-square)

[**Download NCode 1.2.2**](https://github.com/gusinnow-arch/NCode/releases/tag/v1.2.2) · [Инструкция / Build guide](BUILD.md) · [Codex CLI for legacy Macs](https://github.com/gusinnow-arch/NCode-Codex/tree/fix/high-sierra-0180)

</div>

---

## Your code, your Mac

NCode is a native graphical shell for an installed Codex CLI. Work in a familiar chat layout with a project folder, your real Codex sessions, live replies and visible changes.

| Workspace | Codex connection |
| --- | --- |
| Collapsible session history and search | Real app-server JSON-RPC over local stdio |
| Dark and light themes, Russian and English | Model choices supplied by your CLI |
| Markdown, code copy, command output and diffs | Explicit approvals, interrupt and resume |
| Local settings, nickname and optional snowfall | Real 5-hour / weekly remaining limits, when supplied by Codex |

## Screenshots

Actual AppKit windows captured during automated UI tests using synthetic local messages. The screenshots below are real native CI windows from NCode 1.2.2. The account and model names and percentages visible in the screenshots are synthetic test data; the installed app uses your Codex account.

<div align="center">

<img src="docs/images/start.png" alt="NCode welcome window" width="960">

<img src="docs/images/transcript.png" alt="NCode conversation, diff, and command output" width="960">

</div>

## Install

1. Download and unpack the Intel `NCode.app`.
2. Install a compatible Codex CLI. Sign in through the CLI if needed.
3. Launch NCode, select your project and type a message.

**No sudo. No Electron. No extra API service.**

NCode targets Intel macOS 10.13 with native AppKit. Automated tests run on a modern Intel macOS runner. Physical High Sierra verification is still required: check both the GUI and your CLI on your device. Model access depends on your Codex account. Modern official Codex binaries can require newer macOS; the [NCode CLI backport](https://github.com/gusinnow-arch/NCode-Codex/tree/fix/high-sierra-0180) is a separate project.

## Build from source

```bash
bash scripts/build.sh
bash Tests/test.sh
open build/NCode.app
```

[Detailed compatibility and testing report](QA.md) · [Architecture](Sources/Engine/PROTOCOL.md)

---

NCode UI by gusinnow-arch. Codex is created by OpenAI; this independent project is a graphical client, not an official OpenAI application.

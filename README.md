# Oolha

Speak Egyptian Arabic mixed with English, and clean English is typed where your
cursor is. This repository holds the finished apps and
[the site](https://iknevo.github.io/oolha-downloads/).

To translate, you also need [Claude Code](https://claude.com/claude-code) or
[OpenCode](https://opencode.ai) on your computer, signed in.

**macOS** 15 or later on Apple silicon, and **Linux** on 64-bit Intel or AMD:

```sh
curl -fsSL https://iknevo.github.io/oolha-downloads/install.sh | sh
```

**Windows** on 64-bit Intel or AMD, in PowerShell:

```powershell
irm https://iknevo.github.io/oolha-downloads/install.ps1 | iex
```

Oolha updates itself: choose **Restart to Update** in its menu. From version 3.9.2
or older on a Mac, or 3.9.4 or older on Windows and Linux, run the same command
again.
Windows and Linux are early: neither has been tried with real speech yet.

The Mac app is also under
[Releases](https://github.com/iknevo/oolha-downloads/releases/latest). macOS
blocks it the first time: open System Settings, Privacy & Security, and press
**Open Anyway**.

MIT licensed; see [LICENSE](LICENSE) and
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Oolha isn't made or endorsed by
Anthropic or OpenCode.

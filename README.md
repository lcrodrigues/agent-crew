# Agent Crew

A macOS menu bar app that shows a little character for every Claude Code agent that is working. Each character wears its project's icon, shows a "?" when the agent is waiting for you, and opens the session when clicked.

Switch styles (pixel art or vector) and editions (office, casino, city street) from the ⚒ menu.

## Install

Requires macOS, Xcode command line tools (`xcode-select --install`) and Claude Code.

```bash
git clone https://github.com/lcrodrigues/agent-crew.git
cd agent-crew
./install.sh
```

Characters appear from your next message to Claude Code.

To remove: `./uninstall.sh` (add `--purge` to also delete `~/.agent-crew`).

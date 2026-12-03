# Agent Crew

A macOS menu bar app that shows a little character for every Claude Code agent that is working. Each character wears its project's icon, shows a "?" when the agent is waiting for you, and opens the session when clicked.

Switch styles (pixel art or vector) and editions (office or city street) from the menu bar icon.

![Office, vector style](docs/office-vector.png)

| Pixel art | City street |
|---|---|
| ![Office, pixel art](docs/office-pixel.png) | ![City street](docs/street.png) |

Characters float over your screen, or live in the window:

![Vector characters](docs/characters-vector.png)
![Pixel art characters](docs/characters-pixel.png)

## Install

Requires macOS, Xcode command line tools (`xcode-select --install`) and Claude Code.

```bash
git clone https://github.com/lcrodrigues/agent-crew.git
cd agent-crew
./install.sh
```

Characters appear from your next message to Claude Code.

To remove: `./uninstall.sh` (add `--purge` to also delete `~/.agent-crew`).

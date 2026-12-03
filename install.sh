#!/bin/zsh
# Instala o Agent Crew: compila, instala o app (abre no login), cria a configuração e adiciona
# os hooks ao ~/.claude/settings.json sem mexer nos hooks que já existem.
# Rodar de novo é seguro: atualiza o app e não duplica nada.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "$(uname)" != "Darwin" ]]; then
  echo "O Agent Crew só roda no macOS."; exit 1
fi
if ! command -v swiftc >/dev/null 2>&1; then
  echo "Falta o compilador Swift. Instale as ferramentas do Xcode e rode de novo:"
  echo "  xcode-select --install"
  exit 1
fi

./build.sh --login

# pastas de projeto: detecta as da pasta pessoal e junta à configuração
python3 tools/detect-roots.py

# hooks do Claude Code
python3 - <<'EOF'
import json, os, shutil
path = os.path.expanduser("~/.claude/settings.json")
os.makedirs(os.path.dirname(path), exist_ok=True)
settings = {}
if os.path.exists(path):
    with open(path) as f:
        settings = json.load(f)
    backup = path + ".bak-agent-crew"
    if not os.path.exists(backup):
        shutil.copy(path, backup)
        print("Backup do settings.json:", backup)
command = '"' + os.path.expanduser("~/.agent-crew/bin/crew-hook") + '"'
events = ["UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure", "PermissionRequest", "Stop", "SessionEnd"]
hooks = settings.setdefault("hooks", {})
added = 0
for event in events:
    groups = hooks.setdefault(event, [])
    if any("crew-hook" in h.get("command", "") for g in groups for h in g.get("hooks", [])):
        continue
    groups.append({"matcher": "", "hooks": [{"type": "command", "command": command, "timeout": 5}]})
    added += 1
with open(path, "w") as f:
    json.dump(settings, f, indent=2, ensure_ascii=False)
    f.write("\n")
print("Hooks adicionados:", added, "de", len(events), "(os outros já estavam lá)")
EOF

echo
echo "Pronto. Procure o ⚒ na barra de menus."
echo "Os bonecos aparecem a partir da próxima mensagem que você mandar ao Claude Code."

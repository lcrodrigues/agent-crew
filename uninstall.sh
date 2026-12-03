#!/bin/zsh
# Remove o Agent Crew: para o app, tira o início automático, apaga o app e o binário do hook e
# retira só os hooks do Agent Crew do ~/.claude/settings.json.
#   ./uninstall.sh           mantém ícones, cores e configuração em ~/.agent-crew
#   ./uninstall.sh --purge   apaga ~/.agent-crew inteiro
set -euo pipefail

launchctl bootout "gui/$(id -u)/co.singularapps.agent-crew" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/co.singularapps.agent-crew.plist"
rm -rf "$HOME/Applications/Agent Crew.app"
rm -rf "$HOME/.agent-crew/bin" "$HOME/.agent-crew/sessions"

python3 - <<'EOF'
import json, os
path = os.path.expanduser("~/.claude/settings.json")
if not os.path.exists(path):
    raise SystemExit
with open(path) as f:
    settings = json.load(f)
hooks = settings.get("hooks", {})
removed = 0
for event in list(hooks):
    kept = []
    for group in hooks[event]:
        inner = [h for h in group.get("hooks", []) if "crew-hook" not in h.get("command", "")]
        removed += len(group.get("hooks", [])) - len(inner)
        if inner:
            group["hooks"] = inner
            kept.append(group)
    if kept:
        hooks[event] = kept
    else:
        del hooks[event]
with open(path, "w") as f:
    json.dump(settings, f, indent=2, ensure_ascii=False)
    f.write("\n")
print("Hooks removidos:", removed)
EOF

if [[ "${1:-}" == "--purge" ]]; then
  rm -rf "$HOME/.agent-crew"
  echo "Removido, incluindo ~/.agent-crew."
else
  echo "Removido. Ícones, cores e configuração continuam em ~/.agent-crew (use --purge para apagar)."
fi

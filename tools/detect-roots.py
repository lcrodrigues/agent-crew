"""Procura na pasta pessoal as pastas que guardam vários projetos e as junta à configuração do
Agent Crew (~/.agent-crew/config.json), sem tirar nada que já esteja lá.

Um projeto é um repositório git, ou uma pasta (de cliente, por exemplo) com repositórios dentro.
Uma pasta com pelo menos dois projetos vira pasta-raiz. A busca vai até dois níveis abaixo da
pasta pessoal e não entra em pastas-raiz já encontradas nem dentro de repositórios.
"""
import json
import os

HOME = os.path.expanduser("~")
CONFIG = os.path.join(HOME, ".agent-crew", "config.json")
DEFAULTS = ["~/Projects", "~/code", "~/dev", "~/Developer", "~/src", "~/repos"]
SKIP = {"Library", "Applications", "Music", "Movies", "Pictures", "Public", "node_modules", "Pods", "build", "dist"}


def subdirs(path):
    try:
        names = sorted(os.listdir(path))
    except OSError:
        return []
    out = []
    for n in names:
        full = os.path.join(path, n)
        if n.startswith(".") or n in SKIP or os.path.islink(full) or not os.path.isdir(full):
            continue
        out.append(full)
    return out


def is_repo(path):
    return os.path.exists(os.path.join(path, ".git"))


def is_project(path):
    return is_repo(path) or any(is_repo(c) for c in subdirs(path))


def scan(path, depth, found):
    for d in subdirs(path):
        if is_repo(d):
            continue
        count = sum(1 for c in subdirs(d) if is_project(c))
        if count >= 2:
            found[d] = count
        elif depth < 2:
            scan(d, depth + 1, found)


def short(p):
    return "~" + p[len(HOME):] if p.startswith(HOME) else p


def main():
    found = {}
    scan(HOME, 1, found)

    config = {"roots": list(DEFAULTS), "gitFallback": True}
    if os.path.exists(CONFIG):
        with open(CONFIG) as f:
            config = json.load(f)
    roots = config.setdefault("roots", list(DEFAULTS))
    known = {os.path.normpath(os.path.expanduser(r)) for r in roots}
    added = [short(p) for p in sorted(found) if os.path.normpath(p) not in known]
    roots.extend(added)
    config.setdefault("gitFallback", True)
    os.makedirs(os.path.dirname(CONFIG), exist_ok=True)
    with open(CONFIG, "w") as f:
        json.dump(config, f, indent=2, ensure_ascii=False)
        f.write("\n")

    print()
    if found:
        print("Pastas de projeto encontradas:")
        for p in sorted(found, key=lambda p: (-found[p], p)):
            mark = " (adicionada à configuração)" if short(p) in added else ""
            print(f"  {short(p)}: {found[p]} projetos{mark}")
    else:
        print("Nenhuma pasta com vários projetos encontrada; valem as pastas padrão.")
    print("Repositórios git fora dessas pastas aparecem com o nome do repositório.")
    print("Para mudar as pastas:", short(CONFIG))


if __name__ == "__main__":
    main()

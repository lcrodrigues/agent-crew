// crew-hook: chamado pelos hooks do Claude Code. Lê o evento em JSON no stdin e
// mantém um arquivo por sessão em ~/.agent-crew/sessions enquanto o agente trabalha.
// Nunca escreve no stdout e sempre sai com 0, para não interferir na sessão.
import Foundation

let home = NSHomeDirectory()
let sessionsDir = home + "/.agent-crew/sessions"
let fm = FileManager.default

/// Configuração em ~/.agent-crew/config.json (tudo opcional):
///   "roots": pastas cujas subpastas são projetos (padrão: ~/Projects, ~/code, ~/dev, ~/Developer, ~/src, ~/repos)
///   "gitFallback": fora delas, usar o nome do repositório git como projeto (padrão: true)
struct Config {
    var roots: [String]
    var gitFallback: Bool
}

func loadConfig() -> Config {
    var roots = ["~/Projects", "~/code", "~/dev", "~/Developer", "~/src", "~/repos"]
    var gitFallback = true
    if let data = fm.contents(atPath: home + "/.agent-crew/config.json"),
       let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
        if let r = o["roots"] as? [String], !r.isEmpty { roots = r }
        if let g = o["gitFallback"] as? Bool { gitFallback = g }
    }
    let expanded = roots.map { (($0 as NSString).expandingTildeInPath as NSString).standardizingPath }
    return Config(roots: expanded, gitFallback: gitFallback)
}

let config = loadConfig()

/// Projeto pela pasta-raiz: a primeira pasta abaixo de uma das raízes.
func projectInRoots(_ path: String) -> (name: String, dir: String)? {
    let std = (path as NSString).standardizingPath
    for root in config.roots where std.hasPrefix(root + "/") {
        let rest = std.dropFirst(root.count + 1)
        guard let first = rest.split(separator: "/").first else { continue }
        let name = String(first)
        if name.hasPrefix(".") { continue }
        var isDir: ObjCBool = false
        let dir = root + "/" + name
        guard fm.fileExists(atPath: dir, isDirectory: &isDir), isDir.boolValue else { continue }
        return (name, dir)
    }
    return nil
}

/// Raiz do repositório git que contém `path`. Num worktree, devolve o repositório principal.
func repoRoot(from path: String) -> String? {
    var dir = (path as NSString).standardizingPath
    for _ in 0..<16 {
        let git = dir + "/.git"
        var isDir: ObjCBool = false
        if fm.fileExists(atPath: git, isDirectory: &isDir) {
            if isDir.boolValue { return dir }
            guard let text = try? String(contentsOfFile: git, encoding: .utf8),
                  let line = text.split(separator: "\n").first(where: { $0.hasPrefix("gitdir:") }) else { return dir }
            var target = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
            if !target.hasPrefix("/") { target = dir + "/" + target }
            target = (target as NSString).standardizingPath
            // .../repo/.git/worktrees/<nome> -> .../repo
            if let r = target.range(of: "/.git/") { return String(target[..<r.lowerBound]) }
            return dir
        }
        let parent = (dir as NSString).deletingLastPathComponent
        if parent == dir { break }
        dir = parent
    }
    return nil
}

/// Projeto de uma pasta: pela pasta-raiz; senão (com gitFallback), pelo repositório git.
func resolveProject(_ path: String) -> (name: String, dir: String)? {
    if let p = projectInRoots(path) { return p }
    guard let repo = repoRoot(from: path) else { return nil }
    if let p = projectInRoots(repo) { return p }   // worktree guardado fora da pasta-raiz
    guard config.gitFallback, repo != home else { return nil }
    let name = (repo as NSString).lastPathComponent
    return name.isEmpty ? nil : (name, repo)
}

func activity(tool: String, input: [String: Any]) -> String {
    let path = (input["file_path"] as? String) ?? (input["notebook_path"] as? String)
    let file = path.map { ($0 as NSString).lastPathComponent }
    switch tool {
    case "Edit", "MultiEdit", "NotebookEdit": return "editando " + (file ?? "um arquivo")
    case "Write": return "escrevendo " + (file ?? "um arquivo")
    case "Read": return "lendo " + (file ?? "um arquivo")
    case "Bash":
        if let d = input["description"] as? String, !d.isEmpty { return String(d.prefix(60)) }
        return "rodando um comando"
    case "Grep", "Glob": return "procurando no código"
    case "Agent", "Task": return "delegando a um subagente"
    case "WebSearch", "WebFetch": return "pesquisando na web"
    default:
        if tool.hasPrefix("mcp__") { return "usando " + (tool.components(separatedBy: "__").last ?? tool) }
        return "usando " + tool
    }
}

let input = FileHandle.standardInput.readDataToEndOfFile()
guard let event = (try? JSONSerialization.jsonObject(with: input)) as? [String: Any],
      let rawId = event["session_id"] as? String else { exit(0) }
let sid = String(rawId.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
guard !sid.isEmpty else { exit(0) }

let name = event["hook_event_name"] as? String ?? ""
let cwd = event["cwd"] as? String ?? fm.currentDirectoryPath
let file = sessionsDir + "/" + sid + ".json"
let now = Date().timeIntervalSince1970
let env = ProcessInfo.processInfo.environment

func loadState() -> [String: Any] {
    guard let data = fm.contents(atPath: file),
          let old = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [:] }
    return old
}

func save(_ state: [String: Any]) {
    try? fm.createDirectory(atPath: sessionsDir, withIntermediateDirectories: true)
    if let out = try? JSONSerialization.data(withJSONObject: state, options: [.sortedKeys]) {
        try? out.write(to: URL(fileURLWithPath: file), options: .atomic)
    }
}

/// A mensagem final termina com uma pergunta ao usuário? Olha as últimas linhas com texto,
/// ignorando código entre crases e URLs (que podem ter "?" sem ser pergunta).
func endsWithQuestion(_ text: String) -> Bool {
    var inFence = false
    var lines: [String] = []
    for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
        let line = raw.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("```") { inFence.toggle(); continue }
        if inFence || line.isEmpty { continue }
        lines.append(line)
    }
    for line in lines.suffix(4) {
        var clean = line.replacingOccurrences(of: "`[^`]*`", with: "", options: .regularExpression)
        clean = clean.replacingOccurrences(of: "[A-Za-z][A-Za-z0-9+.-]*://\\S*", with: "", options: .regularExpression)
        clean = clean.replacingOccurrences(of: "\\]\\([^)]*\\)", with: "]", options: .regularExpression)   // links markdown
        if clean.contains("?") || clean.contains("？") { return true }
    }
    return false
}

if name == "Stop" || name == "SessionEnd" {
    // Turno que termina com uma pergunta na caixa de próximo passo: o boneco fica esperando.
    var old = loadState()
    let lastText = event["last_assistant_message"] as? String ?? ""
    let asks = old["ask_pending"] as? Bool == true || endsWithQuestion(lastText)
    if name == "Stop", asks, old["project"] != nil {
        old["ask_pending"] = nil
        old["wait_tool"] = nil
        old["state"] = "waiting"
        old["wait_started"] = now
        old["updated_at"] = now
        save(old)
    } else {
        try? fm.removeItem(atPath: file)
    }
    exit(0)
}

var state: [String: Any] = [:]
if name != "UserPromptSubmit" { state = loadState() }
if state["seed"] == nil {
    state["seed"] = Int.random(in: 0..<1_000_000)   // personagem sorteado a cada turno
    state["turn_started"] = now
}

let tool = event["tool_name"] as? String ?? ""
let toolInput = event["tool_input"] as? [String: Any] ?? [:]

switch name {
case "UserPromptSubmit":
    state["state"] = "working"
    state["activity"] = "pensando"
case "PreToolUse":
    // wrap_up com pergunta (campo "ask"): ao terminar o turno o agente fica aguardando uma decisão
    if tool.hasSuffix("wrap_up"), let ask = toolInput["ask"] as? String, !ask.isEmpty {
        state["ask_pending"] = true
    }
    if tool == "AskUserQuestion" || tool == "ExitPlanMode" {
        // pergunta ou plano: espera até ESTA ferramenta terminar, mesmo que outras rodem em paralelo
        state["state"] = "waiting"
        state["wait_tool"] = tool
        state["wait_started"] = now
    } else if state["wait_tool"] == nil {
        state["state"] = "working"
        state["activity"] = activity(tool: tool, input: toolInput)
    }
case "PermissionRequest":
    if state["wait_tool"] == nil {
        state["state"] = "waiting"
        state["wait_started"] = now
    }
case "PostToolUse", "PostToolUseFailure":
    if let pending = state["wait_tool"] as? String {
        guard tool == pending else { break }   // outra ferramenta terminou; a pergunta continua aberta
        state["wait_tool"] = nil
    }
    state["state"] = "working"
    state["activity"] = "pensando"
default:
    exit(0)
}

var project = resolveProject(cwd)
if project == nil, let p = (toolInput["file_path"] as? String) ?? (toolInput["notebook_path"] as? String) {
    project = resolveProject(p)
}
if let project {
    state["project"] = project.name
    state["project_dir"] = project.dir   // o app procura o ícone do projeto aqui
}

state["session_id"] = sid
state["cwd"] = cwd
state["updated_at"] = now
state["pid"] = Int(env["CLAUDE_PID"] ?? "") ?? Int(getppid())
state["entrypoint"] = env["CLAUDE_CODE_ENTRYPOINT"] ?? "cli"
if let host = env["CLAUDE_CODE_HOST_SESSION_ID"] { state["host_session"] = host }
if let term = env["TERM_PROGRAM"] { state["term"] = term }

save(state)
exit(0)

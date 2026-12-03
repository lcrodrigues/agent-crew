// Agent Crew: janela flutuante no canto inferior direito com um personagem por agente trabalhando.
import AppKit

// MARK: - Sessões

struct Session {
    let id: String
    let project: String
    let cwd: String
    let seed: Int
    let turnStarted: Date
    let updated: Date
    let activity: String
    let pid: Int32
    let entrypoint: String
    let hostSession: String?
    let term: String?
    var projectDir: String? = nil
    var waiting = false

    var character: Character { Character.allCases[seed % Character.allCases.count] }
    var casinoPlayer: CasinoPlayer { CasinoPlayer.allCases[seed % CasinoPlayer.allCases.count] }
    var characterLabel: String {
        if cytrynEdition { return Character.scooter.label }
        return casinoEdition ? casinoPlayer.label : character.label
    }
    var isDesktop: Bool { entrypoint == "claude-desktop" }
}

let sessionsDir = NSHomeDirectory() + "/.agent-crew/sessions"
let staleAfter: TimeInterval = 20 * 60

func isAlive(_ pid: Int32) -> Bool {
    pid > 0 && (kill(pid, 0) == 0 || errno == EPERM)
}

func loadSessions() -> [Session] {
    let fm = FileManager.default
    guard let names = try? fm.contentsOfDirectory(atPath: sessionsDir) else { return [] }
    let now = Date()
    var out: [Session] = []
    for name in names where name.hasSuffix(".json") {
        let path = sessionsDir + "/" + name
        guard let data = fm.contents(atPath: path),
              let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { continue }
        let updated = Date(timeIntervalSince1970: o["updated_at"] as? Double ?? 0)
        let pid = Int32(o["pid"] as? Int ?? 0)
        let waiting = o["state"] as? String == "waiting"
        // esperando resposta pode durar horas; trabalhando sem sinal por 20 min é sessão interrompida
        if !isAlive(pid) || now.timeIntervalSince(updated) > (waiting ? 12 * 3600 : staleAfter) {
            try? fm.removeItem(atPath: path)   // sessão morta ou interrompida sem avisar
            continue
        }
        guard waiting || o["state"] as? String == "working", let project = o["project"] as? String else { continue }
        out.append(Session(
            id: o["session_id"] as? String ?? name,
            project: project,
            cwd: o["cwd"] as? String ?? "",
            seed: o["seed"] as? Int ?? 0,
            turnStarted: Date(timeIntervalSince1970: o["turn_started"] as? Double ?? now.timeIntervalSince1970),
            updated: updated,
            activity: o["activity"] as? String ?? "",
            pid: pid,
            entrypoint: o["entrypoint"] as? String ?? "cli",
            hostSession: o["host_session"] as? String,
            term: o["term"] as? String,
            projectDir: o["project_dir"] as? String,
            waiting: waiting))
    }
    return out.sorted { ($0.turnStarted, $0.id) < ($1.turnStarted, $1.id) }
}

/// Branch atual (ou nome do worktree) da pasta da sessão.
func branch(for cwd: String) -> String? {
    let fm = FileManager.default
    var dir = (cwd as NSString).standardizingPath
    for _ in 0..<8 {
        let git = dir + "/.git"
        var isDir: ObjCBool = false
        if fm.fileExists(atPath: git, isDirectory: &isDir) {
            var gitDir = git
            if !isDir.boolValue {
                guard let text = try? String(contentsOfFile: git, encoding: .utf8),
                      let line = text.split(separator: "\n").first(where: { $0.hasPrefix("gitdir:") }) else { return nil }
                gitDir = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
                if !gitDir.hasPrefix("/") { gitDir = dir + "/" + gitDir }
            }
            guard let head = try? String(contentsOfFile: gitDir + "/HEAD", encoding: .utf8) else { return nil }
            let trimmed = head.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("ref: refs/heads/") { return String(trimmed.dropFirst("ref: refs/heads/".count)) }
            return String(trimmed.prefix(7))
        }
        let parent = (dir as NSString).deletingLastPathComponent
        if parent == dir { break }
        dir = parent
    }
    return nil
}

// MARK: - Abrir a sessão no clique

func parentPid(of pid: Int32) -> Int32? {
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
    guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
    return info.kp_eproc.e_ppid
}

let terminalBundles = [
    "Apple_Terminal": "com.apple.Terminal", "iTerm.app": "com.googlecode.iterm2",
    "vscode": "com.microsoft.VSCode", "ghostty": "com.mitchellh.ghostty",
    "WarpTerminal": "dev.warp.Warp-Stable", "WezTerm": "com.github.wez.wezterm",
    "Hyper": "co.zeit.hyper", "zed": "dev.zed.Zed",
]

func activate(bundle id: String) -> Bool {
    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first else { return false }
    return app.activate(options: [.activateAllWindows])
}

func open(_ s: Session) {
    if s.isDesktop {
        if let host = s.hostSession, host.range(of: "^local_[A-Za-z0-9-]{1,64}$", options: .regularExpression) != nil,
           let url = URL(string: "claude://code/continue?session=\(host)") {
            NSWorkspace.shared.open(url)
        } else {
            _ = activate(bundle: "com.anthropic.claudefordesktop")
        }
        return
    }
    // Sessão de terminal: sobe pelos processos pais até achar o app dono da janela.
    var pid = s.pid
    for _ in 0..<12 {
        if let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular {
            app.activate(options: [.activateAllWindows])
            return
        }
        guard let parent = parentPid(of: pid), parent > 1 else { break }
        pid = parent
    }
    if let term = s.term, let id = terminalBundles[term] { _ = activate(bundle: id) }
}

// MARK: - Desenho

func elapsed(_ since: Date) -> String {
    let s = Int(Date().timeIntervalSince(since))
    if s < 60 { return "há \(max(s, 1)) s" }
    if s < 3600 { return "há \(s / 60) min" }
    return "há \(s / 3600) h \(s % 3600 / 60) min"
}

let tipH: CGFloat = 74
/// Estilo dos bonecos, escolhido no menu ⚒: pixel art (padrão) ou vetorial.
var vectorStyle = UserDefaults.standard.string(forKey: "style") == "vector"
/// O app anda a 24 quadros por segundo; a pixel art troca de quadro a cada 3 (8 por segundo).
let fps = 24
let panelW: CGFloat = 500   // largo o bastante para a dica se deslocar perto da borda da tela
let tipMaxW: CGFloat = 300
var branchCache: [String: String?] = [:]

/// A vista de um boneco. No modo solto, cada boneco tem a própria janela transparente e anda pela tela
/// toda; no modo janela, todos são subvistas do palco e só andam dentro dele.
final class BuddyView: NSView {
    var session: Session
    var frameIndex = 0
    var hovered = false
    var dragging = false
    var onMoved: (() -> Void)?
    /// No escritório: esconde as pernas (o boneco está atrás da bancada) mas mantém o cenário inteiro,
    /// que fica apoiado no tampo.
    var benchCut = false
    /// Cytryn andando para a esquerda (desenho espelhado).
    var facingLeft = false
    private var pressMouse = NSPoint.zero
    private var pressOrigin = NSPoint.zero

    init(session: Session) {
        self.session = session
        super.init(frame: NSRect(x: 0, y: 0, width: panelW, height: cellH + tipH))
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Dentro do palco (modo janela) em vez de numa janela própria.
    var embedded: Bool { window != nil && window?.contentView !== self }

    var cellRect: NSRect {
        NSRect(x: (bounds.width - cellW) / 2, y: bounds.height - cellH - 2, width: cellW, height: cellH)
    }

    // Só o boneco recebe o mouse; o resto da vista (espaço da dica) deixa passar.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return cellRect.insetBy(dx: 4, dy: 0).contains(local) ? self : nil
    }

    /// Mantém o boneco inteiro dentro do palco.
    func clampInside() {
        guard embedded, let stage = superview else { return }
        let c = stage.convert(cellRect, from: self)
        var o = frame.origin
        if c.minX < 0 { o.x -= c.minX } else if c.maxX > stage.bounds.width { o.x -= c.maxX - stage.bounds.width }
        if c.minY < 0 { o.y -= c.minY } else if c.maxY > stage.bounds.height { o.y -= c.maxY - stage.bounds.height }
        setFrameOrigin(o)
    }

    /// Escala da vista dentro do palco (bonecos menores no escritório).
    var drawScale: CGFloat { frame.width / max(bounds.width, 1) }

    // Clique abre a sessão; arrastar move só este boneco.
    override func mouseDown(with event: NSEvent) {
        pressMouse = NSEvent.mouseLocation
        pressOrigin = embedded ? frame.origin : (window?.frame.origin ?? .zero)
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - pressMouse.x, dy = now.y - pressMouse.y
        if !dragging, abs(dx) + abs(dy) < 5 { return }
        dragging = true
        if embedded {
            // o palco tem y para baixo e pode estar com zoom
            let z = superview.map { $0.frame.width / max($0.bounds.width, 1) } ?? 1
            setFrameOrigin(NSPoint(x: pressOrigin.x + dx / z, y: pressOrigin.y - dy / z))
            clampInside()
        } else {
            window.setFrameOrigin(NSPoint(x: pressOrigin.x + dx, y: pressOrigin.y + dy))
        }
    }

    override func mouseUp(with event: NSEvent) {
        if dragging { onMoved?() } else { open(session) }
        dragging = false
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current else { return }
        ctx.shouldAntialias = false
        let cell = cellRect
        let shirt = shirtColor(for: session.project)
        ctx.saveGraphicsState()
        if benchCut {
            // tudo acima da cintura (linha 25), mais as colunas do cenário (18 em diante) inteiras
            let keep = NSBezierPath(rect: NSRect(x: 0, y: 0, width: bounds.width, height: cell.minY + 25 * pixel))
            keep.append(NSBezierPath(rect: NSRect(x: cell.minX + 18 * pixel, y: 0, width: bounds.width, height: bounds.height)))
            keep.addClip()
        }
        // defasa a animação de cada boneco para não baterem todos juntos
        if cytrynEdition {
            drawScooterRider(at: cell.origin, pixel: !vectorStyle, t: Double(frameIndex) / Double(fps) + Double(session.seed % 7) * 0.37,
                             project: session.project, waiting: session.waiting, mirrored: facingLeft)
        } else if casinoEdition {
            drawCasinoPlayer(session.casinoPlayer, at: cell.origin, pixel: !vectorStyle,
                             t: Double(frameIndex) / Double(fps) + Double(session.seed % 7) * 0.37,
                             project: session.project, waiting: session.waiting)
        } else if vectorStyle {
            drawVectorCharacter(session.character, at: cell.origin, t: Double(frameIndex) / Double(fps) + Double(session.seed % 7) * 0.37,
                                project: session.project, waiting: session.waiting)
        } else if session.character == .scooter {
            drawScooterRider(at: cell.origin, pixel: true, t: Double(frameIndex) / Double(fps) + Double(session.seed % 7) * 0.37,
                             project: session.project, waiting: session.waiting)
        } else {
            let bob = drawCharacter(session.character, origin: cell.origin, frame: frameIndex / 3 + session.seed % 7,
                                    shirt: shirt, waiting: session.waiting)
            ctx.shouldAntialias = true
            drawEmblem(session.project, in: shirtRect(origin: cell.origin, bob: bob), on: shirt)
        }
        ctx.restoreGraphicsState()
        if hovered, !dragging { drawTip(above: cell) }
    }

    private func drawTip(above cell: NSRect) {
        let s = session
        if branchCache[s.cwd] == nil { branchCache[s.cwd] = branch(for: s.cwd) }
        let br = branchCache[s.cwd] ?? nil
        let title = br.map { "\(s.project) · \($0)" } ?? s.project
        let line2 = s.waiting ? "\(elapsed(s.updated)) · esperando sua resposta" : "\(elapsed(s.turnStarted)) · \(s.activity)"
        let line3 = (s.isDesktop ? "Claude desktop" : "Terminal") + " · \(s.characterLabel) · clique para abrir"

        let a1: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12.5, weight: .bold), .foregroundColor: NSColor.white]
        let a2: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11.5), .foregroundColor: hex(0xe6e6ee)]
        let a3: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: hex(0x9a9aae)]
        let widths = [(title as NSString).size(withAttributes: a1).width,
                      (line2 as NSString).size(withAttributes: a2).width,
                      (line3 as NSString).size(withAttributes: a3).width]
        let w = min(max(widths.max() ?? 0, 120) + 20, tipMaxW)
        var x = cell.midX - w / 2
        if embedded, let stage = superview {
            // dentro do palco, a dica não passa da borda da janela
            let k = drawScale
            x = min(x, (stage.bounds.width - frame.minX) / k - w - 6)
            x = max(x, -frame.minX / k + 6)
        } else if let window {
            // perto da borda da tela, a dica desliza para dentro em vez de ser cortada
            let center = NSPoint(x: window.frame.minX + cell.midX, y: window.frame.minY + 20)
            if let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
                x = min(x, screen.frame.maxX - window.frame.minX - w - 6)
                x = max(x, screen.frame.minX - window.frame.minX + 6)
            }
        }
        x = min(max(x, 4), bounds.width - w - 4)
        var top = cell.minY - tipH + 6
        if embedded, let stage = superview, frame.minY + top * drawScale < 4 {
            top = cell.maxY + 4   // sem espaço em cima: a dica vai para baixo
            top = min(top, (stage.bounds.height - frame.minY) / drawScale - (tipH - 14) - 4)
        }
        let box = NSRect(x: x, y: top, width: w, height: tipH - 14)

        hex(0x1b1b22).setFill(); box.insetBy(dx: -2, dy: -2).fill()
        hex(0x2a2a36).setFill(); box.fill()
        let opts: NSString.DrawingOptions = [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
        (title as NSString).draw(with: NSRect(x: box.minX + 10, y: box.minY + 6, width: w - 20, height: 17), options: opts, attributes: a1)
        (line2 as NSString).draw(with: NSRect(x: box.minX + 10, y: box.minY + 24, width: w - 20, height: 16), options: opts, attributes: a2)
        (line3 as NSString).draw(with: NSRect(x: box.minX + 10, y: box.minY + 42, width: w - 20, height: 14), options: opts, attributes: a3)
    }
}

// MARK: - App

/// Um boneco: a vista, a janela própria (só no modo solto) e a chave que guarda a posição dele.
final class Buddy {
    let panel: NSPanel?
    let view: BuddyView
    let key: String        // "Projeto#1": posição guardada por projeto (e por vaga, se houver mais de um agente)
    var slot: Int?         // vaga na fila do canto, quando não tem posição guardada
    /// No escritório: o lugar dele. Na rua do Cytryn, o centro do vaivém.
    var deskFoot: NSPoint?
    /// Tempo andando de patinete na rua (para enquanto ele espera resposta).
    var rideTime: Double = 0
    /// Na rua do Cytryn: centro do vaivém escolhido ao soltar o boneco depois de arrastar.
    var customBase: NSPoint?

    init(session: Session, key: String, stage: NSView?) {
        self.key = key
        view = BuddyView(session: session)
        if let stage = stage as? StageView {
            panel = nil
            let full = view.frame.size
            view.setFrameSize(NSSize(width: full.width * buddyScale, height: full.height * buddyScale))
            view.setBoundsSize(full)   // desenha igual, só que menor
            stage.addBuddy(view)
            return
        }
        let panel = NSPanel(contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isFloatingPanel = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = view
        self.panel = panel
    }

    func show() { panel?.orderFrontRegardless() }

    func remove() {
        if let panel {
            panel.alphaValue = 0
            panel.orderOut(nil)
            panel.close()
        } else {
            view.removeFromSuperview()
        }
    }

    /// Ponto do chão do boneco (centro da base): em coordenadas de tela no modo solto,
    /// em coordenadas do palco (y para baixo) no modo janela.
    var foot: NSPoint {
        get {
            if let panel { return NSPoint(x: panel.frame.midX, y: panel.frame.minY + 2) }
            return NSPoint(x: view.frame.midX, y: view.frame.maxY - 2 * buddyScale)
        }
        set {
            if let panel { panel.setFrameOrigin(NSPoint(x: newValue.x - panelW / 2, y: newValue.y - 2)); return }
            view.setFrameOrigin(NSPoint(x: newValue.x - view.frame.width / 2, y: newValue.y - view.frame.height + 2 * buddyScale))
            view.clampInside()
        }
    }

    /// Onde o boneco está na tela, para saber se o mouse está em cima dele.
    var screenHitRect: NSRect {
        guard let window = view.window else { return .zero }
        return window.convertToScreen(view.convert(view.cellRect.insetBy(dx: 4, dy: 0), to: nil))
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var buddies: [String: Buddy] = [:]   // por id de sessão
    var statusItem: NSStatusItem!
    var paused = UserDefaults.standard.bool(forKey: "paused")
    var windowMode = UserDefaults.standard.bool(forKey: "windowMode")
    var stageWindow: NSWindow?
    var stage: StageView?
    var closingStage = false
    var deskOf: [String: Int] = [:]    // sessão -> mesa no escritório
    var dragged: [String: Int] = [:]   // sessão arrastada no escritório -> turno (seed); no turno seguinte volta à mesa
    var tick = 0

    func applicationDidFinishLaunching(_ note: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "⚒"
        if windowMode { openStage(activate: false) }
        rebuildMenu()
        let timer = Timer(timeInterval: 1.0 / Double(fps), repeats: true) { [weak self] _ in self?.step() }
        RunLoop.main.add(timer, forMode: .common)
        step()
    }

    func rebuildMenu() {
        let menu = NSMenu()
        let count = buddies.count
        let header = NSMenuItem(title: count == 0 ? "Ninguém trabalhando" : "\(count) trabalhando", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())
        let window = NSMenuItem(title: "Mostrar numa janela", action: #selector(toggleWindowMode), keyEquivalent: "")
        window.target = self
        window.state = windowMode ? .on : .off
        menu.addItem(window)
        let style = NSMenuItem(title: "Estilo dos bonecos", action: nil, keyEquivalent: "")
        let styles = NSMenu()
        for (title, tag) in [("Pixel art", 0), ("Vetorial", 1)] {
            let item = NSMenuItem(title: title, action: #selector(setStyle(_:)), keyEquivalent: "")
            item.target = self
            item.tag = tag
            item.state = (tag == 1) == vectorStyle ? .on : .off
            styles.addItem(item)
        }
        style.submenu = styles
        menu.addItem(style)
        let edition = NSMenuItem(title: "Edição", action: nil, keyEquivalent: "")
        let editions = NSMenu()
        let current = cytrynEdition ? 2 : (casinoEdition ? 1 : 0)
        for (title, tag) in [("Escritório", 0), ("Casino Edition", 1), ("Cytryn only", 2)] {
            let item = NSMenuItem(title: title, action: #selector(setEdition(_:)), keyEquivalent: "")
            item.target = self
            item.tag = tag
            item.state = tag == current ? .on : .off
            editions.addItem(item)
        }
        edition.submenu = editions
        menu.addItem(edition)
        let pause = NSMenuItem(title: paused ? "Mostrar personagens" : "Pausar (esconder)", action: #selector(togglePause), keyEquivalent: "")
        pause.target = self
        menu.addItem(pause)
        let reset = NSMenuItem(title: windowMode ? "Mandar todos de volta às mesas" : "Voltar todos ao canto inferior direito",
                               action: #selector(resetPositions), keyEquivalent: "")
        reset.target = self
        menu.addItem(reset)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Sair", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    // MARK: modo janela

    @objc func toggleWindowMode() {
        windowMode.toggle()
        UserDefaults.standard.set(windowMode, forKey: "windowMode")
        removeAllBuddies()
        if windowMode { openStage(activate: true) } else { closeStage() }
        step(reload: true)
        rebuildMenu()
    }

    func openStage(activate: Bool) {
        if stageWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 380),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = "Agent Crew"
            window.isReleasedWhenClosed = false
            window.minSize = NSSize(width: 380, height: 240)
            window.collectionBehavior = [.fullScreenPrimary]   // botão verde vira tela cheia
            let view = StageView()
            window.contentView = view
            window.delegate = self
            if !window.setFrameUsingName("AgentCrewStage") { window.center() }
            window.setFrameAutosaveName("AgentCrewStage")
            stageWindow = window
            stage = view
        }
        stageWindow?.makeKeyAndOrderFront(nil)
        if activate { NSApp.activate(ignoringOtherApps: true) }
    }

    func closeStage() {
        closingStage = true
        stageWindow?.close()
        closingStage = false
    }

    func windowWillClose(_ notification: Notification) {
        // fechar a janela desliga o modo janela: os bonecos voltam a andar pela tela
        guard !closingStage, windowMode else { return }
        windowMode = false
        UserDefaults.standard.set(false, forKey: "windowMode")
        removeAllBuddies()
        DispatchQueue.main.async { self.step(reload: true); self.rebuildMenu() }
    }

    func windowDidResize(_ notification: Notification) {
        stage?.invalidate()
        arrangeOffice()
        for b in buddies.values { b.view.clampInside() }
    }

    /// Modo janela: cada agente ocupa uma mesa livre e fica nela enquanto a sessão existir.
    /// Quem foi arrastado fica onde você deixou até o próximo turno, e aí volta para a mesa dele.
    func arrangeOffice() {
        guard windowMode, let stage else { return }
        stage.needed = buddies.count
        deskOf = deskOf.filter { buddies[$0.key] != nil && $0.value < stage.deskCount }
        let order = buddies.values.sorted { ($0.view.session.turnStarted, $0.view.session.id) < ($1.view.session.turnStarted, $1.view.session.id) }
        for b in order where deskOf[b.view.session.id] == nil {
            let used = Set(deskOf.values)
            let free = (0..<stage.deskCount).filter { !used.contains($0) }
            guard !free.isEmpty else { break }
            // mesa sorteada, mas sempre a mesma para a mesma sessão
            var h: UInt32 = 2166136261
            for byte in b.view.session.id.utf8 { h = (h ^ UInt32(byte)) &* 16777619 }
            deskOf[b.view.session.id] = free[Int(h % UInt32(free.count))]
        }
        stage.occupiedDesks = Set(deskOf.values)
        // de cima para baixo: quem está numa fileira mais à frente fica por cima
        for b in order.sorted(by: { (deskOf[$0.view.session.id] ?? 0) < (deskOf[$1.view.session.id] ?? 0) }) {
            let s = b.view.session
            guard let desk = deskOf[s.id] else { continue }
            if let seed = dragged[s.id] {
                if seed == s.seed { continue }
                dragged[s.id] = nil
            }
            b.deskFoot = b.customBase ?? stage.foot(desk: desk)
            if !b.view.dragging { b.foot = rideFoot(b) ?? stage.foot(desk: desk) }
        }
    }

    /// Posição do Cytryn no vaivém: anda 60 pontos para a direita, vira e volta (ciclo de 16 s).
    func rideFoot(_ b: Buddy) -> NSPoint? {
        guard windowMode, cytrynEdition, let base = b.deskFoot else { return nil }
        return NSPoint(x: base.x + rideOffset(b), y: base.y)
    }

    /// Deslocamento do vaivém agora, e para que lado ele está virado.
    func rideOffset(_ b: Buddy) -> CGFloat {
        let period = 16.0
        let phase = Double(b.view.session.seed % 97) / 97 * period
        let u = ((b.rideTime + phase).truncatingRemainder(dividingBy: period)) / period
        let amp: CGFloat = 30
        b.view.facingLeft = u >= 0.5
        return u < 0.5 ? -amp + 4 * amp * CGFloat(u) : 3 * amp - 4 * amp * CGFloat(u)
    }

    func removeAllBuddies() {
        for b in buddies.values { b.remove() }
        buddies = [:]
    }

    // MARK: posições

    var positionsKey: String { windowMode ? "windowPositions" : "positions" }

    var savedPositions: [String: [Double]] {
        get { UserDefaults.standard.dictionary(forKey: positionsKey) as? [String: [Double]] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: positionsKey) }
    }

    func place(_ b: Buddy) {
        if windowMode { return }   // no escritório quem decide é arrangeOffice()
        if let p = savedPositions[b.key], p.count == 2,
           windowMode || NSScreen.screens.contains(where: { $0.frame.contains(NSPoint(x: p[0], y: p[1] + 20)) }) {
            b.slot = nil
            b.foot = NSPoint(x: p[0], y: p[1])   // posição guardada (no modo solto, se o monitor ainda estiver ligado)
            return
        }
        // sem posição guardada: entra na primeira vaga livre da fila, da direita para a esquerda
        let used = Set(buddies.values.compactMap(\.slot))
        let slot = (0...).first { !used.contains($0) }!
        b.slot = slot
        if windowMode, let stage {
            b.foot = NSPoint(x: stage.bounds.width - 12 - cellW * (CGFloat(slot) + 0.5), y: stage.bounds.height - 6)
        } else {
            let area = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
            b.foot = NSPoint(x: area.maxX - 12 - cellW * (CGFloat(slot) + 0.5), y: area.minY + 6)
        }
    }

    @objc func resetPositions() {
        if windowMode {
            dragged = [:]
            deskOf = [:]
            for b in buddies.values { b.customBase = nil }
            arrangeOffice()
            return
        }
        savedPositions = [:]
        for b in buddies.values { b.slot = nil }
        for b in buddies.values.sorted(by: { $0.view.session.turnStarted < $1.view.session.turnStarted }) { place(b) }
    }

    @objc func setStyle(_ sender: NSMenuItem) {
        vectorStyle = sender.tag == 1
        UserDefaults.standard.set(vectorStyle ? "vector" : "pixel", forKey: "style")
        for b in buddies.values { b.view.needsDisplay = true }
        stage?.needsDisplay = true
        rebuildMenu()
    }

    @objc func setEdition(_ sender: NSMenuItem) {
        casinoEdition = sender.tag == 1
        cytrynEdition = sender.tag == 2
        UserDefaults.standard.set(["office", "casino", "cytryn"][sender.tag], forKey: "edition")
        for b in buddies.values { b.view.needsDisplay = true }
        stage?.invalidate()
        rebuildMenu()
    }

    @objc func togglePause() {
        paused.toggle()
        UserDefaults.standard.set(paused, forKey: "paused")
        step(reload: true)
        rebuildMenu()
    }

    // MARK: ciclo

    func sync(_ sessions: [Session]) {
        let live = Set(sessions.map(\.id))
        var changed = false
        for (id, b) in buddies where !live.contains(id) {
            b.remove()
            buddies[id] = nil
            changed = true
        }
        for s in sessions {
            if let b = buddies[s.id] {
                b.view.session = s   // turno novo traz outro personagem, na mesma posição
                continue
            }
            let taken = Set(buddies.values.map(\.key))
            let n = (1...).first { !taken.contains("\(s.project)#\($0)") }!
            IconFinder.ensure(project: s.project, dir: s.projectDir)
            let b = Buddy(session: s, key: "\(s.project)#\(n)", stage: windowMode ? stage : nil)
            b.view.onMoved = { [weak self, weak b] in
                guard let self, let b else { return }
                b.slot = nil
                if self.windowMode && cytrynEdition {
                    // na rua, o vaivém continua a partir de onde ele foi solto
                    let f = b.foot
                    b.customBase = NSPoint(x: f.x - self.rideOffset(b), y: f.y)
                    b.deskFoot = b.customBase
                    return
                }
                if self.windowMode {
                    self.dragged[b.view.session.id] = b.view.session.seed
                    return
                }
                var all = self.savedPositions
                all[b.key] = [Double(b.foot.x), Double(b.foot.y)]
                self.savedPositions = all
            }
            place(b)
            buddies[s.id] = b
            b.show()
            changed = true
        }
        stage?.paused = paused
        arrangeOffice()
        if changed { rebuildMenu() }
    }

    func step(reload: Bool = false) {
        tick += 1
        if reload || tick % 12 == 1 { sync(paused ? [] : loadSessions()) }   // relê as sessões a cada meio segundo
        // pixel art só muda a cada 3 quadros; o vetorial anima suave
        let redraw = vectorStyle || tick % 3 == 0
        if let stage, tick % 3 == 0 { stage.tick = tick; stage.needsDisplay = true }
        // na rua, cada Cytryn vai e volta devagar em volta do lugar dele; esperando resposta, para
        if windowMode && cytrynEdition {
            for b in buddies.values {
                if !b.view.session.waiting { b.rideTime += 1 / Double(fps) }
                if b.view.dragging || dragged[b.view.session.id] == b.view.session.seed { continue }
                if let f = rideFoot(b) { b.foot = f }
            }
        }
        let mouse = NSEvent.mouseLocation
        // no modo janela, só conta o mouse se a janela do palco for a de cima naquele ponto
        let stageOnTop = stageWindow.map { NSWindow.windowNumber(at: mouse, belowWindowWithWindowNumber: 0) == $0.windowNumber } ?? false
        for b in buddies.values {
            b.view.frameIndex = tick
            if !b.view.dragging {
                let over = b.screenHitRect.contains(mouse) && (b.panel != nil || stageOnTop)
                if over, !b.view.hovered, b.panel == nil, let stage {
                    stage.addBuddy(b.view)   // a dica fica por cima dos outros bonecos
                }
                if b.view.hovered != over { b.view.needsDisplay = true }
                b.view.hovered = over
                b.panel?.ignoresMouseEvents = !over   // fora do boneco, o clique passa direto
            }
            if redraw || b.view.dragging { b.view.needsDisplay = true }
        }
    }
}

// MARK: - Modo de teste: desenha uma cena de exemplo num PNG

func renderSample(to path: String, frame: Int) {
    let names = ["Acme", "Globex", "dev-dashboard", "Umbrella", "Hooli", "rocketseat", "Initech", "personal-lib"]
    let step = cellW + 40
    let size = NSSize(width: CGFloat(names.count) * step, height: cellH + tipH)
    let image = NSImage(size: size)
    image.lockFocus()
    hex(0xd8d8d8).setFill(); NSRect(origin: .zero, size: size).fill()   // fundo claro para conferir o contorno
    for (i, n) in names.enumerated() {
        let s = Session(id: "s\(i)", project: n, cwd: NSHomeDirectory() + "/Projects/" + n, seed: i + 2,
                        turnStarted: Date().addingTimeInterval(-Double(200 * (i + 1))), updated: Date(),
                        activity: "editando Login.tsx", pid: getpid(), entrypoint: i % 2 == 0 ? "claude-desktop" : "cli",
                        hostSession: nil, term: nil, waiting: i == 1)
        let view = BuddyView(session: s)
        view.frameIndex = frame * 3
        view.hovered = i == 3 && frame < 0
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
        view.cacheDisplay(in: view.bounds, to: rep)
        // recorta só a faixa central da vista (o boneco), para um não cobrir o outro
        rep.draw(in: NSRect(x: CGFloat(i) * step, y: 0, width: step, height: size.height),
                 from: NSRect(x: (panelW - step) / 2, y: 0, width: step, height: size.height),
                 operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
    image.unlockFocus()
    if let tiff = image.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
        try? out.write(to: URL(fileURLWithPath: path))
    }
}

/// Modo de teste: o escritório com alguns agentes espalhados pelas mesas.
func renderStage(to path: String, width: CGFloat = 900, height: CGFloat = 380) {
    let stage = StageView(frame: NSRect(x: 0, y: 0, width: width, height: height))
    let window = NSWindow(contentRect: stage.frame, styleMask: [.borderless], backing: .buffered, defer: true)
    window.contentView = stage
    stage.tick = 4
    let cast: [(String, Int, Int, Bool)] = [("Acme", 2, 0, false), ("Globex", 5, 2, true), ("Initech", 0, 3, false),
                                           ("agent-crew", 4, 5, false), ("Umbrella", 3, 4, false)]
    stage.needed = cast.count
    for (i, c) in cast.enumerated() {
        let (n, seed, desk, waiting) = c
        let s = Session(id: "s\(i)", project: n, cwd: "", seed: seed, turnStarted: Date(), updated: Date(),
                        activity: "editando Login.tsx", pid: getpid(), entrypoint: "claude-desktop",
                        hostSession: nil, term: nil, waiting: waiting)
        let b = Buddy(session: s, key: n, stage: stage)
        b.foot = stage.foot(desk: desk)
        b.view.frameIndex = 12
    }
    stage.occupiedDesks = Set(cast.map { $0.2 })
    // desenha no tamanho real da janela, com o zoom aplicado
    let image = NSImage(size: stage.frame.size, flipped: true) { _ in
        let z = stage.zoom
        let t = NSAffineTransform(); t.scale(by: z); t.concat()
        stage.draw(stage.bounds)
        for v in stage.subviews {
            NSGraphicsContext.saveGraphicsState()
            let m = NSAffineTransform()
            m.translateX(by: v.frame.minX, yBy: v.frame.minY)
            m.scaleX(by: v.frame.width / max(v.bounds.width, 1), yBy: v.frame.height / max(v.bounds.height, 1))
            m.concat()
            v.draw(v.bounds)
            NSGraphicsContext.restoreGraphicsState()
        }
        return true
    }
    if let tiff = image.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
        try? out.write(to: URL(fileURLWithPath: path))
    }
}

let args = CommandLine.arguments
if let i = args.firstIndex(of: "--render-stage"), args.count > i + 1 {
    if args.contains("--vector") { vectorStyle = true }
    if args.contains("--casino") { casinoEdition = true }
    if args.contains("--cytryn") { cytrynEdition = true }
    _ = NSApplication.shared
    let w = args.count > i + 2 ? CGFloat(Double(args[i + 2]) ?? 900) : 900
    let h = args.count > i + 3 ? CGFloat(Double(args[i + 3]) ?? 380) : 380
    renderStage(to: args[i + 1], width: w, height: h)
    exit(0)
}
let app = NSApplication.shared
if let i = args.firstIndex(of: "--find-icon"), args.count > i + 1 {
    _ = NSApplication.shared
    let found = IconFinder.findIcon(in: args[i + 1])
    print(found.map { "achou: \($0.size)" } ?? "nenhum ícone")
    exit(0)
}
if let i = args.firstIndex(of: "--render-scooter"), args.count > i + 1 {
    _ = NSApplication.shared
    renderScooter(to: args[i + 1], t: args.count > i + 2 ? Double(args[i + 2]) ?? 0 : 0)
    exit(0)
}
if let i = args.firstIndex(of: "--render-casino"), args.count > i + 1 {
    _ = NSApplication.shared
    renderCasinoCast(to: args[i + 1], t: args.count > i + 2 ? Double(args[i + 2]) ?? 0 : 0)
    exit(0)
}
if let i = args.firstIndex(of: "--render-cast"), args.count > i + 1 {
    _ = NSApplication.shared
    renderVectorCast(to: args[i + 1], t: args.count > i + 2 ? Double(args[i + 2]) ?? 0 : 0)
    exit(0)
}
if let i = args.firstIndex(of: "--render-vector"), args.count > i + 1 {
    renderVectorComparison(to: args[i + 1], kind: args.count > i + 2 ? args[i + 2] : "smith")
    exit(0)
}
if let i = args.firstIndex(of: "--render"), args.count > i + 1 {
    renderSample(to: args[i + 1], frame: args.count > i + 2 ? Int(args[i + 2]) ?? 0 : 0)
    exit(0)
}
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

// Os bonecos em vetor: robô, mago, cozinheiro, pintor e mineiro (o ferreiro, o idoso do caça-níquel
// e a Penélope estão em VectorTest.swift), mais o desenho comum a todos: corpo, balão "?" e a
// função que escolhe o personagem. Todos usam a célula de 102 x 90 pontos, com y para baixo,
// e o mesmo tom sério dos outros vetoriais.
import AppKit

// MARK: - Peças comuns

private let skinTone = hex(0xe8b892)
private let skinShadeTone = hex(0xcb9670)
private let pantsTone = hex(0x34405e)
private let shoeTone = hex(0x23262e)

private func translateTo(_ o: NSPoint) {
    let move = NSAffineTransform()
    move.translateX(by: o.x, yBy: o.y)
    move.concat()
}

private func sleeveTone(_ shirt: NSColor) -> NSColor { shirt.blended(withFraction: 0.14, of: .black) ?? shirt }

/// Pernas, sapatos, braço esquerdo parado, tronco, pescoço e cabeça. `arm` é a cor do braço (pele ou metal).
private func vBody(_ pen: Pen, b: CGFloat, shirt: NSColor, arm: NSColor = skinTone, head: NSRect?,
                   skin: NSColor = skinTone, neck: NSColor = skinShadeTone, leftArm: Bool = true) {
    pen.box(NSRect(x: 27, y: 64, width: 8, height: 19), 4, pantsTone)
    pen.box(NSRect(x: 38, y: 64, width: 8, height: 19), 4, pantsTone)
    pen.box(NSRect(x: 24, y: 79, width: 12, height: 6), 3, shoeTone)
    pen.box(NSRect(x: 37, y: 79, width: 12, height: 6), 3, shoeTone)
    if leftArm {
        pen.line(NSPoint(x: 25, y: 46 + b), NSPoint(x: 21, y: 56 + b), 8, sleeveTone(shirt))
        pen.line(NSPoint(x: 21, y: 55 + b), NSPoint(x: 20, y: 63 + b), 6, arm)
        pen.oval(NSRect(x: 16.5, y: 61 + b, width: 7.5, height: 7.5), arm)
    }
    pen.box(NSRect(x: 23, y: 38 + b, width: 27, height: 30), 9, shirt)
    pen.box(NSRect(x: 31, y: 31 + b, width: 10, height: 8), 3, neck)
    if let head { pen.oval(head, skin) }
}

/// Barra mais escura da camisa e o ícone do projeto no peito.
private func vChest(_ ctx: NSGraphicsContext, b: CGFloat, shirt: NSColor, project: String) {
    ctx.saveGraphicsState()
    NSBezierPath(roundedRect: NSRect(x: 23, y: 38 + b, width: 27, height: 30), xRadius: 9, yRadius: 9).addClip()
    sleeveTone(shirt).setFill(); NSRect(x: 23, y: 63 + b, width: 27, height: 6).fill()
    ctx.restoreGraphicsState()
    drawEmblem(project, in: NSRect(x: 28, y: 44 + b, width: 17, height: 17), on: shirt)
}

/// Braço que alcança `target` com cotovelo; desenha manga, antebraço e mão.
@discardableResult
private func vArm(_ pen: Pen, shoulder: NSPoint, target: NSPoint, sleeve: NSColor, skin: NSColor,
                  upper: CGFloat = 13, lower: CGFloat = 15) -> NSPoint {
    let arm = reachArm(from: shoulder, to: target, upper: upper, lower: lower)
    pen.line(shoulder, arm.elbow, 8, sleeve)
    pen.line(arm.elbow, arm.hand, 6, skin)
    pen.oval(NSRect(x: arm.hand.x - 4, y: arm.hand.y - 4, width: 8, height: 8), skin)
    return arm.hand
}

private func line(_ a: NSPoint, _ c: NSPoint, _ w: CGFloat, _ color: NSColor, cap: NSBezierPath.LineCapStyle = .round) {
    let p = NSBezierPath()
    p.move(to: a); p.line(to: c)
    p.lineWidth = w; p.lineCapStyle = cap
    color.setStroke(); p.stroke()
}

private func dot(_ r: NSRect, _ color: NSColor) { color.setFill(); NSBezierPath(ovalIn: r).fill() }

private func poly(_ pts: [(CGFloat, CGFloat)], _ color: NSColor) {
    let p = NSBezierPath()
    for (i, q) in pts.enumerated() {
        if i == 0 { p.move(to: NSPoint(x: q.0, y: q.1)) } else { p.line(to: NSPoint(x: q.0, y: q.1)) }
    }
    p.close(); color.setFill(); p.fill()
}

/// Olhos semicerrados e sobrancelhas franzidas, o rosto sério de todos os vetoriais.
private func sternFace(b: CGFloat, brow: NSColor, browWidth: CGFloat = 2.4, eyesY: CGFloat = 18.5) {
    lineDark.setFill()
    NSRect(x: 28.5, y: eyesY + b, width: 4.5, height: 1.8).fill()
    NSRect(x: 39.5, y: eyesY + b, width: 4.5, height: 1.8).fill()
    line(NSPoint(x: 27.5, y: eyesY - 4.5 + b), NSPoint(x: 34, y: eyesY - 2 + b), browWidth, brow)
    line(NSPoint(x: 45, y: eyesY - 4.5 + b), NSPoint(x: 38.5, y: eyesY - 2 + b), browWidth, brow)
    skinShadeTone.setFill(); NSBezierPath(ovalIn: NSRect(x: 34, y: eyesY + 2 + b, width: 5.5, height: 4.5)).fill()
}

private func shadow() {
    NSColor.black.withAlphaComponent(0.16).setFill()
    NSBezierPath(ovalIn: NSRect(x: 16, y: 83, width: 86, height: 6)).fill()
}

private func breathing(_ t: Double) -> CGFloat { CGFloat(sin(t * 2 * .pi / 2.4)) * 0.7 }

// MARK: - Robô

func drawVectorRobot(at o: NSPoint, t: Double, project: String) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState(); defer { ctx.restoreGraphicsState() }
    translateTo(o); ctx.shouldAntialias = true
    let shirt = shirtColor(for: project), sleeve = sleeveTone(shirt)
    let metal = hex(0xc4ccd5), metalShade = hex(0x8d96a1), dark = hex(0x2a2f36)
    let b = breathing(t) * 0.5
    let type = sin(t * 18)
    let hand = NSPoint(x: 73 + (type > 0 ? 5 : 0), y: 55 - CGFloat(abs(type)) * 2)
    shadow()
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        // mesinha e notebook
        pen.box(NSRect(x: 62, y: 60, width: 38, height: 5), 1.5, hex(0x8a5a2b))
        pen.box(NSRect(x: 65, y: 64, width: 4, height: 21), 1, hex(0x5c3a1d))
        pen.box(NSRect(x: 93, y: 64, width: 4, height: 21), 1, hex(0x5c3a1d))
        pen.box(NSRect(x: 72, y: 37, width: 24, height: 19), 2, dark)
        pen.box(NSRect(x: 68, y: 55, width: 30, height: 5), 1.5, metalShade)
        vBody(pen, b: b, shirt: shirt, arm: metal, head: nil, neck: metalShade)
        pen.box(NSRect(x: 20, y: 6 + b, width: 32, height: 26), 7, metal)
        pen.oval(NSRect(x: 16, y: 14 + b, width: 6, height: 8), metalShade)
        pen.oval(NSRect(x: 50, y: 14 + b, width: 6, height: 8), metalShade)
        pen.line(NSPoint(x: 36, y: 6 + b), NSPoint(x: 36, y: -2 + b), 2.4, dark)
        let on = Int(t * 2) % 2 == 0
        pen.oval(NSRect(x: 32.5, y: -8 + b, width: 7, height: 7), on ? hex(0xff4d5e) : hex(0x8a2030))
        vArm(pen, shoulder: NSPoint(x: 48, y: 46 + b), target: hand, sleeve: sleeve, skin: metal)
    }
    // tela com código rolando
    hex(0x0f1b2d).setFill(); NSRect(x: 74, y: 39, width: 20, height: 15).fill()
    ctx.saveGraphicsState()
    NSBezierPath(rect: NSRect(x: 74, y: 39, width: 20, height: 15)).addClip()
    let scroll = CGFloat((t * 9).truncatingRemainder(dividingBy: 4))
    for k in 0..<5 {
        let w = CGFloat(5 + (k * 7 + Int(t * 3)) % 11)
        hex(0x5dea8a).setFill(); NSRect(x: 76 + CGFloat(k % 2) * 3, y: 41 + CGFloat(k) * 4 - scroll, width: w, height: 1.6).fill()
    }
    ctx.restoreGraphicsState()
    // visor com olhos de LED bravos e grade da boca
    NSColor.white.withAlphaComponent(0.35).setFill(); NSRect(x: 23, y: 8 + b, width: 20, height: 2).fill()
    dark.setFill(); NSBezierPath(roundedRect: NSRect(x: 24, y: 13 + b, width: 24, height: 9), xRadius: 3, yRadius: 3).fill()
    let glow = 0.75 + 0.25 * sin(t * 5)
    let eye = hex(0x18c8e8).withAlphaComponent(CGFloat(glow))
    poly([(27, 15.5 + b), (34, 17.5 + b), (34, 20 + b), (27, 18 + b)], eye)
    poly([(45, 15.5 + b), (38, 17.5 + b), (38, 20 + b), (45, 18 + b)], eye)
    for k in 0..<4 { metalShade.setFill(); NSRect(x: 29 + CGFloat(k) * 4, y: 25 + b, width: 2, height: 3.5).fill() }
    vChest(ctx, b: b, shirt: shirt, project: project)
}

// MARK: - Mago

func drawVectorWizard(at o: NSPoint, t: Double, project: String) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState(); defer { ctx.restoreGraphicsState() }
    translateTo(o); ctx.shouldAntialias = true
    let shirt = shirtColor(for: project), sleeve = sleeveTone(shirt)
    let purple = hex(0x5b2fa0), beard = hex(0xeeeeea)
    let b = breathing(t)
    let lift = CGFloat(max(0, sin(t * 2 * .pi / 2.2))) * 3   // ergue o cajado de tempos em tempos
    let staffTop = NSPoint(x: 61, y: 14 - lift)
    let crystalColor = sin(t * 3) > 0 ? hex(0x4be3ff) : hex(0xff6bd6)
    shadow()
    // brilho do cristal
    crystalColor.withAlphaComponent(0.22 + 0.1 * CGFloat(sin(t * 6))).setFill()
    NSBezierPath(ovalIn: NSRect(x: staffTop.x - 11, y: staffTop.y - 13, width: 22, height: 22)).fill()
    let head = NSRect(x: 22, y: 8 + b, width: 28, height: 27)
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        pen.line(NSPoint(x: staffTop.x, y: staffTop.y + 2), NSPoint(x: 59, y: 84), 3.5, hex(0x6b4423))
        vBody(pen, b: b, shirt: shirt, head: head)
        // barba comprida até o peito
        let beardPath = NSBezierPath()
        beardPath.move(to: NSPoint(x: 23, y: 22 + b))
        beardPath.curve(to: NSPoint(x: 36, y: 44 + b), controlPoint1: NSPoint(x: 23, y: 34 + b), controlPoint2: NSPoint(x: 30, y: 41 + b))
        beardPath.curve(to: NSPoint(x: 49, y: 22 + b), controlPoint1: NSPoint(x: 42, y: 41 + b), controlPoint2: NSPoint(x: 49, y: 34 + b))
        beardPath.close()
        pen.path(beardPath, beard)
        // chapéu pontudo, com a ponta caída
        pen.oval(NSRect(x: 14, y: 4 + b, width: 44, height: 9), purple)
        let cone = NSBezierPath()
        cone.move(to: NSPoint(x: 24, y: 8 + b))
        cone.curve(to: NSPoint(x: 41, y: -20 + b), controlPoint1: NSPoint(x: 28, y: -4 + b), controlPoint2: NSPoint(x: 33, y: -16 + b))
        cone.curve(to: NSPoint(x: 50, y: -14 + b), controlPoint1: NSPoint(x: 45, y: -22 + b), controlPoint2: NSPoint(x: 49, y: -18 + b))
        cone.curve(to: NSPoint(x: 48, y: 8 + b), controlPoint1: NSPoint(x: 44, y: -12 + b), controlPoint2: NSPoint(x: 47, y: -2 + b))
        cone.close()
        pen.path(cone, purple)
        vArm(pen, shoulder: NSPoint(x: 48, y: 46 + b), target: NSPoint(x: 59, y: 44 - lift), sleeve: sleeve, skin: skinTone)
        // cristal
        let gem = NSBezierPath()
        gem.move(to: NSPoint(x: staffTop.x, y: staffTop.y - 7))
        gem.line(to: NSPoint(x: staffTop.x + 4.5, y: staffTop.y - 1))
        gem.line(to: NSPoint(x: staffTop.x, y: staffTop.y + 4))
        gem.line(to: NSPoint(x: staffTop.x - 4.5, y: staffTop.y - 1))
        gem.close()
        pen.path(gem, crystalColor)
    }
    // faixa dourada e estrela no chapéu
    hex(0xd9a520).setFill(); NSRect(x: 24.5, y: 4 + b, width: 23, height: 3).fill()
    poly([(37, -6 + b), (38.2, -3 + b), (41, -3 + b), (38.8, -1.2 + b), (39.6, 1.8 + b), (37, 0 + b), (34.4, 1.8 + b), (35.2, -1.2 + b), (33, -3 + b), (35.8, -3 + b)], hex(0xffd84a))
    sternFace(b: b, brow: beard, browWidth: 3, eyesY: 18)
    vChest(ctx, b: b, shirt: shirt, project: project)
    // a barba cobre o pescoço por cima do peito
    beard.setFill()
    let lower = NSBezierPath()
    lower.move(to: NSPoint(x: 28, y: 36 + b))
    lower.curve(to: NSPoint(x: 36, y: 44 + b), controlPoint1: NSPoint(x: 30, y: 41 + b), controlPoint2: NSPoint(x: 33, y: 43 + b))
    lower.curve(to: NSPoint(x: 44, y: 36 + b), controlPoint1: NSPoint(x: 39, y: 43 + b), controlPoint2: NSPoint(x: 42, y: 41 + b))
    lower.close(); lower.fill()
    // faíscas subindo do cristal
    for i in 0..<6 {
        let phase = (t * 0.9 + Double(i) / 6).truncatingRemainder(dividingBy: 1)
        let x = staffTop.x + CGFloat(sin(Double(i) * 2.1 + t)) * (6 + CGFloat(phase) * 10)
        let y = staffTop.y - 6 - CGFloat(phase) * 26
        let s = 2.6 * (1 - CGFloat(phase))
        let c = [hex(0xffd84a), hex(0x4be3ff), hex(0xff6bd6)][i % 3].withAlphaComponent(1 - CGFloat(phase))
        poly([(x, y - s), (x + s * 0.35, y - s * 0.35), (x + s, y), (x + s * 0.35, y + s * 0.35),
              (x, y + s), (x - s * 0.35, y + s * 0.35), (x - s, y), (x - s * 0.35, y - s * 0.35)], c)
    }
}

// MARK: - Cozinheiro

func drawVectorCook(at o: NSPoint, t: Double, project: String) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState(); defer { ctx.restoreGraphicsState() }
    translateTo(o); ctx.shouldAntialias = true
    let shirt = shirtColor(for: project), sleeve = sleeveTone(shirt)
    let white = hex(0xf6f6f2)
    let b = breathing(t)
    let w = t * 2 * .pi / 1.6
    let tip = NSPoint(x: 81 + CGFloat(cos(w)) * 8, y: 59 + CGFloat(sin(w)) * 1.5)
    let grip = NSPoint(x: tip.x - 10, y: tip.y - 20)
    let head = NSRect(x: 22, y: 8 + b, width: 28, height: 27)
    shadow()
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        // caldeirão
        pen.box(NSRect(x: 64, y: 58, width: 34, height: 25), 11, hex(0x2a2a33))
        pen.box(NSRect(x: 68, y: 81, width: 5, height: 4), 1, hex(0x2a2a33))
        pen.box(NSRect(x: 89, y: 81, width: 5, height: 4), 1, hex(0x2a2a33))
        pen.oval(NSRect(x: 61, y: 54, width: 40, height: 8), hex(0x4a4f57))
        vBody(pen, b: b, shirt: shirt, head: head)
        // chapéu de cozinheiro bem alto
        pen.oval(NSRect(x: 20, y: -14 + b, width: 15, height: 17), white)
        pen.oval(NSRect(x: 28, y: -19 + b, width: 16, height: 19), white)
        pen.oval(NSRect(x: 37, y: -14 + b, width: 15, height: 17), white)
        pen.box(NSRect(x: 23, y: -1 + b, width: 26, height: 10), 2, white)
        // colher de pau mexendo
        pen.line(grip, tip, 3, hex(0x8a5a2b))
        vArm(pen, shoulder: NSPoint(x: 48, y: 46 + b), target: NSPoint(x: grip.x + 1, y: grip.y + 3), sleeve: sleeve, skin: skinTone)
    }
    // sopa verde e bolhas
    hex(0x58c96a).setFill(); NSBezierPath(ovalIn: NSRect(x: 64.5, y: 55.5, width: 33, height: 5)).fill()
    for i in 0..<4 {
        let phase = (t * 1.2 + Double(i) * 0.27).truncatingRemainder(dividingBy: 1)
        let x = 70 + CGFloat(i) * 7 + CGFloat(sin(Double(i) * 3 + t)) * 1.5
        let r = 1.2 + CGFloat(phase) * 2
        dot(NSRect(x: x - r, y: 57.5 - r - CGFloat(phase) * 3, width: 2 * r, height: 2 * r), hex(0x9bf0a8).withAlphaComponent(1 - CGFloat(phase) * 0.6))
    }
    // vapor
    for i in 0..<3 {
        let phase = (t * 0.5 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
        let x = 72 + CGFloat(i) * 9 + CGFloat(sin(t * 2 + Double(i))) * 3
        let r = 3 + CGFloat(phase) * 5
        dot(NSRect(x: x - r, y: 48 - CGFloat(phase) * 30 - r, width: 2 * r, height: 2 * r), NSColor.white.withAlphaComponent(0.45 * (1 - CGFloat(phase))))
    }
    // sombra no chapéu e faixa
    hex(0xdcdcd6).setFill(); NSRect(x: 23, y: 6 + b, width: 26, height: 3).fill()
    sternFace(b: b, brow: hex(0x3a2418))
    // bigode volumoso
    let stache = NSBezierPath()
    stache.move(to: NSPoint(x: 26, y: 29 + b))
    stache.curve(to: NSPoint(x: 46, y: 29 + b), controlPoint1: NSPoint(x: 30, y: 22 + b), controlPoint2: NSPoint(x: 42, y: 22 + b))
    stache.curve(to: NSPoint(x: 26, y: 29 + b), controlPoint1: NSPoint(x: 41, y: 27 + b), controlPoint2: NSPoint(x: 31, y: 27 + b))
    hex(0x3a2418).setFill(); stache.fill()
    hex(0x7a2e2e).setFill(); NSRect(x: 33, y: 30.5 + b, width: 6, height: 1.3).fill()
    vChest(ctx, b: b, shirt: shirt, project: project)
}

// MARK: - Pintor

func drawVectorPainter(at o: NSPoint, t: Double, project: String) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState(); defer { ctx.restoreGraphicsState() }
    translateTo(o); ctx.shouldAntialias = true
    let shirt = shirtColor(for: project), sleeve = sleeveTone(shirt)
    let b = breathing(t)
    let canvas = NSRect(x: 66, y: 24, width: 31, height: 31)
    // a pintura vai aparecendo pincelada por pincelada, num ciclo de 7 s
    struct Stroke { let from: NSPoint; let to: NSPoint; let width: CGFloat; let color: NSColor }
    let strokes: [Stroke] = [
        Stroke(from: NSPoint(x: 69, y: 29), to: NSPoint(x: 94, y: 29), width: 6, color: hex(0x8fcbf2)),
        Stroke(from: NSPoint(x: 69, y: 35), to: NSPoint(x: 94, y: 35), width: 6, color: hex(0xb8e0f7)),
        Stroke(from: NSPoint(x: 86, y: 30), to: NSPoint(x: 87, y: 30), width: 6, color: hex(0xffd84a)),
        Stroke(from: NSPoint(x: 69, y: 45), to: NSPoint(x: 94, y: 42), width: 8, color: hex(0x3fae5a)),
        Stroke(from: NSPoint(x: 69, y: 51), to: NSPoint(x: 94, y: 50), width: 6, color: hex(0x2d7d42)),
        Stroke(from: NSPoint(x: 74, y: 38), to: NSPoint(x: 74, y: 46), width: 3, color: hex(0x6b4423)),
        Stroke(from: NSPoint(x: 74, y: 37), to: NSPoint(x: 74.5, y: 37), width: 7, color: hex(0x2f8f3a)),
    ]
    let cycle = 7.0
    let progress = (t.truncatingRemainder(dividingBy: cycle) / cycle) * Double(strokes.count + 1)
    let current = min(Int(progress), strokes.count - 1)
    let u = CGFloat(min(1, progress - Double(current)))
    let st = strokes[current]
    let brushTip = NSPoint(x: st.from.x + (st.to.x - st.from.x) * u, y: st.from.y + (st.to.y - st.from.y) * u)
    let head = NSRect(x: 22, y: 8 + b, width: 28, height: 27)
    shadow()
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        // cavalete
        pen.line(NSPoint(x: 81, y: 18), NSPoint(x: 68, y: 84), 3, hex(0x7a4f2a))
        pen.line(NSPoint(x: 81, y: 18), NSPoint(x: 95, y: 84), 3, hex(0x7a4f2a))
        pen.box(canvas, 1.5, hex(0xfbfaf5))
        pen.box(NSRect(x: 64, y: 55, width: 35, height: 3.5), 1, hex(0x8a5a2b))
        vBody(pen, b: b, shirt: shirt, head: head)
        // boina vermelha inclinada
        ctx.saveGraphicsState()
        let tilt = NSAffineTransform(); tilt.translateX(by: 36, yBy: 9 + b); tilt.rotate(byDegrees: -10); tilt.concat()
        pen.oval(NSRect(x: -18, y: -6, width: 34, height: 11), hex(0xc0392b))
        pen.box(NSRect(x: -2, y: -9, width: 3, height: 4), 1, hex(0xc0392b))
        ctx.restoreGraphicsState()
        // paleta na mão esquerda
        pen.oval(NSRect(x: 7, y: 58 + b, width: 18, height: 11), hex(0xc99a62))
        // pincel na mão direita
        pen.line(NSPoint(x: brushTip.x - 9, y: brushTip.y + 9), brushTip, 2.2, hex(0x5c3a1d))
        vArm(pen, shoulder: NSPoint(x: 48, y: 46 + b), target: NSPoint(x: brushTip.x - 9, y: brushTip.y + 10), sleeve: sleeve, skin: skinTone)
    }
    // pinceladas já feitas
    ctx.saveGraphicsState()
    NSBezierPath(rect: canvas.insetBy(dx: 1.5, dy: 1.5)).addClip()
    for (i, s) in strokes.enumerated() where i <= current {
        let end = i < current ? s.to : brushTip
        line(s.from, end, s.width, s.color, cap: .square)
    }
    ctx.restoreGraphicsState()
    dot(NSRect(x: brushTip.x - 1.5, y: brushTip.y - 1.5, width: 3, height: 3), st.color)
    // tintas na paleta
    for (i, c) in [0xd6246e, 0xffd84a, 0x2f6fd0, 0x3fae5a].enumerated() {
        dot(NSRect(x: 9.5 + CGFloat(i) * 3.6, y: 60 + b + CGFloat(i % 2) * 3, width: 3, height: 3), hex(UInt32(c)))
    }
    sternFace(b: b, brow: hex(0x2a170b), browWidth: 2)
    // bigodinho de pontas viradas e cavanhaque
    let stache = NSBezierPath()
    stache.move(to: NSPoint(x: 28, y: 26 + b))
    stache.curve(to: NSPoint(x: 36, y: 27.5 + b), controlPoint1: NSPoint(x: 30, y: 28.5 + b), controlPoint2: NSPoint(x: 33, y: 28.5 + b))
    stache.curve(to: NSPoint(x: 44, y: 26 + b), controlPoint1: NSPoint(x: 39, y: 28.5 + b), controlPoint2: NSPoint(x: 42, y: 28.5 + b))
    stache.lineWidth = 1.6; hex(0x2a170b).setStroke(); stache.stroke()
    hex(0x2a170b).setFill(); NSBezierPath(ovalIn: NSRect(x: 34.5, y: 31 + b, width: 3.5, height: 4)).fill()
    vChest(ctx, b: b, shirt: shirt, project: project)
}

// MARK: - Mineiro

func drawVectorMiner(at o: NSPoint, t: Double, project: String) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState(); defer { ctx.restoreGraphicsState() }
    translateTo(o); ctx.shouldAntialias = true
    let shirt = shirtColor(for: project), sleeve = sleeveTone(shirt)
    let yellow = hex(0xf2b61f)

    // picareta: sobe devagar, desce rápido, bate e repica (como o martelo do ferreiro)
    let period = 0.8
    let p = t.truncatingRemainder(dividingBy: period) / period
    let up = -80.0, hit = 6.0
    var angle: Double
    switch p {
    case ..<0.45: angle = lerp(hit, up, easeOut(p / 0.45))
    case ..<0.62: angle = up - 6 * sin(.pi * (p - 0.45) / 0.17)
    case ..<0.72: let u = (p - 0.62) / 0.10; angle = lerp(up, hit, u * u)
    default: angle = hit - 4 * sin(.pi * min((p - 0.72) / 0.14, 1))
    }
    let struck = p >= 0.72 ? 1 - (p - 0.72) / 0.28 : 0
    let b = breathing(t) + CGFloat(struck * struck) * 1.6
    let a = angle * .pi / 180
    let dir = NSPoint(x: cos(a), y: sin(a)), nrm = NSPoint(x: -sin(a), y: cos(a))
    let shoulder = NSPoint(x: 48, y: 46 + b)
    func at(_ d: CGFloat) -> NSPoint { NSPoint(x: shoulder.x + dir.x * d, y: shoulder.y + dir.y * d) }
    let head = NSRect(x: 22, y: 8 + b, width: 28, height: 27)
    shadow()
    // luz da lanterna
    let flicker = CGFloat(0.13 + 0.03 * sin(t * 13))
    poly([(40, 8 + b), (100, 36), (100, 64)], hex(0xfff3b0).withAlphaComponent(flicker))
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        // rocha com cristais
        let rock = NSBezierPath()
        for (i, q) in [(63.0, 84.0), (64.0, 64.0), (71.0, 53.0), (84.0, 49.0), (96.0, 56.0), (100.0, 72.0), (98.0, 84.0)].enumerated() {
            let pt = NSPoint(x: q.0, y: q.1)
            if i == 0 { rock.move(to: pt) } else { rock.line(to: pt) }
        }
        rock.close()
        pen.path(rock, hex(0x7d7f86))
        vBody(pen, b: b, shirt: shirt, head: head)
        // capacete
        let dome = NSBezierPath()
        dome.move(to: NSPoint(x: 20, y: 14 + b))
        dome.curve(to: NSPoint(x: 52, y: 14 + b), controlPoint1: NSPoint(x: 20, y: -1 + b), controlPoint2: NSPoint(x: 52, y: -1 + b))
        dome.close()
        pen.path(dome, yellow)
        pen.box(NSRect(x: 16, y: 12 + b, width: 40, height: 5), 2, yellow)
        pen.oval(NSRect(x: 32, y: 3 + b, width: 8, height: 7), hex(0xfffbe0))
        // cabo e ponta da picareta
        pen.line(at(14), at(36), 3.5, hex(0x6b4423))
        let c = at(34)
        let pick = NSBezierPath()
        pick.move(to: NSPoint(x: c.x - nrm.x * 12, y: c.y - nrm.y * 12))
        pick.curve(to: NSPoint(x: c.x + nrm.x * 12, y: c.y + nrm.y * 12),
                   controlPoint1: NSPoint(x: c.x + dir.x * 5 - nrm.x * 4, y: c.y + dir.y * 5 - nrm.y * 4),
                   controlPoint2: NSPoint(x: c.x + dir.x * 5 + nrm.x * 4, y: c.y + dir.y * 5 + nrm.y * 4))
        pick.lineWidth = outline ? 3.6 + outlineW * 2 : 3.6
        pick.lineCapStyle = .round
        (outline ? lineDark : hex(0x8d96a1)).setStroke(); pick.stroke()
        pen.line(shoulder, at(8), 8, sleeve)
        pen.line(at(7), at(16), 7, skinTone)
        pen.oval(NSRect(x: at(16).x - 4.5, y: at(16).y - 4.5, width: 9, height: 9), skinTone)
    }
    // facetas e cristais da rocha
    poly([(71, 53), (84, 49), (80, 60), (69, 62)], hex(0x95979e))
    poly([(84, 66), (88, 58), (92, 66), (88, 72)], hex(0x4be3ff))
    poly([(72, 70), (75, 64), (78, 71)], hex(0x4be3ff))
    poly([(94, 61), (97, 57), (98, 64)], hex(0x9ff3ff))
    // rosto sujo de terra, bigode e barba por fazer
    sternFace(b: b, brow: hex(0x2a170b))
    hex(0x3a2a20).withAlphaComponent(0.35).setFill()
    NSBezierPath(ovalIn: NSRect(x: 25, y: 22 + b, width: 6, height: 4)).fill()
    NSBezierPath(ovalIn: NSRect(x: 43, y: 13.5 + b, width: 4, height: 3)).fill()
    hex(0x2a170b).setFill()
    NSBezierPath(roundedRect: NSRect(x: 29, y: 26 + b, width: 14, height: 3.6), xRadius: 1.8, yRadius: 1.8).fill()
    hex(0x2a170b).withAlphaComponent(0.4).setFill()
    for k in 0..<6 { NSRect(x: 28 + CGFloat(k) * 3, y: 31 + b + CGFloat(k % 2), width: 1, height: 1).fill() }
    vChest(ctx, b: b, shirt: shirt, project: project)
    // lascas e poeira na batida
    if struck > 0 {
        let k = 1 - struck
        let impact = NSPoint(x: 80, y: 52)
        let cyc = Int(t / period)
        for i in 0..<9 {
            let ang = (-170 + Double((i * 41 + cyc * 29) % 160)) * .pi / 180
            let sp = 14 + Double((i * 11 + cyc * 5) % 14)
            let x = impact.x + CGFloat(cos(ang) * sp * k)
            let y = impact.y + CGFloat(sin(ang) * sp * k + 24 * k * k)
            let r = 2.0 * (1 - k) + 0.6
            dot(NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), (i % 3 == 0 ? hex(0x4be3ff) : hex(0x9a9ca3)).withAlphaComponent(1 - k * 0.7))
        }
        let puff = 4 + 10 * k
        dot(NSRect(x: impact.x - puff, y: impact.y - puff * 0.6, width: puff * 2, height: puff * 1.2), hex(0xd9cfc0).withAlphaComponent(0.4 * (1 - k)))
    }
}

// MARK: - Escolha do personagem e balão

/// Desenha o boneco vetorial na célula com origem `o`. Esperando resposta, o trabalho para e aparece o balão "?".
func drawVectorCharacter(_ who: Character, at o: NSPoint, t: Double, project: String, waiting: Bool) {
    let work = waiting ? 0.25 : t   // pose parada enquanto espera
    switch who {
    case .robot: drawVectorRobot(at: o, t: work, project: project)
    case .wizard: drawVectorWizard(at: o, t: work, project: project)
    case .blacksmith: drawVectorSmith(at: o, t: work, project: project)
    case .cook: drawVectorCook(at: o, t: work, project: project)
    case .gambler: drawVectorGambler(at: o, t: work, project: project)
    case .weaver: drawVectorWeaver(at: o, t: work, project: project)
    case .painter: drawVectorPainter(at: o, t: work, project: project)
    case .miner: drawVectorMiner(at: o, t: work, project: project)
    case .scooter:
        drawScooterRider(at: o, pixel: false, t: t, project: project, waiting: waiting)
        return
    }
    guard waiting, let ctx = NSGraphicsContext.current else { return }
    // balão acima do que houver na cabeça (chapéu de mago e de cozinheiro são altos)
    let top: CGFloat
    switch who {
    case .wizard: top = -46
    case .cook: top = -44
    case .robot: top = -32
    default: top = -24
    }
    let bob = CGFloat(sin(t * 4)) * 1.5
    let r = NSRect(x: o.x + 26, y: o.y + top + bob, width: 20, height: 17)
    ctx.saveGraphicsState()
    ctx.shouldAntialias = true
    let bubble = NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5)
    let tail = NSBezierPath()
    tail.move(to: NSPoint(x: r.midX - 3, y: r.maxY - 0.5))
    tail.line(to: NSPoint(x: r.midX + 1, y: r.maxY + 5))
    tail.line(to: NSPoint(x: r.midX + 3, y: r.maxY - 0.5))
    tail.close()
    lineDark.setStroke()
    bubble.lineWidth = 3; bubble.stroke(); tail.lineWidth = 3; tail.stroke()
    hex(0xfff7d6).setFill(); bubble.fill(); tail.fill()
    let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .black), .foregroundColor: hex(0xd6246e)]
    let q = "?" as NSString
    let m = q.size(withAttributes: attrs)
    q.draw(at: NSPoint(x: r.midX - m.width / 2, y: r.midY - m.height / 2), withAttributes: attrs)
    ctx.restoreGraphicsState()
}

/// Modo de teste: os oito vetoriais lado a lado, o segundo esperando resposta.
func renderVectorCast(to path: String, t: Double) {
    let cell = NSSize(width: 112, height: 150)
    let base = NSSize(width: cell.width * CGFloat(Character.allCases.count), height: cell.height)
    let size = NSSize(width: base.width * 2, height: base.height * 2)   // em dobro, para ficar nítido
    let image = NSImage(size: size, flipped: true) { _ in
        hex(0xe4e4e4).setFill(); NSRect(origin: .zero, size: size).fill()
        let zoom = NSAffineTransform(); zoom.scale(by: 2); zoom.concat()
        for (i, who) in Character.allCases.enumerated() {
            let project = ["Acme", "Globex", "Initech", "Umbrella", "Hooli", "agent-crew", "dev-dashboard", "Acme"][i % 8]
            drawVectorCharacter(who, at: NSPoint(x: CGFloat(i) * cell.width + 4, y: 54), t: t + Double(i) * 0.3,
                                project: project, waiting: i == 1)
        }
        return true
    }
    if let tiff = image.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
        try? out.write(to: URL(fileURLWithPath: path))
    }
}

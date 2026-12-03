// Teste de estilo: o ferreiro em vetorial liso (formas planas, animação contínua).
// Ainda não é usado pelo app; serve só para comparar com a pixel art via --render-vector.
import AppKit
import ImageIO
import UniformTypeIdentifiers

let lineDark = hex(0x1b1b22)
let outlineW: CGFloat = 1.6

/// Desenha em duas passadas: primeiro a silhueta escura (contorno), depois as cores por cima.
/// Assim o contorno fica só em volta do boneco, como na pixel art.
struct Pen {
    let outline: Bool

    func line(_ a: NSPoint, _ b: NSPoint, _ width: CGFloat, _ color: NSColor) {
        let p = NSBezierPath()
        p.move(to: a); p.line(to: b)
        p.lineWidth = outline ? width + outlineW * 2 : width
        p.lineCapStyle = .round
        (outline ? lineDark : color).setStroke()
        p.stroke()
    }

    func oval(_ r: NSRect, _ color: NSColor) {
        (outline ? lineDark : color).setFill()
        NSBezierPath(ovalIn: outline ? r.insetBy(dx: -outlineW, dy: -outlineW) : r).fill()
    }

    func box(_ r: NSRect, _ radius: CGFloat, _ color: NSColor) {
        let rect = outline ? r.insetBy(dx: -outlineW, dy: -outlineW) : r
        let rad = outline ? radius + outlineW : radius
        (outline ? lineDark : color).setFill()
        NSBezierPath(roundedRect: rect, xRadius: rad, yRadius: rad).fill()
    }

    func path(_ p: NSBezierPath, _ color: NSColor) {
        if outline {
            lineDark.setFill(); p.fill()
            lineDark.setStroke(); p.lineWidth = outlineW * 2; p.lineJoinStyle = .round; p.stroke()
        } else {
            color.setFill(); p.fill()
        }
    }
}

func easeOut(_ u: Double) -> Double { 1 - (1 - u) * (1 - u) }
func lerp(_ a: Double, _ b: Double, _ u: Double) -> Double { a + (b - a) * u }

/// Ferreiro vetorial numa célula de 102 x 90 pontos (coordenadas com y para baixo). `t` em segundos.
func drawVectorSmith(at o: NSPoint, t: Double, project: String) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState()
    defer { ctx.restoreGraphicsState() }
    let move = NSAffineTransform()
    move.translateX(by: o.x, yBy: o.y)
    move.concat()
    ctx.shouldAntialias = true

    let shirt = shirtColor(for: project)
    let skin = hex(0xd99a70), skinShade = hex(0xb87a52)
    let pants = hex(0x34405e), shoe = hex(0x23262e)
    let sleeve = shirt.blended(withFraction: 0.14, of: .black) ?? shirt
    let steelDark = hex(0x3e434c), steelMid = hex(0x59606b), steelLight = hex(0x7d8590)

    // martelo: sobe devagar, segura, desce rápido, bate e repica
    let period = 0.75
    let p = t.truncatingRemainder(dividingBy: period) / period
    let up = -70.0, hit = 11.0
    var angle: Double
    switch p {
    case ..<0.45: angle = lerp(hit, up, easeOut(p / 0.45))
    case ..<0.62: angle = up - 7 * sin(.pi * (p - 0.45) / 0.17)
    case ..<0.72: let u = (p - 0.62) / 0.10; angle = lerp(up, hit, u * u)
    default: angle = hit - 5 * sin(.pi * min((p - 0.72) / 0.14, 1))
    }
    let struck = p >= 0.72 ? 1 - (p - 0.72) / 0.28 : 0
    // respiração pesada, e o corpo afunda junto com a batida
    let b = CGFloat(sin(t * 2 * .pi / 1.5)) * 0.7 + CGFloat(struck * struck) * 2
    let a = angle * .pi / 180
    let dir = NSPoint(x: cos(a), y: sin(a))
    let shoulder = NSPoint(x: 48, y: 46 + b)
    func at(_ d: CGFloat) -> NSPoint { NSPoint(x: shoulder.x + dir.x * d, y: shoulder.y + dir.y * d) }
    let head = NSRect(x: 22, y: 7 + b, width: 28, height: 28)

    // sombra no chão
    NSColor.black.withAlphaComponent(0.16).setFill()
    NSBezierPath(ovalIn: NSRect(x: 18, y: 83, width: 82, height: 6)).fill()

    // brilho do metal em brasa, atrás de tudo
    let heat = 0.55 + 0.45 * struck
    NSColor(srgbRed: 1, green: 0.55, blue: 0.15, alpha: 0.22 * heat).setFill()
    NSBezierPath(ovalIn: NSRect(x: 70, y: 50, width: 26, height: 16)).fill()

    for outline in [true, false] {
        let pen = Pen(outline: outline)

        // bigorna
        pen.box(NSRect(x: 71, y: 76, width: 24, height: 9), 2.5, steelDark)
        pen.box(NSRect(x: 77, y: 68, width: 12, height: 9), 1.5, steelMid)
        let top = NSBezierPath()
        top.move(to: NSPoint(x: 72, y: 61))
        top.line(to: NSPoint(x: 98, y: 61))
        top.line(to: NSPoint(x: 98, y: 69))
        top.line(to: NSPoint(x: 75, y: 69))
        top.curve(to: NSPoint(x: 61, y: 61), controlPoint1: NSPoint(x: 68, y: 68), controlPoint2: NSPoint(x: 64, y: 63))
        top.close()
        pen.path(top, steelLight)
        if !outline {
            steelMid.setFill(); NSRect(x: 72, y: 66.5, width: 26, height: 2.5).fill()
            NSColor(srgbRed: 1, green: 0.42 + 0.33 * heat, blue: 0.12 + 0.2 * heat, alpha: 1).setFill()
            NSBezierPath(roundedRect: NSRect(x: 75, y: 58, width: 15, height: 3.5), xRadius: 1.75, yRadius: 1.75).fill()
        }

        // pernas e sapatos
        pen.box(NSRect(x: 27, y: 64, width: 8, height: 19), 4, pants)
        pen.box(NSRect(x: 38, y: 64, width: 8, height: 19), 4, pants)
        pen.box(NSRect(x: 24, y: 79, width: 12, height: 6), 3, shoe)
        pen.box(NSRect(x: 37, y: 79, width: 12, height: 6), 3, shoe)

        // braço esquerdo, parado
        pen.line(NSPoint(x: 25, y: 46 + b), NSPoint(x: 21, y: 56 + b), 8, sleeve)
        pen.line(NSPoint(x: 21, y: 55 + b), NSPoint(x: 20, y: 64 + b), 7, skin)
        pen.oval(NSRect(x: 16.5, y: 62 + b, width: 7.5, height: 7.5), skin)

        // tronco
        pen.box(NSRect(x: 23, y: 38 + b, width: 27, height: 30), 9, shirt)

        // pescoço, orelha e cabeça
        pen.box(NSRect(x: 31, y: 31 + b, width: 10, height: 8), 3, skinShade)
        pen.oval(NSRect(x: 19, y: 19 + b, width: 7, height: 8), skinShade)
        pen.oval(head, skin)
        pen.oval(NSRect(x: 15, y: 9 + b, width: 8, height: 6), hex(0xc8392f))
        pen.oval(NSRect(x: 14, y: 13 + b, width: 6, height: 7), hex(0xa82c24))
        pen.oval(NSRect(x: 25, y: 28 + b, width: 22, height: 11), hex(0x4a2e18))
        let chin = NSBezierPath()
        chin.move(to: NSPoint(x: 27, y: 34 + b)); chin.line(to: NSPoint(x: 45, y: 34 + b))
        chin.line(to: NSPoint(x: 36, y: 46 + b)); chin.close()
        pen.path(chin, hex(0x4a2e18))

        // martelo e braço de trabalho
        pen.line(at(15), at(37), 4, hex(0x5e3c1c))
        ctx.saveGraphicsState()
        let headT = NSAffineTransform()
        headT.translateX(by: at(35).x, yBy: at(35).y)
        headT.rotate(byRadians: a)
        headT.concat()
        pen.box(NSRect(x: -5, y: -9, width: 10, height: 18), 1.5, hex(0x6f7782))
        if !outline {
            hex(0xa3abb5).setFill(); NSRect(x: -5, y: -9, width: 2.5, height: 18).fill()
            hex(0x4c535c).setFill(); NSRect(x: 3, y: -9, width: 2, height: 18).fill()
        }
        ctx.restoreGraphicsState()
        pen.line(shoulder, at(8), 8, sleeve)
        pen.line(at(7), at(16), 7.5, skin)
        pen.oval(NSRect(x: at(16).x - 4.5, y: at(16).y - 4.5, width: 9, height: 9), skin)
    }

    // detalhes dentro das formas (sem contorno próprio)
    let hem = NSBezierPath(roundedRect: NSRect(x: 23, y: 38 + b, width: 27, height: 30), xRadius: 9, yRadius: 9)
    ctx.saveGraphicsState()
    hem.addClip()
    sleeve.setFill(); NSRect(x: 23, y: 63 + b, width: 27, height: 6).fill()
    ctx.restoreGraphicsState()

    ctx.saveGraphicsState()
    NSBezierPath(ovalIn: head).addClip()
    hex(0xc8392f).setFill(); NSRect(x: 20, y: 5 + b, width: 32, height: 10).fill()
    hex(0xa82c24).setFill(); NSRect(x: 20, y: 13 + b, width: 32, height: 2).fill()
    hex(0x4a2e18).setFill(); NSBezierPath(ovalIn: NSRect(x: 21, y: 23 + b, width: 30, height: 22)).fill()
    ctx.restoreGraphicsState()
    hex(0x4a2e18).setFill()
    NSBezierPath(ovalIn: NSRect(x: 25, y: 28 + b, width: 22, height: 11)).fill()
    let chin = NSBezierPath()
    chin.move(to: NSPoint(x: 27, y: 34 + b)); chin.line(to: NSPoint(x: 45, y: 34 + b))
    chin.line(to: NSPoint(x: 36, y: 46 + b)); chin.close(); chin.fill()
    // boca: careta fechada
    hex(0x2a170b).setFill(); NSRect(x: 31.5, y: 30.5 + b, width: 9, height: 1.5).fill()
    // bigode grosso caído
    let stache = NSBezierPath()
    stache.move(to: NSPoint(x: 27, y: 30 + b))
    stache.curve(to: NSPoint(x: 45, y: 30 + b), controlPoint1: NSPoint(x: 30, y: 23 + b), controlPoint2: NSPoint(x: 42, y: 23 + b))
    stache.line(to: NSPoint(x: 43, y: 29 + b))
    stache.curve(to: NSPoint(x: 29, y: 29 + b), controlPoint1: NSPoint(x: 40, y: 26 + b), controlPoint2: NSPoint(x: 32, y: 26 + b))
    stache.close()
    hex(0x2f1c0e).setFill(); stache.fill()
    // nariz largo
    skinShade.setFill(); NSBezierPath(ovalIn: NSRect(x: 33, y: 20 + b, width: 7, height: 5)).fill()
    // olhos semicerrados, sem piscar
    lineDark.setFill()
    NSRect(x: 28.5, y: 18.5 + b, width: 4.5, height: 1.8).fill()
    NSRect(x: 39.5, y: 18.5 + b, width: 4.5, height: 1.8).fill()
    // brilho da brasa nos olhos logo depois da batida
    if struck > 0.4 {
        hex(0xffb347).withAlphaComponent(CGFloat(struck)).setFill()
        NSRect(x: 31, y: 18.5 + b, width: 1.2, height: 1.2).fill()
        NSRect(x: 42, y: 18.5 + b, width: 1.2, height: 1.2).fill()
    }
    // sobrancelhas grossas franzidas
    func brow(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: x1, y: y1 + b)); p.line(to: NSPoint(x: x2, y: y2 + b))
        p.lineWidth = 2.6; p.lineCapStyle = .round
        hex(0x2a170b).setStroke(); p.stroke()
    }
    brow(27.5, 13.5, 34, 16.5)
    brow(45, 13.5, 38.5, 16.5)
    // cicatriz cortando a sobrancelha
    let scar = NSBezierPath()
    scar.move(to: NSPoint(x: 41, y: 11.5 + b)); scar.line(to: NSPoint(x: 44.5, y: 22 + b))
    scar.lineWidth = 1.1; scar.lineCapStyle = .round
    hex(0xf0c2a2).setStroke(); scar.stroke()
    // gota de suor que escorre de tempos em tempos
    let sweat = t.truncatingRemainder(dividingBy: 1.5) / 1.5
    if sweat < 0.6 {
        let sy = 16 + CGFloat(sweat) * 14
        hex(0x9fd8ff).withAlphaComponent(0.9).setFill()
        NSBezierPath(ovalIn: NSRect(x: 47.5, y: sy + b, width: 2.4, height: 3.4)).fill()
    }

    // ícone do projeto estampado no peito (a mão do martelo passa por cima quando abaixa)
    drawEmblem(project, in: NSRect(x: 28, y: 44 + b, width: 17, height: 17), on: shirt)
    if angle > -20 {
        Pen(outline: true).line(at(7), at(16), 7.5, skin)
        Pen(outline: false).line(shoulder, at(8), 8, sleeve)
        Pen(outline: false).line(at(7), at(16), 7.5, skin)
    }

    // faíscas da batida
    if struck > 0 {
        let k = 1 - struck
        let impact = NSPoint(x: 82, y: 58)
        if k < 0.25 {
            let r = 6 + 22 * k
            NSColor(srgbRed: 1, green: 0.9, blue: 0.6, alpha: 0.75 * (1 - k * 4)).setFill()
            NSBezierPath(ovalIn: NSRect(x: impact.x - r, y: impact.y - r, width: 2 * r, height: 2 * r)).fill()
        }
        let cycle = Int(t / period)
        for i in 0..<14 {
            let ang = (-170 + Double((i * 37 + cycle * 53) % 160)) * .pi / 180
            let speed = 20 + Double((i * 13 + cycle * 7) % 18)
            let x = impact.x + CGFloat(cos(ang) * speed * k)
            let y = impact.y + CGFloat(sin(ang) * speed * k + 22 * k * k)
            let color = i % 2 == 0 ? hex(0xffe066) : hex(0xff9a2e)
            let r = 2.3 * (1 - k) + 0.6
            color.withAlphaComponent(1 - k * 0.8).setFill()
            NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)).fill()
        }
    }
}

/// Idoso no caça-níquel, vetorial, rabugento. Ciclo de 2 s: puxa a alavanca, os rolos giram e param
/// um a um. A cada três rodadas sai o jackpot; nas outras ele resmunga.
func drawVectorGambler(at o: NSPoint, t: Double, project: String) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState()
    defer { ctx.restoreGraphicsState() }
    let move = NSAffineTransform()
    move.translateX(by: o.x, yBy: o.y)
    move.concat()
    ctx.shouldAntialias = true

    let shirt = shirtColor(for: project)
    let skin = hex(0xeebf9c), skinShade = hex(0xd29c78)
    let pants = hex(0x5b4a3a), shoe = hex(0x23262e)
    let hair = hex(0xf1f1ec)
    let sleeve = shirt.blended(withFraction: 0.14, of: .black) ?? shirt
    let gold = hex(0xf2b61f)

    let period = 2.0
    let cycle = Int(t / period)
    let p = t.truncatingRemainder(dividingBy: period) / period
    let jackpot = cycle % 3 == 2

    // alavanca: espera em cima, desce com força, solta e volta balançando
    var lever: Double
    switch p {
    case ..<0.12: lever = -100
    case ..<0.22: let u = (p - 0.12) / 0.10; lever = lerp(-100, -160, u * u)
    case ..<0.30: lever = -160
    case ..<0.40: let u = (p - 0.30) / 0.10; lever = lerp(-160, -100, easeOut(u)) + 10 * sin(.pi * u)
    case ..<0.50: lever = -100 - 5 * sin(.pi * (p - 0.40) / 0.10)
    default: lever = -100
    }
    let holding = p < 0.31
    // a alavanca desce vindo para a frente: a bola cai junto à lateral da máquina e cresce um pouco
    let pull = CGFloat(max(-0.25, min(1, (-100 - lever) / 60)))
    let b = CGFloat(sin(t * 2 * .pi / 2)) * 0.6 + max(pull, 0) * 1.6
    let pivot = NSPoint(x: 64.5, y: 63)
    let knob = NSPoint(x: 62 - 3 * pull, y: 40 + 20 * pull)
    let knobR = 4 + 1.2 * max(pull, 0)
    let shoulder = NSPoint(x: 47, y: 46 + b)
    let hand = holding ? NSPoint(x: knob.x - 1, y: knob.y + 2.5) : NSPoint(x: 56, y: 60 + b)

    // rolos
    let stops = [0.50, 0.62, 0.74]
    func result(_ c: Int) -> [Int] {
        if c % 3 == 2 { return [1, 1, 1] }
        var r = [(c * 7 + 1) % 4, (c * 5 + 2) % 4, (c * 3 + 3) % 4]
        if r[0] == r[1] && r[1] == r[2] { r[2] = (r[2] + 1) % 4 }
        return r
    }
    let shown = p < 0.30 ? result(cycle - 1) : result(cycle)
    let win = jackpot && p >= 0.74
    let grumble = !jackpot && p >= 0.76 && p < 0.98

    // sombra no chão
    NSColor.black.withAlphaComponent(0.16).setFill()
    NSBezierPath(ovalIn: NSRect(x: 16, y: 83, width: 86, height: 6)).fill()

    let head = NSRect(x: 23, y: 8 + b, width: 27, height: 27)
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        // máquina
        pen.box(NSRect(x: 64, y: 80, width: 36, height: 6), 2, hex(0x6e121b))
        pen.box(NSRect(x: 66, y: 28, width: 32, height: 54), 4, hex(0xb3202a))
        pen.box(NSRect(x: 64, y: 14, width: 36, height: 17), 8, gold)
        // velho: pernas, braço parado, tronco, cabeça
        pen.box(NSRect(x: 27, y: 64, width: 8, height: 19), 4, pants)
        pen.box(NSRect(x: 38, y: 64, width: 8, height: 19), 4, pants)
        pen.box(NSRect(x: 24, y: 79, width: 12, height: 6), 3, shoe)
        pen.box(NSRect(x: 37, y: 79, width: 12, height: 6), 3, shoe)
        pen.line(NSPoint(x: 25, y: 46 + b), NSPoint(x: 21, y: 56 + b), 8, sleeve)
        pen.line(NSPoint(x: 21, y: 55 + b), NSPoint(x: 20, y: 63 + b), 6, skin)
        pen.oval(NSRect(x: 16.5, y: 61 + b, width: 7.5, height: 7.5), skin)
        pen.box(NSRect(x: 23, y: 38 + b, width: 27, height: 30), 9, shirt)
        pen.box(NSRect(x: 31, y: 31 + b, width: 10, height: 8), 3, skinShade)
        pen.oval(NSRect(x: 19.5, y: 18 + b, width: 7, height: 9), skinShade)
        pen.oval(head, skin)
        pen.oval(NSRect(x: 19, y: 15 + b, width: 8, height: 11), hair)
        pen.oval(NSRect(x: 46, y: 15 + b, width: 7, height: 11), hair)
        pen.oval(NSRect(x: 33.5, y: 19 + b, width: 9, height: 8), skinShade)
    }

    // painel da máquina
    let lit = Int(t * 10) % 5
    for i in 0..<5 {
        let on = win ? (Int(t * 12) + i) % 2 == 0 : (p >= 0.30 && p < 0.74 ? i == lit : false)
        (on ? hex(0xfff3b0) : hex(0xb8860b)).setFill()
        NSBezierPath(ovalIn: NSRect(x: 69.5 + CGFloat(i) * 5.6, y: 20.5, width: 3.6, height: 3.6)).fill()
    }
    hex(0x2a2a33).setFill(); NSBezierPath(roundedRect: NSRect(x: 68, y: 35, width: 28, height: 20), xRadius: 3, yRadius: 3).fill()
    let window = NSRect(x: 70, y: 37, width: 24, height: 16)
    hex(0xfbfaf5).setFill(); window.fill()
    for i in 0..<3 {
        let col = NSRect(x: window.minX + CGFloat(i) * 8, y: window.minY, width: 8, height: window.height)
        let center = NSPoint(x: col.midX, y: col.midY)
        ctx.saveGraphicsState()
        NSBezierPath(rect: col).addClip()
        if p >= 0.30 && p < stops[i] {
            let speed = 70.0
            let offset = CGFloat((t * speed + Double(i) * 4).truncatingRemainder(dividingBy: 10))
            for k in -1...2 {
                let sym = (k + Int(t * speed / 10) + i * 2) & 3
                drawSlotSymbol(sym, at: NSPoint(x: center.x, y: center.y - 10 + CGFloat(k) * 10 + offset), alpha: 0.55)
            }
        } else {
            drawSlotSymbol(shown[i], at: center, alpha: 1)
        }
        ctx.restoreGraphicsState()
    }
    hex(0x2a2a33).setFill()
    NSRect(x: 77.6, y: 37, width: 0.8, height: 16).fill()
    NSRect(x: 85.6, y: 37, width: 0.8, height: 16).fill()
    hex(0xe03a4a).withAlphaComponent(0.45).setFill(); NSRect(x: 70, y: 44.6, width: 24, height: 0.8).fill()
    hex(0x2a2a33).setFill()
    NSBezierPath(roundedRect: NSRect(x: 79, y: 59, width: 6, height: 2), xRadius: 1, yRadius: 1).fill()   // ranhura da ficha
    NSBezierPath(roundedRect: NSRect(x: 71, y: 67, width: 22, height: 9), xRadius: 2, yRadius: 2).fill()  // bandeja
    if win {
        let k = (p - 0.74) / 0.26
        for (i, x) in [74, 78, 82, 86, 89].enumerated() where k > Double(i) * 0.1 {
            drawCoin(at: NSPoint(x: CGFloat(x), y: 73.5), r: 2.4)
        }
    }

    // rosto rabugento
    hex(0xc58d6b).setFill()
    NSRect(x: 30, y: 11.5 + b, width: 12, height: 0.9).fill()
    NSRect(x: 31.5, y: 13.6 + b, width: 9, height: 0.9).fill()
    NSBezierPath(ovalIn: NSRect(x: 26, y: 12 + b, width: 3, height: 2.4)).fill()   // mancha da idade
    let gold2 = hex(0xc9a227)
    for cx in [30.5, 42.0] {
        let lens = NSBezierPath(ovalIn: NSRect(x: cx - 4.4, y: 16.5 + b, width: 8.8, height: 8.4))
        hex(0xbfe3ff).withAlphaComponent(0.3).setFill(); lens.fill()
        if win {
            lineDark.setFill(); NSBezierPath(ovalIn: NSRect(x: cx - 1.4, y: 19.3 + b, width: 2.8, height: 2.8)).fill()
        } else {
            lineDark.setFill(); NSRect(x: cx - 1.6, y: 20.2 + b, width: 3.2, height: 1.4).fill()
        }
        gold2.setStroke(); lens.lineWidth = 1.3; lens.stroke()
        NSColor.white.withAlphaComponent(0.8).setFill()
        NSRect(x: cx + 1, y: 18 + b, width: 1.2, height: 1.2).fill()
    }
    let bridge = NSBezierPath()
    bridge.move(to: NSPoint(x: 34.9, y: 20.5 + b)); bridge.line(to: NSPoint(x: 37.6, y: 20.5 + b))
    bridge.move(to: NSPoint(x: 26.1, y: 20.5 + b)); bridge.line(to: NSPoint(x: 23, y: 19.5 + b))
    bridge.lineWidth = 1.1; gold2.setStroke(); bridge.stroke()
    func brow(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: x1, y: y1 + b)); p.line(to: NSPoint(x: x2, y: y2 + b))
        p.lineWidth = 3; p.lineCapStyle = .round
        hair.setStroke(); p.stroke()
        p.lineWidth = 0.6; hex(0xb9b9b2).setStroke(); p.stroke()
    }
    if win { brow(26.5, 13.5, 33.5, 12.5); brow(46, 13.5, 39, 12.5) }
    else { brow(26, 13.5, 34, 16.5); brow(46.5, 13.5, 38.5, 16.5) }
    skinShade.setFill(); NSBezierPath(ovalIn: NSRect(x: 33.5, y: 19 + b, width: 9, height: 8)).fill()
    hex(0xc0846a).setFill(); NSBezierPath(ovalIn: NSRect(x: 35, y: 23.5 + b, width: 2, height: 1.5)).fill()
    // bigode branco e boca
    let stache = NSBezierPath()
    stache.move(to: NSPoint(x: 29, y: 30 + b))
    stache.curve(to: NSPoint(x: 46, y: 30 + b), controlPoint1: NSPoint(x: 31, y: 25 + b), controlPoint2: NSPoint(x: 43, y: 25 + b))
    stache.line(to: NSPoint(x: 44, y: 29.5 + b))
    stache.curve(to: NSPoint(x: 31, y: 29.5 + b), controlPoint1: NSPoint(x: 41, y: 27.5 + b), controlPoint2: NSPoint(x: 34, y: 27.5 + b))
    stache.close()
    if win {
        hex(0x5a2420).setFill(); NSBezierPath(ovalIn: NSRect(x: 34, y: 29 + b, width: 7, height: 4.5)).fill()
    } else {
        let frown = NSBezierPath()
        frown.move(to: NSPoint(x: 33, y: 33 + b))
        frown.curve(to: NSPoint(x: 42, y: 33 + b), controlPoint1: NSPoint(x: 35, y: 30.5 + b), controlPoint2: NSPoint(x: 40, y: 30.5 + b))
        frown.lineWidth = 1.3; hex(0x5a2420).setStroke(); frown.stroke()
    }
    hair.setFill(); stache.fill()

    drawEmblem(project, in: NSRect(x: 28, y: 44 + b, width: 17, height: 17), on: shirt)

    // alavanca e braço que puxa
    let la2 = NSPoint(x: hand.x - shoulder.x, y: hand.y - shoulder.y)
    let len = max(sqrt(la2.x * la2.x + la2.y * la2.y), 1)
    let elbowCut = NSPoint(x: shoulder.x + la2.x / len * min(8, len * 0.5), y: shoulder.y + la2.y / len * min(8, len * 0.5))
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        pen.line(pivot, knob, 3 + max(pull, 0), hex(0xa3abb5))
        pen.oval(NSRect(x: pivot.x - 3.5, y: pivot.y - 3.5, width: 7, height: 7), hex(0x4a4f57))
        pen.oval(NSRect(x: knob.x - knobR, y: knob.y - knobR, width: 2 * knobR, height: 2 * knobR), hex(0xe03a4a))
        pen.line(shoulder, elbowCut, 8, sleeve)
        pen.line(elbowCut, hand, 6, skin)
        pen.oval(NSRect(x: hand.x - 4, y: hand.y - 4, width: 8, height: 8), skin)
    }
    NSColor.white.withAlphaComponent(0.6).setFill()
    NSBezierPath(ovalIn: NSRect(x: knob.x - 2.2, y: knob.y - 2.6, width: 2.2, height: 2)).fill()

    // moedas pulando da bandeja no jackpot
    if win {
        let k = (p - 0.74) / 0.26
        for i in 0..<7 {
            let vx = -14 + Double(i) * 5.5
            let vy = -26 - Double((i * 7) % 9)
            let x = 82 + CGFloat(vx * k)
            let y = 70 + CGFloat(vy * k + 46 * k * k)
            drawCoin(at: NSPoint(x: x, y: y), r: 2.4)
        }
    }
    // resmungo quando perde
    if grumble {
        let bubble = NSRect(x: 0, y: -4, width: 22, height: 11)
        lineDark.setFill()
        NSBezierPath(roundedRect: bubble, xRadius: 5, yRadius: 5).fill()
        let tail = NSBezierPath()
        tail.move(to: NSPoint(x: 15, y: bubble.maxY - 1)); tail.line(to: NSPoint(x: 21, y: bubble.maxY + 4))
        tail.line(to: NSPoint(x: 19, y: bubble.maxY - 1)); tail.close(); tail.fill()
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 7.5, weight: .black),
                                                    .foregroundColor: hex(0xffd84a)]
        let text = "#@!" as NSString
        let sz = text.size(withAttributes: attrs)
        text.draw(at: NSPoint(x: bubble.midX - sz.width / 2, y: bubble.midY - sz.height / 2), withAttributes: attrs)
    }
}

/// Braço de dois segmentos (ombro, cotovelo, mão) que alcança o alvo com o cotovelo para baixo.
/// Se o alvo estiver longe demais, a mão para no alcance máximo, na direção dele.
func reachArm(from s: NSPoint, to target: NSPoint, upper l1: CGFloat, lower l2: CGFloat) -> (elbow: NSPoint, hand: NSPoint) {
    let dx = target.x - s.x, dy = target.y - s.y
    let dist = max(sqrt(dx * dx + dy * dy), 0.001)
    let d = min(max(dist, abs(l1 - l2) + 0.01), l1 + l2 - 0.01)
    let theta = atan2(dy, dx)
    let a = acos((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))
    let e1 = NSPoint(x: s.x + l1 * cos(theta + a), y: s.y + l1 * sin(theta + a))
    let e2 = NSPoint(x: s.x + l1 * cos(theta - a), y: s.y + l1 * sin(theta - a))
    let elbow = e1.y > e2.y ? e1 : e2
    let hand = NSPoint(x: s.x + dx / dist * d, y: s.y + dy / dist * d)
    return (elbow, hand)
}

/// Penélope no tear vertical grego, tecendo a mortalha de Laerte. Ciclo de 8 s: de dia tece
/// (o tecido desce linha a linha), à noite desfaz o trabalho, olhando de lado para ninguém ver.
func drawVectorWeaver(at o: NSPoint, t: Double, project: String) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState()
    defer { ctx.restoreGraphicsState() }
    let move = NSAffineTransform()
    move.translateX(by: o.x, yBy: o.y)
    move.concat()
    ctx.shouldAntialias = true

    let shirt = shirtColor(for: project)
    let skin = hex(0xe8bc98), skinShade = hex(0xcf9a74)
    let hair = hex(0x26170f), hairLight = hex(0x3d261a)
    let skirtColor = shirt.blended(withFraction: 0.22, of: .black) ?? shirt
    let sleeve = shirt.blended(withFraction: 0.14, of: .black) ?? shirt
    let gold = hex(0xd9a520)
    let wood = hex(0x7a4f2a), woodDark = hex(0x5c3a1d)
    let cloth = hex(0xeee4cc)

    let period = 8.0
    let p = t.truncatingRemainder(dividingBy: period) / period
    let night = p >= 0.75
    let weaveU = night ? 1 - (p - 0.75) / 0.25 : p / 0.75            // 0..1 do tecido
    let clothH = CGFloat(4 + 40 * (night ? weaveU * weaveU : weaveU))
    let top: CGFloat = 15
    let fell = top + clothH                                          // linha onde entra a trama
    let b = CGFloat(sin(t * 2 * .pi / 2.5)) * 0.6

    // lançadeira: vai e volta na linha do tecido, de dia
    let sh = 0.5 - 0.5 * cos(2 * .pi * t / 1.2)
    let shuttle = NSPoint(x: 69 + 25 * CGFloat(sh), y: fell + 1.2)

    // sombra no chão
    NSColor.black.withAlphaComponent(0.16).setFill()
    NSBezierPath(ovalIn: NSRect(x: 14, y: 83, width: 88, height: 6)).fill()

    // lua e estrelas de noite
    if night {
        let fade = CGFloat(min(1, (p - 0.75) / 0.05, (1 - p) / 0.04))
        hex(0xf3ecc8).withAlphaComponent(fade).setFill()
        // lua crescente acima do tear: o disco recortado por outro disco
        let disc = NSRect(x: 84, y: -9, width: 10, height: 10)
        ctx.saveGraphicsState()
        NSBezierPath(ovalIn: disc).addClip()
        let crescent = NSBezierPath(rect: disc)
        crescent.appendOval(in: disc.offsetBy(dx: 3.2, dy: -1.6))
        crescent.windingRule = .evenOdd
        crescent.fill()
        ctx.restoreGraphicsState()
        for (i, star) in [(74.0, -6.0), (99.0, -3.0), (60.0, 1.0)].enumerated() {
            let tw = CGFloat(0.4 + 0.6 * abs(sin(t * 3 + Double(i))))
            hex(0xf3ecc8).withAlphaComponent(fade * tw).setFill()
            NSBezierPath(ovalIn: NSRect(x: star.0, y: star.1, width: 1.8, height: 1.8)).fill()
        }
    }

    // tear: traves, urdidura, pesos de barro
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        pen.box(NSRect(x: 64, y: 8, width: 3.5, height: 77), 1.2, wood)
        pen.box(NSRect(x: 96.5, y: 8, width: 3.5, height: 77), 1.2, wood)
        pen.box(NSRect(x: 61, y: 9, width: 42, height: 5.5), 2, woodDark)
    }
    let threads: [CGFloat] = [70, 74, 78, 82, 86, 90, 94]
    for (i, x) in threads.enumerated() {
        let sway = CGFloat(sin(t * 1.7 + Double(i) * 0.8)) * 0.6
        let path = NSBezierPath()
        path.move(to: NSPoint(x: x, y: top))
        path.line(to: NSPoint(x: x + sway, y: 72))
        path.lineWidth = 0.7
        hex(0xd8ccb0).setStroke(); path.stroke()
    }
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        for (i, x) in threads.enumerated() {
            let sway = CGFloat(sin(t * 1.7 + Double(i) * 0.8)) * 0.6
            pen.oval(NSRect(x: x + sway - 2.2, y: 71 + CGFloat(i % 2), width: 4.4, height: 5.4), hex(0xa4583a))
        }
    }
    // mortalha: tecido claro com faixas de grega dourada
    let clothRect = NSRect(x: 68, y: top, width: 28, height: clothH)
    cloth.setFill(); clothRect.fill()
    ctx.saveGraphicsState()
    NSBezierPath(rect: clothRect).addClip()
    for band in stride(from: top + 5, to: top + 44, by: 12) {
        gold.setFill(); NSRect(x: 68, y: band, width: 28, height: 0.8).fill()
        NSRect(x: 68, y: band + 3.6, width: 28, height: 0.8).fill()
        var x: CGFloat = 69
        while x < 96 {   // grega simplificada: ganchos alternados
            NSRect(x: x, y: band + 0.8, width: 0.8, height: 2).fill()
            NSRect(x: x, y: band + 1.8, width: 2.4, height: 0.8).fill()
            NSRect(x: x + 2.4, y: band + 1.8, width: 0.8, height: 1.8).fill()
            x += 4.4
        }
    }
    hex(0xd9cdb0).setFill(); NSRect(x: 68, y: fell - 1.2, width: 28, height: 1.2).fill()
    ctx.restoreGraphicsState()
    if !night {
        for outline in [true, false] {
            Pen(outline: outline).box(NSRect(x: shuttle.x - 3.5, y: shuttle.y - 1.3, width: 7, height: 2.6), 1.3, hex(0xb07a45))
        }
    }

    // Penélope
    let head = NSRect(x: 22, y: 8 + b, width: 27, height: 27)
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        // cabelo comprido caindo nas costas e coque
        pen.box(NSRect(x: 18, y: 15 + b, width: 15, height: 38), 7, hair)
        pen.oval(NSRect(x: 12, y: 5 + b, width: 13, height: 12), hair)
        // saia longa (quíton) e sandálias
        let skirt = NSBezierPath()
        skirt.move(to: NSPoint(x: 24, y: 62 + b))
        skirt.line(to: NSPoint(x: 49, y: 62 + b))
        skirt.line(to: NSPoint(x: 54, y: 83))
        skirt.line(to: NSPoint(x: 19, y: 83))
        skirt.close()
        pen.path(skirt, skirtColor)
        pen.oval(NSRect(x: 24, y: 81, width: 10, height: 4.5), hex(0x6b4423))
        pen.oval(NSRect(x: 39, y: 81, width: 10, height: 4.5), hex(0x6b4423))
        // braço esquerdo segurando o novelo
        pen.line(NSPoint(x: 25, y: 46 + b), NSPoint(x: 21, y: 56 + b), 7, sleeve)
        pen.line(NSPoint(x: 21, y: 55 + b), NSPoint(x: 21, y: 62 + b), 5.5, skin)
        pen.oval(NSRect(x: 15.5, y: 60 + b, width: 10, height: 9), hex(0xe9dcbf))
        pen.box(NSRect(x: 23, y: 38 + b, width: 27, height: 28), 9, shirt)
        pen.box(NSRect(x: 31, y: 31 + b, width: 10, height: 8), 3, skinShade)
        pen.oval(head, skin)
    }
    // dobras da saia e cinto dourado
    skirtColor.blended(withFraction: 0.25, of: .black)?.setStroke()
    for x in [30.0, 37.0, 44.0] {
        let fold = NSBezierPath()
        fold.move(to: NSPoint(x: CGFloat(x), y: 67 + b))
        fold.line(to: NSPoint(x: CGFloat(x) + (CGFloat(x) - 36.5) * 0.25, y: 82))
        fold.lineWidth = 0.8; fold.stroke()
    }
    gold.setFill(); NSRect(x: 23.5, y: 62 + b, width: 26, height: 2).fill()
    // fio do novelo
    let yarn = NSBezierPath()
    yarn.move(to: NSPoint(x: 18, y: 63 + b)); yarn.curve(to: NSPoint(x: 24, y: 66 + b),
                                                         controlPoint1: NSPoint(x: 20, y: 61 + b), controlPoint2: NSPoint(x: 22, y: 68 + b))
    yarn.move(to: NSPoint(x: 17, y: 66 + b)); yarn.line(to: NSPoint(x: 24, y: 62 + b))
    yarn.lineWidth = 0.6; hex(0xc9b88f).setStroke(); yarn.stroke()

    // cabelo da frente, repartido, e diadema
    ctx.saveGraphicsState()
    NSBezierPath(ovalIn: head).addClip()
    hair.setFill()
    let fringe = NSBezierPath()
    fringe.move(to: NSPoint(x: 20, y: 6 + b))
    fringe.line(to: NSPoint(x: 52, y: 6 + b))
    fringe.line(to: NSPoint(x: 52, y: 18 + b))
    fringe.curve(to: NSPoint(x: 36, y: 13 + b), controlPoint1: NSPoint(x: 47, y: 13 + b), controlPoint2: NSPoint(x: 41, y: 12 + b))
    fringe.curve(to: NSPoint(x: 20, y: 22 + b), controlPoint1: NSPoint(x: 30, y: 13 + b), controlPoint2: NSPoint(x: 23, y: 14 + b))
    fringe.close(); fringe.fill()
    hair.setFill(); NSRect(x: 20, y: 14 + b, width: 6, height: 22).fill()
    hairLight.setFill(); NSRect(x: 35.5, y: 6 + b, width: 1, height: 7).fill()
    ctx.restoreGraphicsState()
    let diadem = NSBezierPath()
    diadem.move(to: NSPoint(x: 24, y: 13.5 + b))
    diadem.curve(to: NSPoint(x: 48, y: 13.5 + b), controlPoint1: NSPoint(x: 31, y: 9.5 + b), controlPoint2: NSPoint(x: 41, y: 9.5 + b))
    diadem.lineWidth = 1.5; gold.setStroke(); diadem.stroke()
    hex(0x2f8f7a).setFill(); NSBezierPath(ovalIn: NSRect(x: 34.6, y: 9.6 + b, width: 2.8, height: 2.8)).fill()
    gold.setFill(); NSBezierPath(ovalIn: NSRect(x: 12 + 5, y: 5 + b + 9, width: 3, height: 3)).fill()

    // rosto sério; de noite olha de lado, desconfiada
    let look: CGFloat = night ? -1.2 : 1.1
    for cx in [31.0, 41.5] {
        hex(0xfaf6ef).setFill(); NSBezierPath(ovalIn: NSRect(x: cx - 2.4, y: 18.6 + b, width: 4.8, height: 3)).fill()
        hex(0x2a1a10).setFill(); NSBezierPath(ovalIn: NSRect(x: cx - 1.2 + look, y: 18.7 + b, width: 2.4, height: 2.8)).fill()
        let lid = NSBezierPath()
        lid.move(to: NSPoint(x: cx - 2.8, y: 19 + b)); lid.line(to: NSPoint(x: cx + 2.8, y: 18.4 + b))
        lid.lineWidth = 1.1; lineDark.setStroke(); lid.stroke()
    }
    func brow(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: x1, y: y1 + b)); p.line(to: NSPoint(x: x2, y: y2 + b))
        p.lineWidth = 1.3; p.lineCapStyle = .round
        hair.setStroke(); p.stroke()
    }
    brow(27.5, 15.4, 33.5, 16.4)
    brow(45, 15.4, 39, 16.4)
    skinShade.setFill()
    let nose = NSBezierPath()
    nose.move(to: NSPoint(x: 36.5, y: 20 + b)); nose.line(to: NSPoint(x: 38.6, y: 25.5 + b)); nose.line(to: NSPoint(x: 35.8, y: 25.8 + b)); nose.close()
    nose.fill()
    hex(0xa8505a).setFill(); NSBezierPath(roundedRect: NSRect(x: 34, y: 28.6 + b, width: 6, height: 1.7), xRadius: 0.8, yRadius: 0.8).fill()

    drawEmblem(project, in: NSRect(x: 28, y: 43 + b, width: 17, height: 17), on: shirt)

    // braço direito: de dia acompanha a lançadeira na beira do tecido; de noite puxa o fio e desfaz
    let shoulder = NSPoint(x: 47, y: 45 + b)
    let target = night
        ? NSPoint(x: 60 + CGFloat(sin(t * 9)) * 2, y: fell + 10 + CGFloat(cos(t * 9)) * 2)
        : NSPoint(x: 67 + CGFloat(max(0, 0.35 - sh)) * 6, y: fell + 1.5)
    let arm = reachArm(from: shoulder, to: target, upper: 12, lower: 15)
    for outline in [true, false] {
        let pen = Pen(outline: outline)
        pen.line(shoulder, arm.elbow, 7, sleeve)
        pen.line(arm.elbow, arm.hand, 5.5, skin)
        pen.oval(NSRect(x: arm.hand.x - 3.6, y: arm.hand.y - 3.6, width: 7.2, height: 7.2), skin)
    }
    if night {
        // fio solto saindo do tecido até a mão
        let loose = NSBezierPath()
        loose.move(to: NSPoint(x: 72, y: fell))
        loose.curve(to: arm.hand,
                    controlPoint1: NSPoint(x: 68, y: fell + 6 + CGFloat(sin(t * 6)) * 3),
                    controlPoint2: NSPoint(x: arm.hand.x + 6, y: arm.hand.y - 4))
        loose.lineWidth = 0.9; gold.setStroke(); loose.stroke()
    }
}

func drawCoin(at c: NSPoint, r: CGFloat) {
    hex(0xb8860b).setFill(); NSBezierPath(ovalIn: NSRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)).fill()
    hex(0xffd84a).setFill(); NSBezierPath(ovalIn: NSRect(x: c.x - r * 0.7, y: c.y - r * 0.7, width: 1.4 * r, height: 1.4 * r)).fill()
}

/// Símbolos dos rolos: 0 cereja, 1 sete, 2 sino, 3 barra.
private func drawSlotSymbol(_ s: Int, at c: NSPoint, alpha: CGFloat) {
    switch s {
    case 0:
        let stem = NSBezierPath()
        stem.move(to: NSPoint(x: c.x - 1.6, y: c.y + 0.5)); stem.line(to: NSPoint(x: c.x + 0.8, y: c.y - 3.4))
        stem.move(to: NSPoint(x: c.x + 1.8, y: c.y + 0.9)); stem.line(to: NSPoint(x: c.x + 0.8, y: c.y - 3.4))
        stem.lineWidth = 0.8; hex(0x3fae5a).withAlphaComponent(alpha).setStroke(); stem.stroke()
        hex(0xe03a4a).withAlphaComponent(alpha).setFill()
        NSBezierPath(ovalIn: NSRect(x: c.x - 3.6, y: c.y - 0.2, width: 3.8, height: 3.8)).fill()
        NSBezierPath(ovalIn: NSRect(x: c.x - 0.1, y: c.y + 0.4, width: 3.8, height: 3.8)).fill()
    case 1:
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11, weight: .black),
                                                    .foregroundColor: hex(0xd81e3a).withAlphaComponent(alpha)]
        let sz = ("7" as NSString).size(withAttributes: attrs)
        ("7" as NSString).draw(at: NSPoint(x: c.x - sz.width / 2, y: c.y - sz.height / 2), withAttributes: attrs)
    case 2:
        hex(0xe6a817).withAlphaComponent(alpha).setFill()
        NSBezierPath(ovalIn: NSRect(x: c.x - 2.6, y: c.y - 3.4, width: 5.2, height: 5.6)).fill()
        NSBezierPath(roundedRect: NSRect(x: c.x - 3.4, y: c.y, width: 6.8, height: 2.2), xRadius: 1, yRadius: 1).fill()
        NSBezierPath(ovalIn: NSRect(x: c.x - 0.9, y: c.y + 2, width: 1.8, height: 1.8)).fill()
    default:
        hex(0x2a2a33).withAlphaComponent(alpha).setFill()
        NSBezierPath(roundedRect: NSRect(x: c.x - 3.6, y: c.y - 1.9, width: 7.2, height: 3.8), xRadius: 0.8, yRadius: 0.8).fill()
        NSColor.white.withAlphaComponent(alpha).setFill()
        NSRect(x: c.x - 2.6, y: c.y - 0.3, width: 5.2, height: 0.6).fill()
    }
}

/// GIF: pixel art à esquerda e vetorial à direita. Em cima Acme (camisa branca, fundo claro),
/// embaixo Globex (camisa escura, fundo escuro). `kind`: "smith" (3 s), "gambler" (6 s) ou "weaver" (8 s).
func renderVectorComparison(to path: String, kind: String = "smith") {
    let scale: CGFloat = 2
    let colW: CGFloat = 130
    let rowH: CGFloat = 104
    let size = NSSize(width: colW * 2, height: rowH * 2)
    let fps = 24.0
    let frames = kind == "gambler" ? 144 : kind == "weaver" ? 192 : 72
    guard let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL,
                                                     UTType.gif.identifier as CFString, frames, nil) else { return }
    CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    let frameProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1 / fps]] as CFDictionary

    for i in 0..<frames {
        let t = Double(i) / fps
        guard let cg = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                                 bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
        cg.translateBy(x: 0, y: size.height * scale)
        cg.scaleBy(x: scale, y: -scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
        for (row, setup) in [("Acme", hex(0xe4e4e4)), ("Globex", hex(0x26262c))].enumerated() {
            let (project, bg) = setup
            let y = CGFloat(row) * rowH
            bg.setFill(); NSRect(x: 0, y: y, width: size.width, height: rowH).fill()
            let shirt = shirtColor(for: project)
            NSGraphicsContext.current?.shouldAntialias = false
            let origin = NSPoint(x: 14, y: y + 10)
            let pixelKind: Character = kind == "gambler" ? .gambler : kind == "weaver" ? .weaver : .blacksmith
            let bob = drawCharacter(pixelKind, origin: origin, frame: Int(t * 8), shirt: shirt)
            drawEmblem(project, in: shirtRect(origin: origin, bob: bob), on: shirt)
            let vo = NSPoint(x: colW + 14, y: y + 10)
            if kind == "gambler" { drawVectorGambler(at: vo, t: t, project: project) }
            else if kind == "weaver" { drawVectorWeaver(at: vo, t: t, project: project) }
            else { drawVectorSmith(at: vo, t: t, project: project) }
        }
        NSGraphicsContext.restoreGraphicsState()
        if let image = cg.makeImage() { CGImageDestinationAddImage(dest, image, frameProps) }
    }
    CGImageDestinationFinalize(dest)
}

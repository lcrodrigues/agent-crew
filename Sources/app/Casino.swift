// Casino Edition: seis jogadores de cassino, cada um com o seu jogo. Cada desenho é escrito uma vez
// só, com um pincel que pinta em pixel art (formas rasterizadas numa grade de 3 pontos, sem
// suavizar) ou em vetor (formas lisas). Mesma célula dos outros bonecos: 102 x 90 pontos, y para baixo.
import AppKit

/// Edição escolhida no menu ⚒: escritório (padrão) ou cassino.
var casinoEdition = UserDefaults.standard.string(forKey: "edition") == "casino"
/// Edição "Cytryn only": todo agente é o Cytryn de patinete e a janela vira uma rua.
var cytrynEdition = UserDefaults.standard.string(forKey: "edition") == "cytryn"

enum CasinoPlayer: Int, CaseIterable {
    case lady, grandpa, tycoon, heiress, texan, poker

    var label: String {
        switch self {
        case .lady: return "senhora no caça-níquel"
        case .grandpa: return "vovô no caça-níquel"
        case .tycoon: return "magnata na roleta"
        case .heiress: return "herdeira no blackjack"
        case .texan: return "texano nos dados"
        case .poker: return "jogador de pôquer"
        }
    }
}

// MARK: - Pincel de dois estilos

struct Brush {
    let pixel: Bool
    /// Passada do contorno (silhueta escura) ou das cores.
    let outline: Bool

    private func sn(_ v: CGFloat) -> CGFloat { (v / 3).rounded() * 3 }

    func box(_ r: NSRect, _ rad: CGFloat, _ c: NSColor) {
        if pixel {
            var q = NSRect(x: sn(r.minX), y: sn(r.minY), width: max(3, sn(r.width)), height: max(3, sn(r.height)))
            if outline { q = q.insetBy(dx: -1.5, dy: -1.5) }
            (outline ? lineDark : c).setFill()
            if rad >= 4, q.width > 6, q.height > 6 {   // cantos "arredondados" de pixel art
                NSRect(x: q.minX + 3, y: q.minY, width: q.width - 6, height: q.height).fill()
                NSRect(x: q.minX, y: q.minY + 3, width: q.width, height: q.height - 6).fill()
            } else {
                q.fill()
            }
        } else {
            let q = outline ? r.insetBy(dx: -outlineW, dy: -outlineW) : r
            let rad2 = outline ? rad + outlineW : rad
            (outline ? lineDark : c).setFill()
            NSBezierPath(roundedRect: q, xRadius: rad2, yRadius: rad2).fill()
        }
    }

    func oval(_ r: NSRect, _ c: NSColor) {
        if pixel {
            let q = outline ? r.insetBy(dx: -1.5, dy: -1.5) : r
            (outline ? lineDark : c).setFill()
            var y = sn(q.minY)
            while y < q.maxY {
                let dy = (y + 1.5 - q.midY) / (q.height / 2)
                if abs(dy) <= 1 {
                    let half = q.width / 2 * sqrt(1 - dy * dy)
                    let x0 = sn(q.midX - half), x1 = sn(q.midX + half)
                    if x1 > x0 { NSRect(x: x0, y: y, width: x1 - x0, height: 3).fill() }
                }
                y += 3
            }
        } else {
            Pen(outline: outline).oval(r, c)
        }
    }

    func line(_ a: NSPoint, _ b: NSPoint, _ w: CGFloat, _ c: NSColor) {
        if pixel {
            let tw = max(3, sn(w)) + (outline ? 3 : 0)
            let dist = hypot(b.x - a.x, b.y - a.y)
            let n = max(1, Int(dist / 1.5))
            (outline ? lineDark : c).setFill()
            for i in 0...n {
                let f = CGFloat(i) / CGFloat(n)
                let p = NSPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
                NSRect(x: sn(p.x - tw / 2), y: sn(p.y - tw / 2), width: tw, height: tw).fill()
            }
        } else {
            Pen(outline: outline).line(a, b, w, c)
        }
    }

    func poly(_ pts: [NSPoint], _ c: NSColor) {
        let path = NSBezierPath()
        for (i, p) in pts.enumerated() { if i == 0 { path.move(to: p) } else { path.line(to: p) } }
        path.close()
        if pixel {
            let bounds = path.bounds.insetBy(dx: -3, dy: -3)
            let stroked = path.cgPath.copy(strokingWithWidth: 3, lineCap: .round, lineJoin: .round, miterLimit: 1)
            (outline ? lineDark : c).setFill()
            var y = sn(bounds.minY)
            while y < bounds.maxY {
                var x = sn(bounds.minX)
                while x < bounds.maxX {
                    let center = NSPoint(x: x + 1.5, y: y + 1.5)
                    if path.contains(center) || (outline && stroked.contains(center)) {
                        NSRect(x: x, y: y, width: 3, height: 3).fill()
                    }
                    x += 3
                }
                y += 3
            }
        } else {
            Pen(outline: outline).path(path, c)
        }
    }

    /// Texto curto (placares, "21!", símbolos). Em pixel art, sem suavizar.
    func text(_ s: String, at center: NSPoint, size: CGFloat, color: NSColor, weight: NSFont.Weight = .black) {
        guard !outline, let ctx = NSGraphicsContext.current else { return }
        ctx.saveGraphicsState()
        ctx.shouldAntialias = !pixel
        let attrs: [NSAttributedString.Key: Any] = [
            .font: pixel ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color]
        let m = (s as NSString).size(withAttributes: attrs)
        (s as NSString).draw(at: NSPoint(x: center.x - m.width / 2, y: center.y - m.height / 2), withAttributes: attrs)
        ctx.restoreGraphicsState()
    }
}

private func P2(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }
private func R(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect { NSRect(x: x, y: y, width: w, height: h) }

/// Duas passadas (contorno e cores) de um mesmo desenho.
private func twoPass(_ pixel: Bool, _ draw: (Brush) -> Void) {
    draw(Brush(pixel: pixel, outline: true))
    draw(Brush(pixel: pixel, outline: false))
}

private let skinC = hex(0xeab99a), skinShadeC = hex(0xcf9a77), darkC = hex(0x2a2a33)
private let gold = hex(0xd9a520), goldLight = hex(0xffd84a), felt = hex(0x1f7a4a), feltDark = hex(0x16603a)
private let woodC = hex(0x6b4423)

// MARK: - Jogos

/// Desenha o jogo de cada jogador do lado direito da célula. `active` é falso para jogos parados
/// no salão, sem ninguém jogando.
func drawCasinoGame(_ who: CasinoPlayer, pixel: Bool, t: Double, active: Bool) {
    switch who {
    case .lady: slotMachine(pixel: pixel, t: t, active: active, body: hex(0xb3202a), crown: gold, lever: true)
    case .grandpa: slotMachine(pixel: pixel, t: t, active: active, body: hex(0x2f5fb0), crown: hex(0xc9d1d9), lever: false)
    case .tycoon: roulette(pixel: pixel, t: t, active: active)
    case .heiress: blackjack(pixel: pixel, t: t, active: active)
    case .texan: craps(pixel: pixel, t: t, active: active)
    case .poker: pokerTable(pixel: pixel, t: t, active: active)
    }
}

/// Rodada dos caça-níqueis: 2,4 s; a cada três, jackpot.
private func slotRound(_ t: Double) -> (p: Double, cycle: Int, jackpot: Bool) {
    let period = 2.4
    let cycle = Int(t / period)
    return (t.truncatingRemainder(dividingBy: period) / period, cycle, cycle % 3 == 2)
}

private func slotMachine(pixel: Bool, t: Double, active: Bool, body: NSColor, crown: NSColor, lever: Bool) {
    let r = slotRound(t)
    let p = active ? r.p : 0.95
    let win = active && r.jackpot && p > 0.72
    twoPass(pixel) { k in
        k.box(R(64, 82, 36, 4), 1, darkC)
        k.box(R(66, 26, 32, 57), 4, body)
        k.box(R(64, 13, 36, 16), 7, crown)
        if lever {
            let pull = active ? CGFloat(p > 0.12 && p < 0.3 ? min(1, (p - 0.12) / 0.08) : 0) : 0
            k.line(P2(64, 62), P2(62 - 2 * pull, 40 + 18 * pull), 3, hex(0xa3abb5))
            k.oval(R(57 - 2 * pull, 35 + 18 * pull, 9, 9), hex(0xe03a4a))
        }
    }
    let d = Brush(pixel: pixel, outline: false)
    // luzes do topo
    for i in 0..<5 {
        let on = win ? (Int(t * 10) + i) % 2 == 0 : (active && p > 0.3 && p < 0.72 && Int(t * 10) % 5 == i)
        d.oval(R(68.5 + CGFloat(i) * 5.6, 18.5, 4, 4), on ? hex(0xfff3b0) : hex(0x8a6a1b))
    }
    d.box(R(68, 33, 28, 19), 2, darkC)
    d.box(R(70, 35, 24, 15), 1, hex(0xfbfaf5))
    let stops = [0.5, 0.6, 0.7]
    let result: [Int] = r.jackpot ? [1, 1, 1] : [(r.cycle * 7 + 1) % 4, (r.cycle * 5 + 2) % 4, (r.cycle * 3 + 3) % 4 == (r.cycle * 7 + 1) % 4 ? 0 : (r.cycle * 3 + 3) % 4]
    for i in 0..<3 {
        let c = P2(74 + CGFloat(i) * 8, 42.5)
        if active && p > 0.3 && p < stops[i] {
            for k in 0..<2 { d.box(R(c.x - 2.5, 36 + CGFloat((Int(t * 30) + k * 7 + i * 3) % 12), 5, 2), 0, hex(0xb7b7b7)) }
        } else {
            slotSymbol(d, active ? result[i] : 1, c)
        }
    }
    d.box(R(71, 66, 22, 8), 2, darkC)
    if !lever {   // botão grande do caça-níquel do vovô
        let pressed = active && p > 0.14 && p < 0.26
        d.oval(R(77, pressed ? 56 : 55, 10, 7), pressed ? hex(0xb8202a) : hex(0xff4d5e))
    }
    if win {
        let k = (p - 0.72) / 0.28
        for i in 0..<6 {
            let x = 82 + CGFloat(-12 + i * 5) * CGFloat(k)
            let y = 68 - CGFloat(28 * k) + CGFloat(40 * k * k) + CGFloat(i % 2) * 3
            d.oval(R(x - 2.5, y - 2.5, 5, 5), goldLight)
        }
        d.text("JACKPOT", at: P2(82, 9), size: 6.5, color: hex(0xd6246e))
    }
}

private func slotSymbol(_ d: Brush, _ s: Int, _ c: NSPoint) {
    switch s {
    case 0:
        d.oval(R(c.x - 3.5, c.y - 0.5, 4, 4), hex(0xe03a4a)); d.oval(R(c.x, c.y, 4, 4), hex(0xe03a4a))
        d.line(P2(c.x - 1, c.y), P2(c.x + 1, c.y - 4), 1, hex(0x3fae5a))
    case 1: d.text("7", at: c, size: 10, color: hex(0xd81e3a))
    case 2: d.oval(R(c.x - 3, c.y - 3.5, 6, 6), hex(0xe6a817)); d.box(R(c.x - 3.5, c.y + 0.5, 7, 2.5), 0, hex(0xe6a817))
    default: d.box(R(c.x - 3.5, c.y - 2, 7, 4), 0, darkC)
    }
}

private func roulette(pixel: Bool, t: Double, active: Bool) {
    let spin = active ? t * 3 : 0
    twoPass(pixel) { k in
        k.box(R(62, 66, 5, 19), 1, woodC); k.box(R(93, 66, 5, 19), 1, woodC)
        k.box(R(57, 52, 44, 16), 4, hex(0x5c3a1d))
        k.box(R(59, 53, 40, 12), 3, felt)
        k.oval(R(62, 42, 28, 14), hex(0x5c3a1d))
    }
    let d = Brush(pixel: pixel, outline: false)
    d.oval(R(64, 43.5, 24, 11), hex(0x2a2a33))
    // casas vermelhas e pretas girando (vista inclinada)
    for i in 0..<8 {
        let a = spin + Double(i) * .pi / 4
        let x = 76 + CGFloat(cos(a)) * 9, y = 49 + CGFloat(sin(a)) * 4
        d.box(R(x - 1.5, y - 1.5, 3, 3), 0, i % 2 == 0 ? hex(0xd81e3a) : hex(0x111111))
    }
    d.oval(R(73, 46.5, 6, 5), gold)
    let ba = -spin * 1.6
    d.oval(R(76 + CGFloat(cos(ba)) * 11 - 1.5, 49 + CGFloat(sin(ba)) * 5 - 1.5, 3, 3), .white)
    // fichas na mesa
    for (i, c) in [hex(0xd81e3a), hex(0x2f6fd0), hex(0x111111)].enumerated() {
        for h in 0..<(2 + i) { d.oval(R(80 + CGFloat(i) * 6, 60 - CGFloat(h) * 1.5, 5, 3), c) }
    }
    d.box(R(61, 57, 14, 1), 0, NSColor.white.withAlphaComponent(0.6))
}

private func blackjack(pixel: Bool, t: Double, active: Bool) {
    twoPass(pixel) { k in
        k.box(R(64, 66, 5, 19), 1, woodC); k.box(R(91, 66, 5, 19), 1, woodC)
        k.box(R(57, 54, 44, 14), 6, hex(0x5c3a1d))
        k.box(R(59, 55, 40, 10), 4, felt)
    }
    let d = Brush(pixel: pixel, outline: false)
    // cartas da banca
    card(d, R(84, 56, 7, 9), face: "K")
    card(d, R(92, 56, 7, 9), face: nil)
    // a carta dela vira: o verso estreita, a face alarga
    let period = 2.2
    let p = active ? t.truncatingRemainder(dividingBy: period) / period : 0.9
    card(d, R(62, 57, 7, 9), face: "A")
    let flip = CGFloat(abs(cos(min(p / 0.5, 1) * .pi)))
    let faceUp = p > 0.25
    let w = max(1.5, 7 * flip)
    card(d, R(73 + (7 - w) / 2, 56, w, 9), face: faceUp ? (Int(t / period) % 2 == 0 ? "K" : "Q") : nil)
    for (i, c) in [hex(0x2f6fd0), hex(0xd81e3a)].enumerated() { d.oval(R(64 + CGFloat(i) * 6, 66 - 4, 5, 3), c) }
    if active && p > 0.6 && Int(t / period) % 2 == 0 { d.text("21!", at: P2(78, 44), size: 9, color: hex(0xd6246e)) }
}

private func card(_ d: Brush, _ r: NSRect, face: String?) {
    d.box(r.insetBy(dx: -0.75, dy: -0.75), 1, darkC)
    if let face {
        d.box(r, 1, hex(0xfbfaf5))
        if r.width > 4 { d.text(face, at: P2(r.midX, r.midY), size: 6, color: face == "A" ? darkC : hex(0xd81e3a)) }
    } else {
        d.box(r, 1, hex(0xc0392b))
        if r.width > 3 { d.box(r.insetBy(dx: 1.5, dy: 1.5), 0, hex(0xe25a4a)) }
    }
}

private func craps(pixel: Bool, t: Double, active: Bool) {
    twoPass(pixel) { k in
        k.box(R(61, 68, 5, 17), 1, woodC); k.box(R(94, 68, 5, 17), 1, woodC)
        k.box(R(56, 50, 45, 20), 4, hex(0x5c3a1d))
        k.box(R(59, 53, 39, 13), 2, felt)
    }
    let d = Brush(pixel: pixel, outline: false)
    d.box(R(61, 58, 35, 1), 0, NSColor.white.withAlphaComponent(0.5))
    d.text("PASS", at: P2(70, 62), size: 4.5, color: NSColor.white.withAlphaComponent(0.8))
    let period = 2.0
    let p = active ? t.truncatingRemainder(dividingBy: period) / period : 1
    let roll = Int(t / period)
    // os dados voam da mão, quicam e param
    for i in 0..<2 {
        let u = CGFloat(min(1, max(0, (p - 0.1) / 0.5)))
        let x = 58 + (82 + CGFloat(i) * 8 - 58) * u
        let bounce = abs(sin(u * .pi * 2)) * (1 - u) * 10
        let y = 44 + (56 - 44) * u - CGFloat(sin(u * .pi)) * 14 - bounce
        let faces = [(roll * 3 + i * 2) % 6 + 1, (roll * 5 + 4) % 6 + 1]
        die(d, at: P2(x, y), value: u < 1 ? (Int(t * 12) + i) % 6 + 1 : faces[i])
    }
    if active && p > 0.7 && roll % 3 == 1 { d.text("7!", at: P2(88, 44), size: 9, color: hex(0xd6246e)) }
}

private func die(_ d: Brush, at c: NSPoint, value: Int) {
    d.box(R(c.x - 3.5, c.y - 3.5, 7, 7), 1.5, darkC)
    d.box(R(c.x - 3, c.y - 3, 6, 6), 1.5, .white)
    let pips: [[(CGFloat, CGFloat)]] = [[(0, 0)], [(-1.5, -1.5), (1.5, 1.5)], [(-1.5, -1.5), (0, 0), (1.5, 1.5)],
                                         [(-1.5, -1.5), (1.5, -1.5), (-1.5, 1.5), (1.5, 1.5)],
                                         [(-1.5, -1.5), (1.5, -1.5), (0, 0), (-1.5, 1.5), (1.5, 1.5)],
                                         [(-1.5, -1.8), (1.5, -1.8), (-1.5, 0), (1.5, 0), (-1.5, 1.8), (1.5, 1.8)]]
    for (x, y) in pips[max(0, min(5, value - 1))] { d.box(R(c.x + x - 0.6, c.y + y - 0.6, 1.2, 1.2), 0, darkC) }
}

private func pokerTable(pixel: Bool, t: Double, active: Bool) {
    twoPass(pixel) { k in
        k.box(R(63, 66, 5, 19), 1, woodC); k.box(R(92, 66, 5, 19), 1, woodC)
        k.box(R(57, 54, 44, 14), 7, hex(0x5c3a1d))
        k.box(R(59, 55, 40, 10), 5, felt)
    }
    let d = Brush(pixel: pixel, outline: false)
    // cartas da mesa e as dele, que ele espia levantando a ponta
    for i in 0..<3 { card(d, R(77 + CGFloat(i) * 7, 56, 6, 8), face: ["J", "A", "Q"][i]) }
    let peek = active ? CGFloat(max(0, sin(t * 1.4))) * 3 : 0
    card(d, R(63, 57 - peek, 6, 8), face: peek > 2 ? "A" : nil)
    card(d, R(68, 57, 6, 8), face: nil)
    // pilhas de fichas
    let colors = [hex(0xd81e3a), hex(0x2f6fd0), hex(0x111111), hex(0x3fae5a)]
    for (i, c) in colors.enumerated() {
        let n = 2 + (i * 3) % 4
        for h in 0..<n { d.oval(R(62 + CGFloat(i) * 6, 66 - 3 - CGFloat(h) * 1.5, 5, 3), c) }
    }
}

// MARK: - Corpo comum

private func outfitSleeve(_ c: NSColor) -> NSColor { c.blended(withFraction: 0.14, of: .black) ?? c }

private func casinoBody(_ k: Brush, b: CGFloat, outfit: NSColor, skirt: Bool = false, pants: NSColor = hex(0x34405e),
                        leftArm: Bool = true, sleeve: NSColor? = nil, hair: (() -> Void)? = nil) {
    if skirt {
        k.poly([P2(24, 62 + b), P2(49, 62 + b), P2(53, 81), P2(20, 81)], outfit.blended(withFraction: 0.2, of: .black) ?? outfit)
        k.box(R(25, 80, 9, 5), 2, hex(0x8a1d3a)); k.box(R(39, 80, 9, 5), 2, hex(0x8a1d3a))
    } else {
        k.box(R(27, 64, 8, 19), 4, pants); k.box(R(38, 64, 8, 19), 4, pants)
        k.box(R(24, 79, 12, 6), 3, hex(0x23262e)); k.box(R(37, 79, 12, 6), 3, hex(0x23262e))
    }
    let sl = sleeve ?? outfitSleeve(outfit)
    if leftArm {
        k.line(P2(25, 46 + b), P2(21, 56 + b), 8, sl)
        k.line(P2(21, 55 + b), P2(20, 63 + b), 6, skinC)
        k.oval(R(16.5, 61 + b, 7.5, 7.5), skinC)
    }
    hair?()
    k.box(R(23, 38 + b, 27, 30), 9, outfit)
    k.box(R(31, 31 + b, 10, 8), 3, skinShadeC)
    k.oval(R(22, 8 + b, 28, 27), skinC)
}

private func sternEyes(_ d: Brush, b: CGFloat, brow: NSColor, y: CGFloat = 18.5) {
    d.box(R(28.5, y + b, 4.5, 1.8), 0, lineDark); d.box(R(39.5, y + b, 4.5, 1.8), 0, lineDark)
    d.line(P2(27.5, y - 4.5 + b), P2(34, y - 2 + b), 2.2, brow)
    d.line(P2(45, y - 4.5 + b), P2(38.5, y - 2 + b), 2.2, brow)
}

private func nose(_ d: Brush, b: CGFloat) { d.oval(R(34, 20.5 + b, 5.5, 4.5), skinShadeC) }

private func arm(_ k: Brush, from s: NSPoint, to target: NSPoint, sleeve: NSColor, hand: NSColor = skinC) {
    let a = reachArm(from: s, to: target, upper: 13, lower: 15)
    k.line(s, a.elbow, 8, sleeve)
    k.line(a.elbow, a.hand, 6, hand)
    k.oval(R(a.hand.x - 4, a.hand.y - 4, 8, 8), hand)
}

private func floorShadow(_ pixel: Bool) {
    let d = Brush(pixel: pixel, outline: false)
    d.oval(R(16, 83, 86, 6), NSColor.black.withAlphaComponent(0.16))
}

// MARK: - Jogadores

/// Desenha o jogador e o jogo dele. Esperando resposta, o jogo para e aparece o balão "?".
func drawCasinoPlayer(_ who: CasinoPlayer, at o: NSPoint, pixel: Bool, t tIn: Double, project: String, waiting: Bool) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState()
    let move = NSAffineTransform(); move.translateX(by: o.x, yBy: o.y); move.concat()
    ctx.shouldAntialias = !pixel
    // pixel art anda a 8 quadros por segundo
    let t = waiting ? 0.95 : (pixel ? (tIn * 8).rounded(.down) / 8 : tIn)
    let outfit = shirtColor(for: project), sleeve = outfitSleeve(outfit)
    let b = pixel ? CGFloat(Int(t * 2) % 2) * 1.5 : CGFloat(sin(t * 2 * .pi / 2.4)) * 0.7
    floorShadow(pixel)
    drawCasinoGame(who, pixel: pixel, t: t, active: !waiting)
    let d = Brush(pixel: pixel, outline: false)

    switch who {
    case .lady:
        let lp = slotRound(t).p
        let pull: CGFloat = lp > 0.12 && lp < 0.3 ? CGFloat(min(1, (lp - 0.12) / 0.08)) : 0
        twoPass(pixel) { k in
            casinoBody(k, b: b, outfit: outfit, skirt: true, hair: {
                k.oval(R(15, -8 + b, 42, 30), hex(0x8e5bb5))      // laquê bufante
                k.oval(R(13, 10 + b, 12, 16), hex(0x8e5bb5)); k.oval(R(47, 10 + b, 12, 16), hex(0x8e5bb5))
            })
            k.oval(R(20, -4 + b, 32, 16), hex(0x8e5bb5))
            arm(k, from: P2(48, 46 + b), to: P2(59 - 2 * pull, 40 + 18 * pull), sleeve: sleeve)
        }
        sternEyes(d, b: b, brow: hex(0x5b3a7a))
        d.line(P2(26.5, 17 + b), P2(29, 15.5 + b), 1, lineDark); d.line(P2(46, 17 + b), P2(43.5, 15.5 + b), 1, lineDark)  // cílios
        nose(d, b: b)
        d.box(R(32, 28.5 + b, 8, 2.2), 1, hex(0xc0203a))                   // batom
        for i in 0..<7 { d.oval(R(26 + CGFloat(i) * 3, 35 + b + abs(CGFloat(i) - 3) * -0.6 + 2, 3, 3), hex(0xfbf6ea)) }   // pérolas
        d.oval(R(20, 24 + b, 3.5, 3.5), hex(0xfbf6ea)); d.oval(R(49, 24 + b, 3.5, 3.5), hex(0xfbf6ea))
        drawEmblem(project, in: R(28, 44 + b, 17, 17), on: outfit)

    case .grandpa:
        let p = slotRound(t).p
        let press = p > 0.12 && p < 0.28
        twoPass(pixel) { k in
            casinoBody(k, b: b, outfit: outfit)
            k.box(R(20, 6 + b, 32, 9), 4, hex(0x6f6a62))                     // boina
            k.box(R(36, 11 + b, 20, 4), 2, hex(0x5a554e))
            k.oval(R(17, 18 + b, 6, 9), hex(0xe9e9e4)); k.oval(R(49, 18 + b, 6, 9), hex(0xe9e9e4))
            arm(k, from: P2(48, 46 + b), to: press ? P2(80, 58) : P2(70, 62 + b), sleeve: sleeve)
            // balde de moedas na mão esquerda
            k.poly([P2(10, 58 + b), P2(27, 58 + b), P2(25, 74 + b), P2(12, 74 + b)], hex(0xb7bec7))
        }
        for i in 0..<4 { d.oval(R(11.5 + CGFloat(i) * 3.6, 56 + b - CGFloat(i % 2) * 1.5, 4, 3), goldLight) }
        sternEyes(d, b: b, brow: hex(0xe9e9e4))
        for cx in [30.75, 41.75] {                                            // óculos redondos
            d.oval(R(CGFloat(cx) - 4, 16 + b, 8, 7), hex(0xbfe3ff).withAlphaComponent(0.35))
        }
        d.line(P2(34.5, 19.5 + b), P2(37.5, 19.5 + b), 1, hex(0x6f6a62))
        nose(d, b: b)
        d.box(R(29, 26 + b, 14, 3.5), 1.5, hex(0xe9e9e4))                   // bigode branco
        drawEmblem(project, in: R(28, 44 + b, 17, 17), on: outfit)
        for i in 0..<3 { d.oval(R(46, 42 + b + CGFloat(i) * 7, 2.5, 2.5), hex(0x3a3a44)) }   // botões do casaco

    case .tycoon:
        let period = 2.6
        let p = t.truncatingRemainder(dividingBy: period) / period
        let toss = !waiting && p > 0.5 && p < 0.75
        twoPass(pixel) { k in
            casinoBody(k, b: b, outfit: outfit, pants: hex(0x1b1b22))
            k.box(R(17, 4 + b, 38, 5), 2, hex(0x1b1b22))                     // aba da cartola
            k.box(R(24, -17 + b, 24, 23), 2, hex(0x1b1b22))
            arm(k, from: P2(48, 46 + b), to: toss ? P2(64, 44 + b) : P2(60, 52 + b), sleeve: sleeve)
            k.line(P2(41, 29 + b), P2(52, 27 + b), 3, hex(0x7a4f2a))           // charuto
        }
        d.box(R(24, -1 + b, 24, 4), 0, hex(0xc0392b))
        sternEyes(d, b: b, brow: hex(0x2a170b))
        let mono = NSBezierPath(ovalIn: R(38, 15 + b, 8, 8)); mono.lineWidth = 1.4
        if !pixel { gold.setStroke(); mono.stroke() } else {
            // aro do monóculo em pixel art: quatro tracinhos em volta do olho
            d.box(R(39, 15 + b, 6, 1.5), 0, gold); d.box(R(39, 22 + b, 6, 1.5), 0, gold)
            d.box(R(37.5, 16.5 + b, 1.5, 6), 0, gold); d.box(R(45, 16.5 + b, 1.5, 6), 0, gold)
        }
        d.line(P2(46, 20 + b), P2(49, 34 + b), 0.8, gold)
        nose(d, b: b)
        d.box(R(28, 25.5 + b, 15, 4), 2, hex(0x2a170b))                     // bigode
        d.oval(R(51, 25.5 + b, 3, 3), hex(0xff8a1f))                         // brasa
        for i in 0..<3 {                                                      // fumaça
            let ph = (t * 0.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let r = 2 + CGFloat(ph) * 4
            d.oval(R(53 + CGFloat(sin(t + Double(i))) * 3 - r, 22 - CGFloat(ph) * 22 - r, 2 * r, 2 * r),
                   NSColor.white.withAlphaComponent(0.5 * (1 - CGFloat(ph))))
        }
        // smoking: lapelas pretas e gravata-borboleta
        d.poly([P2(25, 40 + b), P2(31, 40 + b), P2(28, 58 + b)], hex(0x1b1b22))
        d.poly([P2(48, 40 + b), P2(42, 40 + b), P2(45, 58 + b)], hex(0x1b1b22))
        drawEmblem(project, in: R(28, 44 + b, 17, 17), on: outfit)
        d.poly([P2(30, 36 + b), P2(36, 39 + b), P2(30, 42 + b)], hex(0x1b1b22))
        d.poly([P2(42, 36 + b), P2(36, 39 + b), P2(42, 42 + b)], hex(0x1b1b22))
        if toss {
            let u = CGFloat((p - 0.5) / 0.25)
            d.oval(R(64 + 14 * u - 2.5, 44 + b - sin(u * .pi) * 10 + 12 * u - 1.5, 5, 3), hex(0xd81e3a))
        }

    case .heiress:
        twoPass(pixel) { k in
            casinoBody(k, b: b, outfit: outfit, skirt: true, hair: {
                k.box(R(19, 10 + b, 34, 40), 12, hex(0xf2d16b))              // cabelo loiro comprido
            })
            k.box(R(21, 6 + b, 30, 10), 6, hex(0xf2d16b))
            arm(k, from: P2(48, 46 + b), to: P2(70, 56), sleeve: sleeve)
            // estola de pele nos ombros
            for i in 0..<6 { k.oval(R(19 + CGFloat(i) * 6, 36 + b + CGFloat(i % 2) * 2, 9, 8), hex(0xf4f1ea)) }
        }
        d.box(R(26, 16 + b, 9, 6), 3, hex(0x1b1b22)); d.box(R(37, 16 + b, 9, 6), 3, hex(0x1b1b22))   // óculos escuros
        d.box(R(35, 17.5 + b, 2, 1.5), 0, hex(0x1b1b22))
        d.box(R(27.5, 17 + b, 3, 1.5), 0, NSColor.white.withAlphaComponent(0.6))
        nose(d, b: b)
        d.box(R(32.5, 28.5 + b, 7, 2.2), 1, hex(0xc0203a))
        d.oval(R(20, 24 + b, 3.5, 5), gold); d.oval(R(48.5, 24 + b, 3.5, 5), gold)
        drawEmblem(project, in: R(28, 46 + b, 17, 15), on: outfit)

    case .texan:
        let period = 2.0
        let p = t.truncatingRemainder(dividingBy: period) / period
        let throwing = !waiting && p < 0.15
        let cheer = !waiting && p > 0.7 && Int(t / period) % 3 == 1
        twoPass(pixel) { k in
            casinoBody(k, b: b, outfit: outfit, pants: hex(0x3b5b8a))
            k.oval(R(9, 3 + b, 54, 10), hex(0xc69c6d))                       // aba larga
            k.box(R(22, -11 + b, 28, 17), 7, hex(0xc69c6d))
            arm(k, from: P2(48, 46 + b), to: cheer ? P2(54, 22 + b) : (throwing ? P2(60, 44 + b) : P2(58, 54 + b)), sleeve: sleeve)
        }
        d.box(R(22, 1 + b, 28, 3), 0, hex(0x6b4423))                          // fita do chapéu
        d.box(R(33, -9 + b, 6, 3), 0, hex(0xb08656))                          // vinco
        sternEyes(d, b: b, brow: hex(0x8a8a86))
        nose(d, b: b)
        d.poly([P2(27, 29 + b), P2(36, 25 + b), P2(45, 29 + b), P2(43, 31 + b), P2(36, 28 + b), P2(29, 31 + b)], hex(0x8a8a86))   // bigodão
        drawEmblem(project, in: R(28, 46 + b, 17, 15), on: outfit)
        d.line(P2(34, 38 + b), P2(35, 47 + b), 1, hex(0x3a2418)); d.line(P2(38, 38 + b), P2(37, 47 + b), 1, hex(0x3a2418))
        d.oval(R(33, 38 + b, 6, 5), hex(0x2fb8a8))                            // gravata de cordão

    case .poker:
        let chip = CGFloat(abs(sin(t * 5))) * 3
        twoPass(pixel) { k in
            casinoBody(k, b: b, outfit: outfit, sleeve: hex(0xf4f1ea))
            arm(k, from: P2(48, 46 + b), to: P2(64, 60 - chip), sleeve: hex(0xf4f1ea))
        }
        // viseira verde translúcida
        d.poly([P2(18, 11 + b), P2(54, 11 + b), P2(50, 18 + b), P2(22, 18 + b)], hex(0x2fae5a).withAlphaComponent(0.75))
        d.box(R(22, 8 + b, 28, 3), 0, hex(0x1f7a3a))
        d.box(R(26, 18 + b, 9, 4.5), 1, hex(0x1b1b22)); d.box(R(37, 18 + b, 9, 4.5), 1, hex(0x1b1b22))   // óculos escuros
        d.box(R(35, 19 + b, 2, 1.5), 0, hex(0x1b1b22))
        nose(d, b: b)
        d.box(R(32, 29 + b, 8, 1.5), 0, hex(0x5a2420))
        for i in 0..<7 { d.box(R(27 + CGFloat(i) * 3, 31.5 + b + CGFloat(i % 2), 1, 1), 0, hex(0x2a170b).withAlphaComponent(0.5)) }
        d.box(R(23, 50 + b, 3, 5), 0, hex(0xc0392b))                          // liga da manga
        drawEmblem(project, in: R(28, 44 + b, 17, 17), on: outfit)
        d.oval(R(61, 57 - chip, 5, 3), hex(0xd81e3a))                         // ficha na mão
    }

    if waiting {
        let top: CGFloat = who == .tycoon ? -40 : (who == .lady ? -32 : (who == .texan ? -34 : -26))
        waitBalloon(pixel: pixel, at: P2(36, top), t: tIn)
    }
    ctx.restoreGraphicsState()
}

/// Balão "?" acima da cabeça, no estilo de cada versão.
func waitBalloon(pixel: Bool, at c: NSPoint, t: Double) {
    let bob = pixel ? CGFloat(Int(t * 4) % 2) * 3 : CGFloat(sin(t * 4)) * 1.5
    let r = R(c.x - 10, c.y + bob, 20, 17)
    twoPass(pixel) { k in
        k.box(r, 5, hex(0xfff7d6))
        k.poly([P2(r.midX - 3, r.maxY - 1), P2(r.midX + 1, r.maxY + 5), P2(r.midX + 3, r.maxY - 1)], hex(0xfff7d6))
    }
    Brush(pixel: pixel, outline: false).text("?", at: P2(r.midX, r.midY), size: 13, color: hex(0xd6246e))
}

/// Modo de teste: os seis jogadores em pixel art e em vetor, o segundo de cada fileira esperando.
func renderCasinoCast(to path: String, t: Double) {
    let cell = NSSize(width: 112, height: 150)
    let size = NSSize(width: cell.width * 6, height: cell.height * 2)
    let image = NSImage(size: size, flipped: true) { _ in
        hex(0x3a1626).setFill(); NSRect(origin: .zero, size: size).fill()
        for (row, pixel) in [true, false].enumerated() {
            for (i, who) in CasinoPlayer.allCases.enumerated() {
                let project = ["Acme", "Globex", "Initech", "Umbrella", "Hooli", "agent-crew"][i]
                drawCasinoPlayer(who, at: NSPoint(x: CGFloat(i) * cell.width + 4, y: CGFloat(row) * cell.height + 54), pixel: pixel,
                                 t: t + Double(i) * 0.4, project: project, waiting: i == 1)
            }
        }
        return true
    }
    if let tiff = image.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
        try? out.write(to: URL(fileURLWithPath: path))
    }
}

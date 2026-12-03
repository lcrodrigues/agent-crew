// Salão do Casino Edition: parede bordô com pilastras douradas, letreiro em neon, lustres,
// carpete estampado, bar, caixa, caça-níqueis de enfeite e cordões de veludo. Nos lugares sem
// jogador ficam os jogos parados. Desenhado com o mesmo pincel de dois estilos dos jogadores.
import AppKit

private func hR(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect { NSRect(x: x, y: y, width: w, height: h) }
private func hP(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }
private func both(_ pixel: Bool, _ draw: (Brush) -> Void) {
    draw(Brush(pixel: pixel, outline: true))
    draw(Brush(pixel: pixel, outline: false))
}

private let burgundy = hex(0x5a1a2a), goldC = hex(0xc9a227), goldDark = hex(0x8a6a1b), darkWood = hex(0x3a1f14)

/// Luzes que piscam ao vivo (caça-níqueis de enfeite), guardadas quando o cenário é desenhado.
private var decorLights: [NSRect] = []

extension StageView {

    var neonRect: NSRect {
        let w: CGFloat = 168
        return NSRect(x: (bounds.midX - w / 2).rounded(), y: 22, width: w, height: 60)
    }

    private var chandeliers: [CGFloat] {
        windowSpots.map(\.midX).filter { abs($0 - bounds.midX) > 110 }
    }

    /// Jogo parado de cada lugar, sorteado mas sempre o mesmo.
    func idleGame(_ i: Int) -> CasinoPlayer {
        CasinoPlayer.allCases[Int(rnd(i, 97) % UInt32(CasinoPlayer.allCases.count))]
    }

    func casinoStatic(_ size: NSSize) {
        guard let ctx = NSGraphicsContext.current else { return }
        let pixel = !vectorStyle
        ctx.shouldAntialias = !pixel
        let w = size.width, h = size.height
        let wainscot = wallH - 39
        let d = Brush(pixel: pixel, outline: false)
        decorLights = []

        // parede bordô com listras de damasco e pilastras douradas
        d.box(hR(0, 0, w, wallH), 0, burgundy)
        var x: CGFloat = 6
        while x < w { d.box(hR(x, 0, 9, wainscot), 0, hex(0x651f31)); x += 24 }
        x = 60
        while x < w {
            d.box(hR(x, 0, 9, wainscot), 0, goldDark); d.box(hR(x + 3, 0, 3, wainscot), 0, goldC)
            x += 150
        }
        d.box(hR(0, wainscot, w, wallH - wainscot), 0, darkWood)
        x = 9
        while x < w { d.box(hR(x, wainscot + 8, 42, 22), 3, hex(0x4a2a1c)); x += 54 }
        d.box(hR(0, wainscot - 5, w, 6), 0, goldC)
        d.box(hR(0, wallH - 5, w, 5), 0, hex(0x1f0f0a))

        // moldura do letreiro (o neon acende ao vivo)
        let n = neonRect
        both(pixel) { k in k.box(n, 8, hex(0x15101c)) }
        d.box(n.insetBy(dx: 5, dy: 5), 5, hex(0x1d1626))

        // lustres
        for cx in chandeliers {
            d.line(hP(cx, 0), hP(cx, 16), 1.5, goldDark)
            both(pixel) { k in
                k.box(hR(cx - 21, 16, 42, 7), 3, goldC)
                k.line(hP(cx - 18, 20), hP(cx - 24, 12), 2.4, goldC)
                k.line(hP(cx + 18, 20), hP(cx + 24, 12), 2.4, goldC)
                k.line(hP(cx, 20), hP(cx, 9), 2.4, goldC)
            }
            for (i, dx) in [-24.0, 0.0, 24.0].enumerated() {
                d.oval(hR(cx + CGFloat(dx) - 2.5, 4 + CGFloat(i == 1 ? -3 : 0), 5, 7), hex(0xfff3b0))
            }
            for i in 0..<7 {
                let px = cx - 18 + CGFloat(i) * 6
                d.line(hP(px, 23), hP(px, 27 + CGFloat(i % 2) * 4), 1, hex(0xd8eef8).withAlphaComponent(0.8))
                d.oval(hR(px - 1.5, 26 + CGFloat(i % 2) * 4, 3, 4), hex(0xe8f6fc))
            }
        }

        // carpete estampado
        d.box(hR(0, wallH, w, h - wallH), 0, hex(0x4a1438))
        var row = 0
        var y = wallH + 18
        while y < h + 18 {
            var cx: CGFloat = row % 2 == 0 ? 18 : 36
            while cx < w + 18 {
                d.poly([hP(cx, y - 7), hP(cx + 7, y), hP(cx, y + 7), hP(cx - 7, y)], hex(0x6a1f50))
                d.box(hR(cx - 1.5, y - 1.5, 3, 3), 0, goldC.withAlphaComponent(0.8))
                d.box(hR(cx + 16.5, y - 1, 2, 2), 0, hex(0x2fb8a8).withAlphaComponent(0.6))
                cx += 36
            }
            y += 18; row += 1
        }
        if !pixel {
            NSGradient(starting: NSColor.black.withAlphaComponent(0.25), ending: NSColor.black.withAlphaComponent(0))?
                .draw(in: hR(0, wallH, w, 14), angle: 90)
        }

        // decoração: encostada na parede e solta pelo chão
        let wallItems: [Decor] = [
            (114, 66, { self.casinoBar($0, pixel) }),
            (54, 69, { self.cashier($0, pixel) }),
            (66, 66, { self.decorSlots($0, pixel) }),
            (27, 54, { self.palm($0, pixel) }),
            (27, 54, { self.palm($0, pixel) }),
        ]
        let floorItems: [Decor] = [
            (48, 33, { self.velvetRope($0, pixel) }),
            (24, 36, { self.cocktailTable($0, pixel) }),
            (24, 36, { self.cocktailTable($0, pixel) }),
            (30, 27, { self.chipCart($0, pixel) }),
        ]
        drawFurniture(width: w, height: h, wallItems: wallItems, floorItems: floorItems)

        // jogos parados onde não há ninguém jogando
        for i in 0..<deskCount where !occupiedDesks.contains(i) {
            let f = foot(desk: i)
            let s = buddyScale
            ctx.saveGraphicsState()
            let t = NSAffineTransform()
            t.translateX(by: f.x - cellW * s / 2, yBy: f.y - cellH * s)
            t.scale(by: s)
            t.concat()
            Brush(pixel: pixel, outline: false).oval(hR(54, 82, 48, 6), NSColor.black.withAlphaComponent(0.18))
            drawCasinoGame(idleGame(i), pixel: pixel, t: 0, active: false)
            ctx.restoreGraphicsState()
        }
    }

    /// Neon piscando, brilho dos lustres e luzes dos caça-níqueis de enfeite.
    func casinoLive(t: Double) {
        guard let ctx = NSGraphicsContext.current else { return }
        let pixel = !vectorStyle
        ctx.shouldAntialias = !pixel
        let d = Brush(pixel: pixel, outline: false)
        let n = neonRect
        // "SINGULAR" em azul e "CASINO" em rosa, letra por letra acendendo de tempos em tempos
        let cycle = (t * 6).truncatingRemainder(dividingBy: 40)
        let letters = Array("CASINO")
        let lit = cycle < 12 ? Int(cycle / 2) : 6
        let flick = Int(t * 7) % 23 == 0
        let blue = hex(0x4be3ff), pink = hex(0xff3fa4)
        if !pixel {
            let glow = NSShadow(); glow.shadowBlurRadius = 6; glow.shadowColor = blue; glow.shadowOffset = .zero
            ctx.saveGraphicsState(); glow.set()
            d.text("SINGULAR", at: hP(n.midX, n.minY + 15), size: 11, color: blue.withAlphaComponent(flick ? 0.35 : 1), weight: .heavy)
            ctx.restoreGraphicsState()
        } else {
            d.text("SINGULAR", at: hP(n.midX, n.minY + 15), size: 10, color: blue.withAlphaComponent(flick ? 0.35 : 1), weight: .heavy)
        }
        for (i, ch) in letters.enumerated() {
            let on = i < lit
            let x = n.midX + (CGFloat(i) - 2.5) * 22
            let color = on ? pink : hex(0x5a2040)
            if on && !pixel {
                let glow = NSShadow(); glow.shadowBlurRadius = 8; glow.shadowColor = pink; glow.shadowOffset = .zero
                ctx.saveGraphicsState(); glow.set()
                d.text(String(ch), at: hP(x, n.minY + 39), size: 22, color: color)
                ctx.restoreGraphicsState()
            } else {
                d.text(String(ch), at: hP(x, n.minY + 39), size: 20, color: color)
            }
        }
        // brilho dos cristais dos lustres
        for (k, cx) in chandeliers.enumerated() {
            for i in 0..<3 {
                let ph = (t * 1.3 + Double(i) * 0.37 + Double(k) * 0.21).truncatingRemainder(dividingBy: 1)
                guard ph < 0.35 else { continue }
                let x = cx - 18 + CGFloat((i * 5 + k * 3) % 7) * 6
                let s = CGFloat(1 - ph / 0.35) * 3
                d.box(hR(x - s / 2, 28 - s * 1.5, s, s * 3), 0, .white)
                d.box(hR(x - s * 1.5, 28 - s / 2, s * 3, s), 0, .white)
            }
        }
        // luzes dos caça-níqueis de enfeite correndo
        for (i, r) in decorLights.enumerated() {
            let on = (Int(t * 8) + i) % 4 == 0
            d.oval(r, on ? hex(0xfff3b0) : hex(0x8a6a1b))
        }
    }

    // MARK: - Decoração

    private func casinoBar(_ r: NSRect, _ pixel: Bool) {
        let base = r.maxY
        // prateleira com garrafas na parede, atrás do balcão
        let d = Brush(pixel: pixel, outline: false)
        d.box(hR(r.minX + 6, base - 66, r.width - 12, 4), 1, goldC)
        let colors: [UInt32] = [0x3fae5a, 0x8a3a2a, 0xd9a520, 0x2f6fd0, 0xe9e6dc, 0x7a2e6e, 0x3fae5a]
        for (i, c) in colors.enumerated() {
            let bx = r.minX + 12 + CGFloat(i) * 14
            both(pixel) { k in
                k.box(hR(bx, base - 84 + CGFloat(i % 3) * 2, 6, 18 - CGFloat(i % 3) * 2), 2, hex(c))
                k.box(hR(bx + 2, base - 89 + CGFloat(i % 3) * 2, 2, 6), 0, hex(c))
            }
        }
        both(pixel) { k in
            k.box(hR(r.minX, base - 33, r.width, 33), 3, darkWood)
            k.box(hR(r.minX - 3, base - 37, r.width + 6, 6), 2, goldC)
        }
        d.box(hR(r.minX + 6, base - 27, r.width - 12, 3), 0, hex(0x5a2a1c))
        // taça de martíni e coqueteleira no balcão
        d.poly([hP(r.minX + 24, base - 49), hP(r.minX + 36, base - 49), hP(r.minX + 30, base - 42)], hex(0xbfe3ff).withAlphaComponent(0.8))
        d.line(hP(r.minX + 30, base - 42), hP(r.minX + 30, base - 37), 1.2, hex(0xbfe3ff))
        d.oval(hR(r.minX + 31, base - 49, 3, 3), hex(0x3fae5a))
        both(pixel) { k in k.box(hR(r.maxX - 30, base - 52, 9, 15), 3, hex(0xc9d1d9)) }
        d.text("BAR", at: hP(r.midX, base - 16), size: 9, color: goldC, weight: .heavy)
    }

    private func cashier(_ r: NSRect, _ pixel: Bool) {
        let base = r.maxY
        both(pixel) { k in
            k.box(hR(r.minX, base - 54, r.width, 54), 3, darkWood)
            k.box(hR(r.minX - 3, base - 69, r.width + 6, 16), 3, goldC)
        }
        let d = Brush(pixel: pixel, outline: false)
        d.text("CAIXA", at: hP(r.midX, base - 61), size: 8, color: hex(0x3a1f14), weight: .heavy)
        d.box(hR(r.minX + 6, base - 48, r.width - 12, 24), 2, hex(0xfff3c8).withAlphaComponent(0.9))
        var x = r.minX + 9
        while x < r.maxX - 6 { d.box(hR(x, base - 48, 1.5, 24), 0, goldDark); x += 6 }
        d.box(hR(r.minX + 3, base - 24, r.width - 6, 4), 1, goldC)
        for i in 0..<4 { d.oval(hR(r.minX + 10 + CGFloat(i) * 5, base - 27 - CGFloat(i % 2), 5, 3), [hex(0xd81e3a), hex(0x2f6fd0), hex(0x111111), hex(0x3fae5a)][i]) }
    }

    private func decorSlots(_ r: NSRect, _ pixel: Bool) {
        let colors = [hex(0x7a2e9e), hex(0xb3202a), hex(0x1f7a4a)]
        for (i, c) in colors.enumerated() {
            let x = r.minX + CGFloat(i) * 22
            both(pixel) { k in
                k.box(hR(x, r.maxY - 54, 20, 54), 3, c)
                k.box(hR(x - 1, r.maxY - 64, 22, 12), 5, goldC)
            }
            let d = Brush(pixel: pixel, outline: false)
            d.box(hR(x + 3, r.maxY - 46, 14, 10), 1, hex(0xfbfaf5))
            d.text("7", at: hP(x + 10, r.maxY - 41), size: 7, color: hex(0xd81e3a))
            d.box(hR(x + 4, r.maxY - 22, 12, 5), 1, hex(0x2a2a33))
            for j in 0..<3 { decorLights.append(hR(x + 3 + CGFloat(j) * 6, r.maxY - 60, 3.5, 3.5)) }
        }
    }

    private func palm(_ r: NSRect, _ pixel: Bool) {
        let d = Brush(pixel: pixel, outline: false)
        d.line(hP(r.midX, r.maxY - 14), hP(r.midX - 1, r.minY + 10), 3, hex(0x7a5a2b))
        both(pixel) { k in
            for (dx, dy, len) in [(-12.0, -4.0, 14.0), (12.0, -4.0, 14.0), (-9.0, -12.0, 12.0), (9.0, -12.0, 12.0), (0.0, -15.0, 9.0)] {
                k.line(hP(r.midX, r.minY + 10), hP(r.midX + CGFloat(dx), r.minY + 10 + CGFloat(dy) + CGFloat(len) * 0.6), 4, hex(0x3a9a55))
            }
            k.poly([hP(r.midX - 10, r.maxY - 15), hP(r.midX + 10, r.maxY - 15), hP(r.midX + 7, r.maxY), hP(r.midX - 7, r.maxY)], goldC)
        }
    }

    private func velvetRope(_ r: NSRect, _ pixel: Bool) {
        both(pixel) { k in
            for x in [r.minX + 4, r.maxX - 4] {
                k.box(hR(x - 2, r.minY + 6, 4, r.height - 9), 1, goldC)
                k.oval(hR(x - 4, r.minY + 2, 8, 6), goldC)
                k.box(hR(x - 6, r.maxY - 4, 12, 4), 2, goldDark)
            }
        }
        let d = Brush(pixel: pixel, outline: false)
        if pixel {
            for i in 0...8 {
                let u = CGFloat(i) / 8
                let x = r.minX + 4 + (r.width - 8) * u
                d.box(hR(x - 1.5, r.minY + 9 + sin(u * .pi) * 9, 3, 3), 0, hex(0xb3202a))
            }
        } else {
            let rope = NSBezierPath()
            rope.move(to: hP(r.minX + 4, r.minY + 9))
            rope.curve(to: hP(r.maxX - 4, r.minY + 9), controlPoint1: hP(r.minX + 14, r.minY + 22), controlPoint2: hP(r.maxX - 14, r.minY + 22))
            rope.lineWidth = 3; rope.lineCapStyle = .round
            hex(0xb3202a).setStroke(); rope.stroke()
        }
    }

    private func cocktailTable(_ r: NSRect, _ pixel: Bool) {
        both(pixel) { k in
            k.box(hR(r.midX - 2, r.minY + 9, 4, r.height - 12), 1, goldDark)
            k.box(hR(r.midX - 8, r.maxY - 4, 16, 4), 2, goldDark)
            k.oval(hR(r.minX, r.minY + 5, r.width, 8), darkWood)
        }
        let d = Brush(pixel: pixel, outline: false)
        d.poly([hP(r.midX - 5, r.minY - 3), hP(r.midX + 5, r.minY - 3), hP(r.midX, r.minY + 3)], hex(0xbfe3ff).withAlphaComponent(0.85))
        d.line(hP(r.midX, r.minY + 3), hP(r.midX, r.minY + 7), 1, hex(0xbfe3ff))
        d.oval(hR(r.midX + 1, r.minY - 3, 2.5, 2.5), hex(0xd81e3a))
    }

    private func chipCart(_ r: NSRect, _ pixel: Bool) {
        both(pixel) { k in
            k.box(hR(r.minX, r.minY + 9, r.width, r.height - 12), 3, darkWood)
            k.oval(hR(r.minX + 2, r.maxY - 5, 6, 5), hex(0x2a2a33)); k.oval(hR(r.maxX - 8, r.maxY - 5, 6, 5), hex(0x2a2a33))
        }
        let d = Brush(pixel: pixel, outline: false)
        let colors = [hex(0xd81e3a), hex(0x2f6fd0), hex(0x111111), hex(0x3fae5a)]
        for (i, c) in colors.enumerated() {
            for hgt in 0..<(3 + i % 2) { d.oval(hR(r.minX + 2 + CGFloat(i) * 7, r.minY + 6 - CGFloat(hgt) * 1.5, 6, 3), c) }
        }
    }
}

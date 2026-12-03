// Rua da cidade da edição "Cytryn only": céu, prédios com janelas e lojas, calçada com postes,
// árvores, ponto de ônibus e semáforo, e o asfalto onde os Cytryns andam de patinete. As faixas
// da pista correm para trás, para dar a sensação de movimento. Desenhada com o pincel de dois
// estilos (pixel art e vetor).
import AppKit

private func tR(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect { NSRect(x: x, y: y, width: w, height: h) }
private func tP(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }
private func both(_ pixel: Bool, _ draw: (Brush) -> Void) {
    draw(Brush(pixel: pixel, outline: true))
    draw(Brush(pixel: pixel, outline: false))
}

private let sidewalkH: CGFloat = 36
/// Janelas que acendem e apagam e onde está o semáforo, guardados quando o cenário é desenhado.
private var flickerWindows: [NSRect] = []
private var trafficLight: NSPoint?

extension StageView {

    /// Linhas tracejadas entre as fileiras de patinetes (com uma fileira só, logo abaixo dela).
    private var laneLines: [CGFloat] {
        let feet = (0..<max(1, rows)).map { r in foot(desk: min(r * cols, max(0, deskCount - 1))).y }
        if feet.count == 1 { return [feet[0] + 30].filter { $0 < bounds.height - 12 } }
        var lines: [CGFloat] = []
        for i in 1..<feet.count { lines.append((feet[i - 1] + feet[i]) / 2 - 20) }
        lines.append(feet[feet.count - 1] + 30)
        return lines.filter { $0 < bounds.height - 12 && $0 > wallH + 14 }
    }

    func streetStatic(_ size: NSSize) {
        guard let ctx = NSGraphicsContext.current else { return }
        let pixel = !vectorStyle
        ctx.shouldAntialias = !pixel
        let w = size.width, h = size.height
        let curb = wallH - sidewalkH
        let d = Brush(pixel: pixel, outline: false)
        flickerWindows = []
        trafficLight = nil

        // céu e sol
        if pixel {
            d.box(tR(0, 0, w, curb), 0, hex(0x9fd4f2))
            d.box(tR(0, curb * 0.55, w, curb * 0.45), 0, hex(0xbfe3f7))
        } else {
            NSGradient(starting: hex(0x7cc3ee), ending: hex(0xd6eefb))?.draw(in: tR(0, 0, w, curb), angle: 90)
        }
        d.oval(tR(w * 0.78, 10, 22, 22), hex(0xffe28a))

        // prédios de alturas e cores variadas, com janelas e lojas no térreo
        let palette: [UInt32] = [0xa45a4a, 0xd9c6a5, 0x6f8fa6, 0x5e9c95, 0xd4a24c, 0x8c8c94, 0xc77d5a]
        var x: CGFloat = -6
        var i = 0
        while x < w {
            let bw = CGFloat(66 + Int(rnd(i, 71) % 5) * 12)
            let bh = CGFloat(66 + Int(rnd(i, 73) % 6) * 9)
            let top = curb - bh
            let color = hex(palette[Int(rnd(i, 79) % UInt32(palette.count))])
            both(pixel) { k in k.box(tR(x, top, bw, bh), 1, color) }
            d.box(tR(x, top, bw, 4), 0, color.blended(withFraction: 0.3, of: .black) ?? color)
            if rnd(i, 83) % 3 == 0 {   // caixa d'água ou antena no telhado
                both(pixel) { k in k.box(tR(x + bw * 0.6, top - 12, 15, 12), 2, hex(0x7a5a3a)) }
            }
            // janelas
            var wy = top + 10
            var row = 0
            while wy < curb - 34 {
                var wx = x + 8
                var col = 0
                while wx < x + bw - 14 {
                    let r = tR(wx, wy, 9, 11)
                    let lit = rnd(i * 31 + row * 7 + col, 89) % 3 == 0
                    d.box(r, 1, lit ? hex(0xffe28a) : hex(0x2e3a4a))
                    if !lit { d.box(tR(wx + 1, wy + 1, 3, 4), 0, NSColor.white.withAlphaComponent(0.25)) }
                    if rnd(i * 31 + row * 7 + col, 97) % 11 == 0 { flickerWindows.append(r) }
                    wx += 17; col += 1
                }
                wy += 18; row += 1
            }
            // loja no térreo: toldo listrado, vitrine e porta
            let awningY = curb - 30
            let stripes = [hex(palette[Int(rnd(i, 101) % UInt32(palette.count))]), hex(0xf4f1ea)]
            var sx = x + 4
            var s = 0
            while sx < x + bw - 4 {
                d.box(tR(sx, awningY, min(8, x + bw - 4 - sx), 8), 0, stripes[s % 2])
                sx += 8; s += 1
            }
            d.box(tR(x + 6, awningY + 10, bw * 0.55, 18), 1, hex(0xbfe3ff).withAlphaComponent(0.85))
            d.box(tR(x + bw * 0.7, awningY + 10, 12, 20), 1, hex(0x4a2e18))
            x += bw + CGFloat(rnd(i, 103) % 3) * 6
            i += 1
        }

        // calçada e meio-fio
        d.box(tR(0, curb, w, sidewalkH), 0, hex(0xbdb8ae))
        var tx: CGFloat = 0
        while tx < w { d.box(tR(tx, curb, 1.5, sidewalkH - 6), 0, hex(0xa9a49a)); tx += 24 }
        d.box(tR(0, wallH - 6, w, 6), 0, hex(0x8e8a82))

        // mobiliário urbano na calçada, com espaços irregulares
        let base = wallH - 8
        var px: CGFloat = 40
        var k = 0
        while px < w - 30 {
            switch Int(rnd(k, 107) % 6) {
            case 0, 1: lampPost(px, base, pixel)
            case 2: tree(px, base, pixel)
            case 3: busStop(px, base, pixel)
            case 4: hydrant(px, base, pixel)
            default:
                if trafficLight == nil { trafficPole(px, base, pixel) } else { tree(px, base, pixel) }
            }
            px += CGFloat(70 + Int(rnd(k, 109) % 5) * 22)
            k += 1
        }

        // asfalto, faixa amarela da beira, bueiros e meio-fio do outro lado
        d.box(tR(0, wallH, w, h - wallH), 0, hex(0x3e4148))
        if !pixel {
            NSGradient(starting: NSColor.black.withAlphaComponent(0.25), ending: NSColor.black.withAlphaComponent(0))?
                .draw(in: tR(0, wallH, w, 10), angle: 90)
        }
        d.box(tR(0, wallH + 6, w, 3), 0, hex(0xe6b422))
        for m in 0..<3 {
            let mx = w * (0.2 + CGFloat(m) * 0.3) + CGFloat(rnd(m, 113) % 40)
            let my = wallH + (h - wallH) * (0.35 + CGFloat(rnd(m, 127) % 40) / 100)
            d.oval(tR(mx, my, 20, 8), hex(0x2c2e33))
            d.oval(tR(mx + 4, my + 2, 12, 4), hex(0x4a4d55))
        }
        d.box(tR(0, h - 8, w, 8), 0, hex(0x8e8a82))
    }

    /// Faixas correndo, janelas piscando, semáforo trocando de cor e nuvens.
    func streetLive(t: Double) {
        guard let ctx = NSGraphicsContext.current else { return }
        let pixel = !vectorStyle
        ctx.shouldAntialias = !pixel
        let d = Brush(pixel: pixel, outline: false)
        let w = bounds.width
        // nuvens
        for c in 0..<3 {
            let span = w + 80
            let cx = CGFloat((t * 4 + Double(c) * 260).truncatingRemainder(dividingBy: Double(span))) - 40
            let cy: CGFloat = 14 + CGFloat(c % 2) * 14
            d.oval(tR(cx, cy, 24, 10), .white); d.oval(tR(cx + 9, cy - 5, 20, 14), .white); d.oval(tR(cx + 20, cy, 22, 10), .white)
        }
        // faixas tracejadas
        let shift: CGFloat = 0   // a rua fica parada; quem anda é o Cytryn
        for y in laneLines {
            var x = -shift
            while x < w { d.box(tR(x, y, 22, 3), 0, hex(0xf4f4ef)); x += 40 }
        }
        for (i, r) in flickerWindows.enumerated() {
            let on = Int(t * 0.7 + Double(i) * 1.3) % 3 != 0
            d.box(r, 1, on ? hex(0xffe28a) : hex(0x2e3a4a))
        }
        if let tl = trafficLight {
            let phase = Int(t / 2) % 3
            let colors = [hex(0x3fd46a), hex(0xffc83a), hex(0xff4d5e)]
            for k in 0..<3 {
                let on = (2 - k) == phase
                d.oval(tR(tl.x - 3, tl.y + CGFloat(k) * 8, 6, 6), on ? colors[2 - k] : hex(0x2a2a33))
            }
        }
    }

    // MARK: - Mobiliário

    private func lampPost(_ x: CGFloat, _ base: CGFloat, _ pixel: Bool) {
        both(pixel) { k in
            k.line(tP(x, base), tP(x, base - 62), 3, hex(0x2f3a45))
            k.line(tP(x, base - 62), tP(x + 10, base - 66), 3, hex(0x2f3a45))
            k.box(tR(x + 7, base - 66, 12, 5), 2, hex(0x2f3a45))
            k.box(tR(x - 4, base - 4, 8, 4), 1, hex(0x2f3a45))
        }
        Brush(pixel: pixel, outline: false).box(tR(x + 9, base - 61, 8, 2), 0, hex(0xfff3b0))
    }

    private func tree(_ x: CGFloat, _ base: CGFloat, _ pixel: Bool) {
        both(pixel) { k in
            k.box(tR(x - 2.5, base - 30, 5, 30), 1, hex(0x6b4423))
            k.oval(tR(x - 16, base - 58, 32, 32), hex(0x3a9a55))
            k.oval(tR(x - 22, base - 46, 18, 18), hex(0x4cb866))
            k.oval(tR(x + 4, base - 48, 18, 18), hex(0x4cb866))
        }
        Brush(pixel: pixel, outline: false).box(tR(x - 9, base - 4, 18, 4), 1, hex(0x7a6a5a))
    }

    private func busStop(_ x: CGFloat, _ base: CGFloat, _ pixel: Bool) {
        both(pixel) { k in
            k.line(tP(x, base), tP(x, base - 54), 2.5, hex(0x9aa3ad))
            k.box(tR(x - 9, base - 66, 18, 14), 2, hex(0x2f6fd0))
            k.box(tR(x + 6, base - 14, 30, 4), 1, hex(0x6b4423))
            k.box(tR(x + 8, base - 10, 3, 10), 0, hex(0x4a4f57)); k.box(tR(x + 31, base - 10, 3, 10), 0, hex(0x4a4f57))
        }
        Brush(pixel: pixel, outline: false).text("BUS", at: tP(x, base - 59), size: 6.5, color: .white)
    }

    private func hydrant(_ x: CGFloat, _ base: CGFloat, _ pixel: Bool) {
        both(pixel) { k in
            k.box(tR(x - 5, base - 16, 10, 16), 3, hex(0xd8352a))
            k.box(tR(x - 8, base - 11, 16, 4), 1, hex(0xd8352a))
            k.oval(tR(x - 4, base - 20, 8, 6), hex(0xd8352a))
        }
    }

    private func trafficPole(_ x: CGFloat, _ base: CGFloat, _ pixel: Bool) {
        both(pixel) { k in
            k.line(tP(x, base), tP(x, base - 50), 3, hex(0x2f3a45))
            k.box(tR(x - 6, base - 76, 12, 28), 3, hex(0x23262e))
        }
        trafficLight = tP(x, base - 73)
    }
}

// Rua da cidade da edição "Cytryn only": céu, prédios com janelas e lojas, calçada com postes,
// árvores, ponto de ônibus e semáforo, e uma pista de uma faixa onde os Cytryns andam de patinete,
// todos na mesma fileira. Desenhada com o pincel de dois estilos (pixel art e vetor).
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

    /// Altura da pista, de uma faixa só, no pé da janela.
    var roadH: CGFloat { 92 }
    var roadTop: CGFloat { bounds.height - roadH }

    /// Zoom da rua: todos os Cytryns numa fileira só, na pista; os prédios ocupam o resto.
    func streetZoom() {
        let n = max(needed, 3)
        let z = min(frame.width / (CGFloat(n) * 150 + 40), frame.height / 380)
        zoom = max(1, min(maxZoom, (z * 4).rounded(.down) / 4))
        setBoundsSize(NSSize(width: frame.width / zoom, height: frame.height / zoom))
        cols = n
        rows = 1
        count = n
        invalidate()
    }

    /// Lugar de cada Cytryn: espaçados na pista, todos na mesma faixa.
    func streetFoot(_ i: Int) -> NSPoint {
        NSPoint(x: bounds.width * (CGFloat(i) + 0.5) / CGFloat(max(count, 1)), y: bounds.height - 14)
    }

    func streetStatic(_ size: NSSize) {
        guard let ctx = NSGraphicsContext.current else { return }
        let pixel = !vectorStyle
        ctx.shouldAntialias = !pixel
        let w = size.width, h = size.height
        let road = roadTop
        let curb = road - sidewalkH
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
            let bw = CGFloat(96 + Int(rnd(i, 71) % 5) * 18)
            let bh = curb * (0.62 + CGFloat(rnd(i, 73) % 6) * 0.06)
            let top = curb - bh
            let color = hex(palette[Int(rnd(i, 79) % UInt32(palette.count))])
            both(pixel) { k in k.box(tR(x, top, bw, bh), 1, color) }
            d.box(tR(x, top, bw, 4), 0, color.blended(withFraction: 0.3, of: .black) ?? color)
            if rnd(i, 83) % 3 == 0 {   // caixa d'água ou antena no telhado
                both(pixel) { k in k.box(tR(x + bw * 0.6, top - 15, 20, 15), 2, hex(0x7a5a3a)) }
            }
            // janelas grandes, com espaço para caber um boneco dentro, centralizadas na fachada
            let winW: CGFloat = 36, winH: CGFloat = 45, gapX: CGFloat = 15, gapY: CGFloat = 18
            let perRow = max(1, Int((bw - 16 + gapX) / (winW + gapX)))
            let startX = x + (bw - CGFloat(perRow) * winW - CGFloat(perRow - 1) * gapX) / 2
            var wy = top + 16
            var row = 0
            while wy + winH < curb - 52 {
                for col in 0..<perRow {
                    let r = tR(startX + CGFloat(col) * (winW + gapX), wy, winW, winH)
                    let lit = rnd(i * 31 + row * 7 + col, 89) % 3 == 0
                    both(pixel) { k in k.box(r.insetBy(dx: -2, dy: -2), 2, hex(0xf1ece2)) }   // moldura
                    d.box(r, 1, lit ? hex(0xffe28a) : hex(0x2e3a4a))
                    if !lit { d.box(tR(r.minX + 3, r.minY + 3, 6, 12), 0, NSColor.white.withAlphaComponent(0.2)) }
                    d.box(tR(r.minX - 4, r.maxY + 2, winW + 8, 4), 1, hex(0xd9d2c4))           // peitoril
                    if rnd(i * 31 + row * 7 + col, 97) % 9 == 0 { flickerWindows.append(r) }
                }
                wy += winH + gapY; row += 1
            }
            // loja no térreo: toldo listrado, vitrine e porta
            let awningY = curb - 42
            let stripes = [hex(palette[Int(rnd(i, 101) % UInt32(palette.count))]), hex(0xf4f1ea)]
            var sx = x + 4
            var s = 0
            while sx < x + bw - 4 {
                d.box(tR(sx, awningY, min(10, x + bw - 4 - sx), 11), 0, stripes[s % 2])
                sx += 10; s += 1
            }
            d.box(tR(x + 8, awningY + 14, bw * 0.55, 26), 1, hex(0xbfe3ff).withAlphaComponent(0.85))
            d.box(tR(x + bw * 0.7, awningY + 13, 16, 29), 1, hex(0x4a2e18))
            x += bw + CGFloat(rnd(i, 103) % 3) * 6
            i += 1
        }

        // calçada e meio-fio
        d.box(tR(0, curb, w, sidewalkH), 0, hex(0xbdb8ae))
        var tx: CGFloat = 0
        while tx < w { d.box(tR(tx, curb, 1.5, sidewalkH - 6), 0, hex(0xa9a49a)); tx += 24 }
        d.box(tR(0, road - 6, w, 6), 0, hex(0x8e8a82))

        // mobiliário urbano na calçada, com espaços irregulares
        let base = road - 8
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

        // pista de uma faixa: asfalto, linha amarela junto à calçada, linha branca do outro lado
        d.box(tR(0, road, w, h - road), 0, hex(0x3e4148))
        if !pixel {
            NSGradient(starting: NSColor.black.withAlphaComponent(0.25), ending: NSColor.black.withAlphaComponent(0))?
                .draw(in: tR(0, road, w, 10), angle: 90)
        }
        d.box(tR(0, road + 6, w, 3), 0, hex(0xe6b422))
        d.box(tR(0, h - 10, w, 3), 0, hex(0xf4f4ef))
        for m in 0..<2 {
            let mx = w * (0.3 + CGFloat(m) * 0.4) + CGFloat(rnd(m, 113) % 40)
            d.oval(tR(mx, road + 30, 20, 7), hex(0x2c2e33))
            d.oval(tR(mx + 4, road + 31.5, 12, 4), hex(0x4a4d55))
        }
        d.box(tR(0, h - 4, w, 4), 0, hex(0x8e8a82))
    }

    /// Janelas piscando, semáforo trocando de cor e nuvens.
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

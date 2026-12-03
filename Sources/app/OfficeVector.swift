// O escritório no estilo vetorial: mesma planta da versão em pixel art (parede, janelas, quadro,
// móveis, bancadas e itens nos mesmos lugares), com formas lisas, cantos arredondados e o
// contorno escuro dos bonecos vetoriais.
import AppKit

// MARK: - Pincéis

private let outlineLW: CGFloat = 1.5

private func rr(_ r: NSRect, _ rad: CGFloat, _ c: NSColor, outline: Bool = true, lw: CGFloat = outlineLW) {
    let p = NSBezierPath(roundedRect: r, xRadius: rad, yRadius: rad)
    c.setFill(); p.fill()
    if outline { p.lineWidth = lw; lineDark.setStroke(); p.stroke() }
}

private func ov(_ r: NSRect, _ c: NSColor, outline: Bool = true, lw: CGFloat = outlineLW) {
    let p = NSBezierPath(ovalIn: r)
    c.setFill(); p.fill()
    if outline { p.lineWidth = lw; lineDark.setStroke(); p.stroke() }
}

private func ln(_ a: NSPoint, _ b: NSPoint, _ w: CGFloat, _ c: NSColor) {
    let p = NSBezierPath()
    p.move(to: a); p.line(to: b)
    p.lineWidth = w; p.lineCapStyle = .round
    c.setStroke(); p.stroke()
}

private func shape(_ pts: [NSPoint], _ c: NSColor, outline: Bool = true) {
    let p = NSBezierPath()
    for (i, q) in pts.enumerated() { if i == 0 { p.move(to: q) } else { p.line(to: q) } }
    p.close()
    c.setFill(); p.fill()
    if outline { p.lineWidth = outlineLW; p.lineJoinStyle = .round; lineDark.setStroke(); p.stroke() }
}

private func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

/// Folha oval girada em volta do próprio centro.
private func leaf(_ c: NSPoint, _ len: CGFloat, _ wid: CGFloat, _ degrees: CGFloat, _ color: NSColor) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState()
    let t = NSAffineTransform(); t.translateX(by: c.x, yBy: c.y); t.rotate(byDegrees: degrees); t.concat()
    ov(NSRect(x: -len / 2, y: -wid / 2, width: len, height: wid), color, lw: 1.1)
    ctx.restoreGraphicsState()
}

private let woodLight = hex(0xc99662), wood = hex(0x8a5a2b), woodDark = hex(0x5c3a1d)

extension StageView {

    // MARK: - Parede e chão

    func vStatic(_ size: NSSize) {
        guard let ctx = NSGraphicsContext.current else { return }
        ctx.shouldAntialias = true
        let w = size.width, h = size.height
        let wainscot = wallH - 39

        // parede com listras suaves
        hex(0xefe5cf).setFill(); NSRect(x: 0, y: 0, width: w, height: wallH).fill()
        var x: CGFloat = 6
        while x < w { hex(0xe6d9be).setFill(); NSRect(x: x, y: 0, width: 9, height: wainscot).fill(); x += 24 }
        // lambri com painéis
        hex(0xcfa87c).setFill(); NSRect(x: 0, y: wainscot, width: w, height: wallH - wainscot).fill()
        x = 9
        while x < w {
            let panel = NSBezierPath(roundedRect: NSRect(x: x, y: wainscot + 7, width: 42, height: 24), xRadius: 3, yRadius: 3)
            hex(0xd9b68c).setFill(); panel.fill()
            panel.lineWidth = 1; hex(0xb28b62).setStroke(); panel.stroke()
            x += 54
        }
        rr(NSRect(x: -3, y: wainscot - 5, width: w + 6, height: 6), 2, hex(0x9c6b3d))
        hex(0x6b4423).setFill(); NSRect(x: 0, y: wallH - 6, width: w, height: 6).fill()

        // janelas: moldura, vidro em degradê e peitoril (nuvens e caixilhos são desenhados ao vivo)
        for r in windowSpots {
            rr(r.insetBy(dx: -5, dy: -5), 4, wood)
            NSGradient(starting: hex(0x7fbfed), ending: hex(0xd2ecfb))?.draw(in: r, angle: 90)
            rr(NSRect(x: r.minX - 9, y: r.maxY + 4, width: r.width + 18, height: 7), 2.5, hex(0x9c6b3d))
        }
        // quadro branco
        let spots = windowSpots
        if spots.count >= 2 {
            let mid = (spots[0].maxX + spots[1].minX) / 2
            let b = NSRect(x: mid - 54, y: 33, width: 108, height: 60)
            rr(b.insetBy(dx: -4, dy: -4), 4, hex(0xb8c0c8))
            rr(b, 2, hex(0xfdfdfb), outline: false)
            ln(pt(b.minX + 9, b.minY + 12), pt(b.minX + 48, b.minY + 12), 2.4, hex(0x2f6fd0))
            ln(pt(b.minX + 9, b.minY + 21), pt(b.minX + 38, b.minY + 21), 2.4, hex(0x2f6fd0).withAlphaComponent(0.6))
            ln(pt(b.minX + 9, b.minY + 32), pt(b.minX + 56, b.minY + 32), 2.4, hex(0xd6246e))
            // gráfico subindo
            let chart = NSBezierPath()
            chart.move(to: pt(b.minX + 9, b.maxY - 9))
            for (i, y) in [-14.0, -11.0, -20.0, -17.0, -27.0].enumerated() {
                chart.line(to: pt(b.minX + 18 + CGFloat(i) * 9, b.maxY - 9 + CGFloat(y) * 0.6))
            }
            chart.lineWidth = 2.2; chart.lineJoinStyle = .round; hex(0x3fae5a).setStroke(); chart.stroke()
            // post-it
            ctx.saveGraphicsState()
            let tilt = NSAffineTransform(); tilt.translateX(by: b.maxX - 22, yBy: b.minY + 14); tilt.rotate(byDegrees: 6); tilt.concat()
            rr(NSRect(x: -9, y: -9, width: 18, height: 18), 1, hex(0xffe066), lw: 1.1)
            ln(pt(-5, -3), pt(5, -3), 1.2, hex(0xb59a3a)); ln(pt(-5, 2), pt(3, 2), 1.2, hex(0xb59a3a))
            ctx.restoreGraphicsState()
            rr(NSRect(x: b.minX + 10, y: b.maxY + 3, width: 32, height: 4), 1.5, hex(0x8d96a1))
            for (i, c) in [0x2f6fd0, 0xd6246e, 0x23262e].enumerated() {
                rr(NSRect(x: b.minX + 13 + CGFloat(i) * 9, y: b.maxY + 1, width: 7, height: 3), 1.2, hex(UInt32(c)), lw: 0.8)
            }
        }
        // mostrador do relógio (os ponteiros são desenhados ao vivo)
        let c = clockCenter
        ov(NSRect(x: c.x - 16, y: c.y - 16, width: 32, height: 32), hex(0xfaf6ea), lw: 2.6)
        for k in 0..<12 {
            let a = CGFloat(k) / 12 * 2 * .pi
            let r1: CGFloat = k % 3 == 0 ? 10.5 : 12
            ln(pt(c.x + cos(a) * r1, c.y + sin(a) * r1), pt(c.x + cos(a) * 13.5, c.y + sin(a) * 13.5), k % 3 == 0 ? 1.6 : 0.9, hex(0x2a2a33))
        }

        // chão de tábuas
        hex(0xbf8d5c).setFill(); NSRect(x: 0, y: wallH, width: w, height: h - wallH).fill()
        var row = 0
        var y = wallH + 18
        while y < h {
            if row % 3 == 1 { hex(0xc49564).setFill(); NSRect(x: 0, y: y - 18, width: w, height: 18).fill() }
            ln(pt(0, y), pt(w, y), 1.2, hex(0x9e6e41).withAlphaComponent(0.55))
            var sx: CGFloat = row % 2 == 0 ? 48 : 0
            while sx < w { ln(pt(sx, y - 17), pt(sx, y - 1), 1.2, hex(0x9e6e41).withAlphaComponent(0.55)); sx += 96 }
            y += 18; row += 1
        }
        // sombra da parede no chão
        NSGradient(starting: NSColor.black.withAlphaComponent(0.14), ending: NSColor.black.withAlphaComponent(0))?
            .draw(in: NSRect(x: 0, y: wallH, width: w, height: 12), angle: 90)

        drawFurniture(width: w, height: h)
        for (i, r) in benches.enumerated() { drawBench(r, index: i) }
    }

    /// Nuvens, caixilhos das janelas e ponteiros do relógio.
    func vLive(t: Double) {
        guard let ctx = NSGraphicsContext.current else { return }
        ctx.shouldAntialias = true
        for (k, r) in windowSpots.enumerated() {
            ctx.saveGraphicsState()
            NSBezierPath(rect: r).addClip()
            for c in 0..<2 {
                let span = r.width + 36
                let cx = r.minX - 24 + CGFloat((t * 3 + Double(k * 40 + c * 55)).truncatingRemainder(dividingBy: Double(span)))
                let cy = r.minY + 16 + CGFloat(c) * 26
                let white = NSColor.white.withAlphaComponent(0.95)
                ov(NSRect(x: cx, y: cy, width: 14, height: 9), white, outline: false)
                ov(NSRect(x: cx + 6, y: cy - 5, width: 13, height: 12), white, outline: false)
                ov(NSRect(x: cx + 13, y: cy, width: 13, height: 9), white, outline: false)
            }
            ctx.restoreGraphicsState()
            rr(NSRect(x: r.midX - 2, y: r.minY - 1, width: 4, height: r.height + 2), 1.5, wood, lw: 1)
            rr(NSRect(x: r.minX - 1, y: r.midY - 2, width: r.width + 2, height: 4), 1.5, wood, lw: 1)
        }
        let c = clockCenter
        let now = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        let second = Double(now.second ?? 0)
        let minute = Double(now.minute ?? 0) + second / 60
        let hour = Double((now.hour ?? 0) % 12) + minute / 60
        for (len, angle, width, color) in [(7.0, hour / 12, 2.6, hex(0x2a2a33)), (11.0, minute / 60, 1.8, hex(0x2a2a33)),
                                           (12.0, second / 60, 0.9, hex(0xd6246e))] {
            let a = angle * 2 * .pi - .pi / 2
            ln(c, pt(c.x + CGFloat(cos(a) * len), c.y + CGFloat(sin(a) * len)), width, color)
        }
        ov(NSRect(x: c.x - 2, y: c.y - 2, width: 4, height: 4), hex(0x2a2a33), outline: false)
    }

    // MARK: - Bancada

    func vBench(_ r: NSRect, index: Int) {
        rr(NSRect(x: r.minX + 5, y: r.minY + 8, width: r.width + 3, height: r.height + benchFrontH + legH - 2), 5,
           NSColor.black.withAlphaComponent(0.16), outline: false)
        rr(NSRect(x: r.minX + 3, y: r.maxY + benchFrontH - 4, width: 6, height: legH + 4), 2, woodDark)
        rr(NSRect(x: r.maxX - 9, y: r.maxY + benchFrontH - 4, width: 6, height: legH + 4), 2, woodDark)
        rr(NSRect(x: r.minX, y: r.maxY - 5, width: r.width, height: benchFrontH + 5), 3, wood)
        rr(r, 4, woodLight)
        for gx in [8.0, 16.5, 25.0] {
            let x = r.minX + CGFloat(gx)
            let g = NSBezierPath()
            g.move(to: pt(x, r.minY + 4))
            g.curve(to: pt(x, r.maxY - 4), controlPoint1: pt(x + 1.5, r.minY + r.height * 0.35), controlPoint2: pt(x - 1.5, r.minY + r.height * 0.65))
            g.lineWidth = 1; hex(0xa8743f).withAlphaComponent(0.45).setStroke(); g.stroke()
        }
        ln(pt(r.minX + 3, r.minY + 2), pt(r.maxX - 3, r.minY + 2), 1.2, NSColor.white.withAlphaComponent(0.35))
        vDeskItem(index % 4, at: pt(r.minX + 4, r.maxY - 19))
    }

    private func vDeskItem(_ kind: Int, at t: NSPoint) {
        switch kind {
        case 0:   // papéis e caneta
            rr(NSRect(x: t.x, y: t.y + 3, width: 15, height: 12), 1.5, hex(0xece8dc), lw: 1)
            rr(NSRect(x: t.x + 2, y: t.y + 1, width: 15, height: 12), 1.5, hex(0xfdfcf8), lw: 1)
            ln(pt(t.x + 5, t.y + 5), pt(t.x + 14, t.y + 5), 1, hex(0xb7b7b7))
            ln(pt(t.x + 5, t.y + 8), pt(t.x + 12, t.y + 8), 1, hex(0xb7b7b7))
            ln(pt(t.x + 21, t.y + 2), pt(t.x + 23, t.y + 14), 2.4, hex(0x2f6fd0))
        case 1:   // bloquinho e caneca
            rr(NSRect(x: t.x, y: t.y + 3, width: 11, height: 11), 1, hex(0xffe066), lw: 1)
            let handle = NSBezierPath(ovalIn: NSRect(x: t.x + 21, y: t.y + 6, width: 6, height: 6))
            handle.lineWidth = 1.8; lineDark.setStroke(); handle.stroke()
            rr(NSRect(x: t.x + 14, y: t.y + 3, width: 10, height: 11), 2.5, hex(0xf6f6f2), lw: 1.1)
            ov(NSRect(x: t.x + 15.5, y: t.y + 4, width: 7, height: 3), hex(0x6b4423), outline: false)
        case 2:   // porta-lápis e grampeador
            for (i, c) in [0xf2b61f, 0xd6246e, 0x2f6fd0].enumerated() {
                ln(pt(t.x + 2.5 + CGFloat(i) * 2.5, t.y + 7), pt(t.x + 1.5 + CGFloat(i) * 3, t.y + CGFloat(i % 2)), 1.6, hex(UInt32(c)))
            }
            rr(NSRect(x: t.x, y: t.y + 6, width: 9, height: 9), 2, hex(0x3a3a44), lw: 1)
            rr(NSRect(x: t.x + 13, y: t.y + 9, width: 12, height: 5), 2, hex(0x2a2a33), lw: 1)
            rr(NSRect(x: t.x + 13, y: t.y + 6.5, width: 11, height: 4), 2, hex(0xc0392b), lw: 1)
        default:  // notebook fechado e mouse
            rr(NSRect(x: t.x, y: t.y + 3, width: 18, height: 12), 2.5, hex(0xb7bec7), lw: 1.1)
            ov(NSRect(x: t.x + 7.5, y: t.y + 7.5, width: 3, height: 3), hex(0xe9ecef), outline: false)
            ov(NSRect(x: t.x + 21, y: t.y + 6, width: 5, height: 8), hex(0x3a3a44), lw: 1)
        }
    }

    // MARK: - Móveis

    func vPlant(_ r: NSRect) {
        let potW = r.width * 0.72
        let rim = NSRect(x: r.midX - potW / 2 - 2, y: r.maxY - 19, width: potW + 4, height: 5)
        // folhas em volta do caule
        ln(pt(r.midX, r.maxY - 18), pt(r.midX, r.minY + 8), 2, hex(0x2d7d42))
        let leaves: [(CGFloat, CGFloat, CGFloat)] = [(0, 0.05, 90), (-0.3, 0.22, 40), (0.3, 0.22, 140), (-0.35, 0.45, 20),
                                                    (0.35, 0.45, 160), (-0.18, 0.62, 35), (0.2, 0.66, 145)]
        for (i, l) in leaves.enumerated() {
            let c = pt(r.midX + l.0 * r.width, r.minY + 6 + l.1 * (r.height - 24))
            leaf(c, 15, 7, l.2, i % 2 == 0 ? hex(0x4cb866) : hex(0x3a9a55))
        }
        shape([pt(r.midX - potW / 2, r.maxY - 15), pt(r.midX + potW / 2, r.maxY - 15),
               pt(r.midX + potW / 2 - 3, r.maxY), pt(r.midX - potW / 2 + 3, r.maxY)], hex(0xc2603a))
        rr(rim, 2, hex(0xa84e2d))
    }

    func vFiling(_ r: NSRect) {
        for k in 0..<2 {
            let x = r.minX + CGFloat(k) * 33
            let top = r.minY + CGFloat(k) * 9
            rr(NSRect(x: x, y: top, width: 30, height: r.maxY - top), 3, hex(0x9aa3ad))
            var y = top + 4
            while y < r.maxY - 12 {
                rr(NSRect(x: x + 3, y: y, width: 24, height: 11), 2, hex(0xb4bcc5), lw: 1)
                rr(NSRect(x: x + 11, y: y + 4, width: 8, height: 2.5), 1.2, hex(0x6f7782), outline: false)
                y += 13
            }
        }
        rr(NSRect(x: r.minX + 5, y: r.minY - 5, width: 19, height: 5), 1, hex(0xfdfcf8), lw: 1)
        rr(NSRect(x: r.minX + 8, y: r.minY - 9, width: 12, height: 5), 1, hex(0xffe066), lw: 1)
    }

    func vCoffee(_ r: NSRect) {
        let base = r.maxY
        rr(NSRect(x: r.minX, y: base - 24, width: 30, height: 24), 3, hex(0x7a4f2a))
        ln(pt(r.minX + 15, base - 21), pt(r.minX + 15, base - 3), 1, woodDark)
        ov(NSRect(x: r.minX + 10, y: base - 14, width: 3, height: 3), hex(0xd9a520), outline: false)
        ov(NSRect(x: r.minX + 17, y: base - 14, width: 3, height: 3), hex(0xd9a520), outline: false)
        rr(NSRect(x: r.minX + 5, y: base - 47, width: 20, height: 23), 4, hex(0x2a2a33))
        rr(NSRect(x: r.minX + 8, y: base - 44, width: 14, height: 5), 1.5, hex(0xc0392b), outline: false)
        rr(NSRect(x: r.minX + 9, y: base - 35, width: 12, height: 10), 3, hex(0xbfe3ff).withAlphaComponent(0.7), lw: 1)
        rr(NSRect(x: r.minX + 10, y: base - 30, width: 10, height: 4.5), 2, hex(0x5a3a22), outline: false)
        rr(NSRect(x: r.minX + 23, y: base - 31, width: 7, height: 7), 2, hex(0xf6f6f2), lw: 1)
        // bebedouro
        let x = r.minX + 33
        rr(NSRect(x: x, y: base - 25, width: 21, height: 25), 4, hex(0xe9ecef))
        ov(NSRect(x: x + 5, y: base - 17, width: 4, height: 4), hex(0x2f6fd0), lw: 0.8)
        ov(NSRect(x: x + 12, y: base - 17, width: 4, height: 4), hex(0xd6246e), lw: 0.8)
        rr(NSRect(x: x + 2, y: base - 47, width: 17, height: 23), 7, hex(0x5aa0e6).withAlphaComponent(0.65))
        rr(NSRect(x: x + 6, y: base - 51, width: 9, height: 5), 2, hex(0x2f6fd0))
        ln(pt(x + 6, base - 42), pt(x + 6, base - 30), 2, NSColor.white.withAlphaComponent(0.6))
    }

    func vBookshelf(_ r: NSRect) {
        rr(r, 3, hex(0x6b4423))
        let shelves = 3
        let sh = (r.height - 6) / CGFloat(shelves)
        let colors: [UInt32] = [0xd6246e, 0x2f6fd0, 0x3fae5a, 0xf2b61f, 0x7a4fd0, 0xe9e6dc, 0xc0392b, 0x2f8f7a]
        for s in 0..<shelves {
            let y = r.minY + 3 + CGFloat(s) * sh
            rr(NSRect(x: r.minX + 3, y: y, width: r.width - 6, height: sh - 3), 1.5, hex(0x3a2418), outline: false)
            var bx = r.minX + 4
            var k = s * 3
            while bx < r.maxX - 12 {
                let bw: CGFloat = rnd(k, 41) % 3 == 0 ? 6 : 4.8
                let bh = sh - 4 - CGFloat(rnd(k, 47) % 3) * 2
                rr(NSRect(x: bx, y: y + sh - 3 - bh, width: bw, height: bh), 1, hex(colors[Int(rnd(k, 53) % UInt32(colors.count))]), lw: 0.9)
                bx += bw + 0.6
                k += 1
            }
            // um livro tombado no fim da prateleira
            guard let ctx = NSGraphicsContext.current else { continue }
            ctx.saveGraphicsState()
            let t = NSAffineTransform(); t.translateX(by: r.maxX - 9, yBy: y + sh - 4); t.rotate(byDegrees: -24); t.concat()
            rr(NSRect(x: -2.5, y: -sh + 6, width: 5, height: sh - 6), 1, hex(colors[(s + 2) % colors.count]), lw: 0.9)
            ctx.restoreGraphicsState()
        }
        let pot = NSRect(x: r.maxX - 16, y: r.minY - 9, width: 10, height: 9)
        leaf(pt(pot.midX - 3, pot.minY - 3), 9, 5, 60, hex(0x4cb866))
        leaf(pt(pot.midX + 3, pot.minY - 3), 9, 5, 120, hex(0x3a9a55))
        rr(pot, 2, hex(0xc2603a), lw: 1)
    }

    func vPrinter(_ r: NSRect) {
        let base = r.maxY
        rr(NSRect(x: r.minX, y: base - 21, width: 36, height: 21), 3, hex(0x8a5a2b))
        ln(pt(r.minX + 3, base - 11), pt(r.minX + 33, base - 11), 1, woodDark)
        rr(NSRect(x: r.minX + 15, y: base - 18, width: 6, height: 2.5), 1, hex(0xd9a520), outline: false)
        rr(NSRect(x: r.minX + 15, y: base - 8, width: 6, height: 2.5), 1, hex(0xd9a520), outline: false)
        rr(NSRect(x: r.minX + 8, y: base - 45, width: 20, height: 10), 1, hex(0xfdfcf8), lw: 1)
        ln(pt(r.minX + 11, base - 41), pt(r.minX + 24, base - 41), 1, hex(0xb7b7b7))
        rr(NSRect(x: r.minX + 2, y: base - 37, width: 32, height: 16), 4, hex(0x4a4f57))
        rr(NSRect(x: r.minX + 5, y: base - 34, width: 26, height: 5), 2, hex(0x6f7782), outline: false)
        ov(NSRect(x: r.minX + 27, y: base - 28, width: 3, height: 3), hex(0x5dea8a), outline: false)
    }

    func vCoatRack(_ r: NSRect) {
        ln(pt(r.midX, r.minY + 3), pt(r.midX, r.maxY - 3), 3.2, hex(0x6b4423))
        rr(NSRect(x: r.minX + 1, y: r.maxY - 4, width: r.width - 2, height: 4), 2, woodDark, lw: 1)
        ln(pt(r.minX + 2, r.minY + 8), pt(r.maxX - 2, r.minY + 8), 2.4, hex(0x6b4423))
        rr(NSRect(x: r.minX - 5, y: r.minY + 8, width: 11, height: 25), 5, hex(0x2f6fd0))
        rr(NSRect(x: r.maxX - 5, y: r.minY + 8, width: 7, height: 19), 3, hex(0xd6246e))
        ov(NSRect(x: r.midX - 3, y: r.minY, width: 6, height: 6), hex(0x8a5a2b), lw: 1)
    }

    func vLounge(_ r: NSRect) {
        let rug = NSRect(x: r.minX, y: r.minY + 12, width: r.width, height: r.height - 12)
        rr(rug, 8, hex(0x8a4040))
        let border = NSBezierPath(roundedRect: rug.insetBy(dx: 6, dy: 6), xRadius: 5, yRadius: 5)
        border.lineWidth = 2; hex(0xc0705f).setStroke(); border.stroke()
        let sx = r.midX - 39
        rr(NSRect(x: sx, y: r.minY, width: 78, height: 17), 6, hex(0x24766a))
        rr(NSRect(x: sx, y: r.minY + 12, width: 78, height: 15), 5, hex(0x2f8f7a))
        ln(pt(sx + 39, r.minY + 14), pt(sx + 39, r.minY + 25), 1.2, hex(0x1f6459))
        rr(NSRect(x: sx - 7, y: r.minY + 5, width: 11, height: 23), 5, hex(0x1f6459))
        rr(NSRect(x: sx + 74, y: r.minY + 5, width: 11, height: 23), 5, hex(0x1f6459))
        rr(NSRect(x: sx + 9, y: r.minY + 3, width: 15, height: 11), 5, hex(0xf2b61f), lw: 1.1)
        let tx = r.midX - 21, ty = r.minY + 39
        rr(NSRect(x: tx + 3, y: ty + 12, width: 4, height: 6), 1.5, woodDark, lw: 1)
        rr(NSRect(x: tx + 35, y: ty + 12, width: 4, height: 6), 1.5, woodDark, lw: 1)
        rr(NSRect(x: tx, y: ty, width: 42, height: 15), 4, hex(0x8a5a2b))
        rr(NSRect(x: tx + 6, y: ty + 3, width: 13, height: 8), 1, hex(0xd6246e), lw: 1)
        rr(NSRect(x: tx + 27, y: ty + 3.5, width: 7, height: 7), 2, hex(0xf6f6f2), lw: 1)
    }

    func vBoxes(_ r: NSRect) {
        rr(NSRect(x: r.minX, y: r.maxY - 18, width: 21, height: 18), 2, hex(0xc9965f))
        rr(NSRect(x: r.minX, y: r.maxY - 12, width: 21, height: 3.5), 0.5, hex(0xe3c08a), outline: false)
        rr(NSRect(x: r.minX + 12, y: r.maxY - 30, width: 18, height: 15), 2, hex(0xd4a46d))
        rr(NSRect(x: r.minX + 19, y: r.maxY - 30, width: 4, height: 15), 0.5, hex(0xe9cc98), outline: false)
    }

    func vSideTable(_ r: NSRect) {
        ov(NSRect(x: r.midX - 16, y: r.minY - 10, width: 32, height: 30), hex(0xfff3c8).withAlphaComponent(0.35), outline: false)
        rr(NSRect(x: r.minX + 3, y: r.maxY - 15, width: 18, height: 15), 3, hex(0x6b4423))
        rr(NSRect(x: r.minX, y: r.maxY - 19, width: 24, height: 5), 2, hex(0x8a5a2b))
        ln(pt(r.midX, r.minY + 9), pt(r.midX, r.maxY - 19), 2, hex(0x3a3a44))
        shape([pt(r.minX + 5, r.minY), pt(r.maxX - 5, r.minY), pt(r.maxX - 1, r.minY + 11), pt(r.minX + 1, r.minY + 11)], hex(0xf6e7b8))
    }

    func vTrash(_ r: NSRect) {
        shape([pt(r.minX, r.minY), pt(r.maxX, r.minY), pt(r.maxX - 2, r.maxY), pt(r.minX + 2, r.maxY)], hex(0x7d858f))
        ov(NSRect(x: r.minX + 3, y: r.minY - 3, width: 7, height: 6), hex(0xfdfcf8), lw: 1)
        ln(pt(r.minX + 1, r.minY + 1), pt(r.maxX - 1, r.minY + 1), 1.5, hex(0x5a616b))
    }
}

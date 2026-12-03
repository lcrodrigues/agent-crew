// Pincel de dois estilos: as mesmas formas saem em pixel art (rasterizadas numa grade de 3 pontos,
// sem suavizar) ou em vetor (lisas). Usado pelo Cytryn de patinete e pela rua da cidade.
import AppKit

/// Edição "Cytryn only": todo agente é o Cytryn de patinete e a janela vira uma rua.
var cytrynEdition = UserDefaults.standard.string(forKey: "edition") == "cytryn"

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

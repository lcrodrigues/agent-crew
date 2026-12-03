// Ícone da barra de menus: a cabeça do robô (antena, olhos e boca vazados), como imagem-modelo,
// para o macOS pintar de preto ou branco conforme o tema, como os ícones dos outros apps.
import AppKit

func menuBarIcon() -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
        guard let ctx = NSGraphicsContext.current else { return false }
        ctx.shouldAntialias = true
        NSColor.black.setFill()
        NSColor.black.setStroke()
        // antena
        let stem = NSBezierPath()
        stem.move(to: NSPoint(x: 9, y: 2.5)); stem.line(to: NSPoint(x: 9, y: 5))
        stem.lineWidth = 1.6; stem.stroke()
        NSBezierPath(ovalIn: NSRect(x: 7.2, y: 0.4, width: 3.6, height: 3.6)).fill()
        // orelhas e cabeça
        NSBezierPath(roundedRect: NSRect(x: 0.6, y: 8, width: 2, height: 5), xRadius: 0.8, yRadius: 0.8).fill()
        NSBezierPath(roundedRect: NSRect(x: 15.4, y: 8, width: 2, height: 5), xRadius: 0.8, yRadius: 0.8).fill()
        NSBezierPath(roundedRect: NSRect(x: 2.5, y: 4.8, width: 13, height: 12), xRadius: 3.4, yRadius: 3.4).fill()
        // olhos e boca vazados
        ctx.compositingOperation = .destinationOut
        NSBezierPath(roundedRect: NSRect(x: 5, y: 8.2, width: 3, height: 3.2), xRadius: 1, yRadius: 1).fill()
        NSBezierPath(roundedRect: NSRect(x: 10, y: 8.2, width: 3, height: 3.2), xRadius: 1, yRadius: 1).fill()
        NSBezierPath(roundedRect: NSRect(x: 6, y: 13.2, width: 6, height: 1.5), xRadius: 0.75, yRadius: 0.75).fill()
        ctx.compositingOperation = .sourceOver
        return true
    }
    image.isTemplate = true
    return image
}

/// Modo de teste: o ícone ampliado, sobre fundo claro e escuro.
func renderMenuIcon(to path: String) {
    let icon = menuBarIcon()
    let size = NSSize(width: 160, height: 80)
    let image = NSImage(size: size, flipped: false) { _ in
        NSColor(white: 0.92, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: 80, height: 80).fill()
        NSColor(white: 0.15, alpha: 1).setFill(); NSRect(x: 80, y: 0, width: 80, height: 80).fill()
        for (x, tint) in [(CGFloat(4), NSColor.black), (CGFloat(84), NSColor.white)] {
            let tinted = NSImage(size: NSSize(width: 72, height: 72), flipped: false) { r in
                icon.draw(in: r)
                tint.setFill(); r.fill(using: .sourceAtop)
                return true
            }
            tinted.draw(in: NSRect(x: x, y: 4, width: 72, height: 72))
        }
        return true
    }
    if let tiff = image.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
        try? out.write(to: URL(fileURLWithPath: path))
    }
}

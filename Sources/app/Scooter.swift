// O Cytryn no patinete elétrico: cabelo escuro, jaqueta puffer preta aberta sobre a camiseta
// (na cor do projeto, com o ícone), jeans claro, tênis branco, mochila e uma sacola pendurada no
// guidão. Trabalhando, ele está em movimento: rodas girando, linhas de velocidade, poeira e a
// jaqueta balançando. Esperando resposta, para com um pé no chão e o balão "?".
// Desenhado com o pincel de dois estilos (pixel art e vetor), na célula de 102 x 90 pontos.
import AppKit

private func sR(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect { NSRect(x: x, y: y, width: w, height: h) }
private func sP(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

/// `mirrored` vira o desenho para ele andar para a esquerda (o ícone e o balão continuam legíveis).
func drawScooterRider(at o: NSPoint, pixel: Bool, t tIn: Double, project: String, waiting: Bool, mirrored: Bool = false) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState()
    defer { ctx.restoreGraphicsState() }
    let move = NSAffineTransform(); move.translateX(by: o.x, yBy: o.y); move.concat()
    // espelha em volta do centro da célula (102 pontos de largura)
    func flip() { let f = NSAffineTransform(); f.translateX(by: 102, yBy: 0); f.scaleX(by: -1, yBy: 1); f.concat() }
    if mirrored { flip() }
    ctx.shouldAntialias = !pixel

    let t = pixel ? (tIn * 8).rounded(.down) / 8 : tIn
    let moving = !waiting
    let shirt = shirtColor(for: project)
    let jacket = hex(0x1d1f26), jacketHi = hex(0x33363f)
    let jeans = hex(0x8fb3d9), jeansDark = hex(0x6f93bb)
    let skin = hex(0xecc19f), skinShade = hex(0xd09d78), hair = hex(0x231a16)
    let silver = hex(0xc9d1d9), deckC = hex(0x3a3a44), tire = hex(0x1b1b22)
    // balanço do patinete na rua
    let b: CGFloat = moving ? (pixel ? CGFloat(Int(t * 8) % 2) * 1.5 : CGFloat(sin(t * 14)) * 0.8) : 0
    let lean: CGFloat = moving ? 3 : 0   // inclinado para a frente quando anda
    let u = b - 8   // tronco e cabeça mais altos: ele é comprido
    let d = Brush(pixel: pixel, outline: false)

    // sombra
    d.oval(sR(16, 84, 80, 5), NSColor.black.withAlphaComponent(0.16))

    // linhas de velocidade e poeira atrás
    if moving {
        for i in 0..<4 {
            let y = 30 + CGFloat(i) * 12
            let len = 10 + CGFloat((i * 7) % 9)
            let shift = CGFloat((t * 70 + Double(i) * 17).truncatingRemainder(dividingBy: 24))
            d.line(sP(22 - shift, y), sP(22 - shift - len, y), 1.5, NSColor.white.withAlphaComponent(0.75 - CGFloat(i) * 0.12))
        }
        for i in 0..<3 {
            let ph = CGFloat((t * 2.2 + Double(i) / 3).truncatingRemainder(dividingBy: 1))
            let r = 2 + ph * 4
            d.oval(sR(24 - ph * 16 - r, 80 - ph * 6 - r, 2 * r, 2 * r), hex(0xd9cfc0).withAlphaComponent(0.55 * (1 - ph)))
        }
    }

    // a sacola balança presa no guidão
    let swing: CGFloat = moving ? (pixel ? CGFloat(Int(t * 4) % 2) * 1.5 : CGFloat(sin(t * 6)) * 1.5) : 0

    for outline in [true, false] {
        let k = Brush(pixel: pixel, outline: outline)
        // patinete: rodas, base, coluna e guidão
        k.oval(sR(22, 73, 13, 13), tire)
        k.oval(sR(74, 73, 13, 13), tire)
        k.box(sR(26, 75, 56, 6), 2, deckC)
        k.line(sP(80, 79), sP(74, 35 + b), 4, silver)
        k.line(sP(67, 35 + b), sP(80, 33 + b), 3.5, tire)
        // sacola branca
        k.box(sR(65 + swing, 47 + b, 13, 15), 2, hex(0xf4f4f2))
        // mochila nas costas
        k.box(sR(28 - lean, 31 + u, 13, 24), 4, hex(0x2a2d35))
        // pernas de jeans sobre a base
        if waiting {
            k.line(sP(47, 50), sP(36, 84), 8, jeans)          // pé de trás no chão
            k.box(sR(30, 82, 13, 5), 2, hex(0xf2f2ee))
        } else {
            k.line(sP(47, 50 + b), sP(42, 74), 8, jeans)
            k.box(sR(36, 72, 14, 5), 2, hex(0xf2f2ee))
        }
        k.line(sP(53, 50 + b), sP(58, 74), 8, jeansDark)
        k.box(sR(54, 72, 14, 5), 2, hex(0xf2f2ee))
        // jaqueta puffer
        k.poly([sP(36 - lean, 31 + u), sP(58, 29 + u), sP(63 + lean, 57 + u), sP(38, 59 + u)], jacket)
        // braço até o guidão
        k.line(sP(55, 36 + u), sP(63, 42 + b), 8, jacket)
        k.line(sP(63, 42 + b), sP(69, 36 + b), 7, jacket)
        k.oval(sR(66, 31 + b, 7, 7), skin)
        // pescoço e cabeça
        k.box(sR(49 + lean, 25 + u, 8, 7), 2, skinShade)
        k.oval(sR(46 + lean, 7 + u, 23, 22), skin)
        k.poly([sP(45 + lean, 18 + u), sP(48 + lean, 7 + u), sP(58 + lean, 4 + u), sP(68 + lean, 8 + u),
                sP(66 + lean, 13 + u), sP(55 + lean, 12 + u), sP(51 + lean, 22 + u)], hair)
    }

    // detalhes sem contorno
    // rodas girando
    let spin = moving ? t * 16 : 0
    for cx in [28.5, 80.5] {
        d.oval(sR(CGFloat(cx) - 2.5, 77, 5, 5), silver)
        d.line(sP(CGFloat(cx), 79.5), sP(CGFloat(cx) + CGFloat(cos(spin)) * 5, 79.5 + CGFloat(sin(spin)) * 5), 1, hex(0x6f7782))
    }
    d.box(sR(28, 75.5, 50, 1.5), 0, hex(0x5a5f69))
    d.box(sR(77, 60, 3, 4), 0, hex(0xe03a4a))                                   // luz da coluna
    // alças e listra da sacola
    d.line(sP(68 + swing, 47 + b), sP(72 + swing, 39 + b), 1, hex(0x9aa3ad))
    d.line(sP(75 + swing, 47 + b), sP(72 + swing, 39 + b), 1, hex(0x9aa3ad))
    d.box(sR(67 + swing, 53 + b, 9, 2), 0, hex(0x5a6fd6))
    // gomos da jaqueta
    for i in 0..<4 {
        let y = 35 + CGFloat(i) * 6 + u
        d.line(sP(39 - lean + CGFloat(i) * 0.5, y), sP(49, y - 0.5), 1, jacketHi)
    }
    // camiseta na cor do projeto, aparecendo na jaqueta aberta, com o ícone
    d.poly([sP(50, 31 + u), sP(57, 30 + u), sP(61 + lean, 54 + u), sP(53, 56 + u)], shirt)
    if mirrored {
        ctx.saveGraphicsState(); flip()
        drawEmblem(project, in: sR(102 - 51.5 - 9, 36 + u, 9, 9), on: shirt)
        ctx.restoreGraphicsState()
    } else {
        drawEmblem(project, in: sR(51.5, 36 + u, 9, 9), on: shirt)
    }
    // ponta da jaqueta batendo no vento
    if moving {
        let flap = pixel ? CGFloat(Int(t * 8) % 2) * 3 : CGFloat(sin(t * 18)) * 2.5
        d.poly([sP(37 - lean, 50 + u), sP(30 - lean, 52 + u + flap), sP(38, 58 + u)], jacket)
    }
    // rosto de perfil, sério e concentrado
    d.box(sR(61 + lean, 16 + u, 3, 2.4), 0, lineDark)
    d.line(sP(59 + lean, 13.5 + u), sP(65 + lean, 14 + u), 1.6, hair)
    d.oval(sR(66 + lean, 18 + u, 4.5, 5), skinShade)
    d.box(sR(61 + lean, 24 + u, 4, 1.2), 0, hex(0x8a4a3a))
    d.oval(sR(50 + lean, 16 + u, 4, 5), skinShade)                               // orelha

    if waiting {
        if mirrored { flip() }   // desfaz o espelho para o "?" não sair ao contrário
        waitBalloon(pixel: pixel, at: sP(mirrored ? 102 - 58 : 58, -30), t: tIn)
    }
}

/// Modo de teste: o Cytryn andando, parado e indo para a esquerda, nos dois estilos.
func renderScooter(to path: String, t: Double) {
    let cell = NSSize(width: 120, height: 140)
    let cases: [(Bool, Bool, Bool)] = [(true, false, false), (true, true, false), (true, false, true),
                                       (false, false, false), (false, true, false), (false, false, true), (false, true, true)]
    let size = NSSize(width: cell.width * CGFloat(cases.count), height: cell.height)
    let image = NSImage(size: size, flipped: true) { _ in
        hex(0xe4e4e4).setFill(); NSRect(origin: .zero, size: size).fill()
        for (i, c) in cases.enumerated() {
            drawScooterRider(at: NSPoint(x: CGFloat(i) * cell.width + 8, y: 44), pixel: c.0, t: t, project: i % 2 == 0 ? "Acme" : "Globex",
                             waiting: c.1, mirrored: c.2)
        }
        return true
    }
    if let tiff = image.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
        try? out.write(to: URL(fileURLWithPath: path))
    }
}

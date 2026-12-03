// Personagens em pixel art, desenhados com retângulos numa grade de 34 x 30.
import AppKit

let gridW = 34
let gridH = 30
let pixel: CGFloat = 3
let cellW = CGFloat(gridW) * pixel
let cellH = CGFloat(gridH) * pixel

func hex(_ v: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
            blue: CGFloat(v & 0xff) / 255, alpha: 1)
}

/// Cores do design system de cada projeto, em ~/.agent-crew/colors.json ({"Projeto": "#rrggbb"}).
/// O arquivo é relido quando muda. Projeto sem cor cadastrada ganha uma cor fixa derivada do nome.
private var colorTable: [String: NSColor] = [:]
private var colorTableStamp: Date?

private func loadColorTable() {
    let path = NSHomeDirectory() + "/.agent-crew/colors.json"
    let stamp = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    guard stamp != colorTableStamp else { return }
    colorTableStamp = stamp
    colorTable = [:]
    guard let data = FileManager.default.contents(atPath: path),
          let raw = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
    for (name, value) in raw {
        guard let text = value as? String, let v = UInt32(text.replacingOccurrences(of: "#", with: ""), radix: 16) else { continue }
        colorTable[name.lowercased()] = hex(v)
    }
}

/// Cor de fundo de um ícone: a cor mais comum num anel perto da borda, já dentro de cantos
/// arredondados ou de margens transparentes. Nil se o anel for quase todo transparente.
private var iconBackgroundCache: [ObjectIdentifier: NSColor?] = [:]

func iconBackground(_ image: NSImage) -> NSColor? {
    if let cached = iconBackgroundCache[ObjectIdentifier(image)] { return cached }
    let n = 32
    var px = [UInt8](repeating: 0, count: n * n * 4)
    var result: NSColor?
    if let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
       let ctx = CGContext(data: &px, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
        var votes: [Int: (count: Int, r: Int, g: Int, b: Int)] = [:]
        for inset in [4, 5, 6] {
            for i in inset..<(n - inset) {
                for (x, y) in [(i, inset), (i, n - 1 - inset), (inset, i), (n - 1 - inset, i)] {
                    let o = (y * n + x) * 4
                    guard px[o + 3] > 235 else { continue }
                    let r = Int(px[o]), g = Int(px[o + 1]), b = Int(px[o + 2])
                    let key = (r / 24) << 16 | (g / 24) << 8 | (b / 24)
                    let v = votes[key] ?? (0, 0, 0, 0)
                    votes[key] = (v.count + 1, v.r + r, v.g + g, v.b + b)
                }
            }
        }
        if let best = votes.values.max(by: { $0.count < $1.count }), best.count >= 20 {
            let c = CGFloat(best.count) * 255
            result = NSColor(srgbRed: CGFloat(best.r) / c, green: CGFloat(best.g) / c, blue: CGFloat(best.b) / c, alpha: 1)
        }
    }
    iconBackgroundCache[ObjectIdentifier(image)] = result
    return result
}

/// Cor da camisa: o fundo do ícone do projeto; sem ícone, a cor de ~/.agent-crew/colors.json;
/// sem nenhum dos dois, uma cor fixa derivada do nome.
func shirtColor(for project: String) -> NSColor {
    if let icon = projectIcon(project), let bg = iconBackground(icon) { return bg }
    loadColorTable()
    if let c = colorTable[project.lowercased()] { return c }
    var h: UInt32 = 5381
    for b in project.utf8 { h = (h &* 33) ^ UInt32(b) }
    return NSColor(hue: CGFloat(h % 360) / 360, saturation: 0.62, brightness: 0.62, alpha: 1)
}

/// Texto claro em camisa escura e escuro em camisa clara.
func inkColor(on c: NSColor) -> NSColor {
    let lum = 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent
    return lum > 0.62 ? hex(0x1b1b22) : .white
}

/// Junta os retângulos e desenha primeiro um contorno escuro, depois as cores.
final class Canvas {
    private var rects: [(NSRect, NSColor, Bool)] = []
    let origin: NSPoint
    init(origin: NSPoint) { self.origin = origin }

    func r(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: NSColor, outline: Bool = true) {
        guard w > 0, h > 0 else { return }
        rects.append((NSRect(x: origin.x + CGFloat(x) * pixel, y: origin.y + CGFloat(y) * pixel,
                             width: CGFloat(w) * pixel, height: CGFloat(h) * pixel), c, outline))
    }

    func flush() {
        hex(0x1b1b22).setFill()
        for (rect, _, outline) in rects where outline { rect.insetBy(dx: -pixel / 2, dy: -pixel / 2).fill() }
        for (rect, color, _) in rects { color.setFill(); rect.fill() }
        rects.removeAll()
    }
}

enum Character: Int, CaseIterable {
    case robot, wizard, blacksmith, cook, gambler, weaver, painter, miner, scooter

    var label: String {
        switch self {
        case .robot: return "robô"
        case .wizard: return "mago"
        case .blacksmith: return "ferreiro"
        case .cook: return "cozinheiro"
        case .gambler: return "idoso no caça-níquel"
        case .weaver: return "Penélope no tear"
        case .painter: return "pintor"
        case .miner: return "mineiro"
        case .scooter: return "Cytryn de patinete"
        }
    }
}

/// Retângulo do emblema no peito (ícone ou inicial do projeto), em pontos.
func shirtRect(origin: NSPoint, bob: Int) -> NSRect {
    NSRect(x: origin.x + 8 * pixel, y: origin.y + CGFloat(15 + bob) * pixel, width: 8 * pixel, height: 8 * pixel)
}

/// Ícones em ~/.agent-crew/icons/<Projeto>.png, relidos quando a pasta muda.
private var iconCache: [String: NSImage] = [:]
private var iconStamp: Date?

func projectIcon(_ project: String) -> NSImage? {
    let dir = NSHomeDirectory() + "/.agent-crew/icons"
    let fm = FileManager.default
    let stamp = (try? fm.attributesOfItem(atPath: dir))?[.modificationDate] as? Date
    if stamp != iconStamp {
        iconStamp = stamp
        iconCache = [:]
        for name in (try? fm.contentsOfDirectory(atPath: dir)) ?? [] {
            let ext = (name as NSString).pathExtension.lowercased()
            guard ["png", "jpg", "jpeg", "svg", "icns", "pdf"].contains(ext),
                  let image = NSImage(contentsOfFile: dir + "/" + name) else { continue }
            iconCache[(name as NSString).deletingPathExtension.lowercased()] = image
        }
    }
    return iconCache[project.lowercased()]
}

/// Emblema no peito: o ícone do projeto num quadrado arredondado, ou a inicial se não houver ícone.
func drawEmblem(_ project: String, in rect: NSRect, on shirt: NSColor) {
    guard let ctx = NSGraphicsContext.current else { return }
    ctx.saveGraphicsState()
    defer { ctx.restoreGraphicsState() }
    ctx.shouldAntialias = true
    if let icon = projectIcon(project) {
        ctx.imageInterpolation = .high
        if iconBackground(icon) != nil {
            // camisa da cor do fundo: o logo parece estampado. Amplia um pouco para cortar
            // os cantos arredondados e as margens do ícone.
            NSBezierPath(rect: rect).addClip()
            icon.draw(in: rect.insetBy(dx: -rect.width * 0.14, dy: -rect.height * 0.14), from: .zero,
                      operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        } else {
            // ícone sem fundo definido: vai num quadrado branco com contorno
            hex(0x1b1b22).setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: -1.5, dy: -1.5), xRadius: 5, yRadius: 5).fill()
            NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).addClip()
            NSColor.white.setFill(); rect.fill()
            icon.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        return
    }
    let initial = String(project.first(where: { $0.isLetter || $0.isNumber }) ?? "?").uppercased()
    let ink = inkColor(on: shirt)
    let shadow = NSShadow()
    shadow.shadowColor = (ink == .white ? NSColor.black : NSColor.white).withAlphaComponent(0.55)
    shadow.shadowOffset = NSSize(width: 0, height: -1)
    let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 19, weight: .black), .foregroundColor: ink, .shadow: shadow]
    let size = (initial as NSString).size(withAttributes: attrs)
    (initial as NSString).draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2), withAttributes: attrs)
}

private let dark = hex(0x1b1b22)
private let wood = hex(0x8a5a2b)
private let steel = hex(0x9aa3ad)
private let iron = hex(0x4a4f57)

private func body(_ c: Canvas, bob: Int, frame: Int, skin: NSColor, shirt: NSColor, eyes: NSColor) {
    let pants = hex(0x2f3a55)
    c.r(7, 24, 3, 4, pants); c.r(13, 24, 3, 4, pants)
    c.r(6, 28, 4, 1, dark); c.r(13, 28, 4, 1, dark)
    c.r(6, 14 + bob, 12, 10, shirt)
    c.r(18, 14 + bob, 2, 4, shirt)    // ombro direito, liga o braço de trabalho
    c.r(4, 15 + bob, 2, 6, shirt)
    c.r(4, 21 + bob, 2, 2, skin)
    c.r(6, 4 + bob, 11, 10, skin)
    let blink = frame % 34 < 2
    c.r(9, 8 + bob + (blink ? 1 : 0), 2, blink ? 1 : 2, eyes, outline: false)
    c.r(13, 8 + bob + (blink ? 1 : 0), 2, blink ? 1 : 2, eyes, outline: false)
}

func drawCharacter(_ who: Character, origin: NSPoint, frame: Int, shirt: NSColor, waiting: Bool = false) -> Int {
    let c = Canvas(origin: origin)
    // Esperando resposta: o trabalho para (quadro fixo), o boneco respira devagar e ganha um balão "?".
    let f = waiting ? 2 : frame
    let bob = waiting ? (frame / 10) % 2 : (frame / 4) % 2
    let skin = hex(0xf0c39a)

    switch who {
    case .robot:
        let metal = hex(0xc9d1d9)
        c.r(11, 1 + bob, 1, 3, iron)
        c.r(10, bob, 3, 2, f % 8 < 4 ? hex(0xff4d5e) : hex(0x8a2030))
        body(c, bob: bob, frame: frame, skin: metal, shirt: shirt, eyes: hex(0x18c8e8))
        c.r(5, 7 + bob, 1, 3, iron); c.r(17, 7 + bob, 1, 3, iron)
        c.r(9, 11 + bob, 6, 1, iron, outline: false)
        // mesa e notebook
        c.r(22, 22, 12, 1, wood); c.r(23, 23, 1, 6, wood); c.r(32, 23, 1, 6, wood)
        c.r(24, 21, 9, 1, steel)
        c.r(26, 12, 8, 9, iron); c.r(27, 13, 6, 7, hex(0x0f1b2d), outline: false)
        for i in 0..<3 {
            let w = (f / 2 + i * 3) % 5 + 1
            c.r(27, 14 + i * 2, w, 1, hex(0x5dea8a), outline: false)
        }
        // braço digitando
        c.r(20, 17 + bob, 3, 2, shirt)
        c.r(23, 18 + (f % 2), 2, 2, metal)

    case .wizard:
        let purple = hex(0x6b3fb5)
        body(c, bob: bob, frame: frame, skin: skin, shirt: shirt, eyes: dark)
        c.r(4, 4 + bob, 15, 2, purple); c.r(7, 2 + bob, 9, 2, purple); c.r(9, bob, 5, 2, purple)
        c.r(11, 2 + bob, 2, 1, hex(0xffd84a), outline: false)
        c.r(6, 11 + bob, 11, 3, hex(0xf2f2f2)); c.r(8, 14 + bob, 7, 2, hex(0xf2f2f2))
        // cajado
        let lift = [0, -1, -2, -1][(f / 2) % 4]
        c.r(24, 8 + lift, 1, 21 - lift, wood)
        c.r(23, 5 + lift, 3, 3, f % 4 < 2 ? hex(0x4be3ff) : hex(0xff6bd6))
        c.r(20, 16 + bob, 3, 2, shirt)
        c.r(23, 16 + bob, 2, 2, skin)
        // faíscas de magia
        let spots = [(27, 12), (30, 16), (32, 9), (28, 20), (31, 4), (26, 3)]
        let tones = [hex(0xffd84a), hex(0xff6bd6), hex(0x4be3ff)]
        for (i, s) in spots.enumerated() {
            let phase = (f + i * 3) % 9
            guard phase < 5 else { continue }
            let y = s.1 - phase
            guard y >= 0 else { continue }
            c.r(s.0, y, 1, 1, tones[i % 3], outline: false)
            if phase == 2 {
                c.r(s.0 - 1, y, 3, 1, tones[i % 3], outline: false)
                c.r(s.0, y - 1 < 0 ? 0 : y - 1, 1, 3, tones[i % 3], outline: false)
            }
        }

    case .blacksmith:
        body(c, bob: bob, frame: frame, skin: skin, shirt: shirt, eyes: dark)
        c.r(6, 4 + bob, 11, 2, hex(0xc0392b))
        c.r(6, 11 + bob, 11, 3, hex(0x6b4423))
        // bigorna e metal quente
        c.r(22, 21, 12, 2, iron); c.r(26, 23, 4, 3, iron); c.r(24, 26, 8, 3, iron)
        c.r(26, 20, 6, 1, f % 4 < 2 ? hex(0xff8a1f) : hex(0xffc04a), outline: false)
        // martelo: sobe, desce, bate
        switch f % 6 {
        case 0, 1:
            c.r(20, 12 + bob, 2, 4, shirt); c.r(20, 10 + bob, 2, 2, skin)
            c.r(21, 5, 1, 6, wood); c.r(19, 3, 6, 3, steel)
        case 2, 5:
            c.r(20, 15 + bob, 3, 2, shirt); c.r(23, 14, 2, 2, skin)
            c.r(25, 11, 1, 4, wood); c.r(24, 8, 5, 3, steel)
        default:
            c.r(20, 16 + bob, 3, 2, shirt); c.r(23, 17, 2, 2, skin)
            c.r(25, 17, 3, 1, wood); c.r(28, 15, 3, 5, steel)
            if f % 6 == 3 {
                for (x, y) in [(25, 15), (32, 13), (33, 17), (29, 11), (23, 19)] {
                    c.r(x, y, 1, 1, hex(0xffe066), outline: false)
                }
            } else {
                for (x, y) in [(24, 13), (33, 11), (30, 8)] { c.r(x, y, 1, 1, hex(0xff8a1f), outline: false) }
            }
        }

    case .cook:
        body(c, bob: bob, frame: frame, skin: skin, shirt: shirt, eyes: dark)
        c.r(5, bob, 13, 3, hex(0xfafafa)); c.r(7, 3 + bob, 9, 2, hex(0xfafafa))
        c.r(10, 11 + bob, 4, 1, hex(0x9b3b3b), outline: false)
        // caldeirão
        c.r(23, 19, 10, 9, iron); c.r(22, 18, 12, 2, steel)
        c.r(24, 28, 2, 1, iron); c.r(30, 28, 2, 1, iron)
        c.r(24, 19, 8, 1, hex(0x58c96a), outline: false)
        for i in 0..<3 {
            let phase = (f + i * 4) % 9
            guard phase < 7 else { continue }
            c.r(25 + i * 3, 16 - phase, phase % 3 == 0 ? 2 : 1, phase % 3 == 0 ? 2 : 1, hex(0x9bf0a8), outline: false)
        }
        // colher mexendo
        let sx = 26 + [0, 1, 2, 3, 2, 1][f % 6]
        c.r(sx, 12, 1, 7, wood)
        c.r(20, 14 + bob, sx - 21, 2, shirt)
        c.r(sx - 1, 13, 2, 2, skin)

    case .gambler:
        let grey = hex(0xd9d9de)
        body(c, bob: bob, frame: frame, skin: skin, shirt: shirt, eyes: dark)
        // careca com cabelo branco nas laterais, bigode e óculos
        c.r(5, 6 + bob, 1, 5, grey); c.r(17, 6 + bob, 1, 5, grey)
        c.r(9, 11 + bob, 6, 1, grey, outline: false)
        let rim = hex(0xb8892b)
        for x in [8, 11, 12, 15] { c.r(x, 7 + bob, 1, 4, rim, outline: false) }
        c.r(8, 7 + bob, 8, 1, rim, outline: false); c.r(8, 10 + bob, 8, 1, rim, outline: false)
        c.r(7, 8 + bob, 1, 1, rim, outline: false); c.r(16, 8 + bob, 1, 1, rim, outline: false)
        // caça-níquel
        let jackpot = !waiting && f % 32 >= 24
        let gold = hex(0xffd84a)
        c.r(23, 8, 10, 21, hex(0xb3202a))
        c.r(24, 5, 8, 3, jackpot && f % 2 == 0 ? hex(0xfff3b0) : gold)
        c.r(24, 11, 8, 5, hex(0xf4f4f4))
        let symbols = [hex(0xe03a4a), gold, hex(0x3fae5a), hex(0x7a4fd0)]
        for i in 0..<3 {
            let tone = jackpot ? gold : symbols[(f + i * 3 + (f / 3) * i) % 4]
            c.r(24 + i * 3, 12, 2, 3, tone, outline: false)
        }
        c.r(24, 22, 8, 3, dark, outline: false)
        if jackpot {
            for i in 0..<4 { c.r(24 + i * 2, 20 + (f + i) % 4, 1, 1, gold, outline: false) }
            c.r(25, 24, 6, 1, gold, outline: false)
        }
        // alavanca: puxa e solta
        let ky = [10, 10, 10, 13, 16, 16, 13, 10][f % 8]
        c.r(22, ky + 2, 1, max(19 - ky - 2, 1), steel)
        c.r(21, ky, 2, 2, gold)
        c.r(20, min(15 + bob, ky + 1), 1, abs(15 + bob - (ky + 1)) + 2, shirt)
        c.r(20, ky + 1, 1, 1, skin)

    case .weaver:
        // Penélope tecendo a mortalha de Laerte num tear vertical; o tecido cresce e depois é desfeito.
        let hair = hex(0x3a2418)
        let gold = hex(0xffd84a)
        c.r(5, 7 + bob, 1, 10, hair); c.r(17, 7 + bob, 1, 10, hair)
        body(c, bob: bob, frame: frame, skin: skin, shirt: shirt, eyes: dark)
        c.r(5, 3 + bob, 13, 3, hair)
        c.r(6, 6 + bob, 11, 1, gold, outline: false)
        c.r(10, 11 + bob, 3, 1, hex(0xb5435a), outline: false)
        // tear: traves, urdidura e pesos
        c.r(23, 4, 1, 25, wood); c.r(33, 4, 1, 25, wood); c.r(22, 3, 13, 2, wood)
        let cycle = (f / 5) % 16
        let woven = cycle < 13 ? 2 + cycle : max(2, 14 - (cycle - 12) * 4)   // de noite ela desfaz
        for (i, x) in [25, 27, 29, 31].enumerated() {
            c.r(x, 5, 1, 19, hex(0xe8e0cc), outline: false)
            c.r(x, 24 + (f / 3 + i) % 2, 1, 2, hex(0x8a8f99))
        }
        c.r(24, 5, 9, woven, hex(0x7d4fb0), outline: false)
        for y in stride(from: 6, to: 5 + woven, by: 3) { c.r(24, y, 9, 1, gold, outline: false) }
        // lançadeira indo e voltando na linha do tecido
        let fell = 5 + woven
        let sx = 24 + [0, 2, 4, 6, 7, 6, 4, 2][f % 8]
        c.r(sx, fell, 2, 1, hex(0xfff7d6))
        let hy = min(fell, 20)
        c.r(20, min(hy, 14 + bob), 2, abs(14 + bob - hy) + 2, shirt)
        c.r(22, hy, 2, 2, skin)

    case .painter:
        body(c, bob: bob, frame: frame, skin: skin, shirt: shirt, eyes: dark)
        c.r(5, 3 + bob, 12, 2, hex(0xc0392b)); c.r(7, 2 + bob, 9, 1, hex(0xc0392b)); c.r(15, 1 + bob, 1, 1, hex(0xc0392b))
        c.r(9, 11 + bob, 6, 1, hex(0x3a2418), outline: false)
        // cavalete e tela
        c.r(24, 19, 1, 10, wood); c.r(32, 19, 1, 10, wood); c.r(28, 6, 1, 3, wood)
        c.r(23, 8, 11, 12, hex(0xf7f3e8))
        let strokes: [(Int, Int, Int, UInt32)] = [(24, 17, 9, 0x3fae5a), (24, 16, 6, 0x3fae5a), (24, 9, 9, 0x6bb8f0),
                                                  (24, 10, 9, 0x6bb8f0), (29, 10, 3, 0xffd84a), (29, 11, 3, 0xffd84a),
                                                  (25, 13, 3, 0xb3202a), (25, 14, 3, 0xb3202a), (26, 12, 1, 0xb3202a)]
        let done = (f / 3) % (strokes.count + 3)
        for st in strokes.prefix(done) { c.r(st.0, st.1, st.2, 1, hex(st.3), outline: false) }
        // pincel
        let current = strokes[min(done, strokes.count - 1)]
        let bx = current.0 + [0, 1, 2, 1][f % 4]
        let by = current.1
        c.r(23, by, max(bx - 23, 1), 1, wood, outline: false)
        c.r(bx, by, 1, 1, hex(current.3), outline: false)
        c.r(20, min(by, 15 + bob), 1, abs(15 + bob - by) + 2, shirt)
        c.r(21, by, 2, 2, skin)

    case .miner:
        body(c, bob: bob, frame: frame, skin: skin, shirt: shirt, eyes: dark)
        c.r(5, 2 + bob, 13, 3, hex(0xf2b61f)); c.r(4, 5 + bob, 15, 1, hex(0xf2b61f))
        c.r(10, 2 + bob, 3, 2, f % 6 < 3 ? hex(0xfffbe0) : hex(0xffe98a), outline: false)
        c.r(7, 11 + bob, 9, 2, hex(0x4a3a2c))
        // rocha com cristais
        let stone = hex(0x7d7f86)
        c.r(23, 20, 11, 9, stone); c.r(25, 18, 7, 2, stone)
        c.r(26, 23, 2, 2, hex(0x4be3ff), outline: false); c.r(30, 21, 1, 2, hex(0x4be3ff), outline: false)
        c.r(24, 26, 3, 1, hex(0x5f6168), outline: false); c.r(29, 25, 4, 1, hex(0x5f6168), outline: false)
        // picareta: sobe, desce, bate
        switch f % 6 {
        case 0, 1:
            c.r(20, 12 + bob, 2, 4, shirt); c.r(20, 10 + bob, 2, 2, skin)
            c.r(21, 4, 1, 7, wood); c.r(18, 3, 7, 1, steel); c.r(18, 4, 1, 1, steel); c.r(24, 4, 1, 1, steel)
        case 2, 5:
            c.r(20, 15 + bob, 3, 2, shirt); c.r(23, 14, 2, 2, skin)
            c.r(25, 10, 1, 5, wood); c.r(23, 9, 6, 1, steel); c.r(28, 10, 1, 1, steel)
        default:
            c.r(20, 16 + bob, 3, 2, shirt); c.r(23, 16, 2, 2, skin)
            c.r(25, 16, 4, 1, wood); c.r(28, 13, 1, 6, steel); c.r(27, 18, 1, 1, steel)
            let chip = f % 6 == 3 ? stone : hex(0x4be3ff)
            for (x, y) in f % 6 == 3 ? [(25, 14), (31, 14), (33, 16), (30, 11)] : [(24, 11), (33, 12), (31, 8)] {
                c.r(x, y, 1, 1, chip, outline: false)
            }
        }
    case .scooter:
        break
    }
    if who == .scooter { return bob }   // desenhado à parte, em Scooter.swift
    if waiting {
        let b = [0, -1, -2, -1][(frame / 2) % 4]
        let ink = hex(0xd6246e)
        c.r(8, -10 + b, 9, 8, hex(0xfff7d6)); c.r(11, -2 + b, 2, 1, hex(0xfff7d6))
        c.r(11, -9 + b, 3, 1, ink, outline: false); c.r(13, -8 + b, 1, 1, ink, outline: false)
        c.r(12, -7 + b, 2, 1, ink, outline: false); c.r(12, -6 + b, 1, 1, ink, outline: false)
        c.r(12, -4 + b, 1, 1, ink, outline: false)
    }
    c.flush()
    return bob
}

func drawShirtName(_ name: String, in rect: NSRect, on shirt: NSColor) {
    let ink = inkColor(on: shirt)
    let box = rect.insetBy(dx: 1, dy: 0)
    var size: CGFloat = 10.5
    var text = name
    func attrs() -> [NSAttributedString.Key: Any] {
        let shadow = NSShadow()
        shadow.shadowColor = (ink == .white ? NSColor.black : NSColor.white).withAlphaComponent(0.55)
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        return [.font: NSFont.systemFont(ofSize: size, weight: .heavy, width: .condensed),
                .foregroundColor: ink, .shadow: shadow]
    }
    while size > 6.5, (text as NSString).size(withAttributes: attrs()).width > box.width { size -= 0.5 }
    while text.count > 3, (text as NSString).size(withAttributes: attrs()).width > box.width {
        text = String(text.dropLast(2)) + "…"
    }
    let measured = (text as NSString).size(withAttributes: attrs())
    (text as NSString).draw(at: NSPoint(x: box.midX - measured.width / 2, y: box.midY - measured.height / 2 + 3),
                            withAttributes: attrs())
}

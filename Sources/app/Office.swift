// Escritório em pixel art do modo janela, em vista um pouco aérea: uma parede alta no fundo,
// chão de tábuas visto de cima e bancadas de trabalho em pé (compridas de cima para baixo),
// espalhadas e sem dono. Cada agente que começa a trabalhar ocupa uma bancada livre: fica de pé
// do lado esquerdo dela, e o cenário dele (pedra, bigorna, caldeirão…) fica apoiado no tampo.
// O projeto se reconhece pela camisa do boneco.
import AppKit

let P: CGFloat = 3

let buddyScale: CGFloat = 2.0 / 3          // bonecos menores no escritório
let benchW: CGFloat = 33
let benchTopH: CGFloat = 66
let benchFrontH: CGFloat = 9
let legH: CGFloat = 9
let blockW: CGFloat = 120          // largura de um posto: boneco + bancada + folga
let blockH: CGFloat = 150          // altura de um posto: cabeça + bancada + folga
let headRoom: CGFloat = 51         // espaço acima do tampo para a cabeça e o balão
let wallH: CGFloat = 150
let minBenches = 6                 // o escritório sempre tem pelo menos estas bancadas
let maxZoom: CGFloat = 2.5

func fill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: NSColor) {
    c.setFill(); NSRect(x: x, y: y, width: w, height: h).fill()
}

func snap(_ v: CGFloat) -> CGFloat { (v / P).rounded(.down) * P }

/// Deslocamento fixo de cada bancada, para não ficarem todas alinhadas.
func jitter(_ i: Int) -> (dx: CGFloat, dy: CGFloat) {
    var h: UInt32 = UInt32(truncatingIfNeeded: i &* 2654435761) ^ 0x9e3779b9
    h ^= h >> 15; h = h &* 2246822519; h ^= h >> 13
    let dx = CGFloat(Int(h % 9) - 4) * P            // -12 a +12
    let dy = CGFloat(Int((h >> 8) % 7) - 3) * P     // -9 a +9
    return (dx, dy)
}

final class StageView: NSView {
    /// Quantos agentes precisam de bancada. Se passar do que cabe, o escritório diminui o zoom.
    var needed = 0 { didSet { if needed != oldValue { updateZoom() } } }
    var paused = false
    var tick = 0
    /// Lugares com alguém jogando (no cassino, os outros mostram o jogo parado).
    var occupiedDesks: Set<Int> = [] { didSet { if occupiedDesks != oldValue && casinoEdition { invalidate() } } }
    private var cache: NSImage?
    private var cacheSize = NSSize.zero
    private var cacheVector = false
    private var cacheCasino = false
    private var cacheCytryn = false
    private var cacheScale: CGFloat = 0
    private(set) var zoom: CGFloat = 1
    private(set) var cols = 1
    private(set) var rows = 1

    override init(frame: NSRect) {
        super.init(frame: frame)
        updateZoom()
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    func invalidate() { cache = nil; needsDisplay = true }

    func addBuddy(_ v: NSView) { addSubview(v) }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateZoom()
    }

    /// Só as bancadas necessárias (no mínimo 6), na grade que deixa tudo maior na janela.
    func updateZoom() {
        let n = max(needed, minBenches)
        let options = (1...n).map { c -> (z: CGFloat, cols: Int) in
            let r = (n + c - 1) / c
            return (min(frame.width / (CGFloat(c) * blockW + 24), frame.height / (wallH + CGFloat(r) * blockH + 24)), c)
        }
        let top = options.map(\.z).max() ?? 1
        // entre as grades quase tão grandes quanto a melhor, prefere a com mais fileiras: ocupa o chão
        let best = options.filter { $0.z >= top * 0.85 }.min { $0.cols < $1.cols } ?? (top, n)
        zoom = max(1, min(maxZoom, (best.z * 4).rounded(.down) / 4))
        setBoundsSize(NSSize(width: frame.width / zoom, height: frame.height / zoom))
        cols = best.cols
        rows = (n + cols - 1) / cols
        count = n
        invalidate()
    }

    // MARK: layout

    private(set) var count = minBenches
    var deskCount: Int { count }

    /// Tampo de cada bancada, visto de cima.
    var benches: [NSRect] {
        let freeY = max(0, bounds.height - wallH - CGFloat(rows) * blockH)
        let gapY = freeY / CGFloat(rows + 1)
        return (0..<count).map { i in
            let row = i / cols, col = i % cols
            let inRow = min(cols, count - row * cols)
            let freeX = max(0, bounds.width - CGFloat(inRow) * blockW)
            let gapX = freeX / CGFloat(inRow + 1)
            let j = jitter(i)
            // a bancada fica à direita do posto; à esquerda, o boneco
            let x = snap(gapX + CGFloat(col) * (blockW + gapX) + 48) + j.dx
            let y = snap(wallH + gapY + CGFloat(row) * (blockH + gapY) + headRoom) + j.dy
            return NSRect(x: x, y: y, width: benchW, height: benchTopH)
        }
    }

    /// Pé do boneco na bancada i (centro da base da célula, coordenadas do palco). O boneco fica
    /// de pé do lado esquerdo; as colunas do cenário (20 em diante) caem sobre o tampo, e o pé dele
    /// pisa no meio do comprimento da bancada.
    func foot(desk i: Int) -> NSPoint {
        let list = benches
        guard list.indices.contains(i) else { return NSPoint(x: bounds.midX, y: bounds.height - 6) }
        let top = list[i]
        let cellLeft = top.minX + 2 - 20 * 3 * buddyScale
        return NSPoint(x: cellLeft + cellW * buddyScale / 2, y: top.minY + 36)
    }

    // MARK: desenho

    override func draw(_ dirtyRect: NSRect) {
        // o cenário fixo fica guardado numa imagem na resolução real da tela (já com o zoom),
        // para o estilo vetorial continuar nítido em tela cheia
        let scale = (window?.backingScaleFactor ?? 2) * zoom
        if cache == nil || cacheSize != bounds.size || cacheVector != vectorStyle || cacheScale != scale || cacheCasino != casinoEdition || cacheCytryn != cytrynEdition {
            cacheSize = bounds.size; cacheVector = vectorStyle; cacheScale = scale; cacheCasino = casinoEdition; cacheCytryn = cytrynEdition
            cache = renderCache(scale: scale)
        }
        NSGraphicsContext.current?.imageInterpolation = vectorStyle ? .high : .none
        cache?.draw(in: bounds, from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
        drawLive()
    }

    private func renderCache(scale: CGFloat) -> NSImage? {
        let size = bounds.size
        guard size.width > 0, size.height > 0,
              let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = size
        guard let g = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        let cg = g.cgContext
        cg.translateBy(x: 0, y: size.height)
        cg.scaleBy(x: 1, y: -1)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
        drawStatic(size)
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: size)
        image.addRepresentation(rep)
        return image
    }

    var windowSpots: [NSRect] {
        let count = max(1, Int(bounds.width / 300))
        return (0..<count).map { k in
            let cx = bounds.width * (CGFloat(k) + 0.5) / CGFloat(count)
            return NSRect(x: snap(cx - 42), y: 27, width: 84, height: 69)
        }
    }

    var clockCenter: NSPoint { NSPoint(x: snap(bounds.width - 48), y: 48) }

    func drawStatic(_ size: NSSize) {
        if cytrynEdition { streetStatic(size); return }
        if casinoEdition { casinoStatic(size); return }
        if vectorStyle { vStatic(size); return }
        NSGraphicsContext.current?.shouldAntialias = false
        let w = size.width, h = size.height
        let wainscot = wallH - 39

        // parede alta com lambri
        fill(0, 0, w, wallH, hex(0xe9dcc3))
        var x: CGFloat = 0
        while x < w { fill(x, 0, P, wainscot, hex(0xe0d0b3)); x += 24 }
        fill(0, wainscot, w, 36, hex(0xc7a27a))
        x = 12
        while x < w { fill(x, wainscot + 6, P, 27, hex(0xb38d66)); x += 30 }
        fill(0, wainscot - 3, w, 3, hex(0x8a5a2b))
        fill(0, wallH - 3, w, 3, hex(0x5c3a1d))
        for r in windowSpots {
            fill(r.minX - 3, r.minY - 3, r.width + 6, r.height + 6, hex(0x6b4423))
            fill(r.minX, r.minY, r.width, r.height, hex(0xa9d8f5))
            fill(r.minX - 6, r.maxY + 3, r.width + 12, 6, hex(0x8a5a2b))
        }
        // quadro branco com rabiscos, entre a primeira e a segunda janela
        let spots = windowSpots
        if spots.count >= 2 {
            let mid = (spots[0].maxX + spots[1].minX) / 2
            let b = NSRect(x: snap(mid - 54), y: 33, width: 108, height: 60)
            fill(b.minX - 3, b.minY - 3, b.width + 6, b.height + 6, hex(0x9aa3ad))
            fill(b.minX, b.minY, b.width, b.height, hex(0xfbfbf8))
            for (i, c) in [0x2f6fd0, 0xd6246e, 0x3fae5a].enumerated() {
                let y = b.minY + 12 + CGFloat(i) * 15
                fill(b.minX + 9, y, CGFloat(36 + i * 15), P, hex(UInt32(c)))
                fill(b.minX + CGFloat(54 + i * 6), y, 24, P, hex(UInt32(c)).withAlphaComponent(0.6))
            }
            fill(b.minX + 12, b.maxY, 24, 3, hex(0x6b6f76))   // apoio de canetas
        }
        // relógio
        let c = clockCenter
        fill(c.x - 9, c.y - 15, 18, 30, hex(0x2a2a33)); fill(c.x - 15, c.y - 9, 30, 18, hex(0x2a2a33))
        fill(c.x - 12, c.y - 12, 24, 24, hex(0x2a2a33))
        fill(c.x - 9, c.y - 12, 18, 24, hex(0xfaf6ea)); fill(c.x - 12, c.y - 9, 24, 18, hex(0xfaf6ea))

        // chão de tábuas visto de cima
        fill(0, wallH, w, h - wallH, hex(0xb07d4f))
        var row = 0
        var y = wallH + 15
        while y < h {
            fill(0, y, w, P, hex(0x9a6a40))
            var sx: CGFloat = row % 2 == 0 ? 48 : 0
            while sx < w { fill(sx, y - 15 + P, P, 15 - P, hex(0x9a6a40)); sx += 96 }
            y += 18; row += 1
        }

        drawFurniture(width: w, height: h)
        for (i, r) in benches.enumerated() { drawBench(r, index: i) }
    }

    /// Bancada de trabalho em pé: tampo comprido de cima para baixo, frente no lado curto,
    /// pernas fortes e uma ferramenta solta perto da ponta.
    func drawBench(_ r: NSRect, index: Int) {
        if vectorStyle { vBench(r, index: index); return }
        let dark = hex(0x4a2e18)
        fill(r.maxX + 3, r.minY + 9, 6, r.height + benchFrontH + legH - 6, NSColor.black.withAlphaComponent(0.2))
        fill(r.minX + 3, r.maxY + benchFrontH, 6, legH, dark)
        fill(r.maxX - 9, r.maxY + benchFrontH, 6, legH, dark)
        fill(r.minX - 3, r.minY - 3, r.width + 6, r.height + benchFrontH + 6, dark)
        fill(r.minX, r.minY, r.width, r.height, hex(0xc38f5a))
        var x = r.minX + 6
        while x < r.maxX - 3 { fill(x, r.minY, P, r.height, hex(0xb07d4f)); x += 9 }   // veios no comprimento
        fill(r.minX, r.minY, r.width, P, hex(0xd9a873))
        fill(r.minX, r.maxY, r.width, benchFrontH, hex(0x8a5a2b))
        fill(r.minX, r.maxY + benchFrontH - 3, r.width, 3, hex(0x6b4423))
        // itens de escritório perto da ponta, variando de bancada para bancada
        let t = NSPoint(x: r.minX + 4, y: r.maxY - 18)
        switch index % 4 {
        case 0:   // pilha de papéis e caneta
            fill(t.x, t.y + 3, 15, 12, hex(0xe9e6dc)); fill(t.x + 2, t.y + 1, 15, 12, hex(0xfbfaf5))
            fill(t.x + 5, t.y + 4, 9, 1.5, hex(0xb7b7b7)); fill(t.x + 5, t.y + 7, 7, 1.5, hex(0xb7b7b7))
            fill(t.x + 20, t.y + 2, 3, 12, hex(0x2f6fd0)); fill(t.x + 20, t.y + 12, 3, 2, hex(0x23262e))
        case 1:   // caneca de café e bloquinho amarelo
            fill(t.x, t.y + 3, 12, 12, hex(0xffe066)); fill(t.x, t.y + 3, 12, 3, hex(0xf2c94c))
            fill(t.x + 15, t.y + 4, 9, 10, hex(0xf4f4f4)); fill(t.x + 24, t.y + 7, 2, 4, hex(0xf4f4f4))
            fill(t.x + 17, t.y + 5, 5, 3, hex(0x5a3a22))
        case 2:   // porta-lápis e grampeador
            fill(t.x, t.y + 6, 9, 9, hex(0x3a3a44))
            fill(t.x + 1, t.y, 2, 6, hex(0xf2b61f)); fill(t.x + 4, t.y + 2, 2, 4, hex(0xd6246e)); fill(t.x + 6, t.y + 1, 2, 5, hex(0x2f6fd0))
            fill(t.x + 13, t.y + 8, 12, 4, hex(0x23262e)); fill(t.x + 13, t.y + 6, 10, 3, hex(0xc0392b))
        default:  // notebook fechado e mouse
            fill(t.x, t.y + 3, 18, 12, hex(0x9aa3ad)); fill(t.x + 1, t.y + 4, 16, 10, hex(0xb7bec7))
            fill(t.x + 7, t.y + 8, 4, 2, hex(0xe9ecef))
            fill(t.x + 21, t.y + 8, 4, 6, hex(0x3a3a44))
        }
    }

    // MARK: móveis

    /// Número pseudo-aleatório fixo, para o arranjo não mudar a cada redesenho.
    func rnd(_ a: Int, _ b: Int) -> UInt32 {
        var h = UInt32(truncatingIfNeeded: a &* 73856093 ^ b &* 19349663) ^ 0x5bd1e995
        h ^= h >> 13; h = h &* 0x5bd1e995; h ^= h >> 15
        return h
    }

    /// Móveis em dois grupos: encostados na parede, com espaços irregulares e alguns um pouco
    /// afastados dela, e soltos pelo chão nos espaços livres entre as bancadas.
    typealias Decor = (w: CGFloat, h: CGFloat, draw: (NSRect) -> Void)

    /// `wallItems` e `floorItems` trocam os móveis (o cassino usa os dele); sem eles, os do escritório.
    func drawFurniture(width w: CGFloat, height h: CGFloat, wallItems: [Decor]? = nil, floorItems: [Decor]? = nil) {
        typealias Item = Decor

        // encostados na parede (largura, altura, desenho)
        var wall: [Item] = wallItems ?? [
            (24, 48, { self.plant($0) }),
            (63, 45, { self.filingCabinets($0) }),
            (60, 48, { self.coffeeCorner($0) }),
            (54, 69, { self.bookshelf($0) }),
            (36, 42, { self.printer($0) }),
            (18, 60, { self.coatRack($0) }),
            (27, 51, { self.plant($0) }),
        ]
        // ordem embaralhada, mas sempre a mesma
        wall = wall.enumerated().sorted { rnd($0.offset, 11) < rnd($1.offset, 11) }.map(\.element)
        // tira itens se a parede for estreita demais
        while wall.count > 2, wall.reduce(0, { $0 + $1.w }) + CGFloat(wall.count + 1) * 18 > w { wall.removeLast() }
        let spare = max(0, w - 16 - wall.reduce(0, { $0 + $1.w }))
        let weights = (0...wall.count).map { CGFloat(rnd($0, 23) % 100 + 15) }
        let total = weights.reduce(0, +)
        var x: CGFloat = 8 + snap(spare * weights[0] / total)
        var occupied: [NSRect] = [NSRect(x: 0, y: 0, width: w, height: wallH + 30)]
        for (i, item) in wall.enumerated() {
            let base = wallH + 3 + CGFloat(rnd(i, 31) % 5) * P   // uns mais afastados da parede que outros
            let r = NSRect(x: snap(x), y: base - item.h, width: item.w, height: item.h)
            item.draw(r)
            x += item.w + snap(spare * weights[i + 1] / total)
        }

        // espaço tomado pelas bancadas e pelos bonecos ao lado delas
        for b in benches {
            occupied.append(NSRect(x: b.minX - 48, y: b.minY - 45, width: b.width + 63, height: b.height + 75))
        }
        // soltos pelo chão, do maior para o menor, onde couber
        let floor: [Item] = floorItems ?? [
            (132, 69, { self.lounge($0) }),
            (33, 30, { self.boxes($0) }),
            (24, 39, { self.sideTable($0) }),
            (15, 18, { self.trashBin($0) }),
            (15, 18, { self.trashBin($0) }),
        ]
        let step: CGFloat = 9
        var spots: [NSPoint] = []
        var yy = wallH + 33
        while yy < h { var xx: CGFloat = 6; while xx < w { spots.append(NSPoint(x: xx, y: yy)); xx += step }; yy += step }
        for (k, item) in floor.enumerated() {
            let order = spots.sorted { rnd(Int($0.x) * 7 + Int($0.y) * 131, k) < rnd(Int($1.x) * 7 + Int($1.y) * 131, k) }
            for p in order {
                let r = NSRect(x: snap(p.x), y: snap(p.y), width: item.w, height: item.h)
                guard r.maxX <= w - 6, r.maxY <= h - 6 else { continue }
                if occupied.contains(where: { $0.insetBy(dx: -9, dy: -9).intersects(r) }) { continue }
                item.draw(r)
                occupied.append(r)
                break
            }
        }
    }

    func plant(_ r: NSRect) {
        if vectorStyle { vPlant(r); return }
        let potW = r.width * 0.7
        let px = r.midX - potW / 2
        fill(px, r.maxY - 15, potW, 15, hex(0xb4532a)); fill(px - 3, r.maxY - 18, potW + 6, 3, hex(0x8f3f1f))
        let leaves: [(CGFloat, CGFloat)] = [(0.4, 0), (0.1, 0.15), (0.65, 0.15), (0, 0.32), (0.75, 0.32), (0.25, 0.4), (0.5, 0.28)]
        for (fx, fy) in leaves {
            fill(snap(r.minX + fx * r.width), snap(r.minY + fy * (r.height - 18)), 6, 9, hex(0x3fae5a))
        }
        fill(snap(r.midX) - 1.5, r.minY + 6, 3, r.height - 24, hex(0x2d7d42))
    }

    func filingCabinets(_ r: NSRect) {
        if vectorStyle { vFiling(r); return }
        for k in 0..<2 {
            let x = r.minX + CGFloat(k) * 33
            let top = r.minY + CGFloat(k) * 9   // o segundo é mais baixo
            fill(x, top, 30, r.maxY - top, hex(0x4a4f57)); fill(x + 3, top + 3, 24, r.maxY - top - 3, hex(0x8d96a1))
            var y = top + 6
            while y < r.maxY - 9 { fill(x + 3, y + 9, 24, 3, hex(0x6f7782)); fill(x + 11, y + 3, 8, 3, hex(0xd9dde2)); y += 13 }
        }
        fill(r.minX + 6, r.minY - 6, 18, 6, hex(0xfbfaf5)); fill(r.minX + 9, r.minY - 9, 12, 3, hex(0xf2c94c))   // papéis em cima
    }

    func coffeeCorner(_ r: NSRect) {
        if vectorStyle { vCoffee(r); return }
        // armarinho com cafeteira
        let base = r.maxY
        fill(r.minX, base - 24, 30, 24, hex(0x6b4423)); fill(r.minX + 3, base - 21, 24, 18, hex(0x7a4f2a))
        fill(r.minX + 13, base - 13, 4, 3, hex(0xd9a520))
        fill(r.minX + 6, base - 45, 18, 21, hex(0x23262e)); fill(r.minX + 9, base - 42, 12, 6, hex(0xc0392b))
        fill(r.minX + 10, base - 33, 10, 8, hex(0xbfe3ff).withAlphaComponent(0.6)); fill(r.minX + 11, base - 29, 8, 4, hex(0x5a3a22))
        fill(r.minX + 24, base - 30, 6, 6, hex(0xf4f4f4))   // caneca
        // bebedouro ao lado
        let x = r.minX + 33
        fill(x, base - 24, 21, 24, hex(0x4a4f57)); fill(x + 3, base - 21, 15, 21, hex(0xe9ecef))
        fill(x + 6, base - 15, 3, 3, hex(0x2f6fd0)); fill(x + 12, base - 15, 3, 3, hex(0xd6246e))
        fill(x + 3, base - 45, 15, 21, hex(0x2f6fd0).withAlphaComponent(0.55)); fill(x + 6, base - 48, 9, 3, hex(0x2f6fd0))
        fill(x + 6, base - 42, 3, 12, NSColor.white.withAlphaComponent(0.5))
    }

    func bookshelf(_ r: NSRect) {
        if vectorStyle { vBookshelf(r); return }
        fill(r.minX, r.minY, r.width, r.height, hex(0x5c3a1d))
        let shelves = 3
        let sh = (r.height - 6) / CGFloat(shelves)
        let colors: [UInt32] = [0xd6246e, 0x2f6fd0, 0x3fae5a, 0xf2b61f, 0x7a4fd0, 0xe9e6dc, 0xc0392b, 0x2f8f7a]
        for sIdx in 0..<shelves {
            let y = r.minY + 3 + CGFloat(sIdx) * sh
            fill(r.minX + 3, y, r.width - 6, sh - 3, hex(0x3a2418))
            var bx = r.minX + 3
            var k = sIdx * 3
            while bx < r.maxX - 9 {
                let bw: CGFloat = rnd(k, 41) % 3 == 0 ? 6 : 4.5
                let skip = rnd(k, 43) % 7 == 0
                if !skip {
                    let bh = sh - 3 - CGFloat(rnd(k, 47) % 3) * 2
                    fill(bx, y + sh - 3 - bh, bw, bh, hex(colors[Int(rnd(k, 53) % UInt32(colors.count))]))
                }
                bx += bw + (skip ? 6 : 0.75)
                k += 1
            }
        }
        fill(r.maxX - 15, r.minY - 9, 9, 9, hex(0xb4532a)); fill(r.maxX - 15, r.minY - 15, 9, 6, hex(0x3fae5a))   // vasinho em cima
    }

    func printer(_ r: NSRect) {
        if vectorStyle { vPrinter(r); return }
        let base = r.maxY
        fill(r.minX, base - 21, 36, 21, hex(0x8a5a2b)); fill(r.minX + 3, base - 18, 30, 6, hex(0x7a4f2a)); fill(r.minX + 3, base - 9, 30, 6, hex(0x7a4f2a))
        fill(r.minX + 2, base - 36, 32, 15, hex(0x3a3a44)); fill(r.minX + 5, base - 33, 26, 6, hex(0x6f7782))
        fill(r.minX + 8, base - 42, 20, 6, hex(0xfbfaf5)); fill(r.minX + 27, base - 30, 3, 3, hex(0x3fae5a))
    }

    func coatRack(_ r: NSRect) {
        if vectorStyle { vCoatRack(r); return }
        fill(r.midX - 1.5, r.minY + 6, 3, r.height - 9, hex(0x5c3a1d))
        fill(r.minX + 3, r.maxY - 3, r.width - 6, 3, hex(0x4a2e18))
        fill(r.minX, r.minY + 6, r.width, 3, hex(0x5c3a1d))
        fill(r.minX - 3, r.minY + 9, 9, 21, hex(0x2f6fd0))          // casaco
        fill(r.maxX - 6, r.minY + 9, 9, 15, hex(0xd6246e))          // cachecol
    }

    func lounge(_ r: NSRect) {
        if vectorStyle { vLounge(r); return }
        // tapete
        fill(r.minX, r.minY + 12, r.width, r.height - 12, hex(0x7d3a3a))
        fill(r.minX + 6, r.minY + 18, r.width - 12, r.height - 24, hex(0x9b4a45))
        fill(r.minX + 9, r.minY + 21, r.width - 18, r.height - 30, hex(0x8a4040))
        // sofá encostado na borda de trás do tapete
        let sx = r.midX - 39
        fill(sx, r.minY, 78, 15, hex(0x1f6459)); fill(sx, r.minY + 15, 78, 12, hex(0x2f8f7a))
        fill(sx - 6, r.minY + 6, 9, 21, hex(0x1f6459)); fill(sx + 75, r.minY + 6, 9, 21, hex(0x1f6459))
        fill(sx + 9, r.minY + 3, 15, 9, hex(0xf2b61f))   // almofada
        // mesinha de centro com revista e caneca
        let tx = r.midX - 21, ty = r.minY + 39
        fill(tx, ty, 42, 15, hex(0x5c3a1d)); fill(tx + 3, ty + 3, 36, 9, hex(0x8a5a2b))
        fill(tx + 6, ty + 4, 12, 7, hex(0xd6246e)); fill(tx + 27, ty + 4, 6, 6, hex(0xf4f4f4))
        fill(tx + 3, ty + 15, 3, 3, hex(0x4a2e18)); fill(tx + 36, ty + 15, 3, 3, hex(0x4a2e18))
    }

    func boxes(_ r: NSRect) {
        if vectorStyle { vBoxes(r); return }
        fill(r.minX, r.maxY - 18, 21, 18, hex(0xb98552)); fill(r.minX, r.maxY - 12, 21, 3, hex(0xd9a873))
        fill(r.minX + 12, r.maxY - 30, 18, 15, hex(0xc9965f)); fill(r.minX + 19, r.maxY - 30, 4, 15, hex(0xd9a873))
    }

    func sideTable(_ r: NSRect) {
        if vectorStyle { vSideTable(r); return }
        fill(r.minX + 3, r.maxY - 15, 18, 15, hex(0x5c3a1d)); fill(r.minX, r.maxY - 18, 24, 3, hex(0x8a5a2b))
        fill(r.midX - 1.5, r.minY + 9, 3, 12, hex(0x3a3a44))                         // abajur
        fill(r.minX + 3, r.minY, 18, 10, hex(0xf2e2b3)); fill(r.minX + 5, r.minY + 2, 14, 6, hex(0xfff3c8))
    }

    func trashBin(_ r: NSRect) {
        if vectorStyle { vTrash(r); return }
        fill(r.minX, r.minY, r.width, r.height, hex(0x4a4f57)); fill(r.minX + 2, r.minY + 2, r.width - 4, 3, hex(0x2a2a33))
        fill(r.minX + 3, r.minY - 2, 6, 3, hex(0xfbfaf5))   // papel amassado
    }

    /// Quadro com o logo da Singular, desenhado em vetor por cima do cenário para ficar nítido no zoom.
    func drawSingularLogo() {
        guard bounds.width > 420, let ctx = NSGraphicsContext.current else { return }
        let frameRect = NSRect(x: 21, y: 30, width: 57, height: 57)
        if vectorStyle {
            ctx.shouldAntialias = true
            let frame = NSBezierPath(roundedRect: frameRect, xRadius: 6, yRadius: 6)
            hex(0x1d1747).setFill(); frame.fill()
            frame.lineWidth = 3; hex(0x2a2a33).setStroke(); frame.stroke()
        } else {
            fill(frameRect.minX, frameRect.minY, frameRect.width, frameRect.height, hex(0x2a2a33))
            fill(frameRect.minX + 3, frameRect.minY + 3, frameRect.width - 6, frameRect.height - 6, hex(0x1d1747))
        }
        let box = frameRect.insetBy(dx: 11, dy: 11)
        // duas peças espelhadas formando o S (grade de 100 x 100, y para baixo)
        let top: [(CGFloat, CGFloat)] = [(18, 0), (100, 0), (100, 21), (24, 21), (24, 35), (84, 35), (77, 47), (0, 47), (0, 18)]
        let bottom = top.map { (100 - $0.0, 100 - $0.1) }
        ctx.saveGraphicsState()
        ctx.shouldAntialias = true
        hex(0x5ef08c).setFill()
        for shape in [top, bottom] {
            let p = NSBezierPath()
            for (i, pt) in shape.enumerated() {
                let q = NSPoint(x: box.minX + pt.0 / 100 * box.width, y: box.minY + pt.1 / 100 * box.height)
                if i == 0 { p.move(to: q) } else { p.line(to: q) }
            }
            p.close(); p.fill()
        }
        ctx.restoreGraphicsState()
    }

    /// Logo, nuvens e ponteiros do relógio; placa de pausado.
    func drawLive() {
        guard let ctx = NSGraphicsContext.current else { return }
        ctx.shouldAntialias = false
        drawSingularLogo()
        let t = Double(tick) / Double(fps)
        if cytrynEdition { streetLive(t: t) } else if casinoEdition { casinoLive(t: t) } else if vectorStyle { vLive(t: t) } else {
        for (k, r) in windowSpots.enumerated() {
            ctx.saveGraphicsState()
            NSBezierPath(rect: r).addClip()
            for c in 0..<2 {
                let span = r.width + 30
                let cx = r.minX - 21 + CGFloat((t * 3 + Double(k * 40 + c * 55)).truncatingRemainder(dividingBy: Double(span)))
                let o = snap(cx)
                let cy = r.minY + 12 + CGFloat(c) * 27
                fill(o + 3, cy, 12, 3, .white); fill(o, cy + 3, 21, 6, .white)
            }
            fill(r.midX - 1.5, r.minY, P, r.height, hex(0x6b4423))
            fill(r.minX, r.midY - 1.5, r.width, P, hex(0x6b4423))
            ctx.restoreGraphicsState()
        }
        let c = clockCenter
        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let minute = Double(now.minute ?? 0), hour = Double((now.hour ?? 0) % 12) + minute / 60
        ctx.shouldAntialias = true
        for (len, angle, width) in [(9.0, minute / 60, 1.5), (6.0, hour / 12, 2.2)] {
            let a = angle * 2 * .pi - .pi / 2
            let p = NSBezierPath()
            p.move(to: c)
            p.line(to: NSPoint(x: c.x + CGFloat(cos(a) * len), y: c.y + CGFloat(sin(a) * len)))
            p.lineWidth = width; p.lineCapStyle = .round
            hex(0x2a2a33).setStroke(); p.stroke()
        }
        }
        if paused {
            let text = "PAUSADO" as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedSystemFont(ofSize: 13, weight: .black),
                                                        .foregroundColor: hex(0xfff7d6)]
            let m = text.size(withAttributes: attrs)
            let box = NSRect(x: bounds.midX - m.width / 2 - 9, y: wallH + 10, width: m.width + 18, height: m.height + 8)
            fill(box.minX, box.minY, box.width, box.height, hex(0x2a2a33))
            text.draw(at: NSPoint(x: box.minX + 9, y: box.minY + 4), withAttributes: attrs)
        }
    }
}

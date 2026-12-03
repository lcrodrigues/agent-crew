// Busca automática do ícone de um projeto, na primeira vez que ele aparece: procura no repositório
// o ícone do app (AppIcon do iOS, ic_launcher do Android, icon.png do Expo), depois favicon e logo,
// e guarda uma cópia de 128 x 128 em ~/.agent-crew/icons/<Projeto>.png. Um ícone que você mesmo
// colocou lá nunca é trocado. Se não achar nada, anota em icons/.searched/ para não procurar de novo.
import AppKit

enum IconFinder {
    private static var tried = Set<String>()
    private static let iconsDir = NSHomeDirectory() + "/.agent-crew/icons"
    private static let skip: Set<String> = ["node_modules", ".git", "Pods", "build", "dist", ".next", "DerivedData", ".worktrees",
                                            "worktrees", "vendor", ".expo", "coverage", ".gradle", "out", "target", "tmp",
                                            ".turbo", ".cache", "__tests__", "test", "tests", "fixtures", "storybook-static"]

    /// Chamado a cada sessão nova: procura em segundo plano, uma vez por projeto.
    static func ensure(project: String, dir: String?) {
        let key = project.lowercased()
        guard let dir, !tried.contains(key) else { return }
        tried.insert(key)
        if projectIcon(project) != nil { return }
        let marker = iconsDir + "/.searched/" + project
        if FileManager.default.fileExists(atPath: marker) { return }
        DispatchQueue.global(qos: .utility).async {
            let fm = FileManager.default
            try? fm.createDirectory(atPath: iconsDir + "/.searched", withIntermediateDirectories: true)
            if let image = findIcon(in: dir), let png = pngData(image) {
                try? png.write(to: URL(fileURLWithPath: iconsDir + "/" + project + ".png"))
            } else {
                fm.createFile(atPath: marker, contents: Data())
            }
        }
    }

    private static func score(_ path: String) -> Int? {
        let lower = path.lowercased()
        let name = (lower as NSString).lastPathComponent
        let ext = (name as NSString).pathExtension
        guard ["png", "svg", "ico", "icns"].contains(ext) else { return nil }
        var s: Int
        if lower.contains("appicon.appiconset") && ext == "png" { s = 100 }
        else if lower.contains("mipmap-xxxhdpi") && name.hasPrefix("ic_launcher")
                    && !name.contains("round") && !name.contains("foreground") && !name.contains("background") { s = 90 }
        else if ["icon.png", "app-icon.png", "appicon.png", "adaptive-icon.png"].contains(name) { s = 80 }
        else if name.hasPrefix("apple-touch-icon") { s = 70 }
        else if ["favicon.png", "favicon.svg", "icon.svg"].contains(name) { s = 60 }
        else if name.hasPrefix("logo") && ext != "ico" { s = 45 }
        else if name == "favicon.ico" { s = 40 }
        else if name == "logo192.png" || name == "logo512.png" { s = 30 }   // muitas vezes é o logo padrão do React
        else { return nil }
        if lower.contains("example") || lower.contains("sample") || lower.contains("demo") { s -= 30 }
        return s
    }

    static func findIcon(in root: String) -> NSImage? {
        guard let walker = FileManager.default.enumerator(at: URL(fileURLWithPath: root), includingPropertiesForKeys: [.isDirectoryKey],
                                                          options: [.skipsPackageDescendants]) else { return nil }
        var best: (score: Int, area: CGFloat, image: NSImage)?
        var seen = 0
        for case let url as URL in walker {
            seen += 1
            if seen > 40_000 { break }
            let name = url.lastPathComponent
            if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                if skip.contains(name) || walker.level > 8 { walker.skipDescendants() }
                continue
            }
            guard let s = score(url.path), s >= (best?.score ?? 30) else { continue }
            guard let image = NSImage(contentsOf: url) else { continue }
            let px = image.representations.map { CGFloat($0.pixelsWide * $0.pixelsHigh) }.max() ?? 0
            let area = px > 0 ? px : image.size.width * image.size.height
            guard area >= 32 * 32 else { continue }
            if best == nil || s > best!.score || (s == best!.score && area > best!.area) { best = (s, area, image) }
        }
        return best?.image
    }

    private static func pngData(_ image: NSImage) -> Data? {
        let side = 128
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        // mantém a proporção, centralizado
        let s = image.size
        let k = CGFloat(side) / max(s.width, s.height, 1)
        let w = s.width * k, h = s.height * k
        image.draw(in: NSRect(x: (CGFloat(side) - w) / 2, y: (CGFloat(side) - h) / 2, width: w, height: h))
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }
}

// revelar.swift — meter una foto en el carrete: se endereza, se encoge, se le quita todo lo que llevaba escondido (dónde y cuándo se hizo, con qué
// móvil), se guarda en estado/carrete/ y se le saca el color. Y tener lista la que toca, entera y desenfocada, para que la app la pinte.
import CryptoKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// El color de una foto, puesto de forma que siempre se lea.
enum ColorDeFoto {
    /// El tono que más pesa: cuentan más los puntos con color que los grises, y ni lo negro ni lo quemado. nil si es en blanco y negro.
    static func tono(_ im: CGImage) -> (tono: Double, viveza: Double)? {
        let l = 72; var v = [UInt8](repeating: 0, count: l * l * 4)
        guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let bien = v.withUnsafeMutableBytes { p -> Bool in
            guard
                let c = CGContext(
                    data: p.baseAddress, width: l, height: l, bitsPerComponent: 8, bytesPerRow: l * 4, space: sRGB,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { return false }
            c.interpolationQuality = .medium; c.draw(im, in: CGRect(x: 0, y: 0, width: l, height: l)); return true
        }
        guard bien else { return nil }
        var peso = [Double](repeating: 0, count: 36), croma = peso
        for i in 0..<(l * l) {
            let o = Pigmento(Double(v[i * 4]) / 255, Double(v[i * 4 + 1]) / 255, Double(v[i * 4 + 2]) / 255).oklch
            guard o.c > 0.035, o.l > 0.16, o.l < 0.97 else { continue }
            let k = Int(o.h / 10) % 36, p = pow(o.c, 1.35) * (1 - pow(abs(o.l - 0.62) * 1.6, 2) * 0.7)
            guard p > 0 else { continue }
            peso[k] += p; croma[k] += p * o.c
        }
        let total = peso.reduce(0, +)
        guard total / Double(l * l) > 0.0012 else { return nil }
        // Un color no cae justo en una casilla: se cuentan también las de al lado
        let cerca: [(a: Int, vale: Double)] = [(-2, 0.4), (-1, 0.7), (0, 1), (1, 0.7), (2, 0.4)]
        let suma: [Double] = (0..<36).map { i in cerca.reduce(0.0) { (s: Double, c) in s + peso[(i + c.a + 36) % 36] * c.vale } }
        let m = suma.indices.max { suma[$0] < suma[$1] }!
        var x = 0.0, y = 0.0, c = 0.0, t = 0.0
        for j in -2...2 {
            let i = (m + j + 36) % 36, a: Double = (Double(i) + 0.5) / 36 * Double.vuelta
            x += cos(a) * peso[i]; y += sin(a) * peso[i]; c += croma[i]; t += peso[i]
        }
        let g = atan2(y, x) * 180 / .pi
        return (g < 0 ? g + 360 : g, t > 0 ? c / t : 0.1)
    }
    /// El mismo tono, tan oscuro (o tan claro) como haga falta para leerse sobre las cartas del mundo.
    static func legibles(_ im: CGImage) -> (claro: UInt32, oscuro: UInt32) {
        guard let t = tono(im) else { return (0x3a3a40, 0xdedce2) }
        let c = min(0.17, max(0.075, t.viveza * 1.1))
        return (
            busca(t.tono, c, sobre: 0xffffff, desde: 0.62, hasta: 0.22, pide: 4.9),
            busca(t.tono, min(0.13, c), sobre: 0x1b1a1e, desde: 0.74, hasta: 0.94, pide: 7.2)
        )
    }
    private static func busca(_ h: Double, _ c: Double, sobre: UInt32, desde: Double, hasta: Double, pide: Double) -> UInt32 {
        let n = 60; var k: UInt32 = desde > hasta ? 0x18181b : 0xf3f0ea
        for i in 0...n {
            let p = Pigmento(l: desde + (hasta - desde) * Double(i) / Double(n), c: c, h: h); k = p.hex
            if Pigmento(k).contraste(Pigmento(sobre)) >= pide { return k }
        }
        return k
    }
}

extension Pigmento {
    private static func recto(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    private static func curvo(_ v: Double) -> Double { v <= 0.0031308 ? 12.92 * v : 1.055 * pow(v, 1 / 2.4) - 0.055 }
    /// En OKLCH: lo claro que se ve, lo vivo que es y el tono, en grados. Aquí dos colores a la misma distancia se ven igual de distintos.
    var oklch: (l: Double, c: Double, h: Double) {
        let r = Self.recto(r), g = Self.recto(g), b = Self.recto(b)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b),
            m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b),
            s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        let a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, q = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
            h = atan2(q, a) * 180 / .pi
        return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, hypot(a, q), h < 0 ? h + 360 : h)
    }
    /// Si ese color no existe en una pantalla, el más vivo que sí, con el mismo tono.
    init(l: Double, c: Double, h: Double) {
        var c = c, x = (0.0, 0.0, 0.0)
        for _ in 0..<40 {
            let a = c * cos(h * .pi / 180), b = c * sin(h * .pi / 180)
            let p = pow(l + 0.3963377774 * a + 0.2158037573 * b, 3), q = pow(l - 0.1055613458 * a - 0.0638541728 * b, 3),
                s = pow(l - 0.0894841775 * a - 1.2914855480 * b, 3)
            x = (
                4.0767416621 * p - 3.3077115913 * q + 0.2309699292 * s, -1.2684380046 * p + 2.6097574011 * q - 0.3413193965 * s,
                -0.0041960863 * p - 0.7034186147 * q + 1.7076147010 * s
            )
            if min(x.0, x.1, x.2) > -0.001, max(x.0, x.1, x.2) < 1.001 { break }
            c *= 0.94
        }
        self.init(Self.curvo(min(1, max(0, x.0))), Self.curvo(min(1, max(0, x.1))), Self.curvo(min(1, max(0, x.2))))
    }
    var hex: UInt32 { UInt32((r * 255).rounded()) << 16 | UInt32((g * 255).rounded()) << 8 | UInt32((b * 255).rounded()) }
    private var brillo: Double { 0.2126 * Self.recto(r) + 0.7152 * Self.recto(g) + 0.0722 * Self.recto(b) }
    func contraste(_ o: Pigmento) -> Double { (max(brillo, o.brillo) + 0.05) / (min(brillo, o.brillo) + 0.05) }
}

extension Carrete {
    enum Pega: LocalizedError {
        case noEsFoto, lleno, noCabe
        var errorDescription: String? {
            switch self {
            case .noEsFoto: "Eso no es una foto que sepa abrir."
            case .lleno: "El carrete está lleno: caben \(Carrete.caben)."
            case .noCabe: "No he podido guardarla. ¿Queda sitio en el disco?"
            }
        }
    }
    static let lado = 2400, ladoChico = 900

    /// Mete una foto y la devuelve. Si ya estaba, la misma. Los colores y el tamaño salen de la propia foto; lo demás se tira.
    @discardableResult static func mete(_ d: Data) throws -> FotoSuya {
        guard d.count < 120_000_000, let f = CGImageSourceCreateWithData(d as CFData, nil),
            let grande = CGImageSourceCreateThumbnailAtIndex(
                f, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: lado,
                ]
                    as CFDictionary), grande.width >= 200, grande.height >= 150, let buena = jpg(grande, 0.88)
        else { throw Pega.noEsFoto }
        let id = SHA256.hash(data: buena).prefix(8).map { String(format: "%02x", $0) }.joined()
        var ya = fotos()
        if let x = ya.first(where: { $0.id == id }) { return x }
        guard ya.count < caben else { throw Pega.lleno }
        let k = ColorDeFoto.legibles(grande),
            una = FotoSuya(id: id, claro: k.claro, oscuro: k.oscuro, forma: Double(grande.width) / Double(grande.height))
        do {
            try FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
            try buena.write(to: URL(fileURLWithPath: fichero(id)), options: .atomic)
            if let c = abre(fichero(id), ladoChico), let j = jpg(c, 0.8) {
                try j.write(to: URL(fileURLWithPath: fichero(id, chica: true)), options: .atomic)
            }
            ya.append(una); try guarda(ya)
        } catch { throw Pega.noCabe }
        return una
    }
    static func quita(_ id: String) {
        let quedan = fotos().filter { $0.id != id }
        guard FotoSuya.esUnNombre(id), (try? guarda(quedan)) != nil else { return }
        for chica in [false, true] { try? FileManager.default.removeItem(atPath: fichero(id, chica: chica)) }
    }
    private static func guarda(_ l: [FotoSuya]) throws {
        try JSONSerialization.data(withJSONObject: ["fotos": l.map(\.json)], options: [.prettyPrinted, .sortedKeys]).write(
            to: URL(fileURLWithPath: lista), options: .atomic)
    }
    /// Solo la imagen: sin decirle nada más, en el .jpg no va ni el sitio, ni la fecha, ni el móvil.
    private static func jpg(_ im: CGImage, _ calidad: Double) -> Data? {
        let d = NSMutableData()
        guard let x = CGImageDestinationCreateWithData(d, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(x, im, [kCGImageDestinationLossyCompressionQuality: calidad] as CFDictionary)
        return CGImageDestinationFinalize(x) ? d as Data : nil
    }

    // ---------------------------------------------------------------- compartirlo
    /// Un carrete entero en un solo fichero: las fotos, y nada más. Ni quién lo ha hecho.
    static let extensionDeFichero = "ursacarrete"
    static func paraCompartir(_ l: [FotoSuya]) throws -> Data {
        let todas = l.compactMap { FileManager.default.contents(atPath: fichero($0.id))?.base64EncodedString() }
        guard !todas.isEmpty else { throw Pega.noEsFoto }
        return try JSONSerialization.data(withJSONObject: ["ursacarrete": 1, "fotos": todas])
    }
    /// Abre uno de otra persona. Cada foto se vuelve a hacer desde cero, como si la acabara de elegir: de fuera no entra nada más que la imagen.
    static func abreUno(_ d: Data) throws -> [FotoSuya] {
        guard d.count < 200_000_000, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
            (j["ursacarrete"] as? NSNumber)?.intValue == 1,
            let l = j["fotos"] as? [String]
        else { throw Pega.noEsFoto }
        var hechas: [FotoSuya] = [], pega: Error = Pega.noEsFoto
        for s in l.prefix(caben) {
            guard let f = Data(base64Encoded: s) else { continue }
            do { hechas.append(try mete(f)) } catch { pega = error; if case Pega.lleno = error { break } }
        }
        if hechas.isEmpty { throw pega }
        return hechas
    }
}

/// Quien tiene lista la foto que toca. Traerla cuesta un momento: se hace aparte y se guarda.
@MainActor @Observable final class CuartoOscuro {
    static let yo = CuartoOscuro()
    struct Copia {
        let clave: String, entera: CGImage, borrosa: CGImage; var forma: Double { Double(entera.width) / Double(entera.height) }
    }
    private(set) var copia: Copia?
    /// Las del carrete. Se leen una vez y al meter o quitar alguna.
    private(set) var fotos = Carrete.fotos()
    func otraVez() { fotos = Carrete.fotos() }
    /// Ha llegado la de ahora: se vuelve a revelar.
    func haLlegado() { FotoChica.olvida(); pedida = ""; pide() }
    /// Una para cada parte del menú: las suyas en orden, empezando por la que se ve. Si no hay, las de serie.
    func tira(_ n: Int, _ e: Estilo = .yo) -> [Estilo] {
        let l = fotos.isEmpty ? FotoDeSerie.allCases.map { Estilo(.carrete, $0.rawValue) } : fotos.map { Estilo(.carrete, foto: $0) }
        let i = l.firstIndex { $0.id == e.id } ?? 0
        return (0..<n).map { l[(i + $0) % l.count] }
    }
    @ObservationIgnored private var pedida = ""
    func pide(_ e: Estilo = .yo) {
        guard e.tema == .carrete, e.id != pedida else { return }
        pedida = e.id
        if Lienzo.alMomento { copia = Self.revela(e); return }
        Task { [weak self] in
            let c = await Task.detached(priority: .userInitiated) { Self.revela(e) }.value
            guard let self, self.pedida == e.id, let c else { return }
            withAnimation(.easeInOut(duration: self.copia == nil ? 0.2 : 0.6)) { self.copia = c }
        }
    }
    nonisolated private static func revela(_ e: Estilo) -> Copia? {
        guard let im = Carrete.imagen(e, 2000), let b = Lienzo.desenfoca(im, radio: 14) else { return nil }
        return Copia(clave: e.id, entera: im, borrosa: b)
    }
}

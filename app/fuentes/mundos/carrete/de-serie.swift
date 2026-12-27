// de-serie.swift — las tres fotos que trae el carrete por si aún no hay ninguna suya. Ni son fotos ni se descargan: las dibuja la app, con su
// grano y su viñeta, y salen siempre iguales.
import SwiftUI

enum FotoDeSerie: String, CaseIterable {
    case atardecer = "Atardecer"
    case cumbre = "Cumbre"
    case luces = "Luces"

    /// `w` × `h` puntos de imagen. Todo va en proporción: pequeña o grande, es la misma foto.
    func pinta(_ w: Int, _ h: Int) -> CGImage? { Pincel.solo { deUna(w, h) } }
    private func deUna(_ w: Int, _ h: Int) -> CGImage? {
        guard w > 8, h > 8, let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
            let c = CGContext(
                data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        // Se pinta en una hoja de 1500 × 1000, con el cero arriba, y se recorta lo que sobre
        let k = max(Double(w) / 1500, Double(h) / 1000)
        c.translateBy(x: Double(w) / 2, y: Double(h) / 2); c.scaleBy(x: k, y: -k); c.translateBy(x: -750, y: -500)
        let p = Brocha(c: c)
        switch self {
        case .atardecer: Self.atardecer(p)
        case .cumbre: Self.cumbre(p)
        case .luces: Self.luces(p)
        }
        p.vineta(self == .luces ? 0.30 : 0.42)
        p.grano(self == .luces ? 0.10 : 0.13)
        return c.makeImage()
    }

    // ---------------------------------------------------------------- el mar, a última hora
    private static func atardecer(_ p: Brocha) {
        let mar = 640.0, sol = CGPoint(x: 930, y: 586)
        p.cielo([(0, 0x2a2450), (0.30, 0x6c3b74), (0.58, 0xc9566a), (0.82, 0xf28b5b), (1, 0xffcf87)], de: 0, a: mar)
        p.halo(sol, 620, 0xffdf9e, 0.62); p.halo(sol, 210, 0xfff3cf, 0.85)
        p.c.setFillColor(Pigmento(0xfff6dc).cg()); p.c.fillEllipse(in: CGRect(x: sol.x - 47, y: sol.y - 47, width: 94, height: 94))
        // Nubes tendidas: muchas pasadas muy finas
        var d = Dado(7)
        for _ in 0..<9 {
            let y = d.entre(130, 520), x = d.entre(-100, 1500), l = d.entre(260, 720), baja = y > 330
            for _ in 0..<70 {
                let a = d.entre(-1, 1), q = l * (1 - abs(a)) * d.entre(0.3, 0.9), alto = d.entre(4, 17)
                p.mancha(
                    CGRect(x: x + a * l * 0.5 - q / 2, y: y + d.entre(-1, 1) * 20 * (1 - abs(a)), width: q, height: alto),
                    d.tira() < 0.42 ? (baja ? 0xffb27c : 0xe5788a) : (baja ? 0xa8506e : 0x553367), 0.055)
            }
        }
        // El mar y el camino del sol
        p.cielo([(0, 0xf0a070), (0.10, 0xc06a68), (0.45, 0x6a3f68), (1, 0x1f1b3c)], de: mar, a: 1000)
        for _ in 0..<2600 {
            let f = pow(d.tira(), 1.7), y = mar + 2 + f * 356, ancho = 24 + f * 260, cae = d.entre(-1, 1) + d.entre(-1, 1), l = 7 + f * 78
            let enElCamino = d.tira() < 0.42, x = enElCamino ? sol.x + cae * ancho * 0.55 : d.entre(-40, 1540)
            p.mancha(
                CGRect(x: x - l / 2, y: y, width: l, height: 1.3 + f * 5), enElCamino ? 0xffe6b4 : d.tira() < 0.5 ? 0xff9f78 : 0x2a2148,
                enElCamino ? 0.42 - f * 0.18 : 0.20)
        }
        // El cabo, con su faro, y un velero
        p.monte(base: mar + 5, alto: 96, desde: -10, hasta: 470, 0x3a2a50, semilla: 5, cae: true)
        p.c.setFillColor(Pigmento(0x2b2040).cg())
        p.c.fill([
            CGRect(x: 150, y: mar - 150, width: 13, height: 118), CGRect(x: 145, y: mar - 155, width: 23, height: 7),
            CGRect(x: 150, y: mar - 169, width: 13, height: 14),
        ])
        p.halo(CGPoint(x: 156, y: mar - 162), 60, 0xffe7a8, 0.8)
        p.poligono([(610, mar + 17), (704, mar + 17), (688, mar + 31), (626, mar + 31)], 0x221a36)
        p.poligono([(655, mar + 12), (655, mar - 88), (606, mar + 10)], 0x33264d);
        p.poligono([(661, mar + 12), (661, mar - 72), (700, mar + 10)], 0x4a3160)
        // Tres gaviotas
        for (x, y, a) in [(1130.0, 260.0, 26.0), (1192, 292, 18), (1078, 300, 15)] {
            p.c.setStrokeColor(Pigmento(0x35234f).cg(0.85)); p.c.setLineWidth(3.2); p.c.setLineCap(.round)
            p.c.move(to: CGPoint(x: x - a, y: y - a * 0.34));
            p.c.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - a * 0.36, y: y - a * 0.62))
            p.c.addQuadCurve(to: CGPoint(x: x + a, y: y - a * 0.34), control: CGPoint(x: x + a * 0.36, y: y - a * 0.62)); p.c.strokePath()
        }
        p.escape(0xff7a3c)
    }

    // ---------------------------------------------------------------- la cumbre, al amanecer
    private static func cumbre(_ p: Brocha) {
        p.cielo([(0, 0x142446), (0.34, 0x3b6190), (0.62, 0x9fb3cb), (0.80, 0xf0c3b0), (1, 0xf7dcc4)], de: 0, a: 760)
        var d = Dado(31)
        for _ in 0..<90 {
            let r = d.entre(0.9, 2.3);
            p.mancha(CGRect(x: d.entre(0, 1500), y: pow(d.tira(), 1.6) * 330, width: r, height: r), 0xffffff, d.entre(0.3, 0.85))
        }
        p.halo(CGPoint(x: 1240, y: 640), 520, 0xffe2c4, 0.55)
        p.pico(x: 760, y: 214, base: 780, medio: 640, luz: 0xffd3bd, sombra: 0x5b76a3, roca: 0x3a4f78, semilla: 3)
        p.pico(x: 330, y: 392, base: 800, medio: 420, luz: 0xf0c3b8, sombra: 0x536d9a, roca: 0x3a5079, semilla: 8)
        p.pico(x: 1210, y: 430, base: 800, medio: 430, luz: 0xf8ccb8, sombra: 0x5a749f, roca: 0x41577f, semilla: 12)
        for (i, (base, alto, color)) in [(700.0, 90.0, UInt32(0x6f88ad)), (770, 110, 0x48638d), (850, 120, 0x2a4065), (930, 110, 0x17263f)]
            .enumerated()
        {
            p.niebla(base - alto * 0.9, 150, 0xf3d8cc, 0.42 - Double(i) * 0.08)
            p.monte(base: base, alto: alto, desde: -20, hasta: 1520, color, semilla: 40 + i, cae: false)
        }
        // Los abetos de delante
        for i in 0..<46 {
            let x = Double(i) / 45 * 1540 - 20 + d.entre(-14, 14), lejos = abs(x - 780) / 780, h = 70 + lejos * 170 + d.entre(0, 60)
            p.abeto(x: x, pie: 1010, alto: h, 0x0a1322, &d)
        }
    }

    // ---------------------------------------------------------------- la ciudad, desenfocada tras un cristal con lluvia
    private static func luces(_ p: Brocha) {
        p.cielo([(0, 0x0d0b1c), (0.5, 0x251a3a), (0.62, 0x2d1f3e), (1, 0x0f0d1c)], de: 0, a: 1000)
        var d = Dado(77); let fuga = CGPoint(x: 880, y: 545)
        p.halo(fuga, 560, 0xff9a5a, 0.34)
        let colores: [UInt32] = [0xffb457, 0xff7f5a, 0xffd58a, 0x67c5dd, 0xd78be6, 0xffa347, 0x8f80ff, 0xff5f6e]
        // Más grandes y más separadas cuanto más cerca: dos filas de farolas y los coches por el centro
        p.c.setBlendMode(.plusLighter)
        for i in 0..<176 {
            let t = pow(d.tira(), 1.15), fila = i % 5, abre = (d.tira() + d.tira() - 1) * 0.62
            let a = fila < 2 ? -2.62 + abre : fila < 4 ? -0.55 + abre : d.entre(0.5, 2.6)
            let l = 30 + t * 1080, q = CGPoint(x: fuga.x + cos(a) * l, y: fuga.y + sin(a) * l * 0.70), r = 10 + t * 96 * d.entre(0.45, 1.1)
            let color = Pigmento(fila == 4 ? (d.tira() < 0.5 ? 0xff4a4a : 0xfff0cc) : colores[Int(d.tira() * 7.99)]),
                fuerza = d.entre(0.14, 0.40) * (1.12 - t * 0.62)
            let caja = CGRect(x: q.x - r, y: q.y - r, width: r * 2, height: r * 2)
            p.c.setFillColor(color.cg(fuerza)); p.c.fillEllipse(in: caja)
            p.c.setStrokeColor(color.cg(fuerza * 0.75)); p.c.setLineWidth(max(1, r * 0.05));
            p.c.strokeEllipse(in: caja.insetBy(dx: r * 0.03, dy: r * 0.03))
            // El reflejo en el asfalto mojado
            if q.y < 620, d.tira() < 0.55 {
                for j in 0..<7 {
                    let y = 660 + (620 - q.y) * 0.55 + Double(j) * (14 + t * 22)
                    p.c.setFillColor(color.cg(fuerza * 0.16 * (1 - Double(j) / 8)));
                    p.c.fillEllipse(in: CGRect(x: q.x - r * 0.8 + d.entre(-6, 6), y: y, width: r * 1.6, height: 9 + t * 15))
                }
            }
        }
        p.c.setBlendMode(.normal)
        // Las gotas del cristal: cada una con la luz del revés
        for _ in 0..<74 {
            let r = pow(d.tira(), 2.2) * 19 + 2.4, q = CGPoint(x: d.entre(0, 1500), y: d.entre(0, 1000)),
                caja = CGRect(x: q.x - r, y: q.y - r * 1.12, width: r * 2, height: r * 2.24)
            p.c.setFillColor(Pigmento(0x0a0814).cg(0.20)); p.c.fillEllipse(in: caja)
            p.c.setFillColor(Pigmento(colores[Int(d.tira() * 5.99)]).con(Pigmento(0xffffff), 0.45).cg(0.62))
            p.c.fillEllipse(in: CGRect(x: q.x - r * 0.55, y: q.y + r * 0.12, width: r * 1.1, height: r * 0.72))
            p.c.setFillColor(Pigmento(0xffffff).cg(0.8));
            p.c.fillEllipse(in: CGRect(x: q.x - r * 0.45, y: q.y - r * 0.7, width: r * 0.3, height: r * 0.3))
        }
    }
}

/// Con lo que se pintan: degradados, halos, montes y abetos.
private struct Brocha {
    let c: CGContext
    private static let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

    func cielo(_ tonos: [(Double, UInt32)], de a: Double, a b: Double) {
        guard
            let g = CGGradient(
                colorsSpace: Self.sRGB, colors: tonos.map { Pigmento($0.1).cg() } as CFArray, locations: tonos.map { CGFloat($0.0) })
        else { return }
        c.saveGState(); c.clip(to: CGRect(x: -200, y: a - (a == 0 ? 400 : 0), width: 1900, height: b - a + (a == 0 ? 400 : 400)))
        c.drawLinearGradient(
            g, start: CGPoint(x: 0, y: a), end: CGPoint(x: 0, y: b), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]);
        c.restoreGState()
    }
    func halo(_ o: CGPoint, _ r: Double, _ color: UInt32, _ fuerza: Double) {
        let q = Pigmento(color)
        guard
            let g = CGGradient(
                colorsSpace: Self.sRGB, colors: [q.cg(fuerza), q.cg(fuerza * 0.35), q.cg(0)] as CFArray, locations: [0, 0.4, 1])
        else { return }
        c.drawRadialGradient(g, startCenter: o, startRadius: 0, endCenter: o, endRadius: r, options: [])
    }
    func mancha(_ r: CGRect, _ color: UInt32, _ fuerza: Double) { c.setFillColor(Pigmento(color).cg(fuerza)); c.fillEllipse(in: r) }
    func poligono(_ p: [(Double, Double)], _ color: UInt32, _ fuerza: Double = 1) {
        c.setFillColor(Pigmento(color).cg(fuerza)); c.addLines(between: p.map { CGPoint(x: $0.0, y: $0.1) }); c.closePath(); c.fillPath()
    }
    private func perfil(_ x: Double, _ s: Double) -> Double {
        0.5 + 0.26 * sin(x / 190 + s * 1.9) + 0.15 * sin(x / 71 + s * 4.1) + 0.06 * sin(x / 23 + s * 7.7) + 0.03 * sin(x / 9 + s * 3.3)
    }
    /// Una cresta. Si «cae», baja hacia el agua por la derecha.
    func monte(base: Double, alto: Double, desde: Double, hasta: Double, _ color: UInt32, semilla: Int, cae: Bool) {
        var p = [(desde, 1200.0)]; if cae { p = [(desde, base)] }
        for x in stride(from: desde, through: hasta, by: 4) {
            let f = (x - desde) / (hasta - desde);
            p.append((x, base - alto * perfil(x, Double(semilla)) * (cae ? pow(1 - f, 0.8) * 1.25 : 1)))
        }
        p.append((hasta, cae ? base : 1200)); poligono(p, color)
    }
    func niebla(_ y: Double, _ alto: Double, _ color: UInt32, _ fuerza: Double) {
        let q = Pigmento(color)
        guard let g = CGGradient(colorsSpace: Self.sRGB, colors: [q.cg(0), q.cg(fuerza), q.cg(0)] as CFArray, locations: [0, 0.55, 1])
        else { return }
        c.saveGState(); c.clip(to: CGRect(x: -200, y: y, width: 1900, height: alto))
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: y), end: CGPoint(x: 0, y: y + alto), options: []); c.restoreGState()
    }
    /// Un pico nevado: la cara que mira al sol y la que no, partidas por aristas.
    func pico(x: Double, y: Double, base: Double, medio: Double, luz: UInt32, sombra: UInt32, roca: UInt32, semilla: UInt64) {
        var d = Dado(semilla); let n = 26
        var izq = [(x, y)], der = [(x, y)], arista = [(x, y)]
        for i in 1...n {
            let f = Double(i) / Double(n), h = y + (base - y) * f, dientes = 26 * (1 - f * 0.4)
            izq.append((x - medio * pow(f, 0.92) + d.entre(-1, 1) * dientes, h + d.entre(-9, 9)));
            der.append((x + medio * pow(f, 0.95) + d.entre(-1, 1) * dientes, h + d.entre(-9, 9)))
            arista.append((x + sin(f * 7 + Double(semilla)) * 34 * f + d.entre(-12, 12), h))
        }
        poligono(izq + arista.reversed(), sombra); poligono(der + arista.reversed(), luz)
        // Canales de roca y de sombra, que bajan desde la arista
        for i in 1..<n {
            for (lado, borde) in [(-1.0, izq), (1.0, der)] {
                for _ in 0..<3 {
                    let a = arista[i], b = borde[min(n, i + 1 + Int(d.tira() * 3))], f = d.entre(0.02, 0.9),
                        l = d.entre(26, 96) * (0.5 + Double(i) / Double(n))
                    let px = a.0 + (b.0 - a.0) * f, py = a.1 + (b.1 - a.1) * f, g = d.entre(5, 20)
                    poligono(
                        [(px, py), (px + lado * l * 0.62, py + l), (px + lado * (l * 0.62 - g), py + l + g * 0.4)],
                        lado < 0 ? roca : (d.tira() < 0.6 ? sombra : roca), lado < 0 ? 0.42 : 0.40)
                }
            }
        }
    }
    func abeto(x: Double, pie: Double, alto: Double, _ color: UInt32, _ d: inout Dado) {
        var p = [(x, pie - alto)]; let pisos = max(6, Int(alto / 13)); var otra: [(Double, Double)] = []
        for i in 1...pisos {
            let f = Double(i) / Double(pisos), y = pie - alto + alto * f, a = alto * 0.21 * f * d.entre(0.8, 1.15)
            p.append((x + a, y)); p.append((x + a * 0.42, y - alto / Double(pisos) * 0.25)); otra.append((x - a * d.entre(0.85, 1.1), y));
            otra.append((x - a * 0.42, y - alto / Double(pisos) * 0.25))
        }
        poligono(p + otra.reversed(), color)
    }
    /// La luz que se cuela por el borde del carrete.
    func escape(_ color: UInt32) {
        let q = Pigmento(color)
        guard let g = CGGradient(colorsSpace: Self.sRGB, colors: [q.cg(0.34), q.cg(0.10), q.cg(0)] as CFArray, locations: [0, 0.4, 1])
        else { return }
        c.saveGState(); c.setBlendMode(.screen)
        c.drawRadialGradient(
            g, startCenter: CGPoint(x: -60, y: 210), startRadius: 0, endCenter: CGPoint(x: -60, y: 210), endRadius: 420, options: []);
        c.restoreGState()
    }
    func vineta(_ fuerza: Double) {
        let n = Pigmento(0x05040a)
        guard let g = CGGradient(colorsSpace: Self.sRGB, colors: [n.cg(0), n.cg(0), n.cg(fuerza)] as CFArray, locations: [0, 0.52, 1])
        else { return }
        c.drawRadialGradient(
            g, startCenter: CGPoint(x: 750, y: 480), startRadius: 0, endCenter: CGPoint(x: 750, y: 480), endRadius: 960,
            options: [.drawsAfterEndLocation])
    }
    /// El grano: una loseta de ruido, repetida.
    func grano(_ fuerza: Double) {
        let l = 256; var d = Dado(99); var v = [UInt8](repeating: 0, count: l * l)
        for i in v.indices { v[i] = UInt8(min(255, max(0, 128 + (d.tira() + d.tira() + d.tira() - 1.5) * 118))) }
        guard let gris = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2), let pro = CGDataProvider(data: Data(v) as CFData),
            let im = CGImage(
                width: l, height: l, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: l, space: gris, bitmapInfo: [], provider: pro,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return }
        c.saveGState(); c.setBlendMode(.overlay); c.setAlpha(fuerza * 2)
        c.draw(im, in: CGRect(x: 0, y: 0, width: 300, height: 300), byTiling: true); c.restoreGState()
    }
}

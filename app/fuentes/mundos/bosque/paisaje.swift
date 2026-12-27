// paisaje.swift — el bosque visto desde el aire: el fondo del mundo Bosque. No es una foto ni una descarga: lo dibuja la app, árbol a
// árbol, del tamaño justo de la ventana, con la estación y la luz que toquen. Siempre es el mismo bosque: los números «al azar» salen
// de una semilla fija.
import CoreGraphics
import Foundation

/// Manchas suaves: valen para la hierba, para dónde hay más árboles y para que nada quede recto.
struct Relieve {
    let semilla: Int
    private func nudo(_ x: Int, _ y: Int) -> Double {
        var h = UInt32(truncatingIfNeeded: x &* 374_761_393 &+ y &* 668_265_263 &+ semilla &* 1_274_126_177)
        h = (h ^ (h >> 13)) &* 1_274_126_177
        return Double((h ^ (h >> 16)) & 0xffff) / 65535
    }
    func en(_ x: Double, _ y: Double) -> Double {
        let x0 = x.rounded(.down), y0 = y.rounded(.down), fx = x - x0, fy = y - y0, u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy)
        let i = Int(x0), j = Int(y0)
        let a = nudo(i, j) + (nudo(i + 1, j) - nudo(i, j)) * u, b = nudo(i, j + 1) + (nudo(i + 1, j + 1) - nudo(i, j + 1)) * u
        return a + (b - a) * v
    }
    func capas(_ x: Double, _ y: Double, _ n: Int = 4) -> Double {
        var s = 0.0, a = 0.5, f = 1.0
        for _ in 0..<n { s += a * en(x * f, y * f); a *= 0.5; f *= 2.03 }
        return s / (1 - pow(0.5, Double(n)))
    }
}

/// Una curva que pasa por unos puntos, con lo que mide: por ella va el sendero.
struct Curva {
    let puntos: [CGPoint], largos: [Double]
    var largo: Double { largos.last ?? 0 }
    init(por q: [CGPoint], cada: Int = 28) {
        var p: [CGPoint] = []
        for i in 0..<max(0, q.count - 1) {
            let a = q[max(0, i - 1)], b = q[i], c = q[i + 1], d = q[min(q.count - 1, i + 2)]
            for k in 0..<cada {
                let t = Double(k) / Double(cada), t2 = t * t, t3 = t2 * t
                let f = { (a: Double, b: Double, c: Double, d: Double) in
                    0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (3 * b - a - 3 * c + d) * t3)
                }
                p.append(CGPoint(x: f(a.x, b.x, c.x, d.x), y: f(a.y, b.y, c.y, d.y)))
            }
        }
        if let u = q.last { p.append(u) }
        puntos = p
        var l = [0.0]; for i in 1..<max(1, p.count) { l.append(l[i - 1] + hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y)) }
        largos = l
    }
    /// El punto a una parte del camino (0…1) y hacia dónde va.
    func en(_ f: Double) -> (p: CGPoint, hacia: Double) {
        let l = min(1, max(0, f)) * largo
        var i = 1; while i < largos.count - 1 && largos[i] < l { i += 1 }
        let a = puntos[i - 1], b = puntos[i], k = (l - largos[i - 1]) / max(0.001, largos[i] - largos[i - 1])
        return (CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k), atan2(b.y - a.y, b.x - a.x))
    }
}

struct Paisaje {
    enum Epoca: String, CaseIterable { case primavera, verano, otono, invierno }
    enum Luz: String, CaseIterable { case manana, dia, tarde, noche }
    var ancho: Double, alto: Double, epoca = Epoca.verano, luz = Luz.dia
    /// Por dónde pasa el sendero, en puntos de la ventana. Con menos de dos no hay sendero: solo bosque.
    var sendero: [CGPoint] = []
    /// Dónde acaba la tierra; sin costa, todo es bosque (el iPhone, los widgets, las cabeceras).
    var costa: Double?
    var conLago = true, escala = 2.0

    private var nieva: Bool { epoca == .invierno }

    // MARK: los colores de cada estación

    private struct Paleta {
        var hierba: (Pigmento, Pigmento), claro: (Pigmento, Pigmento), sombra: Pigmento, abeto: (Pigmento, Pigmento), borde: Pigmento,
            tierra: Pigmento, agua: (Pigmento, Pigmento), roca: (Pigmento, Pigmento), mar: (Pigmento, Pigmento)
        var hojas: [(Pigmento, Pigmento)], frondosos: Double
    }
    private var paleta: Paleta {
        let mar = (Pigmento(0x9fb4c4), Pigmento(0xdfdbe4)), roca = (Pigmento(0x5b4a3c), Pigmento(0xb59a7e))
        switch epoca {
        case .verano:
            return Paleta(
                hierba: (Pigmento(0x27431a), Pigmento(0x4a6f27)), claro: (Pigmento(0x6d9a3c), Pigmento(0x93bd55)),
                sombra: Pigmento(0x0b1a0c),
                abeto: (Pigmento(0x0d2412), Pigmento(0x54823a)), borde: Pigmento(0xffffff), tierra: Pigmento(0xb99f7c),
                agua: (Pigmento(0x04202f), Pigmento(0x1c5a78)), roca: roca, mar: mar,
                hojas: [(Pigmento(0x1a3a14), Pigmento(0x6f9a3f)), (Pigmento(0x23451a), Pigmento(0x86ad4c))], frondosos: 0.10)
        case .primavera:
            return Paleta(
                hierba: (Pigmento(0x2f5222), Pigmento(0x5f8a35)), claro: (Pigmento(0x84b24d), Pigmento(0xaed072)),
                sombra: Pigmento(0x0e2110),
                abeto: (Pigmento(0x102b16), Pigmento(0x619446)), borde: Pigmento(0xffffff), tierra: Pigmento(0xc4ab88),
                agua: (Pigmento(0x07293a), Pigmento(0x2a718c)), roca: roca, mar: mar,
                hojas: [
                    (Pigmento(0x2f5a1f), Pigmento(0xa6cf62)), (Pigmento(0x8f5a6c), Pigmento(0xf3c6d4)),
                    (Pigmento(0x3b6a26), Pigmento(0xc3de7a)),
                ], frondosos: 0.22)
        case .otono:
            return Paleta(
                hierba: (Pigmento(0x3d3f1c), Pigmento(0x72682c)), claro: (Pigmento(0x9a9445), Pigmento(0xc3b260)),
                sombra: Pigmento(0x17150a),
                abeto: (Pigmento(0x10241a), Pigmento(0x4a7044)), borde: Pigmento(0xffffff), tierra: Pigmento(0xb8946a),
                agua: (Pigmento(0x08222f), Pigmento(0x2b6176)), roca: roca, mar: (Pigmento(0xa9b0ba), Pigmento(0xe6dcd8)),
                hojas: [
                    (Pigmento(0x6d2c0d), Pigmento(0xe58a2c)), (Pigmento(0x7c4a0c), Pigmento(0xf2b83f)),
                    (Pigmento(0x5a1c12), Pigmento(0xc9492a)),
                    (Pigmento(0x5b5516), Pigmento(0xc9bd4a)),
                ], frondosos: 0.52)
        case .invierno:
            return Paleta(
                hierba: (Pigmento(0xa9bccd), Pigmento(0xdfe8f0)), claro: (Pigmento(0xe3ebf3), Pigmento(0xfafcff)),
                sombra: Pigmento(0x35506b),
                abeto: (Pigmento(0x0f2a27), Pigmento(0x3f6a5b)), borde: Pigmento(0x4a6c80), tierra: Pigmento(0xcbd6e1),
                agua: (Pigmento(0x7ea4bc), Pigmento(0xc7dde9)), roca: (Pigmento(0x565a63), Pigmento(0xd4dbe4)),
                mar: (Pigmento(0x9fb6c9), Pigmento(0xe4e9f1)),
                hojas: [(Pigmento(0x5a5148), Pigmento(0xa79c90))], frondosos: 0.06)
        }
    }

    // MARK: pintarlo

    func pinta() -> CGImage? {
        let s = escala, W = ancho, H = alto, p = paleta
        guard W > 40, H > 40, let srgb = CGColorSpace(name: CGColorSpace.sRGB),
            let c = CGContext(
                data: nil, width: Int(W * s), height: Int(H * s), bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        c.scaleBy(x: s, y: s); c.interpolationQuality = .medium
        // Todo se piensa de arriba abajo, como la ventana; Core Graphics va al revés, así que se da la vuelta aquí
        c.translateBy(x: 0, y: H); c.scaleBy(x: 1, y: -1)
        let curva = sendero.count > 1 ? Curva(por: sendero) : nil
        let zonas = Zonas(ancho: W, alto: H, curva: curva, orilla: costa, conLago: conLago)
        suelo(c, zonas, p); if costa != nil { mar(c, zonas, p) }
        if conLago { lago(c, zonas, p); pista(c, zonas, p) }
        claros(c, zonas, p)
        arboles(c, zonas, p); if let curva { cabana(c, curva) }
        nubes(c, zonas, p)
        ambiente(c, zonas); luces(c, zonas, curva)
        return c.makeImage()
    }

    /// Dónde hay qué: el lago, la costa, los claros. Los árboles preguntan aquí antes de salir.
    struct Zonas {
        let ancho: Double, alto: Double, curva: Curva?, orilla: Double?
        let lago: [CGPoint], pista: Curva
        private let ruido = Relieve(semilla: 7)
        private let mapa: [UInt8], mw: Int, mh: Int, paso = 3.0
        init(ancho W: Double, alto H: Double, curva: Curva?, orilla: Double?, conLago: Bool) {
            ancho = W; alto = H; self.curva = curva; self.orilla = orilla
            let r = Relieve(semilla: 21), o = CGPoint(x: W * 0.13, y: H * 0.17), rx = min(W * 0.13, 190), ry = min(H * 0.15, 150)
            lago = (0..<44).map { i in
                let a = Double(i) / 44 * 2 * .pi, k = 0.42 + 1.05 * r.capas(cos(a) * 1.25 + 5, sin(a) * 1.25 + 5, 3) + 0.10 * sin(a * 3 + 1)
                return CGPoint(x: o.x + cos(a) * rx * k, y: o.y + sin(a) * ry * k)
            }
            pista = Curva(por: [
                CGPoint(x: W * 0.10, y: H * 1.05), CGPoint(x: W * 0.22, y: H * 0.90), CGPoint(x: W * 0.40, y: H * 0.80),
                CGPoint(x: W * 0.60, y: H * 0.70), CGPoint(x: W * 0.68, y: H * 0.80), CGPoint(x: W * 0.66, y: H * 0.95),
                CGPoint(x: W * 0.70, y: H * 1.06),
            ])
            // El mapa de lo que no es bosque, en pequeño
            let paso = 3.0, w = Int(W / paso) + 1, h = Int(H / paso) + 1, lago = lago, pista = pista
            mw = w; mh = h
            var m = [UInt8](repeating: 0, count: w * h)
            m.withUnsafeMutableBytes { b in
                guard
                    let g = CGContext(
                        data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                        space: CGColorSpaceCreateDeviceGray(),
                        bitmapInfo: CGImageAlphaInfo.none.rawValue)
                else { return }
                g.translateBy(x: 0, y: Double(h)); g.scaleBy(x: 1 / paso, y: -1 / paso)
                g.setFillColor(gray: 1, alpha: 1); g.setStrokeColor(gray: 1, alpha: 1); g.setLineCap(.round); g.setLineJoin(.round)
                if conLago {
                    g.addPath(Self.suave(lago)); g.fillPath(); g.addPath(Self.suave(lago)); g.setLineWidth(12); g.strokePath()
                    g.addLines(between: pista.puntos); g.setLineWidth(15); g.strokePath()
                }
                if let curva { g.addPath(Self.banda(curva, extra: 9)); g.fillPath() }
            }
            mapa = m
        }
        /// Por dónde va la costa a cada altura: a la derecha, comiéndose la ventana según se baja.
        func costa(_ y: Double) -> Double {
            guard let orilla else { return ancho + 400 }
            return orilla + 110 * (sin(y / alto * 2.5 + 0.15) - 0.75) + (ruido.capas(y / 118, 3.2, 3) - 0.5) * 150
                + (ruido.capas(y / 26, 8.1, 3) - 0.5) * 34
        }
        func libre(_ x: Double, _ y: Double, copa: Double = 0) -> Bool {
            if copa > 0, !libre(x, y - copa) || !libre(x, y - copa * 0.5) { return false }
            guard x < costa(y) - 13 else { return false }
            let i = Int(x / paso), j = Int(y / paso)
            return i < 0 || j < 0 || i >= mw || j >= mh || mapa[j * mw + i] < 90
        }
        static func suave(_ q: [CGPoint]) -> CGPath {
            let p = CGMutablePath(); guard q.count > 2 else { return p }
            let medio = { (a: CGPoint, b: CGPoint) in CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
            p.move(to: medio(q[q.count - 1], q[0]))
            for i in 0..<q.count { p.addQuadCurve(to: medio(q[i], q[(i + 1) % q.count]), control: q[i]) }
            p.closeSubpath(); return p
        }
        /// El claro del sendero: la curva con su ancho, que cambia un poco por el camino.
        static func orillas(_ v: Curva, extra: Double = 0) -> [CGPoint] {
            let n = 90; var a: [CGPoint] = [], b: [CGPoint] = []
            for i in 0...n {
                let f = Double(i) / Double(n), (p, h) = v.en(f)
                let w = 25 + 8 * sin(f * 9.5 + 0.6) + 5 * sin(f * 23) + 13 * pow(abs(2 * f - 1), 6) + extra
                a.append(CGPoint(x: p.x - sin(h) * w, y: p.y + cos(h) * w * 0.86));
                b.append(CGPoint(x: p.x + sin(h) * w, y: p.y - cos(h) * w * 0.86))
            }
            // Las puntas, redondas
            func punta(_ f: Double, _ s: Double) -> [CGPoint] {
                let (p, h) = v.en(f), w = 25 + 8 * sin(f * 9.5 + 0.6) + 5 * sin(f * 23) + 13 + extra
                return (1..<12).map { k in
                    let g = h + s * (.pi / 2 - Double(k) / 12 * .pi);
                    return CGPoint(x: p.x + cos(g) * w * (s > 0 ? 1 : 1), y: p.y + sin(g) * w * 0.86)
                }
            }
            return a + punta(1, 1) + b.reversed()
                + punta(0, 1).map { q in
                    let p = v.en(0).p; return CGPoint(x: 2 * p.x - q.x, y: 2 * p.y - q.y)
                }
        }
        static func banda(_ v: Curva, extra: Double = 0) -> CGPath { suave(orillas(v, extra: extra)) }
    }

    /// La tierra de debajo, con sus manchas. Se calcula en pequeño y se amplía: así sale suave y no cuesta nada.
    private func suelo(_ c: CGContext, _ z: Zonas, _ p: Paleta) {
        let paso = 3.0, w = Int(ancho / paso) + 1, h = Int(alto / paso) + 1, r = Relieve(semilla: 11), r2 = Relieve(semilla: 12)
        var px = [UInt8](repeating: 255, count: w * h * 4)
        for j in 0..<h {
            for i in 0..<w {
                let x = Double(i) * paso, y = Double(j) * paso, n = r.capas(x / 130, y / 90, 4), m = r2.capas(x / 14, y / 10, 2)
                let k = p.hierba.0.con(p.hierba.1, (n - 0.25) * 1.5 + (m - 0.5) * 0.5), q = (j * w + i) * 4
                px[q] = UInt8(k.r * 255); px[q + 1] = UInt8(k.g * 255); px[q + 2] = UInt8(k.b * 255)
            }
        }
        imagen(px, w, h).map { c.draw(volcada: $0, en: CGRect(x: 0, y: 0, width: Double(w) * paso, height: Double(h) * paso)) }
    }
    private func imagen(_ px: [UInt8], _ w: Int, _ h: Int, conAlfa: Bool = false) -> CGImage? {
        guard let d = CGDataProvider(data: Data(px) as CFData), let e = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(
            width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: e,
            bitmapInfo: CGBitmapInfo(rawValue: (conAlfa ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue), provider: d,
            decode: nil, shouldInterpolate: true,
            intent: .defaultIntent)
    }

    /// A la derecha la tierra se acaba: rocas, espuma y un mar que se pierde en la niebla. Encima van los paneles claros.
    private func mar(_ c: CGContext, _ z: Zonas, _ p: Paleta) {
        let orilla = stride(from: -20.0, through: alto + 20, by: 5).map { CGPoint(x: z.costa($0), y: $0) }
        let agua = CGMutablePath();
        agua.addLines(between: orilla + [CGPoint(x: ancho + 40, y: alto + 20), CGPoint(x: ancho + 40, y: -20)]); agua.closeSubpath()
        c.saveGState(); c.addPath(agua); c.clip()
        let g = CGGradient(
            colorsSpace: nil, colors: [p.mar.0.cg(), p.mar.0.con(p.mar.1, 0.62).cg(), p.mar.1.cg(), p.mar.1.cg()] as CFArray,
            locations: [0, 0.16, 0.45, 1])!
        c.drawLinearGradient(
            g, start: CGPoint(x: (costa ?? ancho) - 40, y: alto * 0.45), end: CGPoint(x: ancho * 1.02, y: alto * 0.55),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        // Las olas que llegan
        var d = Dado(5)
        for k in 0..<4 {
            let l = CGMutablePath(), sep = 6 + Double(k) * 13
            for (i, q) in orilla.enumerated() {
                let x = q.x + sep + sin(Double(i) * 0.33 + Double(k) * 2) * 4 + d.entre(-1.5, 1.5)
                if i == 0 { l.move(to: CGPoint(x: x, y: q.y)) } else { l.addLine(to: CGPoint(x: x, y: q.y)) }
            }
            c.addPath(l); c.setStrokeColor(Pigmento(0xffffff).cg(0.62 - Double(k) * 0.14)); c.setLineWidth(5.5 - Double(k) * 1.1);
            c.strokePath()
        }
        c.restoreGState()
        // Las rocas, de atrás adelante: cada una con su cara al sol, su cara en sombra y la sombra que echa
        for y in stride(from: -10.0, through: alto + 16, by: 3.1) {
            for _ in 0..<3 {
                let g = pow(d.tira(), 2.6), x = z.costa(y) + d.entre(-20, 13) - g * 10, t = (3 + g * 19) * (0.7 + y / alto * 0.5),
                    tono = d.tira()
                let lados = 6,
                    base = (0..<lados).map { i -> CGPoint in
                        let a = Double(i) / Double(lados) * 2 * .pi + d.entre(-0.3, 0.3);
                        return CGPoint(x: x + cos(a) * t, y: y + sin(a) * t * 0.72)
                    }
                c.setFillColor(p.sombra.cg(0.34)); c.addPath(poli(base.map { CGPoint(x: $0.x + t * 0.4, y: $0.y + t * 0.45) }));
                c.fillPath()
                c.setFillColor(p.roca.0.con(p.roca.1, tono * 0.35).cg()); c.addPath(poli(base)); c.fillPath()
                c.setFillColor(p.roca.0.con(p.roca.1, 0.55 + tono * 0.45).cg())
                c.addPath(poli(base.map { CGPoint(x: x + ($0.x - x) * 0.66 - t * 0.16, y: y + ($0.y - y) * 0.62 - t * 0.26) }));
                c.fillPath()
            }
        }
    }
    private func poli(_ q: [CGPoint]) -> CGPath { let p = CGMutablePath(); p.addLines(between: q); p.closeSubpath(); return p }

    private func lago(_ c: CGContext, _ z: Zonas, _ p: Paleta) {
        let f = Zonas.suave(z.lago), b = f.boundingBox
        c.saveGState(); c.addPath(f); c.setStrokeColor(p.tierra.con(p.sombra, 0.35).cg(0.9)); c.setLineWidth(7); c.strokePath();
        c.restoreGState()
        c.saveGState(); c.addPath(f); c.clip()
        c.drawLinearGradient(
            CGGradient(
                colorsSpace: nil, colors: [p.agua.0.cg(), p.agua.0.con(p.agua.1, 0.6).cg(), p.agua.1.cg()] as CFArray,
                locations: [0, 0.55, 1])!,
            start: CGPoint(x: b.midX, y: b.minY), end: CGPoint(x: b.midX + b.width * 0.2, y: b.maxY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        for (w, a) in [(26.0, 0.10), (16, 0.12), (8, 0.18)] {
            c.addPath(f); c.setStrokeColor(p.agua.1.con(Pigmento(0xffffff), 0.35).cg(a)); c.setLineWidth(w); c.strokePath()
        }
        var d = Dado(9)
        for _ in 0..<Int(b.height * 1.6) {
            let y = d.entre(b.minY, b.maxY), x = d.entre(b.minX, b.maxX), l = d.entre(6, 34)
            c.setFillColor(Pigmento(0xffffff).cg(d.entre(0.02, nieva ? 0.22 : 0.10)));
            c.fill(CGRect(x: x, y: y, width: l, height: d.entre(0.4, 1)))
        }
        c.restoreGState()
    }

    private func pista(_ c: CGContext, _ z: Zonas, _ p: Paleta) {
        c.saveGState(); c.setLineCap(.round); c.setLineJoin(.round)
        for (w, k, a) in [(8.0, p.sombra, 0.28), (5.6, p.tierra.con(p.sombra, 0.25), 1.0), (3.8, p.tierra, 1.0)] {
            c.addLines(between: z.pista.puntos); c.setLineWidth(w); c.setStrokeColor(k.cg(a)); c.strokePath()
        }
        c.restoreGState()
    }

    /// Las praderas y el claro del sendero: hierba más clara, con las pasadas del segador y su borde de puntos.
    private func claros(_ c: CGContext, _ z: Zonas, _ p: Paleta) {
        var d = Dado(31)
        guard let v = z.curva else { return }
        let b = Zonas.banda(v)
        for (e, a) in [(30.0, 0.16), (22, 0.2), (14, 0.26)] {
            c.addPath(Zonas.banda(v, extra: e)); c.setFillColor(p.hierba.1.con(p.claro.0, 0.45).cg(a)); c.fillPath()
        }
        c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 0), blur: 16 * escala, color: p.sombra.cg(0.5))
        c.addPath(b); c.setFillColor(p.claro.0.cg()); c.fillPath(); c.restoreGState()
        c.saveGState(); c.addPath(b); c.clip()
        let caja = b.boundingBox
        for (i, x) in stride(from: caja.minX - caja.height, to: caja.maxX, by: 17).enumerated() where i % 2 == 0 {
            c.addPath(
                poli([
                    CGPoint(x: x, y: caja.maxY), CGPoint(x: x + 17, y: caja.maxY), CGPoint(x: x + 17 + caja.height * 0.5, y: caja.minY),
                    CGPoint(x: x + caja.height * 0.5, y: caja.minY),
                ]));
            c.setFillColor(p.claro.1.cg(0.42)); c.fillPath()
        }
        c.restoreGState()
        motas(c, b, p, &d)
        // El borde: rayitas blancas, una detrás de otra
        let o = Zonas.orillas(v) + [Zonas.orillas(v)[0]], borde = Curva(por: o, cada: 3), n = Int(borde.largo / 5.4)
        c.setFillColor(p.borde.cg(nieva ? 0.75 : 0.95))
        for i in 0..<n {
            let (q, h) = borde.en(Double(i) / Double(n)); c.saveGState(); c.translateBy(x: q.x, y: q.y); c.rotate(by: h + .pi / 2)
            c.addPath(
                CGPath(
                    roundedRect: CGRect(x: -2.6, y: -0.85, width: 5.2, height: 1.7), cornerWidth: 0.85, cornerHeight: 0.85, transform: nil));
            c.fillPath()
            c.restoreGState()
        }
    }
    /// Briznas, y en primavera flores.
    private func motas(_ c: CGContext, _ f: CGPath, _ p: Paleta, _ d: inout Dado) {
        let b = f.boundingBox
        c.saveGState(); c.addPath(f); c.clip()
        for _ in 0..<Int(b.width * b.height / 34) {
            let q = CGPoint(x: d.entre(b.minX, b.maxX), y: d.entre(b.minY, b.maxY))
            c.setFillColor((d.tira() < 0.5 ? p.claro.1 : p.hierba.0).cg(d.entre(0.05, 0.22)));
            c.fill(CGRect(x: q.x, y: q.y, width: 0.8, height: d.entre(1, 2.6)))
        }
        if epoca == .primavera {
            let flores = [Pigmento(0xffffff), Pigmento(0xffe27a), Pigmento(0xf7a8c4), Pigmento(0xc9b3ff)]
            for _ in 0..<Int(b.width * b.height / 420) {
                let t = d.entre(0.7, 1.5), q = CGPoint(x: d.entre(b.minX, b.maxX), y: d.entre(b.minY, b.maxY))
                c.setFillColor(flores[Int(d.tira() * 3.99)].cg(0.95));
                c.fillEllipse(in: CGRect(x: q.x, y: q.y, width: t * 1.6, height: t * 1.3))
            }
        }
        c.restoreGState()
    }

    // MARK: los árboles

    /// Unos cuantos árboles pintados con detalle, y luego se plantan miles, cada uno de su tamaño.
    private func arboles(_ c: CGContext, _ z: Zonas, _ p: Paleta) {
        var d = Dado(77)
        let abetos = (0..<14).compactMap { i in
            Self.abeto(p.abeto.0, p.abeto.1, nieve: nieva, semilla: UInt64(100 + i), tono: Double(i % 7) / 6)
        }
        let hojas = (0..<12).compactMap { i -> CGImage? in
            let h = p.hojas[i % p.hojas.count]; return Self.frondoso(h.0, h.1, pelado: nieva, semilla: UInt64(300 + i))
        }
        let r = Relieve(semilla: 41), r2 = Relieve(semilla: 42)
        struct Arbol { let x: Double, y: Double, t: Double, im: CGImage, abeto: Bool }
        var todos: [Arbol] = []
        var y = -6.0
        while y < alto + 46 {
            let k = (0.62 + 0.46 * (y / alto)) * 1.42, paso = 11.2 * k
            var x = -10 + d.entre(0, paso)
            while x < ancho + 16 {
                let qx = x + d.entre(-0.45, 0.45) * paso, qy = y + d.entre(-0.5, 0.5) * paso * 0.8
                let espeso = r.capas(qx / 120, qy / 86, 3)
                if d.tira() < (espeso - 0.27) * 3.6, z.libre(qx, qy, copa: 27 * k) {
                    let esAbeto = d.tira() > p.frondosos * (0.35 + 1.5 * r2.capas(qx / 90, qy / 70, 2))
                    let t = k * d.entre(0.66, 1.2) * (0.72 + espeso * 0.5)
                    todos.append(
                        Arbol(
                            x: qx, y: qy, t: t, im: esAbeto ? abetos[Int(d.tira() * 13.99)] : hojas[Int(d.tira() * 11.99)], abeto: esAbeto))
                }
                x += paso
            }
            y += paso * 0.62
        }
        todos.sort { $0.y < $1.y }
        // Primero todas las sombras, hacia abajo a la derecha: son las que dan altura al borde de los claros
        c.saveGState()
        for a in todos {
            let h = (a.abeto ? 34 : 22) * a.t
            c.setFillColor(p.sombra.cg(nieva ? 0.16 : 0.24))
            c.addPath(
                poli([
                    CGPoint(x: a.x - 5 * a.t, y: a.y - 1), CGPoint(x: a.x + 5 * a.t, y: a.y + 3 * a.t),
                    CGPoint(x: a.x + h * 0.66, y: a.y + h * 0.36),
                ]));
            c.fillPath()
            c.fillEllipse(in: CGRect(x: a.x - 7 * a.t, y: a.y - 3.4 * a.t, width: 15 * a.t, height: 7.4 * a.t))
        }
        c.restoreGState()
        for a in todos {
            let w = 26 * a.t, h = 46 * a.t
            c.draw(volcada: a.im, en: CGRect(x: a.x - w / 2, y: a.y - h * 0.90, width: w, height: h))
        }
    }

    private static func lienzo(_ w: Double, _ h: Double, _ s: Double, _ f: (CGContext) -> Void) -> CGImage? {
        guard let e = CGColorSpace(name: CGColorSpace.sRGB),
            let c = CGContext(
                data: nil, width: Int(w * s), height: Int(h * s), bitsPerComponent: 8, bytesPerRow: 0, space: e,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        c.scaleBy(x: s, y: s); c.translateBy(x: 0, y: h); c.scaleBy(x: 1, y: -1); f(c); return c.makeImage()
    }
    /// Un abeto desde un dron: pisos de ramas, de abajo arriba, con la luz por la izquierda.
    private static func abeto(_ oscuro: Pigmento, _ claro: Pigmento, nieve: Bool, semilla: UInt64, tono: Double) -> CGImage? {
        lienzo(26, 46, 4) { c in
            var d = Dado(semilla)
            let cx = 13.0, pie = 41.5, alto = d.entre(33, 38), radio = d.entre(8.6, 10.6), pisos = 9
            let claro = claro.con(oscuro, 0.18 * tono), blanco = Pigmento(0xf4f9ff)
            for k in 0..<pisos {
                let f = Double(k) / Double(pisos), cy = pie - 4 - alto * (0.04 + 0.92 * f), r = radio * pow(1 - f, 0.82) + 0.9,
                    n = Int(30 - 15 * f)
                var ramas: [Double] = (0..<n).map { Double($0) / Double(n) * Double.vuelta + d.entre(-0.1, 0.1) }
                ramas.sort { sin($0) < sin($1) }
                for a in ramas {
                    let l = r * d.entre(0.82, 1.16), x = cx + cos(a) * l, y = cy + sin(a) * l * 0.46 + r * 0.36
                    let luz = 0.5 - 0.5 * cos(a - 0.45), q = min(1, max(0, luz * 0.72 + f * 0.3 + d.entre(-0.16, 0.16) - 0.06)),
                        g = r * 0.17 + 0.42
                    var k = oscuro.con(claro, q)
                    if nieve, d.tira() < 0.46 + f * 0.3 { k = k.con(blanco, 0.38 + q * 0.6) }
                    let nx = -sin(a) * g, ny = cos(a) * g * 0.6
                    let t = CGMutablePath()
                    t.addLines(between: [
                        CGPoint(x: cx + nx * 0.8, y: cy - r * 0.12 + ny * 0.8), CGPoint(x: x, y: y),
                        CGPoint(x: cx - nx * 0.8, y: cy - r * 0.12 - ny * 0.8),
                    ])
                    t.closeSubpath(); c.addPath(t); c.setFillColor(k.cg()); c.fillPath()
                    c.setStrokeColor(k.con(nieve ? blanco : claro, 0.35).cg(0.7)); c.setLineWidth(0.3)
                    c.move(to: CGPoint(x: cx + cos(a) * l * 0.35, y: cy + sin(a) * l * 0.16 + r * 0.06));
                    c.addLine(to: CGPoint(x: x, y: y)); c.strokePath()
                }
            }
            // La punta
            c.setStrokeColor((nieve ? blanco : claro).cg()); c.setLineWidth(0.7); c.setLineCap(.round)
            c.move(to: CGPoint(x: cx, y: pie - 4 - alto)); c.addLine(to: CGPoint(x: cx, y: pie - 6.4 - alto)); c.strokePath()
        }
    }
    /// Uno de hoja ancha: la copa a base de matas. En invierno, solo ramas.
    private static func frondoso(_ oscuro: Pigmento, _ claro: Pigmento, pelado: Bool, semilla: UInt64) -> CGImage? {
        lienzo(26, 46, 4) { c in
            var d = Dado(semilla)
            let o = CGPoint(x: 13, y: 31), r = d.entre(7.6, 9.6)
            if pelado {
                c.setLineCap(.round)
                for _ in 0..<46 {
                    let a = d.entre(0, Double.vuelta), l = r * d.entre(0.4, 1.05), lado = cos(a) * l, hondo = sin(a) * l, cae = l * 0.35,
                        m = CGPoint(x: Double(o.x) + lado * 0.5, y: Double(o.y) + 3 - cae + hondo * 0.25)
                    c.move(to: CGPoint(x: o.x, y: o.y + 8));
                    c.addQuadCurve(to: CGPoint(x: Double(o.x) + lado, y: Double(o.y) - cae + hondo * 0.55), control: m)
                    c.setStrokeColor(oscuro.con(claro, d.tira()).cg(0.75)); c.setLineWidth(d.entre(0.25, 0.6)); c.strokePath()
                }
                return
            }
            for k in 0..<130 {
                let f = Double(k) / 130, a = d.entre(0, 2 * .pi), l = r * sqrt(d.tira()) * (1.02 - 0.34 * f), x = o.x + cos(a) * l,
                    y = o.y + sin(a) * l * 0.78 - f * 3.2
                let luz = 0.5 + 0.5 * ((o.x - x) * 0.6 + (o.y - y) * 0.9) / r, t = d.entre(1.1, 2.5) * (1.12 - 0.45 * f)
                c.setFillColor(oscuro.con(claro, luz * 0.7 + f * 0.32 + d.entre(-0.18, 0.18)).cg());
                c.fillEllipse(in: CGRect(x: x - t, y: y - t * 0.8, width: 2 * t, height: 1.6 * t))
            }
        }
    }

    /// La casa de la que sale el sendero. De noche, con la luz dada.
    private func cabana(_ c: CGContext, _ v: Curva) {
        let o = v.en(0.012).p, x = o.x - 6, y = o.y + 3, noche = luz == .noche || luz == .tarde
        let P = { (a: Double, b: Double) in CGPoint(x: x + a, y: y + b) }
        c.setFillColor(paleta.sombra.cg(0.35)); c.addPath(poli([P(-16, 9), P(16, 12), P(33, 20), P(4, 20)])); c.fillPath()
        let pared = Pigmento(0x7a4a2a), osc = Pigmento(0x4d2c18), teja = nieva ? Pigmento(0xeef4fa) : Pigmento(0x6b3327),
            teja2 = nieva ? Pigmento(0xc3d2e0) : Pigmento(0x4c221b)
        let relleno = { (q: [CGPoint], k: Pigmento) in
            c.setFillColor(k.cg()); c.addPath(self.poli(q)); c.fillPath()
        }
        relleno([P(-16, -5), P(0, -1), P(0, 12), P(-16, 8)], pared); relleno([P(0, -1), P(18, -6), P(18, 7), P(0, 12)], osc)
        relleno([P(-16, -5), P(-8, -15), P(0, -1)], pared)
        relleno([P(-8, -16), P(10, -21), P(20, -5), P(1, 0)], teja2);
        relleno([P(-8, -16), P(-18, -4), P(-15.6, -3.6), P(-7.6, -13.4)], teja)
        relleno([P(-8, -16), P(10, -21), P(11.6, -18.4), P(-6.6, -13.6)], teja)
        relleno([P(4, -24), P(8, -25), P(8, -17), P(4, -16)], Pigmento(0x8d7f74))
        let cristal = noche ? Pigmento(0xffd27a) : Pigmento(0x9cc4d6)
        relleno([P(-12.4, -0.6), P(-8.4, 0.4), P(-8.4, 4.6), P(-12.4, 3.6)], cristal);
        relleno([P(4, 1), P(8, -0.1), P(8, 4.4), P(4, 5.5)], cristal)
        relleno([P(11.4, -0.8), P(14.8, -1.7), P(14.8, 7.9), P(11.4, 8.8)], osc.con(Pigmento(0x000000), 0.35))
    }

    /// La sombra de las nubes: sin ella todo el bosque tiene la misma luz y parece una alfombra.
    private func nubes(_ c: CGContext, _ z: Zonas, _ p: Paleta) {
        let paso = 8.0, w = Int(ancho / paso) + 1, h = Int(alto / paso) + 1, r = Relieve(semilla: 63)
        var px = [UInt8](repeating: 0, count: w * h * 4)
        for j in 0..<h {
            for i in 0..<w {
                let x = Double(i) * paso, y = Double(j) * paso, n = min(1, max(0, (r.capas(x / 300, y / 170, 3) - 0.46) * 4)),
                    q = (j * w + i) * 4
                let mar = min(1, max(0, (z.costa(y) - x) / 40 + 0.4)), a = n * mar * (nieva ? 0.24 : 0.42)
                px[q] = UInt8(p.sombra.r * a * 255); px[q + 1] = UInt8(p.sombra.g * a * 255); px[q + 2] = UInt8(p.sombra.b * a * 255);
                px[q + 3] = UInt8(a * 255)
            }
        }
        imagen(px, w, h, conAlfa: true).map {
            c.draw(volcada: $0, en: CGRect(x: 0, y: 0, width: Double(w) * paso, height: Double(h) * paso))
        }
    }

    // MARK: la luz

    private func ambiente(_ c: CGContext, _ z: Zonas) {
        let todo = CGRect(x: 0, y: 0, width: ancho, height: alto)
        let baña = { (k: Pigmento, a: Double, m: CGBlendMode) in
            c.saveGState(); c.setBlendMode(m); c.setFillColor(k.cg(a)); c.fill(todo); c.restoreGState()
        }
        let raso = { (de: Pigmento, a1: Double, hasta: Pigmento, a2: Double, m: CGBlendMode, p: CGPoint, q: CGPoint) in
            c.saveGState(); c.setBlendMode(m)
            c.drawLinearGradient(
                CGGradient(colorsSpace: nil, colors: [de.cg(a1), hasta.cg(a2)] as CFArray, locations: [0, 1])!, start: p, end: q,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            c.restoreGState()
        }
        let ai = CGPoint(x: 0, y: 0), bd = CGPoint(x: ancho * 0.8, y: alto)
        switch luz {
        case .manana:
            raso(Pigmento(0xffd9a0), 0.42, Pigmento(0x8fb0d8), 0.18, .softLight, ai, bd);
            raso(Pigmento(0xfff0d8), 0.24, Pigmento(0xffffff), 0, .screen, ai, CGPoint(x: ancho * 0.5, y: alto * 0.6))
        case .dia: raso(Pigmento(0xfffbe8), 0.16, Pigmento(0x000000), 0.10, .softLight, ai, bd)
        case .tarde:
            baña(Pigmento(0xe3a07a), 0.55, .multiply); raso(Pigmento(0xffb36b), 0.5, Pigmento(0x5b3a86), 0.55, .softLight, ai, bd)
            raso(Pigmento(0xff9a5a), 0.16, Pigmento(0x3d2a6b), 0.26, .normal, ai, bd)
        case .noche:
            baña(Pigmento(nieva ? 0x3f5a8c : 0x34507c), nieva ? 0.95 : 0.9, .multiply);
            raso(Pigmento(0x86a9ea), 0.13, Pigmento(0x030614), 0.42, .normal, ai, bd)
        }
    }
    /// Lo que alumbra, encima de la oscuridad: la casa, los farolillos del sendero y la luna en el lago.
    private func luces(_ c: CGContext, _ z: Zonas, _ v: Curva?) {
        guard luz == .noche || luz == .tarde else { return }
        let f = luz == .noche ? 1.0 : 0.55, calor = Pigmento(0xffb64d)
        let halo = { (q: CGPoint, r: Double, k: Pigmento, a: Double) in
            c.drawRadialGradient(
                CGGradient(colorsSpace: nil, colors: [k.cg(a), k.cg(a * 0.32), k.cg(0)] as CFArray, locations: [0, 0.35, 1])!,
                startCenter: q, startRadius: 0,
                endCenter: q, endRadius: r, options: [])
        }
        c.saveGState(); c.setBlendMode(.plusLighter)
        if let v {
            let o = Zonas.orillas(v), borde = Curva(por: o + [o[0]], cada: 3), n = Int(borde.largo / 34)
            for i in 0..<n {
                let q = borde.en(Double(i) / Double(n)).p
                halo(q, 17, calor, 0.42 * f); c.setFillColor(Pigmento(0xffe7b0).cg(f));
                c.fillEllipse(in: CGRect(x: q.x - 1.3, y: q.y - 1.3, width: 2.6, height: 2.6))
            }
            let k = v.en(0.012).p, casa = CGPoint(x: k.x - 8, y: k.y + 3)
            halo(casa, 92, calor, 0.5 * f); halo(CGPoint(x: casa.x - 4, y: casa.y + 6), 34, Pigmento(0xffd58a), 0.7 * f)
            for (a, b) in [(-12.4, -0.6), (4.0, 0.4)] {
                c.setFillColor(Pigmento(0xffe3a0).cg(f)); c.fill(CGRect(x: k.x - 6 + a, y: k.y + 3 + b, width: 4, height: 4.4))
            }
        }
        if luz == .noche, conLago {
            let b = Zonas.suave(z.lago).boundingBox; var d = Dado(17)
            c.addPath(Zonas.suave(z.lago)); c.clip();
            halo(CGPoint(x: b.midX, y: b.minY + b.height * 0.42), b.width * 0.5, Pigmento(0x9fc0ff), 0.22)
            for i in 0..<26 {
                let y = b.minY + b.height * (0.22 + Double(i) / 26 * 0.7), w = d.entre(5, 26) * (0.5 + Double(i) / 26)
                c.setFillColor(Pigmento(0xe4eeff).cg(d.entre(0.18, 0.6)));
                c.fill(CGRect(x: b.midX - w / 2 + d.entre(-7, 7), y: y, width: w, height: 1.1))
            }
        }
        c.restoreGState()
    }
}

extension CGContext {
    /// Una imagen en un contexto dado la vuelta saldría boca abajo.
    func draw(volcada im: CGImage, en r: CGRect) {
        saveGState(); translateBy(x: r.minX, y: r.maxY); scaleBy(x: 1, y: -1); draw(im, in: CGRect(origin: .zero, size: r.size));
        restoreGState()
    }
}

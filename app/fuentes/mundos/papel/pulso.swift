// pulso.swift — lo dibujado a mano de Papel: rayas que tiemblan un poco, círculos que no cierran del todo, flechas y vistos. Cada trazo sale
// siempre igual (depende de su semilla), así que no baila al repintar.
import SwiftUI

enum Pulso {
    /// Un número entre -1 y 1 que depende solo de la semilla y del sitio.
    static func azar(_ s: Int, _ i: Int) -> Double {
        let v = sin(Double(s) * 12.9898 + Double(i) * 78.233) * 43758.5453; return (v - v.rounded(.down)) * 2 - 1
    }
    static func raya(_ a: CGPoint, _ b: CGPoint, _ s: Int, tiembla: Double = 1.1) -> Path {
        let l = hypot(b.x - a.x, b.y - a.y), n = max(2, Int(l / 34)), nx = -(b.y - a.y) / max(1, l), ny = (b.x - a.x) / max(1, l)
        var p = Path(), ant = a; p.move(to: a)
        for i in 1...n {
            let f = Double(i) / Double(n), d = i == n ? 0 : azar(s, i) * tiembla
            let q = CGPoint(x: a.x + (b.x - a.x) * f + nx * d, y: a.y + (b.y - a.y) * f + ny * d)
            let c = azar(s, i + 50) * tiembla
            p.addQuadCurve(to: q, control: CGPoint(x: (ant.x + q.x) / 2 + nx * c, y: (ant.y + q.y) / 2 + ny * c)); ant = q
        }
        return p
    }
    /// Una elipse de un solo trazo: empieza arriba, da la vuelta y se pasa un poco. `cuadra` (de 1 a 0) la acerca a un rectángulo, para rodear
    /// algo sin pisar lo que lleva en las esquinas.
    static func vuelta(_ r: CGRect, _ s: Int, hasta: Double = 1.07, cuadra: Double = 1) -> Path {
        let lleva = { (v: Double) in cuadra == 1 ? v : (v < 0 ? -1 : 1) * pow(abs(v), cuadra) }
        var p = Path(); let n = cuadra == 1 ? max(40, Int(r.width / 5)) : 88, inicio = -2.2 + azar(s, 1) * 0.25
        for i in 0...n {
            let f = Double(i) / Double(n) * hasta, a = inicio + f * 2 * .pi, k = 1 + 0.035 * sin(a * 2 + Double(s)) + (f - 0.5) * 0.045
            let q = CGPoint(x: r.midX + lleva(cos(a)) * r.width / 2 * k, y: r.midY + lleva(sin(a)) * r.height / 2 * k)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        return p
    }
    static func caja(_ r: CGRect, _ s: Int) -> Path {
        let e = [
            CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY),
        ]
        var p = Path()
        for i in 0..<4 {
            let a = e[i], b = e[(i + 1) % 4], d = 1.2
            p.addPath(
                raya(
                    CGPoint(x: a.x + azar(s, i) * d, y: a.y + azar(s, i + 9) * d),
                    CGPoint(x: b.x + azar(s, i + 20) * d, y: b.y + azar(s, i + 30) * d), s + i, tiembla: 0.7))
        }
        return p
    }
    static func visto(_ r: CGRect, _ s: Int) -> Path {
        Path {
            $0.move(to: CGPoint(x: r.minX + r.width * 0.12, y: r.minY + r.height * 0.52))
            $0.addQuadCurve(
                to: CGPoint(x: r.minX + r.width * 0.40, y: r.minY + r.height * 0.84),
                control: CGPoint(x: r.minX + r.width * 0.28, y: r.minY + r.height * 0.62))
            $0.addQuadCurve(
                to: CGPoint(x: r.minX + r.width * 1.02, y: r.minY + r.height * 0.02),
                control: CGPoint(x: r.minX + r.width * 0.60, y: r.minY + r.height * 0.36))
        }
    }
    /// Una flecha que sale de `a`, se curva y apunta a `b`.
    static func flecha(_ a: CGPoint, _ b: CGPoint, curva: Double) -> Path {
        let m = CGPoint(x: (a.x + b.x) / 2 - (b.y - a.y) * curva, y: (a.y + b.y) / 2 + (b.x - a.x) * curva), g = atan2(b.y - m.y, b.x - m.x)
        return Path {
            $0.move(to: a); $0.addQuadCurve(to: b, control: m)
            for d in [2.6, -2.55] { $0.move(to: b); $0.addLine(to: CGPoint(x: b.x + cos(g + d) * 7.5, y: b.y + sin(g + d) * 7.5)) }
        }
    }
}

/// Un trazo como fondo o adorno de algo.
struct Trazo: View {
    enum Que { case vuelta, rodeo, subrayado, caja, raya }
    let que: Que
    var semilla = 3, grosor = 1.4, color = Tono.tinta
    var body: some View {
        Canvas { c, s in
            let r = CGRect(origin: .zero, size: s).insetBy(dx: grosor + 1.5, dy: grosor + 1.5)
            let p: Path =
                switch que {
                case .vuelta: Pulso.vuelta(r, semilla)
                case .rodeo: Pulso.vuelta(r, semilla, hasta: 1.04, cuadra: 0.42)
                case .caja: Pulso.caja(r, semilla)
                case .raya: Pulso.raya(CGPoint(x: 0, y: s.height / 2), CGPoint(x: s.width, y: s.height / 2), semilla, tiembla: 0.6)
                case .subrayado:
                    Path {
                        $0.move(to: CGPoint(x: r.minX, y: r.midY + 1));
                        $0.addCurve(
                            to: CGPoint(x: r.maxX, y: r.midY - 1), control1: CGPoint(x: r.width * 0.3, y: r.minY - 2),
                            control2: CGPoint(x: r.width * 0.66, y: r.maxY + 3))
                    }
                }
            c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: grosor, lineCap: .round, lineJoin: .round))
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Las montañas de la tarjeta grande, a la acuarela: capas cada vez más claras, y la niebla subiendo entre ellas.
struct Montes: View {
    let ahora: Date
    var body: some View {
        let h = Double(Fechas.cal.component(.hour, from: ahora)), noche = Estilo.noche(ahora),
            tarde = !noche && Estilo.noche(ahora.addingTimeInterval(5400)) && h > 12
        Canvas { c, s in
            let cielo: [UInt32] = noche ? [0x101a1c, 0x24383a] : tarde ? [0xd8b7a0, 0xf0ddcb] : [0xb7c7c4, 0xe9eeea]
            c.fill(
                Path(CGRect(origin: .zero, size: s)),
                with: .linearGradient(
                    Gradient(colors: cielo.map { Color($0, $0) }), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
            let o = CGPoint(x: s.width * 0.76, y: s.height * 0.30)
            c.fill(
                Path(ellipseIn: CGRect(x: o.x - 17, y: o.y - 17, width: 34, height: 34)),
                with: .color(noche ? Color(0xe8ead9, 0xe8ead9) : Color(0xfffaf0, 0xfffaf0).opacity(0.85)))
            let capas: [UInt32] =
                noche
                ? [0x2c4344, 0x213536, 0x172728, 0x0e1a1b, 0x081011]
                : tarde ? [0xc4a291, 0x9b7f76, 0x6d625d, 0x43504a, 0x1f2f29] : [0xa3b7b3, 0x7f9a94, 0x587870, 0x34544a, 0x182f27]
            for (i, k) in capas.enumerated() {
                let f = Double(i) / Double(capas.count - 1), base = s.height * (0.40 + f * 0.40), alto = s.height * (0.20 - f * 0.05)
                var p = Path(); p.move(to: CGPoint(x: 0, y: s.height))
                for x in stride(from: 0.0, through: s.width + 6, by: 3) {
                    let u = x / 420 + Double(i) * 3.7,
                        y = base - alto * (0.55 * sin(u * 1.7) + 0.3 * sin(u * 4.3 + 1) + 0.15 * sin(u * 9.1 + 2))
                    // En las dos de delante se distinguen los abetos
                    let copa =
                        i < 3
                        ? 0
                        : abs((x / (i == 3 ? 7 : 11)).truncatingRemainder(dividingBy: 1) - 0.5) * (i == 3 ? 11 : 24)
                            * (0.7 + 0.3 * Pulso.azar(i, Int(x / (i == 3 ? 7 : 11))))
                    p.addLine(to: CGPoint(x: x, y: y - (i < 3 ? 0 : (i == 3 ? 6 : 13)) + copa))
                }
                p.addLine(to: CGPoint(x: s.width + 6, y: s.height)); p.closeSubpath()
                c.fill(p, with: .color(Color(k, k)))
                // La niebla, al pie de cada una
                let n = CGRect(x: 0, y: base + alto * 0.2, width: s.width, height: s.height * 0.26)
                if i < 4 {
                    c.fill(
                        Path(n),
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(cielo[1], cielo[1]).opacity(0), Color(cielo[1], cielo[1]).opacity(noche ? 0.16 : 0.42),
                                Color(cielo[1], cielo[1]).opacity(0),
                            ]), startPoint: CGPoint(x: 0, y: n.minY), endPoint: CGPoint(x: 0, y: n.maxY)))
                }
            }
        }
    }
}

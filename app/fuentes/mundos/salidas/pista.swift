// pista.swift — lo que se ve por el ventanal de la terminal: la pista, la torre y los aviones, con la luz de la hora que es.
import SwiftUI

struct Pista: View {
    let ahora: Date, nieva: Bool
    /// Lo que despega, detrás de los montantes. En la app lo lleva la tarjeta gráfica; los widgets lo pintan aquí, donde esté.
    var vuelo: AnyView?
    var body: some View {
        ZStack {
            Canvas { c, s in Self.fondo(c, s, ahora, nieva) }
            // Despega uno cada medio minuto y cruza el ventanal
            if let vuelo {
                vuelo
            } else {
                CadaRato(cada: 34, dura: 22, cuadros: 1) { u, _ in Canvas { c, s in Self.vuela(c, s, u, Estilo.noche(ahora)) } }
            }
            // Los montantes del ventanal
            GeometryReader { g in
                let n = max(2, Int(g.size.width / 260))
                ForEach(1..<n, id: \.self) { i in
                    Rectangle().fill(Color(0x101114, 0x101114)).frame(width: 5).offset(x: g.size.width * CGFloat(i) / CGFloat(n) - 2.5)
                }
            }
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }

    private static func k(_ h: UInt32) -> Color { Color(h, h) }
    /// El cielo a cada hora: dos colores.
    static func cielo(_ t: Date) -> (Color, Color, noche: Bool) {
        let n = Estilo.noche(t), antes = Estilo.noche(t.addingTimeInterval(-5400)), luego = Estilo.noche(t.addingTimeInterval(5400))
        if !n && antes { return (k(0x4c6aa8), k(0xf6c08a), false) }
        if !n && luego { return (k(0x43518f), k(0xf59a6a), false) }
        if n && !antes { return (k(0x1c2350), k(0xa25a78), true) }
        return n ? (k(0x070d20), k(0x22356a), true) : (k(0x4d94d6), k(0xcfe6f4), false)
    }
    static func fondo(_ c: GraphicsContext, _ s: CGSize, _ t: Date, _ nieva: Bool) {
        let (a, b, noche) = cielo(t), h = s.height, w = s.width, suelo = h * 0.60
        c.fill(
            Path(CGRect(origin: .zero, size: s)),
            with: .linearGradient(Gradient(colors: [a, b]), startPoint: .zero, endPoint: CGPoint(x: 0, y: suelo)))
        var z = Dado(7)
        if noche {
            for _ in 0..<Int(w / 14) {
                let r = z.entre(0.5, 1.3);
                c.fill(
                    Path(ellipseIn: CGRect(x: z.entre(0, w), y: z.entre(0, suelo * 0.7), width: r, height: r)),
                    with: .color(.white.opacity(z.entre(0.3, 0.9))))
            }
        }
        // Los montes del fondo
        for (q, alto, col) in [(3, 0.20, noche ? k(0x18264f) : k(0x8fb0cc)), (9, 0.11, noche ? k(0x111b3a) : k(0x6b91ae))] {
            var m = Path(); m.move(to: CGPoint(x: 0, y: suelo))
            for x in stride(from: 0.0, through: Double(w) + 20, by: 20) {
                let ola = 0.3 * sin(x / 170 + Double(q)) + 0.22 * sin(x / 67 + Double(q) * 2)
                m.addLine(to: CGPoint(x: x, y: Double(suelo) - Double(h) * alto * (0.45 + ola)))
            }
            m.addLine(to: CGPoint(x: w + 20, y: suelo)); m.closeSubpath(); c.fill(m, with: .color(col))
        }
        // La torre de control
        let tx = w * 0.80, tinta = noche ? k(0x0b1022) : k(0x46566b)
        c.fill(Path(CGRect(x: tx - 5, y: suelo - h * 0.40, width: 10, height: h * 0.40)), with: .color(tinta))
        c.fill(
            Path {
                $0.move(to: CGPoint(x: tx - 17, y: suelo - h * 0.52)); $0.addLine(to: CGPoint(x: tx + 17, y: suelo - h * 0.52));
                $0.addLine(to: CGPoint(x: tx + 12, y: suelo - h * 0.40)); $0.addLine(to: CGPoint(x: tx - 12, y: suelo - h * 0.40));
                $0.closeSubpath()
            }, with: .color(tinta))
        c.fill(Path(CGRect(x: tx - 14, y: suelo - h * 0.50, width: 28, height: h * 0.055)), with: .color(noche ? k(0xffd98a) : k(0xbfe0f2)))
        c.fill(Path(CGRect(x: tx - 0.7, y: suelo - h * 0.62, width: 1.4, height: h * 0.10)), with: .color(tinta));
        c.fill(Path(ellipseIn: CGRect(x: tx - 2, y: suelo - h * 0.635, width: 4, height: 4)), with: .color(k(0xff5a4a)))
        // La plataforma y la pista, con sus luces en perspectiva
        c.fill(
            Path(CGRect(x: 0, y: suelo, width: w, height: h - suelo)),
            with: .linearGradient(
                Gradient(colors: noche ? [k(0x141a2c), k(0x0c0f18)] : [k(0x9aa7ad), k(0x6d7880)]), startPoint: CGPoint(x: 0, y: suelo),
                endPoint: CGPoint(x: 0, y: h)))
        if nieva {
            c.fill(Path(CGRect(x: 0, y: suelo, width: w, height: (h - suelo) * 0.16)), with: .color(.white.opacity(noche ? 0.35 : 0.8)))
        }
        for (y, paso, r, col) in [
            (0.08, 22.0, 1.5, 0xffe9b0 as UInt32), (0.22, 34, 1.9, 0x8fc6ff), (0.52, 58, 2.6, 0xffc61a), (0.88, 92, 3.4, 0x8fc6ff),
        ] {
            for x in stride(from: 8.0, through: w, by: paso) {
                c.fill(
                    Path(ellipseIn: CGRect(x: x, y: suelo + (h - suelo) * y, width: r * 2, height: r * 1.3)),
                    with: .color(k(col).opacity(noche ? 0.95 : 0.55)))
            }
        }
        // Dos aviones esperando, uno de cada lado
        avion(c, CGPoint(x: w * 0.17, y: suelo + (h - suelo) * 0.46), 1.0 * h / 210, k(0xb8442f), noche, false)
        avion(c, CGPoint(x: w * 0.60, y: suelo + (h - suelo) * 0.22), 0.62 * h / 210, k(0x2f6fae), noche, true)
    }
    private static func vuela(_ c: GraphicsContext, _ s: CGSize, _ u: Double, _ noche: Bool) {
        let x = -60 + (s.width + 120) * u, y = s.height * (0.50 - 0.42 * pow(u, 1.6))
        var d = c; d.translateBy(x: x, y: y); d.rotate(by: .degrees(-9 * min(1, u * 2)));
        avion(d, .zero, 0.34 * s.height / 210, k(0xe0a400), noche, false)
        if noche, Int(u * 31) % 2 == 0 {
            c.fill(Path(ellipseIn: CGRect(x: x - 2, y: y - 2, width: 5, height: 5)), with: .color(k(0xff5a4a)))
        }
    }
    /// De lado, con un oso en la cola.
    static func avion(_ c0: GraphicsContext, _ p: CGPoint, _ e: Double, _ color: Color, _ noche: Bool, _ alReves: Bool) {
        var c = c0; c.translateBy(x: p.x, y: p.y); c.scaleBy(x: alReves ? -e : e, y: e)
        let blanco = noche ? k(0xc9d2e2) : k(0xf6f7f5), sombra = noche ? k(0x8b97b0) : k(0xc9d2d6), tinta = k(0x1a1f2c)
        // Cola
        c.fill(
            Path {
                $0.move(to: CGPoint(x: -112, y: -10)); $0.addLine(to: CGPoint(x: -128, y: -66)); $0.addLine(to: CGPoint(x: -104, y: -66));
                $0.addLine(to: CGPoint(x: -70, y: -12)); $0.closeSubpath()
            }, with: .color(color))
        // Fuselaje
        var f = Path(); f.move(to: CGPoint(x: -122, y: -14));
        f.addQuadCurve(to: CGPoint(x: -84, y: -20), control: CGPoint(x: -106, y: -20)); f.addLine(to: CGPoint(x: 84, y: -20));
        f.addQuadCurve(to: CGPoint(x: 126, y: 2), control: CGPoint(x: 118, y: -18));
        f.addQuadCurve(to: CGPoint(x: 88, y: 14), control: CGPoint(x: 122, y: 14)); f.addLine(to: CGPoint(x: -60, y: 14));
        f.addQuadCurve(to: CGPoint(x: -122, y: -14), control: CGPoint(x: -96, y: 8)); f.closeSubpath()
        c.fill(f, with: .color(blanco)); var g = c; g.clip(to: f);
        g.fill(Path(CGRect(x: -130, y: 4, width: 260, height: 14)), with: .color(sombra));
        g.fill(Path(CGRect(x: -130, y: -2, width: 260, height: 3)), with: .color(color))
        for x in stride(from: -70.0, through: 74, by: 11) {
            c.fill(
                Path(roundedRect: CGRect(x: x, y: -13, width: 5.5, height: 7), cornerRadius: 2),
                with: .color(noche ? k(0xffd98a) : k(0x35506b)))
        }
        c.fill(
            Path {
                $0.move(to: CGPoint(x: 96, y: -13)); $0.addLine(to: CGPoint(x: 110, y: -9)); $0.addLine(to: CGPoint(x: 113, y: -5));
                $0.addLine(to: CGPoint(x: 96, y: -5)); $0.closeSubpath()
            }, with: .color(noche ? k(0xffe9b0) : k(0x35506b)))
        // Ala, motor y ruedas
        c.fill(
            Path {
                $0.move(to: CGPoint(x: 26, y: 4)); $0.addLine(to: CGPoint(x: -52, y: 30)); $0.addLine(to: CGPoint(x: -66, y: 30));
                $0.addLine(to: CGPoint(x: -22, y: 4)); $0.closeSubpath()
            }, with: .color(sombra))
        c.fill(Path(roundedRect: CGRect(x: -8, y: 14, width: 34, height: 13), cornerRadius: 6), with: .color(color));
        c.fill(Path(ellipseIn: CGRect(x: 21, y: 14, width: 7, height: 13)), with: .color(tinta))
        // El oso de la cola
        let o = k(0xf4e2c0);
        for x in [-117.0, -104] { c.fill(Path(ellipseIn: CGRect(x: x, y: -61, width: 8, height: 8)), with: .color(o)) };
        c.fill(Path(ellipseIn: CGRect(x: -115.5, y: -58, width: 18, height: 16)), with: .color(o))
        for x in [-111.0, -104.5] { c.fill(Path(ellipseIn: CGRect(x: x, y: -52, width: 2.2, height: 2.2)), with: .color(tinta)) };
        c.fill(Path(ellipseIn: CGRect(x: -108.4, y: -49, width: 3.8, height: 2.8)), with: .color(tinta))
    }
}

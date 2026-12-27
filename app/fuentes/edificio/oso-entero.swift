// oso-entero.swift — los osos de cuerpo entero: andando, tecleando, saludando, durmiendo… Los usan la oficina, el sendero del Bosque y las
// habitaciones de Ciudad. La cabeza es la de osito.swift.
import SwiftUI

/// Dibujados en las mismas medidas que `Osito` (220 de ancho, los pies en 110, 142) y encogidos a la mitad.
enum OsoEntero {
    static let escala = 0.5
    private static func en(_ c: GraphicsContext, _ p: CGPoint) -> GraphicsContext {
        var d = c; d.translateBy(x: p.x - 110 * escala, y: p.y - 142 * escala); d.scaleBy(x: escala, y: escala); return d
    }
    private static func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
    }

    static func dibuja(_ c0: GraphicsContext, _ nombre: String, _ s: Rutina.Sitio, t: Double, gorro: Bool = false) {
        var c = en(c0, s.p)
        let (pelo, claro) = Oso.pelaje(nombre), anda = s.gesto == nil, duerme = s.gesto == .duerme, f = t * 10
        let y = anda ? -abs(sin(f)) * 5 : duerme ? 12 + sin(t * 1.2) * 1.6 : s.gesto == .senala ? -abs(sin(t * 5)) * 8 : sin(t * 2)
        if s.gesto != .teclea { c.fill(oval(110, 143, 35, 8), with: .color(.black.opacity(0.16))) }
        if anda { c.translateBy(x: 110, y: 142); c.rotate(by: .degrees(sin(f) * 2.6)); c.translateBy(x: -110, y: -142) }
        // Los pies: al andar, uno y luego otro
        if duerme {
            for x in [88.0, 132.0] { c.fill(oval(x, 137, 13, 11), with: .color(pelo)); c.fill(oval(x, 138, 7, 6), with: .color(claro)) }
        } else if s.gesto != .teclea {
            for (x, a) in [(95.0, sin(f)), (125.0, -sin(f))] {
                c.fill(oval(x, 138 - (anda ? max(0, a) * 9 : 0) + (s.gesto == .senala ? y : 0), 13, 8), with: .color(pelo))
            }
        }
        c.fill(oval(110, 107 + y * 0.7, 33, 33), with: .color(pelo));
        c.fill(oval(110 + s.hacia * 7, 112 + y * 0.7, 20, 23), with: .color(claro))
        let brazo = { (x: Double, dy: Double) in c.fill(oval(x, 110 + y * 0.7 + dy, 8.5, 15), with: .color(pelo)) }
        switch s.gesto {
        case nil: brazo(80, sin(f) * 7); brazo(140, -sin(f) * 7)
        case .saluda, .senala:
            brazo(80, 0); var b = c; b.translateBy(x: 137, y: 98 + y);
            b.rotate(by: .degrees(30 + sin(t * (s.gesto == .saluda ? 7 : 3)) * (s.gesto == .saluda ? 18 : 6)))
            b.fill(Path(roundedRect: CGRect(x: -7, y: -44, width: 14, height: 48), cornerRadius: 7), with: .color(pelo));
            b.fill(oval(0, -44, 9, 9), with: .color(pelo)); b.fill(oval(0, -44, 4.5, 4.5), with: .color(claro))
        case .pesas, .lee: break
        case .usa: brazo(80, 0)
        default: brazo(80, 0); brazo(140, 0)
        }
        Oso.cabeza(
            &c, nombre, y: y, t: t, duerme: duerme, contento: s.gesto == .saluda || s.gesto == .senala,
            mira: anda ? s.hacia * 2.8 : s.gesto == .lee ? sin(t * 0.9) * 2 : s.gesto == .teclea ? sin(t * 1.3) * 1.6 : 0,
            baja: s.gesto == .lee ? 1.6 : 0, gorro: gorro)
        switch s.gesto {
        case .pesas:
            let sube = (sin(t * 2.6) + 1) / 2, b = 34 - sube * 32
            for (x, z) in [(82.0, 68.0), (138.0, 152.0)] {
                c.stroke(
                    Path {
                        $0.move(to: CGPoint(x: x, y: 98)); $0.addLine(to: CGPoint(x: z, y: b + 4))
                    }, with: .color(pelo), style: StrokeStyle(lineWidth: 15, lineCap: .round))
            }
            c.fill(
                Path(roundedRect: CGRect(x: 32, y: b, width: 156, height: 5), cornerRadius: 2), with: .color(Color(0xaab0b8, 0xaab0b8)))
            for x in [34.0, 44, 168, 178] {
                c.fill(
                    Path(
                        roundedRect: CGRect(
                            x: x, y: b - (x == 34 || x == 178 ? 10 : 15), width: 8, height: x == 34 || x == 178 ? 25 : 35),
                        cornerRadius: 3), with: .color(Color(0x33373d, 0x1f2226)))
            }
        case .lee: Oso.abierto(&c, t, pelo)
        case .usa(let e):
            let piensa = e == "💭", quieta = piensa || e == "☕️" || e == "📰"
            c.fill(oval(142, 108 + y, 10, 10), with: .color(pelo))
            var b = c; b.translateBy(x: piensa ? 160 : 152, y: (piensa ? 34 : 96) + y);
            b.rotate(by: .degrees(quieta ? sin(t * 1.4) * 4 : sin(t * 7) * 22)); b.draw(Text(e).font(.system(size: 34)), at: .zero)
        case .duerme:
            for i in 0..<3 {
                let g = (t * 0.35 + Double(i) / 3).truncatingRemainder(dividingBy: 1);
                c.draw(
                    Text("z").font(.system(size: 13 + g * 11, weight: .bold, design: .rounded)).foregroundStyle(
                        Color(0x6b6f86, 0xc9cde0).opacity(1 - g * 0.6)), at: CGPoint(x: 146 + g * 24 + sin(g * 7) * 3, y: 52 - g * 42))
            }
        default: break
        }
    }

}

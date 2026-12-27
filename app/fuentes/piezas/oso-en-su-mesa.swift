// oso-en-su-mesa.swift — un oso sentado a su mesa, de frente: el que estudia contigo en el rincón y el que cierra el día.
#if os(macOS)
    import SwiftUI

    enum Mueble {
        static let madera = Color(0xd9a56c, 0x8a6440), canto = Color(0xb98249, 0x6b4c30)
    }

    /// Dibujado sobre 220 × 128. `t` mueve las patas, los ojos y el humo de la taza.
    struct Osito: View {
        let mesa: Mesa, dias: Int, t: Double
        var libro = false  // en el rincón estudia con un libro, no con el portátil
        var body: some View {
            let (pelo, claro) = Oso.pelaje(mesa.disfraz),
                desfase = Double(mesa.nombre.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 60) / 10
            Canvas { c, s in
                let k = min(s.width / 220, s.height / 128); c.translateBy(x: (s.width - 220 * k) / 2, y: s.height - 128 * k);
                c.scaleBy(x: k, y: k)
                let t = t + desfase,
                    oval = { (x: Double, y: Double, rx: Double, ry: Double) in
                        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
                    }
                let trabaja = mesa.estado == .trabaja, espera = mesa.estado == .espera, duerme = mesa.estado == .libre && dias > 0
                if mesa.estado == .vacia {  // la silla, vacía
                    c.fill(
                        Path(roundedRect: CGRect(x: 88, y: 48, width: 44, height: 50), cornerRadius: 12),
                        with: .color(Color(0xc9c2ba, 0x4d4742)))
                    c.fill(
                        Path(roundedRect: CGRect(x: 95, y: 55, width: 30, height: 30), cornerRadius: 8),
                        with: .color(Color(0xdad4cd, 0x5b544e)))
                } else {
                    let respira = sin(t * (duerme ? 1.2 : 2)) * (duerme ? 1.8 : 1), y = respira + (duerme ? 9 : 0)
                    // El cuerpo, y la pata que levanta quien te espera
                    c.fill(oval(110, 104 + respira * 0.4, 35, 32), with: .color(pelo)); c.fill(oval(110, 110, 21, 24), with: .color(claro))
                    if espera {
                        var b = c; b.translateBy(x: 138, y: 94); b.rotate(by: .degrees(30 + sin(t * 6) * 13))
                        b.fill(Path(roundedRect: CGRect(x: -7, y: -46, width: 14, height: 50), cornerRadius: 7), with: .color(pelo));
                        b.fill(Path(ellipseIn: CGRect(x: -9, y: -53, width: 18, height: 18)), with: .color(pelo));
                        b.fill(Path(ellipseIn: CGRect(x: -4.5, y: -48, width: 9, height: 9)), with: .color(claro))
                    }
                    Oso.cabeza(
                        &c, mesa.disfraz, y: y, t: t, duerme: duerme, contento: espera,
                        mira: trabaja ? sin(t * (libro ? 0.9 : 1.3)) * (libro ? 2 : 1.6) : 0, baja: libro ? 1.6 : 0)
                    if duerme {
                        for i in 0..<3 {
                            let f = (t * 0.35 + Double(i) / 3).truncatingRemainder(dividingBy: 1);
                            c.draw(
                                Text("z").font(.system(size: 9 + f * 8, weight: .bold, design: .rounded)).foregroundStyle(.secondary),
                                at: CGPoint(x: 144 + f * 20 + sin(f * 7) * 3, y: 44 - f * 34));
                            c.opacity = 1
                        }
                    }
                }
                // La mesa y lo que hay encima
                c.fill(Path(roundedRect: CGRect(x: 22, y: 104, width: 176, height: 11), cornerRadius: 4), with: .color(Mueble.madera));
                c.fill(Path(CGRect(x: 26, y: 113, width: 168, height: 3)), with: .color(Mueble.canto))
                for x in [34.0, 178.0] { c.fill(Path(CGRect(x: x, y: 116, width: 8, height: 12)), with: .color(Mueble.canto)) }
                c.fill(Path(roundedRect: CGRect(x: 30, y: 77, width: 28, height: 27), cornerRadius: 4), with: .color(Mueble.canto));
                c.fill(
                    Path(roundedRect: CGRect(x: 32, y: 79, width: 24, height: 23), cornerRadius: 3), with: .color(Color(0xffffff, 0xece6de))
                )  // el marco, con su dibujo
                c.draw(Text(mesa.emoji).font(.system(size: 15)), at: CGPoint(x: 44, y: 90.5))
                if mesa.estado == .privada {  // un biombo: lo suyo es suyo
                    for i in 0..<4 {
                        let x = 66 + Double(i) * 22;
                        c.fill(
                            Path(roundedRect: CGRect(x: x, y: 66 + Double(i % 2) * 2, width: 22, height: 50), cornerRadius: 3),
                            with: .color(i % 2 == 0 ? Color(0xc6a5d8, 0x6d5480) : Color(0xb893ce, 0x5d4570)))
                    }
                } else if trabaja {
                    if libro { Oso.abierto(&c, t, pelo); return }
                    Oso.portatil(&c)
                    for (x, f) in [(76.0, 0.0), (144.0, Double.pi)] {
                        c.fill(oval(x, 100 - max(0, sin(t * 11 + f)) * 5, 9, 7), with: .color(pelo))
                    }
                    for i in 0..<3 {
                        let v = max(0, sin(t * 4 - Double(i) * 0.8));
                        c.fill(oval(162 + Double(i) * 9, 78 - v * 4, 2.6, 2.6), with: .color(Tono.personal.opacity(0.45 + v * 0.5)))
                    }
                } else if espera {
                    Oso.portatil(&c); c.fill(oval(76, 101, 9, 7), with: .color(pelo))
                } else {
                    if !libro {
                        c.fill(
                            Path(roundedRect: CGRect(x: 84, y: 99, width: 52, height: 5), cornerRadius: 2),
                            with: .color(Color(0xb9bdc4, 0x7d828a)))
                    }  // cerrado
                    if mesa.estado == .libre && dias == 0 {
                        c.fill(Path(roundedRect: CGRect(x: 158, y: 88, width: 15, height: 16), cornerRadius: 3), with: .color(Tono.acento));
                        c.stroke(oval(174, 95, 4, 4.5), with: .color(Tono.acento), lineWidth: 2)
                        for i in 0..<2 {
                            var h = Path(); let x = 162 + Double(i) * 7; h.move(to: CGPoint(x: x, y: 85));
                            h.addCurve(
                                to: CGPoint(x: x, y: 68), control1: CGPoint(x: x + 5 * sin(t * 2 + Double(i)), y: 80),
                                control2: CGPoint(x: x - 5 * sin(t * 2 + Double(i)), y: 74));
                            c.stroke(h, with: .color(.secondary.opacity(0.35)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                        }
                    }
                }
            }
        }
    }
#endif

// muebles.swift — lo que hay dentro de las habitaciones del edificio. Cada mueble se coloca con su sitio en el suelo (x a lo ancho y d hacia
// el fondo, de 0 a 100) y se dibuja con lo de obra.swift. Se ponen de atrás hacia delante, para que los de delante tapen.
import SwiftUI

extension Obra {
    // -------------------------------------------------------------- las paredes
    /// Una ventana en la pared del fondo, por la que se ve lo de fuera.
    func ventana(_ x: Double, _ z: Double, _ w: Double, _ h: Double, noche: Bool, persiana: Bool = false) {
        let q = [v.p(x, 100, z), v.p(x + w, 100, z), v.p(x + w, 100, z + h), v.p(x, 100, z + h)],
            p = Path {
                $0.addLines(q); $0.closeSubpath()
            }
        let k = noche ? [Color(0x1a2f5e, 0x1a2f5e), Color(0x0e1c40, 0x0e1c40)] : [Color(0xd9eef6, 0xd9eef6), Color(0x86bfe0, 0x86bfe0)]
        c.fill(p, with: .linearGradient(Gradient(colors: k), startPoint: q[0], endPoint: q[3]))
        var d = c; d.clip(to: p)
        var o = self; o.c = d
        // La ciudad, a lo lejos
        for (i, f) in [0.06, 0.24, 0.40, 0.62, 0.80].enumerated() {
            let a = h * [0.42, 0.62, 0.34, 0.54, 0.40][i], l = w * 0.17
            o.cara(
                [v.p(x + w * f, 100, z), v.p(x + w * f + l, 100, z), v.p(x + w * f + l, 100, z + a), v.p(x + w * f, 100, z + a)],
                noche ? 0x2b467c : 0xa9c9d8, borde: false)
            if noche {
                for j in 0..<3 where (i + j) % 2 == 0 {
                    o.punto(x + w * f + l * 0.5, 100, z + a * (0.25 + 0.25 * Double(j)), 0.9, 0xffe08a)
                }
            }
        }
        o.linea((x + w * 0.62, 100, z), (x + w * 0.86, 100, z + h), 0xffffff, 0.8)
        if persiana {
            for i in 0..<Int(h * 0.55 / 3.6) {
                linea((x, 100, z + h - 2 - Double(i) * 3.6), (x + w, 100, z + h - 2 - Double(i) * 3.6), 0xf7f1dc, 2)
            }
        }
        c.stroke(p, with: .color(trazo), lineWidth: grosor * 1.3)
        linea((x + w / 2, 100, z), (x + w / 2, 100, z + h), 0x232a3d, 1)
    }
    func lampara(_ x: Double, _ alto: Double, _ k: UInt32 = 0xe0563f) {
        let q = v.p(x, 50, alto), t = CGPoint(x: q.x, y: q.y + 13)
        c.stroke(
            Path {
                $0.move(to: q); $0.addLine(to: t)
            }, with: .color(trazo), lineWidth: 1)
        let p = Path {
            $0.move(to: CGPoint(x: t.x - 9, y: t.y + 7));
            $0.addQuadCurve(to: CGPoint(x: t.x + 9, y: t.y + 7), control: CGPoint(x: t.x, y: t.y - 9)); $0.closeSubpath()
        }
        c.fill(p, with: .color(color(k))); c.stroke(p, with: .color(trazo), lineWidth: grosor)
        if luz == .encendida {
            c.fill(Path(ellipseIn: CGRect(x: t.x - 3.4, y: t.y + 4.6, width: 6.8, height: 5)), with: .color(Color(0xfff6cf, 0xfff6cf)))
        }
    }
    func reloj(_ x: Double, _ z: Double, _ r: Double, _ t: Date) {
        punto(x, 100, z, r, 0xfbf7ea, borde: true)
        let k = Fechas.cal.dateComponents([.hour, .minute], from: t), m = Double(k.minute ?? 0) / 60,
            h = (Double(k.hour ?? 0).truncatingRemainder(dividingBy: 12) + m) / 12, o = v.p(x, 100, z)
        for (f, l, g) in [(h, 0.5, 1.6), (m, 0.78, 1.1)] {
            c.stroke(
                Path {
                    $0.move(to: o); $0.addLine(to: CGPoint(x: o.x + sin(f * 2 * .pi) * r * l, y: o.y - cos(f * 2 * .pi) * r * l))
                }, with: .color(trazo), style: StrokeStyle(lineWidth: g, lineCap: .round))
        }
    }
    func pizarra(_ x: Double, _ z: Double, _ w: Double, _ h: Double) {
        cuadro(x, z, w, h, 0xfdfdf8)
        for (i, f) in [0.62, 0.40, 0.74, 0.5].enumerated() {
            linea(
                (x + 6, 100, z + h - 7 - Double(i) * 6), (x + 6 + (w - 12) * f, 100, z + h - 7 - Double(i) * 6),
                [0x2f6f9f, 0xc0392b, 0x2f7d4a, 0x232a3d][i], 1.4)
        }
        cuadro(x, z - 3, w, 2.6, 0x9aa3b2)
    }
    func corcho(_ x: Double, _ z: Double, _ w: Double, _ h: Double) {
        cuadro(x, z, w, h, 0xc99a62)
        for i in 0..<6 {
            let a = x + 4 + Double(i % 3) * (w - 6) / 3, b = z + h - 13 - Double(i / 3) * 13;
            cuadro(a, b, (w - 14) / 3, 9, [0xfff2a0, 0xffc9b8, 0xbfe3f5, 0xd3f2c8, 0xfdfdf8, 0xffe08a][i])
        }
    }
    func cartelito(_ x: Double, _ z: Double, _ w: Double, _ h: Double, _ k: UInt32, _ dentro: UInt32) {
        cuadro(x, z, w, h, k); cuadro(x + 2.5, z + 2.5, w - 5, h - 5, dentro, borde: false)
    }

    // -------------------------------------------------------------- los muebles
    func mesa(_ x: Double, _ d: Double, _ w: Double, _ p: Double = 26, alto: Double = 25, _ k: UInt32 = 0xb9824c) {
        sombra(x, d, w, p)
        for (a, b) in [(x + 2, d + p - 4), (x + w - 5, d + p - 4), (x + 2, d + 1), (x + w - 5, d + 1)] {
            caja(a, b, 0, 3, 3, alto - 3, 0x6f5238)
        }
        caja(x, d, alto - 3.5, w, p, 3.5, k)
    }
    /// Una mesa de trabajo cerrada, con cajones.
    func escritorio(_ x: Double, _ d: Double, _ w: Double, _ p: Double = 26, _ k: UInt32 = 0xb9824c) {
        sombra(x - 2, d - 3, w + 4, p + 4); caja(x, d, 0, w, p, 23, k); caja(x - 2, d - 1, 23, w + 4, p + 2, 3, k)
        for i in 0..<3 {
            cara(
                [
                    v.p(x + w - 19, d, 2 + Double(i) * 7), v.p(x + w - 3, d, 2 + Double(i) * 7), v.p(x + w - 3, d, 8 + Double(i) * 7),
                    v.p(x + w - 19, d, 8 + Double(i) * 7),
                ], k, 0.82)
        }
    }
    func pantalla(_ x: Double, _ d: Double, _ z: Double, _ w: Double = 24, _ h: Double = 16, viva: Bool = true) {
        caja(x + w / 2 - 2, d + 2, z, 4, 3, 5, 0x3a4152); caja(x, d, z + 4, w, 3, h, 0x2a3040)
        cara(
            [v.p(x + 1.6, d, z + 5.6), v.p(x + w - 1.6, d, z + 5.6), v.p(x + w - 1.6, d, z + h + 2.4), v.p(x + 1.6, d, z + h + 2.4)],
            viva ? 0xbfe6ff : 0x39435a, borde: false)
        if viva {
            for i in 0..<3 {
                linea(
                    (x + 4, d, z + h - 1 - Double(i) * 3.4), (x + w * [0.75, 0.5, 0.62][i], d, z + h - 1 - Double(i) * 3.4),
                    [0x2f6f9f, 0xc0392b, 0x2f7d4a][i], 1.2)
            }
        }
    }
    func silla(_ x: Double, _ d: Double, _ k: UInt32 = 0x3d4760) {
        sombra(x - 8, d - 5, 17, 12); caja(x - 1.3, d, 2, 2.6, 2.6, 11, 0x5a6272); caja(x - 8, d - 5, 13, 16, 13, 3.4, k);
        caja(x - 8, d + 6, 17, 16, 3, 18, k)
    }
    func estanteria(_ x: Double, _ d: Double, _ w: Double, _ h: Double, _ s: Int = 1, _ k: UInt32 = 0x96643a) {
        caja(x, d, 0, w, 14, h, k); let n = max(2, Int(h / 22)), a = (h - 4) / Double(n)
        let lomos: [UInt32] = [0xc0452f, 0xe0a33c, 0x2f7f8f, 0x4f7f4a, 0x3b5a8f, 0x8a5a8f, 0xf0e3c0, 0x7a3b2a]
        for f in 0..<n {
            let z = 2 + Double(f) * a
            cara(
                [v.p(x + 2.5, d, z), v.p(x + w - 2.5, d, z), v.p(x + w - 2.5, d, z + a - 2.5), v.p(x + 2.5, d, z + a - 2.5)], 0x5a3a20,
                borde: false)
            var u = x + 3.5, i = f * 5 + s
            while u < x + w - 7 {
                let g = 3 + Double(i * 7 % 3), al = (a - 5) * (0.72 + 0.28 * Double(i * 5 % 4) / 3)
                if i * 11 % 9 != 0 {
                    cara([v.p(u, d, z), v.p(u + g, d, z), v.p(u + g, d, z + al), v.p(u, d, z + al)], lomos[(i * 3 + f) % 8], borde: false)
                }
                u += g + 0.7; i += 1
            }
        }
    }
    func archivador(_ x: Double, _ d: Double, _ n: Int = 1, _ alto: Double = 46) {
        for i in 0..<n {
            let a = x + Double(i) * 21; caja(a, d, 0, 20, 18, alto, 0x9aa7b8); let q = alto / 3
            for j in 0..<3 {
                let z = Double(j) * q + 1.5;
                cara([v.p(a + 1.5, d, z), v.p(a + 18.5, d, z), v.p(a + 18.5, d, z + q - 2.5), v.p(a + 1.5, d, z + q - 2.5)], 0xaebaca);
                linea((a + 7, d, z + q * 0.55), (a + 13, d, z + q * 0.55), 0x3a4152, 1.5)
            }
        }
    }
    func planta(_ x: Double, _ d: Double, _ t: Double = 34, _ k: UInt32 = 0x3f7f45, maceta: UInt32 = 0xc7663f) {
        sombra(x - 7, d - 5, 15, 11); rollo(x, d, 0, 5.4, 9, maceta, arriba: 1.25); let a = v.p(x, d, 9)
        for (i, g) in [-1.25, 1.2, -0.8, 0.85, -0.35, 0.4, 0.02].enumerated() {
            let l = t * [0.62, 0.66, 0.84, 0.8, 0.97, 0.92, 1][i];
            hoja(a, CGPoint(x: a.x + sin(g) * l * 0.8, y: a.y - cos(g) * l), t * 0.15, k, i % 2 == 0 ? 0.86 : 1.12)
        }
    }
    func sofa(_ x: Double, _ d: Double, _ w: Double, _ k: UInt32 = 0xb0573f) {
        sombra(x - 2, d - 3, w + 4, 30); caja(x, d + 18, 0, w, 9, 30, k); caja(x, d, 0, w, 20, 13, k); caja(x, d, 0, 8, 26, 21, k);
        caja(x + w - 8, d, 0, 8, 26, 21, k)
        for i in 0..<2 { caja(x + 10 + Double(i) * (w - 20) / 2, d + 12, 13, 13, 5, 11, i == 0 ? 0xf0c25a : 0xf7efd8) }
    }
    func alfombra(_ x: Double, _ d: Double, _ w: Double, _ p: Double, _ k: UInt32) {
        cara([v.p(x, d, 0), v.p(x + w, d, 0), v.p(x + w, d + p, 0), v.p(x, d + p, 0)], k)
        cara(
            [v.p(x + 4, d + 4, 0), v.p(x + w - 4, d + 4, 0), v.p(x + w - 4, d + p - 4, 0), v.p(x + 4, d + p - 4, 0)], k, 1.14, borde: false)
    }
    func cajas(_ x: Double, _ d: Double, _ n: Int, _ s: Int = 0) {
        let k: UInt32 = 0xc9955a, t = 17.0
        for i in 0..<n {
            let f = i / 3, j = i % 3; let a = x + Double(j) * (t + 1.5) + Double(f) * 5, z = Double(f) * (t - 2)
            if f > 0 && j == 2 { continue }
            caja(a, d + Double((i * 7 + s) % 3) * 2, z, t, 15, t - 2, k);
            linea(
                (a + t / 2, d + Double((i * 7 + s) % 3) * 2, z + t - 2), (a + t / 2, d + Double((i * 7 + s) % 3) * 2, z + t * 0.45),
                0xefdcae, 2.6)
        }
    }
    func barra(_ x: Double, _ d: Double, _ w: Double, _ k: UInt32 = 0x8a5230) {
        sombra(x - 2, d - 4, w + 4, 24); caja(x, d, 0, w, 18, 27, k); caja(x - 2, d - 2, 27, w + 4, 22, 3.2, 0xe9d3a8)
        for i in 1..<max(2, Int(w / 18)) { linea((x + Double(i) * 18, d, 2), (x + Double(i) * 18, d, 25), 0x5f3519, 1) }
    }
    func cafetera(_ x: Double, _ d: Double, _ z: Double) {
        caja(x, d, z, 20, 12, 17, 0xb9402f); caja(x + 2, d - 1, z + 4, 16, 2, 6, 0x232a3d); punto(x + 5, d, z + 13.5, 1.4, 0xffe08a);
        punto(x + 10, d, z + 13.5, 1.4, 0x9be3a5)
    }
    func nevera(_ x: Double, _ d: Double) {
        sombra(x, d - 3, 24, 20); caja(x, d, 0, 24, 18, 58, 0xe8edf0); linea((x, d, 38), (x + 24, d, 38), 0x232a3d, 1);
        linea((x + 4, d, 42), (x + 4, d, 50), 0x6a7284, 2); linea((x + 4, d, 26), (x + 4, d, 34), 0x6a7284, 2)
    }
    func pesas(_ x: Double, _ d: Double) {
        sombra(x, d - 3, 52, 16); caja(x, d, 0, 4, 12, 30, 0x5a6272); caja(x + 48, d, 0, 4, 12, 30, 0x5a6272)
        for f in 0..<2 {
            caja(x + 2, d + 2, 9 + Double(f) * 14, 48, 6, 2.4, 0x7a8498)
            for i in 0..<4 {
                let a = x + 6 + Double(i) * 11;
                for b in [0.0, 6.5] { rollo(a + b, d + 1, 11.4 + Double(f) * 14, 2.6, 4.5, [0xc0452f, 0x2f7f8f, 0xe0a33c, 0x4f7f4a][i]) }
            }
        }
    }
    func banco(_ x: Double, _ d: Double) {  // el de hacer pesas, con su barra
        sombra(x - 3, d - 2, 44, 22); caja(x + 6, d + 5, 0, 4, 6, 12, 0x5a6272); caja(x + 30, d + 5, 0, 4, 6, 12, 0x5a6272);
        caja(x, d + 3, 12, 40, 11, 4, 0xc0452f)
        caja(x + 1, d + 17, 0, 3, 3, 34, 0x5a6272); caja(x + 36, d + 17, 0, 3, 3, 34, 0x5a6272);
        linea((x - 9, d + 16, 33), (x + 49, d + 16, 33), 0x8d97a8, 2.4)
        for a in [x - 7, x + 45] { rollo(a, d + 16, 27, 3.2, 12, 0x2a3040) }
    }
    func cinta(_ x: Double, _ d: Double) {  // la de correr
        sombra(x, d - 2, 46, 20); caja(x, d, 2, 44, 16, 4, 0x3a4152);
        cara([v.p(x + 3, d + 2, 6), v.p(x + 38, d + 2, 6), v.p(x + 38, d + 14, 6), v.p(x + 3, d + 14, 6)], 0x5a6272, borde: false)
        for b in [d + 1, d + 13] { caja(x + 40, b, 4, 3, 2.4, 34, 0x8d97a8) }; caja(x + 36, d, 36, 9, 16, 5, 0x2f7f8f)
    }
    func camilla(_ x: Double, _ d: Double) {
        sombra(x, d - 3, 62, 24); for a in [x + 3, x + 55] { caja(a, d + 3, 0, 3, 14, 17, 0x9aa7b8) }; caja(x, d, 17, 62, 20, 5, 0xf4f8f8);
        caja(x + 18, d - 0.5, 21, 44, 21, 2.6, 0x7fc0c6); caja(x + 3, d + 2, 22, 13, 15, 4, 0xffffff)
    }
    func cajaFuerte(_ x: Double, _ d: Double) {
        sombra(x - 2, d - 3, 46, 28); caja(x, d, 0, 42, 24, 50, 0x5f7d78);
        cara([v.p(x + 4, d, 4), v.p(x + 38, d, 4), v.p(x + 38, d, 46), v.p(x + 4, d, 46)], 0x7a9a94)
        punto(x + 21, d, 26, 9.5, 0xd7dcd9, borde: true); punto(x + 21, d, 26, 4, 0x5f7d78, borde: true);
        for a in [0.0, 2.1, 4.2] {
            let o = v.p(x + 21, d, 26);
            c.stroke(
                Path {
                    $0.move(to: o); $0.addLine(to: CGPoint(x: o.x + cos(a) * 9, y: o.y + sin(a) * 9))
                }, with: .color(trazo), lineWidth: 1.4)
        }
    }
    func monedas(_ x: Double, _ d: Double, _ n: Int) { for i in 0..<n { rollo(x, d, Double(i) * 2.6, 5, 2.6, 0xf0bd3c) } }
    func coche(_ x: Double, _ d: Double, _ k: UInt32 = 0x2f7f8f) {
        sombra(x - 3, d - 4, 92, 38)
        for a in [x + 17, x + 68] { rueda(a, d) }
        caja(x, d, 8, 86, 32, 14, k); caja(x + 17, d + 2, 22, 50, 28, 14, k)
        for (a, w) in [(x + 20.0, 20.0), (x + 43, 21)] {
            cara([v.p(a, d + 2, 24), v.p(a + w, d + 2, 24), v.p(a + w, d + 2, 34), v.p(a, d + 2, 34)], 0xcdeaf5)
        }
        for a in [x + 17, x + 68] { rueda(a, d) }
        punto(x + 83, d, 16, 2.4, 0xffe9a0, borde: true); punto(x + 3, d, 16, 2, 0xe0563f, borde: true)
    }
    private func rueda(_ x: Double, _ d: Double) { punto(x, d, 8, 8.4, 0x262b38, borde: true); punto(x, d, 8, 3.6, 0xc9ced8, borde: true) }
    func bancoDeTrabajo(_ x: Double, _ d: Double) {
        mesa(x, d, 74, 24, alto: 26, 0xc08a50); caja(x + 5, d + 6, 26, 20, 12, 8, 0xc0452f); caja(x + 12, d + 11, 34, 6, 2, 4, 0x3a4152)
        rollo(x + 36, d + 10, 26, 4, 8, 0x4f7f4a);
        for (i, a) in [-0.4, 0.05, 0.45].enumerated() {
            let q = v.p(x + 36, d + 10, 34);
            c.stroke(
                Path {
                    $0.move(to: q); $0.addLine(to: CGPoint(x: q.x + sin(a) * 11, y: q.y - 11))
                }, with: .color(color([0xe0a33c, 0xc0452f, 0x2f6f9f][i])), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        caja(x + 48, d + 4, 26, 20, 14, 5, 0x7a8498)
    }
    func herramientas(_ x: Double, _ z: Double) {
        cuadro(x, z, 62, 32, 0xd9b27a)
        for i in 0..<5 {
            let a = x + 8 + Double(i) * 11.5; linea((a, 100, z + 8), (a, 100, z + 25), 0x6b4a2a, 2.6);
            linea((a - 3.5, 100, z + 25), (a + 3.5, 100, z + 25), [0x5a6272, 0xc0452f, 0x5a6272, 0x2f7f8f, 0x5a6272][i], 4)
        }
    }
    func telescopio(_ x: Double, _ d: Double) {
        let q = v.p(x, d, 30);
        for a in [-9.0, 0, 9] {
            c.stroke(
                Path {
                    $0.move(to: q); $0.addLine(to: v.p(x + a, d + (a == 0 ? 8 : 0), 0))
                }, with: .color(color(0x6b4a2a)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
        var g = c; g.translateBy(x: q.x, y: q.y); g.rotate(by: .degrees(-32)); let r = CGRect(x: -17, y: -5, width: 38, height: 10)
        g.fill(Path(roundedRect: r, cornerRadius: 2), with: .color(color(0x3b5a8f)));
        g.stroke(Path(roundedRect: r, cornerRadius: 2), with: .color(trazo), lineWidth: grosor);
        g.fill(Path(CGRect(x: 15, y: -6.4, width: 6, height: 12.8)), with: .color(color(0xe0a33c)))
    }
    /// Una mesa redonda de terraza, con sus tazas.
    func velador(_ x: Double, _ d: Double, _ k: UInt32 = 0xf3e6c8) {
        sombra(x - 11, d - 6, 22, 13); rollo(x, d, 0, 2, 18, 0x5a4634); rollo(x, d, 18, 13, 2.4, k);
        rollo(x - 4, d, 20.4, 2.4, 3.6, 0xffffff); rollo(x + 5, d + 2, 20.4, 2.4, 3.6, 0xc0452f)
    }
    func sombrilla(_ x: Double, _ d: Double, _ k: UInt32 = 0x2f8f86) {
        let b = v.p(x, d, 0), t = v.p(x, d, 62), r = 34.0;
        c.stroke(
            Path {
                $0.move(to: b); $0.addLine(to: t)
            }, with: .color(color(0x7a5232)), lineWidth: 2.4)
        let p = Path {
            $0.move(to: CGPoint(x: t.x - r, y: t.y + 12));
            $0.addQuadCurve(to: CGPoint(x: t.x + r, y: t.y + 12), control: CGPoint(x: t.x, y: t.y - 24));
            for i in 0..<4 {
                let a = t.x + r - Double(i) * r / 2;
                $0.addQuadCurve(to: CGPoint(x: a - r / 2, y: t.y + 12), control: CGPoint(x: a - r / 4, y: t.y + 7))
            }
        }
        c.fill(p, with: .color(color(k)));
        for i in 1..<4 {
            let a = t.x - r + Double(i) * r / 2;
            c.stroke(
                Path {
                    $0.move(to: CGPoint(x: t.x, y: t.y - 6)); $0.addLine(to: CGPoint(x: a, y: t.y + 11))
                }, with: .color(trazo.opacity(0.5)), lineWidth: 0.8)
        }
        c.stroke(p, with: .color(trazo), lineWidth: grosor)
    }
    func arbol(_ x: Double, _ d: Double, _ t: Double, _ k: UInt32 = 0x4f8a4a, nieve: Bool = false) {
        rollo(x, d, 0, 7, 9, 0x8a5230, arriba: 1.2); let a = v.p(x, d, 9);
        c.stroke(
            Path {
                $0.move(to: a); $0.addLine(to: CGPoint(x: a.x, y: a.y - t * 0.5))
            }, with: .color(color(0x6b4a2a)), lineWidth: 3)
        for (i, q) in [(0.0, 0.72, 0.30), (-0.22, 0.56, 0.23), (0.22, 0.58, 0.23), (0.04, 0.92, 0.22)].enumerated() {
            let r = t * q.2, e = Path(ellipseIn: CGRect(x: a.x + q.0 * t - r, y: a.y - q.1 * t - r, width: r * 2, height: r * 1.8));
            c.fill(e, with: .color(color(k, i % 2 == 0 ? 1 : 0.84))); c.stroke(e, with: .color(trazo), lineWidth: grosor)
        }
        if nieve {
            for q in [(-0.12, 1.02, 0.14), (0.12, 1.06, 0.13), (-0.3, 0.72, 0.1), (0.32, 0.74, 0.1)] {
                let r = t * q.2;
                c.fill(
                    Path(ellipseIn: CGRect(x: a.x + q.0 * t - r, y: a.y - q.1 * t - r * 0.5, width: r * 2, height: r)),
                    with: .color(.white.opacity(0.92)))
            }
        }
    }
    /// El árbol de Navidad, con sus luces (`t` las hace parpadear).
    func abeto(_ x: Double, _ d: Double, _ t: Double, _ s: Double = 1) {
        let a = v.p(x, d, 0); caja(x - 3 * s, d, 0, 6 * s, 5, 8 * s, 0x6b4a2a)
        for i in 0..<3 {
            let y = a.y - (8 + Double(i) * 13) * s, w = (21 - Double(i) * 5.5) * s
            let p = Path {
                $0.move(to: CGPoint(x: a.x - w, y: y)); $0.addLine(to: CGPoint(x: a.x, y: y - 22 * s));
                $0.addLine(to: CGPoint(x: a.x + w, y: y));
                $0.addQuadCurve(to: CGPoint(x: a.x - w, y: y), control: CGPoint(x: a.x, y: y + 7 * s))
            }
            c.fill(p, with: .color(color(0x2f7a45, i == 1 ? 1.1 : 0.95))); c.stroke(p, with: .color(trazo), lineWidth: grosor)
            for j in 0..<4 {
                let f = (Double(j) + 0.5) / 4, on = Int(t * 1.4 + Double(i + j)) % 3 != 0;
                c.fill(
                    Path(ellipseIn: CGRect(x: a.x - w * 0.8 + w * 1.6 * f - 1.7, y: y - 3 * s - 1.7, width: 3.4, height: 3.4)),
                    with: .color(
                        Color([0xffd35c, 0xff6a55, 0x5fd8ff, 0xffffff][j], [0xffd35c, 0xff6a55, 0x5fd8ff, 0xffffff][j]).opacity(
                            on ? 1 : 0.35)))
            }
        }
        c.fill(Path(ellipseIn: CGRect(x: a.x - 3.4, y: a.y - 60 * s, width: 6.8, height: 6.8)), with: .color(Color(0xffd35c, 0xffd35c)))
    }
    func farola(_ x: Double, _ d: Double, _ alto: Double = 74) {
        let b = v.p(x, d, 0), t = v.p(x, d, alto);
        c.stroke(
            Path {
                $0.move(to: b); $0.addLine(to: t)
            }, with: .color(color(0x2a3040)), lineWidth: 3);
        caja(x - 4, d, 0, 8, 6, 5, 0x2a3040)
        c.fill(
            Path(ellipseIn: CGRect(x: t.x - 26, y: t.y - 24, width: 52, height: 48)),
            with: .radialGradient(
                Gradient(colors: [Color(0xffe9a0, 0xffe9a0).opacity(0.55), .clear]), center: t, startRadius: 0, endRadius: 26))
        c.fill(Path(ellipseIn: CGRect(x: t.x - 6, y: t.y - 7, width: 12, height: 12)), with: .color(Color(0xfff2b8, 0xfff2b8)));
        c.stroke(Path(ellipseIn: CGRect(x: t.x - 6, y: t.y - 7, width: 12, height: 12)), with: .color(trazo), lineWidth: grosor)
    }
    /// Un puesto de periódicos.
    func quiosco(_ x: Double, _ d: Double) {
        sombra(x - 3, d - 4, 78, 30); caja(x, d, 0, 72, 24, 34, 0xb9402f)
        for i in 0..<4 {
            let a = x + 4 + Double(i) * 17; cara([v.p(a, d, 15), v.p(a + 14, d, 15), v.p(a + 14, d, 31), v.p(a, d, 31)], 0xfdfbf0);
            linea((a + 2.5, d, 27.5), (a + 11.5, d, 27.5), 0x232a3d, 2); linea((a + 2.5, d, 23.5), (a + 11.5, d, 23.5), 0x8a90a0, 0.9);
            linea((a + 2.5, d, 20.5), (a + 9, d, 20.5), 0x8a90a0, 0.9)
        }
        toldo(x - 3, d - 10, 38, 78, 0xc0452f)
    }
    func toldo(_ x: Double, _ d: Double, _ z: Double, _ w: Double, _ k: UInt32) {
        let n = max(3, Int(w / 11)), a = w / Double(n)
        for i in 0..<n {
            cara(
                [
                    v.p(x + Double(i) * a, d, z), v.p(x + Double(i + 1) * a, d, z), v.p(x + Double(i + 1) * a, d + 14, z + 13),
                    v.p(x + Double(i) * a, d + 14, z + 13),
                ], i % 2 == 0 ? k : 0xfdf6e3)
        }
    }
    func buzon(_ x: Double, _ d: Double) {
        sombra(x - 9, d - 4, 20, 14); rollo(x, d, 0, 8, 28, 0xe0a33c);
        cara([v.p(x - 5, d - 3, 21), v.p(x + 5, d - 3, 21), v.p(x + 5, d - 3, 23.4), v.p(x - 5, d - 3, 23.4)], 0x232a3d)
    }
}

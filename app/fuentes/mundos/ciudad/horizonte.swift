// horizonte.swift — la ciudad de noche: el fondo del mundo Ciudad y de la oficina. Tres filas de edificios con sus ventanas encendidas, la
// luna y las luces de la calle subiendo por abajo. Siempre es la misma ciudad.
import SwiftUI

struct Horizonte: View, Equatable {
    /// 0 de día, 1 de noche: la oficina también lo usa con sol.
    var noche = 1.0
    var nieve = false
    /// Su fase de esta noche: `Luna.fase`.
    var luna = 0.5
    var lunaEn = CGPoint(x: 0.88, y: 0.13)
    /// A qué altura quedan los tejados: más alto cuanto más se quiera ver.
    var alto = 0.62
    /// Solo en la portada: en las demás páginas cae detrás de los botones de arriba.
    var conLuna = true
    /// Solo el cielo y sus estrellas, para poner delante otra ciudad (la oficina).
    var soloCielo = false
    var body: some View {
        Canvas(rendersAsynchronously: true) { c, s in
            let n = noche, k = { (dia: UInt32, no: UInt32) -> Color in Pigmento(dia).con(Pigmento(no), n).color }
            c.fill(
                Path(CGRect(origin: .zero, size: s)),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: k(0x6fb3dd, 0x0b1430), location: 0), .init(color: k(0xa9d5ea, 0x16264f), location: 0.5),
                        .init(color: k(0xe6f1ee, 0x34406f), location: 0.86), .init(color: k(0xf3efe0, 0x6a5470), location: 1),
                    ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
            var d = Dado(77)
            if n > 0.4 {
                for _ in 0..<Int(s.width * s.height / 9000) {
                    let p = CGPoint(x: d.tira() * s.width, y: d.tira() * s.height * 0.6), r = d.entre(0.4, 1.2)
                    c.fill(
                        Path(ellipseIn: CGRect(x: p.x, y: p.y, width: r * 2, height: r * 2)),
                        with: .color(.white.opacity(d.entre(0.15, 0.7) * n)))
                }
                if soloCielo { return }
                if conLuna { Self.laLuna(c, s, luna, CGPoint(x: s.width * lunaEn.x, y: s.height * lunaEn.y), n) }
            } else {
                for i in 0..<6 {
                    let x = d.tira() * s.width, y = s.height * d.entre(0.05, 0.36), w = d.entre(70, 190); _ = i
                    for j in 0..<4 {
                        let r = w * d.entre(0.16, 0.26);
                        c.fill(
                            Path(ellipseIn: CGRect(x: x + Double(j) * w * 0.2 - r, y: y - r * 0.6, width: r * 2, height: r * 1.2)),
                            with: .color(.white.opacity(0.62)))
                    }
                }
            }
            // Tres filas: la de atrás, clara y con poca luz; la de delante, oscura y con las ventanas grandes
            for f in 0..<3 {
                let q = Double(f), cuerpo = k([0xb4cbd6, 0x93afbf, 0x7291a6][f], [0x24356a, 0x1a2852, 0x101b3a][f]),
                    luz = [0xffe6a3, 0xffdc86, 0xffd35c][f] as UInt32
                var x = -20.0
                while x < s.width + 20 {
                    let w = d.entre(38, 84) * (0.8 + q * 0.28), h = s.height * alto * d.entre(0.40, 1) * (1 - q * 0.20), y = s.height - h
                    c.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(cuerpo))
                    let t = d.tira()
                    if t < 0.22 {
                        c.fill(Path(CGRect(x: x + w / 2 - 1, y: y - 26, width: 2, height: 26)), with: .color(cuerpo));
                        if n > 0.4 {
                            c.fill(
                                Path(ellipseIn: CGRect(x: x + w / 2 - 2, y: y - 28, width: 4, height: 4)),
                                with: .color(Color(0xff5a4a, 0xff5a4a)))
                        }
                    } else if t < 0.42 {
                        c.fill(Path(CGRect(x: x + w * 0.2, y: y - 9, width: w * 0.6, height: 10)), with: .color(cuerpo))
                    } else if t < 0.52 {
                        c.fill(
                            Path {
                                $0.move(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: x + w / 2, y: y - w * 0.34));
                                $0.addLine(to: CGPoint(x: x + w, y: y)); $0.closeSubpath()
                            }, with: .color(cuerpo))
                    }
                    if nieve { c.fill(Path(CGRect(x: x - 1, y: y - 2.5, width: w + 2, height: 4)), with: .color(.white.opacity(0.75))) }
                    // Las ventanas: la mitad, a oscuras
                    let a = 4.0 + q * 1.4, b = a * 1.35, px = a * 2.05, py = b * 1.95,
                        encendidas = [0.26, 0.34, 0.40][f] * (n > 0.4 ? 1 : 0)
                    var yy = y + 9
                    while yy < s.height - 4 {
                        var xx = x + 6
                        while xx + a < x + w - 4 {
                            let u = d.tira()
                            c.fill(
                                Path(CGRect(x: xx, y: yy, width: a, height: b)),
                                with: .color(
                                    u < encendidas
                                        ? Color(luz, luz).opacity(0.35 + u * 1.5) : n > 0.4 ? .white.opacity(0.035) : .white.opacity(0.3)));
                            xx += px
                        }
                        yy += py
                    }
                    x += w + d.entre(-3, 9)
                }
                // La bruma de las luces, entre fila y fila
                c.fill(
                    Path(CGRect(x: 0, y: s.height * 0.55, width: s.width, height: s.height * 0.45)),
                    with: .linearGradient(
                        Gradient(colors: [k(0xf3efe0, 0x6a5a86).opacity(0), k(0xf3efe0, 0x6a5a86).opacity(0.30)]),
                        startPoint: CGPoint(x: 0, y: s.height * 0.55), endPoint: CGPoint(x: 0, y: s.height)))
            }
        }
        .accessibilityHidden(true)
    }
    private static func laLuna(_ c: GraphicsContext, _ s: CGSize, _ fase: Double, _ l: CGPoint, _ n: Double) {
        let redondo = { (x: Double, y: Double, r: Double) in Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
        let halo = Gradient(colors: [Color(0xcfe0ff, 0xcfe0ff).opacity(0.22 * n), .clear])
        c.fill(redondo(l.x, l.y, 90), with: .radialGradient(halo, center: l, startRadius: 10, endRadius: 90))
        c.fill(redondo(l.x, l.y, 21), with: .color(Color(0x2a3a66, 0x2a3a66).opacity(0.55)))
        let llena = Luna.trazo(fase, l, 21)
        c.fill(llena, with: .color(Color(0xf3f0d9, 0xf3f0d9)))
        var cara = c
        cara.clip(to: llena)
        for (x, y, r) in [(-7.0, -5.0, 4.5), (6, 4, 6), (-3, 9, 3)] {
            cara.fill(redondo(l.x + x, l.y + y, r), with: .color(Color(0xd9d5b8, 0xd9d5b8).opacity(0.7)))
        }
    }
}

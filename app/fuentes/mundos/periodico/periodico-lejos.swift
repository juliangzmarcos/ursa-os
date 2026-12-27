// periodico-lejos.swift — el modo mesa del Periódico: la hora es el titular. Detrás, impreso en puntos, el sol va cruzando la página según la
// hora que es; de noche, la luna.
#if os(macOS)
    import SwiftUI

    struct PortadaDeLejos: View {
        let d: DeLejos
        var body: some View {
            GeometryReader { g in
                let k = DeLejos.escala(g.size)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(d.fecha).italic().frame(maxWidth: .infinity, alignment: .leading)
                        Text(Cabecero.nombre).font(.system(size: 40 * k, weight: .black, design: .serif)).kerning(-0.8 * k)
                        Text(Cabecero.edicion(d.t)).italic().frame(maxWidth: .infinity, alignment: .trailing)
                    }.font(.system(size: 21 * k, design: .serif)).lineLimit(1).padding(.bottom, 11 * k)
                    Doble().scaleEffect(y: max(1, k), anchor: .top)
                    Text(d.hora).font(.system(size: 480 * k, weight: .black, design: .serif)).kerning(-22 * k).monospacedDigit().lineLimit(
                        1
                    )
                    .minimumScaleFactor(0.5).frame(maxWidth: .infinity, alignment: .center).frame(height: 452 * k).cambiaSola(d.hora)
                    .background { SolDeTrama(t: d.t) }
                    Rectangle().frame(height: max(1, 1.2 * k))
                    HStack(alignment: .top, spacing: 0) {
                        VStack(alignment: .leading, spacing: 0) {
                            ladillo(d.ahora.arriba, k)
                            Text(d.ahora.titulo).font(.system(size: 74 * k, weight: .black, design: .serif)).kerning(-2.4 * k).lineLimit(2)
                                .minimumScaleFactor(
                                    0.55
                                ).fixedSize(horizontal: false, vertical: true).padding(.top, 2 * k)
                            if !d.ahora.detalle.isEmpty {
                                Text(d.ahora.detalle).font(.system(size: 28 * k, design: .serif)).italic().lineLimit(2).padding(.top, 4 * k)
                            }
                            if let a = d.ahora.avance { ReglaDeImprenta(avance: a).frame(height: 24 * k).padding(.top, 20 * k) }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        if !d.luego.isEmpty {
                            Rectangle().fill(Tono.tinta.opacity(0.5)).frame(width: max(0.7, k)).padding(.horizontal, 34 * k)
                            VStack(alignment: .leading, spacing: 12 * k) {
                                ladillo(d.luego[0].manana ? "Mañana" : "Después", k)
                                ForEach(d.luego) { l in
                                    HStack(alignment: .firstTextBaseline, spacing: 16 * k) {
                                        Text(l.hora).font(.system(size: 28 * k, weight: .black, design: .serif)).monospacedDigit()
                                            .foregroundStyle(Tono.acento)
                                        Text(l.titulo).font(.system(size: 30 * k, weight: .medium, design: .serif)).lineLimit(1)
                                            .minimumScaleFactor(0.7)
                                    }
                                }
                            }.frame(width: g.size.width * 0.34, alignment: .leading)
                        }
                    }.padding(.top, 20 * k).frame(maxHeight: .infinity, alignment: .top)
                }
                .foregroundStyle(Tono.tinta).padding(.horizontal, 58 * k).padding(.top, 34 * k).padding(.bottom, 26 * k)
            }.background { Tono.fondo }
        }
        private func ladillo(_ t: String, _ k: CGFloat) -> some View {
            Text(t.uppercased()).font(.system(size: 20 * k, weight: .bold, design: .serif)).kerning(2 * k).foregroundStyle(Tono.acento)
        }
    }

    /// Una regla de tipógrafo: lo que va hecho, macizo.
    private struct ReglaDeImprenta: View {
        let avance: Double
        var body: some View {
            Canvas { c, s in
                let n = 40, w = s.width / Double(n)
                for i in 0...n {
                    let h = i % 10 == 0 ? s.height : i % 5 == 0 ? s.height * 0.72 : s.height * 0.46
                    c.fill(
                        Path(CGRect(x: min(s.width - 1.2, Double(i) * w), y: s.height - h, width: 1.2, height: h)), with: .color(Tono.tinta)
                    )
                }
                c.fill(
                    Path(CGRect(x: 0, y: s.height * 0.58, width: s.width * min(1, max(0, avance)), height: s.height * 0.42)),
                    with: .color(Tono.tinta))
            }.accessibilityHidden(true)
        }
    }

    /// El sol (o la luna), en puntos de imprenta. La raya de debajo de la hora es el horizonte: sale por la izquierda y se pone por la derecha.
    private struct SolDeTrama: View {
        let t: Date
        var body: some View {
            let noche = Estilo.noche(t), f = Self.donde(t), k = Tono.acento
            Canvas { c, s in
                let ancho = Double(s.width), alto = Double(s.height), r = alto * 0.53
                let o = CGPoint(x: ancho * (0.12 + 0.76 * f), y: alto * (1.02 - 0.50 * sin(Double.pi * f)))
                let paso = max(5, alto / 44), g = Double.pi / 12, n = Int(r / paso) + 2
                var p = Path()
                for i in -n...n {
                    for j in -n...n {
                        let x = Double(i) * paso, y = Double(j) * paso, dx = x * cos(g) - y * sin(g), dy = x * sin(g) + y * cos(g)
                        // Macizo por arriba y deshaciéndose hacia abajo. La luna, en menguante
                        guard hypot(dx, dy) < r, !noche || hypot(dx - r * 0.46, dy + r * 0.16) > r * 0.92 else { continue }
                        let v = max(0.10, 0.92 - 0.72 * (dy + r) / (2 * r)), z = paso * 0.64 * v.squareRoot()
                        p.addEllipse(in: CGRect(x: o.x + dx - z, y: o.y + dy - z, width: z * 2, height: z * 2))
                    }
                }
                c.fill(p, with: .color(k.opacity(noche ? 0.75 : 0.9)))
            }.accessibilityHidden(true)
        }
        /// De 0 a 1: cuánto ha cruzado del cielo.
        private static func donde(_ t: Date) -> Double {
            let c = Fechas.cal.dateComponents([.hour, .minute], from: t), h = Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
            return Estilo.noche(t) ? (h >= 12 ? (h - 17.5) / 14 : (h + 6.5) / 14) : min(1, max(0, (h - 6.5) / 14.5))
        }
    }
#endif

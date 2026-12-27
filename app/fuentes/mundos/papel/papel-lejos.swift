// papel-lejos.swift — el modo mesa de Papel: un reloj dibujado a tinta en una hoja del cuaderno. Lo que queda de lo que se está haciendo va
// pintado a la acuarela entre la aguja y la hora a la que acaba, y así se ve sin leer nada.
#if os(macOS)
    import SwiftUI

    struct PapelDeLejos: View {
        let d: DeLejos
        var body: some View {
            GeometryReader { g in
                let k = DeLejos.escala(g.size), lado = min(g.size.height * 0.80, g.size.width * 0.46)
                HStack(alignment: .center, spacing: 74 * k) {
                    EnMarcha(cuadros: 1) { ya in RelojATinta(t: Paletas.paradas ? d.t : ya, fin: d.fin, color: d.color) }.frame(
                        width: lado, height: lado)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .firstTextBaseline, spacing: 18 * k) {
                            Text(d.hora).font(.system(size: 104 * k, weight: .light)).kerning(-3 * k).monospacedDigit().cambiaSola(d.hora)
                            Text(d.fecha).font(.aMano(34 * k)).foregroundStyle(Tono.acento).rotationEffect(.degrees(-2)).lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                        Trazo(que: .raya, semilla: 8, grosor: 1.5 * k, color: Tono.tinta.opacity(0.5)).frame(height: 10 * k).padding(
                            .bottom, 30 * k)
                        Text(d.ahora.arriba).font(.aMano(33 * k)).foregroundStyle(Tono.examen)
                        Text(d.ahora.titulo).font(.system(size: 58 * k, weight: .semibold)).kerning(-1.3 * k).lineLimit(2)
                            .minimumScaleFactor(0.6)
                            .fixedSize(horizontal: false, vertical: true).padding(.top, 2 * k)
                        if !d.ahora.detalle.isEmpty {
                            Text(d.ahora.detalle).font(.system(size: 25 * k)).foregroundStyle(.secondary).lineLimit(2).padding(.top, 5 * k)
                        }
                        if !d.luego.isEmpty {
                            VStack(alignment: .leading, spacing: 13 * k) {
                                Text(d.luego[0].manana ? "Mañana" : "Después").font(.aMano(33 * k)).foregroundStyle(Tono.acento)
                                ForEach(d.luego) { l in
                                    HStack(alignment: .firstTextBaseline, spacing: 16 * k) {
                                        Text(l.hora).font(.system(size: 25 * k, weight: .semibold)).monospacedDigit().frame(
                                            width: 84 * k, alignment: .trailing)
                                        Text(l.titulo).font(.aMano(35 * k)).lineLimit(1).minimumScaleFactor(0.6)
                                    }
                                }
                            }.padding(.top, 44 * k)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.leading, 70 * k).padding(.trailing, 60 * k).frame(width: g.size.width, height: g.size.height).foregroundStyle(
                    Tono.tinta)
            }.background { HojaDePapel() }
        }
    }

    private struct RelojATinta: View {
        let t: Date, fin: Date?, color: Color
        var body: some View {
            Canvas { c, s in
                let o = CGPoint(x: s.width / 2, y: s.height / 2), r = s.width / 2 - 8,
                    q = Fechas.cal.dateComponents([.hour, .minute, .second], from: t),
                    seg = Double(q.second ?? 0), min = Double(q.minute ?? 0) + seg / 60, hora = Double((q.hour ?? 0) % 12) + min / 60
                func en(_ vuelta: Double, _ l: Double) -> CGPoint {
                    let a = vuelta * 2 * .pi - .pi / 2; return CGPoint(x: o.x + cos(a) * l, y: o.y + sin(a) * l)
                }
                // La mancha de fondo: varias aguadas casi iguales, que se juntan más oscuras por el borde
                for i in 0..<5 {
                    c.fill(mancha(o, r * (0.93 + 0.012 * Double(i)), i, nil), with: .color(Tono.acento.opacity(0.026)))
                }
                // Lo que queda, entre la aguja y la hora a la que acaba. Con más de una hora, la vuelta entera
                if let fin, fin > t {
                    let quedan = Swift.min(60, fin.timeIntervalSince(t) / 60), a = min / 60, b = a + quedan / 60
                    let agua = Self.aguada(color)
                    for i in 0..<4 {
                        c.fill(mancha(o, r * (0.80 + 0.008 * Double(i)), i + 9, (a, b)), with: .color(agua.opacity(0.17)))
                    }
                    c.stroke(
                        mancha(o, r * 0.82, 11, (a, b)), with: .color(agua.opacity(0.75)),
                        style: StrokeStyle(lineWidth: r * 0.006, lineJoin: .round))
                }
                let tinta = { (g: Double) in StrokeStyle(lineWidth: r * g, lineCap: .round, lineJoin: .round) }
                let marco = CGRect(x: o.x - r, y: o.y - r, width: r * 2, height: r * 2)
                c.stroke(Pulso.vuelta(marco.insetBy(dx: r * 0.02, dy: r * 0.02), 4), with: .color(Tono.tinta), style: tinta(0.011))
                c.stroke(
                    Pulso.vuelta(marco.insetBy(dx: r * 0.032, dy: r * 0.028), 9, hasta: 0.97), with: .color(Tono.tinta.opacity(0.5)),
                    style: tinta(0.005))
                for i in 0..<60 {
                    let gorda = i % 5 == 0, f = Double(i) / 60
                    c.stroke(
                        Pulso.raya(en(f, r * (gorda ? 0.885 : 0.915)), en(f + Pulso.azar(3, i) * 0.0006, r * 0.945), i, tiembla: 0.5),
                        with: .color(Tono.tinta.opacity(gorda ? 0.95 : 0.45)), style: tinta(gorda ? 0.012 : 0.005))
                }
                for (i, n) in ["12", "3", "6", "9"].enumerated() {
                    c.draw(c.resolve(Text(n).font(.aMano(r * 0.17)).foregroundStyle(Tono.tinta)), at: en(Double(i) / 4, r * 0.745))
                }
                c.stroke(
                    Pulso.raya(en(hora / 12 + 0.5, r * 0.10), en(hora / 12, r * 0.47), 5, tiembla: 1.2), with: .color(Tono.tinta),
                    style: tinta(0.034))
                c.stroke(
                    Pulso.raya(en(min / 60 + 0.5, r * 0.12), en(min / 60, r * 0.70), 6, tiembla: 1.4), with: .color(Tono.tinta),
                    style: tinta(0.020))
                c.stroke(
                    Pulso.raya(en(seg / 60 + 0.5, r * 0.16), en(seg / 60, r * 0.80), 7, tiembla: 0.8), with: .color(Tono.examen),
                    style: tinta(0.007))
                c.fill(
                    Path(ellipseIn: CGRect(x: o.x - r * 0.032, y: o.y - r * 0.032, width: r * 0.064, height: r * 0.064)),
                    with: .color(Tono.tinta))
            }.accessibilityHidden(true)
        }
        /// El mismo color con agua: más claro y más vivo. Sin esto, la tinta casi negra del cuaderno manchaba de gris.
        private static func aguada(_ c: Color) -> Color {
            func de(_ m: ColorScheme, _ luz: Double) -> UInt32 {
                var e = EnvironmentValues(); e.colorScheme = m
                let r = c.resolve(in: e), o = Pigmento(Double(r.red), Double(r.green), Double(r.blue)).oklch
                return Pigmento(l: luz, c: max(0.09, o.c), h: o.h).hex
            }
            return Color(de(.light, 0.64), de(.dark, 0.72))
        }
        /// Un círculo (o un trozo, de una fracción de vuelta a otra) con el borde irregular del agua al secarse.
        private func mancha(_ o: CGPoint, _ r: Double, _ s: Int, _ trozo: (Double, Double)?) -> Path {
            let (a, b) = trozo ?? (0, 1), n = max(6, Int((b - a) * 260))
            var p = Path(); if trozo != nil { p.move(to: o) }
            for i in 0...n {
                let f = a + (b - a) * Double(i) / Double(n), g = f * 2 * .pi - .pi / 2,
                    k = r * (1 + 0.010 * sin(g * 5 + Double(s)) + 0.007 * sin(g * 11 + Double(s) * 2.3) + 0.0015 * Pulso.azar(s, i))
                let q = CGPoint(x: o.x + cos(g) * k, y: o.y + sin(g) * k);
                if i == 0 && trozo == nil { p.move(to: q) } else { p.addLine(to: q) }
            }
            p.closeSubpath(); return p
        }
    }
#endif

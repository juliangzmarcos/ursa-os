// piezas.swift — dibujos que se repiten: la Osa, los anillos y la barra del día.
import SwiftUI

/// La Osa Mayor del icono. Con `encendidas`, cada estrella es un día de la semana y brillan las de los días con algo hecho.
struct Osa: View {
    var color = Color.white
    var encendidas: [Bool]?
    static let puntos: [CGPoint] = [(30, 118), (55, 96), (76, 95), (101, 91), (117, 106), (149, 87), (141, 62)].map {
        CGPoint(x: $0.0, y: $0.1)
    }
    var body: some View {
        Canvas { c, t in
            let e = t.width / 140, p = Osa.puntos.map { CGPoint(x: ($0.x - 20) * e, y: ($0.y - 50) * e) }
            var l = Path()
            l.addLines(p); l.addLine(to: p[3])
            c.stroke(l, with: .color(color.opacity(0.45)), style: StrokeStyle(lineWidth: 1.6 * e, lineCap: .round, lineJoin: .round))
            for (i, q) in p.enumerated() {
                let luce = encendidas.map { $0.indices.contains(i) && $0[i] }, r = (luce.map { $0 ? 4.6 : 2.6 } ?? (i == 3 ? 2.4 : 3.8)) * e
                let bola = { (r: CGFloat) in Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: r * 2, height: r * 2)) }
                if luce != false { c.fill(bola(r * 2.2), with: .color(color.opacity(luce == true ? 0.22 : 0.14))) }
                c.fill(bola(r), with: .color(color.opacity(luce == false ? 0.5 : 1)))
            }
        }
        .aspectRatio(140 / 80, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// El anillo de siempre. En la app se pide con `Anillo`, que cada mundo dibuja a su manera; los widgets usan este.
struct AnilloLiso<C: View>: View {
    var valor: Double, color: Color, grosor: CGFloat = 9
    @ViewBuilder var centro: C
    var body: some View {
        ZStack {
            Circle().stroke(Tono.tinta.opacity(0.13), lineWidth: grosor)
            Circle().trim(from: 0, to: min(1, max(0.001, valor))).stroke(color, style: StrokeStyle(lineWidth: grosor, lineCap: .round))
                .rotationEffect(
                    .degrees(-90))
            centro
        }
    }
}

/// Una barra con trozos de colores.
struct Barrita: View {
    let trozos: [(Double, Color)]
    var alto: CGFloat = 8
    var body: some View { if trozos.count == 1 { Avance(valor: trozos[0].0, color: trozos[0].1, alto: alto) } else { porTrozos } }
    private var porTrozos: some View {
        GeometryReader { g in
            HStack(spacing: 0) {
                ForEach(Array(trozos.enumerated()), id: \.offset) { _, t in Rectangle().fill(t.1).frame(width: max(0, g.size.width * t.0)) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).background(Tono.suave)
        }
        .frame(height: alto).clipShape(Pastilla()).accessibilityHidden(true)
    }
}

/// El día en una barra: cada cosa donde cae, y una raya en la hora que es.
struct BarraDelDia: View {
    let eventos: [Evento], ahora: Date
    var conAhora = true, quedan: Set<String> = []  // lo de estudiar que se quedó sin hacer no se apaga: aún cuenta
    private var horas: ClosedRange<Double> {
        let i = eventos.map { h($0.inicio) }.min() ?? 9, f = eventos.map { max(h($0.fin), h($0.inicio) + 0.5) }.max() ?? 21
        return min(8, i.rounded(.down))...max(22, f.rounded(.up))
    }
    private func h(_ d: Date) -> Double {
        let c = Fechas.cal.dateComponents([.hour, .minute], from: d)
        return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
    }
    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                let r = horas, x = { (v: Double) in CGFloat((v - r.lowerBound) / (r.upperBound - r.lowerBound)) * g.size.width }
                ZStack(alignment: .leading) {
                    Pastilla().fill(Tono.suave).frame(height: 14)
                    ForEach(eventos) { e in
                        let a = x(h(e.inicio)), b = x(max(h(e.fin) < h(e.inicio) ? r.upperBound : h(e.fin), h(e.inicio) + 0.25))
                        Pastilla().fill(Tono.de(e.tipo)).frame(width: max(14, b - a), height: 14).offset(x: a)
                            .opacity(e.fin < ahora && !quedan.contains(e.id) ? 0.35 : 1).help("\(Fechas.hora(e.inicio)) · \(e.titulo)")
                    }
                    if conAhora, r.contains(h(ahora)) {
                        Capsule().fill(.primary).frame(width: 3, height: 26).offset(x: x(h(ahora)) - 1.5)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 28)
            HStack {
                let r = horas
                ForEach(Array(stride(from: r.lowerBound, through: r.upperBound, by: 2)), id: \.self) { v in
                    Text("\(Int(v))").font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                    if v + 2 <= r.upperBound { Spacer(minLength: 0) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Your day: "
                + (eventos.isEmpty ? "nothing with a time" : eventos.map { "\(Fechas.hora($0.inicio)), \($0.titulo)" }.joined(separator: "; ")))
    }
}

struct FilaEvento: View {
    @Environment(\.movil) var movil
    let e: Evento, ahora: Date
    var queda: Int?  // minutos sin hacer, si es de estudiar y ya pasó su hora
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(Fechas.hora(e.inicio)).font(.body.monospacedDigit()).foregroundStyle(.secondary).frame(width: 46, alignment: .trailing)
            Image(systemName: Tono.icono(e.tipo)).font(.callout).foregroundStyle(Tono.de(e.tipo)).frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.titulo).fontWeight(.medium)
                if !e.detalle.isEmpty { Text(Texto.mayuscula(e.detalle)).font(.callout).foregroundStyle(.secondary).lineLimit(2) }
                // al lado aplastaba el nombre
                if movil && !e.lugar.isEmpty { Text(e.lugar).font(.callout).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 8)
            if let queda {
                Text("\(Fechas.duracion(queda)) left").font(.callout.weight(.medium)).foregroundStyle(Tono.de(e.tipo)).lineLimit(1)
            } else {
                Text(e.lugar.isEmpty || movil ? Fechas.duracion(e.minutos) : e.lugar).font(.callout).foregroundStyle(.secondary).lineLimit(
                    1)
            }
        }
        .padding(.vertical, 5).opacity(e.fin < ahora && queda == nil ? 0.45 : 1)
    }
}

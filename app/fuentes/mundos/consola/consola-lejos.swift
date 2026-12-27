// consola-lejos.swift — el modo mesa de la Consola: la hora en bloques y, por detrás, el juego de la vida de Conway: cada minuto se siembra con
// las cifras de la hora, y de ahí sale lo que sale.
#if os(macOS)
    import SwiftUI

    struct ConsolaDeLejos: View {
        let d: DeLejos
        var body: some View {
            GeometryReader { g in
                let k = DeLejos.escala(g.size), n = Persona.yo.nombre.isEmpty ? "tu" : Texto.sinTildes(Persona.yo.nombre.lowercased())
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 14 * k) {
                        Text("\(Text(verbatim: n + "@mesa").foregroundStyle(Tono.acento)) ~ % ahora --lejos").lineLimit(1);
                        Spacer(minLength: 0);
                        Text(d.fecha.lowercased()).foregroundStyle(.secondary).lineLimit(1)
                    }.font(.mono(23 * k))
                    Spacer(minLength: 0)
                    HStack(alignment: .center, spacing: 66 * k) {
                        HoraEnBloques(texto: d.hora, l: 37 * k).offset(x: d.hora.hasPrefix("1") ? -100 * k : 0).shadow(
                            color: Tono.acento.opacity(0.45), radius: 16 * k)
                        ElOso(t: 27 * k, duerme: d.ahora.arriba == "Descanso" || d.noche && d.ahora.avance == nil)
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 9 * k) {
                        Text("\(d.ahora.arriba.lowercased())").foregroundStyle(Tono.acento).font(.mono(27 * k)).fontWeight(.bold)
                        Text(d.ahora.titulo).font(.mono(60 * k)).fontWeight(.bold).lineLimit(1).minimumScaleFactor(0.5)
                        HStack(spacing: 24 * k) {
                            if let a = d.ahora.avance { Text("\(Text(Self.barra(a, 26)).foregroundStyle(Tono.acento)) \(Int(a * 100)) %") }
                            Text(d.ahora.detalle.lowercased()).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
                        }.font(.mono(27 * k))
                    }
                    Text(String(repeating: "─", count: 200)).font(.mono(20 * k)).foregroundStyle(.secondary).opacity(0.6).lineLimit(1)
                        .fixedSize().frame(minWidth: 0, maxWidth: .infinity, alignment: .leading).clipped().padding(.vertical, 22 * k)
                    VStack(alignment: .leading, spacing: 8 * k) {
                        ForEach(d.luego) { l in
                            HStack(spacing: 0) {
                                Text(l.manana ? "mañana  " : "luego   ").foregroundStyle(.secondary)
                                Text(l.hora.count < 5 ? "0" + l.hora : l.hora).foregroundStyle(Tono.acento).fontWeight(.bold)
                                Text("  " + l.titulo).lineLimit(1)
                            }
                        }
                        if d.luego.isEmpty { Text("no queda nada más").foregroundStyle(.secondary) }
                    }.font(.mono(28 * k)).frame(minHeight: 118 * k, alignment: .top)
                }
                .foregroundStyle(Tono.tinta).padding(.horizontal, 62 * k).padding(.vertical, 44 * k).frame(
                    width: g.size.width, height: g.size.height
                )
                .background { JuegoDeLaVida(hora: d.hora).opacity(0.55) }
            }.background { Tono.fondo }
        }
        static func barra(_ v: Double, _ n: Int) -> String {
            let k = Int((min(1, max(0, v)) * Double(n)).rounded());
            return "[" + String(repeating: "█", count: k) + String(repeating: "░", count: n - k) + "]"
        }
    }

    /// El oso de la ficha, que respira y parpadea. De noche, o en el descanso, duerme.
    private struct ElOso: View {
        let t: CGFloat, duerme: Bool
        var body: some View {
            EnMarcha(cuadros: 4) { ya in
                let q = ya.timeIntervalSinceReferenceDate, cierra = duerme || q.truncatingRemainder(dividingBy: 6) < 0.3, z = Int(q) % 4
                VStack(alignment: .trailing, spacing: 0) {
                    Text(duerme ? String("z Z z ".prefix(z + z / 2 + 1)) : " ").font(.mono(t)).foregroundStyle(.secondary).frame(
                        width: 90, alignment: .leading)
                    DeBloques(
                        dibujo: cierra
                            ? FichaDelDia.oso.replacingOccurrences(of: "███▀█████▀███", with: "█████████████").replacingOccurrences(
                                of: "███  ▄███▄  ███", with: "███▄▄▄███▄▄▄███") : FichaDelDia.oso, alto: t)
                }
            }.accessibilityHidden(true)
        }
    }

    /// Un dibujo hecho de bloques (█▀▄▌▐), pintado a rectángulos: escrito con letras, en grande se abren rayas entre las filas.
    private struct DeBloques: View {
        let dibujo: String, alto: CGFloat
        var body: some View {
            let l = dibujo.split(separator: "\n", omittingEmptySubsequences: false).map(Array.init), a = alto / 2,
                n = l.map(\.count).max() ?? 0
            Canvas { c, _ in
                var p = Path()
                for (j, fila) in l.enumerated() {
                    for (i, q) in fila.enumerated() {
                        let r = CGRect(x: Double(i) * a, y: Double(j) * alto, width: a, height: alto)
                        switch q {
                        case "█": p.addRect(r)
                        case "▀": p.addRect(r.divided(atDistance: alto / 2, from: .minYEdge).slice)
                        case "▄": p.addRect(r.divided(atDistance: alto / 2, from: .maxYEdge).slice)
                        case "▌": p.addRect(r.divided(atDistance: a / 2, from: .minXEdge).slice)
                        case "▐": p.addRect(r.divided(atDistance: a / 2, from: .maxXEdge).slice)
                        default: break
                        }
                    }
                }
                c.fill(p, with: .color(Tono.acento))
            }.frame(width: a * Double(n), height: alto * Double(l.count))
        }
    }

    /// El juego de la vida, muy apagado. El tablero es de quien lo mira: se guarda entre cuadro y cuadro.
    private struct JuegoDeLaVida: View {
        let hora: String
        @State private var tablero = Tablero()
        var body: some View {
            GeometryReader { g in
                EnMarcha(cuadros: 5) { ya in
                    Canvas { c, s in
                        tablero.avanza(s, ya, hora)
                        var viejas = Path(), nuevas = Path(); let l = Tablero.lado
                        for i in tablero.vivas.indices where tablero.vivas[i] > 0 {
                            let r = CGRect(x: Double(i % tablero.w) * l + 1, y: Double(i / tablero.w) * l + 1, width: l - 2, height: l - 2)
                            if tablero.vivas[i] < 3 { nuevas.addRect(r) } else { viejas.addRect(r) }
                        }
                        c.fill(viejas, with: .color(Tono.acento.opacity(0.085))); c.fill(nuevas, with: .color(Tono.acento.opacity(0.19)))
                    }
                }
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
        final class Tablero {
            static let lado = 15.0
            var w = 0, h = 0, vivas: [Int] = []  // cuántas vueltas lleva cada una
            private var ultima = Date.distantPast, sembrada = ""
            func avanza(_ s: CGSize, _ t: Date, _ hora: String) {
                let (a, b) = (max(8, Int(s.width / Self.lado) + 1), max(8, Int(s.height / Self.lado) + 1))
                if a != w || b != h { w = a; h = b; vivas = [Int](repeating: 0, count: w * h); sembrada = "" }
                if sembrada != hora {
                    sembrada = hora; siembra(hora)
                    if Paletas.paradas { for _ in 0..<34 { paso() } }  // en una foto, ya en marcha
                }
                guard t.timeIntervalSince(ultima) > 0.18 else { return }
                ultima = t; paso()
            }
            /// Las cifras de la hora, repartidas por el tablero.
            private func siembra(_ hora: String) {
                var z = Dado(UInt64(abs(hora.unicodeScalars.reduce(7) { $0 &* 31 &+ Int($1.value) })))
                for _ in 0..<5 {
                    var x = Int(z.entre(0, Double(w) * 0.8)); let y = Int(z.entre(0, Double(h) * 0.85))
                    for q in hora {
                        let f = HoraEnBloques.cifras[q] ?? []
                        for (j, fila) in f.enumerated() {
                            for (i, p) in fila.enumerated() where p == "█" { vivas[((y + j) % h) * w + (x + i) % w] = 1 }
                        }
                        x += (f.first?.count ?? 0) + 1
                    }
                }
            }
            private func paso() {
                var n = [Int](repeating: 0, count: vivas.count)
                for y in 0..<h {
                    for x in 0..<w {
                        var v = 0
                        for dy in [h - 1, 0, 1] {
                            for dx in [w - 1, 0, 1] where dx + dy != 0 { if vivas[((y + dy) % h) * w + (x + dx) % w] > 0 { v += 1 } }
                        }
                        let i = y * w + x; n[i] = v == 3 || (v == 2 && vivas[i] > 0) ? vivas[i] + 1 : 0
                    }
                }
                vivas = n
            }
        }
    }
#endif

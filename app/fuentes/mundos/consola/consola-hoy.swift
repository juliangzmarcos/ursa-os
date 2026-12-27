// consola-hoy.swift — la portada de Consola: arriba la ficha del día (como neofetch), con su oso; el día en una línea del tiempo de
// bloques, y debajo los paneles.
import SwiftUI

struct HoyEnConsola: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("hoySin") private var sin = ""
    @State private var ancho: CGFloat = 900
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FichaDelDia(ancho: ancho)
                AvisosDeHoy()
                Barra(pista: "ursa …")
                if !ParteDeHoy.quitadas(sin).contains(.dia),
                    !m.dia.conHora(m.ahora).isEmpty || !m.dia.conHora(m.ahora.addingTimeInterval(86400)).isEmpty
                {
                    Linea(ancho: ancho)
                }
                if ancho >= 1080 {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 16) { PartesDeHoy([.orden, .noticias, .colocar], estrecha: false) }.frame(maxWidth: .infinity)
                        VStack(spacing: 16) { PartesDeHoy([.espera, .atras, .estudio, .promesa], estrecha: true) }.frame(
                            width: ancho * 0.30)
                        VStack(spacing: 16) { PartesDeHoy([.cuenta, .claude, .atajos, .entrada], estrecha: true) }.frame(
                            width: ancho * 0.29)
                    }
                } else if ancho >= 720 {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 16) { PartesDeHoy([.orden, .cuenta, .noticias, .colocar], estrecha: true) }.frame(
                            maxWidth: .infinity)
                        VStack(spacing: 16) {
                            PartesDeHoy([.espera, .atras, .estudio, .promesa, .claude, .atajos, .entrada], estrecha: true)
                        }.frame(maxWidth: .infinity)
                    }
                } else {
                    PartesDeHoy(
                        [.espera, .atras, .estudio, .promesa, .orden, .cuenta, .claude, .noticias, .atajos, .entrada, .colocar],
                        estrecha: true)
                }
            }.padding(.horizontal, movil ? 14 : 22).padding(.top, movil ? 8 : 18).padding(.bottom, 26)
        }
        .mide($ancho)
    }
}

/// El oso, y al lado lo que hay que saber.
struct FichaDelDia: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let ancho: CGFloat
    static let oso = """
          ▄▄▄▄         ▄▄▄▄
         ████████▄▄▄████████
         ▀███████████████████
          ▐████▀█████▀████▌
          ▐███  ▄███▄  ███▌
          ▐█████▀ ▄ ▀█████▌
           ▀█████▄▄▄█████▀
             ▀▀███████▀▀
        """
    var body: some View {
        let a = LoDeArriba(m), n = Persona.yo.nombre.isEmpty ? "you" : Texto.sinTildes(Persona.yo.nombre.lowercased()),
            meta = m.dia.estudio(m.ahora).reduce(0) { $0 + $1.minutos },
            donde =
                Persona.yo.ciudad.isEmpty
                ? "mac" : Texto.sinTildes(Persona.yo.ciudad.lowercased().replacingOccurrences(of: " ", with: "-"))
        let x = m.dia.plazos.first { $0.tipo == "examen" }
        HStack(alignment: .top, spacing: 30) {
            if ancho >= 720 {
                Text(verbatim: Self.oso).font(.system(size: 12, design: .monospaced)).lineSpacing(-2.6).foregroundStyle(Tono.acento)
                    .fixedSize().accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("\(Text(verbatim: n).foregroundStyle(Tono.acento))@\(Text(verbatim: donde).foregroundStyle(Tono.acento))").fontWeight(
                    .bold)
                Text(String(repeating: "─", count: 34)).foregroundStyle(.secondary).lineLimit(1)
                dato(
                    "now",
                    (a.grande.hasPrefix("Now: ") ? String(a.grande.dropFirst(7)) : a.grande)
                        + (a.detalle.isEmpty ? "" : "  (" + a.detalle.prefix(1).lowercased() + a.detalle.dropFirst() + ")"), fuerte: true)
                dato("day", a.fecha.lowercased() + ", " + Fechas.hora(m.ahora) + (a.grados.isEmpty ? "" : ", " + a.grados))
                if meta > 0 {
                    HStack(spacing: 0) {
                        clave("study");
                        Text("\(m.estudiadoHoy > 0 ? Fechas.duracion(m.estudiadoHoy) : "0 min") of \(Fechas.duracion(meta))  ").lineLimit(1)
                            .fixedSize();
                        Bloques(v: Double(m.estudiadoHoy) / Double(meta), color: Tono.estudio).frame(maxWidth: 210)
                    }
                }
                if let x { dato("examen", "\(x.titulo.lowercased()), \(x.falta(m.ahora).lowercased())") }
                Button {
                    m.hacer(a.accion)
                } label: {
                    Text(a.accion.texto)
                }.buttonStyle(BotonPanel(fuerte: true)).fixedSize().padding(.top, 6)
            }.font(.mono(13.5)).frame(maxWidth: .infinity, alignment: .leading)
            if ancho >= 980 { HoraEnBloques(texto: Fechas.hora(m.ahora)).padding(.top, 4) }
        }.padding(.vertical, 4)
    }
    private func clave(_ k: String) -> some View {
        Text(k.padding(toLength: 9, withPad: " ", startingAt: 0)).foregroundStyle(Tono.acento).fontWeight(.bold)
    }
    private func dato(_ k: String, _ v: String, fuerte: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            clave(k); Text(v).fontWeight(fuerte ? .bold : .regular).fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .combine)
    }
}

/// La hora, con cifras de bloques.
struct HoraEnBloques: View {
    let texto: String
    /// Lo que mide cada bloque: en el modo mesa, mucho más.
    var l = 9.0
    static let cifras: [Character: [String]] = [
        "0": ["███", "█ █", "█ █", "█ █", "███"], "1": ["  █", "  █", "  █", "  █", "  █"], "2": ["███", "  █", "███", "█  ", "███"],
        "3": ["███", "  █", "███", "  █", "███"],
        "4": ["█ █", "█ █", "███", "  █", "  █"], "5": ["███", "█  ", "███", "  █", "███"], "6": ["███", "█  ", "███", "█ █", "███"],
        "7": ["███", "  █", "  █", "  █", "  █"],
        "8": ["███", "█ █", "███", "█ █", "███"], "9": ["███", "█ █", "███", "  █", "███"], ":": [" ", "█", " ", "█", " "],
    ]
    var body: some View {
        Canvas { c, s in
            let h = l * 13 / 9, junta = max(1.5, l / 9); var x = 0.0
            for q in texto {
                let f = Self.cifras[q] ?? []
                for (j, fila) in f.enumerated() {
                    for (i, p) in fila.enumerated() where p == "█" {
                        c.fill(
                            Path(CGRect(x: x + Double(i) * l * 1.35, y: Double(j) * h, width: l * 1.35 - junta, height: h - junta)),
                            with: .color(Tono.acento))
                    }
                }
                x += Double(f.first?.count ?? 0) * l * 1.35 + l * 8 / 9
            }
        }.frame(width: 188 * l / 9, height: 66 * l / 9).accessibilityLabel(texto)
    }
}

/// El día en una rejilla: cada columna, un cuarto de hora.
private struct Linea: View {
    @Environment(Modelo.self) var m
    let ancho: CGFloat
    var body: some View {
        let hoy = m.dia.conHora(m.ahora), l = hoy.isEmpty ? m.dia.conHora(m.ahora.addingTimeInterval(86400)) : hoy
        let q = { (d: Date) -> Double in
            let c = Fechas.cal.dateComponents([.hour, .minute], from: d); return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
        }
        let a = floor(min(8, l.map { q($0.inicio) }.min() ?? 8)),
            b = ceil(max(22, l.map { max(q($0.inicio) + 0.25, q($0.fin)) }.max() ?? 22))
        Tarjeta(titulo: hoy.isEmpty ? "Tomorrow" : "Your day", nota: hoy.isEmpty ? "" : "\(l.count) with a time") {
            GeometryReader { g in
                let k = g.size.width / (b - a)
                ForEach(Array(stride(from: a, through: b - 1, by: 1)), id: \.self) { h in
                    Text(Int(h) < 10 ? "0\(Int(h))" : "\(Int(h))").font(.mono(11)).foregroundStyle(.secondary).offset(x: (h - a) * k);
                    Rectangle().fill(Tono.tinta.opacity(0.12)).frame(width: 1, height: 50).offset(x: (h - a) * k, y: 18)
                }
                ForEach(l) { e in
                    let x = (q(e.inicio) - a) * k, w = max(12, Double(e.minutos) / 60 * k), ya = !hoy.isEmpty && e.fin <= m.ahora,
                        ahora = !hoy.isEmpty && e.inicio <= m.ahora && m.ahora < e.fin, c = Tono.de(e.tipo)
                    ConFicha(SinEstilo()) {
                        e.ficha
                    } etiqueta: {
                        VStack(alignment: .leading, spacing: 3) {
                            BarraDeTrama(llena: ahora, ya: ya).foregroundStyle(c).frame(width: w - 2, height: 20)
                            Text(e.titulo).font(.mono(11.5)).fontWeight(ahora ? .bold : .regular).foregroundStyle(
                                ya ? AnyShapeStyle(.secondary) : AnyShapeStyle(c)
                            ).lineLimit(1).truncationMode(.tail).frame(width: max(w - 4, 30), alignment: .leading)
                        }
                    }.offset(x: x, y: 20)
                }
                if !hoy.isEmpty, q(m.ahora) >= a, q(m.ahora) <= b {
                    VStack(spacing: 0) {
                        Text("▼").font(.system(size: 9)); Rectangle().frame(width: 1.5, height: 44)
                    }.foregroundStyle(Tono.examen).offset(x: (q(m.ahora) - a) * k - 4.5, y: 9)
                }
            }.frame(height: 70)
        }
    }
}
/// Lo pasado, con puntos; lo que viene, rayado; lo de ahora, lleno.
private struct BarraDeTrama: View {
    let llena: Bool, ya: Bool
    var body: some View {
        Canvas { c, s in
            let n = max(1, Int(s.width / 7.4)),
                t = c.resolve(
                    Text(String(repeating: llena ? "█" : ya ? "░" : "▓", count: n)).font(.system(size: 12.3, design: .monospaced)))
            for y in [s.height * 0.27, s.height * 0.75] { c.draw(t, at: CGPoint(x: 0, y: y), anchor: .leading) }
        }
    }
}

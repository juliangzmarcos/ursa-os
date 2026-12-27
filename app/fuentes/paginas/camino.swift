// camino.swift — el camino hasta los finales (24 dic 2026): un cuadro por rato de estudio, el día que toca. Se va llenando según los hace.
// Sale de los planes de los exámenes (panel/camino.py). Verlo todo junto le agobia: de entrada, solo estas dos semanas, y nunca cuánto falta.
import SwiftUI

struct ElCamino: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("caminoEntero") private var entero = false
    @State private var encima: String?
    private static let alto: CGFloat = 132
    var body: some View {
        let c = m.dia.camino
        if !c.bloques.isEmpty {
            let dias = c.dias(m.ahora, entero: entero), por = Dictionary(grouping: c.bloques) { Fechas.iso($0.fecha) },
                tope = CGFloat(max(180, por.values.map { $0.reduce(0) { $0 + $1.minutos } }.max() ?? 0))
            Tarjeta(titulo: "El camino hasta los finales", nota: "") {
                resumen(c)
                if movil {
                    ScrollViewReader { r in
                        ScrollView(.horizontal) { fila(c, dias, por, tope).frame(width: CGFloat(dias.count) * 34) }.scrollIndicators(
                            .hidden
                        )
                        .onAppear { r.scrollTo(Fechas.cal.startOfDay(for: m.ahora), anchor: .leading) }
                    }
                } else {
                    ViewThatFits(in: .horizontal) {  // el camino entero, en una ventana pequeña, se desliza en vez de cortarse
                        fila(c, dias, por, tope)
                        ScrollView(.horizontal) { fila(c, dias, por, tope).frame(width: CGFloat(dias.count) * 26) }.scrollIndicators(
                            .hidden)
                    }
                }
                pie(c)
                Raya()
                HStack(alignment: .top, spacing: movil ? 12 : 24) { ForEach(c.asignaturas) { a in asignatura(a, c) } }
                SeQuedoAtras(enCamino: true)
            }
        }
    }

    private func color(_ asig: String) -> Color { Camino.color(asig, m.dia.asignaturas) }

    @ViewBuilder private func resumen(_ c: Camino) -> some View {
        let h = c.hechos, min = h.reduce(0) { $0 + $1.minutos }
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(h.isEmpty ? "Todo listo para empezar" : h.count == 1 ? "¡Primer bloque hecho!" : "\(h.count) bloques hechos").font(
                .system(size: 26, weight: .bold)
            ).contentTransition(.numericText())
            if !h.isEmpty { Text(Fechas.duracion(min) + (movil ? "" : " que ya tienes")).font(.callout).foregroundStyle(.secondary) }
            Spacer(minLength: 0)
            Button(entero ? "Solo estas dos semanas" : movil ? "Entero ›" : "Verlo entero ›") { withAnimation(.snappy) { entero.toggle() } }
                .buttonStyle(BotonMini())
        }
    }

    private func fila(_ c: Camino, _ dias: [Date], _ por: [String: [Rato]], _ tope: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(dias, id: \.self) { d in
                columna(d, por[Fechas.iso(d)] ?? [], c, tope, primero: d == dias.first || Fechas.cal.component(.day, from: d) == 1).id(d)
            }
        }
    }

    private func columna(_ d: Date, _ bs: [Rato], _ c: Camino, _ tope: CGFloat, primero: Bool) -> some View {
        let hoy = Fechas.cal.isDate(d, inSameDayAs: m.ahora), finde = Fechas.cal.isDateInWeekend(d),
            examen = c.asignaturas.first { Fechas.cal.isDate($0.examen, inSameDayAs: d) }, pasado = Fechas.dias(de: m.ahora, a: d) < 0
        return VStack(spacing: 6) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: Estilo.radio(7)).fill(hoy ? Tono.acento.opacity(0.1) : finde ? Tono.suave : .clear)
                if let e = examen {
                    VStack(spacing: 5) {
                        Image(systemName: "flag.fill").font(.system(size: 15))
                        Text(e.nombre).font(.system(size: 11, weight: .semibold)).lineLimit(1).fixedSize().rotationEffect(.degrees(-90))
                            .frame(width: 14, height: 96)
                    }
                    .foregroundStyle(Tono.sobre).frame(maxWidth: 44, maxHeight: .infinity).background(
                        color(e.id), in: .rect(cornerRadius: Estilo.radio(7))
                    ).help("Examen de \(e.nombre)")
                } else if bs.isEmpty && c.libres.contains(Fechas.iso(d)) {
                    Image(systemName: Fechas.navidad(d) ? "snowflake" : "moon.zzz").font(.system(size: 13)).foregroundStyle(.secondary)
                        .padding(.bottom, 5).help("Sin estudiar: descansa")
                }
                VStack(spacing: 2) { ForEach(bs.filter { !pasado || $0.hecho }.reversed()) { b in cuadro(b, tope) } }.padding(2).frame(
                    maxWidth: 56)
            }
            .frame(height: Self.alto + 4)
            VStack(spacing: 1) {
                Text(String(Fechas.diaSemana(d).prefix(1)).uppercased()).font(.system(size: 9)).foregroundStyle(.secondary)
                Text("\(Fechas.cal.component(.day, from: d))").font(.system(size: 11, weight: hoy ? .bold : .regular).monospacedDigit())
                    .foregroundStyle(hoy ? Tono.sobre : .primary).frame(minWidth: 20, minHeight: 18)
                    .background(hoy ? Tono.acento : .clear, in: .capsule)
                Text(primero ? Fechas.mes(d).prefix(3).lowercased() : " ").font(.system(size: 9)).foregroundStyle(.secondary).fixedSize()
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func cuadro(_ b: Rato, _ tope: CGFloat) -> some View {
        let k = color(b.asig), h = max(15, (Self.alto - 6) * CGFloat(b.minutos) / tope), va = encima == b.id
        return ConRato(b: b, color: k) {
            RoundedRectangle(cornerRadius: Estilo.radio(5)).fill(k.opacity(b.hecho ? 1 : va ? 0.45 : 0.22))
                .overlay { RoundedRectangle(cornerRadius: Estilo.radio(5)).strokeBorder(k.opacity(b.hecho ? 0 : 0.65), lineWidth: 1) }
                .overlay {
                    if b.hecho { Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(Tono.sobre) }
                }
                .frame(height: h).contentShape(.rect)
        }
        .onHover { encima = $0 ? b.id : encima == b.id ? nil : encima }.animation(.easeOut(duration: 0.12), value: va).animation(
            .snappy, value: b.hecho
        )
        .accessibilityLabel("\(b.que), \(Fechas.larga(b.fecha)), \(Fechas.duracion(b.minutos))\(b.hecho ? ", hecho" : "")")
    }

    /// Qué es el cuadro por el que pasa el ratón; si no, el siguiente. Siempre ocupa lo mismo, para que nada salte.
    @ViewBuilder private func pie(_ c: Camino) -> some View {
        let sobre = c.bloques.first { $0.id == encima }
        if let b = sobre ?? c.siguiente(m.ahora) {
            let caja = movil ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 8))
            caja {
                HStack(spacing: 8) {
                    Circle().fill(color(b.asig)).frame(width: 9, height: 9)
                    let antes = Text(verbatim: sobre == nil ? "Lo siguiente: " : "").foregroundStyle(.secondary),
                        cual = Text(verbatim: c.asignaturas.first { $0.id == b.asig }?.nombre ?? "").fontWeight(.semibold)
                    Text("\(antes)\(cual) · \(Text(verbatim: b.que))").lineLimit(movil ? 2 : 1)
                }
                if !movil { Spacer(minLength: 8) }
                Text(Self.cuando(b, m.ahora)).foregroundStyle(.secondary).fixedSize().padding(.leading, movil ? 17 : 0)
            }
            .font(.callout).frame(minHeight: movil ? 36 : 20)
        }
    }
    static func cuando(_ b: Rato, _ t: Date) -> String {
        let n = Fechas.dias(de: t, a: b.fecha), dia = n == 0 ? "hoy" : n == 1 ? "mañana" : Fechas.corta(b.fecha)
        return [dia, b.hora, Fechas.duracion(b.minutos)].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func asignatura(_ a: Camino.Asig, _ c: Camino) -> some View {
        let suyos = c.bloques.filter { $0.asig == a.id }, h = suyos.filter(\.hecho), total = suyos.reduce(0) { $0 + $1.minutos },
            van = h.reduce(0) { $0 + $1.minutos }, dias = Fechas.dias(de: m.ahora, a: a.examen)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                RoundedRectangle(cornerRadius: Estilo.radio(3)).fill(color(a.id)).frame(width: 11, height: 11);
                Text(movil ? a.nombre.replacingOccurrences(of: " e IA", with: "") : a.nombre).font(.callout.weight(.semibold)).lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Barrita(trozos: [(total > 0 ? Double(van) / Double(total) : 0, color(a.id))])
            Text(
                (h.isEmpty ? "" : h.count == 1 ? "1 hecho · " : "\(h.count) hechos · ")
                    + (dias == 0 ? "¡es hoy!" : dias == 1 ? "es mañana" : "quedan \(dias) días")
            ).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}

/// El cuadro, y al pulsarlo: qué es, empezarlo o darlo por hecho.
private struct ConRato<L: View>: View {
    @Environment(Modelo.self) var m
    let b: Rato, color: Color
    @ViewBuilder let etiqueta: L
    @State private var abierta = false
    var body: some View {
        Button {
            abierta = true
        } label: {
            etiqueta
        }.buttonStyle(.plain).popover(isPresented: $abierta, arrowEdge: .bottom) {
            FichaRato(b: b, color: color) { abierta = false }.presentationCompactAdaptation(.popover)
        }
    }
}

struct FichaRato: View {
    @Environment(Modelo.self) var m
    let b: Rato, color: Color, cierra: () -> Void
    var body: some View {
        let nombre = m.dia.camino.asignaturas.first { $0.id == b.asig }?.nombre ?? ""
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Circle().fill(color).frame(width: 9, height: 9);
                Text(nombre + (b.n > 0 ? " · \(b.n)" : "")).font(.callout.weight(.semibold)).foregroundStyle(.secondary)
            }
            Text(b.que).font(.system(size: 16, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
            Text(Texto.mayuscula(ElCamino.cuando(b, m.ahora))).font(.callout).foregroundStyle(.secondary)
            #if os(macOS)
                if let s = m.dia.camino.simulacros.first(where: { $0.bloque == b.id && !b.hecho }) {
                    Button(con: "📝  Entrar en la sala de examen") {
                        cierra(); m.abrirSala(s)
                    }.buttonStyle(BotonPanel(fuerte: true))
                } else {
                    if !b.hecho {
                        Button("Estudiarlo con Claude ›") {
                            cierra();
                            Claude.abrir(Persona.yo.estudios, "Vamos a estudiar \(nombre)" + (b.n > 0 ? ", \(b.n): " : ": ") + b.que)
                        }.buttonStyle(BotonPanel(fuerte: true))
                    }
                    if !b.hecho {
                        Button(con: "🕯️  En papel, en el rincón") {
                            cierra(); m.abrirRincon(b)
                        }.buttonStyle(BotonPanel())
                    }
                }
            #endif
            Button(b.hecho ? "Quitar el ✓" : "✓  Ya lo he hecho") {
                cierra(); Task { await m.marcar(b, !b.hecho) }
            }.buttonStyle(BotonPanel())
        }
        .padding(18).frame(width: 290, alignment: .leading)
    }
}

/// Un puñado de confeti al terminar un bloque. Dura dos segundos y no tapa los clics.
struct Confeti: View {
    @Environment(\.accessibilityReduceMotion) var quieto
    let desde: Date?
    var body: some View {
        if let desde, !quieto {
            EnMarcha(cuadros: 60) { ya in
                Canvas { c, s in Self.pinta(&c, s, ya.timeIntervalSince(desde)) }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    static func pinta(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        guard t > 0, t < 2.4 else { return }
        let colores = [Tono.acento, Tono.personal, Tono.plazo, Tono.idea, Tono.familia]
        for i in 0..<110 {
            let r = { (k: Double) in
                let v = sin(Double(i) * k) * 43758.5453; return v - v.rounded(.down)
            }  // al azar, pero siempre igual
            let ang = -Double.pi / 2 + (r(12.9) - 0.5) * 2.1, v = 420 + r(78.2) * 620, x = s.width / 2 + cos(ang) * v * t,
                y = s.height * 0.72 + sin(ang) * v * t + 720 * t * t
            var d = c; d.translateBy(x: x, y: y); d.rotate(by: .radians(t * (4 + r(3.7) * 9))); d.opacity = min(1, (2.4 - t) * 1.6)
            d.fill(
                Path(roundedRect: CGRect(x: -4, y: -2.5, width: 8, height: 3 + r(9.1) * 4), cornerRadius: 1), with: .color(colores[i % 5]))
        }
    }
}

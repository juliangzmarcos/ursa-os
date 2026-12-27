// plazos.swift — todo lo que tiene fecha, de la uni y de fuera, en una sola lista (23 dic).
import SwiftUI

struct VistaPlazos: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @State private var sinFecha = false
    @AppStorage("quePlazos") private var que = "Todo"
    static let filtros = ["Todo", "Uni", "Lo demás"]
    static func pasa(_ p: Plazo, _ que: String) -> Bool { que == "Todo" || (p.fichero != "tareas") == (que == "Uni") }
    /// Quien no estudia no tiene nada que separar.
    private var conUni: Bool { Modelo.Seccion.suyas.contains(.uni) }
    private var cual: String { conUni ? que : "Todo" }
    var body: some View {
        let grupos = m.dia.grupos(m.ahora).map { ($0.nombre, $0.plazos.filter { !m.oculta($0.id) && Self.pasa($0, cual) }) }.filter {
            !$0.1.isEmpty
        }
        let cerca = grupos.filter { $0.0 != Dia.lejos }, lejos = grupos.first { $0.0 == Dia.lejos }?.1 ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if movil {
                    SemanaOPlazos()
                } else {
                    HStack {
                        Titulo("Plazos"); Spacer();
                        if conUni {
                            UnaDeVarias("Qué plazos", Self.filtros, $que.animation(.snappy)) { $0 }
                        }
                    }
                }
                LoQueViene(plazos: m.dia.grupos(m.ahora).flatMap(\.plazos).filter { !m.oculta($0.id) && Self.pasa($0, cual) })
                if cerca.isEmpty {
                    Label("Nada con fecha hasta dentro de dos semanas", systemImage: "checkmark.seal").foregroundStyle(.secondary)
                }
                ForEach(cerca, id: \.0) { nombre, lista in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(nombre).font(.system(size: 14, weight: .semibold)).foregroundStyle(.secondary)
                        Tarjeta {
                            ForEach(lista) { p in
                                FilaPlazo(p: p); if p.id != lista.last?.id { Raya() }
                            }
                        }
                    }
                }
                if !lejos.isEmpty {
                    Button {
                        withAnimation(.snappy) { m.verLejos.toggle() }
                    } label: {
                        Label(Dia.lejos, systemImage: m.verLejos ? "chevron.down" : "chevron.right").font(
                            .system(size: 14, weight: .semibold)
                        ).contentShape(.rect)
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    if m.verLejos {
                        Tarjeta {
                            ForEach(lejos) { p in
                                FilaPlazo(p: p); if p.id != lejos.last?.id { Raya() }
                            }
                        }
                    }
                }
                if m.dia.sinHacer > 0 {
                    HStack {
                        Label(
                            m.dia.sinHacer == 1 ? "Hay una cosa con la fecha pasada" : "Hay \(m.dia.sinHacer) cosas con la fecha pasada",
                            systemImage: "arrow.uturn.forward")
                        Spacer()
                        Button("Buscarles otro día") { m.hacer(Accion(icono: "", texto: "", nombre: "colocar")) }.buttonStyle(BotonMini())
                    }
                    .font(.callout).foregroundStyle(.secondary)
                }
                let sueltas = m.dia.sueltas.filter { !m.oculta($0.id) }
                if !sueltas.isEmpty {
                    Button {
                        withAnimation(.snappy) { sinFecha.toggle() }
                    } label: {
                        Label("Sin fecha", systemImage: sinFecha ? "chevron.down" : "chevron.right").font(
                            .system(size: 14, weight: .semibold)
                        ).contentShape(.rect)
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    if sinFecha {
                        Tarjeta {
                            ForEach(sueltas) { x in
                                HStack(spacing: 10) {
                                    Text(x.emoji.isEmpty ? "•" : x.emoji); Text(Texto.sinGritar(x.titulo)).lineLimit(2);
                                    Spacer(minLength: 8); Text(x.area).font(.callout).foregroundStyle(.secondary);
                                    Casilla(titulo: x.titulo, fichero: "tareas", id: x.id, color: Tono.personal)
                                }
                                if x.id != sueltas.last?.id { Raya() }
                            }
                        }
                    }
                }
                Barra(compacta: true, pista: "¿Falta alguno? Escríbelo con su fecha y Claude lo coloca")
            }
            .padding(movil ? 16 : 24).frame(maxWidth: 900).frame(maxWidth: .infinity)
        }
    }
}

/// Las cinco semanas que vienen, de un vistazo: un punto por cosa y los exámenes, llenos.
struct LoQueViene: View {
    @Environment(Modelo.self) var m
    let plazos: [Plazo]
    @State private var encima: Date?
    var body: some View {
        let ex = plazos.filter { $0.tipo == "examen" }.min { $0.fecha < $1.fecha },
            por = Dictionary(grouping: plazos) { Fechas.iso($0.fecha) }
        Tarjeta {
            ViewThatFits(in: .horizontal) { ForEach([35, 28, 21, 14], id: \.self) { n in tira(n, por) } }  // los días que quepan
            let suyos = encima.flatMap { por[Fechas.iso($0)] } ?? []
            Text(
                con: !suyos.isEmpty
                    ? "\(Texto.mayuscula(Fechas.corta(encima!))): \(suyos.map(\.titulo).joined(separator: " · "))"
                    : ex.map { "🎓 \($0.titulo), \($0.falta(m.ahora).lowercased())" } ?? "Pasa el ratón por un día para ver qué hay"
            )
            .font(.callout).foregroundStyle(.secondary).lineLimit(1)
        }
    }
    private func tira(_ n: Int, _ por: [String: [Plazo]]) -> some View {
        let hoy = Fechas.cal.startOfDay(for: m.ahora), dias = (0..<n).map { Fechas.cal.date(byAdding: .day, value: $0, to: hoy)! }
        return HStack(alignment: .bottom, spacing: 2) {
            ForEach(dias, id: \.self) { d in
                let suyos = por[Fechas.iso(d)] ?? [], examen = suyos.contains { $0.tipo == "examen" },
                    primero = d == hoy || Fechas.cal.component(.day, from: d) == 1
                VStack(spacing: 4) {
                    VStack(spacing: 3) {
                        ForEach(suyos.filter { $0.tipo != "examen" }.prefix(3)) { p in
                            Circle().fill(p.tipo == "uni" ? Tono.plazo : Tono.de(p.tipo)).frame(width: 6, height: 6)
                        }
                    }.frame(height: 26, alignment: .bottom)
                    Text("\(Fechas.cal.component(.day, from: d))").font(
                        .system(size: 11, weight: examen || d == hoy ? .bold : .regular).monospacedDigit()
                    ).foregroundStyle(
                        examen
                            ? AnyShapeStyle(Tono.sobre)
                            : d == hoy
                                ? AnyShapeStyle(Tono.acento)
                                : Fechas.cal.isDateInWeekend(d) ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary)
                    )
                    .frame(width: 21, height: 21).background { if examen { Circle().fill(Tono.examen) } }
                    Text(primero ? String(Fechas.mes(d).prefix(3)).lowercased() : " ").font(.system(size: 9)).foregroundStyle(.secondary)
                        .fixedSize()
                }
                .frame(maxWidth: .infinity).contentShape(.rect).background {
                    if encima == d && !suyos.isEmpty { RoundedRectangle(cornerRadius: Estilo.radio(6)).fill(Tono.suave) }
                }
                .onHover { encima = $0 ? d : encima == d ? nil : encima }.accessibilityHidden(suyos.isEmpty).accessibilityLabel(
                    "\(Fechas.larga(d)): \(suyos.map(\.titulo).joined(separator: ", "))")
            }
        }
    }
}

struct FilaPlazo: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let p: Plazo
    var body: some View {
        let d = p.dias(m.ahora), color = p.tipo == "uni" ? Tono.plazo : Tono.de(p.tipo)
        HStack(spacing: 14) {
            ConFicha {
                p.ficha(m.ahora)
            } etiqueta: {
                HStack(spacing: 14) {
                    VStack(spacing: 0) {
                        Text(Fechas.diaSemana(p.fecha).prefix(3).uppercased()).font(.system(size: 10, weight: .semibold))
                        Text("\(Fechas.cal.component(.day, from: p.fecha))").font(.title3.weight(.bold).monospacedDigit())
                        if d > 13 { Text(Fechas.mes(p.fecha)).font(.system(size: 10)) }
                    }
                    .foregroundStyle(color).frame(width: 46).padding(.vertical, 6).background(
                        color.opacity(0.13), in: .rect(cornerRadius: Estilo.radio(10)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.titulo).fontWeight(.medium).multilineTextAlignment(.leading)
                        let linea = [p.hora.isEmpty && p.tipo == "examen" ? "Hora por saber" : p.hora, Texto.mayuscula(p.detalle), p.donde]
                            .filter { !$0.isEmpty }.joined(separator: " · ")
                        if movil && p.tipo == "examen" { falta(d) }
                        if !linea.isEmpty {
                            Text(linea).font(.callout).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: 8)
                    if !movil { falta(d) }  // en el iPhone aplastaba el nombre, y el día ya se ve a la izquierda
                }
                .padding(.vertical, 2)
            }
            #if os(macOS)
                if !movil, let c = p.carpeta, d <= 7 {
                    Button("Hacerlo ›") { Claude.abrir(c, p.titulo + (p.detalle.isEmpty ? "" : ": " + p.detalle)) }.buttonStyle(BotonMini())
                        .help("Abre Claude en \(c)")
                }
            #endif
            Casilla(titulo: p.titulo, fichero: p.fichero, id: p.id, color: color)
        }
    }
    private func falta(_ d: Int) -> some View {
        Text(p.falta(m.ahora)).font(.callout.monospacedDigit()).foregroundStyle(
            p.tipo == "examen" && d <= 7 ? AnyShapeStyle(Tono.examen) : AnyShapeStyle(.secondary)
        ).fixedSize()
    }
}

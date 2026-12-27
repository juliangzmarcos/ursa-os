// tarjetas.swift — el resto de tarjetas de «Hoy»: tu día, la cuenta atrás, abrir Claude, los atajos y la carpetita de entrada.
import SwiftUI
import UniformTypeIdentifiers

struct TuDia: View {
    @Environment(Modelo.self) var m
    var body: some View {
        let evs = m.dia.conHora(m.ahora), man = Fechas.cal.date(byAdding: .day, value: 1, to: m.ahora)!, manana = m.dia.conHora(man)
        let conManana = !manana.isEmpty && (evs.isEmpty || Fechas.cal.component(.hour, from: m.ahora) >= 18)
        let quedan = Dictionary(m.dia.pendientes(m.ahora, papel: m.papelHoy).map { ($0.evento.id, $0.minutos) }) { a, _ in a }
        if !evs.isEmpty || conManana {
            Tarjeta(titulo: evs.isEmpty ? "Tomorrow" : "Your day") {
                BarraDelDia(eventos: evs.isEmpty ? manana : evs, ahora: m.ahora, conAhora: !evs.isEmpty, quedan: Set(quedan.keys))
                ForEach(evs) { e in
                    ConFicha {
                        e.ficha
                    } etiqueta: {
                        FilaEvento(e: e, ahora: m.ahora, queda: quedan[e.id])
                    }
                }
                if conManana {
                    if !evs.isEmpty { Raya(); Text("Tomorrow").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary) }
                    ForEach(manana) { e in
                        ConFicha {
                            e.ficha
                        } etiqueta: {
                            FilaEvento(e: e, ahora: m.ahora)
                        }
                    }
                }
            }
        }
    }
}

struct CuentaAtras: View {
    @Environment(Modelo.self) var m
    /// Los exámenes, también los de fuera de la uni.
    static func cuales(_ m: Modelo) -> [Plazo] { Array(m.dia.plazos.filter { $0.tipo == "examen" || $0.entrega }.prefix(4)) }
    var body: some View {
        let ex = Self.cuales(m)
        if !ex.isEmpty {
            Tarjeta(titulo: "Countdown") {
                VStack(spacing: 8) {
                    ForEach(ex) { p in
                        let d = p.dias(m.ahora)
                        ConFicha(SinEstilo()) {
                            p.ficha(m.ahora)
                        } etiqueta: {
                            Mundos.yo.cuenta(
                                DiasPara(
                                    dias: d, titulo: p.titulo,
                                    cuando: [Fechas.corta(p.fecha), p.hora].filter { !$0.isEmpty }.joined(separator: " · "),
                                    color: d <= 14 ? Tono.examen : Tono.plazo, primera: p.id == ex.first?.id)
                            ).contentShape(.rect)
                        }
                    }
                }
            }
        }
    }
}

private let dosColumnas = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

struct AbrirClaude: View {
    @Environment(Modelo.self) var m
    var body: some View {
        Tarjeta(titulo: "Open Claude in…") {
            VStack(spacing: 8) {
                Button {
                    m.hacer(.organizador)
                } label: {
                    Text(con: "🧭 Organizer")
                }.buttonStyle(BotonPanel(fuerte: true)).help("Your usual chat")
                LazyVGrid(columns: dosColumnas, spacing: 8) { ForEach(Accion.claude) { BotonAccion(a: $0).buttonStyle(BotonPanel()) } }
            }
        }
    }
}

struct Atajos: View {
    @Environment(Modelo.self) var m
    @AppStorage("masAtajos") private var mas = false
    var body: some View {
        Tarjeta(titulo: "Shortcuts") {
            VStack(alignment: .leading, spacing: 8) {
                // Si ya está en la cabecera, aquí no se repite
                if m.dia.accionDeAhora(m.ahora) != .queHago { BotonAccion(a: .queHago).buttonStyle(BotonPanel()) }
                LazyVGrid(columns: dosColumnas, spacing: 8) {
                    ForEach(Accion.atajos + (mas ? Accion.masAtajos : [])) { BotonAccion(a: $0).buttonStyle(BotonPanel()) }
                }
                Button {
                    withAnimation(.snappy) { mas.toggle() }
                } label: {
                    Label(mas ? "Fewer shortcuts" : "More shortcuts", systemImage: mas ? "chevron.up" : "chevron.down").font(.callout)
                }.buttonStyle(.plain).foregroundStyle(.secondary)
            }
        }
    }
}

/// La carpetita: suelta aquí archivos de la uni y organizar los coloca.
struct Entrada: View {
    @Environment(Modelo.self) var m
    @State private var encima = false
    @State private var eligiendo = false
    var body: some View {
        Button {
            eligiendo = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "folder.fill").font(.system(size: 34)).foregroundStyle(
                    LinearGradient(colors: [Color(0x8ad0fb, 0x8ad0fb), Color(0x2f8fe0, 0x2f8fe0)], startPoint: .top, endPoint: .bottom)
                )
                .overlay { Image(systemName: "arrow.down").font(.system(size: 13, weight: .heavy)).foregroundStyle(.white).offset(y: 3) }
                .scaleEffect(encima ? 1.12 : 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Inbox").fontWeight(.semibold)
                    Text("Drop study files here and “organize” puts them in place.").font(.callout).foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .modifier(EnSuCaja())
            .overlay {
                RoundedRectangle(cornerRadius: Estilo.radio(18)).strokeBorder(
                    encima ? Tono.acento : .clear, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
        }
        .buttonStyle(SinEstilo())
        .dropDestination(for: URL.self) { u, _ in
            let f = u.filter(\.isFileURL); Task { await m.guardar(f) }; return !f.isEmpty
        } isTargeted: { v in
            withAnimation(.snappy) { encima = v }
        }
        .fileImporter(isPresented: $eligiendo, allowedContentTypes: [.item], allowsMultipleSelection: true) { r in
            if case .success(let u) = r { Task { await m.guardar(u) } }
        }
    }
}

/// Con su carta, si no está ya dentro de otra.
struct EnSuCaja: ViewModifier {
    @Environment(\.enBloque) var dentro
    func body(content: Content) -> some View { if dentro { content } else { content.padding(16).frame(maxWidth: .infinity).carta() } }
}
extension EnvironmentValues {
    var enBloque: Bool {
        get { self[ClaveEnBloque.self] }
        set { self[ClaveEnBloque.self] = newValue }
    }
}
private struct ClaveEnBloque: EnvironmentKey { static let defaultValue: Bool = false }

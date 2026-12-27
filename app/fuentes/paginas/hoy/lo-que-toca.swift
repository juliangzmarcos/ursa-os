// lo-que-toca.swift — lo que pide algo de ti: las sesiones que te esperan, tu promesa, el orden del día y lo apuntado sin colocar.
import SwiftUI

/// Las sesiones de Claude que le han preguntado algo.
struct TeEspera: View {
    @Environment(Modelo.self) var m
    var body: some View {
        let s = m.dia.sesiones
        if !s.isEmpty || !m.dia.cerrables.isEmpty {
            Tarjeta(
                titulo: s.isEmpty ? "🙋 Nothing’s waiting for you" : "🙋 Waiting for you",
                nota: s.isEmpty ? "" : s.count == 1 ? "1 session" : "\(s.count) sessions", color: Tono.estudio
            ) {
                ForEach(s.prefix(5)) { x in
                    HStack(spacing: 12) {
                        Emoji(e: x.emoji, color: Tono.estudio)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(x.titulo).fontWeight(.semibold).lineLimit(1)
                                Text(x.dias == 0 ? "today" : x.dias == 1 ? "yesterday" : "\(x.dias) days ago").font(.callout).foregroundStyle(
                                    .secondary
                                ).fixedSize()
                            }
                            if !x.pide.isEmpty { Text(x.pide).font(.callout).foregroundStyle(.secondary).lineLimit(2).help(x.pide) }
                        }
                        Spacer(minLength: 0)
                        Button("Open ›") { m.hacer(Accion(icono: "", texto: "", nombre: "sesion", p: ["ruta": x.id])) }.buttonStyle(
                            BotonMini()
                        ).accessibilityLabel("Open: \(x.titulo)")
                    }
                    if x.id != s.prefix(5).last?.id { Raya() }
                }
                if !m.dia.cerrables.isEmpty {
                    Text(con: "🗃️ Ready to archive: " + m.dia.cerrables.prefix(6).joined(separator: " · ")).font(.callout).foregroundStyle(
                        .secondary)
                }
            }
        }
    }
}

struct Promesa: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    var estrecha = false
    var body: some View {
        let d = m.dia, hay = !d.promesa.isEmpty
        let (emoji, estado, sub, color): (String, String, String, Color) =
            switch hay ? d.promesaEstado : "" {
            case "cumplida": ("🎉", "kept!", "One more reason to trust yourself.", Tono.personal)
            case "fallada": ("🌱", "not this time", "No problem: a smaller one tomorrow.", Tono.de("otro"))
            case "pendiente": ("🤝", "to do", "This is the deal: anything beyond it is extra.", Tono.plazo)
            default: ("🤝", "", "Specific, and with a time", Tono.idea)
            }
        if hay || d.promesas > 0 {
            Tarjeta(color: color) {
                let forma =
                    estrecha
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
                forma {
                    HStack(spacing: 14) {
                        if !movil { Emoji(e: emoji, color: color, lado: 44) }
                        VStack(alignment: .leading, spacing: 3) {
                            if hay {
                                HStack(spacing: 6) {
                                    Text("Today’s promise").font(.callout).foregroundStyle(.secondary).fixedSize()
                                    Etiqueta(texto: estado, color: color)
                                    if !d.promesaHora.isEmpty { Etiqueta(texto: d.promesaHora, color: Tono.de("otro")) }
                                }
                            }
                            Text(hay ? Texto.mayuscula(d.promesa) : "A small promise for today?").font(
                                .system(size: 16, weight: .semibold)
                            ).fixedSize(horizontal: false, vertical: true)  // entera: es suya, y cortada no decía el primer paso
                            Text(sub).font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    if !estrecha { Spacer(minLength: 0) }
                    VStack(alignment: estrecha ? .leading : .trailing, spacing: 5) {
                        if !hay {
                            Button("Promise something") { m.hacer(Accion(icono: "", texto: "", nombre: "promesa")) }.buttonStyle(
                                BotonMini(color: color))
                        }
                        Racha(racha: d.racha)
                        Text("**\(d.cumplidas)** of \(d.promesas) kept").font(.caption).foregroundStyle(.secondary)
                        if d.hechas > 0 {
                            Text("**\(d.hechas)** \(d.hechas == 1 ? "thing done" : "things done") this week").font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .fixedSize()
                }
            }
        }
    }
}

struct Racha: View {
    let racha: [String]
    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(racha.enumerated()), id: \.offset) { _, r in
                if r == "pendiente" {
                    Circle().strokeBorder(Tono.plazo, lineWidth: 2).frame(width: 10, height: 10)
                } else {
                    Circle().fill(r == "cumplida" ? AnyShapeStyle(Tono.personal) : AnyShapeStyle(.quaternary)).frame(width: 10, height: 10)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct PorOrden: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @State private var abiertas: Set<String> = []
    var body: some View {
        let cosas = m.porOrden
        Tarjeta(titulo: "Today, in order", nota: cosas.isEmpty ? "" : m.dia.orden.quien) {
            if cosas.isEmpty { Text("Nothing urgent today.").foregroundStyle(.secondary) }
            if !cosas.isEmpty, !m.dia.orden.nota.isEmpty {
                Text(m.dia.orden.nota).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(cosas.enumerated()), id: \.element.id) { i, c in
                let ya = c.pasada(m.ahora)
                if i > 0 { Raya() }
                HStack(alignment: .top, spacing: 12) {
                    if ya {
                        Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).frame(
                            width: 26, height: 26
                        ).accessibilityLabel("Already past")
                    } else {
                        Numero(n: i + 1)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.titulo).fontWeight(.medium).fixedSize(horizontal: false, vertical: true).padding(.top, 3)
                        // Dos líneas y, al pulsar, entero
                        if !c.por.isEmpty {
                            Text(c.por).font(.callout).foregroundStyle(.secondary).lineLimit(abiertas.contains(c.id) ? nil : 2).fixedSize(
                                horizontal: false, vertical: true)
                        }
                        if movil { HStack(spacing: 8) { deLado(c) }.padding(.top, 4) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                    .onTapGesture { withAnimation(.snappy) { if abiertas.remove(c.id) == nil { abiertas.insert(c.id) } } }
                    if !movil { VStack(alignment: .trailing, spacing: 7) { deLado(c) } }  // uno encima de otro: al lado se comían el texto
                    if !ya { Casilla(titulo: c.titulo, fichero: c.fichero, id: c.idHecho, color: Tono.personal).padding(.top, 3) }
                }
                .opacity(ya ? 0.5 : 1)
            }
            if cosas.filter({ !$0.pasada(m.ahora) }).count > 1 || m.dia.orden.rehecho { rehacer }
        }
    }
    /// Gasta un mensaje corto, y solo al pulsarlo. Lo de antes no se pierde: «Deshacer».
    private var rehacer: some View {
        HStack(spacing: 8) {
            Button(con: "🪄 Reorder") { Task { await m.reordenar() } }.buttonStyle(
                BotonMini(color: m.dia.orden.nuevas > 0 ? Tono.acento : nil)
            )
            .help("Claude puts it in order again, knowing the time, what you’ve done and what’s new. It takes a few seconds")
            if m.dia.orden.rehecho {
                Button("Undo") { Task { await m.reordenar(quitar: true) } }.buttonStyle(BotonMini()).help("Back to the order from before")
                    .accessibilityLabel("Undo the new order")
            }
            if m.reordenando {
                ProgressView().controlSize(.small); Text("Looking at your day…").font(.callout).foregroundStyle(.secondary)
            } else if m.dia.orden.nuevas > 0 {
                Text(m.dia.orden.nuevas == 1 ? "One new thing has come up" : "\(m.dia.orden.nuevas) new things have come up").font(.callout)
                    .foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .disabled(m.reordenando)
    }
    @ViewBuilder private func deLado(_ c: Cosa) -> some View {
        if !c.etiqueta.isEmpty { Etiqueta(texto: c.etiqueta, color: Tono.de(c.tipo)).padding(.top, 2) }
        if let a = c.accion { Button(a.texto) { m.hacer(a) }.buttonStyle(BotonMini()) }
    }
}

/// Lo apuntado que Claude aún no ha puesto en su lista.
struct SinColocar: View {
    @Environment(Modelo.self) var m
    var body: some View {
        if !m.dia.sinColocar.isEmpty {
            Tarjeta(titulo: "Noted", nota: "Claude files it when you tidy up") {
                ForEach(Array(m.dia.sinColocar.prefix(6).enumerated()), id: \.offset) { _, t in Text(t).lineLimit(2) }
            }
        }
    }
}

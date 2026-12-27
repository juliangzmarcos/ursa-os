// lo-que-toca.swift — lo que pide algo de ti: las sesiones que te esperan, tu promesa, el orden del día y lo apuntado sin colocar.
import SwiftUI

/// Las sesiones de Claude que le han preguntado algo.
struct TeEspera: View {
    @Environment(Modelo.self) var m
    var body: some View {
        let s = m.dia.sesiones
        if !s.isEmpty || !m.dia.cerrables.isEmpty {
            Tarjeta(
                titulo: s.isEmpty ? "🙋 Nada te espera" : "🙋 Te espera",
                nota: s.isEmpty ? "" : s.count == 1 ? "1 sesión" : "\(s.count) sesiones", color: Tono.estudio
            ) {
                ForEach(s.prefix(5)) { x in
                    HStack(spacing: 12) {
                        Emoji(e: x.emoji, color: Tono.estudio)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(x.titulo).fontWeight(.semibold).lineLimit(1)
                                Text(x.dias == 0 ? "hoy" : x.dias == 1 ? "ayer" : "hace \(x.dias) días").font(.callout).foregroundStyle(
                                    .secondary
                                ).fixedSize()
                            }
                            if !x.pide.isEmpty { Text(x.pide).font(.callout).foregroundStyle(.secondary).lineLimit(2).help(x.pide) }
                        }
                        Spacer(minLength: 0)
                        Button("Abrir ›") { m.hacer(Accion(icono: "", texto: "", nombre: "sesion", p: ["ruta": x.id])) }.buttonStyle(
                            BotonMini()
                        ).accessibilityLabel("Abrir: \(x.titulo)")
                    }
                    if x.id != s.prefix(5).last?.id { Raya() }
                }
                if !m.dia.cerrables.isEmpty {
                    Text(con: "🗃️ Ya puedes archivar: " + m.dia.cerrables.prefix(6).joined(separator: " · ")).font(.callout).foregroundStyle(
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
            case "cumplida": ("🎉", "¡cumplida!", "Una prueba más de que puedes fiarte de ti.", Tono.personal)
            case "fallada": ("🌱", "no salió", "No pasa nada: mañana, una más pequeña.", Tono.de("otro"))
            case "pendiente": ("🤝", "por hacer", "Lo acordado es esto: lo que hagas de más es extra.", Tono.plazo)
            default: ("🤝", "", "Concreta y con hora", Tono.idea)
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
                                    Text("Tu promesa de hoy").font(.callout).foregroundStyle(.secondary).fixedSize()
                                    Etiqueta(texto: estado, color: color)
                                    if !d.promesaHora.isEmpty { Etiqueta(texto: d.promesaHora, color: Tono.de("otro")) }
                                }
                            }
                            Text(hay ? Texto.mayuscula(d.promesa) : "¿Una promesa pequeña para hoy?").font(
                                .system(size: 16, weight: .semibold)
                            ).fixedSize(horizontal: false, vertical: true)  // entera: es suya, y cortada no decía el primer paso
                            Text(sub).font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    if !estrecha { Spacer(minLength: 0) }
                    VStack(alignment: estrecha ? .leading : .trailing, spacing: 5) {
                        if !hay {
                            Button("Prometer algo") { m.hacer(Accion(icono: "", texto: "", nombre: "promesa")) }.buttonStyle(
                                BotonMini(color: color))
                        }
                        Racha(racha: d.racha)
                        Text("**\(d.cumplidas)** de \(d.promesas) cumplidas").font(.caption).foregroundStyle(.secondary)
                        if d.hechas > 0 {
                            Text("**\(d.hechas)** \(d.hechas == 1 ? "cosa hecha" : "cosas hechas") esta semana").font(.caption)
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
        Tarjeta(titulo: "Hoy, por orden", nota: cosas.isEmpty ? "" : m.dia.orden.quien) {
            if cosas.isEmpty { Text("Nada urgente hoy.").foregroundStyle(.secondary) }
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
                        ).accessibilityLabel("Ya ha pasado")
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
            Button(con: "🪄 Reordenar") { Task { await m.reordenar() } }.buttonStyle(
                BotonMini(color: m.dia.orden.nuevas > 0 ? Tono.acento : nil)
            )
            .help("Claude lo ordena otra vez con la hora que es, lo que ya has hecho y lo nuevo. Tarda unos segundos")
            if m.dia.orden.rehecho {
                Button("Deshacer") { Task { await m.reordenar(quitar: true) } }.buttonStyle(BotonMini()).help("Vuelve al orden de antes")
                    .accessibilityLabel("Deshacer el orden nuevo")
            }
            if m.reordenando {
                ProgressView().controlSize(.small); Text("Mirando tu día…").font(.callout).foregroundStyle(.secondary)
            } else if m.dia.orden.nuevas > 0 {
                Text(m.dia.orden.nuevas == 1 ? "Ha salido una cosa nueva" : "Han salido \(m.dia.orden.nuevas) cosas nuevas").font(.callout)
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
            Tarjeta(titulo: "Apuntado", nota: "Claude lo coloca al organizar") {
                ForEach(Array(m.dia.sinColocar.prefix(6).enumerated()), id: \.offset) { _, t in Text(t).lineLimit(2) }
            }
        }
    }
}

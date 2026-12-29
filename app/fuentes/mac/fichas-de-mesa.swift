// fichas-de-mesa.swift — lo que sale al pulsar una habitación, lo que ha pasado hoy en la oficina y los que trabajan solos.
#if os(macOS)
    import SwiftUI

    struct FichaMesa: View {
        @Environment(\.dismiss) var cerrar
        @Environment(Modelo.self) var m
        let mesa: Mesa, cuando: String
        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                RetratoDeSala(mesa: mesa).frame(height: 128)
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(mesa.letrero).font(.rotulo(21, .semibold)); Spacer(minLength: 8)
                            Text(mesa.como(m.ahora)).font(.callout.weight(.medium)).foregroundStyle(
                                mesa.estado == .libre ? .secondary : mesa.color)
                        }
                        Text(Texto.mayuscula(mesa.para)).font(.callout).foregroundStyle(.secondary).fixedSize(
                            horizontal: false, vertical: true)
                    }
                    ForEach(mesa.preguntas.prefix(4)) { p in
                        if !p.pide.isEmpty {
                            Text(con: "«\(p.pide)»").fixedSize(horizontal: false, vertical: true).frame(
                                maxWidth: .infinity, alignment: .leading
                            ).hueco(Tono.plazo)
                        }
                        conversacion("Reply ›", p.id, p.titulo, Mesa.hace(p.cuando.map { max(0, Fechas.dias(de: $0, a: m.ahora)) } ?? 0), true)
                    }
                    // La que está en marcha, o la última si nadie te espera
                    if !mesa.sesion.isEmpty, !mesa.preguntas.contains(where: { $0.id == mesa.sesion }) {
                        conversacion("Carry on where you left off ›", mesa.sesion, mesa.titulo, cuando, !mesa.pregunta)
                    }
                    Button("Start something new") {
                        cerrar(); Claude.abrir(mesa.carpeta)
                    }.buttonStyle(BotonPanel(fuerte: mesa.sesion.isEmpty))
                    if !mesa.ejemplos.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("You can ask it").font(.caption).foregroundStyle(.secondary)
                            ForEach(mesa.ejemplos, id: \.self) { e in
                                Button {
                                    cerrar(); Claude.abrir(mesa.carpeta, e)
                                } label: {
                                    HStack(alignment: .firstTextBaseline) {
                                        Text(e).multilineTextAlignment(.leading); Spacer(minLength: 6);
                                        Text("›").foregroundStyle(.secondary)
                                    }.font(.callout)
                                }.buttonStyle(BotonFila())
                            }
                        }
                    }
                }
                .padding(18)
            }
            .frame(width: 320, alignment: .leading)
        }
        /// El botón que abre una conversación y, debajo, cuál es.
        private func conversacion(_ boton: String, _ sesion: String, _ titulo: String, _ cuando: String, _ fuerte: Bool) -> some View {
            VStack(alignment: .leading, spacing: 5) {
                Button {
                    cerrar(); m.hacer(Accion(icono: "", texto: "", nombre: "sesion", p: ["ruta": sesion]))
                } label: {
                    Text(boton)
                }.buttonStyle(BotonPanel(fuerte: fuerte)).disabled(sesion.isEmpty)
                if !titulo.isEmpty {
                    Text("\(titulo) · \(cuando)").font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
        }
    }

    /// Lo que trae hoy el oso de las noticias.
    struct FichaNoticias: View {
        @Environment(Modelo.self) var m
        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    HStack(spacing: 10) {
                        CaraDeOso(quien: "noticias", lado: 40)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Today’s news").font(.rotulo(19, .semibold))
                            Text("Picked from what you do, without using your Claude quota.").font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    ForEach(m.dia.noticias) { FilaNoticia(n: $0) }
                }
                .padding(18)
            }
            .frame(width: 380, height: min(460, 90 + Double(m.dia.noticias.count) * 62))
        }
    }

    /// Lo que ha pasado hoy, en una lista: primero quien te espera, luego lo que está en marcha y luego lo acabado, lo último arriba.
    struct HoyEnLaOficina: View {
        @Environment(Modelo.self) var m
        @State private var todo = false
        private struct Nota: Identifiable {
            let id: String, quien: String, titulo: String, pie: String, cuando: String, sesion: String, color: Color?
        }
        private var notas: [Nota] {
            let preguntan = m.mesas.flatMap { x in
                x.preguntas.map { p in
                    Nota(
                        id: "pregunta-" + x.id + p.id, quien: x.disfraz, titulo: [p.pide, p.titulo, x.letrero].first { !$0.isEmpty } ?? "",
                        pie: x.letrero, cuando: "Waiting for you", sesion: p.id, color: Tono.plazo)
                }
            }
            let trabajan = m.mesas.filter { $0.estado == .trabaja }.map { x in
                Nota(
                    id: "mesa-" + x.id, quien: x.disfraz, titulo: x.titulo.isEmpty ? x.letrero : x.titulo, pie: x.letrero,
                    cuando: x.trabajo, sesion: x.sesion, color: Tono.personal)
            }
            let hechas = m.hechoHoy.sorted { ($0.cuando ?? .distantPast) > ($1.cuando ?? .distantPast) }.map { h in
                let x = m.mesas.first { $0.nombre == h.area }
                return Nota(
                    id: h.id, quien: x?.disfraz ?? h.area, titulo: h.titulo, pie: x?.letrero ?? Texto.mayuscula(h.area),
                    cuando: h.cuando.map(Fechas.hora) ?? "", sesion: h.sesion, color: nil)
            }
            return preguntan + trabajan + hechas
        }
        var body: some View {
            let l = notas, n = todo ? 40 : 6
            Tarjeta(titulo: "Today in the office") {
                VStack(alignment: .leading, spacing: 0) {
                    if l.isEmpty {
                        Text("Nothing has happened yet. Whatever the Claudes do today will be written here.").font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(l.prefix(n)) { x in
                        if x.id != l.first?.id { Raya() }
                        Button {
                            m.hacer(Accion(icono: "", texto: "", nombre: "sesion", p: ["ruta": x.sesion]))
                        } label: {
                            HStack(spacing: 11) {
                                CaraDeOso(quien: x.quien, lado: 30)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(con: x.titulo).lineLimit(2).multilineTextAlignment(.leading)
                                    Text(x.pie).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 8)
                                Text(x.cuando).font(.callout.weight(x.color == nil ? .regular : .medium)).monospacedDigit().foregroundStyle(
                                    x.color ?? .secondary)
                            }.padding(.vertical, 3)
                        }
                        .fila().disabled(x.sesion.isEmpty).help(x.sesion.isEmpty ? "Already archived" : "Open the conversation")
                    }
                    if l.count > 6 {
                        Button(todo ? "See less" : "And \(l.count - 6) more") { withAnimation(.snappy) { todo.toggle() } }.buttonStyle(
                            BotonMini()
                        ).padding(.top, 8)
                    }
                }
            }
        }
    }

    /// Lo que corre solo: el correo, el resumen… En cristiano, y cuándo fue la última vez.
    struct Turno: View {
        let tareas: [Tarea], ahora: Date
        static func cuando(_ t: Tarea, _ ahora: Date) -> String {
            guard let u = Fechas.lee(t.ultima) else { return t.cuando }
            let n = Fechas.dias(de: u, a: ahora)
            return (n == 0 ? "Today" : n == 1 ? "Yesterday" : n < 7 ? "On " + Fechas.diaSemana(u).lowercased() : Texto.mayuscula(Fechas.corta(u)))
                + " at " + Fechas.hora(u)
        }
        /// Cómo se llama en los registros, su símbolo y qué hace.
        static let hace: [(String, String, String)] = [
            ("correo", "envelope", "Checks your email"), ("resumen", "sun.max", "Sends you the morning summary"),
            ("borrador", "moon.stars", "Prepares your next day"), ("revision", "checklist", "Checks that everything adds up"),
            ("latido", "waveform.path.ecg", "Makes sure nothing breaks"), ("bot", "paperplane", "Answers you on Telegram"),
            ("panel", "square.stack.3d.up", "Gathers all your data"),
        ]
        var body: some View {
            let l = tareas.compactMap { t in Self.hace.first { Texto.normal(t.nombre).contains($0.0) }.map { (t, $0) } }
            if !l.isEmpty {
                Tarjeta(titulo: "The ones that work on their own") {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(l, id: \.0.id) { t, h in
                            if t.id != l.first?.0.id { Raya() }
                            HStack(spacing: 11) {
                                Image(systemName: h.1).foregroundStyle(.secondary).frame(width: 30)
                                Text(h.2).lineLimit(1); Spacer(minLength: 8)
                                Text(Self.cuando(t, ahora)).font(.callout).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                            }.padding(.vertical, 8).help(t.cuando)
                        }
                    }
                }
            }
        }
    }
#endif

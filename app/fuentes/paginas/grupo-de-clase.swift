// grupo-de-clase.swift — en Uni, los recados del WhatsApp de clase (26 dic 2026). Se suelta aquí lo que exporta WhatsApp, se lee en este aparato y salen solo
// los avisos, cada uno con su «Apuntar». Las cuentas están en nucleo/grupo.swift; quien lo entiende, en nucleo/ia-local.swift.
import SwiftUI
import UniformTypeIdentifiers

/// Lo que va saliendo. Los mensajes solo viven mientras se leen: al fichero van los recados y hasta qué hora se ha leído cada chat.
@MainActor @Observable final class DelGrupo {
    struct Guardado: Codable, Equatable {
        var hasta: [String: Date] = [:], recados: [Recado] = []
        var decididos: [Recado] = []  // para no repetirlos la próxima vez
    }
    private(set) var g = Guardado()
    private(set) var leyendo: (mensajes: Int, hechos: Int, de: Int)?
    private(set) var dicho = ""
    private(set) var quitado: Recado?
    var eligiendo = false  // la ventana de elegir el fichero: también la abre ⌘K
    var explicando = false  // cómo se saca el chat…
    var buscada = false  // …y llevar antes hasta la tarjeta, desde «Lo nuevo»
    @ObservationIgnored private var tarea: Task<Void, Never>?
    /// Quién lo entiende. Las pruebas ponen a otro.
    @ObservationIgnored var entiende: ([Grupo.Linea]) async -> [Grupo.Crudo]? = { await IALocal.recados($0) }

    private static let lector = {
        let d = JSONDecoder(); d.dateDecodingStrategy = .secondsSince1970; return d
    }()
    func recados(_ t: Date) -> [Recado] { g.recados.filter { Grupo.vale($0, t) } }
    func cargar() {
        guard let d = FileManager.default.contents(atPath: Rutas.grupo), let x = try? Self.lector.decode(Guardado.self, from: d), x != g
        else { return }
        g = x
    }
    private func guarda(_ t: Date) {
        g.recados = g.recados.filter { Grupo.vale($0, t) }; g.decididos = Array(g.decididos.suffix(80))
        g.hasta = g.hasta.filter { t.timeIntervalSince($0.value) < 200 * 86400 }
        let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970
        if let d = try? e.encode(g) { try? d.write(to: URL(fileURLWithPath: Rutas.grupo), options: .atomic) }
    }

    /// Lo que exporta WhatsApp: el .zip, el .txt de dentro o la carpeta ya abierta.
    static func esDelGrupo(_ u: URL) -> Bool {
        let n = u.lastPathComponent.lowercased()
        return ["zip", "txt", ""].contains(u.pathExtension.lowercased()) && (n.contains("whatsapp") || n == "_chat.txt")
    }
    func abre(_ u: URL, _ m: Modelo) {
        Task {
            let texto = await Task.detached { () -> String? in
                let suyo = u.startAccessingSecurityScopedResource(); defer { if suyo { u.stopAccessingSecurityScopedResource() } }
                let dentro = u.appendingPathComponent("_chat.txt"), f = FileManager.default.fileExists(atPath: dentro.path) ? dentro : u
                let t = (try? Data(contentsOf: f, options: .mappedIfSafe)).flatMap(Grupo.texto)
                #if os(iOS)
                    // La copia que deja aquí el iPhone al compartirlo: leída, fuera
                    if u.path.contains("/Documents/Inbox/") { try? FileManager.default.removeItem(at: u) }
                #endif
                return t
            }.value
            lee(texto ?? "", m)
        }
    }
    func parar() { tarea?.cancel() }

    /// Primera vez, las dos últimas semanas; luego, desde donde se quedó. Copiado y pegado no se sabe de qué chat es: se lee entero.
    func lee(_ texto: String, _ m: Modelo, pegado: Bool = false) {
        guard leyendo == nil else { return }
        let t = m.ahora, hasta = g.hasta, dia: Double = 86400
        leyendo = (0, 0, 1); dicho = ""; quitado = nil
        tarea = Task {
            defer { leyendo = nil; tarea = nil }
            let chat = await Task.detached {
                Grupo.lee(
                    texto,
                    desde: { max(hasta[$0]?.addingTimeInterval(1) ?? t.addingTimeInterval(-14 * dia), t.addingTimeInterval(-21 * dia)) },
                    ahora: t)
            }.value
            guard let chat else {
                dicho =
                    pegado
                    ? "Those aren’t WhatsApp messages." : "That file isn’t a WhatsApp chat. When you export it, choose “Without media”."
                return
            }
            let yo = Persona.yo, trozos = Grupo.trozos(chat.lineas, claves: yo.claves.values.flatMap { $0 })
            // Sin la IA ya hay algo; con ella, mejor contado y más. Empieza por lo último que se dijo
            var salen = trozos.map { Grupo.recados($0, ia: nil, ahora: t, asigDe: yo.asignaturaDe) }
            let van = trozos.indices.filter { Grupo.interesa(trozos[$0]) }.suffix(60).reversed()
            leyendo = (chat.mensajes, 0, max(1, van.count))
            for (k, i) in van.enumerated() where !Task.isCancelled {
                if let x = await entiende(trozos[i]) { salen[i] = Grupo.recados(trozos[i], ia: x, ahora: t, asigDe: yo.asignaturaDe) }
                leyendo = (chat.mensajes, k + 1, van.count)
            }
            acaba(chat, salen.flatMap { $0 }, m, pegado: pegado)
        }
    }
    private func acaba(_ chat: Grupo.Chat, _ l: [Recado], _ m: Modelo, pegado: Bool) {
        let nuevos = Grupo.junta(l).filter { r in !(g.decididos + g.recados).contains { Grupo.yaDicho($0, r) } },
            tenia = nuevos.filter { Grupo.enAgenda($0, m.dia.plazos, m.dia.finales) == .ya }, faltan = nuevos.filter { !tenia.contains($0) }
        withAnimation(.snappy) { g.recados = Grupo.junta(g.recados + faltan) }
        g.decididos += tenia
        if !pegado, let u = chat.lineas.last?.cuando { g.hasta[chat.clave] = u }
        guarda(m.ahora)
        dicho = Self.frase(mensajes: chat.mensajes, nuevos: faltan.count, tenia: tenia.count)
        if m.seccion != .uni, !faltan.isEmpty {
            m.alAcabar?(faltan.count == 1 ? "One notice from the class group" : "\(faltan.count) notices from the class group", "They’re in Uni.")
        }
    }
    static func frase(mensajes: Int, nuevos: Int, tenia: Int) -> String {
        if mensajes == 0 { return "No new messages since last time." }
        let leidos = mensajes == 1 ? "1 message read" : "\(mensajes) messages read"
        let ya = tenia == 0 ? "" : tenia == 1 ? " Another one was already in your calendar." : " Another \(tenia) were already in your calendar."
        return leidos + (nuevos > 0 ? "." : tenia > 0 ? ", and nothing you didn’t know." : ", and no notices: you haven’t missed anything.") + ya
    }

    func apunta(_ r: Recado, _ m: Modelo) {
        Task {
            if await m.apuntar(r.paraApuntar(m.dia.asignaturas.first { $0.id == r.asig }?.nombre ?? "")) { decide(r, m); quitado = nil }
        }
    }
    func quita(_ r: Recado, _ m: Modelo) { decide(r, m); quitado = r }
    private func decide(_ r: Recado, _ m: Modelo) {
        withAnimation(.snappy) { g.recados.removeAll { $0.id == r.id } }
        g.decididos.append(r); dicho = ""; guarda(m.ahora)
    }
    func deshacer(_ m: Modelo) {
        guard let r = quitado else { return }
        quitado = nil; g.decididos.removeAll { $0.id == r.id }
        withAnimation(.snappy) { g.recados = Grupo.junta(g.recados + [r]) }
        guarda(m.ahora)
    }
}

struct GrupoDeClase: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @State private var encima = false
    var body: some View {
        @Bindable var g = m.grupo
        let l = g.recados(m.ahora)
        if !Persona.yo.estudios.isEmpty, !m.discreto {  // son palabras de otros: al enseñar la pantalla, no
            Tarjeta(titulo: "From the class group", nota: l.isEmpty ? "" : "unconfirmed") {
                if let v = g.leyendo {
                    leyendo(v)
                } else {
                    if l.isEmpty && g.dicho.isEmpty && g.quitado == nil {
                        Text(
                            (movil ? "Choose the WhatsApp chat" : "Drop the WhatsApp chat")
                                + " of your class here and I’ll tell you only what matters: exams, assignments, rooms and classes that change."
                        )
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(l) { r in
                        FilaDeRecado(r: r).id(r.id); if r.id != l.last?.id { Raya() }
                    }
                    if !g.dicho.isEmpty {
                        Text(g.dicho).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    if g.quitado != nil {
                        HStack(spacing: 8) {
                            Text("Removed.").foregroundStyle(.secondary)
                            Button("Undo") { g.deshacer(m) }.buttonStyle(.plain).foregroundStyle(Tono.acento)
                        }.font(.callout)
                    }
                    pie
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: Estilo.radio(18)).strokeBorder(
                    encima ? Tono.acento : .clear, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
            .dropDestination(for: URL.self) { u, _ in
                guard let f = u.first(where: \.isFileURL) else { return false }
                g.abre(f, m); return true
            } isTargeted: { v in
                withAnimation(.snappy) { encima = v }
            }
            .fileImporter(isPresented: $g.eligiendo, allowedContentTypes: [.zip, .plainText]) { r in
                if case .success(let u) = r { g.abre(u, m) }
            }
            .task { g.cargar() }
        }
    }
    private func leyendo(_ v: (mensajes: Int, hechos: Int, de: Int)) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(v.mensajes == 0 ? "Opening the chat…" : "Reading \(v.mensajes) messages. You can carry on with your things.");
                Spacer(minLength: 8)
                Button("Stop") { m.grupo.parar() }.buttonStyle(BotonMini())
            }
            Barrita(trozos: [(Double(v.hechos) / Double(max(1, v.de)), Tono.acento)], alto: 6)
        }
    }
    private var pie: some View {
        let sitio = movil ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return sitio {
            Text(
                IALocal.hay
                    ? "Your \(movil ? "iPhone" : "Mac")’s own AI reads it: the messages never leave here and aren’t kept."
                    : "It’s read on your \(movil ? "iPhone" : "Mac"): the messages never leave here and aren’t kept."
            ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if !movil { Spacer(minLength: 8) }
            HStack(spacing: 10) {
                Button {
                    m.grupo.explicando = true
                } label: {
                    Label("How do I get it?", systemImage: "questionmark.circle")
                }.buttonStyle(BotonMini()).popover(isPresented: Bindable(m.grupo).explicando, arrowEdge: .bottom) {
                    ComoSeSaca {
                        m.grupo.explicando = false; m.grupo.lee($0, m, pegado: true)
                    }.presentationCompactAdaptation(.popover)
                }
                Button {
                    m.grupo.eligiendo = true
                } label: {
                    Label("Choose the chat", systemImage: "text.bubble")
                }.buttonStyle(BotonMini(color: Tono.acento))
            }
        }
    }
}

/// Los pasos, en el iPhone de quien lo usa.
struct ComoSeSaca: View {
    let pega: (String) -> Void
    @Environment(\.movil) var movil
    var body: some View {
        let pasos = [
            "In WhatsApp, open the group and tap its name at the top.", "Scroll down to “Export chat” and choose “Without media”.",
            movil ? "In the list that comes up, choose UrsaOS." : "AirDrop it to your Mac and drop it here.",
        ]
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(pasos.enumerated()), id: \.offset) { i, p in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(i + 1)").font(.callout.weight(.bold).monospacedDigit()).foregroundStyle(Tono.acento)
                    Text(p).fixedSize(horizontal: false, vertical: true)
                }
            }
            Text("If “Export chat” isn’t there, that group doesn’t allow it.").font(.caption).foregroundStyle(.secondary)
            if !movil {
                Raya()
                HStack(spacing: 10) {
                    Text("Is it on your Mac? Copy the messages there and paste them:").fixedSize(horizontal: false, vertical: true);
                    Spacer(minLength: 0)
                    PasteButton(payloadType: String.self) { l in if let s = l.first { MainActor.assumeIsolated { pega(s) } } }.labelStyle(
                        .titleOnly)
                }
            }
        }
        .font(.callout).padding(18).frame(width: 320, alignment: .leading)
    }
}

struct FilaDeRecado: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let r: Recado
    private var dibujo: String {
        switch r.tipo {
        case .examen: "pencil.and.list.clipboard"
        case .entrega: "tray.and.arrow.up"
        case .aula: "mappin.and.ellipse"
        case .clase: "calendar.badge.exclamationmark"
        case .otro: "info.circle"
        }
    }
    var body: some View {
        let nombre = m.dia.asignaturas.first { $0.id == r.asig }?.nombre ?? "",
            cabeza = [nombre, r.cuando, r.sitio].filter { !$0.isEmpty }.joined(separator: " · ")
        let sitio = movil ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        sitio {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: dibujo).font(.system(size: 15, weight: .medium)).foregroundStyle(Camino.color(r.asig, m.dia.asignaturas))
                    .frame(width: 22)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    if !cabeza.isEmpty { Text(cabeza).font(.callout.weight(.semibold)) }
                    Text(r.que).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    if case .distinto(let x) = Grupo.enAgenda(r, m.dia.plazos, m.dia.finales) {
                        Label("Careful: \(x)", systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(Tono.plazo)
                    }
                    Text("Said on \(Fechas.corta(r.dicho))").font(.caption).foregroundStyle(.secondary)
                }
            }
            if !movil { Spacer(minLength: 8) }
            HStack(spacing: 8) {
                Button("Note it") { m.grupo.apunta(r, m) }.buttonStyle(BotonMini(color: Tono.acento)).help(
                    "To the inbox: the organizer checks it and files it"
                )
                .accessibilityLabel("Note down: \(r.que)")
                Button {
                    m.grupo.quita(r, m)
                } label: {
                    Image(systemName: "xmark")
                }.buttonStyle(BotonMini()).help("Not interested").accessibilityLabel("Remove: \(r.que)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
    }
}

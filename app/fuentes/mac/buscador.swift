// buscador.swift — ⌘K: ir a una parte, pulsar un botón, preguntar, apuntar, llevárselo al Claude que toca o encontrar algo en tus apuntes,
// todo desde el teclado. Es el mismo que sale con ⌃⌥U encima de cualquier programa (paleta.swift).
import SwiftUI

struct Buscador: View {
    enum Que: Equatable {
        case ir(Modelo.Seccion)
        case accion(Accion)
        case preguntar(String)
        case apuntar(String)
        case fichero(Hallazgo)
        case apunte(Encontrado)
        case claude(String, String)
        case rincon
        case mesa
        case grupo
        case cielo
        case revision
        case parte(ParteDelDia.Cuando)
        case discreto(Bool)
        case reservar(Date, Int, String)
    }
    struct Fila: Identifiable, Equatable {
        let icono: String, texto: String, nota: String, que: Que
        // dos hallazgos pueden decir lo mismo
        var id: String {
            switch que {
            case .fichero(let h): h.id + texto
            case .apunte(let x): x.id
            default: icono + texto + nota
            }
        }
    }

    var fuera = false, cerrar: (() -> Void)?  // encima de otro programa
    @Environment(Modelo.self) var m
    @State private var pregunta: String?  // lo preguntado desde fuera: se contesta aquí mismo
    @State private var aviso: String?
    @State private var texto: String
    @State private var elegida = 0
    @State private var hallazgos: [Hallazgo] = []
    @State private var apuntes: [Encontrado] = []
    @State private var buscando = false
    @FocusState private var foco: Bool
    init(fuera: Bool = false, texto: String = "", cerrar: (() -> Void)? = nil) {
        self.fuera = fuera; self.cerrar = cerrar; _texto = State(initialValue: texto)
    }

    /// Lo que sale sin preguntar al panel. Función aparte, para poder probarla.
    static func propias(_ q: String, discreto: Bool = false) -> [Fila] {
        let t = q.trimmingCharacters(in: .whitespacesAndNewlines), palabras = Texto.normal(t).split(separator: " ").map(String.init)
        let vale = { (s: String) in palabras.allSatisfy { Texto.normal(s).contains($0) } }
        let ir = Modelo.Seccion.suyas.filter { vale($0.rawValue) }.map { Fila(icono: "→", texto: $0.rawValue, nota: "Go", que: .ir($0)) }
        let rincon =
            vale("Study nook on paper")
            ? [Fila(icono: "🕯️", texto: "Study nook", nota: "On paper, with a clock", que: .rincon)] : []
        let botones =
            Accion.todas.filter { vale($0.texto) }.map { Fila(icono: $0.icono, texto: $0.texto, nota: "Opens Claude", que: .accion($0)) }
            + rincon
            + (vale("What Claude knows about you constellation") && !discreto
                ? [Fila(icono: "✨", texto: "What Claude knows about you", nota: "Your constellation", que: .cielo)] : [])
            + deLaCasa(vale, discreto)
        if t.isEmpty { return botones.prefix(5) + ir }
        let p = Fila(icono: "💬", texto: "Ask: \(t)", nota: "Claude, right here", que: .preguntar(t)),
            a = Fila(icono: "✍️", texto: "Note: \(t)", nota: "Claude files it", que: .apuntar(t))
        return Texto.esPregunta(t) ? [p] + ir + botones + [a] : ir + botones + (t.contains(" ") ? [a, p] : [p, a])
    }
    /// Lo que no tiene un botón a la vista. Sin escribir nada no sale: la lista de entrada es corta.
    private static func deLaCasa(_ vale: (String) -> Bool, _ discreto: Bool) -> [Fila] {
        [
            ("Copy today’s report", Fila(icono: "📋", texto: "Copy today’s report", nota: "What you’ve done", que: .parte(.hoy))),
            ("Copy yesterday’s report", Fila(icono: "📋", texto: "Copy yesterday’s report", nota: "What you did", que: .parte(.ayer))),
            (
                "Copy this week’s report",
                Fila(icono: "📋", texto: "Copy this week’s report", nota: "What you’ve done", que: .parte(.semana))
            ),
            ("Desk mode big clock from afar", Fila(icono: "🕰️", texto: "Desk mode", nota: "The clock, full size", que: .mesa)),
            (
                Persona.yo.estudios.isEmpty ? "" : "WhatsApp class group chat notices messages",
                Fila(icono: "📣", texto: "Class WhatsApp", nota: "Pulls out the notices", que: .grupo)
            ),
            ("The week reviewed weekly review", Fila(icono: "🗓️", texto: "Your week, reviewed", nota: "Sunday’s one", que: .revision)),
            (
                "Private mode show share screen hide cover",
                Fila(
                    icono: "🕶️", texto: discreto ? "Turn off private mode" : "Private mode",
                    nota: discreto ? "Show everything again" : "To show your screen", que: .discreto(!discreto))
            ),
        ].filter { !$0.0.isEmpty && vale($0.0) }.map(\.1)
    }
    /// «hueco de 90 minutos»: los próximos ratos libres, y elegir uno es pedirlo en el calendario.
    static func deHuecos(_ q: String, _ dia: Dia, _ t: Date) -> [Fila] {
        guard let p = Huecos.pide(q) else { return [] }
        let hay = Huecos.libres(p.minutos, dia, t)
        return hay.map {
            Fila(
                icono: "🕳️",
                texto: "\(Texto.mayuscula(Huecos.como($0, t))), until \(Fechas.hora($0.addingTimeInterval(Double(p.minutos) * 60)))",
                nota: p.que.isEmpty ? "Book it" : p.que, que: .reservar($0, p.minutos, p.que))
        }
    }
    /// El Claude al que le toca lo que ha escrito, o lo siguiente que tiene que estudiar si no ha escrito nada.
    static func deClaude(_ q: String, _ mesas: [Mesa], _ siguiente: Rato?, _ t: Date) -> [Fila] {
        let q = q.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            return siguiente.map {
                [
                    Fila(
                        icono: "📖", texto: "Study: \($0.que)", nota: ElCamino.cuando($0, t),
                        que: .claude(Persona.yo.estudios, "Let’s study: \($0.que)"))
                ]
            } ?? []
        }
        guard q.contains(" "), let x = Mesa.para(q, mesas) else { return [] }
        return [Fila(icono: x.emoji, texto: "Take it to \(x.letrero): \(q)", nota: "Opens Claude", que: .claude(x.carpeta, q))]
    }
    var filas: [Fila] {
        let iconos = ["Notes": "📝", "Vocabulary": "🔤", "Deadline": "🚩", "Idea": "💡", "Task": "☑️"]
        let suyas = Self.deHuecos(texto, m.dia, m.ahora) + Self.propias(texto, discreto: m.discreto),
            mesa = Self.deClaude(texto, m.mesas, m.dia.camino.siguiente(m.ahora), m.ahora)
        return (texto.isEmpty ? mesa + suyas : suyas + mesa)
            + apuntes.map { Fila(icono: "📖", texto: $0.titulo, nota: $0.donde, que: .apunte($0)) }
            + hallazgos.map { Fila(icono: iconos[$0.tipo] ?? "📄", texto: $0.texto, nota: "\($0.tipo) · \($0.ruta)", que: .fichero($0)) }
    }
    var body: some View {
        let f = filas
        ZStack(alignment: .top) {
            if !fuera { Color.black.opacity(0.18).ignoresSafeArea().onTapGesture { fin() } }
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    if fuera {
                        Osa(color: Tono.tinta).frame(width: 30)
                    } else {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    }
                    TextField(
                        fuera ? "Ask, note or search for anything…" : "Search your notes, go somewhere, ask or jot something down…",
                        text: $texto
                    ).textFieldStyle(.plain).font(.title3).focused($foco).onSubmit { if f.indices.contains(elegida) { va(f[elegida]) } }
                    if buscando { ProgressView().controlSize(.small) }
                }
                .padding(16)
                Raya()
                if let aviso {
                    Text(aviso).fontWeight(.medium).padding(16).frame(maxWidth: .infinity, alignment: .leading)
                } else if let p = pregunta, texto.isEmpty {
                    contestada(p)
                } else {
                    ScrollViewReader { r in
                        ScrollView {
                            VStack(spacing: 2) {
                                ForEach(Array(f.enumerated()), id: \.element.id) { i, x in
                                    Button {
                                        va(x)
                                    } label: {
                                        HStack(spacing: 10) {
                                            Dibujo(x.icono).frame(width: 24)
                                            Text(x.texto).lineLimit(1)
                                            Spacer(minLength: 12)
                                            Text(x.nota).font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                                                .frame(maxWidth: x.nota.count > 28 ? 230 : nil, alignment: .trailing).fixedSize(
                                                    horizontal: x.nota.count <= 28, vertical: false)
                                        }
                                        .padding(.horizontal, 10).padding(.vertical, 8).background(
                                            i == elegida ? Tono.acento.opacity(0.16) : .clear, in: .rect(cornerRadius: Estilo.radio(9))
                                        ).contentShape(.rect)
                                    }
                                    .buttonStyle(.plain).id(i)
                                }
                            }
                            .padding(8)
                        }
                        .frame(maxHeight: 380).fixedSize(horizontal: false, vertical: true)
                        .onChange(of: elegida) { r.scrollTo(elegida) }
                    }
                }
                if fuera && aviso == nil { pistas }
            }
            .frame(width: 620).background(Tono.carta).clipShape(.rect(cornerRadius: Estilo.radio(18))).overlay(
                RoundedRectangle(cornerRadius: Estilo.radio(18)).strokeBorder(Tono.linea)
            ).shadow(color: .black.opacity(0.25), radius: fuera ? 28 : 40, y: fuera ? 12 : 18).padding(.top, 70)
        }
        // fuera, el panel es más alto que esto: que no salte al cambiar las filas
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onKeyPress(.downArrow) {
            elegida = min(f.count - 1, elegida + 1); return .handled
        }
        .onKeyPress(.upArrow) {
            elegida = max(0, elegida - 1); return .handled
        }
        .onExitCommand { fin() }
        .onAppear { foco = true }
        .task { if m.mesas.isEmpty, let x = try? await Panel.oficina() { m.mesas = x } }
        .onChange(of: texto) { elegida = 0 }
        .task(id: texto) {
            let q = texto.trimmingCharacters(in: .whitespacesAndNewlines)
            guard q.count > 2 else { hallazgos = []; apuntes = []; buscando = false; return }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            buscando = true
            // Los apartados que hablan de eso, y las líneas donde sale tal cual. Lo que solo se parece, aquí estorbaría
            async let a = m.dia.asignaturas.contains { $0.apuntes > 0 } ? try? Panel.duda(q) : nil
            let r = (try? await Panel.buscar(q)) ?? [], d = await a
            if !Task.isCancelled {
                hallazgos = m.discreto ? r.filter { Discreto.seVe($0.ruta) } : r
                apuntes = d.map(Encontrados.init).map { $0.cerca ? [] : Array($0.lista.prefix(3)) } ?? []; buscando = false
            }
        }
    }
    /// El parte, al portapapeles. Devuelve lo que ha pasado.
    private func copia(_ c: ParteDelDia.Cuando) async -> String {
        guard let p = try? await Panel.parte(c) else { return "I couldn’t: UrsaOS’s panel is stopped" }
        if p.vacio { return "There’s nothing saved there yet" }
        Portapapeles.pon(p.texto); return "Copied: paste it anywhere"
    }
    private func fin() { if let cerrar { cerrar() } else { m.buscando = false } }

    /// La respuesta, sin salir de lo que estaba haciendo. Los cambios que proponga, con su «Sí», también.
    private func contestada(_ p: String) -> some View {
        ScrollView {
            Respuesta(pregunta: p, x: m.pensando != nil ? nil : m.suelto ?? m.enHoy.flatMap { id in m.charla.last { $0.id == id } })
                .padding(12)
        }
        .frame(maxHeight: 400).fixedSize(horizontal: false, vertical: true)
        .onChange(of: m.pensando == nil && m.suelto == nil && m.enHoy == nil) { _, cerrada in if cerrada { pregunta = nil } }
    }
    private var pistas: some View {
        HStack(spacing: 14) {
            Text("↑↓ choose"); Text("⏎ do it"); Text("esc close")
            Spacer()
            Text("UrsaOS · \(Paleta.tecla)")
        }
        .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.vertical, 9).background(Tono.suave)
    }

    private func va(_ f: Fila) {
        if fuera {
            switch f.que {
            case .preguntar(let t):
                guard m.pensando == nil else { return }
                pregunta = t; texto = ""
                Task {
                    await m.preguntar(t)
                    if Paleta.suya?.aLaVista != true, let x = m.suelto ?? m.charla.last {
                        m.alAcabar?(
                            m.discreto ? "💬 Your answer is ready" : "💬 " + t.prefix(60),
                            m.discreto ? "It’s in UrsaOS" : String(x.yo.prefix(220)))
                    }  // la cerró antes de tiempo
                }
                return
            case .apuntar(let t):
                Task {
                    let bien = await m.apuntar(t)
                    aviso =
                        bien ? "✓ Noted. Claude will file it" : "I couldn’t note it: " + (m.mensaje ?? "try again")
                    try? await Task.sleep(for: .seconds(bien ? 1.1 : 3))
                    if bien { fin() } else { aviso = nil }
                }
                return
            case .parte(let c):
                Task {
                    aviso = await copia(c); try? await Task.sleep(for: .seconds(1.4)); fin()
                }
                return
            case .ir, .revision, .grupo, .reservar, .discreto, .apunte: m.aLaVista?(); NSApp.activate()
            default: break
            }
        }
        let q = texto
        fin()
        switch f.que {
        case .ir(let s): m.seccion = s
        case .apunte(let x):
            m.asignatura = nil; m.seccion = .uni; m.duda = Duda(texto: q, sitio: x); Duda.apunta(q)
        case .accion(let a): m.hacer(a)
        case .claude(let c, let t): Claude.abrir(c, t)
        case .rincon: m.abrirRincon(); if fuera { NSApp.activate() }
        case .mesa: m.abrirMesa(); if fuera { NSApp.activate() }
        case .cielo: m.aLaVista?(); NSApp.activate(); m.verCielo = true
        case .grupo: m.asignatura = nil; m.seccion = .uni; m.grupo.eligiendo = true
        case .revision: m.ventanita = .revision
        case .discreto(let si): m.ponerDiscreto(si)
        case .parte(let c): Task { await m.decir(await copia(c)) }
        case .reservar(let d, let n, let que):
            m.seccion = .semana; Task { await m.reservar(d, n, que) }
        case .preguntar(let t): m.seccion = .hoy; Task { await m.preguntar(t) }
        case .apuntar(let t): Task { _ = await m.apuntar(t) }
        case .fichero(let h): Task { do { try await Panel.abrirFichero(h.ruta) } catch { await m.decir(error.localizedDescription) } }
        }
    }
}

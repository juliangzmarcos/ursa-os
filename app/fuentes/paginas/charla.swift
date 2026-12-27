// charla.swift — la conversación con Claude, la misma que en Telegram (la guarda el bot en estado/). Si propone un cambio, sale con
// su «Sí»: hasta entonces no toca nada. Lo que se lee ahí lo escribe cambios.py, no Claude.
import SwiftUI

struct Mensaje: Identifiable, Equatable {
    let cuando: Date, el: String, yo: String, cambios: [String]
    var ir = ""  // «repaso»: la respuesta está en otra parte de la app
    var ingles = false, arreglos: [Arreglo] = []  // practicando inglés, y lo que le ha corregido
    var deMac = ""  // ha contestado la IA del Mac, y por qué no Claude
    struct Arreglo: Equatable { let mal: String, bien: String, por: String }
    var id: String { "\(cuando.timeIntervalSince1970) \(el)" }
    init(cuando: Date, el: String, yo: String, cambios: [String] = [], ir: String = "") {
        self.cuando = cuando; self.el = el; self.yo = yo; self.cambios = cambios; self.ir = ir
    }
    init?(_ j: J) {
        guard let c = Fechas.leeConSegundos(j["cuando"].s), !j["el"].s.isEmpty else { return nil }
        self.init(cuando: c, el: j["el"].s, yo: j["yo"].s, cambios: j["cambios"].l.map(\.s).filter { !$0.isEmpty })
        ingles = j["ingles"].b; arreglos = j["arreglos"].l.map { Arreglo(mal: $0["mal"].s, bien: $0["bien"].s, por: $0["por"].s) }
    }
}

struct Cambio: Equatable {
    let id: String, que: String, estado: String, texto: String, aviso: String
    init(_ j: J) { id = j["id"].s; que = j["que"].s; estado = j["estado"].s; texto = j["texto"].s; aviso = j["aviso"].s }
    var pregunta: String {
        ["mover": "Shall I move it?", "crear": "Shall I put it in your calendar?", "recordar": "Shall I remind you?", "hecho": "Shall I mark it as done?"][que]
            ?? "Shall I do it?"
    }
    var si: String { ["mover": "Yes, move it", "crear": "Yes, add it", "recordar": "Yes, remind me", "hecho": "Yes, done"][que] ?? "Yes" }
    var icono: String { ["mover": "🔀", "crear": "📅", "recordar": "⏰", "hecho": "✅"][que] ?? "✏️" }
    var como: String {
        [
            "hecho": ["mover": "Moved", "crear": "Added to your calendar", "recordar": "Your iPhone will remind you"][que] ?? "Done",
            "no": "Left as it was", "deshecho": "Undone",
        ][estado] ?? ""
    }
}

extension Modelo {
    /// La conversación y los cambios, si han cambiado (también lo que se hable por Telegram).
    func leerCharla() {
        if nuevo(Rutas.charla) {
            let desde = discreto ? Discreto.desde : .distantPast  // en modo discreto, solo lo que se hable delante de los demás
            charla = J.fichero(Rutas.charla).l.compactMap(Mensaje.init).filter { $0.cuando >= desde }
        }
        if nuevo(Rutas.cambios) { cambios = Dictionary(J.fichero(Rutas.cambios).l.map { ($0["id"].s, Cambio($0)) }) { _, b in b } }
    }
    /// En el Mac está en los ficheros; en el iPhone hay que ir a por ella.
    @MainActor func traerCharla() async {
        #if os(iOS)
            await traer()
        #else
            leerCharla()
        #endif
    }
    @MainActor func preguntar(_ texto: String, ingles: Bool = false) async {
        guard pensando == nil else { return }
        pensando = texto; suelto = nil; enHoy = nil
        defer { pensando = nil }
        do {
            let r = try await Panel.preguntar(texto, ingles: ingles)
            await traerCharla()
            if let u = charla.last, ahora.timeIntervalSince(u.cuando) < 300, u.yo == r["info"].s {
                enHoy = u.id
            }  // ya está en la conversación guardada
            else {
                var x = Mensaje(cuando: Date(), el: texto, yo: r["info"].s, ir: r["ir"].s)
                #if os(macOS)
                    if !r["fallo"].s.isEmpty, let suya = await IALocal.contesta(texto, dia, ahora, ingles: ingles) {
                        x = Mensaje(cuando: Date(), el: texto, yo: suya); x.deMac = r["info"].s; x.ingles = ingles
                    }
                #endif
                suelto = x
            }
        } catch { suelto = Mensaje(cuando: Date(), el: texto, yo: error.localizedDescription) }
    }
    /// «si», «no» o «deshacer», con uno o con varios a la vez.
    @MainActor func decidir(_ cs: [Cambio], _ que: String) async {
        let ids = cs.map(\.id)
        guard !ids.isEmpty, decidiendo.isDisjoint(with: ids) else { return }
        decidiendo.formUnion(ids)
        defer { decidiendo.subtract(ids) }
        do { let t = try await Panel.cambio(ids.joined(separator: "."), que); await traerCharla(); Task { await decir(t) } } catch {
            await traerCharla(); Task { await decir(error.localizedDescription) }
        }
        // el panel recalcula y el día cambia solo
        if que != "no" { Task { for _ in 0..<5 { try? await Task.sleep(for: .seconds(3)); await traerCharla(); leer() } } }
    }
}

struct VistaClaude: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @State private var texto = ""
    @FocusState private var dentro: Bool
    @AppStorage("charla-ingles") private var enIngles = false
    static let ideas = ["What should I do now?", "What’s left this week?", "Remind me to "],
        ideasIngles = ["What should I do now?", "Ask me about my day", "Let's talk about "]
    private var ingles: Bool { enIngles && Persona.yo.practicaIngles && !movil }
    var body: some View {
        let ms = m.charla.suffix(80) + (m.suelto.map { [$0] } ?? [])
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if ms.isEmpty && m.pensando == nil { Vacia() }
                    ForEach(Array(ms.enumerated()), id: \.element.id) { i, x in
                        if i == 0 || !Fechas.cal.isDate(x.cuando, inSameDayAs: ms[ms.index(ms.startIndex, offsetBy: i - 1)].cuando) {
                            Text(Fechas.cal.isDate(x.cuando, inSameDayAs: m.ahora) ? "Today" : Texto.mayuscula(Fechas.larga(x.cuando))).font(
                                .caption.weight(.semibold)
                            ).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 6)
                        }
                        Suyo(texto: x.el)
                        ForEach(x.arreglos, id: \.mal) { Corregido(a: $0) }
                        Mio(x: x)
                    }
                    if let p = m.pensando { Suyo(texto: p); Pensando() }
                }
                .padding(movil ? 16 : 24).frame(maxWidth: 760).frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.bottom)
            escribir
        }
        .onAppear {
            m.leerCharla(); if !movil { dentro = true }
        }
        .task { while !Task.isCancelled { try? await Task.sleep(for: .seconds(3)); await m.traerCharla() } }  // lo que llegue por Telegram
        .task(id: m.pensando == nil) { await m.mirarCupo() }
    }
    private var escribir: some View {
        VStack(alignment: .leading, spacing: 10) {
            if texto.isEmpty && m.pensando == nil {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        if Persona.yo.practicaIngles && !movil {
                            Button(con: "🗣️ In English") { withAnimation(.snappy) { enIngles.toggle() } }.buttonStyle(
                                BotonMini(color: enIngles ? Tono.acento : nil)
                            ).help("It answers in English and corrects what sounds off").accessibilityAddTraits(
                                enIngles ? .isSelected : [])
                        }
                        ForEach(ingles ? Self.ideasIngles : Self.ideas, id: \.self) { q in
                            Button(q.hasSuffix(" ") ? q.dropLast() + "…" : q) {
                                if q.hasSuffix(" ") { texto = q; dentro = true } else { manda(q) }
                            }.buttonStyle(BotonMini())
                        }
                        #if os(macOS)
                            if !m.discreto {
                                Button(con: "✨ What I know about you") { withAnimation(.smooth) { m.verCielo = true } }.buttonStyle(BotonMini())
                            }
                        #endif
                    }
                }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            }
            Mundos.yo.escribir(AnyView(campo), simbolo: "bubble.left", activo: dentro, compacta: false)
            LineaDelCupo()
        }
        .padding(.horizontal, movil ? 16 : 24).padding(.vertical, movil ? 10 : 14).frame(maxWidth: 760).frame(maxWidth: .infinity)
    }
    private var campo: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(
                ingles
                    ? "Write in English, and don't worry about mistakes"
                    : movil ? "Ask me, or tell me to change something" : "Ask me, or tell me to change something: “move today’s study to five”",
                text: $texto,
                axis: .vertical
            ).lineLimit(1...6).textFieldStyle(.plain).focused($dentro)
                .onSubmit { manda(texto) }.padding(.vertical, 9)
            #if os(macOS)  // el teclado del iPhone ya trae su micrófono
                Button {
                    dentro = true; DispatchQueue.main.async { NSApp.sendAction(Selector(("startDictation:")), to: nil, from: nil) }
                } label: {
                    Image(systemName: "mic.fill").font(.system(size: 14)).frame(width: 30, height: 34).contentShape(.rect)
                }
                .buttonStyle(.plain).foregroundStyle(.secondary).help("Dictate").accessibilityLabel("Dictate")
            #endif
            Button {
                manda(texto)
            } label: {
                Image(systemName: "arrow.up.circle.fill").font(.system(size: 24)).frame(height: 34).contentShape(.rect)
            }
            .buttonStyle(.plain).foregroundStyle(texto.isEmpty ? AnyShapeStyle(.tertiary) : AnyShapeStyle(Tono.acento)).disabled(
                texto.isEmpty || m.pensando != nil
            ).help("Send").accessibilityLabel("Send")
        }
    }
    private func manda(_ s: String) {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, m.pensando == nil else { return }
        texto = ""
        Task { await m.preguntar(t, ingles: ingles) }
    }
}

private struct Vacia: View {
    var body: some View {
        VStack(spacing: 10) {
            if Estilo.conOsos { CaraDeOso(quien: "organizador", lado: 84) } else { Dibujo("💬").font(.system(size: 46)) }
            Text("Tell me").font(.title2.weight(.bold))
            Text("It’s the same conversation as on Telegram.\nIf you ask me to change something, I check with you before touching it.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 320)
    }
}

private struct Suyo: View {
    let texto: String
    var body: some View {
        Text(texto).textSelection(.enabled).foregroundStyle(Tono.sobre).padding(.horizontal, 14).padding(.vertical, 9).background(
            Tono.acento, in: .rect(cornerRadius: Estilo.radio(16))
        )
        .padding(.leading, 60).frame(maxWidth: .infinity, alignment: .trailing)
    }
}

/// Lo que ha dicho y cómo se dice, debajo de su mensaje. Pequeño: es una ayuda, no una nota.
private struct Corregido: View {
    let a: Mensaje.Arreglo
    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(a.mal).strikethrough(color: .secondary).foregroundStyle(.secondary)
                Image(systemName: "arrow.right").font(.caption2.weight(.bold)).foregroundStyle(.tertiary)
                Text(a.bien).fontWeight(.semibold).foregroundStyle(Tono.personal)
                Button {
                    Voz.di(a.bien)
                } label: {
                    Image(systemName: "speaker.wave.2.fill").font(.caption)
                }.buttonStyle(.plain).foregroundStyle(.secondary).help("Listen to it").accessibilityLabel("Listen to \(a.bien)")
            }
            if !a.por.isEmpty { Text(a.por).font(.caption).foregroundStyle(.secondary) }
        }
        .font(.callout).multilineTextAlignment(.trailing).textSelection(.enabled).padding(.leading, 60).padding(.top, -6).frame(
            maxWidth: .infinity, alignment: .trailing)
    }
}

/// Quién ha contestado, si no ha sido Claude.
struct DeTuMac: View {
    let x: Mensaje
    var body: some View {
        if !x.deMac.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Label("This is your Mac’s own AI, which knows less than Claude", systemImage: "laptopcomputer").font(
                    .caption.weight(.medium))
                Text(Texto.bonito(x.deMac)).font(.caption)
            }
            .foregroundStyle(.secondary)
        }
    }
}

private struct Mio: View {
    let x: Mensaje
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Texto.bonito(x.yo)).lineSpacing(2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            DeTuMac(x: x)
            Detras(x: x)
        }
        .padding(.horizontal, 14).padding(.vertical, 10).carta(radio: 16)
        .contextMenu {
            #if os(macOS)
                Button("Copy", systemImage: "doc.on.doc") { Portapapeles.pon(x.yo) }
            #endif
            Button("Read aloud", systemImage: "speaker.wave.2") { Voz.di(Texto.sinEmoji(x.yo), x.ingles ? "en-GB" : "es-ES") }
        }
        .padding(.trailing, 30).frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct Pensando: View {
    var body: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small); Text("Having a look…").foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14).padding(.vertical, 10).carta(radio: 16)
    }
}

/// Lo que acompaña a una respuesta: el cambio que propone o el botón para ir a otra parte.
struct Detras: View {
    @Environment(Modelo.self) var m
    let x: Mensaje
    var body: some View {
        let cs = x.cambios.compactMap { m.cambios[$0] }, faltan = cs.filter { $0.estado == "propuesto" }
        ForEach(cs, id: \.id) { TarjetaCambio(c: $0) }
        if faltan.count > 1 {
            HStack(spacing: 8) {
                Button("Yes to all") { Task { await m.decidir(faltan, "si") } }.buttonStyle(BotonMini(color: Tono.acento))
                Button("No, leave them") { Task { await m.decidir(faltan, "no") } }.buttonStyle(BotonMini())
            }
            .disabled(!m.decidiendo.isEmpty)
        }
        if x.ir == "repaso" { Button("Go to Review ›") { m.seccion = .repaso }.buttonStyle(BotonMini(color: Tono.acento)) }
    }
}

struct TarjetaCambio: View {
    @Environment(Modelo.self) var m
    let c: Cambio
    var body: some View {
        let espera = m.decidiendo.contains(c.id)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Dibujo(c.icono); Text(c.texto).fontWeight(.semibold).fixedSize(horizontal: false, vertical: true)
            }
            if !c.aviso.isEmpty && c.estado == "propuesto" {
                Label(c.aviso, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(Tono.plazo)
            }
            HStack(spacing: 8) {
                if c.estado == "propuesto" {
                    Button(c.si) { Task { await m.decidir([c], "si") } }.buttonStyle(BotonMini(color: Tono.acento))
                    Button("No") { Task { await m.decidir([c], "no") } }.buttonStyle(BotonMini())
                } else {
                    Text(c.como).font(.callout.weight(.medium)).foregroundStyle(
                        c.estado == "hecho" ? AnyShapeStyle(Tono.personal) : AnyShapeStyle(.secondary))
                    if c.estado == "hecho" { Button("Undo") { Task { await m.decidir([c], "deshacer") } }.buttonStyle(BotonMini()) }
                }
                if espera { ProgressView().controlSize(.small) }
            }
            .disabled(espera)
        }
        .hueco(c.estado == "propuesto" ? Tono.acento : nil)
    }
}

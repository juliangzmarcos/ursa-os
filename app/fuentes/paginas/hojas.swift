// hojas.swift — «Lo que hay que saberse» (25 dic 2026): de cada tema, el resumen que ya llevan sus apuntes. Se lee, o se tapan las respuestas
// para decirlas antes de verlas, que es lo que hace que se queden. Lo que le ha salido se guarda solo en este Mac.
import SwiftUI

/// Lo que ha hecho a mano: un esquema, una chuleta. Se abre tal cual.
struct AMano: Identifiable, Equatable {
    let nombre: String, ruta: String, foto: Bool
    var id: String { ruta }
    init(_ j: J) { nombre = j["nombre"].s; ruta = j["ruta"].s; foto = j["foto"].b }
}

/// Qué temas le han salido sin mirar, y qué día: «algebra-lineal/chapter-5….md» → «2026-12-26».
enum Salidas {
    static func todas() -> [String: String] { UserDefaults.standard.dictionary(forKey: "hojas-salidas") as? [String: String] ?? [:] }
    static func guarda(_ asig: String, _ hoja: String, _ t: Date) {
        var d = todas(); d["\(asig)/\(hoja)"] = Fechas.iso(t); UserDefaults.standard.set(d, forKey: "hojas-salidas")
    }
    /// «hoy», «ayer», «hace 5 días». A las tres semanas ya no cuenta: toca volver a decirlo.
    static func cuando(_ asig: String, _ hoja: String, _ t: Date, _ d: [String: String]) -> String? {
        guard let f = d["\(asig)/\(hoja)"].flatMap(Fechas.lee) else { return nil }
        let n = Fechas.dias(de: f, a: t)
        return n < 0 || n > 21 ? nil : n == 0 ? "hoy" : n == 1 ? "ayer" : "hace \(n) días"
    }
}

struct VistaHojas: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let a: Asignatura
    @State private var hojas: [HojaDeTema]?
    @State private var aMano: [AMano] = []
    @State private var fallo: String?
    @State private var elegida: String?
    @State private var tapado = false
    @State private var vistos: Set<String> = []
    @State private var salidas = Salidas.todas()
    @State private var ancho: CGFloat = 0
    @FocusState private var foco: Bool
    /// `dado`: ya traído, para las fotos del paseo.
    init(a: Asignatura, dado: J? = nil) { self.a = a; _hojas = State(initialValue: dado.map { $0["lista"].l.map(HojaDeTema.init) }) }
    private var hoja: HojaDeTema? { hojas?.first { $0.id == elegida } ?? hojas?.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button {
                    withAnimation(.snappy) { m.enHojas = false }
                } label: {
                    Label(a.nombre, systemImage: "chevron.left").contentShape(.rect)
                }.buttonStyle(.plain).foregroundStyle(Tono.acento).keyboardShortcut(.cancelAction)
                Titulo("Lo que hay que saberse", "De tus apuntes, tema a tema. Tápalo y dilo antes de mirar.")
                if let h = hoja {
                    if ancho >= 860 {
                        HStack(alignment: .top, spacing: 18) {
                            lista.frame(width: 250); pagina(h)
                        }
                    } else {
                        elegir(h); pagina(h); if !aMano.isEmpty { suyo }
                    }
                } else if hojas != nil || fallo != nil {
                    ContentUnavailableView(
                        fallo ?? "Aún no hay ninguna", systemImage: "text.book.closed",
                        description: Text(
                            fallo == nil
                                ? "Salen del apartado «Resumen» o «Lo que hay que saber» de tus apuntes." : "Prueba otra vez en un momento."
                        )
                    ).frame(minHeight: 280)
                } else {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 280)
                }
            }
            .padding(movil ? 16 : 24).frame(maxWidth: 1180).frame(maxWidth: .infinity)
        }
        .mide($ancho)
        .focusable().focusEffectDisabled().focused($foco)
        .onKeyPress(.space) { tapado && siguiente() ? .handled : .ignored }
        .task {
            guard hojas == nil else { foco = true; return }
            do {
                let j = try await Panel.hojas(a.id)
                hojas = j["lista"].l.map(HojaDeTema.init)
                #if os(macOS)
                    aMano = j["a_mano"].l.map(AMano.init)  // son ficheros de aquí: en el iPhone no hay con qué abrirlos
                #endif
                elegida = UserDefaults.standard.string(forKey: "hoja-" + a.id)
            } catch is CancellationError {} catch { if !Task.isCancelled { fallo = error.localizedDescription } }
            foco = true
        }
    }

    // ---------------------------------------------------------------- qué tema
    private func ve(_ h: HojaDeTema) {
        withAnimation(.snappy) {
            elegida = h.id; vistos = []
        }
        UserDefaults.standard.set(h.id, forKey: "hoja-" + a.id); foco = true
    }
    private func nombre(_ h: HojaDeTema) -> String { h.num.isEmpty ? h.tema : "\(h.num) · \(h.tema)" }
    private var lista: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(hojas ?? []) { h in
                    let si = h.id == hoja?.id, ya = Salidas.cuando(a.id, h.id, m.ahora, salidas)
                    Button {
                        ve(h)
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(h.num.isEmpty ? "·" : h.num).font(.caption.weight(.bold).monospacedDigit()).foregroundStyle(
                                si ? AnyShapeStyle(Tono.acento) : AnyShapeStyle(.secondary)
                            )
                            .frame(minWidth: 18, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(h.tema).fontWeight(si ? .semibold : .regular).lineLimit(2).multilineTextAlignment(.leading)
                                if let ya { Text(con: "✅ te salió \(ya)").font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 7).background(
                            Tono.acento.opacity(si ? 0.12 : 0), in: .rect(cornerRadius: Estilo.radio(9))
                        ).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityLabel(nombre(h)).accessibilityAddTraits(si ? .isSelected : [])
                }
            }
            if !aMano.isEmpty { suyo }
        }
    }
    private func elegir(_ h: HojaDeTema) -> some View {
        Menu {
            ForEach(hojas ?? []) { x in Button(nombre(x)) { ve(x) } }
        } label: {
            HStack {
                Text(nombre(h)).fontWeight(.semibold).lineLimit(1); Image(systemName: "chevron.down").font(.caption.weight(.bold))
            }
            .contentShape(.rect)
        }
        .menuStyle(.button).buttonStyle(BotonMini()).menuIndicator(.hidden).fixedSize()
    }
    private var suyo: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Hecho por ti").font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.leading, 10)
            ForEach(aMano) { x in
                Button {
                    abre(x)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: x.foto ? "photo" : "doc.richtext").foregroundStyle(.secondary).frame(width: 18)
                        Text(x.nombre).lineLimit(1); Spacer(minLength: 0)
                    }.padding(.horizontal, 10).padding(.vertical, 5).contentShape(.rect)
                }.buttonStyle(.plain).help(x.nombre)
            }
        }
    }
    private func abre(_ x: AMano) {
        #if os(macOS)
            let u = URL(fileURLWithPath: Persona.yo.raiz).appendingPathComponent(x.ruta)
            guard FileManager.default.fileExists(atPath: u.path) else {
                Task { await m.decir("Ese fichero ya no está donde estaba") }; return
            }
            NSWorkspace.shared.open(u)
        #endif
    }

    // ---------------------------------------------------------------- la hoja
    private func pagina(_ h: HojaDeTema) -> some View {
        let tapas = h.tapas, quedan = tapas.filter { !vistos.contains($0) }.count
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                if !tapas.isEmpty {
                    Button(con: tapado ? "👀 Verlo todo" : "🫣 Tapar las respuestas") {
                        withAnimation(.snappy) {
                            tapado.toggle(); vistos = []
                        }; foco = true
                    }.buttonStyle(BotonMini(color: tapado ? nil : Tono.acento))
                }
                Button(con: "🃏 En tarjetas") {
                    m.mazo = Mazo.deHojas(a.id); m.seccion = .repaso
                }.buttonStyle(BotonMini())
                Spacer(minLength: 0)
                #if os(macOS)
                    Button("Abrir el apunte") {
                        Task { do { try await Panel.abrirFichero(h.ruta) } catch { await m.decir(error.localizedDescription) } }
                    }.buttonStyle(BotonMini())
                #endif
            }
            if tapado { progreso(h, tapas.count, quedan) }
            ForEach(Array(h.partes.enumerated()), id: \.offset) { p, x in
                VStack(alignment: .leading, spacing: 12) {
                    if h.partes.count > 1 { Text(x.titulo).font(.system(size: 17, weight: .bold)).padding(.top, p == 0 ? 0 : 8) }
                    Apunte(trozos: x.trozos, parte: p, tapado: tapado, vistos: $vistos)
                }
            }
        }
        .padding(movil ? 16 : 22).frame(maxWidth: .infinity, alignment: .topLeading).carta()
        .id(h.id).transition(.opacity)
    }
    @ViewBuilder private func progreso(_ h: HojaDeTema, _ total: Int, _ quedan: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Barrita(trozos: [(Double(total - quedan) / Double(max(1, total)), Tono.personal)])
            HStack(spacing: 8) {
                if quedan > 0 {
                    Text(quedan == total ? "Dilo en voz alta y destápalo" : quedan == 1 ? "Queda una" : "Quedan \(quedan)").foregroundStyle(
                        .secondary)
                    Spacer(minLength: 0)
                    Button(movil ? "Destapar" : "Destapar la siguiente  ␣") { siguiente() }.buttonStyle(BotonMini())
                } else {
                    Text("¿Te ha salido?").fontWeight(.semibold)
                    Spacer(minLength: 0)
                    Button("Casi: otra vez") { withAnimation(.snappy) { vistos = [] } }.buttonStyle(BotonMini())
                    Button(con: "✅ Me ha salido") {
                        Salidas.guarda(a.id, h.id, m.ahora); salidas = Salidas.todas(); m.fiesta = Date()
                        withAnimation(.snappy) {
                            tapado = false; vistos = []
                        }
                    }.buttonStyle(BotonMini(color: Tono.personal))
                }
            }
        }
    }
    @discardableResult private func siguiente() -> Bool {
        guard let t = hoja?.tapas.first(where: { !vistos.contains($0) }) else { return false }
        withAnimation(.snappy(duration: 0.25)) { _ = vistos.insert(t) }
        return true
    }
}

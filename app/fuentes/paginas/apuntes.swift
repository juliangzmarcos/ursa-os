// apuntes.swift — los apuntes de clase con un botón (24 dic 2026; idea suya, de octubre). El panel (clases.py) sabe qué clases ha tenido, de cuál es
// cada grabación de Notas de Voz y qué falta; aquí se ve, se sueltan las fotos y el cuaderno, y se le pide a Claude cuando está todo.
import PhotosUI
import SwiftUI

struct ClaseHecha: Identifiable, Equatable {
    enum Estado: String {
        case apuntes, haciendo, lista, fallo, grabada, dudosa
        case sinAudio = "sin-audio"
        case nada
    }
    let id: String, asig: String, nombre: String, inicio: Date, minutos: Int, fotos: Int, hojas: Int, otros: Int, estado: Estado,
        info: String, ojo: String, audios: [String]
    init?(_ j: J) {
        guard let i = Fechas.lee(j["inicio"].s), let e = Estado(rawValue: j["estado"].s), !j["id"].s.isEmpty else { return nil }
        id = j["id"].s; asig = j["asig"].s; nombre = j["nombre"].s; inicio = i; minutos = j["min"].n; fotos = j["fotos"].n;
        hojas = j["hojas"].n; otros = j["otros"].n; estado = e; info = j["info"].s; ojo = j["ojo"].s; audios = j["audios"].l.map(\.s)
    }
    /// Lo que se puede hacer ahora: solo una cosa, para no pensar.
    enum Paso: Equatable {
        case preparar(String, esEsta: Bool)
        case claude(String)
    }
    var paso: Paso? {
        switch estado {
        case .grabada: .preparar("Preparar", esEsta: false)
        case .fallo: .preparar("Otra vez", esEsta: false)
        case .dudosa: .preparar("Es de esta", esEsta: true)
        case .lista, .sinAudio: .claude("Hacer los apuntes")
        case .nada: .claude("Hacerlos sin audio")
        case .haciendo, .apuntes: nil
        }
    }
    var frase: String {
        let n = { (k: Int, uno: String, varios: String) in k == 0 ? nil : "\(k) \(k == 1 ? uno : varios)" }
        let papel = [n(fotos, "foto", "fotos"), n(hojas, "cuaderno", "cuadernos"), n(otros, "archivo", "archivos")].compactMap { $0 }
        let audio: String? =
            switch estado {
            case .grabada: minutos > 0 ? "grabada, \(Fechas.duracion(minutos))" : "grabada"
            case .lista: "ya en texto"
            case .haciendo, .fallo: info
            case .dudosa: "hay una grabación, pero puede ser de otra clase"
            case .sinAudio: "sin audio"
            case .nada: papel.isEmpty ? "no encuentro la grabación" : nil
            case .apuntes: "con apuntes"
            }
        return Texto.mayuscula(([audio].compactMap { $0 } + papel).joined(separator: " · "))
    }
    static func de(_ j: J) -> [ClaseHecha] { j["clases"].l.compactMap(ClaseHecha.init) }
    /// Las que se han terminado de pasar a texto desde la última vez que se miró: de esas se avisa.
    static func recien(_ antes: [ClaseHecha], _ ahora: [ClaseHecha]) -> [ClaseHecha] {
        ahora.filter { x in (x.estado == .lista || x.estado == .fallo) && antes.contains { $0.id == x.id && $0.estado == .haciendo } }
    }
}

extension Modelo {
    @MainActor func mirarClases() async {
        #if os(iOS)
            if movil.enlazado { return }  // ya vienen con lo demás, sin gastar una carta
        #endif
        guard var j = try? await Panel.clasesJ(), j["hay"].b else { return }
        #if os(macOS)
            miraLaApp = j["mira_la_app"].b
            if miraLaApp, await mandarGrabaciones(), let k = try? await Panel.clasesJ() { j = k }
        #endif
        ponerClases(ClaseHecha.de(j), aviso: j["aviso"].s)
    }
    /// Alguna no tiene audio y no se ha mirado desde que se abrió la app.
    var pideNotas: Bool { miraLaApp && !miraNotas && clases.contains { $0.estado == .nada || $0.estado == .sinAudio } }
    @MainActor func ponerClases(_ l: [ClaseHecha], aviso: String) {
        for c in ClaseHecha.recien(clases, l) {
            c.estado == .lista
                ? alAcabar?("\(c.nombre) ya está en texto", "Cuando quieras, en Uni: «Hacer los apuntes».")
                : alAcabar?("No he podido con \(c.nombre)", c.info)
        }
        withAnimation(.snappy) {
            clases = l; avisoClases = aviso
        }
        if vigia == nil, l.contains(where: { $0.estado == .haciendo }) {
            vigia = Task {
                while !Task.isCancelled, clases.contains(where: { $0.estado == .haciendo }) {
                    try? await Task.sleep(for: .seconds(10)); await mirarClases()
                }; vigia = nil
            }
        }
    }
    @MainActor func dar(_ p: ClaseHecha.Paso, a c: ClaseHecha) {
        switch p {
        case .claude: hacer(Accion(icono: "📝", texto: "Apuntes", nombre: "apuntes-clase", p: ["id": c.id]))
        case .preparar(_, let esEsta):
            Task {
                do {
                    #if os(macOS)
                        if miraLaApp, !c.audios.isEmpty { mensaje = "Cogiendo el audio…"; try await acercar(c.id); miraNotas = true }
                    #endif
                    let s = try await Panel.clase(c.id, esEsta ? "es-esta" : "preparar"); await mirarClases(); await decir(s)
                } catch { await decir(error.localizedDescription) }
            }
        }
    }
    /// Fotos, cuaderno o audio: a la carpeta de su clase. Sin decir cuál, la mira por la hora de la foto.
    @MainActor func meter(_ archivos: [URL], en clase: String?) async {
        if let u = archivos.first(where: DelGrupo.esDelGrupo) { seccion = .uni; asignatura = nil; grupo.abre(u, self); return }
        var sitios: [String] = []
        for u in archivos {
            let suyo = u.startAccessingSecurityScopedResource(); defer { if suyo { u.stopAccessingSecurityScopedResource() } }
            mensaje = archivos.count == 1 ? "Guardando \(u.lastPathComponent)…" : "Guardando \(sitios.count + 1) de \(archivos.count)…"
            do { sitios.append(try await Panel.entrada(u, clase: clase ?? "auto")) } catch { await decir(error.localizedDescription) }
        }
        guard !sitios.isEmpty else { return }
        if sitios.contains("por-carta") { await decir("Se lo he dejado a tu Mac: lo guarda en cuanto le llegue"); return }
        await mirarClases()
        let sueltos = sitios.filter { !$0.contains("/") }.count,
            de = Set(sitios.compactMap { s in clases.first { s.hasPrefix($0.id + "/") }?.nombre }).sorted()
        await decir(
            ([
                de.isEmpty ? nil : "Guardado en \(de.joined(separator: " y "))",
                sueltos == 0 ? nil : "\(sueltos) sin hora de clase: en la entrada, y organizar lo coloca",
            ].compactMap { $0 }).joined(separator: ". "))
    }
    /// Las fotos elegidas en Fotos, a un fichero con su nombre y su hora de verdad dentro.
    @MainActor func meter(_ fotos: [PhotosPickerItem], en clase: String?) async {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("fotos-" + UUID().uuidString)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true);
        defer { try? FileManager.default.removeItem(at: d) }
        mensaje = "Cogiendo las fotos…"
        var u: [URL] = []
        for (i, f) in fotos.enumerated() {
            guard let x = try? await f.loadTransferable(type: Data.self) else { continue }
            let s = d.appendingPathComponent("foto-\(i + 1).\(f.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg")")
            if (try? x.write(to: s)) != nil { u.append(s) }
        }
        u.isEmpty ? await decir("No he podido coger las fotos.") : await meter(u, en: clase)
    }
}

/// En Uni: las clases de estos días que aún no tienen apuntes. Si están todas, una línea; en vacaciones, nada.
struct ApuntesDeClase: View {
    @Environment(Modelo.self) var m
    @State private var encima = false
    @State private var todas = false
    var asig: String? = nil  // en la página de una asignatura, solo las suyas
    var body: some View {
        let suyas = m.clases.filter { asig == nil || $0.asig == asig }, l = suyas.filter { $0.estado != .apuntes }
        Group {
            if !l.isEmpty {
                Tarjeta(titulo: "Apuntes de clase", nota: "las de estos días") {
                    if !m.avisoClases.isEmpty || m.pideNotas {
                        HStack(spacing: 12) {
                            Label(
                                m.avisoClases.isEmpty ? "¿Has grabado alguna? Déjame mirar en Notas de Voz." : m.avisoClases,
                                systemImage: "waveform.badge.mic"
                            ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            #if os(macOS)
                                Spacer(minLength: 8)
                                Button("Dejar que mire") { m.dejarMirar() }.buttonStyle(BotonMini(color: Tono.acento))
                            #endif
                        }
                    }
                    ForEach(todas ? l : Array(l.prefix(3))) { FilaDeClase(c: $0) }
                    if l.count > 3 {
                        Button(todas ? "Ver menos" : "Ver las demás") { withAnimation(.snappy) { todas.toggle() } }.buttonStyle(.plain)
                            .font(.callout).foregroundStyle(Tono.acento)
                    }
                    Pie()
                }
                .overlay {
                    RoundedRectangle(cornerRadius: Estilo.radio(18)).strokeBorder(
                        encima ? Tono.acento : .clear, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                }
                .dropDestination(for: URL.self) { u, _ in
                    let f = u.filter(\.isFileURL); Task { await m.meter(f, en: nil) }; return !f.isEmpty
                } isTargeted: { v in
                    withAnimation(.snappy) { encima = v }
                }
            } else if asig == nil, !suyas.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Tono.estudio);
                    Text("Todas las clases de estos días tienen apuntes"); Spacer(minLength: 0)
                }
                .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 20).padding(.vertical, 14).carta()
            }
        }
    }
    /// De dónde sale todo, sin tener que preguntarlo.
    private struct Pie: View {
        @Environment(Modelo.self) var m
        @State private var fotos: [PhotosPickerItem] = []
        @State private var eligiendo = false
        @Environment(\.movil) var movil
        var body: some View {
            let sitio = movil ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            sitio {
                Text(
                    "El audio lo cojo de Notas de Voz. \(movil ? "Añade" : "Suelta aquí") las fotos y el cuaderno: van a su clase por la hora."
                ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if !movil { Spacer(minLength: 8) }
                HStack(spacing: 10) {
                    PhotosPicker(selection: $fotos, matching: .images) { Label("Fotos", systemImage: "photo") }.buttonStyle(BotonMini())
                    Button {
                        eligiendo = true
                    } label: {
                        Label("Archivos", systemImage: "doc")
                    }.buttonStyle(BotonMini())
                }
            }
            .onChange(of: fotos) { _, f in if !f.isEmpty { fotos = []; Task { await m.meter(f, en: nil) } } }
            .fileImporter(isPresented: $eligiendo, allowedContentTypes: [.item], allowsMultipleSelection: true) { r in
                if case .success(let u) = r { Task { await m.meter(u, en: nil) } }
            }
        }
    }
}

struct FilaDeClase: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let c: ClaseHecha
    @State private var encima = false
    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: Estilo.radio(2)).fill(Camino.color(c.asig, m.dia.asignaturas)).frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(c.nombre).fontWeight(.medium).lineLimit(1);
                    Text(Fechas.corta(c.inicio)).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
                Text(c.frase).font(.callout).foregroundStyle(c.estado == .fallo ? Tono.examen : .secondary).fixedSize(
                    horizontal: false, vertical: true)
                if !c.ojo.isEmpty { Text(c.ojo).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            if c.estado == .haciendo { ProgressView().controlSize(.small) }
            switch c.paso {
            case .preparar(let t, _)?:
                Button(t) { m.dar(c.paso!, a: c) }.buttonStyle(BotonMini(color: Tono.acento)).help(
                    "Coge la grabación y la pasa a texto en tu Mac, sin gastar cupo"
                ).accessibilityLabel("\(t): \(c.nombre)")
            case .claude(let t)?:
                Button(movil ? "Apuntes" : t) { m.dar(c.paso!, a: c) }.buttonStyle(BotonMini(color: c.estado == .lista ? Tono.acento : nil))
                    .help("Abre Claude con todo lo de esta clase ya puesto").accessibilityLabel("\(t): \(c.nombre)")
            case nil: EmptyView()
            }
        }
        .padding(.vertical, 5).padding(.horizontal, 8).background(
            encima ? Tono.acento.opacity(0.14) : .clear, in: .rect(cornerRadius: Estilo.radio(10))
        )
        .contentShape(.rect)
        .dropDestination(for: URL.self) { u, _ in
            let f = u.filter(\.isFileURL); Task { await m.meter(f, en: c.id) }; return !f.isEmpty
        } isTargeted: { v in
            withAnimation(.snappy) { encima = v }
        }
    }
}

// tus-fotos.swift — en Ajustes, las fotos del mundo Carrete: meterlas (de Fotos, de un fichero o soltándolas), elegir la de hoy o una cada día,
// quitarlas, y compartir el carrete con alguien o abrir el que te hayan pasado.
#if os(macOS)
    import PhotosUI
    import SwiftUI
    import UniformTypeIdentifiers

    extension Carrete {
        static let tipo = UTType(filenameExtension: extensionDeFichero) ?? .json
        /// El estilo con esa foto o, si hay varias y no se dice cuál, una distinta cada día.
        @MainActor static func estilo(_ hoy: Date, _ f: FotoSuya? = nil) -> Estilo {
            if let f { return Estilo(.carrete, foto: f) }
            let l = CuartoOscuro.yo.fotos; return Estilo(.carrete, foto: deHoy(l, hoy), cadaDia: l.count > 1)
        }
    }

    extension Modelo {
        /// El mundo que se pone al tocarlo: Carrete, con sus fotos si ya tiene.
        @MainActor func ponerMundo(_ t: Estilo.Tema) { ponerEstilo(t == .carrete ? Carrete.estilo(ahora) : Estilo(t)) }

        /// Si quiere una distinta cada día, al cambiar de día se pone la que toca.
        @MainActor func ponerFotoDeHoy() {
            guard estilo.cadaDia, let f = Carrete.deHoy(CuartoOscuro.yo.fotos, ahora), f != estilo.foto else { return }
            ponerEstilo(Estilo(.carrete, foto: f, cadaDia: true))
        }

        /// Mete fotos (o un carrete entero que le hayan pasado) y se pone la primera. Dice qué ha pasado.
        @MainActor func meterEnElCarrete(_ l: [Data]) async -> String {
            var nuevas: [FotoSuya] = [], pega = ""
            for d in l {
                do {
                    nuevas += try await Task.detached(priority: .userInitiated) {
                        try d.first == UInt8(ascii: "{") ? Carrete.abreUno(d) : [Carrete.mete(d)]
                    }.value
                } catch { pega = error.localizedDescription }
            }
            CuartoOscuro.yo.otraVez()
            if let f = nuevas.first { ponerEstilo(Carrete.estilo(ahora, estilo.cadaDia ? nil : f)) }
            if !pega.isEmpty { return pega }
            return nuevas.isEmpty ? "" : nuevas.count == 1 ? "Ya está en el carrete." : "\(nuevas.count) fotos en el carrete."
        }
        @MainActor func quitarDelCarrete(_ f: FotoSuya) {
            Carrete.quita(f.id); CuartoOscuro.yo.otraVez()
            let l = CuartoOscuro.yo.fotos
            if estilo.foto == f || estilo.cadaDia {
                ponerEstilo(l.isEmpty ? Estilo(.carrete) : Carrete.estilo(ahora, estilo.cadaDia ? nil : l[0]))
            }
        }
        /// Lo que se suelta o se elige del Finder.
        @MainActor func meterEnElCarrete(_ u: [URL]) async -> String {
            await meterEnElCarrete(
                u.compactMap { f in
                    let entra = f.startAccessingSecurityScopedResource(); defer { if entra { f.stopAccessingSecurityScopedResource() } }
                    return try? Data(contentsOf: f)
                })
        }
    }

    struct TusFotos: View {
        @Environment(Modelo.self) var m
        @State private var deFotos: [PhotosPickerItem] = []
        @State private var eligiendo = false
        @State private var compartiendo = false
        @State private var encima = false
        @State private var metiendo = false
        @State private var dicho = ""
        var body: some View {
            let c = CuartoOscuro.yo
            VStack(alignment: .leading, spacing: 11) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(c.fotos) { f in
                            Marquito(estilo: Estilo(.carrete, foto: f), elegida: m.estilo.foto == f, dice: "Tu foto") {
                                m.ponerEstilo(Carrete.estilo(m.ahora, f))
                            } quitar: {
                                m.quitarDelCarrete(f)
                            }
                        }
                        ForEach(FotoDeSerie.allCases, id: \.self) { s in
                            Marquito(
                                estilo: Estilo(.carrete, s.rawValue), elegida: m.estilo == Estilo(.carrete, s.rawValue),
                                dice: "Variante \(s.rawValue)"
                            ) {
                                m.ponerEstilo(Estilo(.carrete, s.rawValue))
                            }
                        }
                    }.padding(.horizontal, 9).padding(.vertical, 13)
                }
                .background {
                    Tira(eje: .horizontal, paso: 12, hueco: CGSize(width: 6, height: 4.4), margen: 4.2).fill(
                        Pelicula.negro, style: FillStyle(eoFill: true))
                }
                .overlay { if encima { Rectangle().strokeBorder(Tono.acento, style: StrokeStyle(lineWidth: 2, dash: [6, 4])) } }
                let ninguna = c.fotos.isEmpty
                HStack(spacing: 10) {
                    PhotosPicker(selection: $deFotos, maxSelectionCount: Carrete.caben, matching: .images) {
                        Label(ninguna ? "Poner tus fotos…" : "Añadir fotos…", systemImage: "photo.badge.plus")
                    }
                    if metiendo { ProgressView().controlSize(.small) }
                    if c.fotos.count > 1 {
                        Toggle(
                            "Cada día, una",
                            isOn: Binding(
                                get: { m.estilo.cadaDia },
                                set: { m.ponerEstilo($0 ? Carrete.estilo(m.ahora) : Carrete.estilo(m.ahora, m.estilo.foto ?? c.fotos[0])) })
                        ).toggleStyle(.checkbox)
                    }
                    Spacer(minLength: 0)
                    Menu("Más") {
                        Button("Elegir de una carpeta…") { eligiendo = true }
                        Divider()
                        Button("Abrir el carrete de alguien…") { eligiendo = true }
                        Button("Compartir el tuyo…") { compartiendo = true }.disabled(c.fotos.isEmpty)
                    }.fixedSize()
                }
                Text(
                    dicho.isEmpty
                        ? "Suelta aquí las que quieras. Se guarda una copia en tu Mac, sin el sitio ni la fecha en que las hiciste; la tuya no se toca."
                        : dicho
                ).font(.system(size: 11.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .dropDestination(for: URL.self) { u, _ in
                let f = u.filter(\.isFileURL); meter { await m.meterEnElCarrete(f) }; return !f.isEmpty
            } isTargeted: {
                encima = $0
            }
            .fileImporter(isPresented: $eligiendo, allowedContentTypes: [.image, Carrete.tipo], allowsMultipleSelection: true) { r in
                if let u = try? r.get() { meter { await m.meterEnElCarrete(u) } }
            }
            .onChange(of: deFotos) { _, l in
                guard !l.isEmpty else { return }
                deFotos = []
                meter {
                    var d: [Data] = []
                    for x in l { if let y = try? await x.loadTransferable(type: Data.self) { d.append(y) } }
                    return await m.meterEnElCarrete(d)
                }
            }
            .confirmationDialog(
                "¿Compartir \(c.fotos.count == 1 ? "tu foto" : "tus \(c.fotos.count) fotos")?", isPresented: $compartiendo,
                titleVisibility: .visible
            ) {
                Button("Guardar el carrete…") { guardar() }
            } message: {
                Text(
                    "Se hace un fichero con las fotos dentro, y nada más. Quien lo abra en su UrsaOS las verá: mira antes que no haya ninguna que no quieras enseñar."
                )
            }
        }
        private func meter(_ que: @escaping () async -> String) {
            metiendo = true;
            Task {
                dicho = await que(); metiendo = false
            }
        }
        private func guardar() {
            let p = NSSavePanel(); p.nameFieldStringValue = "mi-carrete." + Carrete.extensionDeFichero;
            p.allowedContentTypes = [Carrete.tipo]
            guard p.runModal() == .OK, let u = p.url else { return }
            do {
                try Carrete.paraCompartir(CuartoOscuro.yo.fotos).write(to: u, options: .atomic);
                dicho = "Guardado. Quien lo abra con UrsaOS se lo pone."
            } catch { dicho = error.localizedDescription }
        }
    }

    /// Una foto en la tira. Al pasar por encima de una suya, sale cómo quitarla.
    private struct Marquito: View {
        let estilo: Estilo, elegida: Bool, dice: String, poner: () -> Void
        var quitar: (() -> Void)?
        @State private var encima = false
        init(estilo: Estilo, elegida: Bool, dice: String, poner: @escaping () -> Void, quitar: (() -> Void)? = nil) {
            self.estilo = estilo; self.elegida = elegida; self.dice = dice; self.poner = poner; self.quitar = quitar
        }
        var body: some View {
            Button(action: poner) {
                FotoChica(estilo: estilo).frame(width: 96, height: 64).clipShape(.rect(cornerRadius: 2)).overlay {
                    Rectangle().fill(.black.opacity(elegida || encima ? 0 : 0.25))
                }
            }
            .buttonStyle(.plain).accessibilityLabel(dice).accessibilityAddTraits(elegida ? .isSelected : [])
            .overlay {
                if elegida { Trazo(que: .rodeo, semilla: 5, grosor: 3.2, color: estilo.variante.color.siempre(.dark)).padding(-6) }
            }
            .overlay(alignment: .topTrailing) {
                if let quitar, encima {
                    Button(action: quitar) {
                        Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white).frame(
                            width: 18, height: 18
                        ).background(
                            .black.opacity(0.7), in: .circle)
                    }.buttonStyle(.plain).padding(4).help("Quitarla del carrete").accessibilityLabel("Quitarla del carrete")
                }
            }
            .onHover { encima = $0 }
        }
    }
#endif

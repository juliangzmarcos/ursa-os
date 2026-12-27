// sala.swift — la sala de examen (25 dic 2026): los simulacros que ya están preparados (panel/simulacros.py), hechos como el día de verdad. El tiempo
// del examen sin pausas, el enunciado y nada más; las soluciones no se abren hasta que entrega. Luego se corrige, apunta la nota y lo que ha
// fallado, y con eso Claude le dice qué repasar. Hacerlo no gasta cupo.
import SwiftUI
#if os(macOS)
    import PDFKit

    /// El que está haciendo. Aguanta aunque se cierre la app: el tiempo, como en un examen, sigue corriendo.
    struct Examinandose: Codable, Equatable {
        let id: String, asig: String, nombre: String, inicio: Date, minutos: Int
        var fin: Date? = nil  // cuándo entregó: desde ahí, falta corregirlo
        var dicho: Int? = nil  // el último «quedan…» que se ha avisado
        var tope: Date { inicio.addingTimeInterval(Double(minutos) * 60) }
        func quedan(_ t: Date) -> Int { max(0, Int((tope.timeIntervalSince(t) / 60).rounded(.up))) }
        func lleva(_ t: Date) -> Int { min(minutos, max(0, Int((fin ?? t).timeIntervalSince(inicio) / 60))) }
        static let avisos = [60, 30, 10]
        /// Qué «quedan…» toca decir ahora. Los que ya no vienen a cuento (el Mac ha estado cerrado) no se dicen.
        func avisa(_ t: Date) -> Int? {
            let q = quedan(t); return Self.avisos.last { q <= $0 && q > $0 - 5 && $0 < minutos && $0 < (dicho ?? .max) }
        }
        static func guardado() -> Examinandose? {
            UserDefaults.standard.data(forKey: "sala").flatMap { try? JSONDecoder().decode(Examinandose.self, from: $0) }
        }
        static func guardar(_ e: Examinandose?) { UserDefaults.standard.set(e.flatMap { try? JSONEncoder().encode($0) }, forKey: "sala") }
    }

    /// Lo que salió, para verlo en su asignatura.
    struct NotaDeSimulacro: Equatable {
        let id: String, dia: String, nota: Double, sobre: Int, minutos: Int, fallos: String
        var frase: String { "\(Texto.coma(nota)) de \(sobre)" }
        static func todas() -> [NotaDeSimulacro] {
            J.fichero(Rutas.simulacros).l.map {
                NotaDeSimulacro(
                    id: $0["id"].s, dia: $0["dia"].s, nota: $0["nota"].d ?? 0, sobre: $0["sobre"].n, minutos: $0["minutos"].n,
                    fallos: $0["fallos"].s)
            }
        }
        static func de(_ id: String) -> NotaDeSimulacro? { todas().last { $0.id == id } }
        /// «6,5» o «6.5». nil si no es una nota posible.
        static func lee(_ s: String, sobre: Int) -> Double? {
            Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")).flatMap {
                $0 >= 0 && $0 <= Double(sobre) ? $0 : nil
            }
        }
        func guardar() {
            let ya = J.fichero(Rutas.simulacros).l.filter { !($0["id"].s == id && $0["dia"].s == dia) }.compactMap {
                $0.v as? [String: Any]
            }
            if let d = try? JSONSerialization.data(
                withJSONObject: ya + [
                    ["id": id, "dia": dia, "nota": nota, "sobre": sobre, "minutos": minutos, "fallos": fallos] as [String: Any]
                ], options: [.prettyPrinted, .sortedKeys])
            {
                try? d.write(to: URL(fileURLWithPath: Rutas.simulacros), options: .atomic)
            }
        }
        func paraClaude(_ s: Simulacro) -> String {
            "He hecho el simulacro de \(s.nombre) en la sala de examen: \(Fechas.duracion(max(1, minutos))) de \(Fechas.duracion(s.minutos)). Me ha salido un \(frase)."
                + (fallos.isEmpty
                    ? " Aún no sé bien en qué he fallado: pídeme la foto y míralo conmigo." : " He fallado en: \(fallos.prefix(1500)).")
                + " El enunciado está en \(s.enunciado)" + (s.soluciones.isEmpty ? "." : " y las soluciones en \(s.soluciones).")
                + " Apúntalo en su plan y en estudio.md, y dime en corto qué repaso antes del examen, empezando por lo que más puntos me da."
        }
    }

    extension Modelo {
        /// El que hay preparado de esa asignatura y aún no ha hecho.
        func simulacro(_ asig: String) -> Simulacro? { dia.camino.simulacros.first { $0.asig == asig && !$0.hecho } }
        func abrirSala(_ s: Simulacro) { aLaVista?(); withAnimation(.smooth(duration: 0.35)) { sala = s } }
        private func poner(_ e: Examinandose?) {
            enExamen = e; Examinandose.guardar(e)
            if let e, e.fin == nil {
                if enVela == nil {
                    enVela = ProcessInfo.processInfo.beginActivity(
                        options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Simulacro de examen")
                }
            } else if let v = enVela {
                ProcessInfo.processInfo.endActivity(v); enVela = nil
            }
        }
        func empezarExamen(_ s: Simulacro) {
            if reloj != nil { pararReloj() }
            hoja = nil; seguir = nil; ahora = Date()
            poner(Examinandose(id: s.id, asig: s.asig, nombre: s.nombre, inicio: ahora, minutos: s.minutos))
        }
        /// Entrega, o se acaba el tiempo. Lo que ha durado cuenta como estudio de hoy.
        func entregar() {
            guard var e = enExamen, e.fin == nil else { return }
            ahora = Date(); e.fin = min(ahora, e.tope); contar(e); poner(e)
        }
        /// Hoy no: se cuenta el rato y queda por hacer.
        func dejarExamen() { ahora = Date(); if let e = enExamen, e.fin == nil { contar(e) }; poner(nil) }
        private func contar(_ e: Examinandose) {
            Reloj.apunta(
                Reloj(fase: .estudio, inicio: e.inicio, minutos: e.minutos, que: "Simulacro de \(e.nombre)", conClaude: 0), e.lleva(ahora))
            enPapel = Reloj.hoy(ahora); ultimoPapel = Reloj.ultimo(ahora)
        }
        @MainActor func corregido(_ s: Simulacro, nota: Double, fallos: String) -> NotaDeSimulacro {
            let n = NotaDeSimulacro(
                id: s.id, dia: Fechas.iso(enExamen?.inicio ?? ahora), nota: nota, sobre: s.sobre, minutos: enExamen?.lleva(ahora) ?? 0,
                fallos: fallos.trimmingCharacters(in: .whitespacesAndNewlines))
            n.guardar(); poner(nil)
            if let b = dia.camino.bloques.first(where: { $0.id == s.bloque && !$0.hecho }) { Task { await marcar(b, true) } }
            return n
        }
        /// Cada 20 s, con lo demás: lo que queda, y el final.
        func mirarExamen() {
            guard var e = enExamen, e.fin == nil else { return }
            if enVela == nil { poner(e) }  // la app se ha vuelto a abrir a medias
            if ahora >= e.tope {
                let tarde = ahora.timeIntervalSince(e.tope) > 900
                entregar(); if !tarde { alAcabar?("✋ Se acabó el tiempo", "Boli fuera. Descansa un cuarto de hora y luego lo corriges.") }
            } else if let q = e.avisa(ahora) {
                e.dicho = q; poner(e);
                alAcabar?(
                    "Quedan \(q) minutos",
                    q == 10 ? "Lo que no esté, déjalo planteado: eso también puntúa." : "Vas por el simulacro de \(e.nombre).")
            }
        }
    }

    struct SalaDeExamen: View {
        @Environment(Modelo.self) var m
        let s: Simulacro
        @AppStorage("salaEnPapel") private var enPapel = false
        @State private var listo: Set<Int> = []
        @State private var nota = ""
        @State private var fallos = ""
        @State private var seguro = false
        @State private var dejarlo = false
        @State private var verSoluciones = false
        enum Fase { case preparar, examen, corregir }
        private var suyo: Examinandose? { m.enExamen.flatMap { $0.id == s.id ? $0 : nil } }
        var fase: Fase { suyo.map { $0.fin == nil ? .examen : .corregir } ?? .preparar }
        static func ruta(_ r: String) -> URL { URL(fileURLWithPath: r.hasPrefix("/") ? r : Claude.dev + "/" + r) }

        var body: some View {
            let papel = fase == .examen && !enPapel ? s.enunciado : fase == .corregir && verSoluciones ? s.soluciones : ""
            HStack(spacing: 0) {
                if !papel.isEmpty {
                    Papel(url: Self.ruta(papel)).id(papel).clipShape(.rect(cornerRadius: Estilo.radio(12))).padding(
                        [.leading, .vertical], 20
                    ).frame(
                        minWidth: 380, maxWidth: .infinity
                    ).transition(.opacity)
                }
                GeometryReader { g in
                    ScrollView {
                        VStack(spacing: 20) {
                            switch fase {
                            case .preparar: preparar
                            case .examen: examen
                            case .corregir: corregir
                            }
                        }
                        .padding(.horizontal, papel.isEmpty ? 40 : 26).padding(.vertical, 60).frame(maxWidth: 620).frame(
                            maxWidth: .infinity, minHeight: g.size.height)
                    }
                    .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
                }
                .frame(width: papel.isEmpty ? nil : 350)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(.white).background {
                FondoDelRincon(fase: fase == .corregir ? .descanso : .preparar, ahora: m.ahora).ignoresSafeArea()
            }
            .overlay(alignment: .topTrailing) { arriba.padding(18) }
            .environment(\.colorScheme, .dark).animation(.smooth, value: fase).animation(.smooth, value: enPapel).animation(
                .smooth, value: verSoluciones
            )
            .onExitCommand { salir() }
        }
        private func salir() { withAnimation(.smooth(duration: 0.25)) { m.sala = nil } }
        private var arriba: some View {
            HStack(spacing: 8) {
                Button {
                    NSApp.keyWindow?.toggleFullScreen(nil)
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 12, weight: .bold)).frame(
                        width: 32, height: 32
                    ).background(.white.opacity(0.14), in: Pastilla()).contentShape(.rect)
                }
                .buttonStyle(.plain).foregroundStyle(.white.opacity(0.85)).help("Pantalla completa").accessibilityLabel("Pantalla completa")
                BotonCerrar { salir() }.help(fase == .examen ? "Cerrar (esc). El tiempo sigue" : "Cerrar (esc)")
            }
        }
        private func titulo(_ t: String, _ sub: String) -> some View {
            VStack(spacing: 6) {
                Text(t).font(.system(size: 27, weight: .bold)).multilineTextAlignment(.center)
                Text(sub).font(.system(size: 16)).foregroundStyle(.white.opacity(0.75)).multilineTextAlignment(.center)
            }
            .fixedSize(horizontal: false, vertical: true)
        }

        // ---------------------------------------------------------------- antes
        var cosas: [String] {
            [
                "✏️ Folios, boli y agua en la mesa",
                s.conApuntes ? "📚 Tus apuntes impresos, y nada más" : "📚 Apuntes guardados: hoy, de memoria",
                "📵 El móvil, en otra habitación", "🚪 Avisa en casa: \(Fechas.duracion(s.minutos)) sin interrupciones",
            ]
        }
        @ViewBuilder private var preparar: some View {
            let dias = s.fecha.map { Fechas.dias(de: m.ahora, a: $0) } ?? 0
            titulo("Simulacro de \(s.nombre)", "\(Fechas.duracion(s.minutos)) seguidas, como el de verdad")
            if dias > 0, let f = s.fecha {
                Text("Está puesto para el \(Fechas.corta(f)). Solo se estrena una vez.").font(.callout).multilineTextAlignment(.center)
                    .padding(14).frame(maxWidth: .infinity).background(.white.opacity(0.08), in: .rect(cornerRadius: Estilo.radio(14)))
            }
            VStack(spacing: 8) {
                ForEach(Array(cosas.enumerated()), id: \.offset) { i, c in
                    let si = listo.contains(i), (simbolo, dice) = Dibujo.partir(c)
                    Button {
                        if si { listo.remove(i) } else { listo.insert(i) }
                    } label: {
                        HStack {
                            if let simbolo { Mundos.yo.icono(simbolo, .white, 28).opacity(si ? 0.4 : 0.85).accessibilityHidden(true) }
                            Text(dice).strikethrough(si, color: .white.opacity(0.5)).opacity(si ? 0.6 : 1)
                            Spacer(minLength: 8)
                            Image(systemName: si ? "checkmark.circle.fill" : "circle").foregroundStyle(
                                si ? Tono.personal : .white.opacity(0.5))
                        }
                        .font(.system(size: 15, weight: .medium)).padding(.horizontal, 16).frame(minHeight: 44).background(
                            .white.opacity(0.08), in: .rect(cornerRadius: Estilo.radio(12))
                        ).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityLabel(dice).accessibilityAddTraits(si ? .isSelected : [])
                }
            }
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    opcion("🖥️ Leerlo aquí", !enPapel) { enPapel = false }; opcion("📄 Lo tengo en papel", enPapel) { enPapel = true }
                }
                if enPapel, s.enunciado.hasSuffix(".pdf") {
                    Button("Imprimirlo sin verlo…") { Papel.imprimir(Self.ruta(s.enunciado)) }.buttonStyle(.plain).font(
                        .callout.weight(.semibold)
                    ).foregroundStyle(.white.opacity(0.8)).padding(.top, 4)
                }
            }
            let esta = enPapel || FileManager.default.isReadableFile(atPath: Self.ruta(s.enunciado).path)
            if !esta {
                Text("No encuentro el enunciado. Si lo tienes en papel, dímelo arriba.").font(.callout.weight(.semibold)).foregroundStyle(
                    Color(0xffb35c, 0xffb35c))
            }
            Button("Empezar") { m.empezarExamen(s) }.buttonStyle(BotonNoche(fuerte: true)).keyboardShortcut(.defaultAction).disabled(!esta)
                .opacity(esta ? 1 : 0.5)
            Text("Sin pausas. Las soluciones no se abren hasta que entregues.").font(.callout).foregroundStyle(.white.opacity(0.65))
                .multilineTextAlignment(.center)
        }
        private func opcion(_ t: String, _ si: Bool, _ f: @escaping () -> Void) -> some View {
            Button(con: t, action: f).buttonStyle(.plain).font(.system(size: 14, weight: .semibold)).padding(.horizontal, 16).frame(
                height: 38
            )
            .background(.white.opacity(si ? 0.24 : 0.08), in: Pastilla()).accessibilityAddTraits(si ? .isSelected : [])
        }

        // ---------------------------------------------------------------- durante
        @ViewBuilder private var examen: some View {
            if let e = suyo {
                let q = e.quedan(m.ahora), lleva = e.lleva(m.ahora)
                Text("Simulacro de \(s.nombre)").font(.system(size: 17, weight: .semibold)).multilineTextAlignment(.center)
                VStack(spacing: 2) {
                    Text(q >= 60 ? "\(q / 60):" + String(format: "%02d", q % 60) : "\(q)").font(
                        .system(size: 76, weight: .bold, design: .rounded).monospacedDigit()
                    ).contentTransition(.numericText(countsDown: true)).animation(.snappy, value: q)
                    Text((q >= 60 ? "horas" : q == 1 ? "minuto" : "minutos") + " · hasta las \(Fechas.hora(e.tope))").font(
                        .system(size: 16, weight: .medium)
                    ).foregroundStyle(.white.opacity(0.75))
                }
                .accessibilityElement(children: .combine)
                Barrita(trozos: [(Double(lleva) / Double(max(1, e.minutos)), q <= 10 ? Tono.examen : Color(0xffb35c, 0xffb35c))]).frame(
                    maxWidth: 320)
                if let i = s.ahora(lleva) { ritmo(i) }
                Text("Si te atascas cinco minutos, deja hueco y sigue. Nada en blanco: el planteamiento también puntúa.").font(.callout)
                    .foregroundStyle(.white.opacity(0.65)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Button("He terminado") { seguro = true }.buttonStyle(BotonNoche(fuerte: true))
                    .confirmationDialog(q > 5 ? "Te quedan \(Fechas.duracion(q)). ¿Lo has repasado?" : "¿Entregas?", isPresented: $seguro) {
                        Button("Entregar") { m.entregar() }; Button("Sigo un poco", role: .cancel) {}
                    }
                HStack(spacing: 10) {
                    Button(enPapel ? "Ver el enunciado" : "Lo tengo en papel") { enPapel.toggle() }.buttonStyle(BotonNoche())
                    Button("Dejarlo") { dejarlo = true }.buttonStyle(BotonNoche())
                        .confirmationDialog("¿Lo dejas para otro día?", isPresented: $dejarlo) {
                            Button("Dejarlo") {
                                m.dejarExamen(); salir()
                            }; Button("Seguir", role: .cancel) {}
                        } message: {
                            Text("El rato cuenta igual, y el simulacro sigue pendiente.")
                        }
                }
            }
        }
        /// Por dónde tocaría ir. Es una guía: puede empezar por lo que quiera.
        private func ritmo(_ i: Int) -> some View {
            VStack(spacing: 8) {
                HStack(spacing: 5) {
                    ForEach(Array(s.ritmo.enumerated()), id: \.offset) { k, p in
                        Text(p.nombre).font(.system(size: 11.5, weight: .semibold)).lineLimit(1).fixedSize().padding(.horizontal, 7).frame(
                            height: 24
                        ).background(.white.opacity(k == i ? 0.3 : k < i ? 0.14 : 0.06), in: Pastilla()).opacity(k < i ? 0.6 : 1)
                    }
                }
                Text("A buen ritmo, ahora irías por \(s.ritmo[i].nombre)").font(.callout).foregroundStyle(.white.opacity(0.75))
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("A buen ritmo, ahora irías por \(s.ritmo[i].nombre)")
        }

        // ---------------------------------------------------------------- después
        @ViewBuilder private var corregir: some View {
            if let e = suyo {
                let n = NotaDeSimulacro.lee(nota, sobre: s.sobre)
                titulo(
                    "¡Hecho!",
                    "\(Fechas.duracion(max(1, e.lleva(m.ahora)))) de \(Fechas.duracion(e.minutos)). Descansa un cuarto de hora y lo corriges."
                )
                if !s.soluciones.isEmpty {
                    Button(verSoluciones ? "Ocultar las soluciones" : "Abrir las soluciones") { verSoluciones.toggle() }.buttonStyle(
                        BotonNoche(fuerte: nota.isEmpty))
                }
                HStack(spacing: 10) {
                    Text("Me ha salido un");
                    TextField("", text: $nota, prompt: Text("?").foregroundStyle(.white.opacity(0.4))).textFieldStyle(.plain)
                        .multilineTextAlignment(.center).frame(width: 58, height: 38).background(
                            .white.opacity(0.12), in: .rect(cornerRadius: Estilo.radio(10))
                        ).accessibilityLabel("Nota")
                    Text("de \(s.sobre)")
                }
                .font(.system(size: 17, weight: .semibold))
                ZStack(alignment: .topLeading) {
                    if fallos.isEmpty {
                        Text(
                            "¿Qué te ha fallado? Con dos palabras vale:\n"
                                + (s.ritmo.isEmpty
                                    ? "la 12, la 25 y casi todo lo del último tema…"
                                    : "\(s.ritmo[0].nombre) un signo, \(s.ritmo[1].nombre) no me dio tiempo…")
                        ).foregroundStyle(.white.opacity(0.35)).padding(.leading, 5).allowsHitTesting(false)
                    }
                    TextEditor(text: $fallos).scrollContentBackground(.hidden).accessibilityLabel("Qué te ha fallado")
                }
                .font(.system(size: 15)).frame(height: 110).padding(14).background(
                    .white.opacity(0.1), in: .rect(cornerRadius: Estilo.radio(14)))
                VStack(spacing: 10) {
                    Button("Repasar los fallos con Claude ›") {
                        if let n {
                            let x = m.corregido(s, nota: n, fallos: fallos); salir(); Claude.abrir(Persona.yo.estudios, x.paraClaude(s))
                        }
                    }.buttonStyle(BotonNoche(fuerte: n != nil)).disabled(n == nil).opacity(n == nil ? 0.5 : 1)
                    HStack(spacing: 10) {
                        Button("Solo guardarlo") { if let n { _ = m.corregido(s, nota: n, fallos: fallos); salir() } }.buttonStyle(
                            BotonNoche()
                        ).disabled(n == nil).opacity(n == nil ? 0.5 : 1)
                        Button("Lo corrijo luego") { salir() }.buttonStyle(BotonNoche())
                    }
                }
                Text(
                    n == nil && !nota.isEmpty
                        ? "La nota tiene que ir de 0 a \(s.sobre)." : "Salga lo que salga, sirve: ahora sabes qué repasar."
                ).font(.callout).foregroundStyle(.white.opacity(0.65)).multilineTextAlignment(.center)
            }
        }
    }

    /// El enunciado o las soluciones. Solo se carga cuando toca.
    struct Papel: View {
        let url: URL
        var body: some View {
            if !FileManager.default.isReadableFile(atPath: url.path) {
                ContentUnavailableView(
                    "No lo encuentro", systemImage: "doc.questionmark", description: Text("Debería estar en \(url.path)")
                ).foregroundStyle(.black).background(.white)
            } else if url.pathExtension.lowercased() == "pdf" {
                DePDF(url: url).accessibilityLabel(url.lastPathComponent)
            } else {
                ScrollView {
                    Text((try? String(contentsOf: url, encoding: .utf8)) ?? "No encuentro el fichero.").font(
                        .system(size: 14, design: .monospaced)
                    ).textSelection(.enabled).padding(24).frame(maxWidth: .infinity, alignment: .leading)
                }
                .foregroundStyle(.black).background(.white)
            }
        }
        private struct DePDF: NSViewRepresentable {
            let url: URL
            func makeNSView(context: Context) -> PDFView {
                let v = PDFView(); v.autoScales = true; v.displayMode = .singlePageContinuous; v.backgroundColor = .white;
                v.document = PDFDocument(url: url); return v
            }
            func updateNSView(_ v: PDFView, context: Context) {}
        }
        /// A la impresora sin enseñarlo: ni la ventana de imprimir lleva la vista previa.
        static func imprimir(_ u: URL) {
            guard let d = PDFDocument(url: u), let o = d.printOperation(for: .shared, scalingMode: .pageScaleDownToFit, autoRotate: true)
            else { return }
            o.printPanel.options.remove(.showsPreview); o.printPanel.options.insert([.showsCopies, .showsPaperSize]);
            o.showsProgressPanel = true
            if let v = NSApp.keyWindow { o.runModal(for: v, delegate: nil, didRun: nil, contextInfo: nil) } else { o.run() }
        }
    }
#endif

/// En la página de su asignatura: cuándo toca, o cómo salió.
struct TarjetaSimulacro: View {
    @Environment(Modelo.self) var m
    let s: Simulacro
    var body: some View {
        Tarjeta(titulo: "Simulacro", nota: s.fecha.map { Fechas.corta($0) + (s.hora.isEmpty ? "" : ", \(s.hora)") } ?? "") {
            #if os(macOS)
                let n = NotaDeSimulacro.de(s.id)
                if let e = m.enExamen, e.id == s.id {
                    EnLaSala(e: e, s: s)
                } else if let n {
                    HStack(alignment: .center, spacing: 14) {
                        Text(Texto.coma(n.nota)).font(.system(size: 30, weight: .bold).monospacedDigit());
                        Text("de \(n.sobre)").foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Button("Repasar los fallos ›") { Claude.abrir(Persona.yo.estudios, n.paraClaude(s)) }.buttonStyle(
                            BotonMini(color: Tono.acento))
                    }
                    if !n.fallos.isEmpty { Text(n.fallos).font(.callout).foregroundStyle(.secondary).lineLimit(3) }
                } else if s.hecho {
                    Text("Hecho ✓").foregroundStyle(.secondary)
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        explica; Spacer(minLength: 8);
                        Button("Entrar en la sala") { m.abrirSala(s) }.buttonStyle(
                            BotonMini(color: s.fecha.map { Fechas.dias(de: m.ahora, a: $0) <= 0 } == true ? Tono.acento : nil))
                    }
                }
            #else
                if s.hecho { Text("Hecho ✓").foregroundStyle(.secondary) } else { explica }
            #endif
        }
    }
    private var explica: some View {
        Text("Ya está preparado: \(Fechas.duracion(s.minutos)), como el de verdad. No mires dentro hasta ese día").font(.callout)
            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

#if os(macOS)
    /// El que está en marcha, para volver a él desde cualquier parte.
    struct EnLaSala: View {
        @Environment(Modelo.self) var m
        let e: Examinandose, s: Simulacro?
        var body: some View {
            HStack(alignment: .center, spacing: 14) {
                Anillo(valor: Double(e.lleva(m.ahora)) / Double(max(1, e.minutos)), color: Tono.examen, grosor: 7) {
                    Image(systemName: e.fin == nil ? "pencil.and.scribble" : "checkmark").font(.title3.weight(.semibold)).foregroundStyle(
                        Tono.examen)
                }.frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Simulacro de \(e.nombre)").fontWeight(.semibold)
                    Text(e.fin == nil ? "Te quedan \(Fechas.duracion(e.quedan(m.ahora)))" : "Hecho. Falta corregirlo").font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            HStack {
                if let s {
                    Button(e.fin == nil ? "Volver a la sala" : "Corregirlo ›") { m.abrirSala(s) }.buttonStyle(BotonPanel(fuerte: true))
                } else {
                    Button("Quitarlo") { m.dejarExamen() }.buttonStyle(BotonPanel())
                }  // el plan ya no lo tiene
            }
        }
    }
#endif

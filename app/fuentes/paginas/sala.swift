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
        var frase: String { "\(Texto.coma(nota)) out of \(sobre)" }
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
            "I’ve done the \(s.nombre) mock exam in the exam room: \(Fechas.duracion(max(1, minutos))) of \(Fechas.duracion(s.minutos)). I got \(frase)."
                + (fallos.isEmpty
                    ? " I’m not sure yet what I got wrong: ask me for the photo and go through it with me." : " I got these wrong: \(fallos.prefix(1500)).")
                + " The paper is in \(s.enunciado)" + (s.soluciones.isEmpty ? "." : " and the solutions in \(s.soluciones).")
                + " Note it in its plan and in estudio.md, and tell me briefly what to review before the exam, starting with what earns me the most marks."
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
                        options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Mock exam")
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
                Reloj(fase: .estudio, inicio: e.inicio, minutos: e.minutos, que: "Mock exam: \(e.nombre)", conClaude: 0), e.lleva(ahora))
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
                entregar(); if !tarde { alAcabar?("✋ Time’s up", "Pen down. Take a quarter of an hour off, then mark it.") }
            } else if let q = e.avisa(ahora) {
                e.dicho = q; poner(e);
                alAcabar?(
                    "\(q) minutes left",
                    q == 10 ? "Anything unfinished, at least set it up: that scores too." : "You’re in the \(e.nombre) mock exam.")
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
                .buttonStyle(.plain).foregroundStyle(.white.opacity(0.85)).help("Full screen").accessibilityLabel("Full screen")
                BotonCerrar { salir() }.help(fase == .examen ? "Close (esc). The clock keeps going" : "Close (esc)")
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
                "✏️ Paper, pen and water on the desk",
                s.conApuntes ? "📚 Your printed notes, and nothing else" : "📚 Notes away: today it’s from memory",
                "📵 Your phone, in another room", "🚪 Tell people at home: \(Fechas.duracion(s.minutos)) with no interruptions",
            ]
        }
        @ViewBuilder private var preparar: some View {
            let dias = s.fecha.map { Fechas.dias(de: m.ahora, a: $0) } ?? 0
            titulo("\(s.nombre) mock exam", "\(Fechas.duracion(s.minutos)) straight, like the real one")
            if dias > 0, let f = s.fecha {
                Text("It’s planned for \(Fechas.corta(f)). You only get to see it fresh once.").font(.callout).multilineTextAlignment(.center)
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
                    opcion("🖥️ Read it here", !enPapel) { enPapel = false }; opcion("📄 I have it on paper", enPapel) { enPapel = true }
                }
                if enPapel, s.enunciado.hasSuffix(".pdf") {
                    Button("Print it without looking…") { Papel.imprimir(Self.ruta(s.enunciado)) }.buttonStyle(.plain).font(
                        .callout.weight(.semibold)
                    ).foregroundStyle(.white.opacity(0.8)).padding(.top, 4)
                }
            }
            let esta = enPapel || FileManager.default.isReadableFile(atPath: Self.ruta(s.enunciado).path)
            if !esta {
                Text("I can’t find the paper. If you have it printed, tell me above.").font(.callout.weight(.semibold)).foregroundStyle(
                    Color(0xffb35c, 0xffb35c))
            }
            Button("Start") { m.empezarExamen(s) }.buttonStyle(BotonNoche(fuerte: true)).keyboardShortcut(.defaultAction).disabled(!esta)
                .opacity(esta ? 1 : 0.5)
            Text("No pauses. The solutions stay closed until you hand it in.").font(.callout).foregroundStyle(.white.opacity(0.65))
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
                Text("\(s.nombre) mock exam").font(.system(size: 17, weight: .semibold)).multilineTextAlignment(.center)
                VStack(spacing: 2) {
                    Text(q >= 60 ? "\(q / 60):" + String(format: "%02d", q % 60) : "\(q)").font(
                        .system(size: 76, weight: .bold, design: .rounded).monospacedDigit()
                    ).contentTransition(.numericText(countsDown: true)).animation(.snappy, value: q)
                    Text((q >= 60 ? "hours" : q == 1 ? "minute" : "minutos") + " · until \(Fechas.hora(e.tope))").font(
                        .system(size: 16, weight: .medium)
                    ).foregroundStyle(.white.opacity(0.75))
                }
                .accessibilityElement(children: .combine)
                Barrita(trozos: [(Double(lleva) / Double(max(1, e.minutos)), q <= 10 ? Tono.examen : Color(0xffb35c, 0xffb35c))]).frame(
                    maxWidth: 320)
                if let i = s.ahora(lleva) { ritmo(i) }
                Text("If you’re stuck for five minutes, leave a gap and move on. Leave nothing blank: setting it up scores too.").font(.callout)
                    .foregroundStyle(.white.opacity(0.65)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Button("I’ve finished") { seguro = true }.buttonStyle(BotonNoche(fuerte: true))
                    .confirmationDialog(q > 5 ? "You have \(Fechas.duracion(q)) left. Have you checked it?" : "Hand it in?", isPresented: $seguro) {
                        Button("Hand it in") { m.entregar() }; Button("A bit longer", role: .cancel) {}
                    }
                HStack(spacing: 10) {
                    Button(enPapel ? "See the paper" : "I have it on paper") { enPapel.toggle() }.buttonStyle(BotonNoche())
                    Button("Leave it") { dejarlo = true }.buttonStyle(BotonNoche())
                        .confirmationDialog("Leave it for another day?", isPresented: $dejarlo) {
                            Button("Leave it") {
                                m.dejarExamen(); salir()
                            }; Button("Carry on", role: .cancel) {}
                        } message: {
                            Text("The time still counts, and the mock exam stays pending.")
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
                Text("At a good pace, you’d be on \(s.ritmo[i].nombre) now").font(.callout).foregroundStyle(.white.opacity(0.75))
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("At a good pace, you’d be on \(s.ritmo[i].nombre) now")
        }

        // ---------------------------------------------------------------- después
        @ViewBuilder private var corregir: some View {
            if let e = suyo {
                let n = NotaDeSimulacro.lee(nota, sobre: s.sobre)
                titulo(
                    "Done!",
                    "\(Fechas.duracion(max(1, e.lleva(m.ahora)))) of \(Fechas.duracion(e.minutos)). Take a quarter of an hour off, then mark it."
                )
                if !s.soluciones.isEmpty {
                    Button(verSoluciones ? "Hide the solutions" : "Open the solutions") { verSoluciones.toggle() }.buttonStyle(
                        BotonNoche(fuerte: nota.isEmpty))
                }
                HStack(spacing: 10) {
                    Text("I got");
                    TextField("", text: $nota, prompt: Text("?").foregroundStyle(.white.opacity(0.4))).textFieldStyle(.plain)
                        .multilineTextAlignment(.center).frame(width: 58, height: 38).background(
                            .white.opacity(0.12), in: .rect(cornerRadius: Estilo.radio(10))
                        ).accessibilityLabel("Mark")
                    Text("out of \(s.sobre)")
                }
                .font(.system(size: 17, weight: .semibold))
                ZStack(alignment: .topLeading) {
                    if fallos.isEmpty {
                        Text(
                            "What went wrong? A couple of words is enough:\n"
                                + (s.ritmo.isEmpty
                                    ? "question 12, question 25 and most of the last topic…"
                                    : "\(s.ritmo[0].nombre) a sign, \(s.ritmo[1].nombre) ran out of time…")
                        ).foregroundStyle(.white.opacity(0.35)).padding(.leading, 5).allowsHitTesting(false)
                    }
                    TextEditor(text: $fallos).scrollContentBackground(.hidden).accessibilityLabel("What went wrong")
                }
                .font(.system(size: 15)).frame(height: 110).padding(14).background(
                    .white.opacity(0.1), in: .rect(cornerRadius: Estilo.radio(14)))
                VStack(spacing: 10) {
                    Button("Review the mistakes with Claude ›") {
                        if let n {
                            let x = m.corregido(s, nota: n, fallos: fallos); salir(); Claude.abrir(Persona.yo.estudios, x.paraClaude(s))
                        }
                    }.buttonStyle(BotonNoche(fuerte: n != nil)).disabled(n == nil).opacity(n == nil ? 0.5 : 1)
                    HStack(spacing: 10) {
                        Button("Just save it") { if let n { _ = m.corregido(s, nota: n, fallos: fallos); salir() } }.buttonStyle(
                            BotonNoche()
                        ).disabled(n == nil).opacity(n == nil ? 0.5 : 1)
                        Button("I’ll mark it later") { salir() }.buttonStyle(BotonNoche())
                    }
                }
                Text(
                    n == nil && !nota.isEmpty
                        ? "The mark has to be between 0 and \(s.sobre)." : "Whatever you get, it helps: now you know what to review."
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
                    "I can’t find it", systemImage: "doc.questionmark", description: Text("It should be in \(url.path)")
                ).foregroundStyle(.black).background(.white)
            } else if url.pathExtension.lowercased() == "pdf" {
                DePDF(url: url).accessibilityLabel(url.lastPathComponent)
            } else {
                ScrollView {
                    Text((try? String(contentsOf: url, encoding: .utf8)) ?? "I can’t find the file.").font(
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
        Tarjeta(titulo: "Mock exam", nota: s.fecha.map { Fechas.corta($0) + (s.hora.isEmpty ? "" : ", \(s.hora)") } ?? "") {
            #if os(macOS)
                let n = NotaDeSimulacro.de(s.id)
                if let e = m.enExamen, e.id == s.id {
                    EnLaSala(e: e, s: s)
                } else if let n {
                    HStack(alignment: .center, spacing: 14) {
                        Text(Texto.coma(n.nota)).font(.system(size: 30, weight: .bold).monospacedDigit());
                        Text("out of \(n.sobre)").foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Button("Review the mistakes ›") { Claude.abrir(Persona.yo.estudios, n.paraClaude(s)) }.buttonStyle(
                            BotonMini(color: Tono.acento))
                    }
                    if !n.fallos.isEmpty { Text(n.fallos).font(.callout).foregroundStyle(.secondary).lineLimit(3) }
                } else if s.hecho {
                    Text("Done ✓").foregroundStyle(.secondary)
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        explica; Spacer(minLength: 8);
                        Button("Enter the room") { m.abrirSala(s) }.buttonStyle(
                            BotonMini(color: s.fecha.map { Fechas.dias(de: m.ahora, a: $0) <= 0 } == true ? Tono.acento : nil))
                    }
                }
            #else
                if s.hecho { Text("Done ✓").foregroundStyle(.secondary) } else { explica }
            #endif
        }
    }
    private var explica: some View {
        Text("It’s ready: \(Fechas.duracion(s.minutos)), like the real one. Don’t look inside until that day").font(.callout)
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
                    Text("Mock exam: \(e.nombre)").fontWeight(.semibold)
                    Text(e.fin == nil ? "\(Fechas.duracion(e.quedan(m.ahora))) left" : "Done. Still to be marked").font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            HStack {
                if let s {
                    Button(e.fin == nil ? "Back to the room" : "Mark it ›") { m.abrirSala(s) }.buttonStyle(BotonPanel(fuerte: true))
                } else {
                    Button("Remove it") { m.dejarExamen() }.buttonStyle(BotonPanel())
                }  // el plan ya no lo tiene
            }
        }
    }
#endif

// rincon.swift — el rincón de estudio (24 dic 2026): para estudiar en papel con su método. Dices qué vas a poder explicar, 50 minutos sin
// nada más en pantalla, 10 de descanso y, al volver, cómo ha ido, para seguirlo con Claude si quieres. En las de hacer ejercicios, qué te ha
// salido y dónde te has atascado: una fórmula suelta se olvida, y usándola se queda (26 dic). En las demás, una hoja en blanco: contarlo sin
// mirar. El reloj es el de siempre (reloj.swift).
#if os(macOS)
    import SwiftUI

    /// Lo que queda por recordar de un rato que acaba de terminar.
    struct Hoja: Equatable {
        let que: String, asig: String, bloque: String, objetivo: String, id = UUID().uuidString
        init(_ r: Reloj) { que = r.que; asig = r.asig ?? ""; bloque = r.bloque ?? ""; objetivo = r.objetivo ?? "" }

        /// Las que se aprenden haciendo ejercicios: matemáticas, ciencias y programar.
        static func deEjercicios(_ asig: String) -> Bool {
            asig.range(
                of:
                    "algebra|calcul|math|statist|probab|physic|mechanic|optic|thermo|circuit|electr|chemi|discrete|logic|engineer"
                    + "|program|software|coding|algorithm|comput", options: [.regularExpression, .caseInsensitive]) != nil
        }
        /// Lo que se le pide, según la asignatura.
        static func pide(_ asig: String) -> (titulo: String, frase: String, ejemplo: String) {
            deEjercicios(asig)
                ? ("How did it go?", "What worked out and where you got stuck.", "What worked:\n\nWhere I got stuck:")
                : (
                    "Blank page", "No peeking. Explain it as if you were telling someone.",
                    "It’s about…\n\nThe difference between the two is…"
                )
        }
        /// El mensaje para el Claude de la uni. Si lo ha hecho en un folio, le pasará la foto.
        func paraClaude(_ texto: String) -> String {
            let t = texto.trimmingCharacters(in: .whitespacesAndNewlines),
                meta = objetivo.isEmpty ? "" : " I wanted to be able to explain: \(objetivo)."
            if Hoja.deEjercicios(asig) {
                return "I’ve studied on paper: \(que).\(meta) "
                    + (t.isEmpty ? "I’m sending you a photo of what I did." : "This is how it went:\n\n\(t.prefix(2500))\n\n")
                    + " Help me with what didn’t work out and, if I might forget it, tell me what to write in my sheet for the topic."
            }
            return "I’ve studied on paper: \(que).\(meta) "
                + (t.isEmpty
                    ? "What I remember without looking is on a sheet of paper: I’m sending you the photo now."
                    : "This is what I remember without looking:\n\n\(t.prefix(2500))\n\n")
                + " Correct it briefly: what’s right, what’s missing and what’s wrong."
        }
        struct Guardada: Equatable { let dia: String, asig: String, que: String, texto: String }
        static func todas() -> [Guardada] {
            J.fichero(Rutas.hojas).l.map { Guardada(dia: $0["dia"].s, asig: $0["asig"].s, que: $0["que"].s, texto: $0["texto"].s) }
        }
        func guardar(_ texto: String, _ t: Date) {
            let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !limpio.isEmpty else { return }
            // si la sigue escribiendo, es la misma
            let ya = J.fichero(Rutas.hojas).l.filter { $0["id"].s != id }.compactMap { $0.v as? [String: Any] }
            if let d = try? JSONSerialization.data(
                withJSONObject: ya + [
                    ["id": id, "dia": Fechas.iso(t), "hora": Fechas.hora(t), "asig": asig, "que": que, "bloque": bloque, "texto": limpio]
                ], options: [.prettyPrinted, .sortedKeys])
            {
                try? d.write(to: URL(fileURLWithPath: Rutas.hojas), options: .atomic)
            }
        }
    }

    extension Modelo {
        /// Desde cualquier sitio: con ese bloque, o con el que toca.
        func abrirRincon(_ b: Rato? = nil) { paraEstudiar = b; aLaVista?(); withAnimation(.smooth(duration: 0.35)) { rincon = true } }
    }

    struct Rincon: View {
        @Environment(Modelo.self) var m
        @AppStorage("sonido") private var sonido = ""
        @State private var elegido: Rato?
        @State private var meta = ""
        @State private var minutos = Reloj.rato
        @State private var texto = ""
        @State private var enFolio = false
        @State private var verAnterior = false
        @FocusState private var escribe: Bool
        enum Fase { case preparar, estudio, seguir, descanso, hoja }
        var fase: Fase {
            m.reloj?.fase == .estudio
                ? .estudio : m.reloj != nil ? .descanso : m.seguir != nil ? .seguir : m.hoja != nil ? .hoja : .preparar
        }

        var body: some View {
            GeometryReader { g in
                let lado = min(
                    330, max(fase == .hoja ? 120 : 190, g.size.height * (fase == .hoja ? 0.22 : fase == .preparar ? 0.33 : 0.46)))
                ScrollView {
                    VStack(spacing: 20) {
                        Porthole(
                            fase: fase, parte: m.reloj?.parte(m.ahora) ?? 0, lado: lado,
                            sonido: fase == .estudio ? Ruido.Tipo(rawValue: sonido) : nil, ahora: m.ahora)
                        switch fase {
                        case .preparar: preparar
                        case .estudio: estudio
                        case .seguir: seguir
                        case .descanso: descanso
                        case .hoja: hoja
                        }
                    }
                    .padding(.horizontal, 40).padding(.vertical, 46).frame(maxWidth: 640).frame(
                        maxWidth: .infinity, minHeight: g.size.height)
                }
                .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
            }
            .foregroundStyle(.white).background { FondoDelRincon(fase: fase, ahora: m.ahora).ignoresSafeArea() }
            .overlay(alignment: .top) { arriba.padding(18) }
            .environment(\.colorScheme, .dark).animation(.smooth, value: fase)
            .onExitCommand { salir() }
            .onAppear {
                elegido = m.paraEstudiar ?? m.dia.camino.siguiente(m.ahora); suena()
            }
            .onChange(of: fase) {
                suena(); if fase == .hoja { texto = ""; enFolio = false }
            }
            .onChange(of: sonido) { suena() }
            .onDisappear { Sonar.aqui.poner(nil) }
        }
        private func suena() { Sonar.aqui.poner(fase == .estudio ? Ruido.Tipo(rawValue: sonido) : nil) }
        private func salir() { withAnimation(.smooth(duration: 0.25)) { m.rincon = false } }

        private var arriba: some View {
            HStack(spacing: 8) {
                if fase == .preparar || fase == .estudio {
                    ForEach(Ruido.Tipo.allCases) { t in
                        Button {
                            sonido = sonido == t.rawValue ? "" : t.rawValue
                        } label: {
                            Image(systemName: t.icono).font(.system(size: 13, weight: .medium)).frame(width: 34, height: 32).background(
                                .white.opacity(sonido == t.rawValue ? 0.28 : 0.08), in: Pastilla()
                            ).contentShape(.rect)
                        }
                        .buttonStyle(.plain).help(sonido == t.rawValue ? "Turn off \(t.rawValue.lowercased())" : t.rawValue)
                        .accessibilityLabel(t.rawValue).accessibilityAddTraits(sonido == t.rawValue ? .isSelected : [])
                    }
                }
                Spacer()
                if fase == .estudio || fase == .descanso {
                    Button {
                        m.abrirMesa()
                    } label: {
                        Text("See it from afar").font(.system(size: 13, weight: .semibold)).padding(.horizontal, 13).frame(height: 32)
                            .background(
                                .white.opacity(0.14), in: Pastilla()
                            ).contentShape(.rect)
                    }
                    .buttonStyle(.plain).foregroundStyle(.white.opacity(0.85)).help(
                        "Desk mode: the time and what’s left, full screen")
                }
                Button {
                    NSApp.keyWindow?.toggleFullScreen(nil)
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 12, weight: .bold)).frame(
                        width: 32, height: 32
                    ).background(.white.opacity(0.14), in: Pastilla()).contentShape(.rect)
                }
                .buttonStyle(.plain).foregroundStyle(.white.opacity(0.85)).help("Full screen")
                BotonCerrar { salir() }.help(m.reloj == nil ? "Close (esc)" : "Close (esc). The clock keeps going")
            }
        }

        // ---------------------------------------------------------------- antes
        private var nombre: String { elegido.map { b in m.dia.camino.asignaturas.first { $0.id == b.asig }?.nombre ?? "" } ?? "" }
        private var que: String { elegido.map { "\(nombre)" + ($0.n > 0 ? " · \($0.n)" : "") } ?? "" }
        @ViewBuilder private var preparar: some View {
            let opciones = m.dia.camino.bloques.filter { !$0.hecho && $0.fecha >= Fechas.cal.startOfDay(for: m.ahora) }.prefix(6)
            VStack(spacing: 6) {
                if opciones.isEmpty {
                    Text("A study session").font(.system(size: 26, weight: .bold))
                } else {
                    Menu {
                        ForEach(opciones) { b in
                            Button(
                                "\(m.dia.camino.asignaturas.first { $0.id == b.asig }?.nombre ?? "")\(b.n > 0 ? " · \(b.n)" : ""): \(b.que)"
                            ) { elegido = b }
                        }
                        Raya(); Button("Something else") { elegido = nil }
                    } label: {
                        HStack(spacing: 6) {
                            Text(que.isEmpty ? "Something else" : que); Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                        }.font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.75)).contentShape(.rect)
                    }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                    Text(elegido?.que ?? "Whatever you like").font(.system(size: 26, weight: .bold)).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            campo(
                TextField("By the end I’ll be able to explain…", text: $meta).textFieldStyle(.plain).font(.system(size: 16)).focused($escribe)
                    .onSubmit { empezar() })
            if let v = Hoja.todas().last(where: { $0.asig == elegido?.asig && !$0.asig.isEmpty }) { anterior(v) }
            HStack(spacing: 10) {
                ForEach([10, 25, 50], id: \.self) { n in
                    Button("\(n) min") { minutos = n }.buttonStyle(.plain).font(.system(size: 14, weight: .semibold)).padding(
                        .horizontal, 14
                    ).frame(height: 38).background(.white.opacity(minutos == n ? 0.24 : 0.08), in: Pastilla()).accessibilityAddTraits(
                        minutos == n ? .isSelected : [])
                }
                Button("Start") { empezar() }.buttonStyle(BotonNoche(fuerte: true)).keyboardShortcut(.defaultAction)
            }
            Text(con: "📵 Leave your phone outside before you start").font(.callout).foregroundStyle(.white.opacity(0.65))
        }
        private func empezar() {
            m.empezarReloj(que, minutos, bloque: elegido, objetivo: meta.trimmingCharacters(in: .whitespaces)); escribe = false;
            verAnterior = false
        }
        /// Lo que escribió la última vez de esa asignatura, tapado: primero se intenta recordar.
        @ViewBuilder private func anterior(_ v: Hoja.Guardada) -> some View {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(con: Hoja.deEjercicios(v.asig) ? "🔁 Where did you get stuck last time?" : "🧠 What do you remember from last time?")
                        .font(.callout.weight(.semibold));
                    Spacer(minLength: 8);
                    Button(verAnterior ? "Cover it" : "See what you wrote ›") { withAnimation(.snappy) { verAnterior.toggle() } }
                        .buttonStyle(BotonMini(color: .white))
                }
                if verAnterior {
                    Text(v.texto).font(.callout).foregroundStyle(.white.opacity(0.85)).lineLimit(10).frame(
                        maxWidth: .infinity, alignment: .leading
                    ).textSelection(.enabled)
                }
            }
            .padding(14).background(.white.opacity(0.08), in: .rect(cornerRadius: Estilo.radio(14)))
        }
        private func campo(_ c: some View) -> some View {
            c.padding(.horizontal, 16).padding(.vertical, 13).background(.white.opacity(0.1), in: .rect(cornerRadius: Estilo.radio(14)))
                .overlay {
                    RoundedRectangle(cornerRadius: Estilo.radio(14)).strokeBorder(.white.opacity(escribe ? 0.35 : 0.1))
                }
        }

        // ---------------------------------------------------------------- durante
        @ViewBuilder private var estudio: some View {
            if let r = m.reloj {
                numero(r.quedan(m.ahora), "min")
                VStack(spacing: 5) {
                    if !r.que.isEmpty { Text(r.que).font(.system(size: 17, weight: .semibold)) }
                    if let o = r.objetivo, !o.isEmpty {
                        Text(con: "🎯 You’ll be able to explain: \(o)").font(.system(size: 15)).foregroundStyle(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                    }
                    Text(con: r.recuerdaMovil(m.ahora) ? "📵 Leave your phone outside" : "Until \(Fechas.hora(r.fin)). I’ll let you know").font(
                        .callout
                    )
                    .foregroundStyle(.white.opacity(0.6))
                }
                HStack(spacing: 10) {
                    Button("Take the break now") {
                        m.contarReloj(); m.descansar()
                    }.buttonStyle(BotonNoche())
                    Button("Finish") { terminar() }.buttonStyle(BotonNoche())
                }
                .padding(.top, 4)
            }
        }
        /// Han pasado los 10 minutos de «solo 10 minutos».
        @ViewBuilder private var seguir: some View {
            if let r = m.seguir {
                VStack(spacing: 6) {
                    Text("You’ve started").font(.system(size: 26, weight: .bold))
                    Text("That was the hard part. Carry on if you feel like it; if not, these 10 count.").font(.system(size: 16)).foregroundStyle(
                        .white.opacity(0.8)
                    ).multilineTextAlignment(.center)
                }
                HStack(spacing: 10) {
                    Button("40 more minutes") { m.sigo(r) }.buttonStyle(BotonNoche(fuerte: true)).keyboardShortcut(.defaultAction)
                    Button("I’m stopping here") {
                        m.seguir = nil; salir()
                    }.buttonStyle(BotonNoche())
                }
                .padding(.top, 4)
            }
        }
        @ViewBuilder private var descanso: some View {
            if let r = m.reloj {
                numero(r.quedan(m.ahora), "min break")
                Text("Get up, drink some water and look far away.\nNo screens: this counts too").font(.system(size: 16)).foregroundStyle(
                    .white.opacity(0.75)
                ).multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    Button("I’m back") { terminar() }.buttonStyle(BotonNoche(fuerte: true))
                }
                .padding(.top, 4)
            }
        }
        private func numero(_ n: Int, _ t: String) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(n)").font(.system(size: 68, weight: .bold, design: .rounded).monospacedDigit()).contentTransition(
                    .numericText(countsDown: true));
                Text(t).font(.system(size: 19, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.7))
            }
            .padding(.vertical, -10).animation(.snappy, value: n)
        }
        /// Se cuenta el rato y sale cómo ha ido.
        private func terminar() { let r = m.reloj; m.pararReloj(); if let r { m.hoja = Hoja(r) } }

        // ---------------------------------------------------------------- después
        @ViewBuilder private var hoja: some View {
            if let h = m.hoja {
                let p = Hoja.pide(h.asig), haciendo = Hoja.deEjercicios(h.asig),
                    b = m.dia.camino.bloques.first { $0.id == h.bloque && !h.bloque.isEmpty }
                VStack(spacing: 5) {
                    Text(p.titulo).font(.system(size: 26, weight: .bold))
                    Text(p.frase).font(.system(size: 16)).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(
                        .center)
                    if !h.objetivo.isEmpty {
                        Text(con: "🎯 You’d be able to explain: \(h.objetivo)").font(.callout).foregroundStyle(.white.opacity(0.65))
                            .multilineTextAlignment(.center)
                    }
                }
                if enFolio {
                    Text(
                        con: haciendo
                            ? "📷 When Claude opens, send it the photo of what you did."
                            : "📄 Done on paper. When you hand it to Claude, send it the photo."
                    ).font(.callout).padding(14).frame(
                        maxWidth: .infinity
                    ).background(.white.opacity(0.08), in: .rect(cornerRadius: Estilo.radio(14)))
                } else {
                    campo(
                        ZStack(alignment: .topLeading) {
                            if texto.isEmpty {
                                Text(p.ejemplo).foregroundStyle(.white.opacity(0.32)).padding(.leading, 5).allowsHitTesting(false)
                            }
                            TextEditor(text: $texto).scrollContentBackground(.hidden).focused($escribe)
                        }
                        .font(.system(size: 15, design: h.asig == "programacion" ? .monospaced : .default)).frame(height: 170))
                }
                HStack(spacing: 10) {
                    Button(haciendo ? "Look at it with Claude ›" : "Have Claude correct it ›") {
                        h.guardar(texto, m.ahora); Claude.abrir(Persona.yo.estudios, h.paraClaude(texto))
                    }.buttonStyle(BotonNoche(fuerte: true)).disabled(texto.isEmpty && !enFolio).opacity(
                        texto.isEmpty && !enFolio ? 0.45 : 1)
                    Button(enFolio ? "I’d rather do it here" : haciendo ? "I’ll send the photo" : "I’ll do it on paper") { enFolio.toggle() }.buttonStyle(
                        BotonNoche())
                }
                if m.dia.asignaturas.contains(where: { $0.id == h.asig && $0.hojas > 0 }) {
                    Button(con: haciendo ? "📐 See the formulas" : "📐 Compare it with your notes") {
                        h.guardar(texto, m.ahora); m.asignatura = h.asig; m.enHojas = true; m.seccion = .uni; salir()
                    }.buttonStyle(BotonNoche())
                }
                HStack(spacing: 10) {
                    if let b, !b.hecho {
                        Button("✓ Block done") {
                            h.guardar(texto, m.ahora); Task { await m.marcar(b, true) }
                        }.buttonStyle(BotonNoche())
                    }
                    Button("Another session") {
                        h.guardar(texto, m.ahora); m.hoja = nil; m.empezarReloj(h.que, minutos, bloque: b, objetivo: h.objetivo)
                    }.buttonStyle(BotonNoche())
                    Button("Enough for today") {
                        h.guardar(texto, m.ahora); m.hoja = nil; salir()
                    }.buttonStyle(BotonNoche())
                }
            }
        }
    }

    struct FondoDelRincon: View {
        let fase: Rincon.Fase, ahora: Date
        var body: some View {
            let d = fase == .descanso
            Noche(ahora).equatable().overlay(Color(d ? 0x0c3a34 : 0x090b16, d ? 0x0c3a34 : 0x090b16).opacity(0.5))
                .overlay(alignment: .top) { Luz(color: Color(0xffb35c, 0xffb35c).opacity(d ? 0.10 : 0.18), radio: 430).offset(y: -170) }
                .clipped()
        }
    }

    /// La escena: el oso estudiando de noche, con el tiempo alrededor.
    struct Porthole: View {
        let fase: Rincon.Fase, parte: Double, lado: CGFloat, sonido: Ruido.Tipo?, ahora: Date
        var body: some View {
            let k = lado / 330
            EnMarcha(cuadros: 20) { ya in
                let t = ya.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000)
                ZStack(alignment: .bottom) {
                    Canvas { c, s in Self.cuarto(&c, s, t, sonido, Fechas.cal.component(.hour, from: ahora)) }
                    Osito(mesa: Self.oso(fase), dias: 0, t: t, libro: true).frame(width: lado, height: 192 * k).offset(y: -44 * k)
                    Rectangle().fill(Mueble.madera).frame(height: 74 * k).overlay(alignment: .top) {
                        Rectangle().fill(.white.opacity(0.16)).frame(height: 2)
                    }
                }
                .environment(\.colorScheme, .light)
            }
            .frame(width: lado, height: lado).clipShape(.circle)
            .padding(13 * k)
            .overlay {
                Circle().stroke(.white.opacity(0.13), lineWidth: 8 * k)
                Circle().trim(from: 0, to: max(0.002, fase == .estudio || fase == .descanso ? parte : 0)).stroke(
                    fase == .descanso ? Tono.personal : Color(0xffb35c, 0xffb35c), style: StrokeStyle(lineWidth: 8 * k, lineCap: .round)
                ).rotationEffect(.degrees(-90))
                    .opacity(fase == .estudio || fase == .descanso ? 1 : 0).animation(.smooth(duration: 1), value: parte)
            }
            .accessibilityHidden(true)
        }
        private static func oso(_ f: Rincon.Fase) -> Mesa {
            Mesa(
                J(v: [
                    "emoji": f == .descanso ? "🌿" : "🎓", "nombre": "estudiar", "disfraz": "biblioteca",
                    "estado": f == .descanso ? "libre" : "trabaja",
                ]))
        }
        /// El cuarto: la pared, una ventana con lo que toque fuera, la estantería y la luz de la lámpara.
        private static func cuarto(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double, _ son: Ruido.Tipo?, _ h: Int) {
            let k = s.width / 330,
                r = { (x: Double, y: Double, w: Double, a: Double) in CGRect(x: x * k, y: y * k, width: w * k, height: a * k) }
            let
                azar = { (i: Int, q: Double) in
                    let v = sin(Double(i) * q) * 43758.5453; return v - v.rounded(.down)
                }, noche = h < 7 || h >= 19
            c.fill(
                Path(CGRect(origin: .zero, size: s)),
                with: .linearGradient(
                    Gradient(colors: [Color(0x24403a, 0x24403a), Color(0x3f6156, 0x3f6156)]), startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: s.height)))
            // La ventana
            let v = r(60, 38, 112, 104); var d = c; d.clip(to: Path(roundedRect: v, cornerRadius: 9 * k))
            d.fill(
                Path(v),
                with: .linearGradient(
                    Gradient(
                        colors: noche
                            ? [Color(0x0d1640, 0x0d1640), Color(0x2d3f86, 0x2d3f86)]
                            : [Color(0x7fb8ee, 0x7fb8ee), Color(0xd6ecfb, 0xd6ecfb)]), startPoint: CGPoint(x: 0, y: v.minY),
                    endPoint: CGPoint(x: 0, y: v.maxY)))
            if noche {
                for i in 1..<16 {
                    d.fill(
                        Path(ellipseIn: r(60 + azar(i, 12.9) * 112, 38 + azar(i, 78.2) * 70, 1.8, 1.8)),
                        with: .color(.white.opacity(0.35 + 0.5 * abs(sin(t * 0.8 + Double(i))))))
                }
                d.fill(Path(ellipseIn: r(132, 50, 22, 22)), with: .color(Color(0xfdf3cf, 0xfdf3cf)))
            } else {
                d.fill(Path(ellipseIn: r(130, 48, 26, 26)), with: .color(Color(0xffe08a, 0xffe08a)))
            }
            if son == .olas {
                for i in 0..<3 {
                    let y = 108 + Double(i) * 11; var o = Path(); o.move(to: CGPoint(x: 60 * k, y: y * k))
                    for x in stride(from: 60.0, through: 172, by: 4) {
                        o.addLine(to: CGPoint(x: x * k, y: (y + sin(x * 0.09 + t * (0.8 + Double(i) * 0.3) + Double(i) * 2) * 3) * k))
                    }
                    o.addLine(to: CGPoint(x: 172 * k, y: 142 * k)); o.addLine(to: CGPoint(x: 60 * k, y: 142 * k)); o.closeSubpath();
                    d.fill(o, with: .color(Color(0x4f8fd8, 0x4f8fd8).opacity(0.45 + Double(i) * 0.2)))
                }
            }
            if son == .lluvia {
                for i in 1..<34 {
                    let y = (azar(i, 7.7) * 130 + t * (120 + azar(i, 3.1) * 70)).truncatingRemainder(dividingBy: 130),
                        x = 56 + azar(i, 5.3) * 122
                    d.stroke(
                        Path {
                            $0.move(to: CGPoint(x: x * k, y: (28 + y) * k)); $0.addLine(to: CGPoint(x: (x - 2) * k, y: (39 + y) * k))
                        }, with: .color(.white.opacity(0.42)), lineWidth: 1.2 * k)
                }
            }
            let marco = Color(0xe9dccb, 0xe9dccb)
            c.stroke(Path(roundedRect: v, cornerRadius: 9 * k), with: .color(marco), lineWidth: 6 * k)
            c.fill(Path(r(114, 38, 4, 104)), with: .color(marco)); c.fill(Path(r(60, 88, 112, 4)), with: .color(marco))
            // La estantería
            c.fill(Path(roundedRect: r(196, 104, 92, 6), cornerRadius: 2 * k), with: .color(Mueble.canto))
            let lomos: [UInt32] = [0xe4694f, 0x3fa7a0, 0xf0b14a, 0x6c7fd8, 0xc978b5, 0x7fb069]
            for (i, l) in lomos.enumerated() {
                let a = 26 + azar(i + 3, 4.1) * 14;
                c.fill(Path(roundedRect: r(201 + Double(i) * 10.5, 104 - a, 9, a), cornerRadius: 1.5 * k), with: .color(Color(l, l)))
            }
            c.fill(Path(roundedRect: r(268, 90, 14, 14), cornerRadius: 3 * k), with: .color(Color(0xf3ece2, 0xf3ece2)))
            for (x, g) in [(270.0, -22.0), (275.0, 0.0), (280.0, 22.0)] {
                var p = c; p.translateBy(x: x * k, y: 91 * k); p.rotate(by: .degrees(g));
                p.fill(
                    Path(ellipseIn: CGRect(x: -3 * k, y: -17 * k, width: 6 * k, height: 18 * k)), with: .color(Color(0x6fae6a, 0x6fae6a)))
            }
            // La luz: con la chimenea, tiembla
            let luz = son == .chimenea ? 0.34 + 0.07 * sin(t * 7) + 0.05 * sin(t * 13.7) : 0.26,
                tono = son == .chimenea ? Color(0xff7a2e, 0xff7a2e) : Color(0xffc46b, 0xffc46b)
            c.fill(
                Path(CGRect(origin: .zero, size: s)),
                with: .radialGradient(
                    Gradient(colors: [tono.opacity(luz), .clear]), center: CGPoint(x: (son == .chimenea ? 300 : 165) * k, y: 235 * k),
                    startRadius: 0, endRadius: 215 * k))
        }
    }
#endif

// novedades.swift — lo que sale solo una vez, al abrir la ventana: los mundos, a quien llega, y lo nuevo, a quien ya tenía el suyo. Y los atajos (⌘/).
import SwiftUI

struct Novedad: Identifiable {
    enum Dibujo { case carrete, mesa, apuntes, grupo, cupo, ninguno }
    let titulo: String, texto: String
    var dibujo = Dibujo.ninguno
    let ir: @MainActor (Modelo) -> Void
    var id: String { titulo }

    /// Se cambia con cada tanda, a la vez que las listas: si no es la última que vio, sale.
    static let version = "3.1"
    /// Quien llega, o viene de antes de que hubiera mundos (la 3.0), empieza por elegir uno.
    static func esPrimera(_ vista: String?) -> Bool { (vista ?? "").compare("3", options: .numeric) == .orderedAscending }

    /// Lo de esta tanda. Las que tienen dibujo grande van arriba.
    static var grandes: [Novedad] {
        [
            Novedad(
                titulo: "A world with your photos", texto: "Add the ones you like and the app picks up their colours. It’s called Film.",
                dibujo: .carrete
            ) {
                $0.ventanita = .nuevo
            },
            Novedad(titulo: "Desk mode", texto: "The clock and what’s next, full size, to read from your chair. ⇧⌘M", dibujo: .mesa) {
                $0.abrirMesa()
            },
        ]
    }
    static var pequenas: [Novedad] {
        let deEstudiar = [
            Novedad(
                titulo: "Search your notes", texto: "Write your question in your own words and it takes you to the place. In Uni.",
                dibujo: .apuntes
            ) {
                $0.asignatura = nil; $0.seccion = .uni; $0.duda = Duda()
            },
            Novedad(
                titulo: "The class WhatsApp", texto: "Drop the chat and it pulls out the notices: rooms, dates and assignments. In Uni.",
                dibujo: .grupo
            ) {
                $0.asignatura = nil; $0.seccion = .uni; $0.grupo.buscada = true
            },
        ]
        let cupo = Novedad(
            titulo: "How much Claude you have left", texto: "And when it renews: in the menu bar and under the chat.", dibujo: .cupo
        ) {
            $0.seccion = .claude
        }
        return (Persona.yo.estudios.isEmpty ? [] : deEstudiar) + [cupo]
    }
    /// Para quien llega: por dónde empezar.
    static let paraEmpezar = [
        Novedad(
            titulo: "The office",
            texto: "A building with a room for each folder, with its furniture and its bear. At night the lights come on."
        ) {
            $0.seccion = .oficina
        },
        Novedad(titulo: "Desk mode", texto: "The clock and what’s next, full size, while you study or work on paper. ⇧⌘M") {
            $0.abrirMesa()
        },
        Novedad(titulo: "Find a slot", texto: "Press ⌘K and type “gap 90”: you get the next free stretches of an hour and a half.") {
            $0.buscando = true
        },
        Novedad(titulo: "Private mode", texto: "To show your screen: keeps studies and projects, and hides the rest. ⇧⌘D") {
            $0.ponerDiscreto(true)
        },
    ]
}

/// Va dentro de la ventana y no en una hoja: al tocar un mundo se ve cambiar la app entera por detrás. Como al cambiar se dibuja todo otra vez,
/// en cuál de las dos está lo sabe el modelo (`.nuevo` o `.mundos`).
struct QueHayDeNuevo: View {
    @Environment(Modelo.self) var m
    var primera = Novedad.esPrimera(UserDefaults.standard.string(forKey: "novedadesVistas"))
    let cerrar: () -> Void
    private var mundos: Bool { m.ventanita == .mundos }
    var body: some View {
        ZStack {
            Color.black.opacity(0.5).contentShape(.rect).onTapGesture {}
            VStack(spacing: 0) {  // en una ventana pequeña se desliza lo de arriba, y el botón se queda a la vista
                ViewThatFits(in: .vertical) {
                    arriba
                    ScrollView { arriba }
                }
                abajo
            }
            .frame(maxWidth: 860)
            .background(Tono.fondo, in: .rect(cornerRadius: Estilo.radio(24))).overlay {
                RoundedRectangle(cornerRadius: Estilo.radio(24)).strokeBorder(Tono.linea)
            }
            .foregroundStyle(Tono.tinta).padding(20)
        }
        .ignoresSafeArea()
    }
    private var arriba: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 5) {
                Text(mundos ? "Choose your world" : "What’s new").font(.rotulo(30, .bold))
                Text(
                    mundos
                        ? "Each one draws your day its own way. Change it whenever you like, in Settings."
                        : "Press whatever you want to try. To come back here: Help menu, “What’s new”."
                ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if mundos {
                LosMundos()
                if m.estilo.tema == .carrete { TusFotos() }
                if primera { paraEmpezar }
            } else {
                HStack(alignment: .top, spacing: 14) { ForEach(Novedad.grandes) { carta($0, alto: 1180.0 / 780) } }
                HStack(alignment: .top, spacing: 14) { ForEach(Novedad.pequenas) { carta($0, alto: 2.3) } }
            }
        }
        .padding(28).padding(.bottom, -10)
    }
    private func carta(_ n: Novedad, alto: CGFloat) -> some View {
        Button {
            if n.dibujo == .carrete { withAnimation(.snappy) { m.ventanita = .mundos } } else { cerrar(); n.ir(m) }
        } label: {
            Encima { e in
                VStack(alignment: .leading, spacing: 4) {
                    Dibujito(que: n.dibujo).aspectRatio(alto, contentMode: .fit).clipShape(.rect(cornerRadius: Estilo.radio(12))).overlay {
                        RoundedRectangle(cornerRadius: Estilo.radio(12)).strokeBorder(
                            e ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.14)), lineWidth: e ? 2.5 : 1)
                    }.padding(.bottom, 5)
                    texto(n)
                }.frame(maxWidth: .infinity, alignment: .topLeading).contentShape(.rect)
            }
        }
        .buttonStyle(.plain).accessibilityLabel("\(n.titulo). \(n.texto)")
    }
    private func texto(_ n: Novedad) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(n.titulo).fontWeight(.semibold)
            Text(n.texto).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading).fixedSize(
                horizontal: false, vertical: true)
        }
    }
    private var paraEmpezar: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22, alignment: .top), count: 2), alignment: .leading, spacing: 4)
        {
            ForEach(Novedad.paraEmpezar) { n in
                Button {
                    cerrar(); n.ir(m)
                } label: {
                    texto(n).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
                }
                .fila().accessibilityLabel(n.titulo)
            }
        }
    }
    private var abajo: some View {
        HStack(spacing: 10) {
            Text("UrsaOS \(Novedad.version)").font(.callout).foregroundStyle(.secondary)
            Spacer()
            if !primera {
                Button(mundos ? "‹ What’s new" : "The seven worlds") { withAnimation(.snappy) { m.ventanita = mundos ? .nuevo : .mundos } }
                    .buttonStyle(BotonPanel())
                    .fixedSize()
            }
            Button(mundos ? "I’ll keep \(m.estilo.tema.rawValue)" : "OK") { cerrar() }.buttonStyle(BotonPanel(fuerte: true)).fixedSize()
                .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 28).padding(.vertical, 18).overlay(alignment: .top) { Rectangle().fill(Tono.linea).frame(height: 1) }
    }
}

/// Los siete, sin huecos: el último es el de sus fotos y ocupa dos sitios, con lo que es al lado.
private struct LosMundos: View {
    @State private var ancho: CGFloat = 800
    var body: some View {
        let l = Estilo.Tema.allCases
        Grid(horizontalSpacing: 14, verticalSpacing: 14) {
            GridRow(alignment: .top) { ForEach(l.prefix(4)) { BotonDeMundo(tema: $0, conFrase: false) } }
            GridRow(alignment: .top) {
                ForEach(l[4..<6]) { BotonDeMundo(tema: $0, conFrase: false) }
                BotonDeMundo(tema: l[6], conFrase: ancho > 640, tumbado: true, anchoTumbado: (ancho - 3 * 14) / 4).gridCellColumns(2)
            }
        }.mide($ancho)
    }
}

/// Qué es cada cosa, de un vistazo. Lo que se puede es de verdad: el modo mesa es el de su mundo, en pequeño y con su hora.
private struct Dibujito: View {
    @Environment(Modelo.self) var m
    let que: Novedad.Dibujo
    var body: some View {
        Color.clear.overlay {
            switch que {
            case .carrete: Muestra(tema: .carrete, ahora: m.ahora)
            case .mesa: MesaEnChico()
            case .apuntes: fondo { apuntes }
            case .grupo: fondo { grupo }
            case .cupo: fondo { cupo }
            case .ninguno: EmptyView()
            }
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
    private func fondo(@ViewBuilder _ v: () -> some View) -> some View {
        v().frame(maxWidth: .infinity, maxHeight: .infinity).background(Tono.acento.opacity(0.1))
    }
    private var apuntes: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(Array([104.0, 128, 116, 88].enumerated()), id: \.offset) { i, w in
                RoundedRectangle(cornerRadius: Estilo.radio(4)).fill(
                    i == 1 ? AnyShapeStyle(Tono.acento.opacity(0.45)) : AnyShapeStyle(Tono.tinta.opacity(0.16))
                )
                .frame(width: w, height: i == 1 ? 13 : 7)
            }
        }
        .overlay(alignment: .trailing) {
            Image(systemName: "magnifyingglass").font(.system(size: 36, weight: .semibold)).foregroundStyle(Tono.acento).offset(x: 20, y: 6)
        }
    }
    private var grupo: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach([72.0, 104], id: \.self) { w in
                RoundedRectangle(cornerRadius: Estilo.radio(8)).fill(Tono.tinta.opacity(0.13)).frame(width: w, height: 15)
            }
            Label("tomorrow, 10:00", systemImage: "calendar").font(.system(size: 12, weight: .semibold)).foregroundStyle(Tono.acento).padding(
                .horizontal, 9
            )
            .frame(height: 24).background(Tono.acento.opacity(0.2), in: .rect(cornerRadius: Estilo.radio(8)))
        }
    }
    private var cupo: some View {
        VStack(spacing: 2) {
            Image(systemName: m.cupo?.pila ?? "battery.75percent").font(.system(size: 40, weight: .light)).foregroundStyle(
                m.cupo?.color ?? Tono.acento)
            Text(m.cupo?.corto ?? "62 %").font(.rotulo(17, .bold)).monospacedDigit()
        }
    }
}

private struct MesaEnChico: View {
    @Environment(Modelo.self) var m
    var body: some View {
        GeometryReader { g in
            let k = max(0.01, g.size.width / 1440)
            CadaMinuto { t in
                Mundos.yo.deLejos(m.deLejos(Paletas.paradas ? m.ahora : max(t, m.ahora))).frame(width: 1440, height: g.size.height / k)
                    .clipped()
            }.scaleEffect(k, anchor: .topLeading)
        }
    }
}

struct TodosLosAtajos: View {
    let cerrar: () -> Void
    static let grupos: [(String, [(String, String)])] = [
        ("From any app", [("⌃⌥U", "Ask, search or note")]),
        (
            "In UrsaOS",
            [
                ("⌘K", "Search"), ("⌘E", "The study nook"), ("⇧⌘M", "Desk mode: the clock, full size"), ("⌘1 – ⌘9", "Go to each part"),
                ("⌘,", "Settings"),
                ("⇧⌘D", "Private mode, to show your screen"), ("⌥⌘I", "Send an idea or a bug"), ("⌘/", "This list"),
                ("⌘W", "Close the window and keep the alerts"),
                ("⌘Q", "Shut down UrsaOS"),
            ]
        ),
        ("In Review", [("Space", "Turn it over"), ("→", "I knew it"), ("←", "Again"), ("E", "Hear it aloud")]),
        ("In Week", [("Drag", "Move something of yours to another time"), ("Click a free slot", "Add something new")]),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Shortcuts").font(.system(size: 22, weight: .bold))
            ForEach(Self.grupos, id: \.0) { g in
                VStack(alignment: .leading, spacing: 7) {
                    Text(g.0).font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(g.1, id: \.0) { a in
                        HStack {
                            Text(a.1); Spacer(minLength: 20);
                            Text(a.0).font(.system(size: 12, weight: .medium, design: .rounded)).padding(.horizontal, 8).padding(
                                .vertical, 3
                            ).background(Tono.suave, in: .rect(cornerRadius: 6)).overlay {
                                RoundedRectangle(cornerRadius: 6).strokeBorder(Tono.linea)
                            }
                        }
                    }
                }
            }
            Button("Close") { cerrar() }.buttonStyle(BotonPanel()).keyboardShortcut(.cancelAction)
        }
        .padding(28).frame(width: 440)
    }
}

/// Claro, oscuro o como esté el Mac.
enum Aspecto: String, CaseIterable, Identifiable {
    case auto = "Like your Mac"
    case claro = "Light"
    case oscuro = "Dark"
    var id: String { rawValue }
    static var elegido: Aspecto { UserDefaults.standard.string(forKey: "aspecto").flatMap(Aspecto.init) ?? .auto }
    @MainActor func poner() { NSApp.appearance = self == .auto ? nil : NSAppearance(named: self == .claro ? .aqua : .darkAqua) }
}

// repaso.swift — las tarjetas: las seis del día, o la baraja de una asignatura con repaso espaciado (lo que se sabe vuelve cada vez más tarde).
// Con el teclado: espacio le da la vuelta, ← otra vez, → lo sabía, y E la escucha en inglés.
import AVFoundation
import SwiftUI

/// Una tanda: por dónde va y cuáles ha fallado. La del día se guarda, para poder dejarla a medias.
struct Baraja: Codable, Equatable {
    var dia: String, cola: [Int], fallos: Set<Int> = []
    static func nueva(_ dia: String, _ n: Int) -> Baraja { Baraja(dia: dia, cola: Array(0..<n)) }
    mutating func sabia() { if !cola.isEmpty { cola.removeFirst() } }
    mutating func otra() { if let c = cola.first { fallos.insert(c); cola.removeFirst(); cola.append(c) } }
}

/// Las cajas de Leitner de una asignatura: cada vez que la sabe pasa a la siguiente y tarda más en volver; si no, a la primera.
struct Cajas: Codable, Equatable {
    struct Caja: Codable, Equatable { var n: Int, toca: String }
    var de: [String: Caja] = [:]
    static let espera = [0, 1, 3, 7, 16, 35]
    static func clave(_ t: Tarjetita) -> String { Texto.normal(t.pregunta) }
    var sabidas: Int { de.values.filter { $0.n >= 2 }.count }  // dos días distintos: ya no es casualidad

    /// `quedan`: los días hasta el examen. Con él cerca, vuelve antes: si no, una que ya sabe no la vería más (preguntas.py, igual).
    mutating func contesta(_ t: Tarjetita, sabia: Bool, _ hoy: Date, quedan: Int? = nil) {
        let k = Self.clave(t), n = sabia ? min((de[k]?.n ?? 0) + 1, Self.espera.count - 1) : 0
        let dias = sabia ? quedan.flatMap { $0 > 1 ? max(1, min(Self.espera[n], Int(Double($0) * 0.6))) : nil } ?? Self.espera[n] : 0
        de[k] = Caja(n: n, toca: Fechas.iso(Fechas.cal.date(byAdding: .day, value: dias, to: hoy)!))
    }
    /// Las que tocan ahora: primero las de volver, las más atrasadas delante; el hueco que quede, con nuevas.
    func tanda(_ cartas: [Tarjetita], _ hoy: Date, _ n: Int = 12) -> [Int] {
        let h = Fechas.iso(hoy), ks = cartas.map(Self.clave)
        let vuelven = cartas.indices.filter { de[ks[$0]].map { $0.toca <= h } ?? false }.sorted {
            (de[ks[$0]]!.toca, $0) < (de[ks[$1]]!.toca, $1)
        }
        return Array((vuelven + cartas.indices.filter { de[ks[$0]] == nil }.prefix(n)).prefix(n))
    }
    static func guardadas(_ asig: String) -> Cajas {
        UserDefaults.standard.data(forKey: "cajas-" + asig).flatMap { try? JSONDecoder().decode(Cajas.self, from: $0) } ?? Cajas()
    }
    func guardar(_ asig: String) { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "cajas-" + asig) }
}

/// Para oír cómo se dice.
@MainActor enum Voz {
    private static let boca = AVSpeechSynthesizer()
    static func di(_ s: String, _ idioma: String = "en-GB") {
        boca.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: limpia(s))
        u.voice = AVSpeechSynthesisVoice(language: idioma); u.rate = idioma == "en-GB" ? 0.45 : 0.5
        boca.speak(u)
    }
    /// Sin lo que va entre paréntesis, que suele ser español o una aclaración.
    nonisolated static func limpia(_ s: String) -> String {
        s.replacingOccurrences(of: #"\s*\([^)]*\)"#, with: "", options: .regularExpression).replacingOccurrences(of: " / ", with: ", ")
            .trimmingCharacters(in: .whitespaces)
    }
}

struct VistaRepaso: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @State private var b = Baraja.nueva("", 0)
    @State private var cartas: [Tarjetita] = []  // las de la baraja elegida; vacío, las del día
    @State private var cajas = Cajas()
    @State private var vuelta = false
    @State private var fuera: Edge = .leading
    @State private var fallo: String?
    @FocusState private var foco: Bool
    private var t: [Tarjetita] { m.mazo == nil ? m.dia.tarjetas : cartas }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Titulo("Repaso")
                TarjetaTest()
                if m.examen.pregunta == nil {  // con una pregunta delante, solo la pregunta
                    mazos
                    clase
                    tarjetas
                    if m.mazo == nil, let p = m.dia.palabra { palabra(p) }
                }
            }
            .padding(movil ? 16 : 24).frame(maxWidth: 760).frame(maxWidth: .infinity)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: vuelta).sensoryFeedback(.selection, trigger: b.cola.count)
        .focusable().focusEffectDisabled().focused($foco)
        .onKeyPress(.space) {
            gira(); return .handled
        }
        .onKeyPress(.rightArrow) {
            guard vuelta else { return .ignored }; pasa(true); return .handled
        }
        .onKeyPress(.leftArrow) {
            guard vuelta else { return .ignored }; pasa(false); return .handled
        }
        .onKeyPress("e") {
            guard let i = b.cola.first, t.indices.contains(i), let s = t[i].seOye(vuelta) else { return .ignored }; Voz.di(s);
            return .handled
        }
        .onAppear { foco = true }
        .task(id: m.mazo) { await abre() }
        .onChange(of: Fechas.iso(m.ahora)) { Task { await abre() } }
        .onChange(of: m.examen.pregunta == nil) { _, ya in if ya { foco = true } }  // acabado el test, el teclado vuelve a las tarjetas
        .onChange(of: m.dia.tarjetas) { if m.mazo == nil { cargar() } }  // pasada la medianoche, las nuevas llegan un poco después
    }

    /// Qué baraja: la del día o la de una asignatura.
    private var mazos: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                mazo(nil, "Las de hoy", m.dia.tarjetas.count, Tono.acento)
                ForEach(m.dia.asignaturas.filter { $0.vocabulario > 0 || $0.hojas > 0 }) { a in
                    mazo(a.vocabulario > 0 ? a.id : Mazo.deHojas(a.id), a.nombre, a.vocabulario, Camino.color(a.id, m.dia.asignaturas))
                }
                if m.dia.ingles > 0 { mazo(Mazo.ingles, "Mi inglés", m.dia.ingles, Tono.personal) }
            }
            .padding(.vertical, 1)
        }
        .scrollIndicators(.hidden)
    }
    private func mazo(_ id: String?, _ nombre: String, _ n: Int, _ color: Color) -> some View {
        let si = m.mazo.map(Mazo.asig) == id.map(Mazo.asig)
        return Button {
            withAnimation(.snappy) { m.mazo = id }; foco = true
        } label: {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: Estilo.radio(2.5)).fill(si ? Tono.sobre : color).frame(width: 9, height: 12)
                Text(nombre).fontWeight(.medium); if n > 0 { Text(Cuatri.miles(n)).font(.caption.monospacedDigit()).opacity(0.7) }
            }
            .font(.callout).foregroundStyle(si ? AnyShapeStyle(Tono.sobre) : AnyShapeStyle(.primary)).padding(.horizontal, 12).padding(
                .vertical, 7
            )
            .background(si ? AnyShapeStyle(color) : AnyShapeStyle(Tono.carta), in: Pastilla()).overlay {
                Pastilla().strokeBorder(Tono.linea)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel("Baraja: \(nombre)").accessibilityAddTraits(si ? .isSelected : [])
    }
    /// De una asignatura, qué se practica: las palabras o las fórmulas de sus resúmenes.
    @ViewBuilder private var clase: some View {
        if let z = m.mazo, let a = m.dia.asignaturas.first(where: { $0.id == Mazo.asig(z) }), a.hojas > 0, a.vocabulario > 0 {
            UnaDeVarias(
                "Qué practicar", [false, true], Binding(get: { Mazo.esDeHojas(z) }, set: { m.mazo = $0 ? Mazo.deHojas(a.id) : a.id })
            ) { $0 ? "Fórmulas y recetas" : "Palabras" }
        }
    }
    @ViewBuilder private var tarjetas: some View {
        let n = Set(b.cola).count, total = tanda
        if t.isEmpty {
            if m.mazo != nil && fallo == nil {
                ProgressView().frame(maxWidth: .infinity, minHeight: 240)
            } else {
                ContentUnavailableView(
                    fallo ?? "Sin tarjetas todavía", systemImage: "rectangle.on.rectangle.angled",
                    description: Text(fallo == nil ? "Salen del vocabulario de tus apuntes." : "Prueba otra vez en un momento.")
                ).frame(minHeight: 260)
            }
        } else if let i = b.cola.first, t.indices.contains(i) {
            HStack(spacing: 10) {
                Barrita(trozos: [(Double(total - n) / Double(max(1, total)), Tono.personal)])
                Text(n == 1 ? "la última" : "quedan \(n)").font(.callout).foregroundStyle(.secondary).fixedSize()
                if cajas.sabidas > 0 && m.mazo != nil {
                    Text(con: "🧠 te sabes \(cajas.sabidas)").font(.callout).foregroundStyle(.secondary).fixedSize()
                }
            }
            Volteable(t: t[i], vuelta: vuelta, movil: movil) { gira() }
                .overlay(alignment: tira < 0 ? .topTrailing : .topLeading) { sello }
                .offset(x: tira).rotationEffect(.degrees(Double(tira) / 28), anchor: .bottom)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 16).onChanged { arrastra($0.translation) }.onEnded {
                        suelta($0.translation, $0.predictedEndTranslation)
                    }
                )
                .id("\(m.mazo ?? "") \(i) \(b.cola.count) \(b.fallos.count)").transition(
                    .asymmetric(
                        insertion: .scale(scale: 0.94).combined(with: .opacity), removal: .move(edge: fuera).combined(with: .opacity)))
            HStack(spacing: 12) {
                Button(con: movil ? "🔁 Otra vez" : "🔁 Otra vez  ←") { pasa(false) }.buttonStyle(BotonPanel())
                Button(con: movil ? "✅ Lo sabía" : "✅ Lo sabía  →") { pasa(true) }.buttonStyle(BotonPanel(fuerte: true))
            }
            .opacity(vuelta ? 1 : 0.35).disabled(!vuelta)
        } else if total == 0 {
            VStack(spacing: 10) {
                Dibujo("😌").font(.system(size: 52)); Text("Hoy no toca ninguna").font(.title.weight(.bold));
                Text("Vuelven solas el día que conviene repasarlas.").foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, minHeight: 260).carta(Tono.personal)
        } else {
            VStack(spacing: 10) {
                Dibujo("🎉").font(.system(size: 52))
                Text(m.mazo == nil ? "¡Hecho por hoy!" : "¡Tanda hecha!").font(.title.weight(.bold))
                Text(
                    "\(total - b.fallos.count) de \(total) a la primera"
                        + (cajas.sabidas > 0 && m.mazo != nil ? " · ya te sabes \(cajas.sabidas)" : "")
                ).foregroundStyle(.secondary)
                Button(m.mazo == nil ? "Repetir" : "Otras doce") {
                    if m.mazo == nil { b = .nueva(b.dia, t.count); guarda() } else { reparte() }
                }.buttonStyle(BotonMini())
            }
            .frame(maxWidth: .infinity, minHeight: 260).carta(Tono.personal)
        }
    }
    private func palabra(_ p: Tarjetita) -> some View {
        Tarjeta(titulo: "Palabra del día", nota: p.asig) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(p.pregunta).font(.title2.weight(.semibold)); Text(p.respuesta).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button {
                    Voz.di(p.pregunta)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                }.buttonStyle(BotonMini()).help("Escucharla").accessibilityLabel("Escuchar \(p.pregunta)")
            }
        }
    }
    /// Cuántas son en esta tanda, contando las ya pasadas.
    private var tanda: Int { m.mazo == nil ? t.count : deTanda }
    @State private var deTanda = 0

    // Se le da la vuelta y se tira: a la derecha, me la sé; a la izquierda, otra vez
    @State private var tira: CGFloat = 0
    @State private var arrastrada = Date.distantPast
    @ViewBuilder private var sello: some View {
        if abs(tira) > 24 {
            Text(con: tira > 0 ? "✅ Lo sabía" : "🔁 Otra vez").font(.system(size: 15, weight: .bold)).foregroundStyle(
                tira > 0 ? Tono.personal : Tono.plazo
            ).padding(.horizontal, 12).padding(.vertical, 6)
                .background(Tono.tinta, in: .capsule).foregroundStyle(Tono.fondo).padding(14).opacity(min(1, Double(abs(tira) - 24) / 50))
        }
    }
    private func arrastra(_ t: CGSize) {
        guard abs(t.width) > abs(t.height) || tira != 0 else { return }
        arrastrada = Date(); tira = vuelta ? t.width : t.width / 6  // sin ver la respuesta, se resiste
    }
    private func suelta(_ t: CGSize, _ hasta: CGSize) {
        guard tira != 0 else { return }
        arrastrada = Date()
        let si = t.width > 0, basta = vuelta && abs(t.width) > 40 && abs(hasta.width) > 130
        withAnimation(.snappy) { tira = 0 }
        if basta { pasa(si) }
    }
    private func gira() {
        guard Date().timeIntervalSince(arrastrada) > 0.3 else { return }; withAnimation(.smooth(duration: 0.45)) { vuelta.toggle() }
    }
    private func pasa(_ si: Bool) {
        guard let i = b.cola.first, t.indices.contains(i) else { return }
        if let z = m.mazo, !(si && b.fallos.contains(i)) {
            cajas.contesta(
                t[i], sabia: si, m.ahora,
                quedan: m.dia.finales.filter { $0.asignatura == Mazo.asig(z) && $0.fecha > m.ahora }.map {
                    Fechas.dias(de: m.ahora, a: $0.fecha)
                }
                .min());
            cajas.guardar(z)
        }  // la que falló hoy no sube de caja hasta mañana
        fuera = si ? .trailing : .leading
        withAnimation(.snappy(duration: 0.3)) {
            if si { b.sabia() } else { b.otra() }; vuelta = false
        }
        if m.mazo == nil { guarda() } else if b.cola.isEmpty { m.fiesta = Date() }
    }
    private func abre() async {
        vuelta = false; fallo = nil
        guard let z = m.mazo else { cartas = []; cargar(); return }
        cartas = []; cajas = .guardadas(z)
        do {
            let c = try await Panel.baraja(z); guard m.mazo == z else { return }; cartas = c; reparte();
            if c.isEmpty { fallo = "Esta aún no tiene tarjetas" }
        } catch is CancellationError {} catch { if !Task.isCancelled { fallo = error.localizedDescription } }
    }
    private func reparte() {
        let q = cajas.tanda(cartas, m.ahora); b = Baraja(dia: Fechas.iso(m.ahora), cola: q); deTanda = q.count; vuelta = false
    }
    private func cargar() {
        let hoy = Fechas.iso(m.ahora), n = m.dia.tarjetas.count
        let g = UserDefaults.standard.data(forKey: "baraja").flatMap { try? JSONDecoder().decode(Baraja.self, from: $0) }
        b = g.flatMap { $0.dia == hoy && ($0.cola.max() ?? 0) < n ? $0 : nil } ?? .nueva(hoy, n)
    }
    private func guarda() { UserDefaults.standard.set(try? JSONEncoder().encode(b), forKey: "baraja") }
}

/// Una tarjeta de verdad: con dos caras, y se le da la vuelta.
private struct Volteable: View {
    let t: Tarjetita, vuelta: Bool, movil: Bool, gira: () -> Void
    var body: some View {
        ZStack {
            cara(false).modifier(Cara(grados: vuelta ? 180 : 0, detras: false))
            cara(true).modifier(Cara(grados: vuelta ? 180 : 0, detras: true))
        }
        .overlay(alignment: .topTrailing) {
            if let s = t.seOye(vuelta) {
                Button {
                    Voz.di(s)
                } label: {
                    Image(systemName: "speaker.wave.2.fill").font(.system(size: 15)).frame(width: 34, height: 34).contentShape(.rect)
                }.buttonStyle(.plain).foregroundStyle(.secondary).padding(10).help("Escucharla en inglés (E)").accessibilityLabel(
                    "Escuchar \(s)")
            }
        }
    }
    private func cara(_ respuesta: Bool) -> some View {
        Button(action: gira) {
            VStack(spacing: 14) {
                Text("\(t.asig) · \(t.tema.isEmpty ? (t.esPregunta ? "pregunta" : "vocabulario") : t.tema)").font(.callout).foregroundStyle(
                    .secondary)
                Text(respuesta ? t.respuesta : t.pregunta).font(.system(size: respuesta ? 23 : 28, weight: .bold)).multilineTextAlignment(
                    .center
                ).minimumScaleFactor(0.6)
                Text(respuesta ? t.pregunta : movil ? "Toca para ver la respuesta" : "Espacio para ver la respuesta").font(.callout)
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(28).frame(maxWidth: .infinity, minHeight: movil ? 210 : 250).carta(respuesta ? Tono.estudio : Tono.uni)
        }
        .buttonStyle(SinEstilo()).accessibilityHidden(respuesta != vuelta).accessibilityLabel(
            "Tarjeta: \(respuesta ? t.respuesta : t.pregunta)"
        ).allowsHitTesting(respuesta == vuelta)
    }
}
private struct Cara: ViewModifier, Animatable {
    var grados: Double, detras: Bool
    var animatableData: Double {
        get { grados }
        set { grados = newValue }
    }
    func body(content: Content) -> some View {
        content.opacity((grados >= 90) == detras ? 1 : 0).rotation3DEffect(
            .degrees(grados + (detras ? 180 : 0)), axis: (0, 1, 0), perspective: 0.35)
    }
}

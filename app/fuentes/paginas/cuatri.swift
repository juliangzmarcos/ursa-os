// cuatri.swift — tu cuatri: lo que lleva hecho desde la primera clase (24 dic 2026). En «Uni», una tarjeta; y en grande, para verlo o
// guardarlo en una imagen. Solo mira atrás y en positivo: nunca lo que falta ni los días que no estudió. Lo cuenta panel/cuatri.py.
import SwiftUI

struct Cuatri: Equatable {
    struct Hecho: Equatable { let nombre: String, guardados: Int }
    let desde: Date, hasta: Date, dias: [String: Int], min: Int, horas: [Int], mejor: Date?, mejorMin: Int, racha: Int
    let clases: Int, apuntes: Int, palabras: Int, proyectos: [Hecho]

    init?(_ j: J) {
        guard let a = Fechas.lee(j["desde"].s), let b = Fechas.lee(j["hasta"].s) else { return nil }
        desde = a; hasta = b; min = j["min"].n; racha = j["racha"].n
        dias = ((j["dias"].v as? [String: Any]) ?? [:]).compactMapValues { ($0 as? NSNumber)?.intValue }
        horas = j["horas"].l.map(\.n); mejor = Fechas.lee(j["mejor"]["dia"].s); mejorMin = j["mejor"]["min"].n
        clases = j["clases"].n; apuntes = j["apuntes"].n; palabras = j["palabras"].n;
        proyectos = j["proyectos"].l.map { Hecho(nombre: Texto.proyecto($0["nombre"].s), guardados: $0["guardados"].n) }
    }
    /// De lunes a domingo, una columna por semana.
    var semanas: [[Date]] { Self.semanas(desde, hasta) }
    static func semanas(_ desde: Date, _ hasta: Date) -> [[Date]] {
        let lunes = Fechas.cal.date(
            byAdding: .day, value: -((Fechas.cal.component(.weekday, from: desde) + 5) % 7), to: Fechas.cal.startOfDay(for: desde))!
        let n = Fechas.dias(de: lunes, a: hasta) / 7
        return (0...Swift.max(0, Swift.min(n, 30))).map { s in
            (0..<7).compactMap { Fechas.cal.date(byAdding: .day, value: s * 7 + $0, to: lunes) }
        }
    }
    /// 0 si no hubo nada; de 1 a 5, cuánto. Los cortes, en horas redondas: se pueden explicar.
    static func nivel(_ min: Int) -> Int { min == 0 ? 0 : min < 60 ? 1 : min < 120 ? 2 : min < 180 ? 3 : min < 300 ? 4 : 5 }
    /// La franja de tres horas seguidas en la que más ha estudiado.
    var punta: Int? {
        guard horas.count == 24, horas.contains(where: { $0 > 0 }) else { return nil }
        return (0..<24).max { a, b in suma(a) < suma(b) }
    }
    private func suma(_ h: Int) -> Int { (0..<3).reduce(0) { $0 + horas[(h + $1) % 24] } }
    static func miles(_ n: Int) -> String {
        let f = NumberFormatter(); f.numberStyle = .decimal; f.groupingSeparator = "."; f.minimumGroupingDigits = 1;
        return f.string(from: n as NSNumber) ?? "\(n)"
    }
}

extension Panel {
    static func cuatri() async throws -> Cuatri? { Cuatri(try await cuatriJ()) }
}
extension Modelo {
    @MainActor func mirarCuatri() async {
        if let c = cuatri, Fechas.cal.isDate(c.hasta, inSameDayAs: ahora) { return }
        if let c = try? await Panel.cuatri() { cuatri = c }
    }
}

/// Un cuadro por día. Al pasar por encima, dice cuál es.
struct MapaDeDias: View {
    let desde: Date, hasta: Date, dias: [String: Int], lado: CGFloat, color: Color, vacio: Color
    var nivel: (Int) -> Int = Cuatri.nivel, que = "días de estudio"
    @Binding var encima: Date?
    var body: some View {
        let semanas = Cuatri.semanas(desde, hasta), hueco = max(2.5, lado * 0.16)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: hueco) {
                ForEach(Array(semanas.enumerated()), id: \.offset) { i, s in
                    VStack(spacing: hueco) {
                        ForEach(s, id: \.self) { d in
                            let dentro = d >= Fechas.cal.startOfDay(for: desde) && d <= hasta, n = nivel(dias[Fechas.iso(d)] ?? 0)
                            RoundedRectangle(cornerRadius: Estilo.radio(lado * 0.24)).fill(
                                n == 0 ? vacio : color.opacity([0, 0.28, 0.45, 0.62, 0.8, 1][n])
                            )
                            .overlay {
                                if encima == d {
                                    RoundedRectangle(cornerRadius: Estilo.radio(lado * 0.24)).strokeBorder(
                                        .primary.opacity(0.7), lineWidth: 1.5)
                                }
                            }
                            .frame(width: lado, height: lado).opacity(dentro ? 1 : 0).onHover { v in
                                if dentro { encima = v ? d : encima == d ? nil : encima }
                            }
                        }
                    }
                    .overlay(alignment: .bottomLeading) {  // el mes, donde empieza
                        if let p = s.first(where: { Fechas.cal.component(.day, from: $0) == 1 }) ?? (i == 0 ? s.first : nil) {
                            Text(Fechas.mes(i == 0 ? desde : p).prefix(3).lowercased()).font(.system(size: max(9, lado * 0.42)))
                                .foregroundStyle(.secondary).fixedSize().offset(y: lado * 0.42 + 9)
                        }
                    }
                }
            }
            .padding(.bottom, lado * 0.42 + 8)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(dias.count) \(que) desde el \(Fechas.larga(desde))")
    }
    static func dice(_ d: Date, _ c: Cuatri) -> String {
        let n = c.dias[Fechas.iso(d)] ?? 0
        return Texto.mayuscula(Fechas.larga(d)) + (n > 0 ? " · \(Fechas.duracion(n))" : "")
    }
}

/// La tarjeta de «Uni».
struct TuCuatri: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @State private var encima: Date?
    var body: some View {
        Group {
            if let c = m.cuatri, c.min >= 600 {
                Tarjeta(titulo: "Tu cuatri", nota: movil ? "con Claude" : "") {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(Cuatri.miles(c.min / 60)) horas").font(.system(size: 26, weight: .bold)).lineLimit(1).fixedSize()
                        Text(movil ? "" : "con tu Claude de la uni, en \(c.dias.count) días").font(.callout).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        Button("Verlo en grande ›") { withAnimation(.smooth(duration: 0.35)) { m.verCuatri = true } }.buttonStyle(
                            BotonMini(color: Tono.estudio))
                    }
                    ViewThatFits(in: .horizontal) {
                        ForEach([30, 25, 21], id: \.self) { l in
                            HStack(alignment: .top, spacing: 28) {
                                mapa(c, CGFloat(l)); datos(c).frame(minWidth: 210, alignment: .leading)
                            }
                        }
                        mapa(c, 15)
                    }
                }
            }
        }
        .task(id: Fechas.iso(m.ahora)) { await m.mirarCuatri() }
    }
    private func mapa(_ c: Cuatri, _ lado: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            MapaDeDias(desde: c.desde, hasta: c.hasta, dias: c.dias, lado: lado, color: Tono.estudio, vacio: Tono.suave, encima: $encima)
            Text(encima.map { MapaDeDias.dice($0, c) } ?? "Cada cuadro es un día: cuanto más color, más rato").font(.caption)
                .foregroundStyle(.secondary).lineLimit(1)
        }
    }
    private func datos(_ c: Cuatri) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            dato("📝", Cuatri.miles(c.apuntes), "clases con apuntes"); dato("🗣️", Cuatri.miles(c.palabras), "palabras de vocabulario");
            dato("🔥", "\(c.racha)", "días seguidos, tu mejor racha")
        }
        .padding(.top, 2)
    }
    private func dato(_ e: String, _ n: String, _ t: String) -> some View {
        HStack(spacing: 10) {
            Emoji(e: e, color: Tono.estudio, lado: 34);
            VStack(alignment: .leading, spacing: 0) {
                Text(n).font(.system(size: 17, weight: .bold).monospacedDigit()); Text(t).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// En grande, encima de todo. Los números suben al abrirlo.
struct CuatriEnGrande: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @Environment(\.accessibilityReduceMotion) var quieto
    @State private var sube = 0.0
    let c: Cuatri
    var body: some View {
        ScrollView {
            LaminaDelCuatri(c: c, sube: sube, estrecho: movil).frame(maxWidth: 900).padding(movil ? 18 : 36).padding(.top, 18).frame(
                maxWidth: .infinity)
        }
        .scrollIndicators(.never)
        #if os(macOS)
            .safeAreaInset(edge: .bottom, spacing: 0) {  // siempre a mano, sin bajar hasta el final
                HStack(spacing: 10) {
                    Button("Guardar en una imagen") { LaminaDelCuatri.guardar(c) }.buttonStyle(BotonNoche())
                    Button("¿Qué me ha funcionado y qué no? ›") {
                        m.verCuatri = false;
                        Claude.abrir(
                            Persona.yo.estudios,
                            "Analicemos este cuatri: qué me ha funcionado al estudiar, qué no, y qué dos o tres cosas cambio para los finales. Corto y en llano."
                        )
                    }.buttonStyle(BotonNoche(fuerte: true))
                }
                .padding(.vertical, 16).frame(maxWidth: .infinity).background(.black.opacity(0.72)).overlay(
                    alignment: .top
                ) { Rectangle().fill(.white.opacity(0.08)).frame(height: 1) }
            }
        #endif
        .frame(maxWidth: .infinity, maxHeight: .infinity).background { FondoDelCuatri(ahora: m.ahora).ignoresSafeArea() }
        .overlay(alignment: .topTrailing) { BotonCerrar { cerrar() }.padding(18) }
        .environment(\.colorScheme, .dark)
        .onAppear { if quieto { sube = 1 } else { withAnimation(.easeOut(duration: 1.4)) { sube = 1 } } }
        #if os(macOS)
            .onExitCommand { cerrar() }
        #endif
    }
    private func cerrar() { withAnimation(.smooth(duration: 0.25)) { m.verCuatri = false } }
}

struct BotonCerrar: View {
    let cierra: () -> Void
    var body: some View {
        Button(action: cierra) {
            Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).frame(width: 32, height: 32).background(
                .white.opacity(0.14), in: Pastilla()
            ).contentShape(.rect)
        }
        .buttonStyle(.plain).foregroundStyle(.white.opacity(0.85)).keyboardShortcut(.cancelAction).help("Cerrar (esc)").accessibilityLabel(
            "Cerrar")
    }
}

/// Los botones sobre fondo de noche.
struct BotonNoche: ButtonStyle {
    var fuerte = false
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 14, weight: .semibold)).lineLimit(1).fixedSize().padding(.horizontal, 18).frame(minHeight: 38)
            .foregroundStyle(fuerte ? Tono.sobre : .white).background(fuerte ? Tono.acento : .white.opacity(0.16), in: Pastilla())
            .opacity(c.isPressed ? 0.7 : 1).contentShape(.rect)
    }
}

/// Una mancha de luz. Con degradado y no con «blur», que en las imágenes guardadas no sale.
struct Luz: View {
    let color: Color, radio: CGFloat
    var body: some View {
        RadialGradient(colors: [color, color.opacity(0.45), .clear], center: .center, startRadius: 0, endRadius: radio).frame(
            width: radio * 2, height: radio * 2
        ).allowsHitTesting(false)
    }
}

/// La noche de tu mundo, un poco más callada: aquí hay mucho que leer.
struct FondoDelCuatri: View {
    let ahora: Date
    var body: some View { Noche(ahora).equatable().overlay(.black.opacity(0.42)).clipped() }
}

/// Un número que sube mientras se anima.
private struct Sube: View, Animatable {
    var parte: Double
    let hasta: Int, texto: (Int) -> String
    var animatableData: Double {
        get { parte }
        set { parte = newValue }
    }
    var body: some View { Text(texto(Int((Double(hasta) * parte).rounded()))) }
}

struct LaminaDelCuatri: View {
    let c: Cuatri, sube: Double
    var estrecho = false
    @State private var encima: Date?
    var body: some View {
        VStack(alignment: .leading, spacing: estrecho ? 22 : 30) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Tu primer cuatri").font(.system(size: 17, weight: .semibold)).foregroundStyle(Tono.acento)
                HStack(alignment: .lastTextBaseline, spacing: 12) {
                    Sube(parte: sube, hasta: c.min / 60) { Cuatri.miles($0) }.font(
                        .rotulo(estrecho ? 84 : 128, .bold).monospacedDigit()
                    ).kerning(-3)
                    Text("horas").font(.rotulo(estrecho ? 26 : 38)).foregroundStyle(
                        .white.opacity(0.75))
                }
                .padding(.vertical, estrecho ? -8 : -16)
                Text(
                    "de uni con Claude desde el \(Fechas.cal.component(.day, from: c.desde)) de \(Self.mes(c.desde)). Son \(max(1, c.min / 1440)) días enteros, con sus noches."
                ).font(.system(size: 17)).foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    ForEach([40, 32, 26, 20, 15], id: \.self) { l in
                        MapaDeDias(
                            desde: c.desde, hasta: c.hasta, dias: c.dias, lado: CGFloat(l), color: Tono.acento, vacio: .white.opacity(0.07),
                            encima: $encima)
                    }
                }
                Text(encima.map { MapaDeDias.dice($0, c) } ?? "Un cuadro por día. Los más claros, los que más.").font(.callout)
                    .foregroundStyle(.white.opacity(0.6))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: estrecho ? 2 : 4), spacing: 14) {
                dato("📝", c.apuntes, "clases con sus apuntes"); dato("🗣️", c.palabras, "palabras de vocabulario")
                dato("🔥", c.racha, "días seguidos, tu mejor racha"); dato("📅", c.dias.count, "días en los que estudiaste")
            }
            if c.horas.count == 24, let p = c.punta { horas(p) }
            if !c.proyectos.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Y además has montado").font(.system(size: 17, weight: .semibold))
                    FilaQueBaja(hueco: 8) {
                        ForEach(c.proyectos, id: \.nombre) { p in
                            Text(p.nombre).font(.system(size: 14, weight: .medium)).padding(.horizontal, 13).padding(.vertical, 7)
                                .background(.white.opacity(0.1), in: Pastilla())
                        }
                    }
                }
            }
        }
        .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading)
    }
    private static func mes(_ d: Date) -> String { Fechas.larga(d).components(separatedBy: " de ").last ?? "" }
    private func dato(_ e: String, _ n: Int, _ t: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: Dibujo.simbolo(e) ?? "sparkles").font(.system(size: 20)).opacity(0.8).frame(height: 26)
            Sube(parte: sube, hasta: n) { Cuatri.miles($0) }.font(.rotulo(34, .bold).monospacedDigit())
            Text(t).font(.callout).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16).frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading).background(
            .white.opacity(0.07), in: .rect(cornerRadius: Estilo.radio(18)))
    }
    /// A qué horas: su día empieza a las 5, así que la madrugada va al final.
    private func horas(_ p: Int) -> some View {
        let orden = (0..<24).map { ($0 + 5) % 24 }, tope = CGFloat(max(1, c.horas.max() ?? 1)), punta = Set((0..<3).map { (p + $0) % 24 })
        return VStack(alignment: .leading, spacing: 10) {
            Text("Tu hora punta: \(Text(verbatim: "de \(p):00 a \((p + 3) % 24):00").foregroundStyle(Tono.acento))").font(
                .system(size: 17, weight: .semibold))
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(orden, id: \.self) { h in
                    VStack(spacing: 5) {
                        UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4).fill(
                            punta.contains(h) ? Tono.acento : .white.opacity(0.28)
                        ).frame(height: max(2, 84 * CGFloat(c.horas[h]) / tope * sube))
                        Text([8, 12, 16, 20, 0].contains(h) ? "\(h):00" : " ").font(.system(size: 10).monospacedDigit()).foregroundStyle(
                            .white.opacity(0.6)
                        ).fixedSize().frame(width: 1)
                    }
                    .frame(maxWidth: .infinity).help("De \(h):00 a \((h + 1) % 24):00 · \(Fechas.duracion(c.horas[h]))")
                }
            }
            .frame(height: 104, alignment: .bottom)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Tu hora punta, de \(p) a \((p + 3) % 24)")
    }
    #if os(macOS)
        static func png(_ c: Cuatri) -> Data? {
            let antes = Lienzo.alMomento
            Lienzo.alMomento = true  // en una imagen no hay un «luego»: el bosque se pinta ya
            defer { Lienzo.alMomento = antes }
            return Foto.png(
                LaminaDelCuatri(c: c, sube: 1).padding(48).frame(width: 1000).background { FondoDelCuatri(ahora: c.hasta) }.environment(
                    \.colorScheme, .dark), ancho: 1000, oscuro: true)
        }
        static func guardar(_ c: Cuatri) {
            let p = NSSavePanel(); p.nameFieldStringValue = "mi-primer-cuatri.png"; p.allowedContentTypes = [.png]
            guard p.runModal() == .OK, let u = p.url, let d = png(c) else { return }
            try? d.write(to: u); NSWorkspace.shared.activateFileViewerSelecting([u])
        }
    #endif
}

/// Cosas en fila que bajan a la siguiente línea cuando no caben.
struct FilaQueBaja: Layout {
    var hueco: CGFloat = 8
    private func coloca(_ ancho: CGFloat, _ s: Subviews) -> ([CGPoint], CGSize) {
        var x: CGFloat = 0, y: CGFloat = 0, alto: CGFloat = 0, llega: CGFloat = 0, p: [CGPoint] = []
        for v in s {
            let t = v.sizeThatFits(.unspecified)
            if x > 0 && x + t.width > ancho { x = 0; y += alto + hueco; alto = 0 }
            p.append(CGPoint(x: x, y: y)); x += t.width + hueco; alto = max(alto, t.height); llega = max(llega, x - hueco)
        }
        return (p, CGSize(width: llega, height: y + alto))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        coloca(proposal.width ?? .infinity, subviews).1
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v, p) in zip(subviews, coloca(b.width, subviews).0) {
            v.place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: .unspecified)
        }
    }
}

// constelacion.swift — «Lo que Claude sabe de ti» (25 dic 2026): cada carpeta, una constelación; cada estrella, algo que recuerda o que sabe
// hacer; los hilos, lo que tiene que ver con qué. Lo cuenta el panel (constelacion.py), sin las carpetas privadas, y no sale de este Mac.
import SwiftUI

struct Cielo {
    struct Estrella: Identifiable {
        let id: String, nombre: String, clave: String, que: String, hace: Bool, palabras: Int, cuando: Date?, grupo: Int
        var sitio = CGPoint.zero  // de 0 a 1, dentro del cielo
        /// Cuanto más sabe, más brilla; sin que ninguna tape a las demás.
        var radio: CGFloat { 3.5 + min(6, CGFloat(sqrt(Double(palabras))) / 9) }
    }
    struct Grupo: Identifiable { let id: Int, nombre: String, emoji: String, carpeta: String, centro: CGPoint, alcance: CGFloat }
    // dibujo: las líneas de cada constelación
    var grupos: [Grupo] = [], estrellas: [Estrella] = [], hilos: [(Int, Int)] = [], dibujo: [(Int, Int)] = []

    static let ancho: CGFloat = 1000, alto: CGFloat = 640  // en estas medidas se reparte; luego se estira a la ventana
    init(_ j: J) {
        let gs = j["grupos"].l
        for (i, g) in gs.enumerated() {
            let l = g["estrellas"].l, r = Self.alcance(l.count), donde = Self.centro(i, de: gs.count)
            // Las grandes, un poco hacia dentro: que ninguna estrella se salga del cielo
            let c = CGPoint(
                x: min(Self.ancho - r * 1.15 - 12, max(r * 1.15 + 12, donde.x)), y: min(Self.alto - r - 12, max(r + 12, donde.y)))
            grupos.append(Grupo(id: i, nombre: g["nombre"].s, emoji: g["emoji"].s, carpeta: g["carpeta"].s, centro: c, alcance: r))
            let base = estrellas.count
            for (k, e) in l.enumerated() {
                // En espiral, como las pipas de un girasol: llenan el sitio sin pisarse y siempre caen igual
                let a = Double(k) * 2.399963 + Double(i) * 1.7, d = r * CGFloat(sqrt((Double(k) + 0.6) / Double(max(1, l.count))))
                var x = Estrella(
                    id: e["id"].s, nombre: e["nombre"].s, clave: e["clave"].s, que: e["que"].s, hace: e["tipo"].s == "hace",
                    palabras: e["palabras"].n, cuando: Fechas.lee(e["cuando"].s), grupo: i)
                x.sitio = CGPoint(x: (c.x + cos(a) * d * 1.15) / Self.ancho, y: (c.y + sin(a) * d) / Self.alto)
                estrellas.append(x)
            }
            dibujo += Self.une(Array(estrellas[base...]).map(\.sitio)).map { ($0.0 + base, $0.1 + base) }
        }
        let donde = Dictionary(estrellas.enumerated().map { ($1.id, $0) }) { a, _ in a }
        hilos = j["hilos"].l.compactMap { h in
            guard h.l.count == 2, let a = donde[h.l[0].s], let b = donde[h.l[1].s] else { return nil }; return (a, b)
        }
    }
    static func alcance(_ n: Int) -> CGFloat { n < 2 ? 14 : 22 + 13 * CGFloat(sqrt(Double(n))) }
    /// La primera, en el centro; las demás, alrededor, alternando cerca y lejos para que no hagan una fila.
    static func centro(_ i: Int, de n: Int) -> CGPoint {
        guard i > 0 else { return CGPoint(x: ancho / 2, y: alto / 2) }
        let a = -Double.pi / 2 + 0.55 + 2 * .pi * Double(i - 1) / Double(max(1, n - 1)), k = n > 7 && i % 2 == 0 ? 0.9 : 1.0
        return CGPoint(x: ancho / 2 + cos(a) * 385 * k, y: alto / 2 + sin(a) * 225 * k)
    }
    /// Las líneas de una constelación: cada estrella con la más cercana de las que ya están unidas.
    static func une(_ p: [CGPoint]) -> [(Int, Int)] {
        guard p.count > 1 else { return [] }
        let lejos = { (a: Int, b: Int) in hypot((p[a].x - p[b].x) * ancho, (p[a].y - p[b].y) * alto) }
        var dentro = [0], fuera = Array(1..<p.count), out: [(Int, Int)] = []
        while !fuera.isEmpty {
            var mejor = (dentro[0], fuera[0])
            for a in dentro { for b in fuera where lejos(a, b) < lejos(mejor.0, mejor.1) { mejor = (a, b) } }
            out.append(mejor); dentro.append(mejor.1); fuera.removeAll { $0 == mejor.1 }
        }
        return out
    }
    func vecinas(_ i: Int) -> [Int] { hilos.compactMap { $0.0 == i ? $0.1 : $0.1 == i ? $0.0 : nil } }
}

struct VistaCielo: View {
    @Environment(Modelo.self) var m
    @Environment(\.accessibilityReduceMotion) var quieto
    @State private var cielo: Cielo?
    @State private var fallo: String?
    @State private var elegida: Int?
    @State private var encima: Int?
    @State private var nace = 0.0
    private static let colores: [Color] = [
        0xfdf3cf, 0x9ec5ff, 0xb9a7ff, 0x7fe0b8, 0xffc48a, 0xff9fb2, 0x8fe3ef, 0xd8e58a, 0xe6b3ff, 0xffd9a8, 0xa8d8ff, 0xc9f0c0,
    ]
    .map { Color($0, $0) }
    private func color(_ g: Int) -> Color { Self.colores[g % Self.colores.count] }

    /// `dado`: ya traído, para las fotos del paseo.
    init(dado: Cielo? = nil) { _cielo = State(initialValue: dado); _nace = State(initialValue: dado == nil ? 0 : 1) }

    var body: some View {
        VStack(spacing: 0) {
            Titulo("What Claude knows about you", nota).padding(.top, 34).padding(.horizontal, 60)
            GeometryReader { g in
                ZStack {
                    if let cielo {
                        lineas(cielo, g.size)
                        ForEach(cielo.grupos) { nombre($0, g.size) }
                        ForEach(Array(cielo.estrellas.enumerated()), id: \.element.id) { i, e in estrella(i, e, g.size) }
                    } else if let fallo {
                        Text(fallo).foregroundStyle(.white.opacity(0.8))
                    } else {
                        ProgressView().controlSize(.small).tint(.white)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect).onTapGesture {
                    withAnimation(.snappy) { elegida = nil }
                }
            }
            .padding(.horizontal, 30).padding(.vertical, 12)
            pie.frame(minHeight: 132, alignment: .bottom).padding(.horizontal, 30).padding(.bottom, 24)
        }
        .foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity).background {
            Noche(m.ahora).equatable().ignoresSafeArea()
        }
        .overlay(alignment: .topTrailing) { BotonCerrar { salir() }.padding(18) }
        .environment(\.colorScheme, .dark).onExitCommand { if elegida != nil { elegida = nil } else { salir() } }
        .task {
            guard cielo == nil else { return }
            do { cielo = Cielo(try await Panel.constelacion()) } catch { fallo = error.localizedDescription }
            if quieto { nace = 1 } else { withAnimation(.easeOut(duration: 1.3)) { nace = 1 } }
        }
    }
    private var nota: String {
        guard let c = cielo else { return "Looking at the sky…" }
        let sabe = c.estrellas.filter { !$0.hace }.count, hace = c.estrellas.count - sabe
        if c.estrellas.isEmpty { return "Nothing yet. It’ll fill up as you work with it." }
        return "\(sabe) \(sabe == 1 ? "thing it remembers" : "things it remembers")" + (hace > 0 ? " and \(hace) it knows how to do" : "")
            + ". Tap a star."
    }
    private func en(_ p: CGPoint, _ s: CGSize) -> CGPoint { CGPoint(x: p.x * s.width, y: p.y * s.height) }

    private func lineas(_ c: Cielo, _ s: CGSize) -> some View {
        let sola = elegida ?? encima
        return Canvas { g, _ in
            for (a, b) in c.dibujo {
                var p = Path(); p.move(to: en(c.estrellas[a].sitio, s)); p.addLine(to: en(c.estrellas[b].sitio, s))
                g.stroke(p, with: .color(color(c.estrellas[a].grupo).opacity(sola == nil ? 0.32 : 0.16)), lineWidth: 1)
            }
            for (a, b) in c.hilos where a == sola || b == sola || c.estrellas[a].grupo != c.estrellas[b].grupo {
                let mia = a == sola || b == sola, x = en(c.estrellas[a].sitio, s), y = en(c.estrellas[b].sitio, s)
                var p = Path(); p.move(to: x)
                p.addQuadCurve(to: y, control: CGPoint(x: (x.x + y.x) / 2 + (y.y - x.y) * 0.14, y: (x.y + y.y) / 2 - (y.x - x.x) * 0.14))
                g.stroke(
                    p, with: .color(.white.opacity(mia ? 0.75 : sola == nil ? 0.11 : 0.05)),
                    style: StrokeStyle(lineWidth: mia ? 1.4 : 1, dash: mia ? [] : [2, 5]))
            }
        }
        .opacity(nace).allowsHitTesting(false).accessibilityHidden(true)
    }
    private func nombre(_ g: Cielo.Grupo, _ s: CGSize) -> some View {
        Text(g.nombre).font(.callout.weight(.semibold)).foregroundStyle(
            color(g.id)
        )
        .shadow(color: .black.opacity(0.7), radius: 4)
        .position(x: g.centro.x / Cielo.ancho * s.width, y: min(s.height - 8, (g.centro.y + g.alcance + 24) / Cielo.alto * s.height))
        .opacity(nace).allowsHitTesting(false)
    }
    private func estrella(_ i: Int, _ e: Cielo.Estrella, _ s: CGSize) -> some View {
        let sola = elegida ?? encima, suya = sola.map { $0 == i || cielo?.vecinas($0).contains(i) == true } ?? true,
            r = e.radio * (sola == i ? 1.35 : 1)
        return Button {
            withAnimation(.snappy) { elegida = elegida == i ? nil : i }
        } label: {
            ZStack {
                Circle().fill(color(e.grupo).opacity(0.28)).frame(width: r * 4, height: r * 4).blur(radius: r * 0.8)
                if e.hace {
                    Rectangle().fill(color(e.grupo)).frame(width: r * 1.7, height: r * 1.7).rotationEffect(.degrees(45))
                } else {
                    Circle().fill(.white).frame(width: r * 2, height: r * 2).overlay { Circle().stroke(color(e.grupo), lineWidth: 1.5) }
                }
                if elegida == i { Circle().stroke(.white, lineWidth: 1.5).frame(width: r * 2 + 10, height: r * 2 + 10) }
            }
            .frame(width: 26, height: 26).contentShape(.circle)
        }
        .buttonStyle(.plain).help(e.nombre).accessibilityLabel("Star: \(e.nombre)")
        .opacity((suya ? 1 : 0.3) * nace).scaleEffect(0.3 + 0.7 * nace).position(en(e.sitio, s))
        .onHover { si in if si { encima = i } else if encima == i { encima = nil } }
    }

    // MARK: Abajo, lo que dice la elegida
    @ViewBuilder private var pie: some View {
        if let cielo, let i = elegida ?? encima, cielo.estrellas.indices.contains(i) {
            let e = cielo.estrellas[i], g = cielo.grupos[e.grupo], v = cielo.vecinas(i)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(e.nombre).font(.title3.weight(.semibold)).lineLimit(1)
                    Text(
                        "\(g.nombre) · \(e.hace ? "knows how to do it" : "remembers it")\(e.cuando.map { " · last touched " + Fechas.corta($0) } ?? "")"
                    ).font(.callout)
                        .foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                }
                if !e.que.isEmpty {
                    Text(e.que).foregroundStyle(.white.opacity(0.85)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    if e.hace {
                        Button("Ask for it") {
                            salir(); Claude.abrir(g.carpeta, "/\(e.clave) ")
                        }.buttonStyle(BotonNoche(fuerte: true))
                    } else {
                        Button("This is no longer true") {
                            salir();
                            Claude.abrir(g.carpeta, "In your memory “\(e.nombre)” (\(e.id)) something is no longer true. The right version is: ")
                        }.buttonStyle(BotonNoche(fuerte: true)).help("Opens Claude to correct it")
                    }
                    Button("Read it in full") { NSWorkspace.shared.open(URL(fileURLWithPath: e.id)) }.buttonStyle(BotonNoche())
                    ForEach(v.prefix(3), id: \.self) { k in
                        Button("→ \(cielo.estrellas[k].nombre)") { withAnimation(.snappy) { elegida = k } }.buttonStyle(.plain).font(
                            .callout
                        )
                        .foregroundStyle(color(cielo.estrellas[k].grupo)).lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: 830, alignment: .leading).enLaNoche(16)
        } else if cielo?.estrellas.isEmpty == false {
            HStack(spacing: 18) {
                HStack(spacing: 7) {
                    Circle().fill(.white).frame(width: 9, height: 9); Text("What it remembers")
                }
                HStack(spacing: 7) {
                    Rectangle().fill(.white).frame(width: 8, height: 8).rotationEffect(.degrees(45)); Text("What it knows how to do")
                }
                Text("Private folders aren’t looked at, and none of this leaves your Mac.")
            }
            .font(.callout).foregroundStyle(.white.opacity(0.6))
        }
    }
    private func salir() { withAnimation(.smooth(duration: 0.25)) { m.verCielo = false } }
}

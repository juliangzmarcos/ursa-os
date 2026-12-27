// bosque-lejos.swift — el modo mesa del Bosque: el bosque entero, con el oso andando por el día, y lo que se mueve por encima según la hora y
// la estación: sombras de nubes y pájaros, luciérnagas, copos u hojas.
#if os(macOS)
    import SwiftUI

    struct BosqueDeLejos: View {
        let d: DeLejos
        @State private var hecho: Pintado?
        private var rueda: Bool { RelojAMano.yo.van != nil }
        /// Al grabar son siempre los dos mismos: se recuerdan.
        @MainActor private static var hechos: [Vista: Pintado] = [:]
        private func trae(_ v: Vista) -> Pintado? {
            guard rueda else { return Lienzo.trae(v) }
            if Self.hechos[v] == nil { Self.hechos[v] = Lienzo.trae(v) }
            return Self.hechos[v]
        }
        var body: some View {
            GeometryReader { g in
                let k = DeLejos.escala(g.size), z = 1.42 * k, s = g.size,
                    caja = CGRect(x: s.width * 0.05, y: s.height * 0.50, width: s.width * 0.88, height: s.height * 0.39),
                    v = Vista(s, d.t, sendero: caja, conLago: false)
                ZStack(alignment: .topLeading) {
                    Tono.fondo
                    if let q = Lienzo.alMomento ? trae(v) : hecho {
                        Image(decorative: q.nitido, scale: q.vista.escala).resizable().scaledToFill().frame(
                            width: s.width, height: s.height
                        ).clipped()
                            .id(q.vista).transition(.opacity)
                    }
                    // A cámara rápida: el mismo bosque, con la otra luz encima
                    if RelojAMano.yo.cae > 0, let q = trae(v.con(.tarde)) {
                        Image(decorative: q.nitido, scale: q.vista.escala).opacity(RelojAMano.yo.cae)
                    }
                    AireDelBosque(epoca: v.epoca, noche: v.luz == .noche)
                    LinearGradient(
                        colors: [.black.opacity(0.58), .black.opacity(0.30), .black.opacity(0)], startPoint: .top, endPoint: .bottom
                    ).frame(
                        height: s.height * 0.62)
                    Sendero(caja: CGRect(x: caja.minX / z, y: caja.minY / z, width: caja.width / z, height: caja.height / z), deLejos: true)
                        .frame(width: s.width / z, height: s.height / z).scaleEffect(z, anchor: .topLeading)
                        // Más pequeño que una pantalla, el sendero mide más que la ventana y descoloca lo escrito: al grabar, solo lo que se ve
                        .frame(width: rueda ? s.width : nil, height: rueda ? s.height : nil, alignment: .topLeading)
                    HStack(alignment: .top, spacing: 60 * k) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(d.hora).font(.system(size: 232 * k, weight: .medium)).kerning(-10 * k).monospacedDigit().cambiaSola(d.hora)
                                .frame(height: 200 * k)
                            Text(d.fecha).font(.system(size: 27 * k, weight: .medium)).padding(.leading, 12 * k).padding(.top, 12 * k)
                        }.fixedSize()
                        VStack(alignment: .leading, spacing: 7 * k) {
                            Text(d.ahora.arriba).font(.system(size: 27 * k, weight: .medium)).opacity(0.92)
                            Text(d.ahora.titulo).font(.system(size: 62 * k, weight: .medium)).kerning(-1.2 * k).lineLimit(2)
                                .minimumScaleFactor(0.6)
                            if !d.ahora.detalle.isEmpty { Text(d.ahora.detalle).font(.system(size: 27 * k)).opacity(0.94).lineLimit(2) }
                            if let a = d.ahora.avance {
                                Capsule().fill(.white.opacity(0.28)).overlay(alignment: .leading) {
                                    GeometryReader { q in Capsule().fill(.white).frame(width: q.size.width * min(1, max(0.02, a))) }
                                }.frame(maxWidth: 420 * k).frame(height: 7 * k).padding(.top, 9 * k)
                            }
                        }.padding(.top, 30 * k)
                    }.modifier(SobreElBosque()).padding(.leading, 64 * k).padding(.trailing, 50 * k).padding(.top, 58 * k)
                }
                .task(id: v) {
                    guard !Lienzo.alMomento else { return }
                    if hecho != nil { try? await Task.sleep(for: .milliseconds(300)) }  // solo el último tamaño
                    guard !Task.isCancelled, let p = await Task.detached(priority: .userInitiated, operation: { Lienzo.trae(v) }).value,
                        !Task.isCancelled
                    else { return }
                    withAnimation(.easeInOut(duration: 0.8)) { hecho = p }
                }
            }
        }
    }

    /// Al grabar no hay animación que valga: cada capa se deja donde iría ya, a `prisa` veces su velocidad. Si no se graba, no se toca.
    extension [CALayer] {
        @MainActor fileprivate func rodando(_ prisa: Double) -> [CALayer] {
            guard let van = RelojAMano.yo.van else { return self }
            func pon(_ l: CALayer) {
                for q in l.animationKeys() ?? [] {
                    guard let a = l.animation(forKey: q) as? CAKeyframeAnimation, let v = a.values, v.count > 1 else { continue }
                    let u = ((a.timeOffset + van * prisa) / a.duration).truncatingRemainder(dividingBy: 1) * Double(v.count - 1),
                        i = Swift.min(v.count - 2, Int(u)), f = u - Double(i)
                    if let a = v[i] as? CGPoint, let b = v[i + 1] as? CGPoint {
                        l.setValue(NSValue(point: CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)), forKeyPath: q)
                    } else if let a = v[i] as? Double, let b = v[i + 1] as? Double {
                        l.setValue(a + (b - a) * f, forKeyPath: q)
                    }
                }
                l.sublayers?.forEach(pon)
            }
            forEach(pon); return self
        }
    }

    struct AireDelBosque: View {
        let epoca: Paisaje.Epoca, noche: Bool
        var body: some View {
            ZStack {
                if !noche {
                    Deriva(clave: "nubes") { Self.nubes($0).rodando(30) }
                    CadaRato(cada: 46, dura: 24, cuadros: 15) { u, vez in Canvas { c, s in Self.pajaros(c, s, u, vez) } }
                }
                switch epoca {
                case .invierno: Deriva(clave: "copos", monta: Self.copos)
                case .otono: Deriva(clave: "hojas") { Self.hojas($0, [0xd9822b, 0xc4502a, 0xe0b03c], 26) }
                case .primavera: Deriva(clave: "petalos") { Self.hojas($0, [0xf6c6d6, 0xffffff], 20).rodando(3) }
                case .verano: EmptyView()
                }
                if noche, epoca != .invierno { Deriva(clave: "luciernagas", monta: Self.luciernagas) }
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
        /// Las sombras de las nubes, cruzando despacio.
        private static func nubes(_ s: CGSize) -> [CALayer] {
            var z = Dado(19)
            return (0..<4).map { i in
                let w = z.entre(760, 1300), l = CALayer(sombra, CGRect(x: 0, y: 0, width: w, height: w * 0.6)), x = z.entre(0, 1)
                l.position.y = s.height * (0.15 + 0.24 * Double(i))
                l.lleva("position.x", [-w / 2, s.width + w / 2], (s.width + w) / z.entre(9, 15), desde: x, cuadros: 15); return l
            }
        }
        private static let sombra = CGImage.pintada(CGSize(width: 300, height: 180), escala: 1) { c in
            let g = CGGradient(
                colorsSpace: nil, colors: [CGColor(gray: 0, alpha: 0.20), CGColor(gray: 0, alpha: 0)] as CFArray, locations: [0.1, 1])!
            for (x, y, r) in [(85.0, 82.0, 78.0), (140, 104, 74), (196, 84, 82), (232, 96, 60), (120, 66, 60)] {
                c.drawRadialGradient(
                    g, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
            }
        }
        /// Una bandada cada tres cuartos de minuto, con su sombra en las copas.
        private static func pajaros(_ c: GraphicsContext, _ s: CGSize, _ u: Double, _ vez: Int) {
            let t = u * 24; var z = Dado(UInt64(vez + 3)); let alto = z.entre(0.25, 0.75), rumbo = z.entre(-0.25, 0.25)
            let o = CGPoint(x: -90 + (s.width + 180) * u, y: s.height * (alto + rumbo * (u - 0.5)))
            for i in 0..<7 {
                let lado = i % 2 == 0 ? 1.0 : -1, fila = Double((i + 1) / 2), p = CGPoint(x: o.x - fila * 21, y: o.y + lado * fila * 15),
                    ala = 3 + 4 * sin(t * 7 + Double(i) * 0.8)
                for (dx, dy, k) in [(16.0, 24.0, Color.black.opacity(0.28)), (0, 0, .white)] {
                    let q = CGPoint(x: p.x + dx, y: p.y + dy)
                    c.fill(
                        Path {  // el cuerpo delante y las alas hacia atrás, que se abren y se cierran
                            $0.move(to: CGPoint(x: q.x + 5, y: q.y))
                            for lado in [-1.0, 1] {
                                $0.addQuadCurve(
                                    to: CGPoint(x: q.x - 7, y: q.y + lado * (7 + ala)), control: CGPoint(x: q.x + 1, y: q.y + lado * 5))
                                $0.addQuadCurve(to: CGPoint(x: q.x - 3, y: q.y), control: CGPoint(x: q.x - 2, y: q.y + lado * 4))
                                if lado < 0 { $0.addLine(to: CGPoint(x: q.x + 5, y: q.y)) }
                            }
                        }, with: .color(k))
                }
            }
        }
        /// Cada luciérnaga da vueltas cerca de su sitio y se enciende a su ritmo.
        private static func luciernagas(_ s: CGSize) -> [CALayer] {
            var z = Dado(5)
            return (0..<46).map { _ in
                let o = CGPoint(x: z.tira() * s.width, y: z.tira() * s.height), v = z.entre(0.5, 1.1),
                    l = CALayer(brillo, CGRect(x: 0, y: 0, width: 30, height: 30))
                let vuelta = (0...16).map { i -> Any in
                    let a = Double(i) / 16 * Double.vuelta; return CGPoint(x: Double(o.x) + sin(a) * 34, y: Double(o.y) + cos(a) * 26)
                }
                l.lleva("position", vuelta, 33 / v, desde: z.tira(), cuadros: 12)
                l.lleva(
                    "opacity", (0...24).map { (i: Int) -> Double in pow(max(0, sin(Double(i) / 24 * Double.vuelta)), 3) }, 6.28 / v,
                    desde: z.tira(), cuadros: 12);
                return l
            }
        }
        private static let brillo = CGImage.pintada(CGSize(width: 30, height: 30)) { c in
            let
                g = CGGradient(
                    colorsSpace: nil, colors: [Pigmento(0xf2f08a).cg(0.62), Pigmento(0xf2f08a).cg(0)] as CFArray, locations: [0, 1])!,
                o = CGPoint(x: 15, y: 15)
            c.drawRadialGradient(g, startCenter: o, startRadius: 0, endCenter: o, endRadius: 15, options: [])
            c.setFillColor(Pigmento(0xfffcd0).cg()); c.fillEllipse(in: CGRect(x: 13.1, y: 13.1, width: 3.8, height: 3.8))
        }
        /// Por dónde cae algo: de arriba abajo, meciéndose y con un poco de viento. Entero dura lo que tarda en cruzar.
        private static func cae(_ s: CGSize, _ r: Double, _ z: inout Dado) -> (camino: [Any], dura: Double) {
            let dura = (s.height + 40) / (13 + r * 9), viento = dura * 7, x = z.tira() * (s.width + viento) - viento, a = z.entre(0, 6.28)
            return (
                (0...60).map { i -> Any in
                    let f = Double(i) / 60, t = f * dura; return CGPoint(x: x + t * 7 + sin(t * 0.6 + a) * 12, y: -20 + (s.height + 40) * f)
                }, dura
            )
        }
        private static func copos(_ s: CGSize) -> [CALayer] {
            var z = Dado(31)
            return (0..<110).map { _ in
                let r = z.entre(1.1, 2.9), l = CALayer(0xffffff, CGRect(x: 0, y: 0, width: r * 2, height: r * 2), r), q = cae(s, r, &z)
                l.opacity = 0.85; l.lleva("position", q.camino, q.dura, desde: z.tira(), cuadros: 20); return l
            }
        }
        /// Hojas (o pétalos) que caen dando vueltas: fuera va el camino y el giro, y dentro la hoja, que se pone de canto.
        private static func hojas(_ s: CGSize, _ colores: [UInt32], _ n: Int) -> [CALayer] {
            var z = Dado(31)
            return (0..<n).map { i in
                let r = z.entre(1.1, 2.9), l = CALayer(), w = r * 4.2, h = r * 2.2, q = cae(s, r, &z)
                l.frame = CGRect(x: 0, y: 0, width: w, height: h); l.lleva("position", q.camino, q.dura, desde: z.tira(), cuadros: 20)
                l.lleva("transform.rotation.z", [0, 2 * Double.pi], 6.28 / (0.6 + r * 0.2), desde: z.tira(), cuadros: 20)
                let hoja = CAShapeLayer(); hoja.frame = l.bounds; hoja.path = CGPath(ellipseIn: l.bounds, transform: nil);
                hoja.fillColor = Pigmento(colores[i % colores.count]).cg(0.95)
                hoja.lleva(
                    "transform.scale.y", (0...12).map { 0.35 + 0.65 * abs(sin(Double($0) / 12 * Double.pi)) }, 3.5, desde: z.tira(),
                    cuadros: 20)
                l.addSublayer(hoja); return l
            }
        }
    }
#endif

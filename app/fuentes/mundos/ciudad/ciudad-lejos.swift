// ciudad-lejos.swift — el modo mesa de la Ciudad: la hora es un rótulo de neón en lo alto de una azotea; debajo, un luminoso de bombillas va
// diciendo lo que viene. Pasan un avión y el tren, y alguien enciende o apaga una luz.
#if os(macOS)
    import SwiftUI

    struct CiudadDeLejos: View {
        let d: DeLejos
        var body: some View {
            GeometryReader { g in
                let k = DeLejos.escala(g.size), s = g.size
                ZStack(alignment: .top) {
                    Horizonte(luna: Luna.fase(d.t), lunaEn: CGPoint(x: 0.90, y: 0.12), alto: 0.52).equatable()
                    LinearGradient(
                        colors: [.clear, Color(0x0a1230, 0x0a1230).opacity(0.86)], startPoint: UnitPoint(x: 0.5, y: 0.42), endPoint: .bottom
                    )
                    LoQuePasa().frame(width: s.width, height: s.height)
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        Rotulo(d: d, k: k)
                        Andamio().stroke(Color(0x2c3c6d, 0x2c3c6d), style: StrokeStyle(lineWidth: 5 * k, lineCap: .round)).frame(
                            width: 860 * k, height: 62 * k)
                        Luminoso(texto: Self.letrero(d), k: k).frame(width: min(s.width - 60 * k, 1240 * k), height: 74 * k)
                        VStack(spacing: 6 * k) {
                            Text(d.ahora.arriba.uppercased()).font(.rotulo(26 * k)).kerning(3 * k).foregroundStyle(Tono.acento)
                            Text(d.ahora.titulo).font(.rotulo(76 * k)).lineLimit(1).minimumScaleFactor(0.5)
                            if !d.ahora.detalle.isEmpty {
                                Text(d.ahora.detalle).font(.system(size: 28 * k, weight: .medium)).opacity(0.85).lineLimit(1)
                            }
                            if let a = d.ahora.avance { Plantas(avance: a, k: k).padding(.top, 18 * k) }
                        }.foregroundStyle(Color(0xf4efe0, 0xf4efe0)).padding(.top, 36 * k)
                        Spacer(minLength: 0)
                    }.padding(.horizontal, 40 * k)
                }
            }
        }
        /// Lo que viene, seguido. Si no hay nada, la fecha.
        static func letrero(_ d: DeLejos) -> String {
            let l = d.luego.map { "\($0.hora) \($0.titulo)" }
            return ((d.luego.first?.manana == true ? ["Tomorrow"] : l.isEmpty ? [] : ["After"]) + l + [d.fecha]).joined(
                separator: "   •   "
            ).uppercased()
        }
    }

    /// La hora en neón. Los dos puntos parpadean con los segundos y, de vez en cuando, falla un tubo.
    private struct Rotulo: View {
        let d: DeLejos, k: CGFloat
        var body: some View {
            let p = d.hora.split(separator: ":").map(String.init)
            EnMarcha(cuadros: 1) { ya in
                let enciende = Paletas.paradas || Int(ya.timeIntervalSinceReferenceDate) % 2 == 0
                HStack(spacing: 10 * k) {
                    Text(p.first ?? ""); Text(":").opacity(enciende ? 1 : 0.18).padding(.bottom, 34 * k); Text(p.last ?? "")
                }.font(.rotulo(300 * k)).monospacedDigit().neon(Tono.acento, fuerza: 1.5).frame(height: 264 * k)
            }
            .overlay {  // de vez en cuando, un tubo que falla
                CadaRato(cada: 41, dura: 0.7, cuadros: 9) { u, _ in Color(0x0a1128, 0x0a1128).opacity(Int(u * 6) % 2 == 0 ? 0.45 : 0) }
            }
            .padding(.horizontal, 46 * k).padding(.vertical, 14 * k).background {
                RoundedRectangle(cornerRadius: 10 * k).fill(Color(0x0a1128, 0x0a1128).opacity(0.62)).overlay {
                    RoundedRectangle(cornerRadius: 10 * k).strokeBorder(Color(0x3a4c86, 0x3a4c86), lineWidth: 3 * k)
                }
            }
        }
    }
    private struct Andamio: Shape {
        func path(in r: CGRect) -> Path {
            Path {
                let n = 6
                for i in 0...n {
                    let x = r.minX + r.width * CGFloat(i) / CGFloat(n); $0.move(to: CGPoint(x: x, y: r.minY));
                    $0.addLine(to: CGPoint(x: x, y: r.maxY))
                    guard i < n else { continue }
                    let y = r.minX + r.width * CGFloat(i + 1) / CGFloat(n); $0.move(to: CGPoint(x: x, y: i % 2 == 0 ? r.minY : r.maxY));
                    $0.addLine(to: CGPoint(x: y, y: i % 2 == 0 ? r.maxY : r.minY))
                }
            }
        }
    }

    /// Un letrero de bombillas: el texto pasa de derecha a izquierda, de bombilla en bombilla como los de verdad.
    private struct Luminoso: View {
        let texto: String, k: CGFloat
        var body: some View {
            let paso = max(2.4, 3.9 * k), ambar = Color(0xffb83d, 0xffb83d)
            GeometryReader { g in
                // La tira se dibuja una vez, ya con sus bombillas: va de una en una, así que siempre caen en su sitio
                let alto = (g.size.height / paso).rounded(.down) * paso
                Deriva(clave: "\(texto) \(k)") { s in
                    let letras = Text(texto).font(.custom("HelveticaNeue-CondensedBold", fixedSize: 52 * k)).kerning(3 * k).foregroundStyle(
                        ambar
                    ).fixedSize()
                    guard let ancho = CGImage.de(letras, escala: 1).map({ (CGFloat($0.width) / paso).rounded(.up) * paso }),
                        let tira = CGImage.de(
                            letras.frame(width: ancho, height: alto, alignment: .leading).mask { Bombillas(paso: paso) }.shadow(
                                color: ambar.opacity(0.55), radius: 7 * k))
                    else { return [] }
                    let hueco = (120 * k / paso).rounded() * paso, todo = ancho + hueco, n = Int((todo / paso).rounded())
                    return (0...Int(s.width / todo) + 1).map { i in
                        let l = CALayer(tira, CGRect(x: 0, y: 0, width: ancho, height: alto)),
                            x = CGFloat(i) * todo + ancho / 2 + (22 * k / paso).rounded() * paso
                        l.position.x = x;
                        l.lleva("position.x", (0..<n).map { x - CGFloat($0) * paso }, Double(n) / 14, aSaltos: true, cuadros: 15); return l
                    }
                }.background(alignment: .topLeading) { Bombillas(paso: paso).foregroundStyle(ambar.opacity(0.07)).frame(height: alto) }
            }
            .clipped().padding(.vertical, 5 * k).background(Color(0x07090f, 0x07090f), in: .rect(cornerRadius: 6 * k)).overlay {
                RoundedRectangle(cornerRadius: 6 * k).strokeBorder(Color(0x44537f, 0x44537f), lineWidth: 3 * k)
            }
        }
    }
    private struct Bombillas: View {
        let paso: CGFloat
        var body: some View {
            Canvas { c, s in
                var p = Path(); let r = paso * 0.40
                for y in stride(from: paso / 2, to: s.height, by: paso) {
                    for x in stride(from: paso / 2, to: s.width, by: paso) {
                        p.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                    }
                }
                c.fill(p, with: .foreground)
            }
        }
    }
    /// Lo que se lleva hecho: una fila de ventanas que se van encendiendo.
    private struct Plantas: View {
        let avance: Double, k: CGFloat
        var body: some View {
            let n = 24, van = Int((avance * Double(n)).rounded())
            HStack(spacing: 9 * k) {
                ForEach(0..<n, id: \.self) { i in
                    let si = i < van
                    RoundedRectangle(cornerRadius: 2 * k).fill(si ? Color(0xffd98a, 0xffd98a) : .white.opacity(0.10)).frame(
                        width: 17 * k, height: 23 * k
                    )
                    .shadow(color: si ? Color(0xffc65c, 0xffc65c).opacity(0.7) : .clear, radius: 6 * k)
                }
            }
        }
    }

    /// Un avión de lado a lado, el tren por el viaducto y las luces que se encienden y se apagan.
    private struct LoQuePasa: View {
        var body: some View {
            Deriva(clave: "pasa") { s in
                var z = Dado(11), l: [CALayer] = []
                for _ in 0..<26 {
                    let v = CALayer(0xffdc86, CGRect(x: z.entre(0, s.width), y: s.height * z.entre(0.62, 0.95), width: 6.5, height: 9)),
                        d = z.entre(24, 60)
                    v.opacity = 0.5;
                    v.lleva("opacity", [0, 0.8, 0.8, 0, 0], d, desde: z.entre(0, 1), tiempos: [0, 0.01, 0.4, 0.41, 1], cuadros: 8);
                    l.append(v)
                }
                let avion = CALayer(); avion.frame = CGRect(x: s.width * 0.7, y: s.height * 0.17, width: 12, height: 6)
                let roja = CALayer(0xff5a4a, CGRect(x: 6, y: 0.5, width: 5, height: 5), 2.5)
                roja.lleva("opacity", [1, 0], 1.25, aSaltos: true, cuadros: 8);
                avion.sublayers = [CALayer(0xffffff, CGRect(x: 0, y: 1.4, width: 3.2, height: 3.2), 1.6), roja]
                let de = CGPoint(x: s.width * 1.05, y: s.height * 0.16), a = CGPoint(x: -s.width * 0.05, y: s.height * 0.21)
                avion.lleva("position", [de, a, a], 58, desde: 0.3, tiempos: [0, 0.7, 1], cuadros: 30); l.append(avion)
                // El tren, abajo del todo, y su viaducto
                let y = s.height - 30, tren = CALayer(Self.tren, CGRect(x: s.width * 0.3, y: y - 7, width: 728, height: 23))
                tren.lleva("position.x", [-380, s.width + 420, s.width + 420], 44, desde: 0.2, tiempos: [0, 0.36, 1], cuadros: 60);
                l.append(tren)
                l.append(CALayer(0x05080f, CGRect(x: 0, y: y + 17, width: s.width, height: 4)))
                for x in stride(from: 40.0, through: s.width, by: 150) {
                    l.append(CALayer(0x05080f, CGRect(x: x, y: y + 17, width: 9, height: 20)))
                }
                return l
            }
        }
        private static let tren = CGImage.pintada(CGSize(width: 728, height: 23)) { c in
            func caja(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ k: UInt32) {
                c.setFillColor(Pigmento(k).cg());
                c.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil));
                c.fillPath()
            }
            for i in 0..<7 {
                let x = Double(i) * 104; caja(x, 0, 100, 23, 5, 0x182142)
                for j in 0..<6 { caja(x + 8 + Double(j) * 15, 9, 11, 9, 1.5, 0xffe9b0) }
            }
        }
    }
#endif

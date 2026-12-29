// instante.swift — un fotograma del edificio: los osos, las mesas que los tapan, el ascensor, la gente del café, los bocadillos, las luces de
// Navidad y la nieve. Todo lo que no se mueve ya está dibujado debajo (fachada.swift).
import SwiftUI

struct Instante {
    let torre: Torre, cuartos: [Cuarto], mesas: [Mesa?], toca: Mesa?, escribe: Bool, noche: Bool, nieve: Bool, navidad: Bool,
        noticias: Bool, ahora: Date
    let vida: Vida, quieto: Bool, k: Double
    /// Para grabar un vídeo: la planta donde espera el ascensor, solo para quien te lleva. Con ella puesta nadie sale de paseo.
    var espera: Double?
    /// También en el vídeo, al final: el café ha cerrado y no queda nadie en sus mesas.
    var cerrado = false
    private var libres: [String] { mesas.compactMap { $0 }.filter { $0.estado == .libre && $0.dias(ahora) == 0 && $0 != toca }.map(\.id) }
    static let tamano = 0.76

    func dibuja(_ c: GraphicsContext, _ t: Double) {
        let sitios = descansos, salen = Array(libres.prefix(sitios.count)), guia = mesas.first??.id, m = Materiales(noche: noche)
        var bocadillos: [(GraphicsContext) -> Void] = [], viajero: (quien: String, piso: Double, lleva: String)?
        for (i, x) in mesas.enumerated() {
            guard let x, x.estado != .privada, x.estado != .vacia else { continue }
            let h = torre.habitaciones[i], puerta = Quehacer.puerta(h.lado, ancho: h.ancho)
            // El organizador te lleva: sube en el ascensor hasta la planta de quien toca
            if escribe, x.id == guia, let j = mesas.firstIndex(of: toca), toca != x {
                vida.sale(x.id, por: puerta, t: t); viajero = (x.disfraz, Double(torre.habitaciones[j].planta), "👉");
                habitacion(c, i, x, nil, t); continue
            }
            if !quieto, espera == nil, let n = salen.firstIndex(of: x.id) {
                let p = Paseo(t, turno: n, de: salen.count), destino = sitios[n].arriba ? Double(torre.plantas.count) : 0
                switch p.tramo {
                case .dentro: break
                case .viaja(let ida):
                    vida.sale(x.id, por: puerta, t: t); if viajero == nil { viajero = (x.disfraz, ida ? destino : Double(h.planta), "") };
                    habitacion(c, i, x, nil, t); continue
                case .fuera:
                    vida.sale(x.id, por: puerta, t: t); habitacion(c, i, x, nil, t); fuera(c, x, en: sitios[n], p.lleva, t); continue
                }
            }
            let plan = Quehacer.plan(x, ancho: h.ancho, ahora: ahora, recibe: toca == x)
            guard let p0 = plan.pasos.first else { continue }
            let s =
                quieto
                ? Rutina.Sitio(p: p0.p, gesto: p0.gesto, hacia: 0, lleva: 0)
                : vida.sitio(x.id, plan.clave, plan.pasos, entra: puerta, t: t, prisa: plan.prisa) { torre.ruta(i, x.sala, de: $0, a: $1) }
            habitacion(c, i, x, s, t)
            let pies = torre.punto(i, s.p)
            if s.gesto == .saluda, plan.clave != "recibe", let p = x.preguntas.first {
                bocadillos.append { bocadillo($0, p.pide.isEmpty ? "¿Vienes un momento?" : p.pide, pies, h) }
            }
            if s.gesto == .teclea { bocadillos.append { Self.puntos($0, CGPoint(x: pies.x + 21, y: pies.y - 47), t) } }
            if !quieto, let f = vida.fiesta(x.id, trabaja: x.estado == .trabaja, t: t) { bocadillos.append { Self.confeti($0, pies, f) } }
        }
        // El de los paquetes, cuando el ascensor está libre
        let ronda = t.truncatingRemainder(dividingBy: 46), piso = Int(t / 46) * 7 % max(1, torre.plantas.count - 1) + 1
        if viajero == nil, !quieto, espera == nil, ronda > 16, ronda < 25 { viajero = ("reparto", Double(piso), "📦") }
        barandilla(c, m); calle(c, m, t, llega: quieto || ronda > 16 ? nil : ronda)
        if navidad { luces(c, t) }
        ascensor(c, m, viajero, t)
        for b in bocadillos { b(c) }
        if nieve && !quieto { copos(c, t) }
    }

    // -------------------------------------------------------------- dentro
    private func oso(_ c: GraphicsContext, _ quien: String, en p: CGPoint, _ s: Rutina.Sitio, _ t: Double, _ e: Double = tamano) {
        var d = c; d.translateBy(x: p.x, y: p.y); d.scaleBy(x: e, y: e)
        OsoEntero.dibuja(
            d, quien, Rutina.Sitio(p: .zero, gesto: s.gesto, hacia: s.hacia, lleva: s.lleva), t: quieto ? 1 : t, gorro: navidad)
    }
    private func habitacion(_ c: GraphicsContext, _ i: Int, _ x: Mesa, _ s: Rutina.Sitio?, _ t: Double) {
        let h = torre.habitaciones[i], v = torre.mirada(i), alto = torre.alto(i),
            hueco = Path {
                $0.addLines(torre.hueco(i)); $0.closeSubpath()
            }
        var d = c; d.clip(to: hueco)
        let o = Obra(c: d, v: v), viva = x.estado == .trabaja || x.estado == .espera
        if !quieto { o.vivo(x.sala, h.ancho, alto, t + Double(i) * 3, trabaja: x.estado == .trabaja) }
        let dibuja = { if let s { oso(d, x.disfraz, en: v.p(s.p.x, s.p.y, 0), s, t + Double(i) * 1.7) } }
        // Quien se acerca a la fachada pasa por delante de su mesa
        if let s, s.p.y < x.sala.silla.d - 27 {
            o.delante(x.sala, h.ancho, trabaja: viva); dibuja()
        } else {
            dibuja(); o.delante(x.sala, h.ancho, trabaja: viva)
        }
        if x.estado == .libre && x.dias(ahora) > 0 && toca != x {  // duerme: a media luz, con la lamparita
            d.fill(hueco, with: .color(Materiales.c(0x0c1530, noche ? 0.50 : 0.26)))
            let q = v.p(h.ancho * x.sala.otra.x + 26, x.sala.otra.d, 20);
            d.fill(
                hueco,
                with: .radialGradient(
                    Gradient(colors: [Materiales.c(0xffd98a, noche ? 0.42 : 0.25), .clear]), center: q, startRadius: 0, endRadius: 58))
        }
    }

    // -------------------------------------------------------------- fuera
    /// En la terraza o en una mesa del café: sale del ascensor, se queda un rato y vuelve.
    private func fuera(_ c: GraphicsContext, _ x: Mesa, en s: Descanso, _ lleva: Double, _ t: Double) {
        let queda = Paseo.vuelta - Paseo.salida - Paseo.viaje, casa = s.arriba ? CGPoint(x: 20, y: 20) : CGPoint(x: 6, y: 26)
        let anda = hypot(s.p.x - casa.x, s.p.y - casa.y) / 46,
            r = Rutina(
                desde: casa,
                pasos: [Paso(p: s.p, dura: max(1, queda - 2 * anda), gesto: .usa(s.toma)), Paso(p: casa, dura: 1, gesto: .quieto)]
            ) { [$0, $1] }
        let a = r.en(lleva), v = s.arriba ? torre.plantas[torre.plantas.count - 1].miradaDeArriba(torre.losa) : acera
        oso(c, x.disfraz, en: v.p(a.p.x, a.p.y, 0), a, t, s.arriba ? Self.tamano : 0.84)
    }
    struct Descanso { let arriba: Bool, p: CGPoint, toma: String }
    /// Donde se descansa: la tumbona de la azotea, las mesas del café y, si la acera es corta, menos sitio.
    private var descansos: [Descanso] {
        let u = torre.plantas[torre.plantas.count - 1],
            a = { (x: Double, y: Double, q: String) in Descanso(arriba: true, p: CGPoint(x: u.derecha * x, y: u.izquierda * y), toma: q) }
        guard aceraLarga else { return [a(0.66, 0.08, "🥤"), a(0.32, 0.10, "🍎")] }
        return [
            a(0.66, 0.08, "🥤"), Descanso(arriba: false, p: Self.mesas[0].asiento, toma: "☕️"), a(0.32, 0.10, "🍎"),
            Descanso(arriba: false, p: Self.mesas[1].asiento, toma: "🍪"),
        ]
    }
    /// La acera del café: `x` a lo largo de la fachada y `d` hacia la calle.
    private var acera: Mirada {
        let p = torre.plantas[0]; return Mirada(o: p.esquina, ancho: CGVector(dx: 1, dy: -p.cae), fondo: CGVector(dx: 0.24, dy: 0.80))
    }
    private var aceraLarga: Bool { torre.plantas[0].derecha > 330 }
    private static let mesas: [(mesa: CGPoint, asiento: CGPoint)] = [
        (CGPoint(x: 100, y: 46), CGPoint(x: 72, y: 40)), (CGPoint(x: 236, y: 48), CGPoint(x: 264, y: 42)),
    ]

    private func calle(_ c: GraphicsContext, _ m: Materiales, _ t: Double, llega: Double?) {
        let v = acera, p = torre.plantas[0], ink = Pigmento(noche ? 0x10182e : 0x2b3346)
        // Los muebles se dibujan de pie en su sitio, sin mirar el plano de la acera
        let pie = { (q: CGPoint) -> Obra in
            Obra(c: c, v: Mirada(o: v.p(q.x, q.y, 0), ancho: CGVector(dx: 1, dy: -p.cae), fondo: CGVector(dx: -0.4, dy: -0.4)), tinta: ink)
        }
        let izq = { (s: Double, f: Double) -> Obra in
            Obra(
                c: c,
                v: Mirada(
                    o: CGPoint(x: p.esquina.x - s - f * 0.24, y: p.esquina.y - p.cae * s + f * 0.8), ancho: CGVector(dx: 1, dy: p.cae),
                    fondo: CGVector(dx: 0.4, dy: -0.4)), tinta: ink)
        }
        var capas: [(Double, () -> Void)] = []
        let pon = { (o: Obra, f: @escaping (Obra) -> Void) in capas.append((o.v.o.y, { f(o) })) }
        for q in aceraLarga ? Self.mesas : [] { pon(pie(q.mesa)) { $0.velador(0, 0) } }
        let centro = aceraLarga ? 172.0 : 84
        pon(pie(CGPoint(x: centro, y: 56))) {
            $0.sombrilla(0, 0, 0xc0452f); $0.velador(0, -6)
        }
        pon(pie(CGPoint(x: p.derecha - 22, y: 84))) { $0.farola(0, 0, 82) }
        pon(pie(CGPoint(x: p.derecha + 22, y: 26))) { $0.arbol(0, 0, 66, nieve: nieve) };
        pon(izq(p.izquierda + 18, 20)) { $0.arbol(0, 0, 62, 0x5f9a4a, nieve: nieve) }
        pon(izq(108, 40)) { $0.buzon(0, 0) }; pon(izq(190, 30)) { $0.arbol(0, 0, 48, nieve: nieve) };
        pon(izq(p.izquierda - 14, 84)) { $0.farola(0, 0, 82) }
        // Los de siempre: dos que charlan en la mesa de en medio y quien lee el periódico
        let clientes: [(String, CGPoint, Gesto, Double)] = [
            ("cliente", CGPoint(x: centro - 24, y: 52), sin(t * 0.21) > 0 ? .usa("☕️") : .quieto, 1),
            ("vecina", CGPoint(x: centro + 26, y: 51), sin(t * 0.21) > 0 ? .quieto : .usa("🧁"), -1),
        ]
        for (n, q, g, h) in clientes where !cerrado {
            let a = v.p(q.x, q.y, 0);
            capas.append((a.y - 1, { oso(c, n, en: a, Rutina.Sitio(p: .zero, gesto: g, hacia: h, lleva: 1), t + h, 0.84) }))
        }
        if noticias {
            let a = v.p(p.derecha - (aceraLarga ? 66 : 40), 16, 0);
            capas.append(
                (
                    a.y,
                    {
                        oso(
                            c, "noticias", en: a,
                            Rutina.Sitio(
                                p: .zero, gesto: t.truncatingRemainder(dividingBy: 21) > 17 ? .saluda : .usa("📰"), hacia: 0, lleva: 1), t,
                            0.84)
                    }
                ))
        }
        if let l = llega {  // el de los paquetes, desde la calle hasta la puerta
            let a = CGPoint(x: -24, y: p.esquina.y - p.cae * (p.esquina.x + 24) + 60), b = CGPoint(x: p.esquina.x - 46, y: p.esquina.y - 2),
                f = min(1, l / 15), q = CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
            var d = c; d.opacity = min(1, max(0, (16 - l) / 1.2));
            capas.append(
                (
                    q.y,
                    {
                        oso(d, "reparto", en: q, Rutina.Sitio(p: .zero, gesto: nil, hacia: 1, lleva: l), t, 0.84);
                        d.draw(Text("📦").font(.system(size: 17)), at: CGPoint(x: q.x + 13, y: q.y - 22))
                    }
                ))
        }
        for x in capas.sorted(by: { $0.0 < $1.0 }) { x.1() }
    }

    private func barandilla(_ c: GraphicsContext, _ m: Materiales) {
        guard let p = torre.plantas.last else { return }
        let a = Alzado(c: c, p: p, m: m), z = p.alto + torre.losa, hierro = Materiales.c(noche ? 0x9aa7c0 : 0x5c6784)
        for l in [Torre.Lado.izquierda, .derecha] {
            a.tira(l, 0, p.largo(l), z, z + 15, Materiales.c(0xbfe0ff, noche ? 0.15 : 0.34), borde: 0);
            a.raya(l, (0, z + 15), (p.largo(l), z + 15), hierro, 1.8)
            for s in stride(from: 0.0, through: p.largo(l), by: 34) { a.raya(l, (s, z), (s, z + 15), hierro, 1.2) }
        }
    }

    /// El tubo de cristal de la esquina y su cabina.
    private func ascensor(_ c: GraphicsContext, _ m: Materiales, _ v: (quien: String, piso: Double, lleva: String)?, _ t: Double) {
        let p = torre.plantas, u = p[p.count - 1], x: Double = p[0].esquina.x, w = 25.0, techo: Double = u.esquina.y - u.alto - torre.losa
        let alturas: [Double] = p.map { Double($0.esquina.y) } + [techo],
            piso = quieto ? v?.piso ?? 0 : vida.ascensor(a: v?.piso ?? espera ?? 0, t: t)
        let i = min(alturas.count - 2, max(0, Int(piso))), suelo: Double = alturas[i] + (alturas[i + 1] - alturas[i]) * (piso - Double(i))
        let izq = x - w / 2, pie = p[0].esquina.y,
            tubo = Path(roundedRect: CGRect(x: izq, y: techo - 46, width: w, height: pie - techo + 50), cornerRadius: 7)
        c.fill(
            tubo,
            with: .linearGradient(
                Gradient(colors: [
                    Materiales.c(0xbfe0ff, noche ? 0.34 : 0.62), Materiales.c(0x5f86b8, noche ? 0.22 : 0.40),
                    Materiales.c(0xd9efff, noche ? 0.40 : 0.7),
                ]), startPoint: CGPoint(x: x - w / 2, y: 0), endPoint: CGPoint(x: x + w / 2, y: 0)))
        c.stroke(
            Path {
                $0.move(to: CGPoint(x: x, y: techo - 44)); $0.addLine(to: CGPoint(x: x, y: suelo - 40))
            }, with: .color(m.tinta.opacity(0.6)), lineWidth: 1)
        let caja = CGRect(x: x - w / 2 + 2, y: suelo - 41, width: w - 4, height: 41)
        if noche {
            var g = c; g.addFilter(.shadow(color: Materiales.c(0xffd35c, 0.8), radius: 7));
            g.fill(Path(roundedRect: caja, cornerRadius: 4), with: .color(Materiales.c(0xffe9a8)))
        } else {
            c.fill(Path(roundedRect: caja, cornerRadius: 4), with: .color(Materiales.c(0xfff3cf)))
        }
        if let v {
            var d = c; d.clip(to: Path(roundedRect: caja, cornerRadius: 4));
            oso(d, v.quien, en: CGPoint(x: x, y: suelo - 1), Rutina.Sitio(p: .zero, gesto: .quieto, hacia: 0, lleva: 1), t, 0.52)
            if v.lleva == "📦" { d.draw(Text("📦").font(.system(size: 10)), at: CGPoint(x: x + 5, y: suelo - 9)) }
        }
        c.stroke(Path(roundedRect: caja, cornerRadius: 4), with: .color(m.tinta), lineWidth: 1.3)
        for y: Double in alturas {
            let aro = Path(roundedRect: CGRect(x: izq - 1.5, y: y + 1, width: w + 3, height: 4), cornerRadius: 1.5)
            c.fill(aro, with: .color(Materiales.c(noche ? 0x8a96b0 : 0xe2e6ec))); c.stroke(aro, with: .color(m.tinta), lineWidth: 0.9)
        }
        c.stroke(tubo, with: .color(m.tinta), lineWidth: 1.5)
        let brillo = Path {
            $0.move(to: CGPoint(x: izq + 4.5, y: techo - 38)); $0.addLine(to: CGPoint(x: izq + 4.5, y: pie - 6))
        }
        c.stroke(brillo, with: .color(.white.opacity(0.35)), lineWidth: 1.6)
    }

    private func luces(_ c: GraphicsContext, _ t: Double) {
        let k: [UInt32] = [0xffd35c, 0xff6a55, 0x6ad2ff, 0x8dfa8a]
        for (f, p) in torre.plantas.enumerated() where f > 0 {
            for l in [Torre.Lado.izquierda, .derecha] {
                for n in 0..<Int((p.largo(l) - 24) / 21) {
                    let cuelga: Double = abs(sin(Double(n) * 0.9)) * 4, q = p.p(l, 24 + Double(n) * 21, p.alto - 1 - cuelga)
                    let on = (Int(t * 1.6) + n + f) % 4 != 0, color = k[(n + f) % 4]
                    if on && noche {
                        c.fill(
                            Path(ellipseIn: CGRect(x: q.x - 5, y: q.y - 5, width: 10, height: 10)), with: .color(Materiales.c(color, 0.28)))
                    }
                    c.fill(
                        Path(ellipseIn: CGRect(x: q.x - 1.9, y: q.y - 1.9, width: 3.8, height: 4.6)),
                        with: .color(Materiales.c(color, on ? 1 : 0.45)))
                }
            }
        }
    }
    private func copos(_ c: GraphicsContext, _ t: Double) {
        let s = torre.tamano; var p = Path()
        for i in 0..<70 {
            var d = Dado(UInt64(i * 31 + 5));
            let x0 = d.tira() * s.width, v = d.entre(16, 34), r = d.entre(0.9, 2.1),
                y = (d.tira() * s.height + t * v).truncatingRemainder(dividingBy: s.height)
            p.addEllipse(in: CGRect(x: x0 + sin(t * 0.6 + Double(i)) * 11, y: y, width: r * 2, height: r * 2))
        }
        c.fill(p, with: .color(.white.opacity(noche ? 0.75 : 0.95)))
    }

    // -------------------------------------------------------------- lo que dicen
    private func bocadillo(_ c: GraphicsContext, _ texto: String, _ p: CGPoint, _ h: Torre.Habitacion) {
        let letra = max(9.5, 9 / k), limpio = texto.replacingOccurrences(of: "\n", with: " "),
            corto = limpio.count > 62 ? String(limpio.prefix(60)).trimmingCharacters(in: .whitespaces) + "…" : limpio
        let t = c.resolve(Text(corto).font(.system(size: letra, weight: .semibold)).foregroundStyle(Materiales.c(0x2b2522))),
            m = t.measure(in: CGSize(width: min(128, h.ancho * 0.6), height: letra * 4))
        let caja = CGRect(x: p.x + 19, y: p.y - 58 - m.height * 0.35, width: m.width + 14, height: m.height + 9), y = p.y - 36
        let forma = Path { s in
            s.addRoundedRect(in: caja, cornerSize: CGSize(width: 7, height: 7)); s.move(to: CGPoint(x: caja.minX + 1, y: y - 6));
            s.addLine(to: CGPoint(x: caja.minX - 7, y: y + 1)); s.addLine(to: CGPoint(x: caja.minX + 1, y: y + 3)); s.closeSubpath()
        }
        c.stroke(forma, with: .color(Materiales.c(0x232a3d)), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round));
        c.fill(forma, with: .color(.white)); c.draw(t, in: CGRect(x: caja.minX + 7, y: caja.minY + 4.5, width: m.width, height: m.height))
    }
    private static func puntos(_ c: GraphicsContext, _ o: CGPoint, _ t: Double) {
        let q = Path(roundedRect: CGRect(x: o.x - 12, y: o.y - 7, width: 24, height: 14), cornerRadius: 7); c.fill(q, with: .color(.white));
        c.stroke(q, with: .color(Materiales.c(0x232a3d)), lineWidth: 1)
        for i in 0..<3 {
            let v = max(0, sin(t * 5 - Double(i) * 0.9));
            c.fill(
                Path(ellipseIn: CGRect(x: o.x - 7.6 + Double(i) * 6, y: o.y - 1.8 - v * 2, width: 3.6, height: 3.6)),
                with: .color(Materiales.c(0x2f8f3f, 0.5 + v * 0.5)))
        }
    }
    static func confeti(_ c: GraphicsContext, _ p: CGPoint, _ f: Double) {
        for i in 0..<26 {
            var d = Dado(UInt64(i * 13 + 3));
            let a = d.entre(-1.3, 1.3), v = d.entre(34, 88), x = p.x + sin(a) * v * f, y = p.y - 50 - cos(a) * v * f + 34 * f * f;
            var g = c; g.opacity = max(0, 1 - f / 5); g.translateBy(x: x, y: y); g.rotate(by: .radians(f * d.entre(2, 7)))
            g.fill(
                Path(CGRect(x: -2.4, y: -1.6, width: 4.8, height: 3.2)),
                with: .color(Materiales.c([0xffd35c, 0xff6a55, 0x6ad2ff, 0x8dfa8a, 0xd0a6ff][i % 5])))
        }
    }
}

extension Obra {
    /// Lo vivo de cada habitación que no es un oso. Con prisa cuando se trabaja en ella.
    func vivo(_ s: Sala, _ w: Double, _ h: Double, _ t: Double, trabaja: Bool) {
        let p = pared(h)
        switch s {
        case .biblioteca:
            for i in 0..<6 {
                let f = (t * 0.05 + Double(i) * 0.17).truncatingRemainder(dividingBy: 1);
                punto(w * (0.14 + 0.12 * Double(i)) + sin(t * 0.5 + Double(i)) * 5, 60, 10 + f * h * 0.8, 1, 0xfff6cf)
            }
        case .gimnasio:
            let a = sin(t * (trabaja ? 2.4 : 0.8)) * (trabaja ? 7 : 2), x = w * 0.93;
            linea((x, 60, h), (x + a * 0.3, 60, 62), 0x3a4152, 1.4); rollo(x + a, 60, 26, 8, 34, 0xc0452f)
        case .enfermeria:
            p.cuadro(w * 0.44, 52, 34, 20, 0x16263a);
            let f = (t * 15).truncatingRemainder(dividingBy: 30), z = f > 10 && f < 18 ? 62 + sin((f - 10) / 8 * 2 * .pi) * 6 : 62.0;
            p.linea((w * 0.44 + 2, 100, 62), (w * 0.44 + 2 + f, 100, 62), 0x57e08a, 1); p.punto(w * 0.44 + 2 + f, 100, z, 1.7, 0xb8ffcf)
        case .despacho:
            let y = [(0.08, 6.0), (0.30, 14), (0.50, 10), (0.70, 22), (0.92, 28)], f = min(4, (t * 0.7).truncatingRemainder(dividingBy: 8)),
                x0 = w * 0.50, a = w * 0.34
            for i in 0..<4 where f > Double(i) {
                let g = min(1, f - Double(i)), m = y[i], q = y[i + 1];
                p.linea((x0 + a * m.0, 100, 43 + m.1), (x0 + a * (m.0 + (q.0 - m.0) * g), 100, 43 + m.1 + (q.1 - m.1) * g), 0xc0452f, 2)
            }
        case .garaje:
            if trabaja || sin(t * 0.7) > 0.6 {
                let q = v.p(w - 21, 34, 16);
                c.fill(
                    Path(ellipseIn: CGRect(x: q.x - 16, y: q.y - 12, width: 32, height: 24)),
                    with: .radialGradient(
                        Gradient(colors: [Color(0xfff0b0, 0xfff0b0).opacity(0.7), .clear]), center: q, startRadius: 0, endRadius: 16))
            }
        case .taller:
            for (x, z, r, g) in [(0.80, 66.0, 10.0, 1.0), (0.90, 58, 7, -1.43)] {
                let q = p.v.p(w * x, 100, z), n = t * g * (trabaja ? 1 : 0.2);
                for i in 0..<8 {
                    let a = Double(i) * .pi / 4 + n;
                    c.fill(
                        Path(ellipseIn: CGRect(x: q.x + cos(a) * r - 2.2, y: q.y + sin(a) * r - 2.2, width: 4.4, height: 4.4)),
                        with: .color(color(0x9a7a2a)))
                }; p.punto(w * x, 100, z, r * 0.95, 0xc9a23a, borde: true); p.punto(w * x, 100, z, r * 0.35, 0x6b4a2a)
            }
        case .noticias:
            for i in 0..<4 {
                let f = (t * 9 + Double(i) * 24).truncatingRemainder(dividingBy: 96) / 96, a = w * 0.42 + 4, l = w * 0.40 - 26;
                p.linea((a + l * (1 - f), 100, 45), (a + l * (1 - f) + 14, 100, 45), 0xffffff, 1.8)
            }
        case .cafeteria:
            for i in 0..<3 {
                let f = (t * 0.4 + Double(i) / 3).truncatingRemainder(dividingBy: 1),
                    q = v.p(w * 0.10 + 10 + sin(t * 1.5 + Double(i)) * 3, 58, 48 + f * 18)
                ;
                c.fill(
                    Path(ellipseIn: CGRect(x: q.x - 2 - f * 2, y: q.y - 2 - f * 2, width: 4 + f * 4, height: 4 + f * 4)),
                    with: .color(.white.opacity(0.5 * (1 - f))))
            }
        case .jardin:
            let q = v.p(w * 0.5 + sin(t * 0.8) * w * 0.3, 50, 46 + sin(t * 2.3) * 12), a = abs(sin(t * 9)) * 5;
            for l in [-1.0, 1] {
                c.fill(Path(ellipseIn: CGRect(x: q.x + (l < 0 ? -a : 0), y: q.y - 3, width: a, height: 6)), with: .color(color(0xe08a3c)))
            }
        default: break
        }
    }
}

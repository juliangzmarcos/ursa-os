// fachada.swift — el edificio por fuera y todo lo que no se mueve: el cielo de la ciudad lo pone horizonte.swift, y aquí van los forjados,
// los letreros, las habitaciones con sus muebles, la azotea, el café y la calle. Se dibuja de abajo arriba, como se construye.
import SwiftUI

/// Lo que hay que saber de cada habitación para dibujarla quieta.
struct Cuarto: Identifiable, Equatable {
    enum Luz { case trabaja, espera, libre, duerme, vacia, privada }
    let id: String, sala: Sala, nombre: String, dice: String, luz: Luz
    /// Lo que te pregunta, en corto, para cuando el letrero no da para más. Vacío si no pregunta nada.
    var pregunta = ""
}

/// Los colores de fuera, de día y de noche.
struct Materiales {
    let noche: Bool
    var tinta: Color { noche ? Color(0x10182e, 0x10182e) : Color(0x2b3346, 0x2b3346) }
    var derecha: UInt32 { noche ? 0x6e7a96 : 0xc6ccd4 }
    var izquierda: UInt32 { noche ? 0x56617c : 0xaab3bf }
    var suelo: UInt32 { noche ? 0x49536d : 0xd9d5cb }
    var sombra: UInt32 { noche ? 0x3a4359 : 0xb9bcc0 }
    func canto(_ l: Torre.Lado) -> UInt32 { l == .derecha ? derecha : izquierda }
    static func c(_ k: UInt32, _ a: Double = 1) -> Color { Color(k, k).opacity(a) }
}

/// Dibuja sobre el plano de una fachada: a cuánto de la esquina (`a`…`b`) y a qué altura (`z`).
struct Alzado {
    let c: GraphicsContext, p: Torre.Planta, m: Materiales
    func trazado(_ l: Torre.Lado, _ a: Double, _ b: Double, _ z0: Double, _ z1: Double) -> Path {
        Path {
            $0.addLines([p.p(l, a, z0), p.p(l, b, z0), p.p(l, b, z1), p.p(l, a, z1)]); $0.closeSubpath()
        }
    }
    func tira(_ l: Torre.Lado, _ a: Double, _ b: Double, _ z0: Double, _ z1: Double, _ k: Color, borde: Double = 1) {
        let q = trazado(l, a, b, z0, z1); c.fill(q, with: .color(k))
        if borde > 0 { c.stroke(q, with: .color(m.tinta), style: StrokeStyle(lineWidth: borde, lineJoin: .round)) }
    }
    func raya(_ l: Torre.Lado, _ a: (Double, Double), _ b: (Double, Double), _ k: Color, _ g: Double = 1) {
        c.stroke(
            Path {
                $0.move(to: p.p(l, a.0, a.1)); $0.addLine(to: p.p(l, b.0, b.1))
            }, with: .color(k), style: StrokeStyle(lineWidth: g, lineCap: .round))
    }
    /// Un contexto con el plano de la fachada: x de izquierda a derecha desde `s`, y hacia abajo. Para escribir sobre ella.
    func plano(_ l: Torre.Lado, _ s: Double, _ z: Double) -> GraphicsContext {
        var d = c; let o = p.p(l, s, z);
        d.concatenate(CGAffineTransform(a: 1, b: l == .derecha ? -p.cae : p.cae, c: 0, d: 1, tx: o.x, ty: o.y)); return d
    }
}

struct Fachada: View, Equatable {
    let torre: Torre, cuartos: [Cuarto], noche: Bool, nieve: Bool, navidad: Bool, noticias: Int, cuenta: String, nombre: String
    /// Los relojes de pared: con la hora y el minuto basta para saber si hay que volver a dibujar.
    let ahora: Date
    var k = 1.0  // a cuánto se ve: la letra pequeña no baja de lo legible
    var cerrado = false  // el café y las noticias, a oscuras: solo para el final del vídeo

    var body: some View {
        Canvas { c, _ in
            c.scaleBy(x: k, y: k); let m = Materiales(noche: noche)
            calle(c, m)
            for i in torre.plantas.indices {
                if i == 0 { bajo(c, m) } else { planta(c, m, i) }
                cubierta(c, m, i)
            }
            azotea(c, m)
        }.accessibilityHidden(true)
    }

    // -------------------------------------------------------------- las plantas
    private func planta(_ c: GraphicsContext, _ m: Materiales, _ i: Int) {
        let p = torre.plantas[i], a = Alzado(c: c, p: p, m: m)
        for l in [Torre.Lado.izquierda, .derecha] { a.tira(l, 0, p.largo(l), 0, p.alto, Materiales.c(m.canto(l))) }
        for (n, h) in torre.habitaciones.enumerated() where h.planta == i && n < cuartos.count { habitacion(c, n) }
    }

    private func habitacion(_ c: GraphicsContext, _ n: Int) {
        let q = cuartos[n], w = torre.habitaciones[n].ancho, h = torre.alto(n), v = torre.mirada(n)
        let hueco = Path {
            $0.addLines(torre.hueco(n)); $0.closeSubpath()
        }
        var d = c; d.clip(to: hueco)
        let o = Obra(c: d, v: v)
        o.paredes(q.sala, w, h, noche: noche)
        if noche { o.resplandor(w, h, hueco) }
        o.rayos(w, h); o.amueblar(q.sala, w, h, noche: noche, ahora: ahora)
        switch q.luz {
        case .vacia: o.delante(q.sala, w, trabaja: false); d.fill(hueco, with: .color(Materiales.c(0x0c1530, noche ? 0.62 : 0.34)))
        case .privada: o.persianas(w, h, noche: noche)
        default: break
        }
        c.stroke(hueco, with: .color(Materiales(noche: noche).tinta), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
    }

    /// El forjado que tapa una planta: el canto, con los letreros de sus habitaciones, y lo de arriba, que se pisa.
    private func cubierta(_ c: GraphicsContext, _ m: Materiales, _ i: Int) {
        let p = torre.plantas[i], z = p.alto, a = Alzado(c: c, p: p, m: m)
        let tapa = Path {
            $0.addLines(p.cubierta(torre.losa)); $0.closeSubpath()
        }
        c.fill(tapa, with: .color(Materiales.c(m.suelo)))
        c.stroke(tapa, with: .color(m.tinta), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
        if nieve { nevada(c, p) }
        for l in [Torre.Lado.izquierda, .derecha] {
            a.tira(l, 0, p.largo(l), z, z + torre.losa, Materiales.c(m.canto(l)), borde: 1.3)
            a.raya(l, (1, z + torre.losa - 1.6), (p.largo(l) - 1, z + torre.losa - 1.6), .white.opacity(noche ? 0.28 : 0.6), 1.4)
        }
        for (n, h) in torre.habitaciones.enumerated() where h.planta == i && n < cuartos.count { letrero(a, n, h) }
        if i < torre.plantas.count - 1 { macetas(c, i) }
    }
    private func nevada(_ c: GraphicsContext, _ p: Torre.Planta) {
        let q = p.cubierta(torre.losa); var d = c;
        d.clip(
            to: Path {
                $0.addLines(q); $0.closeSubpath()
            })
        d.stroke(
            Path { $0.addLines([q[3], q[0], q[1]]) }, with: .color(.white.opacity(noche ? 0.55 : 0.9)),
            style: StrokeStyle(lineWidth: 11, lineJoin: .round))
        d.stroke(Path { $0.addLines([q[3], q[2], q[1]]) }, with: .color(.white.opacity(noche ? 0.4 : 0.8)), lineWidth: 16)
    }

    /// El nombre y, a la derecha, cómo está. A quien te pregunta algo se le enciende el letrero, aunque también esté trabajando.
    private func letrero(_ a: Alzado, _ n: Int, _ h: Torre.Habitacion) {
        let q = cuartos[n], izq = h.lado == .derecha ? h.desde : h.desde + h.ancho, d = a.plano(h.lado, izq, a.p.alto + torre.losa)
        let espera = !q.pregunta.isEmpty, caja = CGRect(x: 0, y: 2.4, width: h.ancho, height: torre.losa - 4.8), t = torre.losa * 0.66
        if espera { d.fill(Path(roundedRect: caja, cornerRadius: 2), with: .color(Materiales.c(0xffc53d))) }
        let k = espera ? Materiales.c(0x2a1c00) : noche ? Materiales.c(0xf6ecd2) : Materiales.c(0x1d2540)
        let cartel = { (s: String) in
            d.resolve(Text(s).font(.system(size: t * 0.88, weight: .semibold).width(.condensed)).foregroundStyle(k.opacity(espera ? 1 : 0.8)))
        }
        let nombre = { (ancho: Font.Width) in
            d.resolve(Text(q.nombre.uppercased()).font(.system(size: t, weight: .heavy).width(ancho)).kerning(0.5).foregroundStyle(k))
        }
        let todo = CGSize(width: 900, height: 40), sitio = { (x: GraphicsContext.ResolvedText) in h.ancho - x.measure(in: todo).width - 26 }
        // Si con las dos cosas no cabe el nombre, manda la pregunta: que trabaja ya lo dice el punto verde
        let entero = cartel(q.dice), corto = espera && nombre(.compressed).measure(in: todo).width > sitio(entero)
        let como = corto ? cartel(q.pregunta) : entero, l = como.measure(in: todo), y = torre.losa / 2, hay = sitio(como)
        d.draw(como, at: CGPoint(x: h.ancho - 6, y: y), anchor: .trailing)
        if q.luz == .trabaja {
            d.fill(
                Path(ellipseIn: CGRect(x: h.ancho - 14 - l.width, y: y - 2.4, width: 4.8, height: 4.8)),
                with: .color(Materiales.c(espera ? 0x1f7a30 : noche ? 0x8dfa8a : 0x2f8f3f)))
        }
        // El nombre se aprieta antes que cortarse
        for ancho in [Font.Width.standard, .condensed, .compressed] {
            let x = nombre(ancho)
            if x.measure(in: todo).width <= hay || ancho == .compressed {
                var e = d; e.clip(to: Path(CGRect(x: 0, y: 0, width: hay + 8, height: torre.losa)));
                e.draw(x, at: CGPoint(x: 7, y: y), anchor: .leading); return
            }
        }
    }

    /// Las plantas de los balcones: delante de cada pilar, y en las terrazas que deja la de arriba cuando es más corta.
    private func macetas(_ c: GraphicsContext, _ i: Int) {
        let p = torre.plantas[i], s = torre.plantas[i + 1]
        let o = Obra(c: c, v: p.miradaDeArriba(torre.losa), tinta: Pigmento(noche ? 0x10182e : 0x2b3346))
        for l in [Torre.Lado.derecha, .izquierda] {
            let sobra = p.largo(l) - s.largo(l); guard sobra > 34 else { continue }
            let q = { (a: Double, f: Double) in l == .derecha ? (a, f) : (f, a) }
            let (x, d) = q(p.largo(l) - sobra * 0.42, 46); o.arbol(x, d, 40, nieve: nieve)
            if sobra > 80 {
                let (x, d) = q(p.largo(l) - 26, 14); o.planta(x, d, 22); let (u, e) = q(s.largo(l) + 26, 20); o.planta(u, e, 26, 0x5f8f3f)
            }
        }
    }
}

extension Obra {
    /// La luz que entra cruzada, como en las ilustraciones: dos franjas claras en la pared del fondo.
    func rayos(_ w: Double, _ h: Double) {
        for (a, g) in [(0.30, 0.10), (0.47, 0.04), (0.80, 0.07)] {
            let x = w * a, q = [v.p(x, 100, h), v.p(x + w * g, 100, h), v.p(x + w * g - h * 0.7, 100, 0), v.p(x - h * 0.7, 100, 0)]
            c.fill(
                Path {
                    $0.addLines(q); $0.closeSubpath()
                }, with: .color(.white.opacity(0.17)))
        }
    }
    /// Cerrada: lo suyo es suyo. Se ve luz por las rendijas.
    func persianas(_ w: Double, _ h: Double, noche: Bool) {
        for i in 0..<Int(h / 6) {
            let z = h - Double(i + 1) * 6
            cara([v.p(0, 0, z + 1.2), v.p(w, 0, z + 1.2), v.p(w, 0, z + 6), v.p(0, 0, z + 6)], noche ? 0xc9a86a : 0xe6dcc6, borde: false)
            linea((0, 0, z + 1), (w, 0, z + 1), noche ? 0x7a6238 : 0xa89c84, 1)
        }
        for x in [w * 0.25, w * 0.75] { linea((x, 0, 0), (x, 0, h), 0x8a7650, 1.4) }
    }
}

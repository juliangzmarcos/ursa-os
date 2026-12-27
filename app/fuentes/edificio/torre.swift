// torre.swift — el edificio de la oficina, en medidas: cuántas plantas tiene, qué habitación va en cada sitio y dónde cae cada punto en la
// pantalla. Dos fachadas se juntan en la esquina de delante y se miran un poco desde arriba; las de abajo, más que las de arriba, que es
// lo que hace que parezca alta. Aquí no se dibuja nada: así `--pruebas` comprueba que todas caben y que nadie se sale de la suya.
import SwiftUI

struct Torre: Equatable {
    enum Lado: Equatable { case izquierda, derecha }
    /// Una planta: dónde cae su esquina (a ras de suelo), lo que mide cada fachada y desde cuánto arriba se mira.
    struct Planta: Equatable {
        let esquina: CGPoint, izquierda: Double, derecha: Double, alto: Double, cae: Double, hondo: Double
        /// Un punto de la fachada: a cuánto de la esquina y a qué altura.
        func p(_ lado: Lado, _ s: Double, _ z: Double = 0) -> CGPoint {
            CGPoint(x: esquina.x + (lado == .derecha ? s : -s), y: esquina.y - cae * s - z)
        }
        func largo(_ lado: Lado) -> Double { lado == .derecha ? derecha : izquierda }
        /// Cómo se mira una habitación que empieza a `s` de la esquina y mide `w`.
        func mirada(_ lado: Lado, _ s: Double, _ w: Double) -> Mirada {
            lado == .derecha
                ? Mirada(o: p(lado, s), ancho: CGVector(dx: 1, dy: -cae), fondo: CGVector(dx: -0.36, dy: -hondo))
                : Mirada(o: p(lado, s + w), ancho: CGVector(dx: 1, dy: cae), fondo: CGVector(dx: 0.36, dy: -hondo))
        }
        /// La tapa de arriba, entera, y lo que hay en ella: `x` hacia la derecha y `d` hacia la izquierda, desde la esquina.
        func cubierta(_ losa: Double) -> [CGPoint] {
            let z = alto + losa, a = p(.derecha, derecha, z), b = p(.izquierda, izquierda, z)
            return [p(.derecha, 0, z), a, CGPoint(x: a.x - izquierda, y: a.y - cae * izquierda), b]
        }
        func miradaDeArriba(_ losa: Double) -> Mirada {
            Mirada(o: p(.derecha, 0, alto + losa), ancho: CGVector(dx: 1, dy: -cae), fondo: CGVector(dx: -1, dy: -cae))
        }
    }
    struct Habitacion: Equatable { let planta: Int, lado: Lado, desde: Double, ancho: Double }

    static let pilar = 9.0, proa = 15.0, tabique = 8.0, retranqueo = 12.0, calle = 96.0, cielo = 66.0
    let losa: Double
    /// De abajo arriba. La 0 es la de la calle: la entrada y el café.
    let plantas: [Planta]
    /// En el orden de las carpetas: de arriba abajo y de izquierda a derecha, como se lee.
    let habitaciones: [Habitacion]
    let tamano: CGSize

    /// Cuántas van en cada planta, de abajo arriba: más abajo que arriba, para que se vaya estrechando. Nunca menos de dos.
    static func reparto(_ n: Int, _ por: Int) -> [Int] {
        guard por > 2 else { return Array(repeating: 2, count: max(1, (n + 1) / 2)) }
        let f = max(1, Int((Double(n) / (por == 3 ? 2.5 : 3)).rounded()))
        var l = (0..<f).map { max(2, n / f + ($0 < n % f ? 1 : 0)) }
        if f > 1, l[0] < por, l[f - 1] > 2 { l[0] += 1; l[f - 1] -= 1 }
        return l
    }

    /// `por`: cuántas caben en una planta (2, 3 o 4). `ancho`: lo que mide el cuadro entero, con la ciudad a los lados.
    init(salas n: Int, por: Int, ancho: Double, losa: Double = 17) {
        let filas = Self.reparto(n, por), f = filas.count
        // Cada planta, con su reparto a un lado y a otro: las de tres se van alternando
        let lados = filas.enumerated().map { i, m in m == 3 ? (i % 2 == 1 ? (1, 2) : (2, 1)) : ((m + 1) / 2, m / 2) }
        let largo = { (l: Int, base: Double) -> Double in por == 2 ? 226 : l == 1 ? base * 0.74 : base }
        let medidas = lados.enumerated().map { i, x in
            (largo(x.0, 398) - (i % 2 == 0 ? 0 : 10), largo(x.1, 420) - (i % 3 == 1 ? 14 : 0))
        }
        let arriba = Self.cielo + 0.115 * ((medidas.last?.0 ?? 300) + (medidas.last?.1 ?? 300))
        var y = arriba, alturas: [(Double, Double)] = []  // la esquina de cada una, de arriba abajo
        for i in stride(from: f, through: 0, by: -1) {
            let alto = i == 0 ? 104.0 : 98
            y += losa + alto; alturas.append((y, alto)); y += Self.retranqueo
        }
        alturas.reverse()
        let cx = ancho / 2 + (por == 2 ? 0 : (medidas.map(\.0).max()! - medidas.map(\.1).max()!) / 2)
        plantas = (0...f).map { i in
            let abajo = 1 - Double(i) / Double(max(1, f)), m = i == 0 ? (medidas[0].0 + 8, medidas[0].1 + 8) : medidas[i - 1]
            return Planta(
                esquina: CGPoint(x: cx, y: alturas[i].0), izquierda: m.0, derecha: m.1, alto: alturas[i].1, cae: 0.115 + 0.055 * abajo,
                hondo: 0.33 + 0.10 * abajo)
        }
        var h: [Habitacion] = []
        for i in stride(from: f, through: 1, by: -1) {
            let p = plantas[i], (a, b) = lados[i - 1]
            for (lado, m) in [(Lado.izquierda, a), (.derecha, b)] {
                let w = (p.largo(lado) - Self.proa - Self.pilar - Double(m - 1) * Self.tabique) / Double(m)
                let l = (0..<m).map { Habitacion(planta: i, lado: lado, desde: Self.proa + Double($0) * (w + Self.tabique), ancho: w) }
                h += lado == .izquierda ? l.reversed() : l
            }
        }
        habitaciones = h; self.losa = losa
        tamano = CGSize(width: ancho, height: alturas[0].0 + Self.calle)
    }

    func mirada(_ i: Int) -> Mirada { let h = habitaciones[i]; return plantas[h.planta].mirada(h.lado, h.desde, h.ancho) }
    func alto(_ i: Int) -> Double { plantas[habitaciones[i].planta].alto }
    /// El hueco por el que se mira dentro.
    func hueco(_ i: Int) -> [CGPoint] {
        let v = mirada(i), w = habitaciones[i].ancho, z = alto(i)
        return [v.p(0, 0, 0), v.p(w, 0, 0), v.p(w, 0, z), v.p(0, 0, z)]
    }
    /// Su letrero, en el canto del forjado de encima.
    func letrero(_ i: Int) -> [CGPoint] {
        let v = mirada(i), w = habitaciones[i].ancho, z = alto(i)
        return [v.p(0, 0, z), v.p(w, 0, z), v.p(w, 0, z + losa), v.p(0, 0, z + losa)]
    }
    /// Lo que ocupa a los lados: para saber cuánto se puede acercar.
    static func ancho(por: Int) -> Double { por == 2 ? 496 : 880 }

    /// Un sitio de una habitación en la pantalla: `x` de 0 a lo que mida de ancha y `d` hacia el fondo.
    func punto(_ i: Int, _ q: CGPoint) -> CGPoint { mirada(i).p(q.x, q.y, 0) }
    /// Por dónde se anda dentro de una: en línea recta, menos para sentarse o levantarse, que se rodea la mesa.
    func ruta(_ i: Int, _ s: Sala, de a: CGPoint, a b: CGPoint) -> [CGPoint] {
        guard s.conMesa else { return [a, b] }
        let w = habitaciones[i].ancho, silla = CGPoint(x: w * s.silla.x, y: s.silla.d),
            lado = CGPoint(x: min(w - 14, silla.x + 48), y: silla.y)
        var v = [a]
        if a == silla { v.append(lado) }
        if b == silla { v.append(lado) }
        v.append(b)
        return v.reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }
}

extension Sala {
    /// Si quien trabaja aquí se sienta detrás de una mesa (la que dibuja `delante`).
    var conMesa: Bool { ![.gimnasio, .garaje, .jardin, .salon].contains(self) }
}

// edificio.swift — la oficina: una torre en la esquina de dos calles, con una habitación por carpeta y, dentro, el oso que es su Claude. Se ve
// quién trabaja, quién te espera (sale a la fachada y se le enciende el letrero) y a quién pedirle cada cosa. Tres capas: la ciudad
// (horizonte.swift), lo que no se mueve (fachada.swift) y lo que sí (instante.swift). Las medidas, en torre.swift.
import SwiftUI

/// Lo que sale al pulsar una habitación o el quiosco lo pone quien lo usa: en el Mac, la ficha con sus botones.
struct Edificio<F: View, N: View>: View {
    @Environment(Modelo.self) var m
    @Environment(\.accessibilityReduceMotion) var quieto
    let mesas: [Mesa]
    /// A quién le va lo que está escribiendo, y si está escribiendo (se sepa o no de quién es).
    let toca: Mesa?, escribe: Bool
    /// Lo que cabe en la ventana: la torre se encoge un poco para verse entera.
    var alto = 720.0
    @ViewBuilder let ficha: (Mesa) -> F
    @ViewBuilder let deNoticias: () -> N
    @State private var vida = Vida()
    @State private var abierta: String?
    @State private var encima: String?
    @State private var ancho = 900.0
    private var quiosco: String { "noticias" }

    var body: some View {
        let (torre, k) = TamanoDelEdificio.medidas(mesas.count, ancho: ancho, alto: alto)
        let noche = Estilo.noche(m.ahora) || Estilo.yo.tema == .ciudad, mes = Fechas.cal.component(.month, from: m.ahora),
            nieve = [12, 1, 2].contains(mes), navidad = Fechas.navidad(m.ahora)
        let cuartos = Self.cuartos(torre, mesas, m.ahora), suyas: [Mesa?] = cuartos.indices.map { $0 < mesas.count ? mesas[$0] : nil }
        let instante = Instante(
            torre: torre, cuartos: cuartos, mesas: suyas, toca: toca, escribe: escribe, noche: noche, nieve: nieve, navidad: navidad,
            noticias: !m.dia.noticias.isEmpty, ahora: m.ahora, vida: vida, quieto: quieto, k: k)
        ZStack(alignment: .topLeading) {
            Horizonte(
                noche: noche ? 1 : 0, nieve: nieve, luna: (Luna.fase(m.ahora) * 30).rounded() / 30, lunaEn: Self.luna(ancho), alto: 0.66
            ).equatable()
            Fachada(
                torre: torre, cuartos: cuartos, noche: noche, nieve: nieve, navidad: navidad, noticias: m.dia.noticias.count,
                cuenta: Self.cuenta(m.dia), nombre: "EDIFICIO OSA MAYOR",
                ahora: Fechas.cal.dateInterval(of: .minute, for: m.ahora)?.start ?? m.ahora, k: k
            ).equatable()
            EnMarcha(cuadros: 20) { ya in
                Canvas { c, _ in
                    c.scaleBy(x: k, y: k); instante.dibuja(c, ya.timeIntervalSinceReferenceDate)
                }.accessibilityHidden(true)
            }
            ForEach(Array(cuartos.enumerated()), id: \.element.id) { i, q in
                if i < mesas.count {
                    let x = mesas[i];
                    ventana(q.id, torre.hueco(i) + torre.letrero(i), torre.hueco(i), k, ficha(x)).help(x.dice(m.ahora)).accessibilityLabel(
                        "\(x.letrero): \(x.para). \(x.dice(m.ahora))")
                }
            }
            if !m.dia.noticias.isEmpty {
                ventana(quiosco, Self.puesto(torre), Self.puesto(torre), k, deNoticias()).accessibilityLabel(
                    "Noticias: \(m.dia.noticias.count) para ti")
            }
        }
        .frame(height: torre.tamano.height * k).clipShape(.rect(cornerRadius: Estilo.radio(16))).overlay {
            RoundedRectangle(cornerRadius: Estilo.radio(16)).strokeBorder(Tono.linea, lineWidth: 1)
        }
        .onGeometryChange(for: Double.self) {
            $0.size.width
        } action: {
            if $0 > 100 { ancho = $0 }
        }
    }

    /// Donde la torre no la tape.
    static func luna(_ ancho: Double) -> CGPoint {
        ancho < 560 ? CGPoint(x: 0.07, y: 0.03) : ancho < 780 ? CGPoint(x: 0.09, y: 0.11) : CGPoint(x: 0.90, y: 0.12)
    }
    /// Las carpetas y, en los huecos que queden, una sala para todos.
    static func cuartos(_ t: Torre, _ mesas: [Mesa], _ ahora: Date) -> [Cuarto] {
        mesas.map { x in
            let luz: Cuarto.Luz =
                switch x.estado {
                case .trabaja: .trabaja
                case .espera: .espera
                case .libre: x.dias(ahora) > 0 ? .duerme : .libre
                case .vacia: .vacia
                case .privada: .privada
                }
            return Cuarto(id: x.id, sala: x.sala, nombre: x.letrero, dice: x.como(ahora), luz: luz, pregunta: x.pregunta ? x.faltan : "")
        }
            + (mesas.count..<max(mesas.count, t.habitaciones.count)).map {
                Cuarto(
                    id: "comun-\($0)", sala: $0 % 2 == 0 ? .salon : .jardin, nombre: $0 % 2 == 0 ? "Sala común" : "Invernadero", dice: "",
                    luz: .libre)
            }
    }
    /// El luminoso de la azotea: lo que queda para el próximo examen.
    static func cuenta(_ dia: Dia) -> String {
        guard let f = dia.finales.filter({ $0.dias >= 0 }).min(by: { $0.fecha < $1.fecha }) else { return "URSA" }
        return "\(f.dias == 0 ? "ES HOY" : f.dias == 1 ? "MAÑANA" : "\(f.dias) DÍAS")|\(f.nombre)"
    }
    static func puesto(_ t: Torre) -> [CGPoint] {
        let p = t.plantas[0], a = p.derecha * 0.60 + 4, b = p.derecha - 10;
        return [p.p(.derecha, a, 6), p.p(.derecha, b, 6), p.p(.derecha, b, p.alto - 4), p.p(.derecha, a, p.alto - 4)]
    }

    // ------------------------------------------------------------ lo que se pulsa
    /// Una habitación entera es un botón, con su forma: al pasar se enciende el borde, y al pulsarla sale su ficha.
    private func ventana(_ id: String, _ todo: [CGPoint], _ marco: [CGPoint], _ k: Double, _ ficha: some View) -> some View {
        let r = Path { $0.addLines(todo) }.boundingRect, apagada = toca != nil && toca?.id != id, viva = encima == id || toca?.id == id
        let forma = { (q: [CGPoint]) in Poligono(q: q.map { CGPoint(x: ($0.x - r.minX) * k, y: ($0.y - r.minY) * k) }) }
        return Button {
            abierta = id
        } label: {
            ZStack {
                if apagada { forma(marco).fill(Color.black.opacity(0.42)) }
                forma(marco).stroke(Tono.acento.opacity(viva ? 1 : 0), style: StrokeStyle(lineWidth: 3.5, lineJoin: .round))
            }
            .frame(width: r.width * k, height: r.height * k).contentShape(
                Poligono(q: Self.envoltura(todo).map { CGPoint(x: ($0.x - r.minX) * k, y: ($0.y - r.minY) * k) }))
        }
        .buttonStyle(.plain).onHover { encima = $0 ? id : encima == id ? nil : encima }.animation(.easeOut(duration: 0.15), value: viva)
        .animation(.easeOut(duration: 0.2), value: apagada)
        .popover(isPresented: Binding(get: { abierta == id }, set: { if !$0, abierta == id { abierta = nil } }), arrowEdge: .bottom) {
            ficha
        }
        .offset(x: r.minX * k, y: r.minY * k)
    }
    /// El hueco y su letrero, en una sola forma: las esquinas de abajo del hueco y las de arriba del letrero.
    private static func envoltura(_ q: [CGPoint]) -> [CGPoint] { q.count == 8 ? [q[0], q[1], q[6], q[7]] : q }
}

enum TamanoDelEdificio {
    /// Cuántas por planta y a qué tamaño: en ancho, cuatro; en el móvil, dos. Si sobra sitio a los lados, se ve más ciudad.
    static func medidas(_ n: Int, ancho: Double, alto: Double) -> (Torre, Double) {
        let por = ancho < 560 ? 2 : ancho < 780 ? 3 : 4, base = Torre.ancho(por: por), entero = ancho / base
        let boceto = Torre(salas: n, por: por, ancho: base),
            k = min(entero, max(por == 2 ? entero : min(entero, 0.86), min(1.4, alto / boceto.tamano.height)))
        return (Torre(salas: n, por: por, ancho: ancho / k, losa: max(17, 14.5 / k)), k)
    }
}

struct Poligono: Shape {
    let q: [CGPoint]
    func path(in r: CGRect) -> Path {
        Path {
            $0.addLines(q); $0.closeSubpath()
        }
    }
}

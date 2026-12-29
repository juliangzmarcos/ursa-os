// vida.swift — quién está en cada sitio del edificio y haciendo qué. Trabaja: teclea y a ratos se levanta. Te espera: sale a la fachada y te
// hace señas. Libre: un rato en lo suyo y otro en la terraza o en el café, y sube y baja en el ascensor. Si lleva días sin nada, duerme.
// Aquí solo se decide; lo dibuja instante.swift.
import SwiftUI

/// La vuelta de quien está libre. Sale entera de la hora, así que no hay nada que guardar ni que se pueda atascar.
struct Paseo: Equatable {
    enum Tramo: Equatable {
        case dentro
        case viaja(ida: Bool)
        case fuera
    }
    /// Los tiempos están elegidos para que, con hasta cuatro repartidos por la vuelta, nunca coincidan dos en el ascensor.
    static let dura = 120.0, salida = 62.0, viaje = 7.0, vuelta = 112.0
    let tramo: Tramo
    /// Segundos que lleva en este tramo.
    let lleva: Double
    init(_ t: Double, turno: Int, de cuantos: Int) {
        let u = (t + Double(turno) * Self.dura / Double(max(1, cuantos))).truncatingRemainder(dividingBy: Self.dura)
        switch u {
        case ..<Self.salida: tramo = .dentro; lleva = u
        case ..<(Self.salida + Self.viaje): tramo = .viaja(ida: true); lleva = u - Self.salida
        case ..<Self.vuelta: tramo = .fuera; lleva = u - Self.salida - Self.viaje
        default: tramo = .viaja(ida: false); lleva = u - Self.vuelta
        }
    }
}

/// Dónde está cada uno. Guarda por dónde iba: si cambia lo que hace, va andando desde ahí y no de un salto.
final class Vida {
    private struct Rato { let clave: String, rutina: Rutina, desde: Double }
    private var ratos: [String: Rato] = [:]
    private var trabajaban: Set<String> = [], acaban: [String: Double] = [:]
    private var cabina: Double?, antes = 0.0

    func sitio(
        _ id: String, _ clave: String, _ pasos: [Paso], entra: CGPoint, t: Double, prisa: Double = 1, ruta: (CGPoint, CGPoint) -> [CGPoint]
    ) -> Rutina.Sitio {
        if let r = ratos[id], r.clave == clave { return r.rutina.en(t - r.desde) }
        // Al abrir la ventana cada uno está ya en lo suyo, y no todos en el mismo punto de su vuelta
        let nuevo =
            ratos[id].map { r in
                Rato(clave: clave, rutina: Rutina(desde: r.rutina.en(t - r.desde).p, pasos: pasos, prisa: prisa, ruta: ruta), desde: t)
            }
            ?? Rato(
                clave: clave, rutina: Rutina(desde: pasos.first?.p ?? entra, pasos: pasos, prisa: prisa, ruta: ruta),
                desde: t - Double(id.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 23))
        ratos[id] = nuevo; return nuevo.rutina.en(t - nuevo.desde)
    }
    /// Se ha ido de su habitación: cuando vuelva, entrará por la puerta.
    func sale(_ id: String, por puerta: CGPoint, t: Double) {
        ratos[id] = Rato(
            clave: "fuera", rutina: Rutina(desde: puerta, pasos: [Paso(p: puerta, dura: 1, gesto: .quieto)]) { [$0, $1] }, desde: t)
    }

    /// Los segundos que hace que ha terminado lo suyo, si ha terminado algo mientras se mira.
    func fiesta(_ id: String, trabaja: Bool, t: Double) -> Double? {
        if trabaja { trabajaban.insert(id); return nil }
        if trabajaban.remove(id) != nil { acaban[id] = t }
        return acaban[id].map { t - $0 }.flatMap { $0 < 5 ? $0 : nil }
    }

    /// A qué planta va el ascensor (la de la calle es la 0) y por dónde va: arranca y frena despacio, y nunca da un salto.
    func ascensor(a piso: Double, t: Double) -> Double {
        guard let c = cabina else { cabina = piso; antes = t; return piso }
        let dt = min(0.2, max(0, t - antes)), falta = piso - c; antes = t
        let v = min(1.05, 0.12 + abs(falta) * 1.8), n = abs(falta) <= v * dt ? piso : c + (falta > 0 ? v : -v) * dt
        cabina = n; return n
    }
}

/// Lo que hace cada uno en su habitación, según cómo esté.
enum Quehacer {
    /// Sus pasos: `x` a lo ancho de la habitación, en puntos, y `y` hacia el fondo.
    static func plan(_ x: Mesa, ancho w: Double, ahora: Date, recibe: Bool) -> (clave: String, pasos: [Paso], prisa: Double) {
        let s = x.sala, silla = CGPoint(x: w * s.silla.x, y: s.silla.d), otra = CGPoint(x: w * s.otra.x, y: s.otra.d),
            centro = CGPoint(x: w * 0.46, y: 12)
        if recibe && x.estado != .vacia { return ("recibe", [Paso(p: CGPoint(x: w * 0.5, y: 7), dura: 60, gesto: .saluda)], 2.2) }
        switch x.estado {
        case .trabaja where x.pregunta:  // sigue con lo suyo, pero se levanta cada poco: hay otra conversación que te espera
            return (
                "trabaja-y-pregunta",
                [
                    Paso(p: CGPoint(x: w * 0.34, y: 7), dura: 12, gesto: .saluda),
                    Paso(p: silla, dura: 16, gesto: s.conMesa ? .teclea : s.gesto),
                ], 1.6
            )
        case .trabaja:
            let teclea: Gesto = s.conMesa ? .teclea : s.gesto
            return (
                "trabaja",
                [
                    Paso(p: silla, dura: 18, gesto: teclea), Paso(p: otra, dura: 7, gesto: s.gesto),
                    Paso(p: silla, dura: 24, gesto: teclea), Paso(p: centro, dura: 3, gesto: .usa("💭")),
                ], 1.3
            )
        case .espera: return ("espera", [Paso(p: CGPoint(x: w * 0.34, y: 7), dura: 60, gesto: .saluda)], 1.8)
        case .libre where x.dias(ahora) > 0: return ("duerme", [Paso(p: otra, dura: 60, gesto: .duerme)], 1)
        case .libre:
            return (
                "libre",
                [
                    Paso(p: otra, dura: 15, gesto: s.gesto), Paso(p: centro, dura: 9, gesto: .usa("☕️")),
                    Paso(p: CGPoint(x: w * 0.76, y: 14), dura: 7, gesto: .quieto),
                ], 0.8
            )
        case .vacia, .privada: return ("", [], 1)
        }
    }
    /// La puerta, en el lado de la habitación que se ve.
    static func puerta(_ l: Torre.Lado, ancho w: Double) -> CGPoint { CGPoint(x: l == .derecha ? w - 9 : 9, y: 44) }
}

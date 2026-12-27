// andares.swift — cómo se mueve un oso: lo que hace cuando se para y por dónde va cuando anda. Todo son cuentas: dónde está en cada momento
// sale solo de la hora, así que no hay nada que guardar ni que se pueda atascar.
import SwiftUI

/// Lo que hace un oso cuando se para.
enum Gesto: Equatable {
    case quieto, teclea, saluda, duerme, lee, pesas, senala
    case usa(String)
}

struct Paso: Equatable { let p: CGPoint, dura: Double, gesto: Gesto }

/// Una vuelta entera: llega andando y luego repite sus pasos. Dónde está en cada momento sale solo de la hora.
struct Rutina: Equatable {
    struct Tramo: Equatable { let de: CGPoint, a: CGPoint, dura: Double, gesto: Gesto? }  // sin gesto, va andando
    struct Sitio: Equatable { let p: CGPoint, gesto: Gesto?, hacia: Double, lleva: Double }  // lleva: segundos en este tramo
    static let paso = 46.0
    let entrada: [Tramo], vuelta: [Tramo]

    /// `ruta` dice por dónde se va de un sitio a otro sin atravesar paredes.
    init(desde: CGPoint, pasos: [Paso], prisa: Double = 1, ruta: (CGPoint, CGPoint) -> [CGPoint]) {
        let anda = { (v: [CGPoint]) in
            zip(v, v.dropFirst()).map { a, b in
                Tramo(de: a, a: b, dura: hypot(b.x - a.x, b.y - a.y) / (Rutina.paso * prisa), gesto: nil)
            }
        }
        entrada = pasos.first.map { anda(ruta(desde, $0.p)) } ?? []
        vuelta = pasos.enumerated().flatMap { i, x in
            [Tramo(de: x.p, a: x.p, dura: x.dura, gesto: x.gesto)]
                + (pasos.count > 1 ? anda(ruta(x.p, pasos[(i + 1) % pasos.count].p)) : [])
        }
    }
    func en(_ s: Double) -> Sitio {
        var s = max(0, s)
        for t in entrada { if s < t.dura { return Self.sitio(t, s) }; s -= t.dura }
        let total = vuelta.reduce(0) { $0 + $1.dura }
        guard total > 0, let u = vuelta.last else { return Sitio(p: entrada.last?.a ?? .zero, gesto: .quieto, hacia: 0, lleva: s) }
        if vuelta.count > 1 { s = s.truncatingRemainder(dividingBy: total) }  // con un solo paso no hay vuelta: se queda ahí
        for t in vuelta { if s < t.dura { return Self.sitio(t, s) }; s -= t.dura }
        return Self.sitio(u, u.dura + s)
    }
    private static func sitio(_ t: Tramo, _ s: Double) -> Sitio {
        let f = t.dura > 0 ? min(1, s / t.dura) : 1
        return Sitio(
            p: CGPoint(x: t.de.x + (t.a.x - t.de.x) * f, y: t.de.y + (t.a.y - t.de.y) * f), gesto: t.gesto,
            hacia: t.gesto == nil ? (t.a.x - t.de.x).sign == .minus ? -1 : t.a.x == t.de.x ? 0 : 1 : 0, lleva: s)
    }
}

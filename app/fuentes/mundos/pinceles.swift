// pinceles.swift — con lo que pintan todos los dibujos: un azar que siempre sale igual y los colores que se mezclan.
import SwiftUI

/// Azar que siempre sale igual.
struct Dado {
    private var s: UInt64
    init(_ semilla: UInt64) { s = semilla &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func tira() -> Double {
        s = s &+ 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
    }
    mutating func entre(_ a: Double, _ b: Double) -> Double { a + (b - a) * tira() }
}

extension Double {
    /// Una vuelta entera. Con «f * 2 * .pi - .pi / 2» suelto, el compilador de macOS 26 se atasca y no hace la app.
    static let vuelta = 2 * Double.pi
}
extension CGPoint {
    /// A `r` de aquí, hacia `a`: en radianes, 0 a la derecha y 1/4 de vuelta hacia abajo.
    func hacia(_ a: Double, _ r: Double) -> CGPoint { CGPoint(x: Double(x) + cos(a) * r, y: Double(y) + sin(a) * r) }
    /// Un punto de la curva que va a `b` tirando hacia `m`: con 0, aquí; con 1, `b`.
    func curva(_ b: CGPoint, tira m: CGPoint, _ f: Double) -> CGPoint {
        let de = (1 - f) * (1 - f), por = 2 * f * (1 - f), a = f * f
        return CGPoint(x: de * Double(x) + por * Double(m.x) + a * Double(b.x), y: de * Double(y) + por * Double(m.y) + a * Double(b.y))
    }
}

/// En macOS 27, si dos hilos pintan a la vez formas translúcidas, el sistema les cruza los colores y salen a franjas (visto el 26 dic 2026).
/// Lo que se dibuja en segundo plano pasa por aquí, de uno en uno.
enum Pincel {
    private static let turno = NSRecursiveLock()
    static func solo<T>(_ pinta: () -> T) -> T { turno.lock(); defer { turno.unlock() }; return pinta() }
}

/// Un color con el que se pueden hacer cuentas.
struct Pigmento {
    var r: Double, g: Double, b: Double
    init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    init(_ h: UInt32) { self.init(Double(h >> 16 & 255) / 255, Double(h >> 8 & 255) / 255, Double(h & 255) / 255) }
    func con(_ o: Pigmento, _ f: Double) -> Pigmento {
        let f = min(1, max(0, f)); return Pigmento(r + (o.r - r) * f, g + (o.g - g) * f, b + (o.b - b) * f)
    }
    func cg(_ a: Double = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
}

extension Pigmento {
    func por(_ o: Pigmento) -> Pigmento { Pigmento(r * o.r, g * o.g, b * o.b) }
    func por(_ k: Double) -> Pigmento { Pigmento(min(1, r * k), min(1, g * k), min(1, b * k)) }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
}

enum Luna {
    /// La fase de verdad: 0 nueva, 0,5 llena. Se cuenta desde la nueva del 6 de enero de 2000.
    static func fase(_ d: Date) -> Double {
        let mes = 29.530588853, dias = d.timeIntervalSince1970 / 86400 - 10962.76, f = (dias / mes).truncatingRemainder(dividingBy: 1)
        return f < 0 ? f + 1 : f
    }
    /// La parte iluminada, dentro de un círculo: medio disco y, según la fase, medio óvalo de más o de menos.
    static func trazo(_ f: Double, _ o: CGPoint, _ r: Double) -> Path {
        let crece = f < 0.5, k = cos(f * 2 * .pi) * (crece ? 1 : -1), lado = crece ? 1.0 : -1.0
        return Path { p in
            for i in 0...24 {
                let a = -Double.pi / 2 + Double(i) / 24 * .pi, q = CGPoint(x: o.x + lado * cos(a) * r, y: o.y + sin(a) * r);
                if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            for i in 0...24 {
                let a = Double.pi / 2 - Double(i) / 24 * .pi; p.addLine(to: CGPoint(x: o.x + k * cos(a) * r, y: o.y + sin(a) * r))
            }
            p.closeSubpath()
        }
    }
}

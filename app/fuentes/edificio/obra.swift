// obra.swift — con lo que se construye el edificio: una habitación vista desde la calle, un poco desde arriba. Todo se hace con cajas y
// rollos en tres medidas (a lo ancho, hacia el fondo y hacia arriba) y aquí se decide dónde cae cada punto en la pantalla, qué caras se ven
// y con qué luz. Así un mueble se escribe una vez y vale para las dos fachadas y para la torre de Ciudad.
import SwiftUI

/// Desde dónde se mira. `o` es la esquina de abajo a la izquierda de la abertura.
struct Mirada: Equatable {
    let o: CGPoint, ancho: CGVector, fondo: CGVector
    /// Lo que se encoge la altura: para colgar algo en la pared del fondo, de la que solo se ve la parte de abajo.
    var alza = 1.0
    func p(_ x: Double, _ d: Double, _ z: Double) -> CGPoint {
        CGPoint(x: o.x + ancho.dx * x + fondo.dx * d, y: o.y + ancho.dy * x + fondo.dy * d - z * alza)
    }
    /// La pared del fondo, para colgar cosas: el forjado de arriba tapa lo alto, así que todo baja en proporción.
    func pared(_ h: Double) -> Mirada { var v = self; v.alza = max(0.45, min(1, (h + fondo.dy * 100 - 5) / 84)); return v }
    /// Qué costado se ve: el izquierdo si el fondo se va hacia la izquierda, el derecho si se va hacia la derecha; de frente, ninguno.
    var costado: Int { fondo.dx < -0.01 ? -1 : fondo.dx > 0.01 ? 1 : 0 }
}

/// Lo encendida que está una habitación.
enum Bombilla: Equatable {
    case encendida, tenue, apagada
    var tinte: Pigmento {
        switch self {
        case .encendida: Pigmento(1, 0.985, 0.94)
        case .tenue: Pigmento(0.62, 0.62, 0.68)
        case .apagada: Pigmento(0.25, 0.30, 0.45)
        }
    }
}

/// El dibujante: cada forma lleva su contorno a tinta y tres tonos, uno por cara.
struct Obra {
    var c: GraphicsContext
    var v: Mirada
    var luz = Bombilla.encendida
    var tinta = Pigmento(0x232a3d), grosor = 1.0

    func pared(_ h: Double) -> Obra { var o = self; o.v = v.pared(h); return o }

    func color(_ k: UInt32, _ f: Double = 1) -> Color { Pigmento(k).por(f).por(luz.tinte).color }
    var trazo: Color { tinta.por(luz == .encendida ? Pigmento(1, 1, 1) : Pigmento(0.55, 0.6, 0.75)).color }

    func cara(_ q: [CGPoint], _ k: UInt32, _ f: Double = 1, borde: Bool = true) {
        let p = Path {
            $0.addLines(q); $0.closeSubpath()
        }
        c.fill(p, with: .color(color(k, f)))
        if borde { c.stroke(p, with: .color(trazo), style: StrokeStyle(lineWidth: grosor, lineJoin: .round)) }
    }
    /// Una caja: x, fondo y altura de su esquina; ancho, fondo y alto.
    func caja(_ x: Double, _ d: Double, _ z: Double, _ w: Double, _ p: Double, _ h: Double, _ k: UInt32, borde: Bool = true) {
        if v.costado != 0 {
            let l = v.costado < 0 ? x : x + w
            cara([v.p(l, d, z), v.p(l, d + p, z), v.p(l, d + p, z + h), v.p(l, d, z + h)], k, 0.74, borde: borde)
        }
        cara([v.p(x, d, z + h), v.p(x + w, d, z + h), v.p(x + w, d + p, z + h), v.p(x, d + p, z + h)], k, 1.1, borde: borde)
        cara([v.p(x, d, z), v.p(x + w, d, z), v.p(x + w, d, z + h), v.p(x, d, z + h)], k, 0.92, borde: borde)
    }
    /// Un rollo de pie: una maceta, una papelera, un taburete.
    func rollo(_ x: Double, _ d: Double, _ z: Double, _ r: Double, _ h: Double, _ k: UInt32, arriba: Double = 1, borde: Bool = true) {
        let a = v.p(x, d, z), b = v.p(x, d, z + h), ry = r * 0.42, R = r * arriba, Ry = ry * arriba
        let p = Path {
            $0.move(to: CGPoint(x: b.x - R, y: b.y)); $0.addLine(to: CGPoint(x: a.x - r, y: a.y))
            $0.addQuadCurve(to: CGPoint(x: a.x + r, y: a.y), control: CGPoint(x: a.x, y: a.y + ry * 2));
            $0.addLine(to: CGPoint(x: b.x + R, y: b.y)); $0.closeSubpath()
        }
        c.fill(p, with: .color(color(k, 0.86))); if borde { c.stroke(p, with: .color(trazo), lineWidth: grosor) }
        let t = Path(ellipseIn: CGRect(x: b.x - R, y: b.y - Ry, width: R * 2, height: Ry * 2))
        c.fill(t, with: .color(color(k, 1.1))); if borde { c.stroke(t, with: .color(trazo), lineWidth: grosor) }
    }
    /// Algo plano colgado en la pared del fondo.
    func cuadro(_ x: Double, _ z: Double, _ w: Double, _ h: Double, _ k: UInt32, fondo: Double = 100, borde: Bool = true) {
        cara([v.p(x, fondo, z), v.p(x + w, fondo, z), v.p(x + w, fondo, z + h), v.p(x, fondo, z + h)], k, borde: borde)
    }
    func linea(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ k: UInt32, _ g: Double = 1) {
        c.stroke(
            Path {
                $0.move(to: v.p(a.0, a.1, a.2)); $0.addLine(to: v.p(b.0, b.1, b.2))
            }, with: .color(color(k)), style: StrokeStyle(lineWidth: g, lineCap: .round))
    }
    func punto(_ x: Double, _ d: Double, _ z: Double, _ r: Double, _ k: UInt32, borde: Bool = false) {
        let q = v.p(x, d, z), e = Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: r * 2, height: r * 2))
        c.fill(e, with: .color(color(k))); if borde { c.stroke(e, with: .color(trazo), lineWidth: grosor) }
    }
    /// Una sombra en el suelo, debajo de algo.
    func sombra(_ x: Double, _ d: Double, _ w: Double, _ p: Double) {
        let q = [v.p(x, d, 0), v.p(x + w, d, 0), v.p(x + w, d + p, 0), v.p(x, d + p, 0)]
        c.fill(
            Path {
                $0.addLines(q); $0.closeSubpath()
            }, with: .color(.black.opacity(0.16)))
    }
    /// Una hoja: del pie a la punta, con su barriga.
    func hoja(_ a: CGPoint, _ b: CGPoint, _ g: Double, _ k: UInt32, _ f: Double = 1) {
        let m = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), l = max(1, hypot(b.x - a.x, b.y - a.y)),
            n = CGVector(dx: -(b.y - a.y) / l * g, dy: (b.x - a.x) / l * g)
        let p = Path {
            $0.move(to: a); $0.addQuadCurve(to: b, control: CGPoint(x: m.x + n.dx, y: m.y + n.dy));
            $0.addQuadCurve(to: a, control: CGPoint(x: m.x - n.dx, y: m.y - n.dy))
        }
        c.fill(p, with: .color(color(k, f))); c.stroke(p, with: .color(trazo.opacity(0.75)), lineWidth: grosor * 0.7)
    }
}

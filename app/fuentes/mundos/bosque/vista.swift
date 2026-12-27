// vista.swift — qué bosque toca: de qué tamaño, en qué estación y con qué luz. Y el bosque pequeño de la barra, los widgets y las muestras.
import SwiftUI

/// Qué bosque se pide. Dos iguales son el mismo dibujo.
struct Vista: Hashable {
    /// Se cambia al tocar el dibujo, para que no salga uno guardado de antes.
    static let version = 5
    var ancho: Int, alto: Int, epoca: Paisaje.Epoca, luz: Paisaje.Luz
    /// Por dónde pasa el sendero y dónde acaba la tierra. Sin ellos, solo bosque.
    var sendero: CGRect?, costa: Int?, conLago = true, escala = 2.0

    /// El de esta ventana, ahora mismo.
    init(_ s: CGSize, _ t: Date, sendero: CGRect? = nil, costa: Double? = nil, conLago: Bool = true) {
        ancho = max(60, Int(s.width)); alto = max(40, Int(s.height)); epoca = Self.epoca(t); luz = Self.luz(t)
        self.sendero = sendero.map {
            CGRect(x: $0.minX.rounded(), y: $0.minY.rounded(), width: $0.width.rounded(), height: $0.height.rounded())
        }
        self.costa = costa.map { Int($0) }; self.conLago = conLago
    }
    static func epoca(_ t: Date) -> Paisaje.Epoca {
        switch Estilo.yo.variante.nombre {
        case "Primavera": return .primavera
        case "Verano": return .verano
        case "Otoño": return .otono
        case "Invierno": return .invierno
        default:
            // Las de verdad, por el hemisferio de cada uno: en junio, en Buenos Aires, es invierno
            let c = Fechas.cal.dateComponents([.month, .day], from: t), sur = Persona.yo.lat < 0, dia = (c.month ?? 1) * 100 + (c.day ?? 1)
            switch dia {
            case 320..<621: return sur ? .otono : .primavera
            case 621..<922: return sur ? .invierno : .verano
            case 922..<1201: return sur ? .primavera : .otono  // el invierno, desde diciembre: con la nieve se espera la Navidad
            default: return sur ? .verano : .invierno
            }
        }
    }
    static func luz(_ t: Date) -> Paisaje.Luz {
        let h = Double(Fechas.cal.component(.hour, from: t)) + Double(Fechas.cal.component(.minute, from: t)) / 60
        if Estilo.noche(t) { return .noche }
        return Estilo.noche(t.addingTimeInterval(5400)) && h > 12 ? .tarde : h < 10 ? .manana : .dia
    }
    /// La misma, con otra luz.
    func con(_ l: Paisaje.Luz) -> Vista { var v = self; v.luz = l; return v }
    var trazado: [CGPoint] { sendero.map(Self.trazado) ?? [] }
    /// La curva del sendero dentro de su sitio: de abajo a la izquierda hasta arriba a la derecha o, si es alto, subiendo en eses.
    static func trazado(_ r: CGRect) -> [CGPoint] {
        let q: [(Double, Double)] =
            r.height > r.width * 0.95
            ? [(0.30, 1), (0.66, 0.86), (0.72, 0.68), (0.34, 0.52), (0.30, 0.36), (0.66, 0.20), (0.62, 0)]
            : [(0, 0.98), (0.17, 0.80), (0.33, 0.78), (0.47, 0.52), (0.64, 0.56), (0.80, 0.30), (1, 0.06)]
        return q.map { CGPoint(x: r.minX + $0.0 * r.width, y: r.minY + $0.1 * r.height) }
    }
    func pinta() -> CGImage? {
        let p = Paisaje(
            ancho: Double(ancho), alto: Double(alto), epoca: epoca, luz: luz, sendero: trazado, costa: costa.map(Double.init),
            conLago: conLago, escala: escala)
        return Pincel.solo { p.pinta() }
    }
    /// Por dónde empiezan todos los de este tamaño.
    var medida: String { "\(Self.version)-\(ancho)x\(alto)-" }
    var nombre: String {
        let s = sendero.map { "\(Int($0.minX))-\(Int($0.minY))-\(Int($0.width))-\(Int($0.height))" } ?? "sin"
        return "\(medida)\(epoca)-\(luz)-\(s)-\(costa ?? 0)-\(conLago ? 1 : 0)-\(Int(escala))"
    }
}

/// Un trozo de bosque pequeño, para la barra, los widgets y las muestras: se dibuja al momento y se recuerda.
struct TiraDeBosque: View {
    let ahora: Date
    var epoca: Paisaje.Epoca?, conLago = true
    nonisolated(unsafe) private static var hechas: [Vista: CGImage] = [:]
    var body: some View {
        GeometryReader { g in
            if let im = Self.hecha(g.size, ahora, epoca, conLago) {
                Image(decorative: im, scale: 2).resizable().interpolation(.high).frame(width: g.size.width, height: g.size.height)
            }
        }
    }
    private static func hecha(_ s: CGSize, _ t: Date, _ e: Paisaje.Epoca?, _ lago: Bool) -> CGImage? {
        guard s.width > 20, s.height > 20 else { return nil }
        // Lo pequeño, visto de más lejos: con árboles de tamaño normal cabrían cuatro
        let k = s.height < 200 ? 1.55 : 1.15
        var v = Vista(CGSize(width: s.width * k, height: s.height * k), t, conLago: lago); v.escala = 2 / k; if let e { v.epoca = e }
        if let h = hechas[v] { return h }
        if hechas.count > 24 { hechas = [:] }
        let im = v.pinta(); hechas[v] = im; return im
    }
}

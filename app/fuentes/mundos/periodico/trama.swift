// trama.swift — una foto de periódico: cualquier dibujo pasado a puntos de tinta, gordos donde es oscuro y finos donde es claro. Debajo, a
// otro ángulo, los puntos del color de la edición. Se calcula una vez y se guarda.
import SwiftUI

struct Trama {
    struct Punto { let p: CGPoint, r: Double }
    let negros: [Punto], color: [Punto]

    @MainActor private static var hechas: [String: Trama] = [:]
    /// `clave` dice qué foto es: si ya está hecha a ese tamaño, no se repite.
    @MainActor static func de(_ clave: String, _ t: CGSize, paso: Double, oscura: Bool, @ViewBuilder _ que: () -> some View) -> Trama {
        let id = "\(clave)-\(Int(t.width))x\(Int(t.height))-\(paso)-\(oscura)"
        if let h = hechas[id] { return h }
        if hechas.count > 5 { hechas = [:] }
        let w = max(8, Int(t.width / 2)), h = max(8, Int(t.height / 2)),
            r = ImageRenderer(content: que().frame(width: t.width, height: t.height).environment(\.colorScheme, .light))
        r.scale = 0.5
        var px = [UInt8](repeating: 255, count: w * h * 4)
        if let i = r.cgImage,
            let c = CGContext(
                data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        {
            c.interpolationQuality = .high; c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        func en(_ q: CGPoint) -> (Double, Double, Double) {
            let x = min(w - 1, max(0, Int(q.x / 2))), y = min(h - 1, max(0, Int(q.y / 2))), k = (y * w + x) * 4
            return (Double(px[k]) / 255, Double(px[k + 1]) / 255, Double(px[k + 2]) / 255)
        }
        func malla(_ g: Double, _ p: Double, _ cuanto: ((Double, Double, Double)) -> Double) -> [Punto] {
            var l: [Punto] = []; let n = Int(hypot(t.width, t.height) / p / 2) + 2, o = CGPoint(x: t.width / 2, y: t.height / 2)
            for i in -n...n {
                for j in -n...n {
                    let x = Double(i) * p, y = Double(j) * p,
                        q = CGPoint(x: o.x + x * cos(g) - y * sin(g), y: o.y + x * sin(g) + y * cos(g))
                    guard q.x > -p, q.y > -p, q.x < t.width + p, q.y < t.height + p else { continue }
                    let v = cuanto(en(q)); if v > 0.02 { l.append(Punto(p: q, r: p * 0.72 * min(1, v).squareRoot())) }
                }
            }
            return l
        }
        let a = Trama(
            // En papel negro la tinta es blanca: los puntos van donde hay luz
            negros: malla(.pi / 4, paso) { k in
                let l = 0.299 * k.0 + 0.587 * k.1 + 0.114 * k.2;
                return oscura ? pow(max(0, l - 0.16) / 0.84, 1.7) * 0.9 : max(0, 0.82 - l) / 0.82 * 1.04
            },
            color: malla(.pi / 12, paso * 1.12) { k in
                let m = max(k.0, k.1, k.2), n = min(k.0, k.1, k.2); return m < 0.05 ? 0 : (m - n) * (k.0 >= k.2 ? 0.30 : 0.08)
            })
        hechas[id] = a
        return a
    }
}

struct FotoDeTrama<C: View>: View {
    @Environment(\.colorScheme) var luz
    let clave: String
    var paso = 4.0
    @ViewBuilder var que: C
    var body: some View {
        GeometryReader { g in
            let t = Trama.de(clave, g.size, paso: paso, oscura: luz == .dark) { que }
            Canvas { c, _ in
                for (l, k) in [(t.color, Tono.acento), (t.negros, Tono.tinta)] {
                    var p = Path(); for q in l { p.addEllipse(in: CGRect(x: q.p.x - q.r, y: q.p.y - q.r, width: q.r * 2, height: q.r * 2)) }
                    c.fill(p, with: .color(k))
                }
            }.clipped()
        }.accessibilityHidden(true)
    }
}

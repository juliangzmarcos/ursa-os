// osito.swift — la cara del oso de UrsaOS: su pelo, sus gestos y lo que lleva puesto. La usan la oficina, el rincón, la cabecera y los
// widgets (25 dic 2026). Está dibujada a mano sobre un lienzo de 220 × 128, con la cabeza en (110, 60).
import SwiftUI

enum Oso {
    /// El color de cada uno va con su sala.
    private static let pelos: [String: (UInt32, UInt32)] = [
        "recepcion": (0xa9714b, 0xe3c3a4), "biblioteca": (0x8b5e3c, 0xdcb893), "gimnasio": (0x6f4a32, 0xcfa684),
        "enfermeria": (0xcfd8e3, 0xf6f9fc), "banco": (0xc98b4b, 0xf2d7b0),
        "despacho": (0x7d6a5d, 0xd3c4b8), "garaje": (0x7f858f, 0xd5d9df), "salon": (0x3b3b40, 0xf4f4f4), "taller": (0x5b3a29, 0xc79a7b),
        "noticias": (0xd98a4a, 0xfbe3c8),
    ]
    private static let otros: [(UInt32, UInt32)] = [
        (0xb5653a, 0xf0cba8), (0x94724f, 0xe0c8a8), (0x5f6b7a, 0xc9d3df), (0xd1a36a, 0xf7e4c4), (0x7a4a3a, 0xd9ab94),
    ]  // los demás, según su nombre
    static func pelaje(_ nombre: String) -> (Color, Color) {
        let p = pelos[nombre] ?? otros[nombre.unicodeScalars.reduce(0) { $0 + Int($1.value) } % otros.count]
        return (Color(p.0, p.0), Color(p.1, p.1))
    }
    /// La cabeza, con la cara que toque y lo que lleve puesto. También la usan los del plano.
    static func cabeza(
        _ c: inout GraphicsContext, _ nombre: String, y: Double, t: Double, duerme: Bool, contento: Bool, mira: Double, baja: Double = 0,
        gorro: Bool = false
    ) {
        let (pelo, claro) = pelaje(nombre),
            oval = { (x: Double, y: Double, rx: Double, ry: Double) in
                Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
            }
        // La cabeza
        for x in [88.0, 132.0] { c.fill(oval(x, 40 + y, 11, 11), with: .color(pelo)); c.fill(oval(x, 41 + y, 6, 6), with: .color(claro)) }
        c.fill(oval(110, 60 + y, 30, 28), with: .color(pelo))
        if nombre == "salon" { for x in [98.0, 122.0] { c.fill(oval(x, 57 + y, 9, 9.5), with: .color(Color(0x1d1d20, 0x1d1d20))) };  }
        c.fill(oval(110, 70 + y, 15, 11), with: .color(claro)); c.fill(oval(110, 64.5 + y, 5, 3.6), with: .color(Color(0x2b2020, 0x2b2020)))
        var boca = Path(); boca.move(to: CGPoint(x: 105, y: 71.5 + y));
        boca.addQuadCurve(to: CGPoint(x: 115, y: 71.5 + y), control: CGPoint(x: 110, y: (contento ? 79 : 75.5) + y))
        c.stroke(boca, with: .color(Color(0x2b2020, 0x2b2020)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        let ojo = nombre == "salon" ? Color.white : Color(0x2b2020, 0x2b2020), pestanea = t.truncatingRemainder(dividingBy: 4.3) < 0.16
        for x in [99.0, 121.0] {
            if duerme || pestanea {
                var a = Path(); a.move(to: CGPoint(x: x - 4, y: 57 + y));
                a.addQuadCurve(to: CGPoint(x: x + 4, y: 57 + y), control: CGPoint(x: x, y: 61 + y));
                c.stroke(a, with: .color(ojo), style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
            } else {
                c.fill(oval(x + mira, 57 + y + baja, 3.1, 3.5), with: .color(ojo));
                c.fill(oval(x + mira + 1, 55.8 + y + baja, 1, 1), with: .color(.white.opacity(nombre == "salon" ? 0 : 0.9)))
            }
        }
        for x in [90.5, 129.5] { c.fill(oval(x, 66 + y, 4, 2.6), with: .color(Color(0xff8f8f, 0xff8f8f).opacity(0.35))) }
        if gorro { deNavidad(&c, y) } else { adorno(&c, nombre, y) }
    }
    /// Del 8 de diciembre a Reyes.
    private static func deNavidad(_ c: inout GraphicsContext, _ y: Double) {
        let rojo = Color(0xd9363e, 0xc92f38), blanco = Color(0xffffff, 0xf4efe9)
        c.fill(
            Path { p in
                p.move(to: CGPoint(x: 82, y: 43 + y));
                p.addCurve(to: CGPoint(x: 143, y: 31 + y), control1: CGPoint(x: 86, y: 14 + y), control2: CGPoint(x: 126, y: 6 + y))
                p.addCurve(to: CGPoint(x: 138, y: 43 + y), control1: CGPoint(x: 137, y: 28 + y), control2: CGPoint(x: 134, y: 33 + y));
                p.closeSubpath()
            }, with: .color(rojo))
        c.fill(Path(roundedRect: CGRect(x: 78, y: 37 + y, width: 64, height: 10), cornerRadius: 5), with: .color(blanco))
        c.fill(Path(ellipseIn: CGRect(x: 138, y: 26 + y, width: 13, height: 13)), with: .color(blanco))
    }
    static func portatil(_ c: inout GraphicsContext) {
        c.fill(Path(roundedRect: CGRect(x: 81, y: 80, width: 58, height: 25), cornerRadius: 4), with: .color(Color(0xc7cbd1, 0x8a8f98)))
        c.fill(Path(ellipseIn: CGRect(x: 106.5, y: 88, width: 7, height: 7)), with: .color(.white.opacity(0.85)))
    }
    /// Un libro abierto: cada pocos segundos pasa la hoja.
    static func abierto(_ c: inout GraphicsContext, _ t: Double, _ pelo: Color) {
        let hoja = Color(0xfffdf6, 0xfffdf6), renglon = Color(0xc9bfae, 0xc9bfae), pasa = max(0, t.truncatingRemainder(dividingBy: 9) - 8)
        c.fill(
            Path {
                $0.addLines([
                    CGPoint(x: 76, y: 85), CGPoint(x: 110, y: 90), CGPoint(x: 144, y: 85), CGPoint(x: 147, y: 107), CGPoint(x: 110, y: 111),
                    CGPoint(x: 73, y: 107),
                ]); $0.closeSubpath()
            }, with: .color(Tono.estudio))
        for m in [-1.0, 1.0] {
            let p = { (x: Double, y: Double) in CGPoint(x: 110 + m * x, y: y) }
            c.fill(
                Path {
                    $0.move(to: p(0, 88)); $0.addQuadCurve(to: p(32, 83), control: p(16, 81)); $0.addLine(to: p(34.5, 104));
                    $0.addQuadCurve(to: p(0, 108), control: p(17, 101)); $0.closeSubpath()
                }, with: .color(hoja))
            for i in 0..<4 {
                let y = 89.5 + Double(i) * 3.8;
                c.stroke(
                    Path {
                        $0.move(to: p(5, y + 0.8)); $0.addQuadCurve(to: p(i == 3 ? 19 : 29, y - 2), control: p(16, y - 3.4))
                    }, with: .color(renglon), lineWidth: 1.1)
            }
        }
        if pasa > 0 {
            let x = cos(pasa * .pi) * 33, alza = sin(pasa * .pi) * 15
            var h = Path(); h.move(to: CGPoint(x: 110, y: 88));
            h.addQuadCurve(to: CGPoint(x: 110 + x, y: 83 - alza), control: CGPoint(x: 110 + x * 0.5, y: 80 - alza))
            h.addLine(to: CGPoint(x: 110 + x, y: 104 - alza));
            h.addQuadCurve(to: CGPoint(x: 110, y: 108), control: CGPoint(x: 110 + x * 0.5, y: 101 - alza)); h.closeSubpath()
            c.fill(h, with: .color(Color(0xf3ecdd, 0xf3ecdd)))
        }
        for x in [74.0, 146.0] { c.fill(Path(ellipseIn: CGRect(x: x - 8, y: 95, width: 16, height: 13)), with: .color(pelo)) }
    }
    /// Lo que lleva puesto cada uno.
    private static func adorno(_ c: inout GraphicsContext, _ nombre: String, _ y: Double) {
        switch nombre {
        case "biblioteca":
            var b = Path();
            b.addLines([CGPoint(x: 76, y: 32 + y), CGPoint(x: 110, y: 19 + y), CGPoint(x: 144, y: 32 + y), CGPoint(x: 110, y: 45 + y)]);
            b.closeSubpath(); c.fill(b, with: .color(Color(0x2b2f3a, 0x11131a)))
            c.stroke(
                Path {
                    $0.move(to: CGPoint(x: 110, y: 32 + y)); $0.addLine(to: CGPoint(x: 137, y: 38 + y));
                    $0.addLine(to: CGPoint(x: 137, y: 50 + y))
                }, with: .color(Tono.plazo), lineWidth: 1.8)
        case "gimnasio":
            c.fill(Path(roundedRect: CGRect(x: 81, y: 41 + y, width: 58, height: 7), cornerRadius: 3), with: .color(Tono.examen))
        case "despacho":
            var b = Path();
            b.addLines([
                CGPoint(x: 106, y: 88), CGPoint(x: 114, y: 88), CGPoint(x: 117, y: 108), CGPoint(x: 110, y: 114), CGPoint(x: 103, y: 108),
            ]); b.closeSubpath(); c.fill(b, with: .color(Tono.acento))
        case "recepcion":
            for x in [99.0, 121.0] {
                c.stroke(
                    Path(ellipseIn: CGRect(x: x - 7.5, y: 49.5 + y, width: 15, height: 15)), with: .color(Color(0x3a2a20, 0x20160f)),
                    lineWidth: 1.7)
            }
            c.stroke(
                Path {
                    $0.move(to: CGPoint(x: 106.5, y: 56 + y)); $0.addLine(to: CGPoint(x: 113.5, y: 56 + y))
                }, with: .color(Color(0x3a2a20, 0x20160f)), lineWidth: 1.7)
        case "taller":
            c.fill(Path(roundedRect: CGRect(x: 83, y: 32 + y, width: 54, height: 12), cornerRadius: 6), with: .color(Tono.plazo));
            c.fill(Path(roundedRect: CGRect(x: 78, y: 41 + y, width: 64, height: 5), cornerRadius: 2.5), with: .color(Tono.plazo))
        case "noticias":  // la visera
            c.fill(Path(ellipseIn: CGRect(x: 78, y: 40 + y, width: 64, height: 13)), with: .color(Color(0x2f7d5b, 0x2f7d5b)));
            c.fill(
                Path(roundedRect: CGRect(x: 82, y: 34 + y, width: 56, height: 11), cornerRadius: 5), with: .color(Color(0x3f9a72, 0x3f9a72))
            )
        default: break
        }
    }
}

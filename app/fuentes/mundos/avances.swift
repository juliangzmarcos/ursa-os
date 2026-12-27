// avances.swift — cuánto se lleva de algo, a la manera de cada mundo. Va aparte porque los widgets también lo dibujan, y ellos no llevan los
// mundos enteros dentro.
import SwiftUI

struct Avance: View {
    let valor: Double
    var color = Tono.tinta, alto: CGFloat = 6
    var body: some View { dibujo.accessibilityHidden(true) }
    @ViewBuilder private var dibujo: some View {
        switch Estilo.yo.tema {
        case .bosque: Barritas(v: valor, color: color, alto: alto)
        case .papel: Tinta(v: valor, color: color, alto: alto)
        case .ciudad: Ventanas(v: valor, color: color, alto: alto)
        case .periodico: Grabado(v: valor, color: color, alto: alto)
        case .consola: Bloques(v: valor, color: color)
        case .salidas: Despegue(v: valor, color: color, alto: alto)
        case .carrete: Expuesta(v: valor, color: color, alto: alto)
        }
    }
}

/// Barritas, como en los cuadros de un campo de golf: se cuentan de un vistazo.
private struct Barritas: View {
    let v: Double, color: Color, alto: CGFloat
    var body: some View {
        Canvas { c, s in
            let paso = 5.0, n = max(1, Int(s.width / paso)), van = v <= 0 ? 0 : max(1, Int((Double(n) * min(1, v)).rounded()))
            for i in 0..<n {
                c.fill(
                    Path(roundedRect: CGRect(x: Double(i) * paso, y: 0, width: 2.4, height: s.height), cornerRadius: 1.2),
                    with: .color(i < van ? color : Tono.tinta.opacity(0.17)))
            }
        }.frame(height: max(9, alto + 3))
    }
}

/// Una línea fina con el tramo hecho en tinta.
private struct Tinta: View {
    let v: Double, color: Color, alto: CGFloat
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Tono.tinta.opacity(0.14)).frame(height: 2)
                Capsule().fill(color).frame(width: v <= 0 ? 0 : max(4, g.size.width * min(1, v)), height: 4)
            }.frame(maxHeight: .infinity)
        }.frame(height: max(5, alto))
    }
}

/// Ventanas que se van encendiendo.
private struct Ventanas: View {
    let v: Double, color: Color, alto: CGFloat
    var body: some View {
        GeometryReader { g in
            let n = max(6, Int(g.size.width / 13))
            HStack(spacing: 3) {
                ForEach(0..<n, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 1.5).fill(Double(i) < v * Double(n) - 0.001 ? color : Tono.tinta.opacity(0.14)).overlay {
                        RoundedRectangle(cornerRadius: 1.5).strokeBorder(Tono.tinta.opacity(0.32), lineWidth: 0.8)
                    }
                }
            }
        }.frame(height: max(9, alto))
    }
}

/// Un filete que se va llenando de tinta, rayado como un grabado.
private struct Grabado: View {
    let v: Double, color: Color, alto: CGFloat
    var body: some View {
        Canvas { c, s in
            let r = CGRect(origin: .zero, size: s).insetBy(dx: 0.5, dy: 0.5), w = r.width * min(1, max(0, v)),
                l = CGRect(x: r.minX, y: r.minY, width: w, height: r.height)
            ; var d = c; d.clip(to: Path(l))
            for x in stride(from: -r.height, through: r.width, by: 3.2) {
                d.stroke(
                    Path {
                        $0.move(to: CGPoint(x: x, y: r.maxY)); $0.addLine(to: CGPoint(x: x + r.height, y: r.minY))
                    }, with: .color(color), lineWidth: 1.7)
            }
            c.stroke(Path(r), with: .color(Tono.tinta.opacity(0.75)), lineWidth: 0.8);
            if v > 0 { c.fill(Path(CGRect(x: w - 1, y: 0, width: 1.6, height: s.height)), with: .color(Tono.tinta)) }
        }.frame(height: max(9, alto))
    }
}

/// La pista, y el avión por donde vaya.
private struct Despegue: View {
    let v: Double, color: Color, alto: CGFloat
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, x = max(0, min(1, v)) * (w - 14), y = g.size.height / 2
            Capsule().fill(Tono.tinta.opacity(0.16)).frame(height: 3).offset(y: y - 1.5);
            Capsule().fill(color).frame(width: x + 4, height: 3).offset(y: y - 1.5)
            Image(systemName: "airplane").font(.system(size: 14, weight: .bold)).foregroundStyle(color).frame(width: 14, height: 14).offset(
                x: x, y: y - 7)
        }.frame(height: max(14, alto))
    }
}

/// Un trozo de película: lo ya expuesto, con su color.
private struct Expuesta: View {
    let v: Double, color: Color, alto: CGFloat
    var body: some View {
        Canvas { c, s in
            let n = max(5, Int(s.width / 15)), paso = s.width / Double(n),
                dentro = CGRect(x: 0, y: 3.4, width: s.width, height: s.height - 6.8)
            var tira = Path(CGRect(origin: .zero, size: s))
            for i in 0..<(n * 3) {
                let x = (Double(i) + 0.5) * paso / 3 - 1.1
                for y in [0.9, s.height - 2.5] { tira.addRect(CGRect(x: x, y: y, width: 2.2, height: 1.6)) }
            }
            c.fill(tira, with: .color(Color(0x232127, 0x08070a)), style: FillStyle(eoFill: true))
            for i in 0..<n {
                let r = CGRect(x: Double(i) * paso + 0.9, y: dentro.minY, width: paso - 1.8, height: dentro.height),
                    f = min(1, max(0, min(1, v) * Double(n) - Double(i)))
                c.fill(Path(r), with: .color(Color(0xe6e4ea, 0x3a383f)))
                if f > 0 {
                    c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width * f, height: r.height)), with: .color(color.siempre(.dark)))
                }
            }
        }.frame(height: max(14, alto + 5))
    }
}

/// [██████░░░░░░] en la rejilla de la letra.
struct Bloques: View {
    let v: Double, color: Color
    var body: some View {
        GeometryReader { g in
            let n = max(4, Int(g.size.width / 7.25) - 8), l = Int((min(1, max(0, v)) * Double(n)).rounded())
            let lleno = Text(verbatim: String(repeating: "█", count: l)).foregroundStyle(color),
                vacio = Text(verbatim: String(repeating: "░", count: n - l)).foregroundStyle(Tono.tinta.opacity(0.3)),
                tanto = String(repeating: " ", count: max(0, 4 - "\(Int(v * 100))%".count + 1)) + "\(Int((v * 100).rounded()))%"
            Text("[\(lleno)\(vacio)]\(Text(verbatim: tanto))").foregroundStyle(.secondary).font(.mono(12)).lineLimit(1).fixedSize()
        }.frame(height: 15)
    }
}

extension Font { static func mono(_ t: CGFloat) -> Font { .system(size: t, design: .monospaced) } }

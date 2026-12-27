// estampas.swift — el dibujo pequeño de cada mundo: la cabecera de la ventanita de la barra, de los widgets y del iPhone. Encima va siempre
// lo que hay que leer, a la izquierda, en el color `sobreDibujo` de su ficha: por ahí el dibujo se queda callado.
import SwiftUI

struct Portada: View {
    let ahora: Date
    var estilo = Estilo.yo
    var body: some View {
        switch estilo.tema {
        case .bosque:
            TiraDeBosque(ahora: ahora).overlay {
                LinearGradient(colors: [.black.opacity(0.42), .black.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        case .papel: EnPapel(ahora: ahora)
        case .ciudad:
            Horizonte(noche: 1, nieve: Vista.epoca(ahora) == .invierno, alto: 0.74).overlay {
                LinearGradient(
                    colors: [Color(0x0b1430, 0x0b1430).opacity(0.78), Color(0x0b1430, 0x0b1430).opacity(0.12)], startPoint: .leading,
                    endPoint: .trailing)
            }
        case .periodico:
            EnTrama(papel: estilo.variante.papel ?? estilo.tema.ficha.fondo, tinta: estilo.tema.ficha.tinta, color: estilo.variante.color)
        case .consola: EnPantalla(fondo: estilo.tema.ficha.fondo, color: estilo.variante.color)
        case .salidas:
            Canvas { c, s in Pista.fondo(c, s, ahora, Vista.epoca(ahora) == .invierno) }.overlay {
                LinearGradient(
                    colors: [Color(0x101114, 0x101114).opacity(0.93), Color(0x101114, 0x101114).opacity(0.25)], startPoint: .leading,
                    endPoint: .trailing)
            }
            .overlay(alignment: .top) { Rectangle().fill(estilo.variante.color).environment(\.colorScheme, .dark).frame(height: 4) }
        case .carrete:
            FotoChica(estilo: estilo).overlay {
                LinearGradient(colors: [.black.opacity(0.68), .black.opacity(0.12)], startPoint: .leading, endPoint: .trailing)
            }
        }
    }
}

/// Las montañas suben por abajo y se deshacen en el papel.
private struct EnPapel: View {
    let ahora: Date
    var body: some View {
        let f = Estilo.Tema.papel.ficha
        f.fondo.overlay {
            Montes(ahora: ahora).opacity(0.62).mask {
                LinearGradient(
                    stops: [.init(color: .clear, location: 0.42), .init(color: .black, location: 0.95)], startPoint: .topLeading,
                    endPoint: .bottomTrailing)
            }
        }
    }
}

/// Puntos de tinta, más gordos hacia la esquina, entre dos filetes.
private struct EnTrama: View {
    let papel: Color, tinta: Color, color: Color
    var body: some View {
        papel.overlay {
            Canvas { c, s in
                let p = 5.0, n = Int(hypot(s.width, s.height) / p) + 2
                for i in -n...n {
                    for j in 0...n {
                        let x = (Double(i) + Double(j)) * p * 0.7071, y = (Double(j) - Double(i)) * p * 0.7071;
                        guard x > 0, y > 0, x < s.width, y < s.height else { continue }
                        let f = max(0, (x / s.width - 0.45) * 1.1 + (y / s.height - 0.55) * 0.75), r = min(p * 0.62, p * 0.9 * f);
                        if r > 0.35 {
                            c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color))
                        }
                    }
                }
            }
        }
        .overlay(alignment: .top) {
            VStack(spacing: 2) {
                tinta.frame(height: 3); tinta.frame(height: 0.8)
            }
        }
    }
}

/// La pantalla de fósforo, con sus líneas y la Osa Mayor en píxeles.
private struct EnPantalla: View {
    let fondo: Color, color: Color
    var body: some View {
        fondo.overlay {
            Canvas { c, s in
                for y in stride(from: 0.0, through: s.height, by: 3) {
                    c.fill(Path(CGRect(x: 0, y: y, width: s.width, height: 1)), with: .color(.white.opacity(0.022)))
                }
                let osa = [(0.0, 0.10), (0.22, 0.0), (0.40, 0.14), (0.60, 0.26), (0.66, 0.62), (1.0, 0.66), (0.98, 0.28)],
                    w = min(150, s.width * 0.42), h = w * 0.62, o = CGPoint(x: s.width - w - 18, y: max(12, (s.height - h) * 0.42)), q = 6.0
                let p = osa.map { CGPoint(x: ((o.x + $0.0 * w) / q).rounded() * q, y: ((o.y + $0.1 * h) / q).rounded() * q) }
                for (a, b) in zip(p.indices, p.indices.dropFirst()) + [(3, 6)] {
                    let n = Int(max(abs(p[b].x - p[a].x), abs(p[b].y - p[a].y)) / q); guard n > 1 else { continue }
                    for i in 1..<n {
                        let f = Double(i) / Double(n), x = ((p[a].x + (p[b].x - p[a].x) * f) / q).rounded() * q,
                            y = ((p[a].y + (p[b].y - p[a].y) * f) / q).rounded() * q
                        ; c.fill(Path(CGRect(x: x + 2, y: y + 2, width: 2, height: 2)), with: .color(color.opacity(0.45)))
                    }
                }
                for x in p { c.fill(Path(CGRect(x: x.x, y: x.y, width: q, height: q)), with: .color(color)) }
            }
        }
    }
}

// tono.swift — los colores, para la app y para los widgets. Cuáles son lo dice la ficha de cada mundo (estilo.swift).
import SwiftUI

extension Color {
    /// Un color para el modo claro y otro para el oscuro, en hexadecimal.
    init(_ claro: UInt32, _ oscuro: UInt32) {
        #if os(iOS)
            self.init(
                uiColor: UIColor { a in
                    let v = a.userInterfaceStyle == .dark ? oscuro : claro
                    return UIColor(
                        red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
                })
        #else
            self.init(
                nsColor: NSColor(name: nil) { a in
                    let v = a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? oscuro : claro
                    return NSColor(
                        srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
                })
        #endif
    }
    /// El de un modo, sea cual sea el de donde se pinte.
    func siempre(_ l: ColorScheme) -> Color { var e = EnvironmentValues(); e.colorScheme = l; return Color(resolve(in: e)) }
}

enum Tono {
    static var fondo: Color { Estilo.yo.variante.papel ?? Estilo.ficha.fondo }
    static var carta: Color { Estilo.yo.variante.papel ?? Estilo.ficha.carta }
    static var tinta: Color { Estilo.ficha.tinta }
    static var acento: Color { Estilo.yo.variante.color }
    /// Lo que se lee encima de una mancha de color: blanco de día; de noche los colores son claros y se lee en negro.
    static let sobre = Color(0xffffff, 0x10151a)
    static var linea: Color { tinta.opacity(0.13) }
    static var suave: Color { tinta.opacity(0.055) }
    // Cada cosa del día, con el color que le da el mundo
    static var uni: Color { de("uni") }
    static var estudio: Color { de("estudio") }
    static var examen: Color { de("examen") }
    static var plazo: Color { de("plazo") }
    static var deporte: Color { de("deporte") }
    static var personal: Color { de("personal") }
    static var familia: Color { de("familia") }
    static var proyecto: Color { de("proyecto") }
    static var idea: Color { de("idea") }

    static func de(_ tipo: String) -> Color {
        let t = Estilo.ficha.tipos
        switch tipo {
        case "clase", "apuntes", "audios": return t["uni"] ?? t["otro"]!
        default: return t[tipo] ?? t["otro"]!  // un festivo no es un examen: va en gris
        }
    }
    static func nombre(_ tipo: String) -> String {
        [
            "clase": "Clase", "uni": "Universidad", "estudio": "Estudio", "examen": "Examen", "deporte": "Deporte", "personal": "Personal",
            "familia": "Familia y amigos", "festivo": "Festivo", "plazo": "Plazo",
        ][tipo] ?? "Calendario"
    }
    static func icono(_ tipo: String) -> String {
        switch tipo {
        case "clase", "uni": "building.columns.fill"
        case "estudio": "book.fill"
        case "examen": "pencil.and.list.clipboard"
        case "deporte": "figure.martial.arts"
        case "familia": "person.2.fill"
        case "festivo": "party.popper.fill"
        default: "circle.fill"
        }
    }
}

extension EnvironmentValues {
    /// Al ancho de un iPhone: menos margen, listas en vez de cuadrículas y sin lo que solo vale delante del Mac.
    var movil: Bool {
        get { self[AnchoDeMovil.self] }
        set { self[AnchoDeMovil.self] = newValue }
    }
}

/// A mano y no con @Entry: esa macro solo viene con Xcode entero, y así la app se construye con las herramientas básicas de Apple.
private struct AnchoDeMovil: EnvironmentKey { static let defaultValue = false }

/// Redonda del todo o recta, según el mundo.
struct Pastilla: InsettableShape {
    var dentro: CGFloat = 0
    func path(in r: CGRect) -> Path {
        let q = r.insetBy(dx: dentro, dy: dentro);
        return Path(roundedRect: q, cornerRadius: min(q.width, q.height) / 2 * min(1, Estilo.ficha.curva), style: .continuous)
    }
    func inset(by a: CGFloat) -> Pastilla { var p = self; p.dentro += a; return p }
}

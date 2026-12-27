// dibujo.swift — los símbolos y el oso asomado. En los ficheros de cada uno las cosas llevan emojis; en la app se ven como símbolos, que
// cogen el color y el grosor de lo de al lado. En los mundos que son solo texto (Periódico, Consola), ni eso.
import SwiftUI

/// El símbolo de un emoji, suelto en una línea.
struct Dibujo: View {
    let e: String
    init(_ e: String) { self.e = e }
    var body: some View {
        if Estilo.ficha.sinSimbolos {
            EmptyView()
        } else if let s = Self.simbolo(e) {
            Image(systemName: s).imageScale(.small).foregroundStyle(.secondary)
        } else {
            Text(e)
        }
    }
    static func simbolo(_ e: String) -> String? { simbolos[e.replacingOccurrences(of: "\u{fe0f}", with: "")] }
    /// «🙋 Te espera» → la mano levantada y «Te espera». Si delante no hay emoji, entero.
    static func partir(_ s: String) -> (simbolo: String?, texto: String) {
        guard let corte = s.firstIndex(of: " "), let c = s.first, !c.isLetter, !c.isNumber, !c.isASCII, !"¿¡«✓＋".contains(c) else {
            return (nil, s)
        }
        let resto = s[corte...].trimmingCharacters(in: .whitespaces)
        return resto.isEmpty ? (nil, s) : (simbolo(String(s[..<corte])), resto)
    }
    private static let simbolos = [
        "📖": "book", "📚": "books.vertical", "📝": "square.and.pencil", "✍": "square.and.pencil", "🎓": "graduationcap",
        "🏫": "building.columns", "🧭": "safari", "📅": "calendar", "🗓": "calendar", "⏰": "alarm", "⏳": "hourglass",
        "🌙": "moon", "☀": "sun.max", "💬": "bubble.left", "✉": "envelope", "📬": "envelope", "📧": "envelope", "📥": "tray.and.arrow.down",
        "🔍": "magnifyingglass", "🔎": "magnifyingglass", "🏋": "dumbbell", "🥋": "figure.martial.arts",
        "💪": "dumbbell", "🏃": "figure.run", "💶": "eurosign.circle", "💰": "eurosign.circle", "💵": "eurosign.circle", "🩺": "stethoscope",
        "💊": "pills", "🧠": "brain", "🚗": "car", "🚙": "car", "💼": "briefcase", "🐻": "hammer", "🛠": "hammer",
        "🔧": "wrench", "🎯": "target", "🔥": "flame", "🃏": "rectangle.on.rectangle", "🧩": "puzzlepiece", "🗞": "newspaper", "📰": "newspaper",
        "🙋": "hand.raised", "✅": "checkmark.circle", "⌨": "keyboard", "🔀": "arrow.left.arrow.right",
        "🕯": "lamp.desk", "📵": "iphone.slash", "🗃": "archivebox", "🚩": "flag", "🔁": "arrow.counterclockwise", "📍": "mappin",
        "🔭": "binoculars", "🧗": "figure.climbing", "🚐": "bus", "🥕": "carrot", "🍳": "frying.pan", "🎨": "paintpalette", "🎮": "gamecontroller",
        "🐶": "dog", "🐱": "cat",
        "🎸": "guitars", "🎵": "music.note", "🚲": "bicycle", "⚽": "soccerball", "🏊": "figure.pool.swim", "🔬": "flask", "🧪": "flask",
        "⚖": "scalemass", "🌍": "globe",
        "🚀": "paperplane", "🗣": "character.bubble", "📔": "book.closed", "📄": "doc", "🐾": "pawprint", "🏁": "flag.checkered", "🕒": "clock",
        "🌿": "leaf", "🌱": "leaf", "👨‍👩‍👧": "person.2", "👥": "person.2", "🎉": "checkmark.seal", "💡": "lightbulb", "📎": "paperclip",
        "📂": "folder", "📁": "folder", "🗂": "folder", "🧹": "sparkles", "💓": "waveform.path.ecg", "🤖": "cpu",
        "✨": "sparkles", "🎧": "headphones", "🎙": "mic", "📸": "camera", "📷": "camera", "🖨": "printer", "🏠": "house", "✈": "airplane",
        "🎄": "gift", "🌴": "beach.umbrella", "💻": "laptopcomputer", "🖥": "desktopcomputer", "✏": "pencil", "🚪": "door.left.hand.closed",
        "📌": "pin", "🔔": "bell", "🏆": "trophy", "🤝": "hand.thumbsup", "🪄": "wand.and.stars", "😌": "cup.and.saucer", "☕": "cup.and.saucer",
        "🐞": "ladybug",
        "👀": "eye", "🫣": "eye.slash", "📐": "ruler", "✋": "hand.raised", "📱": "iphone", "📋": "list.clipboard", "🕰": "clock",
        "📣": "megaphone", "🕶": "sunglasses", "🕳": "calendar.badge.plus", "🔤": "textformat.abc", "☑": "checkmark.square",
    ]
    /// Los que no existen en este sistema: ninguno, y lo mira una prueba.
    static func queNoEstan(_ hay: (String) -> Bool) -> [String] { Set(simbolos.values).filter { !hay($0) }.sorted() }
}

extension Text {
    /// «📖 Con Claude», con su símbolo. Si no lo hay para ese emoji, solo la palabra. A quien usa VoiceOver, sin el nombre del dibujo.
    init(con s: String) {
        let (simbolo, texto) = Dibujo.partir(s)
        self =
            simbolo == nil || Estilo.ficha.sinSimbolos
            ? Text(verbatim: texto) : Text("\(Image(systemName: simbolo!)) \(texto)").accessibilityLabel(Text(verbatim: texto))
    }
}
extension Button where Label == Text {
    init(con s: String, action: @escaping () -> Void) { self.init(action: action) { Text(con: s) } }
}

/// El oso asomado: la cabeza y las dos patas agarradas al borde de abajo. Sale en los mundos con oso (Bosque y Ciudad).
struct OsoAsomado: View {
    let ahora: Date
    var quien = "recepcion", contento = false, t = 0.6
    var body: some View {
        if Estilo.conOsos {
            Canvas { c, s in
                let k = s.width / 84; c.scaleBy(x: k, y: k); c.translateBy(x: -68, y: -10)
                let h = Fechas.cal.component(.hour, from: ahora), (pelo, claro) = Oso.pelaje(quien)
                var d = c
                Oso.cabeza(
                    &d, quien, y: sin(t * 1.6) * 0.8, t: t, duerme: h >= 23 || h < 7, contento: contento, mira: sin(t * 0.5) * 1.6,
                    gorro: Fechas.navidad(ahora))
                for x in [84.0, 136] {
                    c.fill(Path(ellipseIn: CGRect(x: x - 9, y: 77, width: 18, height: 15)), with: .color(pelo))
                    for g in [-4.0, 0, 4] {
                        c.fill(Path(ellipseIn: CGRect(x: x + g - 1.4, y: 84, width: 2.8, height: 4)), with: .color(claro.opacity(0.8)))
                    }
                }
            }
            .aspectRatio(84 / 78, contentMode: .fit).accessibilityHidden(true)
        }
    }
}

extension Dia {
    /// De qué va vestido el oso: de lo que hay ahora o de lo que viene.
    func disfraz(_ t: Date) -> String {
        switch conHora(t).first(where: { $0.fin > t })?.tipo {
        case "estudio", "clase", "uni", "examen": "biblioteca"
        case "deporte": "gimnasio"
        default: "recepcion"
        }
    }
}

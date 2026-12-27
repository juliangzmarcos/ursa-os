// estilo.swift — qué mundo ha elegido y de qué está hecho cada uno: sus colores, sus letras y sus variantes. Solo datos, sin dibujar nada:
// así lo comparten la app, la barra, los widgets y el iPhone. Lo que dibuja cada mundo está en su carpeta (mundos/bosque…).
// Se guarda en estado/estilo.json y el panel lo reparte.
//
// PARA AÑADIR UN MUNDO: su `case` y su ficha aquí; su carpeta con lo que quiera dibujar a su manera (mundo.swift dice qué se puede cambiar:
// todo tiene ya una forma de serie) y su línea en `Mundos.todos`.
import SwiftUI

struct Estilo: Equatable {
    enum Tema: String, CaseIterable, Identifiable {
        case bosque = "Bosque"
        case papel = "Papel"
        case ciudad = "Ciudad"
        case periodico = "Periódico"
        case consola = "Consola"
        case salidas = "Salidas"
        case carrete = "Carrete"
        var id: String { rawValue }
        var ficha: FichaDelMundo { FichaDelMundo.de[self]! }
        /// Los ocho de antes del 25 dic: a quien tenga uno guardado le toca el mundo que más se le parece.
        static let deAntes: [String: Tema] = [
            "Osos": .bosque, "Aurora": .bosque, "Lofi": .ciudad, "Retro": .ciudad, "Cuaderno": .papel, "Serio": .papel,
            "Revista": .periodico, "Terminal": .consola,
        ]
    }
    /// Dentro de cada mundo, su segunda decisión: la estación del bosque, la tinta del papel, el neón de la ciudad…
    struct Variante: Identifiable, Equatable {
        let nombre: String, color: Color
        /// El fondo, si esta variante trae el suyo (el papel salmón).
        let papel: Color?
        var id: String { nombre }
        init(_ n: String, _ c: Color, papel p: Color? = nil) { nombre = n; color = c; papel = p }
    }
    /// Cuándo es de noche.
    enum Modo { case comoElMac, siempreDeNoche, segunLaHora }

    var tema = Tema.bosque
    private var elegida = ""
    /// En Carrete, la foto suya que se ve; y si quiere una distinta cada día, es la de hoy.
    private(set) var foto: FotoSuya?, cadaDia = false
    init(_ t: Tema = .bosque, _ variante: String = "", foto f: FotoSuya? = nil, cadaDia c: Bool = false) {
        tema = t; elegida = t.ficha.variantes.contains { $0.nombre == variante } ? variante : ""
        if t == .carrete { foto = f; cadaDia = c && f != nil }
    }
    init(_ j: J) {
        self.init(
            Tema(rawValue: j["tema"].s) ?? Tema.deAntes[j["tema"].s] ?? .bosque, j["tinte"].s, foto: FotoSuya(j["foto"]),
            cadaDia: j["tinte"].s == Carrete.cadaDia)
    }
    var variante: Variante {
        if let foto { return Variante("Tu foto", Color(foto.claro, foto.oscuro)) }
        return tema.ficha.variantes.first { $0.nombre == elegida } ?? tema.ficha.variantes[0]
    }
    var id: String { tema.rawValue + (foto?.id ?? variante.nombre) }
    var json: [String: Any] {
        var j: [String: Any] = ["tema": tema.rawValue, "tinte": cadaDia ? Carrete.cadaDia : variante.nombre]
        if let foto { j["foto"] = foto.json }
        return j
    }

    /// El de ahora: lo pone el modelo al leerlo, o el widget antes de pintar. Al cambiar, la ventana se rehace entera (.id).
    nonisolated(unsafe) static var yo = Estilo()
    static var ficha: FichaDelMundo { yo.tema.ficha }
    static var conOsos: Bool { ficha.conOsos }
    static func radio(_ r: CGFloat) -> CGFloat { r * ficha.curva }

    /// De noche se ven oscuros también los botones, los menús y lo que sale al pulsar.
    func aOscuras(_ t: Date) -> Bool? {
        switch tema.ficha.modo {
        case .comoElMac: nil
        case .siempreDeNoche: true
        case .segunLaHora: Self.noche(t)
        }
    }
    /// En invierno anochece antes: en diciembre, a las seis; en junio, casi a las diez.
    static func noche(_ t: Date) -> Bool {
        let c = Fechas.cal.dateComponents([.hour, .minute, .dayOfYear], from: t), h = Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
        let parte = Double((c.dayOfYear ?? 1) + 10) / 365, verano = 0.5 - 0.5 * cos(parte * Double.vuelta)
        return h < 8 - 1.2 * verano || h >= 18 + 3.8 * verano
    }
}

/// De qué está hecho un mundo.
struct FichaDelMundo {
    /// Una frase, para elegirlo en Ajustes.
    let dice: String
    let modo: Estilo.Modo
    /// La letra de todo; la de los títulos puede ser otra.
    var letra = Font.Design.default, ancho = Font.Width.standard
    var rotulo: String?  // una de las que ya trae macOS y también el iPhone
    var rotuloPesa: Font.Weight?
    /// Cuánto se redondean las esquinas, respecto a lo normal.
    var curva = 1.0
    let fondo: Color, carta: Color, tinta: Color
    /// Lo que se lee encima de su dibujo (la cabecera de los widgets y de la ventanita de la barra).
    var sobreDibujo = Color.white
    let variantes: [Estilo.Variante]
    /// El color de cada cosa del día. Pocos y de la familia de cada mundo: un arcoíris no es de ninguno.
    let tipos: [String: Color]
    /// Las asignaturas. Elegidos para que los cinco se distingan entre sí también con cualquier daltonismo, y sobre su fondo
    /// (pruebas/test_colores.py lo comprueba).
    let series: [Color]
    var conOsos = false
    /// Solo texto: ni símbolos ni emojis.
    var sinSimbolos = false
    /// La luz de dentro de una carta, si no es la de fuera.
    var dentro: ColorScheme?

    private static func v(_ n: String, _ claro: UInt32, _ oscuro: UInt32) -> Estilo.Variante { .init(n, Color(claro, oscuro)) }
    private static func k(_ claro: UInt32, _ oscuro: UInt32) -> Color { Color(claro, oscuro) }

    /// La letra de sus títulos.
    func rotula(_ t: CGFloat, _ peso: Font.Weight = .semibold) -> Font {
        if let rotulo { return .custom(rotulo, fixedSize: t) }
        return .system(size: t, weight: rotuloPesa ?? peso, design: letra).width(ancho)
    }
    static let de: [Estilo.Tema: FichaDelMundo] = [
        .bosque: FichaDelMundo(
            dice: "Tu día es un sendero, y el bosque cambia contigo: amanece, nieva y se hace de noche", modo: .segunLaHora, curva: 1.15,
            fondo: k(0xdfe5e2, 0x111b26), carta: k(0xf6f8f7, 0x1d2a37), tinta: k(0x15211a, 0xeef3f1),
            variantes: [
                v("Como ahí fuera", 0x2f7d4a, 0x86cf97), v("Primavera", 0x467629, 0xb4dd7e), v("Verano", 0x2f7a35, 0x7fca7a),
                v("Otoño", 0xa95812, 0xf0a552), v("Invierno", 0x3f7391, 0x9ccbe6),
            ],
            tipos: [
                "uni": k(0x2c6f9e, 0x7fbde6), "estudio": k(0x2f7d4a, 0x86cf97), "examen": k(0xb8402a, 0xf08a6c),
                "plazo": k(0xa8700f, 0xe9bd62),
                "deporte": k(0x17766f, 0x6fd0c6), "personal": k(0x66752b, 0xc3d17a), "familia": k(0xa04a6a, 0xec9fbb),
                "proyecto": k(0x4d5f9c, 0xa5b4ee), "idea": k(0x76539b, 0xcbaae8), "otro": k(0x5e6b66, 0xa9b7b3),
            ],
            series: [k(0x2f7fd0, 0xa5d5f5), k(0xd9691e, 0xffcf70), k(0x8c2f1f, 0xf08aa8), k(0x6b4a9a, 0x8a68c4), k(0x17766f, 0x64a83c)],
            conOsos: true),
        .papel: FichaDelMundo(
            dice: "Un cuaderno bueno: papel, tinta y notas al margen escritas a mano", modo: .comoElMac, curva: 0.85,
            fondo: k(0xf4f3ef, 0x171b19), carta: k(0xfdfdfb, 0x202623), tinta: k(0x1d2823, 0xe9ebe4), sobreDibujo: k(0x1d2823, 0xe9ebe4),
            variantes: [
                v("Verde bosque", 0x24382e, 0xc3d3bd), v("Azul marino", 0x1c3557, 0xb4c9e6), v("Vino", 0x5c1f35, 0xe6b9c6),
                v("Ciruela", 0x432c5c, 0xd0bfe6), v("Carbón", 0x2a2c30, 0xd5d7da),
            ],
            tipos: [
                "uni": k(0x3c5a4c, 0xa9c4b1), "estudio": k(0x24382e, 0xc3d3bd), "examen": k(0xa4392c, 0xe89a8b),
                "plazo": k(0x8a6a24, 0xdcc07c),
                "deporte": k(0x4a6b72, 0xa7c6cd), "personal": k(0x6b7a52, 0xc4d0a9), "familia": k(0x8a5563, 0xddb1bd),
                "proyecto": k(0x4b5675, 0xb3bddc), "idea": k(0x6b5583, 0xc9b9dd), "otro": k(0x6e7570, 0xa3aaa5),
            ],
            series: [k(0x1c3557, 0x5f9fd0), k(0xd07a1a, 0xdcc07c), k(0xa4392c, 0xcf6a8c), k(0xa07fd0, 0x7f60c0), k(0x2f7a80, 0x4a8f4a)]),
        .ciudad: FichaDelMundo(
            dice: "Una torre de noche: cada cosa del día, en una habitación con la luz encendida", modo: .siempreDeNoche,
            rotulo: "AvenirNextCondensed-Heavy", curva: 0.35,
            // De claro, dentro de una habitación con la luz encendida; de oscuro, en la calle
            fondo: k(0xf3d37c, 0x14213d), carta: k(0xfbedc0, 0x22325a), tinta: k(0x1d2540, 0xf6ecd2), sobreDibujo: k(0xf6ecd2, 0xf6ecd2),
            variantes: [
                v("Bombilla", 0x1d2540, 0xffd35c), v("Neón rosa", 0xa81f63, 0xff6fae), v("Neón azul", 0x0b5f86, 0x5fd8ff),
                v("Neón verde", 0x1c6b34, 0x8dfa8a), v("Neón naranja", 0xa3460a, 0xff9c4a),
            ],
            tipos: [
                "uni": k(0x1f5c8a, 0x6db7e8), "estudio": k(0x1d2540, 0xffd35c), "examen": k(0xb02c1b, 0xff7a5c),
                "plazo": k(0x8a4b00, 0xffab4a),
                "deporte": k(0x0f6357, 0x5fd0b8), "personal": k(0x47631a, 0xa9d67a), "familia": k(0x962f58, 0xff9dbb),
                "proyecto": k(0x3b4796, 0x9fb0ff), "idea": k(0x663a94, 0xd0a6ff), "otro": k(0x565a5e, 0xb8c0d0),
            ],
            series: [k(0x1f6fb0, 0x5fd8ff), k(0xc06200, 0xc98a5a), k(0x1d2540, 0xf6ecd2), k(0xa03674, 0xff6fae), k(0x0f5a3a, 0xa9d67a)],
            conOsos: true, dentro: .light),
        .periodico: FichaDelMundo(
            dice: "La portada de hoy: tu día, contado como noticia", modo: .comoElMac, letra: .serif, curva: 0,
            fondo: k(0xf0f0ec, 0x131313), carta: k(0xf0f0ec, 0x131313), tinta: k(0x121212, 0xecebe6), sobreDibujo: k(0x121212, 0xecebe6),
            variantes: [
                v("Rojo", 0xb3131b, 0xff6b62), v("Azul", 0x123f8c, 0x8db4ff), v("Verde", 0x0e5f3a, 0x79d3a2),
                v("Solo tinta", 0x121212, 0xecebe6),
                .init("Papel salmón", k(0x7c1d2b, 0xffb59a), papel: k(0xf8dfcd, 0x1c1310)),
            ],
            tipos: [
                "examen": k(0xb3131b, 0xff6b62), "otro": k(0x121212, 0xecebe6),
            ],
            series: [k(0xb3131b, 0xe0504a), k(0x0a2a60, 0x8db4ff), k(0xb87a00, 0xe6c15a), k(0x0f7078, 0x3f9a8a), k(0x9a6ac0, 0x7f5fc0)],
            sinSimbolos: true),
        .consola: FichaDelMundo(
            dice: "Una terminal de verdad: todo en texto y sin soltar el teclado", modo: .siempreDeNoche, letra: .monospaced, curva: 0,
            fondo: k(0x0c0f0d, 0x0c0f0d), carta: k(0x121613, 0x121613), tinta: k(0xc8d3cb, 0xc8d3cb), sobreDibujo: k(0xe4ece6, 0xe4ece6),
            variantes: [
                v("Fósforo", 0x62e08a, 0x62e08a), v("Ámbar", 0xffb84d, 0xffb84d), v("Hielo", 0x74c9ff, 0x74c9ff),
                v("Lila", 0xc9a2ff, 0xc9a2ff),
                v("Blanco", 0xf0f3f0, 0xf0f3f0),
            ],
            tipos: [
                "uni": k(0x74c9ff, 0x74c9ff), "estudio": k(0x62e08a, 0x62e08a), "examen": k(0xff7b72, 0xff7b72),
                "plazo": k(0xffb84d, 0xffb84d),
                "deporte": k(0x5fd7d0, 0x5fd7d0), "personal": k(0xb7d66c, 0xb7d66c), "familia": k(0xff9ac1, 0xff9ac1),
                "proyecto": k(0x9fb0ff, 0x9fb0ff), "idea": k(0xc9a2ff, 0xc9a2ff), "otro": k(0x8b978f, 0x8b978f),
            ],
            series: [k(0x3fa862, 0x3fa862), k(0xf0f3f0, 0xf0f3f0), k(0x9a70e0, 0x9a70e0), k(0xffb84d, 0xffb84d), k(0x74c9ff, 0x74c9ff)],
            sinSimbolos: true),
        // Como en Ciudad, lo claro es lo de dentro (las tarjetas de embarque, de papel) y lo oscuro lo de fuera (la terminal, de noche)
        .salidas: FichaDelMundo(
            dice: "El panel de un aeropuerto: a qué hora sale cada cosa y si vas con tiempo", modo: .siempreDeNoche,
            rotulo: "HelveticaNeue-Bold", curva: 0.35,
            fondo: k(0xf3efe3, 0x101114), carta: k(0xf3efe3, 0x1a1b1f), tinta: k(0x17181b, 0xf4f1e6), sobreDibujo: k(0xf4f1e6, 0xf4f1e6),
            variantes: [
                v("Amarillo", 0x7a5600, 0xffc61a), v("Verde", 0x0f6a3c, 0x7fe3a0), v("Azul", 0x1a5296, 0x7cc0ff),
                v("Naranja", 0x9c4300, 0xff9a4a),
                v("Blanco", 0x17181b, 0xf4f1e6),
            ],
            tipos: [
                "uni": k(0x1a5296, 0x7cc0ff), "estudio": k(0x0f6a3c, 0x7fe3a0), "examen": k(0xb0281a, 0xff7a66),
                "plazo": k(0x7a5600, 0xffc61a),
                "deporte": k(0x0b6864, 0x6fdcd4), "personal": k(0x4b4a45, 0xe4e0d2), "familia": k(0xa02c58, 0xffa3c0),
                "proyecto": k(0x414da8, 0xaab6ff), "idea": k(0x6f379f, 0xd0aeff), "otro": k(0x5f5e58, 0xb5b3aa),
            ],
            series: [k(0xa8200f, 0xff7a66), k(0x17181b, 0xf4f1e6), k(0x175cb0, 0x5b9be6), k(0x3a9160, 0x7fe3a0), k(0xa96fd0, 0xd0aeff)],
            dentro: .light),
        // Las variantes son las tres fotos de serie; las suyas traen su propio color (FotoSuya)
        .carrete: FichaDelMundo(
            dice: "La mesa de un fotógrafo, con tus fotos: de día, copias y negativos; de noche, el proyector", modo: .segunLaHora,
            rotulo: "Futura-Medium", curva: 0.3,
            fondo: k(0xeceeec, 0x0e0d10), carta: k(0xffffff, 0x1b1a1e), tinta: k(0x18181b, 0xf3f0ea),
            variantes: [v("Atardecer", 0xb23a5c, 0xff9d7d), v("Cumbre", 0x2f5f94, 0x9cc4ee), v("Luces", 0x7a4a16, 0xffbe6b)],
            tipos: [
                "uni": k(0x1f6294, 0x82bfea), "estudio": k(0x2c6e46, 0x8bd3a0), "examen": k(0xb5321f, 0xff8a72),
                "plazo": k(0x8f5a00, 0xf2bb5c),
                "deporte": k(0x10706a, 0x74d2c9), "personal": k(0x5c6a1c, 0xc6d37c), "familia": k(0x9c3b64, 0xf2a2c0),
                "proyecto": k(0x47569e, 0xaab8f4), "idea": k(0x74479c, 0xd0aef0), "otro": k(0x5f6166, 0xaeadb2),
            ],
            series: [k(0x3e9cef, 0x2387d5), k(0xd7870e, 0xff9e4c), k(0x88071c, 0xa55c55), k(0x6b49af, 0xc5a9f4), k(0x007c53, 0x5fe5b7)]),
    ]
}

extension Font {
    /// La letra de los títulos de cada mundo.
    static func rotulo(_ t: CGFloat, _ peso: Font.Weight = .semibold) -> Font { Estilo.ficha.rotula(t, peso) }
    /// La de las notas al margen, en Papel.
    static func aMano(_ t: CGFloat) -> Font { .custom("BradleyHandITCTT-Bold", fixedSize: t) }
}

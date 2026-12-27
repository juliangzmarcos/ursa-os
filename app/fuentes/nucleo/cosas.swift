// cosas.swift — cada cosa que llega del panel, con su tipo: un evento, un plazo, una asignatura, una sesión, una noticia…
import Foundation

struct Evento: Identifiable, Equatable {
    var inicio: Date, fin: Date
    let todoElDia: Bool, crudo: String, lugar: String, tipo: String, asignatura: String, notas: String, calendario: String, repite: Bool
    let deSerie: String  // el tipo según su calendario: un examen de fuera de la uni es de los personales
    var id: String { "\(Fechas.iso(inicio)) \(Fechas.hora(inicio)) \(crudo)" }
    var minutos: Int { max(0, Int(fin.timeIntervalSince(inicio) / 60)) }

    init?(_ j: J) {
        guard let i = Fechas.lee(j["inicio"].s), let f = Fechas.lee(j["fin"].s) else { return nil }
        inicio = i; fin = f; todoElDia = j["todoElDia"].b; lugar = j["lugar"].s; asignatura = j["asignatura"].s; notas = j["notas"].s;
        calendario = j["calendario"].s; repite = j["repite"].b; deSerie = j["tipo"].s
        crudo = j["titulo_corto"].s.isEmpty ? j["titulo"].s : j["titulo_corto"].s
        // El panel los llama «uni»: aquí el examen se ve distinto
        tipo = Texto.sinEmoji(crudo).lowercased().hasPrefix("examen") ? "examen" : j["tipo"].s
        let p = Texto.partir(crudo); titulo = Texto.sinGritar(p.0); detalle = p.1
    }
    /// «📚 Química, bloque 1: enlaces y geometría (1 h 30)» → «Química, bloque 1» y «enlaces y geometría»
    let titulo: String, detalle: String
    var deVariosDias: Bool { todoElDia && !Fechas.cal.isDate(inicio, inSameDayAs: fin) }
    /// Se pregunta cientos de veces al dibujar: con días, no con textos.
    func esDe(_ d: Date) -> Bool {
        let c = Fechas.cal; if !todoElDia { return c.isDate(inicio, inSameDayAs: d) }
        let x = c.startOfDay(for: d); return c.startOfDay(for: inicio) <= x && x <= c.startOfDay(for: fin)
    }
}

struct Cosa: Identifiable, Equatable {
    let id: String, titulo: String, por: String, tipo: String, etiqueta: String, fichero: String, idHecho: String, privada: Bool,
        accion: Accion?
    init(_ j: J) {
        titulo = Texto.limpio(j["titulo"].s); por = Texto.limpio(j["por"].s); tipo = j["tipo"].s; etiqueta = j["etiqueta"].s
        // Lo que no es una fila de sus listas también se puede marcar: solo por hoy, y solo aquí
        let fila = j["hecho"]["id"].s
        fichero = fila.isEmpty ? "hoy" : j["hecho"]["fichero"].s; idHecho = fila.isEmpty ? "cosa " + j["titulo"].s : fila;
        privada = j["de_mente"].b
        let a = j["accion"].textos
        accion = a["accion"].map { n in Accion(icono: "", texto: "Empezar ›", nombre: n, p: a.filter { $0.key != "accion" }) }
        id = titulo
    }
    /// «Clase doble con Ada (11:45–13:45)», a las cinco de la tarde: ya está, se quita de en medio.
    /// Lo de estudiar no: cuenta que lo haga, no la hora.
    func pasada(_ t: Date) -> Bool {
        guard !["estudio", "examen", "apuntes"].contains(tipo),
            let r = (titulo + " " + por).firstMatch(of: #/\d{1,2}:\d{2}\s?[–-]\s?(\d{1,2}):(\d{2})/#), let h = Int(r.1), let m = Int(r.2)
        else { return false }
        let c = Fechas.cal.dateComponents([.hour, .minute], from: t), ya = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return ya >= 5 * 60 && h * 60 + m <= ya
    }
}

struct Final: Identifiable, Equatable {
    let id: String, nombre: String, fecha: Date, dias: Int, hora: String, donde: String
    let toca: String, cuando: String, salen: Int, total: Int, asignatura: String, titulo: String, peso: String
    /// «Repasar» y «Simulacro», como en el modo examen del panel.
    var acciones: [Accion] {
        let p = ["asig": asignatura, "examen": titulo, "cuando": Fechas.corta(fecha)]
        return [
            Accion(icono: "📖", texto: "Repasar", nombre: "examen-repasar", p: p),
            Accion(icono: "📝", texto: "Simulacro", nombre: "examen-simulacro", p: p),
        ]
    }
}

struct Sesion: Identifiable, Equatable { let id: String, emoji: String, titulo: String, pide: String, area: String, dias: Int }

struct Tema: Equatable { let nombre: String, estado: String, nota: String }
struct Parte: Equatable { let nombre: String, peso: Double, nota: Double?, minimo: Double? }

/// Cómo va una asignatura: el mapa de estudio (🟢🟡🔴⬜), sus notas y sus temas.
struct Asignatura: Identifiable, Equatable {
    let id: String, nombre: String, clases: Int, conApuntes: Int, sinApuntes: Int, vocabulario: Int, material: Int, ejercicios: Int,
        practica: Int, hojas: Int, apuntes: Int
    let temas: [Tema]
    var partes: [Parte]
    let verde: Int, amarillo: Int, rojo: Int, gris: Int
    var tapada = false  // en modo discreto, las notas no se enseñan
    var total: Int { verde + amarillo + rojo + gris }

    var sinNotas: Asignatura {
        var a = self
        a.partes = []; a.tapada = true
        return a
    }
    var evaluado: Double { partes.filter { $0.nota != nil }.reduce(0) { $0 + $1.peso } }
    var puntos: Double { partes.reduce(0) { $0 + ($1.nota ?? 0) * $1.peso / 100 } }
    var media: Double? { evaluado > 0 ? puntos / (evaluado / 100) : nil }
    /// La nota que hace falta de media en lo que queda para llegar al 5.
    var necesita: Double? { evaluado < 100 ? ((5 - puntos) / ((100 - evaluado) / 100) * 10 - 1e-9).rounded(.up) / 10 : nil }
    /// Lo que sale en la lista. Con el examen ya hecho no se le pide nada: solo falta que salga la nota.
    func frase(sinExamen: Bool) -> String {
        if tapada { return temas.isEmpty ? "" : "\(verde) de \(total) temas bien" }
        let quedan = partes.filter { $0.nota == nil }
        guard sinExamen, evaluado > 0, quedan.count == 1, Texto.normal(quedan[0].nombre).contains("exam"), let n = necesita, n > 0, n <= 10
        else { return frase }
        return "Falta la nota del examen: con un \(Texto.coma(n)), aprobada"
    }
    var frase: String {
        if partes.isEmpty || evaluado == 0 { return "Sin notas todavía" }
        guard let n = necesita else { return puntos >= 5 ? "Aprobada" : "Queda la recuperación" }
        var t =
            n <= 0
            ? "¡El 5 ya está asegurado!" : n > 10 ? "Ya no llega al 5 sin recuperación" : "Te basta un \(Texto.coma(n)) en lo que queda"
        if let m = partes.first(where: { $0.minimo != nil && $0.nota == nil }) {
            t += " · mínimo \(Texto.coma(m.minimo!)) en \(m.nombre.lowercased())"
        }
        return t
    }
}

struct Tarjetita: Equatable {
    let asig: String, pregunta: String, respuesta: String, esPregunta: Bool
    var tema = "", di = ""  // di: lo que se oye, si no es la pregunta (en «Mi inglés», cómo se dice bien)
    /// Lo que se puede escuchar ahora; de lo que está mal dicho, nada hasta darle la vuelta.
    func seOye(_ vuelta: Bool) -> String? { di.isEmpty ? (esPregunta ? nil : pregunta) : (vuelta ? di : nil) }
}
/// Qué baraja se practica: la de palabras de una asignatura («calculo») o la de sus fórmulas y recetas («calculo+hojas»).
enum Mazo {
    static let ingles = "ingles"  // lo que ha fallado practicando en el chat (ingles.py)
    static func deHojas(_ asig: String) -> String { asig + "+hojas" }
    static func asig(_ z: String) -> String { String(z.prefix { $0 != "+" }) }
    static func esDeHojas(_ z: String) -> Bool { z.hasSuffix("+hojas") }
}
struct Repo: Identifiable, Equatable { let id: String, nombre: String, cambios: Int, ultimo: String, mensaje: String, github: Bool }
struct Idea: Identifiable, Equatable { let id: String, fase: String, como: String, prioridad: Bool }
struct Tarea: Identifiable, Equatable { let nombre: String, cuando: String, ultima: String; var id: String { nombre } }
/// Algo de fuera de la uni sin fecha.
struct Suelta: Identifiable, Equatable { let id: String, titulo: String, emoji: String, area: String }
struct Consumo: Identifiable, Equatable { let fecha: Date, tokens: Int; var id: Date { fecha } }

/// Una semana del calendario, con sus plazos.
struct Semana: Equatable {
    var eventos: [Evento] = [], plazos: [Plazo] = []
    /// El panel no ha podido leer el Calendario: un día vacío no quiere decir que no haya nada.
    var sinCalendario = false
    init() {}
    init(_ j: J) {
        sinCalendario = !j["eventos"]["error"].s.isEmpty
        eventos = j["eventos"].l.compactMap(Evento.init).sorted { $0.inicio < $1.inicio }
        plazos = j["plazos"].l.compactMap { Plazo($0, uni: $0["fichero"].s != "tareas") }
    }
    /// Lo que cae a la vez se reparte el ancho: (columna, de cuántas). El panel web los pintaba uno encima de otro.
    static func columnas(_ evs: [Evento]) -> [String: (Int, Int)] {
        var res: [String: (Int, Int)] = [:], grupo: [(Evento, Int)] = [], hasta = Date.distantPast
        func cierra() { let n = (grupo.map(\.1).max() ?? 0) + 1; for (e, c) in grupo { res[e.id] = (c, n) }; grupo = [] }
        for e in evs.sorted(by: { ($0.inicio, $1.fin) < ($1.inicio, $0.fin) }) {
            if e.inicio >= hasta { cierra(); hasta = .distantPast }
            let ocupadas = Set(grupo.filter { $0.0.fin > e.inicio }.map(\.1))
            grupo.append((e, (0...).first { !ocupadas.contains($0) }!))
            hasta = max(hasta, e.fin)
        }
        cierra()
        return res
    }
}

/// Algo con fecha: de la lista de la uni (RECORDATORIOS.md) o de la de fuera (TAREAS.md). Los dos juntos y por orden.
struct Plazo: Identifiable, Equatable {
    let id: String, titulo: String, detalle: String, fecha: Date, hora: String, donde: String, tipo: String, fichero: String
    let carpeta: String?  // dónde abrir Claude, si es algo que se hace con él
    let emoji: String, nota: String, peso: String, asignatura: String, entrega: Bool, crudo: String

    init?(_ j: J, uni: Bool) {
        guard let f = Fechas.lee(j["fecha"].s) else { return nil }
        let crudo = j["titulo"].s, (t, d) = Texto.partir(crudo), asig = j["asignatura"].s
        fecha = f; hora = j["hora"].s; id = j["id"].s; fichero = uni ? "recordatorios" : "tareas"
        titulo = Texto.sinGritar(t)
        // «EXAMEN PRÁCTICO de guitarra en Soria: lun 28 dic»: la fecha ya se ve al lado
        detalle = d.range(of: #"^(lun|mar|mié|jue|vie|sáb|dom) \d+( \w+)?$"#, options: .regularExpression) == nil ? d : ""
        emoji = j["emoji"].s; nota = j["detalle"].s; peso = j["peso"].s; asignatura = asig; entrega = j["entrega"].b; self.crudo = crudo
        let sitio = uni ? j["donde"].s : ""
        donde = sitio.lowercased() == "con claude" ? "" : sitio
        tipo = j["examen"].b || t.lowercased().hasPrefix("examen") ? "examen" : uni ? "uni" : "personal"
        let conClaude = (sitio + crudo).lowercased().contains("claude")
        carpeta =
            tipo == "examen"
            ? nil
            : !asig.isEmpty
                ? Persona.yo.estudios
                : !conClaude
                    ? nil
                    : j["carpeta"].s.isEmpty ? Persona.yo.organizador : j["carpeta"].s
    }
    func dias(_ t: Date) -> Int { Fechas.dias(de: t, a: fecha) }
    func falta(_ t: Date) -> String {
        let d = dias(t); return d == 0 ? "hoy" : d == 1 ? "mañana" : d < 60 ? "en \(d) días" : "en \(d / 30) meses"
    }
}

struct Aviso: Identifiable, Equatable {
    let id: Int, cuando: Date, tipo: String, titulo: String, texto: String
    /// Para la lista, que va de lo último a lo primero: el que dice lo mismo que otro más nuevo ya no cuenta nada.
    static func sinRepetir(_ l: [Aviso]) -> [Aviso] {
        var dichos: Set<String> = []
        return l.filter { dichos.insert($0.titulo + "\n" + $0.texto).inserted }
    }
}

/// Algo del correo de hoy que cambia algo, sin ser urgente (lo urgente llega como aviso).
struct Correo: Identifiable, Equatable {
    let asunto: String, que: String
    var id: String { asunto + que }
}

struct DiaDeEstudio: Identifiable, Equatable {
    let fecha: Date, hecho: Int, previsto: Int, cumplido: Bool, esHoy: Bool, que: [String]
    var id: Date { fecha }
}

/// Un titular de los que elige el oso de las noticias.
struct Noticia: Identifiable, Equatable {
    let titulo: String, url: URL, fuente: String, cuando: Date?, emoji: String, porque: String, anda: Bool
    var id: String { url.absoluteString }
    /// Son de fuera: si el enlace no es de una web, no vale.
    init?(_ j: J) {
        guard let u = URL(string: j["url"].s), ["http", "https"].contains(u.scheme?.lowercased() ?? ""), u.host != nil,
            !j["titulo"].s.isEmpty
        else { return nil }
        titulo = j["titulo"].s; url = u; fuente = j["fuente"].s; cuando = Fechas.lee(j["fecha"].s); emoji = j["emoji"].s;
        porque = j["porque"].s; anda = j["anda"].b
    }
    func hace(_ ahora: Date) -> String {
        guard let c = cuando else { return "" }
        let h = Int(ahora.timeIntervalSince(c) / 3600)
        return h < 1 ? "ahora mismo" : h < 24 ? "hace \(h) h" : h < 48 ? "ayer" : "hace \(h / 24) días"
    }
}

/// Quién ha puesto el orden de hoy. Antes decía «borrador de anoche · sin confirmar», y no se entendía (25 dic).
struct Orden: Equatable {
    var origen = "", hora = "", nota = "", nuevas = 0
    init() {}
    init(_ j: J) { origen = j["origen"].s; hora = j["hora"].s; nota = Texto.limpio(j["nota"].s); nuevas = j["nuevas"].n }
    var rehecho: Bool { origen == "reordenado" }
    var quien: String {
        switch origen {
        case "claude": "como lo dejaste en tu cierre"
        case "borrador": "lo ordenó Claude anoche"
        case "reordenado": hora.isEmpty ? "lo ha ordenado Claude" : "lo ha ordenado Claude a las \(hora)"
        case "automatico": "ordenado por fechas"
        default: ""
        }
    }
}

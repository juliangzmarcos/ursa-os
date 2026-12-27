// dia.swift — el día entero: lo que deja escrito el panel en estado.json y las preguntas que se le hacen (qué hay ahora, qué queda).
import Foundation

/// El día, ya masticado para las vistas.
struct Dia: Equatable {
    var sinCalendario = false
    var generado: Date?, eventos: [Evento] = [], siguientes: [Evento] = [], cosas: [Cosa] = [], orden = Orden(), cerrado = false,
        ingles = 0, finales: [Final] = []
    var promesa = "", promesaHora = "", promesaEstado = "", cumplidas = 0, racha: [String] = []
    var ultimoUni: Date?  // la última vez que ha hablado hoy con el Claude de universidad
    var plazos: [Plazo] = [], sinHacer = 0  // sinHacer: con fecha ya pasada. Se cuenta, pero no se enseña como «vencido»
    var estudiado = 0, conClaude = 0, hechas = 0
    var estudioDias: [String: Int] = [:]  // de lunes a hoy, los minutos con el Claude de universidad
    var conAlgo: Set<String> = []  // y los días en que ha terminado algo o ha guardado cambios en un proyecto
    var deCadaDia: Set<String> = []  // los id de lo que se repite cada día (una pastilla): se marca por hoy, no se cierra
    // Lo demás del panel (23 dic)
    var modo = "", minutosHueco = 0, plazosSemana: [Plazo] = []
    var sesiones: [Sesion] = [], cerrables: [String] = [], promesas = 0, diasSin = 0
    var asignaturas: [Asignatura] = [], tarjetas: [Tarjetita] = [], palabra: Tarjetita?
    var repos: [Repo] = [], publicados = 0, objetivo = 0, ideas: [Idea] = [], sueltas: [Suelta] = []
    var logros: [String] = [], cambios = 0, sinColocar: [String] = []
    var camino = Camino(), noticias: [Noticia] = []
    var tareas: [Tarea] = [], latido: [String] = [], latidoCuando: Date?, consumo: [Consumo] = [], correo: [Correo] = []

    /// Con `ahora`, los días se cuentan desde hoy y no desde que el panel lo escribió: tras una semana sin abrir la app, un examen que ya ha
    /// pasado no sale con «-3 días» mientras se pone al día.
    static func de(_ j: J, _ ahora: Date? = nil) -> Dia {
        var d = Dia()
        if j["persona"].v is [String: Any] { Persona.yo = Persona(j["persona"]) }
        d.generado = Fechas.lee(j["generado"].s)
        let semana = Semana(j["semana"])
        d.sinCalendario = semana.sinCalendario
        d.eventos = semana.eventos; d.plazosSemana = semana.plazos
        d.siguientes = j["semana"]["siguiente"].l.compactMap(Evento.init).sorted { $0.inicio < $1.inicio }
        d.cosas = j["hoy_por_orden"]["lista"].l.map(Cosa.init).filter { !$0.titulo.isEmpty }
        d.orden = Orden(j["hoy_por_orden"]); d.cerrado = j["cierre"]["hecho"].b
        let p = j["promesas"]
        d.promesa = p["hoy"]["texto"].s; d.promesaHora = p["hoy"]["hora"].s; d.promesaEstado = p["hoy"]["estado"].s
        d.cumplidas = p["cumplidas"].n; d.racha = p["ultimas"].l.map(\.s)
        d.conClaude = j["actividad"]["minutos"].n
        // Para el panel su día acaba a las 5: pasada la medianoche, lo de ayer no cuenta para lo que toca hoy
        let suDia = j["actividad"]["fecha"].s,
            uni = j["actividad"]["areas"].l.first {
                !$0["area"].s.isEmpty && $0["area"].s == (Persona.yo.estudios as NSString).lastPathComponent
            }
        d.estudiado = d.generado.map { suDia == Fechas.iso($0) } ?? true ? uni?["minutos"].n ?? 0 : 0
        if let u = uni?["ultimo"].s, !u.isEmpty, let c = Fechas.lee(suDia + " " + u) {
            d.ultimoUni = u < "05:00" ? Fechas.cal.date(byAdding: .day, value: 1, to: c) : c
        }
        d.hechas = j["hecho_semana"]["total"].n
        d.estudioDias = (j["estudio_semana"].v as? [String: Any] ?? [:]).compactMapValues { ($0 as? NSNumber)?.intValue }
        let plan = Dictionary(j["estudiar_hoy"].l.map { ($0["asignatura"].s, $0) }, uniquingKeysWith: { a, _ in a })
        d.finales = j["examenes"].l.compactMap { e in
            guard let f = Fechas.lee(e["fecha"].s) else { return nil }
            let q = plan[e["asignatura"].s] ?? J(v: nil), dias = ahora.map { Fechas.dias(de: $0, a: f) } ?? e["dias"].n
            guard ahora == nil || dias >= 0 else { return nil }
            return Final(
                id: e["id"].s, nombre: q["nombre"].s.isEmpty ? Texto.examenDe(e["titulo"].s) : q["nombre"].s, fecha: f, dias: dias,
                hora: e["hora"].s,
                donde: e["donde"].s, toca: q["primero"]["que"].s, cuando: q["primero"]["por"].s, salen: q["salen"].n, total: q["total"].n,
                asignatura: e["asignatura"].s, titulo: e["titulo"].s, peso: e["peso"].s)
        }
        d.leerLoDemas(j)
        let todos = j["plazos"]["lista"].l.compactMap { Plazo($0, uni: true) } + j["tareas"]["lista"].l.compactMap { Plazo($0, uni: false) }
        let hoy = ahora ?? d.generado ?? Date()
        d.plazos = todos.filter { $0.dias(hoy) >= 0 }.sorted {
            (Fechas.iso($0.fecha), $0.hora.isEmpty ? "99" : $0.hora) < (Fechas.iso($1.fecha), $1.hora.isEmpty ? "99" : $1.hora)
        }
        d.deCadaDia = Set(
            todos.filter { $0.crudo.range(of: "every day|each day|daily", options: [.regularExpression, .caseInsensitive]) != nil }.map(\.id)
        )
        // Lo de cada día (una pastilla) lleva la fecha en que empezó: no es algo sin hacer
        d.sinHacer = todos.filter { $0.dias(hoy) < 0 && !d.deCadaDia.contains($0.id) }.count
        return d
    }

    private mutating func leerLoDemas(_ j: J) {
        camino = Camino(j["camino"]); noticias = j["noticias"]["lista"].l.compactMap(Noticia.init)
        modo = j["modo"]["modo"].s; minutosHueco = j["modo"]["minutos"].n
        sesiones = j["bandeja"]["esperan"].l.map {
            Sesion(id: $0["id"].s, emoji: $0["emoji"].s, titulo: $0["titulo"].s, pide: $0["pide"].s, area: $0["area"].s, dias: $0["dias"].n)
        }
        cerrables = j["bandeja"]["cerrables"].l.map { $0["titulo"].s }
        promesas = j["promesas"]["total"].n; diasSin = j["promesas"]["dias_sin"].n
        let notas = Dictionary(j["notas"].l.map { ($0["carpeta"].s, $0["partes"].l) }, uniquingKeysWith: { a, _ in a }),
            mapa = j["estudio"]["por_asignatura"]
        asignaturas = j["asignaturas"].l.map { a in
            let c = a["carpeta"].s, e = mapa[c]
            return Asignatura(
                id: c, nombre: a["nombre"].s, clases: a["clases"].n, conApuntes: a["con_apuntes"].n, sinApuntes: a["sin_apuntes"].n,
                vocabulario: a["vocabulario"].n,
                material: a["material"].n, ejercicios: a["ejercicios"].n, practica: a["examenes_practica"].n, hojas: a["hojas"].n,
                apuntes: a["apuntes"].n,
                temas: a["temas"].l.map { Tema(nombre: $0["tema"].s, estado: $0["estado"].s, nota: $0["nota"].s) },
                partes: (notas[c] ?? []).map {
                    Parte(nombre: $0["n"].s, peso: $0["peso"].d ?? 0, nota: $0["nota"].d, minimo: $0["minimo"].d)
                },
                verde: e["verde"].n, amarillo: e["amarillo"].n, rojo: e["rojo"].n, gris: e["gris"].n)
        }
        let t = { (x: J) in Tarjetita(asig: x["asig"].s, pregunta: x["q"].s, respuesta: x["a"].s, esPregunta: x["tipo"].s == "pregunta") }
        tarjetas = j["repaso"]["lista"].l.map(t); ingles = j["ingles"].n
        palabra = j["repaso"]["palabra"].hay ? t(j["repaso"]["palabra"]) : nil
        repos = j["proyectos"]["lista"].l.map {
            Repo(
                id: $0["ruta"].s, nombre: $0["nombre"].s, cambios: $0["cambios"].n, ultimo: $0["ultimo"].s, mensaje: $0["mensaje"].s,
                github: $0["github"].b)
        }
        publicados = j["proyectos"]["publicados"].n; objetivo = j["proyectos"]["objetivo"].n
        ideas = j["ideas"]["lista"].l.map { Idea(id: $0["titulo"].s, fase: $0["fase"].s, como: $0["como"].s, prioridad: $0["prioridad"].b) }
        sueltas = j["tareas"]["lista"].l.filter { Fechas.lee($0["fecha"].s) == nil }.map {
            Suelta(id: $0["id"].s, titulo: $0["titulo"].s, emoji: $0["emoji"].s, area: $0["area"].s)
        }
        logros = j["hecho_semana"]["lista"].l.map { $0["titulo"].s }; cambios = j["hecho_semana"]["commits"].n
        conAlgo = Set(j["hecho_semana"]["dias"].l.map(\.s))
        sinColocar = j["captura"]["lista"].l.map { $0["texto"].s }
        tareas = j["automaticas"]["lista"].l.map { Tarea(nombre: $0["nombre"].s, cuando: $0["cuando"].s, ultima: $0["ultima"].s) }
        latido = j["automaticas"]["latido"]["avisos"].l.map(\.s); latidoCuando = Fechas.lee(j["automaticas"]["latido"]["fecha"].s)
        correo = j["automaticas"]["correo"].l.map { Correo(asunto: $0["asunto"].s, que: $0["que"].s) }.filter { !$0.asunto.isEmpty }
        consumo = j["consumo_claude"]["dias"].l.compactMap { c in Fechas.lee(c["fecha"].s).map { Consumo(fecha: $0, tokens: c["tokens"].n) }
        }
    }

    /// Lo urgente, para la barra de arriba: la hora de un plazo de hoy que aún no ha llegado, o un examen mañana. De noche, también
    /// un plazo de mañana antes de las 12:00. (Decidido el 27 sep.)
    func urgente(_ t: Date) -> String? {
        let ya = String(format: "%02d:%02d", Fechas.cal.component(.hour, from: t), Fechas.cal.component(.minute, from: t)),
            noche = ya >= "21:00"
        let h = { (p: Plazo) in String(p.hora.prefix(5)) }
        if let p = plazos.first(where: { $0.dias(t) == 0 && !h($0).isEmpty && h($0) >= ya }) { return h(p) }
        guard let p = plazos.first(where: { $0.dias(t) == 1 && ($0.tipo == "examen" || (noche && !h($0).isEmpty && h($0) < "12:00")) })
        else { return nil }
        let dia = String(Fechas.diaSemana(p.fecha).prefix(3))
        return noche ? (h(p).isEmpty ? dia : h(p)) : (dia + " " + h(p)).trimmingCharacters(in: .whitespaces)
    }

    /// Los plazos en grupos. Lo de «Más adelante» sale plegado: verlo todo junto le agobia.
    func grupos(_ t: Date) -> [(nombre: String, plazos: [Plazo])] {
        let lunes = Fechas.cal.dateInterval(of: .weekOfYear, for: t)!.start
        func cual(_ p: Plazo) -> Int {
            let d = p.dias(t), s = Fechas.dias(de: lunes, a: p.fecha) / 7
            return d < 0 ? -1 : d == 0 ? 0 : d == 1 ? 1 : s == 0 ? 2 : s == 1 ? 3 : 4
        }
        let por = Dictionary(grouping: plazos, by: cual)
        return ["Today", "Tomorrow", "This week", "Next week", Dia.lejos].enumerated().compactMap { i, n in por[i].map { (n, $0) } }
    }
    static let lejos = "Later on"

    /// El domingo, lo de «mañana» ya es de la semana siguiente.
    func delDia(_ t: Date) -> [Evento] { (eventos + siguientes).filter { $0.esDe(t) } }
    func conHora(_ t: Date) -> [Evento] { delDia(t).filter { !$0.todoElDia } }
    func estudio(_ t: Date) -> [Evento] { conHora(t).filter { $0.tipo == "estudio" } }
    func proximoEstudio(_ t: Date) -> Evento? { (eventos + siguientes).first { $0.tipo == "estudio" && !$0.todoElDia && $0.fin > t } }

    /// La semana de estudio, de lunes a domingo. Lo previsto, solo de hoy en adelante: de lo pasado se enseña lo hecho, no lo que faltó.
    func semanaDeEstudio(_ t: Date, papel: [String: Int], hoy: Int) -> [DiaDeEstudio] {
        let lunes = Fechas.cal.date(
            byAdding: .day, value: -((Fechas.cal.component(.weekday, from: t) + 5) % 7), to: Fechas.cal.startOfDay(for: t))!
        return (0..<7).map { i in
            let d = Fechas.cal.date(byAdding: .day, value: i, to: lunes)!, k = Fechas.iso(d), n = Fechas.dias(de: t, a: d)
            let puesto = estudio(d), previsto = puesto.reduce(0) { $0 + $1.minutos },
                hecho = n == 0 ? hoy : n > 0 ? 0 : (estudioDias[k] ?? 0) + (papel[k] ?? 0)
            return DiaDeEstudio(
                fecha: d, hecho: hecho, previsto: n < 0 ? 0 : previsto, cumplido: previsto > 0 && hecho >= previsto, esHoy: n == 0,
                que: puesto.map(\.titulo))
        }
    }

    /// La Osa Mayor tiene siete estrellas, como la semana. Se enciende la de cada día en que ha estudiado un rato, ha terminado algo o ha
    /// guardado cambios. La que no, no dice nada: ni en rojo ni con una cruz.
    static let paraUnaEstrella = 25  // minutos
    func estrellas(_ t: Date, papel: [String: Int], hoy: Int) -> [Bool] {
        semanaDeEstudio(t, papel: papel, hoy: hoy).map { $0.hecho >= Dia.paraUnaEstrella || conAlgo.contains(Fechas.iso($0.fecha)) }
    }

    /// La frase grande: qué hay ahora o qué viene.
    /// «papel»: los minutos de hoy que Claude no ve (los del reloj de la app).
    func titular(_ t: Date, papel: Int = 0) -> (String, String) {
        let hoy = conHora(t), manana = Fechas.cal.date(byAdding: .day, value: 1, to: t)!
        // Un examen puesto sin hora manda sobre «nada con hora»
        let examen = { (d: Date) in delDia(d).first { $0.todoElDia && !$0.deVariosDias && $0.tipo == "examen" } }
        if let e = hoy.first(where: { $0.inicio <= t && t < $0.fin }) {
            return ("Now: \(e.titulo)", "Until \(Fechas.hora(e.fin))\(e.lugar.isEmpty ? "" : " · \(e.lugar)")")
        }
        if let e = hoy.first(where: { $0.inicio > t }) {
            let m = Int((e.inicio.timeIntervalSince(t) / 60).rounded(.up))
            return (
                "\(e.titulo), at \(Fechas.hora(e.inicio))",
                m <= 180 ? "In \(Fechas.duracion(m))" : e.detalle.isEmpty ? "It’s the next thing you have" : Texto.mayuscula(e.detalle)
            )
        }
        if hoy.isEmpty, let e = examen(t) { return ("Today: \(e.titulo)", "You’ve got this!") }
        // Que haya pasado la hora no quiere decir que esté hecho
        if let p = pendiente(t, papel: papel) {
            let cuanto = Fechas.duracion(p.minutos), otro = Huecos.para(p.evento, self, t).first
            if let e = examen(manana) { return ("Still to do: \(p.evento.titulo)", "\(cuanto). Tomorrow: \(e.titulo)") }
            if Huecos.primero(max(15, p.minutos), t, self, t) != nil {
                return ("Still to do: \(p.evento.titulo)", "\(cuanto), and it still fits today")
            }
            return (
                "Still to do: \(p.evento.titulo)", otro.map { "\(cuanto). If not today, there’s room \(Huecos.como($0, t))" } ?? cuanto
            )
        }
        if let e = examen(manana) { return (hoy.isEmpty ? "Nothing with a time today" : "That’s it for today", "Tomorrow: \(e.titulo)") }
        if let e = conHora(manana).first {
            return (
                hoy.isEmpty ? "Nothing with a time today" : "That’s it for today",
                "Tomorrow starts with \(e.titulo), at \(Fechas.hora(e.inicio))"
            )
        }
        if sinCalendario { return ("I can’t see your calendar", "") }
        return (hoy.isEmpty ? "Nothing with a time today" : "That’s it for today", "")
    }
}

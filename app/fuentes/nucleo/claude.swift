// claude.swift — lo que la app puede hacer: abrir Claude donde toca, preguntarle, apuntar algo, marcarlo como hecho y guardar
// archivos en la entrada. Todo lo hace el panel (servidor.py), que ya sabe hacerlo bien; la app solo se lo pide.
import SwiftUI

/// Un botón del panel: su nombre en ACCIONES (servidor.py), que es quien sabe la carpeta y el mensaje.
struct Accion: Identifiable, Equatable {
    let icono: String, texto: String, nombre: String
    var p: [String: String] = [:]
    var id: String { nombre + texto + p.sorted { $0.key < $1.key }.map { $0.key + $0.value }.joined() }

    var enCarpeta = ""  // la suya, si no es de las de siempre
    /// «Abrir Claude en…»: los que diga ursaos.json.
    static var claude: [Accion] { Persona.yo.accesos }
    static let organizador = Accion(icono: "🧭", texto: "Organizador", nombre: "organizador")
    static let queHago = Accion(icono: "🧭", texto: "¿Qué hago ahora?", nombre: "que-hago")
    static let cierre = Accion(icono: "🌙", texto: "Cierre del día", nombre: "cierre")
    static let cerrado = Accion(icono: "🌙", texto: "Mañana está listo", nombre: "cierre")
    /// Sin los que no le dicen nada (los de estudiar, si no estudia…): lo sabe el panel, por ursaos.json.
    private static func suyas(_ l: [Accion]) -> [Accion] { l.filter { !Persona.yo.sin.contains($0.nombre) && !$0.texto.isEmpty } }
    static var atajos: [Accion] {
        suyas([
            .init(icono: "🗂️", texto: "Organizar", nombre: "organizar"), .init(icono: "📝", texto: "Apuntes", nombre: "apuntes"),
            .init(icono: "📖", texto: "Estudiar", nombre: "estudiar"), cierre,
        ])
    }
    static var masAtajos: [Accion] {
        suyas([
            .init(icono: "🎓", texto: Persona.yo.campus, nombre: "inventario"),
            .init(icono: "🎙️", texto: "Notas de voz", nombre: "notas-de-voz"),
            .init(icono: "🏫", texto: "Estoy en clase", nombre: "en-clase"), .init(icono: "📔", texto: "Diario", nombre: "diario"),
        ])
    }
    static var todas: [Accion] { [organizador, queHago] + claude + atajos + masAtajos }

    /// Si el panel está parado, al menos se abre la carpeta que toca.
    var carpeta: String {
        let yo = Persona.yo
        if !enCarpeta.isEmpty { return enCarpeta }
        return switch nombre {
        case "personal", "diario": yo.personal
        case "mente", "promesa": yo.promesas
        case "duda": yo.dudas
        case "nuevo-proyecto", "proyecto": yo.proyectos
        case "universidad", "apuntes", "estudiar", "inventario", "notas-de-voz", "en-clase", "examen-repasar", "examen-simulacro",
            "repasar-tipo", "plazo":
            yo.estudios
        default: yo.organizador
        }
    }
}

#if os(macOS)
    enum Claude {
        static var dev: String { Persona.yo.raiz.isEmpty ? NSHomeDirectory() + "/dev" : Persona.yo.raiz }

        static func enlace(_ carpeta: String, _ mensaje: String?) -> URL? {
            var c = URLComponents(string: "claude://code/new")!
            c.queryItems =
                [URLQueryItem(name: "folder", value: carpeta.isEmpty ? dev : dev + "/" + carpeta)]
                + (mensaje.map { [URLQueryItem(name: "q", value: $0)] } ?? [])
            return c.url
        }
        static func abrir(_ carpeta: String, _ mensaje: String? = nil) {
            if Demo.si { Demo.enVezDeClaude?(carpeta); return }
            if let u = enlace(carpeta, mensaje) { NSWorkspace.shared.open(u) }
        }
        static func estudiar(_ e: Evento?) {
            abrir(Persona.yo.estudios, e.map { "Vamos a estudiar: \($0.titulo)." } ?? "Vamos a estudiar.")
        }
        /// La sesión de siempre del organizador (su id lo apunta Claude); si no está, una nueva.
        static func organizador() {
            let id =
                (try? String(contentsOfFile: Rutas.organizador, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if id.range(of: #"^local_[0-9a-f-]{36}$"#, options: .regularExpression) != nil, !Demo.si,
                let u = URL(string: "claude://claude.ai/epitaxy/" + id)
            {
                NSWorkspace.shared.open(u)
            } else {
                abrir(Persona.yo.organizador)
            }
        }
    }

#endif

struct Hallazgo: Identifiable, Equatable {
    let tipo: String, texto: String, ruta: String, linea: Int
    var id: String { "\(ruta):\(linea)" }
}

struct Panel {
    static let base =
        ProcessInfo.processInfo.environment["URSA_APP_PANEL"] ?? Bundle.main.object(forInfoDictionaryKey: "UrsaPanel") as? String
        ?? "http://127.0.0.1:8765"
    struct Fallo: LocalizedError { let errorDescription: String?; var parado = false }
    @MainActor private static var guardada: String?

    /// El panel solo acepta órdenes con su clave, que da a los programas de esta persona y a nadie más. Cambia cada vez que arranca.
    @MainActor private static func clave() async throws -> String {
        if let g = guardada { return g }
        let (d, _) = try await URLSession.shared.data(from: URL(string: base + "/clave")!)
        let c = J(v: try? JSONSerialization.jsonObject(with: d))["clave"].s
        guard c.count == 32 else { throw Fallo(errorDescription: "El panel no ha contestado bien.") }
        guardada = c
        return c
    }
    /// En las fotos no hay panel: lo que contestaría, de una carpeta («/api/parte?de=hoy» → parte.json).
    @MainActor static var enFotos: String?
    /// En el iPhone ya enlazado, todo va por carta (movil.swift) en vez de por la red.
    @MainActor static var porCarta: ((_ ruta: String, _ cuerpo: [String: Any]?, _ fichero: URL?, _ tope: TimeInterval) async throws -> J)?
    /// Lo que diga el panel, tal cual: para el cartero del Mac, que solo hace de mensajero.
    @MainActor static func crudo(_ ruta: String, _ cuerpo: [String: Any]?, fichero: URL? = nil) async -> (Int, Data) {
        for intento in 0..<2 {
            guard let u = URL(string: base + ruta), let c = try? await clave() else { break }
            var r = URLRequest(url: u, timeoutInterval: fichero == nil ? 150 : 600)
            r.setValue(c, forHTTPHeaderField: "X-Ursa-Token"); r.setValue("1", forHTTPHeaderField: "X-Ursa-Cartero")
            let q: (Data, URLResponse)?
            if let fichero {
                r.httpMethod = "POST"; q = try? await URLSession.shared.upload(for: r, fromFile: fichero)
            } else {
                if let c = cuerpo { r.httpMethod = "POST"; r.httpBody = try? JSONSerialization.data(withJSONObject: c) }
                q = try? await URLSession.shared.data(for: r)
            }
            guard let q else { guardada = nil; break }
            let codigo = (q.1 as? HTTPURLResponse)?.statusCode ?? 0
            if codigo == 403 && intento == 0 { guardada = nil; continue }
            return (codigo, q.0)
        }
        return (503, Data(#"{"ok":false,"info":"El panel de tu Mac está parado."}"#.utf8))
    }
    @MainActor private static func pide(_ ruta: String, _ cuerpo: [String: Any]? = nil, fichero: URL? = nil, tope: TimeInterval = 20)
        async throws -> J
    {
        if let porCarta { return try await porCarta(ruta, cuerpo, fichero, tope) }
        if let c = enFotos { return J.fichero(c + "/" + ruta.dropFirst(5).prefix { $0 != "?" } + ".json") }
        do {
            for intento in 0..<2 {
                var r = URLRequest(url: URL(string: base + ruta)!, timeoutInterval: tope)
                r.setValue(try await clave(), forHTTPHeaderField: "X-Ursa-Token")
                let (d, resp): (Data, URLResponse)
                if let fichero {
                    r.httpMethod = "POST"
                    (d, resp) = try await URLSession.shared.upload(for: r, fromFile: fichero)
                } else {
                    if let c = cuerpo { r.httpMethod = "POST"; r.httpBody = try JSONSerialization.data(withJSONObject: c) }
                    (d, resp) = try await URLSession.shared.data(for: r)
                }
                let codigo = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if codigo == 403 && intento == 0 { guardada = nil; continue }  // el panel se ha reiniciado: otra clave
                if codigo == 404 {
                    throw Fallo(errorDescription: "El panel que está en marcha es de antes de esta novedad: hay que reiniciarlo una vez.")
                }
                return J(v: try JSONSerialization.jsonObject(with: d))
            }
            throw Fallo(errorDescription: "El panel no me deja entrar.")
        } catch let e as Fallo { throw e } catch let e as URLError where e.code == .timedOut {
            throw Fallo(errorDescription: "Ha tardado demasiado. Prueba otra vez.")  // está vivo: no hay que abrir nada por su cuenta
        } catch let e as URLError where e.code == .cancelled { throw CancellationError() } catch {
            guardada = nil; throw Fallo(errorDescription: "El panel de UrsaOS está parado, así que no he podido.", parado: true)
        }
    }
    private static func manda(_ ruta: String, _ cuerpo: [String: Any]? = nil, fichero: URL? = nil, tope: TimeInterval = 20) async throws
        -> J
    {
        let j = try await pide(ruta, cuerpo, fichero: fichero, tope: tope)
        guard j["ok"].b else {
            throw Fallo(errorDescription: j["info"].s.isEmpty ? "No se ha podido." : Texto.mayuscula(j["info"].s) + ".")
        }
        return j
    }
    private static func enURL(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "" }

    static func fotoDelCarrete(_ id: String) async -> Data? {
        guard let j = try? await pide("/api/carrete?id=" + enURL(id)), j["ok"].b else { return nil }
        return Data(base64Encoded: j["jpg"].s)
    }
    static func apuntar(_ texto: String) async throws { _ = try await manda("/api/captura", ["texto": texto]) }
    static func buzon(_ tipo: String, _ texto: String) async throws -> String {
        try await manda(
            "/api/buzon",
            [
                "tipo": tipo, "texto": texto,
                "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            ])["enlace"].s
    }
    /// Cómo lo llama el Mac, para poder deshacerlo. Desde el iPhone con el Mac cerrado, vacío: queda dejado. `carta`: con qué nombre se le manda.
    static func hecha(_ fichero: String, _ id: String, carta: String = "") async throws -> String {
        try await manda("/api/hecho", ["fichero": fichero, "id": id].merging(carta.isEmpty ? [:] : ["carta": carta]) { a, _ in a })["id"].s
    }
    static func deshacer(_ fichero: String, _ id: String) async throws {
        _ = try await manda("/api/hecho-deshacer", ["fichero": fichero, "id": id])
    }
    static func semana(_ lunes: Date) async throws -> Semana { Semana(try await pide("/api/semana?lunes=" + Fechas.iso(lunes))) }
    static func mes(_ mes: String) async throws -> Semana {
        let j = try await pide("/api/mes?mes=" + mes)
        guard j["desde"].hay else { throw Fallo(errorDescription: "No puedo ver ese mes.") }
        return Semana(j)
    }
    /// Todas las tarjetas de una baraja (Mazo).
    static func baraja(_ mazo: String) async throws -> [Tarjetita] {
        let j = try await pide("/api/baraja?asig=" + enURL(Mazo.asig(mazo)) + (Mazo.esDeHojas(mazo) ? "&de=hojas" : ""))
        return j["lista"].l.map {
            Tarjetita(
                asig: j["nombre"].s, pregunta: $0["q"].s, respuesta: $0["a"].s, esPregunta: $0["tipo"].s == "pregunta", tema: $0["tema"].s,
                di: $0["di"].s)
        }
    }
    /// Lo que hay que saberse de cada tema, de sus apuntes.
    static func hojas(_ asig: String) async throws -> J { try await pide("/api/hojas?asig=" + enURL(asig)) }
    static func constelacion() async throws -> J { try await pide("/api/constelacion") }  // lo que Claude sabe de él
    /// El cierre del día: lo hecho y el plan de mañana; y su visto bueno.
    static func cierre() async throws -> J { try await pide("/api/cierre") }
    static func cerrar(_ p: [String: Any]) async throws { _ = try await manda("/api/cierre", p) }
    static func actividad() async throws -> J { try await pide("/api/actividad") }
    /// Mover o crear con el ratón: lo comprueba y lo devuelve escrito. No toca nada.
    static func proponer(_ p: [String: Any]) async throws -> J { try await manda("/api/proponer", p)["cambio"] }
    /// Sitio para los bloques que se quedaron sin hacer. Tampoco toca nada: los propone.
    static func recolocar(_ otro: Bool) async throws -> J { try await manda("/api/recolocar", ["otro": otro], tope: 60) }
    /// El orden de hoy, rehecho por Claude con lo de ahora; o, con `quitar`, el que había. Devuelve por qué va así.
    static func reordenar(_ hechas: [String], quitar: Bool) async throws -> String {
        try await manda("/api/reordenar", quitar ? ["quitar": true] : ["hechas": hechas], tope: 120)["info"].s
    }
    /// Todo lo que enseña la app, de una vez: para el iPhone, que no ve los ficheros del Mac.
    static func todo() async throws -> J { try await pide("/api/app") }
    static func parteJ(_ de: String) async throws -> J { try await pide("/api/parte?de=" + de, tope: 60) }  // lo hecho, para mandarlo
    static func revisionJ(_ de: String) async throws -> J { try await pide("/api/revision?de=" + enURL(de)) }
    static func cuatriJ() async throws -> J { try await pide("/api/cuatri", tope: 60) }  // la primera vez lo lee todo
    static func cupo() async throws -> J { try await pide("/api/cupo") }  // cuánto queda de Claude
    static func oficinaJ() async throws -> J { try await pide("/api/oficina") }
    /// El ✓ de un bloque de estudio, en el plan de su examen.
    static func bloque(_ asig: String, _ id: String, _ hecho: Bool) async throws -> String {
        try await manda("/api/bloque", ["asig": asig, "id": id, "hecho": hecho])["info"].s
    }
    static func hacer(_ a: Accion) async throws { _ = try await manda("/api/abrir", a.p.merging(["accion": a.nombre]) { _, b in b }) }
    static func abrirFichero(_ ruta: String) async throws { _ = try await manda("/api/abrir-fichero", ["ruta": ruta]) }
    static func buscar(_ q: String) async throws -> [Hallazgo] {
        try await pide("/api/buscar?q=" + enURL(q))["resultados"].l.map {
            Hallazgo(tipo: $0["tipo"].s, texto: $0["texto"].s, ruta: $0["ruta"].s, linea: $0["linea"].n)
        }
    }
    /// En qué apunte está algo, con sus palabras (panel/duda.py), y ese apartado para leerlo. Lo entiende duda.swift.
    static func duda(_ q: String, mas: [String] = [], asig: String? = nil) async throws -> J {
        try await pide(
            "/api/duda?q=" + enURL(q) + (mas.isEmpty ? "" : "&mas=" + enURL(mas.joined(separator: " ")))
                + (asig.map { "&asig=" + enURL($0) } ?? ""))
    }
    static func apunte(_ ruta: String, _ linea: Int, _ q: String) async throws -> J {
        let j = try await pide("/api/apunte?ruta=" + enURL(ruta) + "&linea=\(linea)&q=" + enURL(q))
        if !j["error"].s.isEmpty { throw Fallo(errorDescription: Texto.mayuscula(j["error"].s)) }
        return j
    }
    /// Copia un archivo a universidad/entrada (nunca pisa nada). Devuelve el nombre con el que se ha quedado.
    static func entrada(_ u: URL, clase: String? = nil) async throws -> String {
        try await manda(
            "/api/entrada?nombre=" + enURL(u.lastPathComponent) + (clase.map { "&clase=" + enURL($0) } ?? ""), fichero: u, tope: 600)[
                "info"
            ].s
    }
    /// Las clases de estos días y qué falta para tener sus apuntes. «preparar» coge su audio y lo pasa a texto; «es-esta», cuando podía ser de otra.
    static func clasesJ() async throws -> J { try await pide("/api/clases", tope: 60) }
    static func grabaciones(_ l: [[String: Any]]) async throws { _ = try await manda("/api/clases", ["que": "grabaciones", "lista": l]) }
    static func clase(_ id: String, _ que: String) async throws -> String {
        try await manda("/api/clases", ["id": id, "que": que], tope: 60)["info"].s
    }
    /// El test de examen, con las preguntas del bot: lista · empezar {asig} · responder {id, n} · seguir {id, n}.
    static func test(_ que: String, _ p: [String: Any] = [:]) async throws -> J {
        try await manda("/api/test", p.merging(["que": que]) { a, _ in a })
    }
    #if os(iOS)
        /// Para hacerlo en el iPhone sin esperar al Mac: qué hay, los que vienen ya escogidos y, al contestar cada una, lo que tiene que apuntar
        /// (o, si no quedan, que saque más).
        static func tests() async throws -> J { try await pide("/api/test?que=lista") }
        static func tandas(_ asig: String) async throws -> J { try await pide("/api/test?que=tandas&asig=" + enURL(asig)) }
        static func contestada(_ p: [String: Any]) async throws { _ = try await manda("/api/test-hecho", p) }
    #endif
    /// Lo mismo que contesta el bot de Telegram, con los datos del día delante.
    static func preguntar(_ texto: String, ingles: Bool = false) async throws -> J {
        try await manda("/api/preguntar", ["texto": texto, "ingles": ingles], tope: 150)
    }
    /// Lo que ha propuesto en la conversación: «si», «no» o «deshacer».
    static func cambio(_ id: String, _ que: String) async throws -> String {
        try await manda("/api/cambio", ["id": id, "que": que], tope: 60)["info"].s
    }
}

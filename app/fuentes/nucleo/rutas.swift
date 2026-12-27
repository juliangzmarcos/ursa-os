// rutas.swift — dónde está cada fichero, quién la usa (ursaos.json) y cómo se lee un JSON sin sobresaltos.
import Foundation

/// La demostración (try-it.command): Ada, sin avisos, sin tocar nada del Mac y sin abrir Claude.
enum Demo {
    static let si = ProcessInfo.processInfo.environment["URSA_APP_DEMO"] != nil
    nonisolated(unsafe) static var enVezDeClaude: ((String) -> Void)?  // la pone la app: este fichero va también en los widgets
}

enum Rutas {
    #if os(iOS)
        static let ursa = URL.cachesDirectory.path + "/ursa"  // la copia de lo último que ha traído del panel (iphone.swift)
        /// Lo que la app les deja a sus widgets, que no pueden abrir sobres. nil en la de construir.sh, que no lleva grupo.
        static let delWidget: URL? = (Bundle.main.object(forInfoDictionaryKey: "UrsaGrupo") as? String).flatMap {
            FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0)
        }?.appendingPathComponent("widget.json")
    #else
        static let ursa =
            ProcessInfo.processInfo.environment["URSA_APP_RAIZ"]
            ?? Bundle.main.object(forInfoDictionaryKey: "UrsaRaiz") as? String ?? NSHomeDirectory() + "/dev/proyectos/ursa-os"
    #endif
    static var estado: String { ursa + "/panel/cache/estado.json" }
    static var avisos: String { ursa + "/estado/avisos.json" }
    static var estudio: String { ursa + "/estado/estudio-app.json" }
    static var hojas: String { ursa + "/estado/hojas.json" }
    static var simulacros: String { ursa + "/estado/simulacros.json" }
    static var charla: String { ursa + "/estado/bot-historial.json" }
    static var cambios: String { ursa + "/estado/cambios.json" }
    static var organizador: String { ursa + "/estado/sesion-organizador.txt" }
    static var estilo: String { ursa + "/estado/estilo.json" }
    static var grupo: String { ursa + "/estado/grupo.json" }  // los recados del WhatsApp de clase, hasta que se apuntan
}

/// Quién la usa y cómo son sus carpetas (ursaos.json, que lee el panel). En la app no hay nada escrito de nadie.
/// Uno de los primeros pasos de quien acaba de instalarlo. Salen de sus perfiles (instalar/perfiles), con lo que hay que decirle a Claude.
struct PrimerPaso: Equatable { var titulo = "", detalle = "", carpeta = "", dile = "" }

struct Persona: Equatable {
    var nombre = "", raiz = "", organizador = "organizador", estudios = "", estudiosNombre = "Uni", personal = "", proyectos = "",
        dudas = "", promesas = "", fuera = "", repositorio = "", campus = "",
        // sin: los botones que no le dicen nada (hasta saber quién es, los de estudiar)
        sin: Set<String> = ["apuntes", "estudiar", "inventario", "notas-de-voz", "en-clase"]
    var claves: [String: [String]] = [:]  // asignatura → las palabras por las que se la reconoce
    var colores: [String] = []  // a qué asignatura le toca cada color del mundo, si se ha elegido
    var calendarios: [String] = []  // en cuáles se puede poner y mover cosas; el primero, el de siempre
    var practicaIngles = false  // si quiere practicarlo en el chat
    var empezar: [PrimerPaso] = [], instalado: Date?
    var ciudad = "", lat = 0.0, lon = 0.0, zona = "auto", accesos: [Accion] = [], hay = false
    init() {}
    init(_ j: J) {
        let num = { (x: J) in (x.v as? NSNumber)?.doubleValue ?? 0 }, t = j["tiempo"]
        nombre = j["nombre"].s; raiz = j["raiz"].s; estudios = j["estudios"].s; personal = j["personal"].s; proyectos = j["proyectos"].s;
        dudas = j["dudas"].s; promesas = j["promesas"].s; fuera = j["fuera"].s
        claves = ((j["claves"].v as? [String: Any]) ?? [:]).mapValues { J(v: $0).l.map { Texto.normal($0.s) } }
        colores = j["colores"].l.map(\.s); calendarios = j["calendarios"].l.map(\.s); repositorio = j["repositorio"].s;
        campus = j["campus"].s; practicaIngles = j["ingles"].b;
        if j["sin"].hay { sin = Set(j["sin"].l.map(\.s)) }; hay = j["hay"].b
        if !j["organizador"].s.isEmpty { organizador = j["organizador"].s }
        if !j["estudios_nombre"].s.isEmpty { estudiosNombre = j["estudios_nombre"].s }
        empezar = j["empezar"].l.map {
            PrimerPaso(titulo: $0["titulo"].s, detalle: $0["detalle"].s, carpeta: $0["carpeta"].s, dile: $0["dile"].s)
        };
        instalado = Fechas.lee(j["instalado"].s)
        ciudad = t["ciudad"].s; lat = num(t["lat"]); lon = num(t["lon"]); if !t["zona"].s.isEmpty { zona = t["zona"].s }
        accesos = j["accesos"].l.map { a in
            Accion(
                icono: a["icono"].s, texto: a["texto"].s, nombre: a["nombre"].s, p: a["area"].s.isEmpty ? [:] : ["area": a["area"].s],
                enCarpeta: a["carpeta"].s)
        }
    }
    /// La de ahora: la pone cada lectura de estado.json (siempre en el hilo principal, o antes de pintar un widget).
    nonisolated(unsafe) static var yo = Persona()
    /// De qué asignatura se habla, o nada. Como el panel (nucleo.asignatura_de): la primera que se nombra. Y como se escribe en un chat: «progra», «compu».
    func asignaturaDe(_ texto: String) -> String {
        let n = Texto.normal(texto),
            palabras: [Substring] = n.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).filter { $0.count > 4 }
        var vistas: [(String.Index, Int, String)] = []
        for (asig, suyas) in claves {
            for k in suyas where !k.isEmpty {
                let r = #"\b"# + NSRegularExpression.escapedPattern(for: k) + (k.count < 5 ? #"s?\b"# : "")
                if let x = n.range(of: r, options: .regularExpression) { vistas.append((x.lowerBound, -k.count, asig)) }
                if let x = palabras.first(where: { $0.count < k.count && k.hasPrefix(String($0)) }) {
                    vistas.append((x.startIndex, 0, asig))
                }
            }
        }
        return vistas.min { ($0.0, $0.1, $0.2) < ($1.0, $1.1, $1.2) }?.2 ?? ""
    }
    /// ¿Está fuera de su ciudad? Lo dice algo de todo el día de su calendario.
    func esFuera(_ titulo: String) -> Bool {
        !fuera.isEmpty && titulo.range(of: fuera, options: [.regularExpression, .caseInsensitive]) != nil
    }
}

/// Un JSON que nunca falla: si algo no está o viene con otra forma, da vacío. (Un bloque del panel puede venir con «error».)
struct J {
    let v: Any?
    subscript(_ k: String) -> J { J(v: (v as? [String: Any])?[k]) }
    var s: String { (v as? String) ?? "" }
    var n: Int { (v as? NSNumber)?.intValue ?? 0 }
    var d: Double? { (v as? NSNumber)?.doubleValue }
    /// Solo los textos: para los parámetros de un botón.
    var textos: [String: String] { ((v as? [String: Any]) ?? [:]).compactMapValues { $0 as? String } }
    var b: Bool { (v as? NSNumber)?.boolValue ?? false }
    var l: [J] { ((v as? [Any]) ?? []).map { J(v: $0) } }
    var hay: Bool { v != nil && !(v is NSNull) }

    static func fichero(_ ruta: String) -> J {
        guard let d = FileManager.default.contents(atPath: ruta) else { return J(v: nil) }
        return J(v: try? JSONSerialization.jsonObject(with: d))
    }
}

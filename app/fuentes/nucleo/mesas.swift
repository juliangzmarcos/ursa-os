// mesas.swift — quién hay en la oficina: cada carpeta es un oso, que es su Claude, y aquí está lo que se sabe de él (trabaja, te espera, está
// libre…). Lo cuenta sesiones.oficina(), en el panel; el edificio donde viven, en edificio/.
import SwiftUI

struct Mesa: Identifiable, Equatable {
    enum Estado: String { case trabaja, espera, libre, vacia, privada }
    let nombre: String, emoji: String, carpeta: String, para: String, estado: Estado, sesion: String, titulo: String, pide: String,
        cuando: Date?, sesiones: Int, trabajan: Int, palabras: String, sala: Sala, letrero: String, ejemplos: [String], disfraz: String
    /// Las conversaciones que esperan algo suyo. Puede haberlas aunque otra de la misma habitación esté trabajando.
    let preguntas: [Pregunta]
    var id: String { nombre }
    struct Pregunta: Identifiable, Equatable {
        let id: String, titulo: String, pide: String, cuando: Date?
    }
    init(_ j: J) {
        nombre = j["nombre"].s; emoji = j["emoji"].s; carpeta = j["carpeta"].s; para = j["para"].s;
        estado = Estado(rawValue: j["estado"].s) ?? .vacia
        sesion = j["id"].s; titulo = j["titulo"].s; pide = j["pide"].s; cuando = Fechas.lee(j["cuando"].s); sesiones = j["sesiones"].n;
        trabajan = j["trabajan"].n; palabras = j["palabras"].s; sala = Sala(rawValue: j["sala"].s) ?? .oficina
        // El letrero y lo que se le puede pedir, con sus palabras, salen de ursaos.json
        letrero = j["letrero"].s.isEmpty ? Texto.mayuscula(nombre) : j["letrero"].s; ejemplos = j["ejemplos"].l.map(\.s);
        disfraz = j["disfraz"].s.isEmpty ? nombre : j["disfraz"].s
        let l = j["preguntas"].l.map { Pregunta(id: $0["id"].s, titulo: $0["titulo"].s, pide: $0["pide"].s, cuando: Fechas.lee($0["cuando"].s)) }
        preguntas = l.isEmpty && estado == .espera ? [Pregunta(id: sesion, titulo: titulo, pide: pide, cuando: cuando)] : l
    }
    /// Cuánto pega lo que ha escrito con esta mesa: cuántas de sus palabras salen.
    func pega(_ texto: String) -> Int {
        guard !palabras.isEmpty, let r = try? NSRegularExpression(pattern: "\\b(?:\(palabras))") else { return 0 }
        let t = Texto.normal(texto)
        return Set(r.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { Range($0.range, in: t).map { String(t[$0]) } })
            .count
    }
    /// La mesa que toca, o ninguna si no está claro (como mesa_de(), en el bot).
    static func para(_ texto: String, _ mesas: [Mesa]) -> Mesa? {
        let p = mesas.map { ($0, $0.pega(texto)) }.sorted { $0.1 > $1.1 }
        guard let a = p.first, a.1 > 0, p.count < 2 || a.1 > p[1].1 else { return nil }
        return a.0
    }
}

extension Mesa {
    func dias(_ ahora: Date) -> Int { cuando.map { max(0, Fechas.dias(de: $0, a: ahora)) } ?? 99 }
    func hace(_ ahora: Date) -> String { Self.hace(dias(ahora)) }
    static func hace(_ d: Int) -> String { d == 0 ? "today" : d == 1 ? "yesterday" : "\(d) days ago" }
    var pregunta: Bool { !preguntas.isEmpty }
    var color: Color { pregunta ? Tono.plazo : estado == .trabaja ? Tono.personal : .primary }
    var faltan: String { preguntas.count == 1 ? "1 question" : "\(preguntas.count) questions" }
    /// Lo que tiene entre manos, sin contar lo que pregunta.
    var trabajo: String { trabajan > 1 ? "On \(trabajan) things" : "Working" }
    /// En su cartel, en una palabra. Si trabaja y además pregunta, las dos cosas.
    func como(_ ahora: Date) -> String {
        switch estado {
        case .trabaja: pregunta ? "Working · \(faltan)" : trabajo
        case .espera: preguntas.count > 1 ? faltan : "Waiting for you"
        case .libre: Texto.mayuscula(hace(ahora))
        case .vacia: "Empty"
        case .privada: "Private"
        }
    }
    func dice(_ ahora: Date) -> String {
        // La pregunta va delante: es lo único que no sigue sin él
        if let p = preguntas.first { return p.pide.isEmpty ? "Waiting for you" : p.pide }
        return switch estado {
        case .trabaja: trabajan > 1 ? "On \(trabajan) things at once" : titulo.isEmpty ? "Working" : titulo
        case .espera: "Waiting for you"
        case .libre: "Free · \(hace(ahora))"
        case .vacia: "Nobody yet"
        case .privada: "Just between you two"
        }
    }
}

/// Lo que hoy se ha acabado, para el tablón.
struct Hecho: Identifiable, Equatable {
    let id: String, sesion: String, emoji: String, area: String, titulo: String, cuando: Date?
    init(_ j: J) {
        sesion = j["id"].s; emoji = j["emoji"].s; area = j["area"].s; titulo = j["titulo"].s; cuando = Fechas.lee(j["cuando"].s);
        id = sesion + area + j["cuando"].s + titulo
    }
}

extension Panel {
    static func oficina() async throws -> [Mesa] { try await laOficina().mesas }
    static func laOficina() async throws -> (mesas: [Mesa], hoy: [Hecho]) {
        let j = try await oficinaJ(), tapa = Discreto.si  // en modo discreto se ve quién trabaja, no en qué
        return (j["mesas"].l.map { Mesa(tapa ? sinDetalle($0) : $0) }, tapa ? [] : j["today"].l.map(Hecho.init))
    }
    /// La mesa, sin de qué va nada: ni lo que hace ni lo que pregunta.
    static func sinDetalle(_ x: J) -> J {
        guard var d = x.v as? [String: Any] else { return x }
        d["titulo"] = ""; d["pide"] = ""
        d["preguntas"] = x["preguntas"].l.map { ["id": $0["id"].s, "cuando": $0["cuando"].s] }
        return J(v: d)
    }
}

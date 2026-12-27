// ratos.swift — los ratos de estudio hasta los finales, tal como los da el panel (camino.py). El dibujo, en camino.swift.
import SwiftUI

struct Rato: Identifiable, Equatable {
    let id: String, asig: String, n: Int, que: String, fecha: Date, hora: String, minutos: Int
    var hecho: Bool
    init?(_ j: J) {
        guard let f = Fechas.lee(j["fecha"].s) else { return nil }
        id = j["id"].s; asig = j["asig"].s; n = j["n"].n; que = Texto.limpio(j["que"].s); fecha = f; hora = j["hora"].s;
        minutos = j["min"].n; hecho = j["hecho"].b
    }
}

/// Un simulacro ya preparado (simulacros.py): se hace en la sala de examen (sala.swift).
struct Simulacro: Identifiable, Equatable {
    struct Parte: Equatable { let nombre: String, minutos: Int }
    let id: String, asig: String, nombre: String, fecha: Date?, hora: String, minutos: Int, enunciado: String, soluciones: String,
        sobre: Int, ritmo: [Parte], conApuntes: Bool, bloque: String
    var hecho: Bool
    init?(_ j: J) {
        guard !j["id"].s.isEmpty, !j["enunciado"].s.isEmpty, j["min"].n > 0 else { return nil }
        id = j["id"].s; asig = j["asig"].s; nombre = j["nombre"].s; fecha = Fechas.lee(j["fecha"].s); hora = j["hora"].s;
        minutos = j["min"].n; enunciado = j["enunciado"].s; soluciones = j["soluciones"].s
        sobre = max(1, j["sobre"].n);
        ritmo = j["ritmo"].l.compactMap { p in p.l.count == 2 ? Parte(nombre: p.l[0].s, minutos: p.l[1].n) : nil };
        conApuntes = j["apuntes"].b; bloque = j["bloque"].s; hecho = j["hecho"].b
    }
    /// A este ritmo, por dónde tocaría ir. nil si no lleva reparto.
    func ahora(_ min: Int) -> Int? {
        var van = 0
        for (i, p) in ritmo.enumerated() { van += p.minutos; if min < van { return i } }
        return ritmo.isEmpty ? nil : ritmo.count - 1
    }
}

struct Camino: Equatable {
    struct Asig: Identifiable, Equatable { let id: String, nombre: String, examen: Date }
    var bloques: [Rato] = [], asignaturas: [Asig] = [], libres: Set<String> = [], simulacros: [Simulacro] = [], desde = Date.distantPast,
        hasta = Date.distantPast
    init() {}
    init(_ j: J) {
        bloques = j["bloques"].l.compactMap(Rato.init); libres = Set(j["libres"].l.map(\.s));
        simulacros = j["simulacros"].l.compactMap(Simulacro.init)
        asignaturas = j["asignaturas"].l.compactMap { a in
            Fechas.lee(a["examen"].s).map { Asig(id: a["asig"].s, nombre: a["nombre"].s, examen: $0) }
        }
        desde = Fechas.lee(j["desde"].s) ?? .distantPast; hasta = Fechas.lee(j["hasta"].s) ?? desde
    }
    /// El ✓ de un bloque, y el de su simulacro si lo tiene.
    mutating func pon(_ id: String, _ si: Bool) {
        if let i = bloques.firstIndex(where: { $0.id == id }) { bloques[i].hecho = si }
        if let i = simulacros.firstIndex(where: { $0.bloque == id }) { simulacros[i].hecho = si }
    }
    /// El que toca ese día y aún no está hecho.
    func simulacro(_ t: Date) -> Simulacro? {
        simulacros.first { s in !s.hecho && s.fecha.map { Fechas.cal.isDate($0, inSameDayAs: t) } == true }
    }
    var hechos: [Rato] { bloques.filter(\.hecho) }
    func siguiente(_ t: Date) -> Rato? { bloques.first { !$0.hecho && Fechas.dias(de: t, a: $0.fecha) >= 0 } }
    /// Los días que se pintan: esta semana y la que viene, o desde lo primero que hizo hasta el último examen.
    func dias(_ t: Date, entero: Bool) -> [Date] {
        let lunes = Fechas.cal.date(byAdding: .day, value: -((Fechas.cal.component(.weekday, from: t) + 5) % 7), to: t)!
        let ini = entero ? min(desde, t) : lunes, n = min(Fechas.dias(de: ini, a: hasta), entero ? 60 : 13)
        return (0...max(0, min(n, 60))).compactMap { Fechas.cal.date(byAdding: .day, value: $0, to: Fechas.cal.startOfDay(for: ini)) }
    }
    /// Cada asignatura lleva siempre el mismo. Los cinco los pone el mundo; el reparto, «colores» en ursaos.json o, si no, el orden en que van.
    static func color(_ asig: String, _ todas: [Asignatura]) -> Color {
        Estilo.ficha.series[(Persona.yo.colores.firstIndex(of: asig) ?? todas.firstIndex { $0.id == asig } ?? 4) % 5]
    }
}

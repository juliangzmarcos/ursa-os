// discreto.swift — el modo discreto (25 dic 2026): para enseñar la pantalla en clase, en una llamada o en una captura. Deja a la vista lo de
// estudiar y los proyectos, y tapa lo demás: lo personal del calendario y de las listas, las notas y de qué se habla con Claude.
import Foundation

enum Discreto {
    /// Es un fichero, y no un ajuste, para que los widgets del escritorio también lo vean.
    static var ruta: String { Rutas.ursa + "/estado/discreto" }
    static var si: Bool { FileManager.default.fileExists(atPath: ruta) }
    static func poner(_ si: Bool) {
        if si { FileManager.default.createFile(atPath: ruta, contents: nil) } else { try? FileManager.default.removeItem(atPath: ruta) }
    }
    static var desde: Date {
        (try? FileManager.default.attributesOfItem(atPath: ruta))?[.modificationDate] as? Date ?? .distantPast
    }
    /// En qué carpetas se busca con el modo puesto.
    static func seVe(_ ruta: String) -> Bool {
        [Persona.yo.estudios, Persona.yo.proyectos].contains { !$0.isEmpty && (ruta == $0 || ruta.hasPrefix($0 + "/")) }
    }
}

extension Evento {
    /// Lo de clase se ve; de lo demás, solo que está ocupado. Lo de todo el día (un viaje, un cumpleaños), ni eso.
    var tapado: Evento? {
        if ["clase", "uni", "estudio", "festivo"].contains(deSerie) { return self }
        guard !todoElDia else { return nil }
        let d = { (x: Date) in Fechas.iso(x) + " " + Fechas.hora2(x) }
        return Evento(J(v: ["inicio": d(inicio), "fin": d(fin), "titulo": "Ocupado", "tipo": "personal", "repite": true]))
    }
}

extension Semana {
    var paraEnsenar: Semana {
        var s = self
        s.eventos = eventos.compactMap(\.tapado); s.plazos = plazos.filter { $0.fichero == "recordatorios" }; return s
    }
}

extension Dia {
    /// El mismo día, para enseñarlo a otros.
    var paraEnsenar: Dia {
        var d = self
        d.eventos = eventos.compactMap(\.tapado); d.siguientes = siguientes.compactMap(\.tapado)
        d.cosas = cosas.filter { !$0.privada && ["estudio", "examen", "apuntes", "audios"].contains($0.tipo) }
        d.orden = Orden()
        d.promesa = ""; d.promesaHora = ""; d.promesaEstado = ""; d.cumplidas = 0; d.racha = []; d.promesas = 0; d.diasSin = 0
        d.plazos = plazos.filter { $0.fichero == "recordatorios" }; d.plazosSemana = plazosSemana.filter { $0.fichero == "recordatorios" }
        d.sesiones = sesiones.map {
            Sesion(id: $0.id, emoji: $0.emoji, titulo: Texto.mayuscula($0.area), pide: "", area: $0.area, dias: $0.dias)
        }
        d.cerrables = []; d.sueltas = []; d.logros = []; d.sinColocar = []; d.correo = []
        d.asignaturas = asignaturas.map(\.sinNotas)
        d.repos = repos.filter { Discreto.seVe($0.id) }
        return d
    }
}

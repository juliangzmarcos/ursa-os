// fichas.swift — lo que enseña cada cosa al pulsarla.
import SwiftUI

extension Evento {
    var ficha: Ficha {
        let mismo = Fechas.cal.isDate(inicio, inSameDayAs: fin)
        let cuando =
            Texto.mayuscula(Fechas.larga(inicio))
            + (todoElDia
                ? (mismo ? " · all day" : " – \(Fechas.larga(fin))")
                : " · \(Fechas.hora(inicio))–\(Fechas.hora(fin)) (\(Fechas.duracion(minutos)))")
        let conAsignatura = !asignatura.isEmpty && ["clase", "estudio", "uni"].contains(tipo)
        return Ficha(
            etiqueta: Tono.nombre(tipo), color: Tono.de(tipo), titulo: crudo, cuando: cuando,
            filas: [("Where", lugar), ("Calendar", calendario)], texto: notas,
            acciones: conAsignatura
                ? [
                    Accion(icono: "📖", texto: "Study this subject", nombre: "estudiar", p: ["asig": asignatura]),
                    Accion(icono: "📝", texto: "Make its notes", nombre: "apuntes", p: ["asig": asignatura]),
                ] : [], evento: self)
    }
}

extension Plazo {
    func ficha(_ t: Date) -> Ficha {
        var a: [Accion] = []
        if tipo == "examen" && !asignatura.isEmpty {
            let p = ["asig": asignatura, "examen": titulo, "cuando": Fechas.corta(fecha)]
            a = [
                Accion(icono: "📖", texto: "Review for the exam", nombre: "examen-repasar", p: p),
                Accion(icono: "📝", texto: "Do a mock exam", nombre: "examen-simulacro", p: p),
            ]
        }
        if fichero == "recordatorios" { a.append(Accion(icono: "🗂️", texto: "Look at it with Claude", nombre: "plazo", p: ["texto": crudo])) }
        return Ficha(
            etiqueta: tipo == "examen" ? "Exam" : entrega ? "Assignment" : tipo == "uni" ? "Deadline" : "Personal",
            color: tipo == "uni" ? Tono.plazo : Tono.de(tipo),
            titulo: (emoji.isEmpty ? "" : emoji + " ") + Texto.sinGritar(crudo),
            cuando: Texto.mayuscula(Fechas.larga(fecha)) + (hora.isEmpty ? "" : " · \(hora)") + " · " + falta(t),
            filas: [("OK", peso), ("Where", donde)], texto: nota, acciones: a)
    }
}

extension Asignatura {
    var ficha: Ficha {
        let p = ["asig": id]
        return Ficha(
            etiqueta: "Subject", color: Tono.uni, titulo: nombre,
            cuando: media.map { "Average \(Texto.coma($0)) with \(Int(evaluado)) % assessed" } ?? "No marks yet",
            filas: partes.map {
                (
                    "\($0.nombre) · \(Int($0.peso)) %",
                    $0.nota.map(Texto.coma) ?? "pending" + ($0.minimo.map { " · minimum \(Texto.coma($0))" } ?? "")
                )
            }
                + [
                    ("Classes", "\(clases), \(conApuntes) with notes"),
                    ("Material", "\(material) files · \(ejercicios) of exercises · \(practica) past exams"),
                    ("Vocabulary", vocabulario > 0 ? "\(vocabulario) words" : ""),
                ],
            texto: temas.map { $0.nombre + ($0.estado == "cerrado" ? " · seen" : $0.estado == "abierto" ? " · under way" : "") }.joined(
                separator: "\n"),
            acciones: [
                Accion(icono: "📖", texto: "Study", nombre: "estudiar", p: p),
                Accion(icono: "📝", texto: "Make its notes", nombre: "apuntes", p: p),
                Accion(icono: "✏️", texto: "Note down a mark", nombre: "nota-nueva", p: p),
            ])
    }
}

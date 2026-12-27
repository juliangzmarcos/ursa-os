// fichas.swift — lo que enseña cada cosa al pulsarla.
import SwiftUI

extension Evento {
    var ficha: Ficha {
        let mismo = Fechas.cal.isDate(inicio, inSameDayAs: fin)
        let cuando =
            Texto.mayuscula(Fechas.larga(inicio))
            + (todoElDia
                ? (mismo ? " · todo el día" : " – \(Fechas.larga(fin))")
                : " · \(Fechas.hora(inicio))–\(Fechas.hora(fin)) (\(Fechas.duracion(minutos)))")
        let conAsignatura = !asignatura.isEmpty && ["clase", "estudio", "uni"].contains(tipo)
        return Ficha(
            etiqueta: Tono.nombre(tipo), color: Tono.de(tipo), titulo: crudo, cuando: cuando,
            filas: [("Dónde", lugar), ("Calendario", calendario)], texto: notas,
            acciones: conAsignatura
                ? [
                    Accion(icono: "📖", texto: "Estudiar esta asignatura", nombre: "estudiar", p: ["asig": asignatura]),
                    Accion(icono: "📝", texto: "Hacer sus apuntes", nombre: "apuntes", p: ["asig": asignatura]),
                ] : [], evento: self)
    }
}

extension Plazo {
    func ficha(_ t: Date) -> Ficha {
        var a: [Accion] = []
        if tipo == "examen" && !asignatura.isEmpty {
            let p = ["asig": asignatura, "examen": titulo, "cuando": Fechas.corta(fecha)]
            a = [
                Accion(icono: "📖", texto: "Repasar para el examen", nombre: "examen-repasar", p: p),
                Accion(icono: "📝", texto: "Hacer un simulacro", nombre: "examen-simulacro", p: p),
            ]
        }
        if fichero == "recordatorios" { a.append(Accion(icono: "🗂️", texto: "Verlo con Claude", nombre: "plazo", p: ["texto": crudo])) }
        return Ficha(
            etiqueta: tipo == "examen" ? "Examen" : entrega ? "Entrega" : tipo == "uni" ? "Plazo" : "Personal",
            color: tipo == "uni" ? Tono.plazo : Tono.de(tipo),
            titulo: (emoji.isEmpty ? "" : emoji + " ") + Texto.sinGritar(crudo),
            cuando: Texto.mayuscula(Fechas.larga(fecha)) + (hora.isEmpty ? "" : " · \(hora)") + " · " + falta(t),
            filas: [("Vale", peso), ("Dónde", donde)], texto: nota, acciones: a)
    }
}

extension Asignatura {
    var ficha: Ficha {
        let p = ["asig": id]
        return Ficha(
            etiqueta: "Asignatura", color: Tono.uni, titulo: nombre,
            cuando: media.map { "Media de \(Texto.coma($0)) con el \(Int(evaluado)) % evaluado" } ?? "Sin notas todavía",
            filas: partes.map {
                (
                    "\($0.nombre) · \(Int($0.peso)) %",
                    $0.nota.map(Texto.coma) ?? "pendiente" + ($0.minimo.map { " · mínimo \(Texto.coma($0))" } ?? "")
                )
            }
                + [
                    ("Clases", "\(clases), \(conApuntes) con apuntes"),
                    ("Material", "\(material) ficheros · \(ejercicios) de ejercicios · \(practica) exámenes de otros años"),
                    ("Vocabulario", vocabulario > 0 ? "\(vocabulario) palabras" : ""),
                ],
            texto: temas.map { $0.nombre + ($0.estado == "cerrado" ? " · visto" : $0.estado == "abierto" ? " · en marcha" : "") }.joined(
                separator: "\n"),
            acciones: [
                Accion(icono: "📖", texto: "Estudiar", nombre: "estudiar", p: p),
                Accion(icono: "📝", texto: "Hacer sus apuntes", nombre: "apuntes", p: p),
                Accion(icono: "✏️", texto: "Apuntar una nota", nombre: "nota-nueva", p: p),
            ])
    }
}

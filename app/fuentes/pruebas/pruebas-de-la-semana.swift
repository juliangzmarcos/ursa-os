// pruebas-de-la-semana.swift — el modo discreto, la Osa que se enciende, pedir un hueco escribiendo y el parte (25 dic 2026).
import Foundation

extension Pruebas {
    private static func delDia(_ mas: [String: Any]) -> Dia { Dia.de(J(v: ["generado": "2026-12-24 12:00:00"].merging(mas) { _, b in b })) }

    static func paraEnsenar() {
        Persona.yo = ada
        let d = delDia([
            "semana": [
                "eventos": [
                    ev("2026-12-24 10:00", "2026-12-24 11:00", "📚 Álgebra, bloque 1", "estudio"),
                    ev("2026-12-24 17:00", "2026-12-24 18:00", "Dentista", "personal"),
                    ev("2026-12-25 00:00", "2026-12-25 23:59", "Cumple de Noa", "familia", todo: true),
                    ev("2026-12-28 09:00", "2026-12-28 10:00", "Examen práctico de guitarra", "personal"),
                ]
            ],
            "hoy_por_orden": [
                "nota": "algo íntimo",
                "lista": [["titulo": "Estudiar Álgebra", "tipo": "estudio"], ["titulo": "Llamar al banco", "tipo": "plazo"]],
            ],
            "plazos": ["lista": [["titulo": "Práctica 3", "fecha": "2026-12-28", "id": "a"]]],
            "tareas": [
                "lista": [["titulo": "Pagar la multa", "fecha": "2026-12-28", "id": "b"], ["titulo": "Regalo de Noa", "id": "c"]]
            ],
            "promesas": ["hoy": ["texto": "PROMESA", "hora": "10:00"], "total": 4],
            "bandeja": ["esperan": [["id": "x", "area": "universidad", "titulo": "Lo de Noa", "pide": "¿Le digo que sí?"]]],
            "asignaturas": [["carpeta": "algebra", "nombre": "Álgebra", "temas": [["tema": "Matrices", "estado": "verde"]]]],
            "notas": [["carpeta": "algebra", "partes": [["n": "Parcial", "peso": 40, "nota": 3.2]]]],
            "estudio": ["por_asignatura": ["algebra": ["verde": 1, "gris": 2]]],
            "proyectos": [
                "lista": [["ruta": "proyectos/telescopio", "nombre": "telescopio"], ["ruta": "personal/dinero", "nombre": "dinero"]]
            ],
            "hecho_semana": ["lista": [["titulo": "Ir al médico"]], "total": 1],
            "automaticas": ["correo": [["asunto": "Cita del médico", "que": "el martes a las 9"], ["que": "sin asunto, nada"]]],
        ])
        igual(d.correo, [Correo(asunto: "Cita del médico", que: "el martes a las 9")], "el correo de hoy")
        let e = d.paraEnsenar
        igual(e.eventos.map(\.titulo), ["Álgebra, bloque 1", "Ocupado", "Ocupado"], "discreto: lo de estudiar se ve; lo demás, ocupado")
        igual(e.eventos.map { Fechas.hora2($0.inicio) }, ["10:00", "17:00", "09:00"], "discreto: a la misma hora")
        igual(e.cosas.map(\.titulo), ["Estudiar Álgebra"], "discreto: de la lista de hoy, lo de estudiar")
        igual(e.plazos.map(\.titulo), ["Práctica 3"], "discreto: los plazos, los de la uni")
        igual(e.repos.map(\.id), ["proyectos/telescopio"], "discreto: los proyectos de la carpeta de proyectos")
        igual(e.asignaturas.first?.frase(sinExamen: false), "1 de 3 temas bien", "discreto: las notas, no")
        // Nada de lo suyo se queda en ningún otro sitio del día, venga de donde venga
        let todo = "\(e)"
        for x in ["Dentista", "Noa", "guitarra", "banco", "multa", "PROMESA", "íntimo", "médico", "3.2", "dinero"] {
            igual(todo.contains(x), false, "discreto: no sale «\(x)»")
        }
        igual("\(d)".contains("PROMESA"), true, "discreto: y sin él, sí (la prueba mira donde toca)")
        let otra = Semana(
            J(
                v: [
                    "eventos": [
                        ev("2027-01-05 17:00", "2027-01-05 18:00", "Dentista", "personal"),
                        ev("2027-01-12 09:00", "2027-01-12 11:00", "Examen de Óptica", "uni"),
                    ],
                    "plazos": [["titulo": "Pagar la multa", "fecha": "2027-01-05", "fichero": "tareas"]],
                ] as [String: Any]))
        igual(
            [otra.paraEnsenar.eventos.map(\.titulo).joined(separator: ","), "\(otra.paraEnsenar.plazos.count)", "\(otra.plazos.count)"],
            ["Ocupado,Examen de Óptica", "0", "1"], "discreto: las otras semanas, también")
        igual(
            ["universidad/algebra/apuntes/t1.md", "proyectos/telescopio/README.md", "personal/coche/notas.md", "universidad-vieja/x.md"]
                .map(
                    Discreto.seVe), [true, true, false, false], "discreto: dónde se busca")
    }

    static func laOsa() {
        let d = delDia(["estudio_semana": ["2026-12-21": 88, "2026-12-22": 10, "2026-12-24": 5], "hecho_semana": ["dias": ["2026-12-23"]]])
        igual(
            d.estrellas(t("12:00"), papel: ["2026-12-22": 20], hoy: 5), [true, true, true, false, false, false, false],
            "la Osa: 25 minutos (con lo de papel) o algo terminado")
        igual(d.estrellas(t("20:00"), papel: [:], hoy: 25)[3], true, "la Osa: la de hoy se enciende al llegar")
        igual(
            [OsaDeLaSemana.dice([false]), OsaDeLaSemana.dice([true]), OsaDeLaSemana.dice(.init(repeating: true, count: 7))].map {
                $0.prefix(9)
            },
            ["Tu semana", "Tu semana", "¡La Osa e"], "la Osa: lo que dice")
    }

    static func pedirUnHueco() {
        let p = { (s: String) in Huecos.pide(s).map { "\($0.minutos) \($0.que)" } }
        igual(
            [
                "hueco", "hueco 90", "hueco de 2 h", "un hueco de hora y media para el dentista", "hueco 1h30 para Llamar a Leo",
                "rato libre de media hora",
                "¿cuándo tengo dos horas?", "hueco de 2 horas y media", "hueco 1 h 15",
            ].map(p), ["60 ", "90 ", "120 ", "90 El dentista", "90 Llamar a Leo", "30 ", "120 ", "150 ", "75 "],
            "pedir un hueco: cuánto y para qué")
        igual(
            ["¿cuándo tengo examen?", "comprar huevos", "¿qué tengo mañana?", "hueso"].map { p($0) == nil }, [true, true, true, true],
            "pedir un hueco: lo que no lo es")
        let d = delDia([
            "semana": [
                "eventos": [
                    ev("2026-12-24 09:30", "2026-12-24 21:30", "Todo el día fuera", "personal"),
                    ev("2026-12-25 09:30", "2026-12-25 13:00", "Comida", "personal"),
                    ev("2026-12-26 18:00", "2026-12-26 19:00", "Cine", "personal"),
                ]
            ]
        ])
        igual(
            Huecos.libres(90, d, t("12:00")).map { Fechas.iso($0) + " " + Fechas.hora2($0) }, ["2026-12-25 15:30", "2026-12-26 09:30"],
            "pedir un hueco: uno por día, hasta donde se ve")
        let filas = Buscador.deHuecos("hueco de 90 para el dentista", d, t("12:00"))
        igual(filas.first.map { [$0.texto, $0.nota] }, ["Mañana a las 15:30, hasta las 17:00", "El dentista"], "⌘K: el hueco, dicho")
        igual(filas.first?.que, .reservar(Fechas.lee("2026-12-25 15:30")!, 90, "El dentista"), "⌘K: y elegirlo es reservarlo")
        igual(
            [
                Buscador.propias("parte").filter { if case .parte = $0.que { true } else { false } }.count,
                Buscador.propias("").filter { $0.que == .revision }.count,
            ],
            [3, 0], "⌘K: el parte y la revisión, si se escriben")
        igual(Buscador.propias("pantalla").first?.que, .discreto(true), "⌘K: el modo discreto, por lo que hace")
        igual(
            Buscador.propias("sabe de ti", discreto: true).contains { $0.que == .cielo }, false, "⌘K: en modo discreto, sin la constelación"
        )
    }

    static func elParte() {
        let j: [String: Any] = [
            "titulo": "Jueves 24 de diciembre", "estudio": 80, "hecho": ["Práctica 3"], "texto": "Jueves…",
            "proyectos": [["nombre": "telescopio", "n": 2, "minutos": 30, "que": ["Tubo"]]],
        ]
        let p = ParteDelDia(J(v: j))
        igual([p.proyectos.first?.nombre, p.hecho.first, p.texto], ["telescopio", "Práctica 3", "Jueves…"], "el parte: se lee")
        igual([p.vacio, ParteDelDia(J(v: ["titulo": "Hoy"])).vacio], [false, true], "el parte: sin nada, se dice")
        let r = Revision(
            J(v: ["fecha": "2026-12-20", "bloques": [["t": "titulo", "x": "Hecho"], ["t": "raro"]], "otras": ["2026-12-13"]]))
        igual([r.trozos.count, r.otras.count], [1, 1], "la revisión: se lee, y lo que no se entiende se salta")
        igual(Revision(J(v: ["error": "x"])).fecha, nil, "la revisión: si no hay, no hay")
    }
}

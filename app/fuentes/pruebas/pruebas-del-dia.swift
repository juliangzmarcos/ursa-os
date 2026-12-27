// pruebas-del-dia.swift — qué toca ahora, los plazos, lo que llega del panel, la semana y el cambio de día.
import SwiftUI

extension Pruebas {
    /// Un día con plazos de la uni y de fuera.
    static var conPlazos: Dia {
        Dia.de(
            J(
                v: [
                    "generado": "2026-12-23 18:00:00",
                    "plazos": [
                        "lista": [
                            [
                                "fecha": "2026-12-25", "hora": "11:30", "titulo": "Programación — la práctica 2 en limpio", "donde": "Casa",
                                "asignatura": "programacion", "id": "a",
                            ],
                            [
                                "fecha": "2027-01-12", "hora": "09:00–11:00", "titulo": "EXAMEN FINAL de Química", "donde": "Aula magna",
                                "asignatura": "quimica", "examen": true, "id": "b",
                            ],
                            ["fecha": "2026-12-20", "hora": "", "titulo": "Algo que se quedó", "donde": "con Claude", "id": "c"],
                        ]
                    ],
                    "tareas": [
                        "lista": [
                            [
                                "fecha": "2026-11-30", "hora": "", "titulo": "Casa: regar las plantas, cada día hasta ~2027-01-20",
                                "id": "d",
                            ],
                            ["fecha": "2026-12-28", "hora": "", "titulo": "EXAMEN PRÁCTICO de guitarra en Soria: lun 28 dic", "id": "e"],
                            [
                                "fecha": "2026-12-30", "hora": "12:00", "titulo": "Económico: presupuesto de enero con Claude",
                                "carpeta": "personal/economico", "id": "f",
                            ],
                            ["fecha": "", "hora": "", "titulo": "Sin fecha", "id": "g"],
                        ]
                    ],
                ] as [String: Any]))
    }

    /// Lo de ahora, lo siguiente y cuándo se puede decir «Por hoy ya está».
    static func queToca() {
        let d = dia()
        igual(
            d.eventos.map(\.titulo), ["Pirineos, del 22 al 27", "Clase de guitarra con Leo en Soria", "Química, bloque 1"],
            "títulos cortos y en orden")
        igual(
            ["EXAMEN FINAL de Óptica", "Examen de la orquesta", "Partial 2", "EXAMEN de "].map(Texto.examenDe),
            ["Óptica", "Orquesta", "Partial 2", "Examen de "], "de qué es el examen")
        igual(d.eventos.last?.detalle, "enlaces y geometría, con ejemplos", "el detalle, sin la duración")
        igual(d.titular(t("16:00")).0, "Química, bloque 1, a las 16:30", "lo siguiente")
        igual(d.titular(t("16:00")).1, "Dentro de 30 min", "cuánto falta")
        igual(
            Texto.partir("🗓️ Planificador semanal con Claude — al volver del viaje: la semana").0, "Planificador semanal con Claude",
            "se corta por lo primero")
        igual(d.titular(t("12:00")).0, "Ahora: Clase de guitarra con Leo en Soria", "lo de ahora")
        igual(
            [d.accionDeAhora(t("16:45")).nombre, d.accionDeAhora(t("12:00")).nombre], ["estudiar", "que-hago"],
            "el botón de la cabecera, según el momento")
        // Que pase la hora no es hacerlo: con el estudio del día por hacer, no puede decir «Por hoy ya está»
        igual(d.titular(t("18:27")).0, "Te queda Química, bloque 1", "si no ha estudiado, no está todo")
        igual(d.titular(t("18:27")).1, "1 h 30, y hoy aún te cabe", "y dice cuánto queda")
        igual(d.titular(t("18:27"), papel: 30).1, "1 h, y hoy aún te cabe", "lo que lleve en papel se descuenta")
        igual(d.titular(t("18:27"), papel: 85).0, "Por hoy ya está", "si le faltan cinco minutos, está hecho")
        igual(d.titular(t("21:15")).1.hasPrefix("1 h 30"), true, "sin sitio hoy, también lo dice");
        igual(d.titular(t("21:15")).1.contains("hoy aún"), false, "pero no que cabe")
        igual(dia(uni: "17:55", min: 90).titular(t("19:00")).0, "Por hoy ya está", "el final del día, con lo suyo hecho")
        igual(dia(uni: "12:55", min: 90).titular(t("19:00")).0, "Por hoy ya está", "si lo hizo por la mañana, también vale")
        igual(dia(uni: "17:05", min: 30).pendiente(t("19:00"), papel: 0)?.minutos, 60, "a medias, lo que falta")
        igual(d.pendientes(t("19:00"), papel: 0).map(\.minutos), [90], "lo que queda, para «Tu día»");
        igual(d.pendientes(t("19:00"), papel: 90).count, 0, "y si está hecho, nada")
        igual(d.pendiente(t("17:00"), papel: 0)?.minutos, nil, "mientras es su hora, no es que quede: es lo de ahora")
        igual(
            [d.accionDeAhora(t("19:00")).nombre, d.accionDeAhora(t("19:00"), papel: 90).nombre], ["estudiar", "que-hago"], "el botón, igual"
        )
        var anoche = d; anoche.modo = "noche"
        igual(
            ["22:00", "01:30", "06:30", "12:00"].map { anoche.accionDeAhora(t($0)).nombre }, ["cierre", "cierre", "que-hago", "que-hago"],
            "de madrugada se cierra el día; por la mañana, aunque el panel aún no se haya enterado, no")
        igual(Dicho.ahora(d, t("19:00")).hasPrefix("Te queda Química, bloque 1"), true, "y Siri")
        igual(d.delDia(t("10:00")).count, 3, "lo de todo el día, también a mitad de viaje")
        let avisos = [(3, "Cierre", "Dos minutos"), (2, "Correo", "Uno urgente"), (1, "Cierre", "Dos minutos")].map {
            Aviso(id: $0.0, cuando: t("10:00"), tipo: "", titulo: $0.1, texto: $0.2)
        }
        igual(Aviso.sinRepetir(avisos).map(\.id), [3, 2], "el mismo aviso de dos noches sale una vez, el último")
        igual(
            Dibujo.queNoEstan { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil }, [],
            "todos los símbolos de los emojis existen")
        igual(d.promesa + "\(d.finales.count)", "0", "un bloque con error no rompe nada")
        igual(Dia.de(J(v: nil)), Dia(), "sin datos")
    }

    /// Los plazos: las dos listas juntas.
    static func losPlazos() {
        // Los plazos: las dos listas juntas
        let p = conPlazos
        igual(p.plazos.map(\.id), ["a", "e", "f", "b"], "plazos: juntos, por orden y sin los pasados")
        igual(p.sinHacer, 1, "plazos: lo de cada día no cuenta como sin hacer")
        igual(
            p.plazos.map(\.titulo), ["Programación", "Examen práctico de guitarra en Soria", "Económico", "Examen final de Química"],
            "plazos: títulos sin gritar")
        igual(
            p.plazos.map(\.detalle), ["la práctica 2 en limpio", "", "presupuesto de enero con Claude", ""], "plazos: sin repetir la fecha")
        igual(p.plazos.map(\.tipo), ["uni", "examen", "personal", "examen"], "plazos: el de guitarra también es un examen")
        igual(p.plazos.map { $0.carpeta ?? "-" }, ["universidad", "-", "personal/economico", "-"], "plazos: dónde se hace")
        let el23 = Fechas.lee("2026-12-23 18:00")!, el27 = Fechas.lee("2026-12-27 10:00")!
        igual(
            p.grupos(el23).map { "\($0.nombre) \($0.plazos.count)" }, ["Esta semana 1", "La semana que viene 2", "Más adelante 1"],
            "plazos: grupos del miércoles")
        igual(
            p.grupos(el27).map { "\($0.nombre) \($0.plazos.count)" }, ["Mañana 1", "La semana que viene 1", "Más adelante 1"],
            "plazos: el domingo, el lunes es mañana")
        igual(p.plazos[1].falta(el23) + ", " + p.plazos[1].falta(el27), "en 5 días, mañana", "plazos: cuánto falta")
    }

    static func loDelPanel() {
        // Lo del panel (23 dic)
        let u = Dia.de(
            J(
                v: [
                    "generado": "2026-12-23 18:00:00",
                    "asignaturas": [
                        ["carpeta": "algebra-lineal", "nombre": "Álgebra Lineal", "clases": 20], ["carpeta": "x", "nombre": "X"],
                        ["carpeta": "y", "nombre": "Y"], ["carpeta": "z", "nombre": "Z"],
                    ],
                    "estudio": ["por_asignatura": ["algebra-lineal": ["verde": 3, "amarillo": 8, "rojo": 5, "gris": 4]]],
                    "notas": [
                        [
                            "carpeta": "algebra-lineal",
                            "partes": [
                                ["n": "Parcial", "peso": 50.0, "nota": 4.0],
                                ["n": "Final", "peso": 50.0, "nota": NSNull(), "minimo": NSNull()],
                            ],
                        ],
                        [
                            "carpeta": "x",
                            "partes": [["n": "Tests", "peso": 60.0, "nota": 9.0], ["n": "Examen Final", "peso": 40.0, "minimo": 4.0]],
                        ],
                        ["carpeta": "y", "partes": [["n": "Todo", "peso": 100.0, "nota": 6.0]]],
                    ],
                    "hoy_por_orden": [
                        "lista": [["titulo": "Repasar", "accion": ["accion": "repasar-tipo", "asig": "calculo", "texto": "límites"]]]
                    ],
                    "tareas": [
                        "lista": [
                            ["titulo": "Sin fecha", "id": "g", "fecha": ""], ["titulo": "Con fecha", "id": "h", "fecha": "2026-12-30"],
                        ]
                    ],
                ] as [String: Any]))
        igual(
            u.asignaturas.map(\.frase),
            ["Te basta un 6,0 en lo que queda", "¡El 5 ya está asegurado! · mínimo 4,0 en examen final", "Aprobada", "Sin notas todavía"],
            "notas: qué hace falta para el 5")
        igual(u.asignaturas[0].total, 20, "el mapa de estudio")
        igual(
            u.cosas[0].accion, Accion(icono: "", texto: "Empezar ›", nombre: "repasar-tipo", p: ["asig": "calculo", "texto": "límites"]),
            "el botón de Empezar")
        igual(u.sueltas.map(\.id), ["g"], "lo de fuera sin fecha")
        func orden(_ d: [String: Any]) -> Orden {
            Dia.de(J(v: ["generado": "2026-12-25 14:00:00", "hoy_por_orden": d] as [String: Any])).orden
        }
        igual(
            ["claude", "borrador", "automatico", "", "raro"].map { orden(["origen": $0]).quien },
            ["como lo dejaste en tu cierre", "lo ordenó Claude anoche", "ordenado por fechas", "", ""], "orden: se dice quién lo ha puesto")
        let rehecho = orden(["origen": "reordenado", "hora": "14:20", "nota": "Primero **lo corto**.", "nuevas": 2])
        igual(
            [rehecho.quien, rehecho.nota], ["lo ha ordenado Claude a las 14:20", "Primero lo corto."],
            "orden: rehecho, con su hora y su porqué")
        igual([rehecho.nuevas, rehecho.rehecho ? 1 : 0, orden([:]).nuevas], [2, 1, 0], "orden: cuántas cosas nuevas")
        let el24 = { (h: String) in Fechas.lee("2026-12-24 " + h)! }
        func urg(_ f: String, _ h: String, _ ex: Bool, _ ya: String) -> String {
            Dia.de(
                J(
                    v: [
                        "generado": "2026-12-24 08:00:00",
                        "plazos": [
                            "lista": [["fecha": f, "hora": h, "titulo": ex ? "EXAMEN FINAL de X" : "Entrega", "examen": ex, "id": "1"]]
                        ],
                    ] as [String: Any])
            ).urgente(el24(ya)) ?? "-"
        }
        igual(
            [
                urg("2026-12-24", "19:30", false, "10:00"), urg("2026-12-24", "09:00", false, "10:00"),
                urg("2026-12-25", "09:00", true, "10:00"), urg("2026-12-25", "10:30", false, "10:00"),
                urg("2026-12-25", "10:30", false, "21:05"), urg("2026-12-25", "", true, "22:00"),
            ],
            ["19:30", "-", "vie 09:00", "-", "10:30", "vie"], "la barra: solo lo urgente")
        let sem = Semana(
            J(
                v: [
                    "eventos": [
                        ev("2026-12-24 10:00", "2026-12-24 12:00", "A", "uni"), ev("2026-12-24 11:00", "2026-12-24 13:00", "B", "uni"),
                        ev("2026-12-24 12:00", "2026-12-24 14:00", "C", "uni"), ev("2026-12-24 15:00", "2026-12-24 16:00", "D", "uni"),
                    ]
                ] as [String: Any]))
        let cols = Semana.columnas(sem.eventos)
        igual(
            sem.eventos.map { "\(cols[$0.id]!.0)/\(cols[$0.id]!.1)" }, ["0/2", "1/2", "0/2", "0/1"], "semana: lo que coincide, lado a lado")
        igual("\(Calendario.horas(sem.eventos))", "(9, 21)", "semana: las horas de siempre")
        igual(
            "\(Calendario.horas([Evento(J(v: ev("2026-12-24 07:30", "2026-12-24 08:00", "A", "uni")))!, Evento(J(v: ev("2026-12-24 23:00", "2026-12-25 01:00", "B", "uni")))!]))",
            "(7, 24)", "semana: y más si hace falta")
        igual(
            "\(Calendario.horas([Evento(J(v: ev("2026-12-24 21:00", "2026-12-24 22:00", "C", "personal")))!]))", "(9, 23)",
            "semana: lo último del día se puede llevar a más tarde")
        igual(
            ["¿qué tengo el lunes", "cuándo es el examen", "comprar pilas", "Quedar con Noa", "tengo examen?", "comodín"].map(
                Texto.esPregunta), [true, true, false, false, true, false], "apuntar o preguntar")
        igual(
            [
                "recuérdame llamar a Ada", "Pasa Álgebra a las 5", "avísame a las 9", "pasar la ITV", "poner una lavadora",
                "mover los muebles",
            ].map(Texto.esEncargo), [true, true, true, false, false, false], "lo que se le pide a Claude no se apunta")
        // Pasada la medianoche, lo de ayer no cuenta para lo de hoy
        let trasno = Dia.de(
            J(
                v: [
                    "generado": "2026-12-24 00:47:10",
                    "actividad": [
                        "fecha": "2026-12-23", "minutos": 10, "areas": [["area": "universidad", "minutos": 10, "ultimo": "00:20"]],
                    ],
                ] as [String: Any]))
        igual(trasno.estudiado, 0, "de madrugada: lo de ayer no es de hoy")
        igual(trasno.ultimoUni.map { Fechas.iso($0) }, "2026-12-24", "de madrugada: las 0:20 son del día siguiente")
        igual(Buscador.propias("apunt").map(\.texto).first, "Apuntes", "⌘K: los botones, por su nombre")
        igual(Buscador.propias("¿qué tengo mañana?").first?.nota, "Claude, aquí", "⌘K: una pregunta, primero")
        igual(Buscador.propias("comprar pilas").first?.nota, "Claude lo coloca", "⌘K: una nota, primero")
        let r = Reloj(fase: .estudio, inicio: el24("10:00"), minutos: 50, que: "", conClaude: 20)
        igual(
            [
                Reloj.cuenta(r, hasta: el24("10:30"), claude: 20), Reloj.cuenta(r, hasta: el24("12:00"), claude: 20),
                Reloj.cuenta(r, hasta: el24("10:30"), claude: 35), Reloj.cuenta(r, hasta: el24("10:10"), claude: 60),
            ], [30, 50, 15, 0], "reloj: no cuenta dos veces")
        igual([r.quedan(el24("10:00")), r.quedan(el24("10:49")), r.quedan(el24("11:00"))], [50, 1, 0], "reloj: cuánto queda")
        var baraja = Baraja.nueva("hoy", 3); baraja.otra(); baraja.sabia()
        igual(baraja, Baraja(dia: "hoy", cola: [2, 0], fallos: [0]), "repaso: lo fallado vuelve al final")
    }

    static func loDeCadaDia() {
        let p = conPlazos
        // Lo de cada día se marca por hoy y mañana vuelve; nunca se cierra la tarea
        let md = Modelo(ahora: el23); md.dia = p; md.deHoy = []
        igual(p.deCadaDia, ["d"], "lo de cada día, reconocido")
        MainActor.assumeIsolated {
            var ya = false
            Task {
                await md.marcar("Regar", "tareas", "d"); ya = true
            }
            while !ya { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
            igual(
                [md.oculta("d"), md.oculta("e"), md.oculta(""), md.ocultas.isEmpty], [true, false, false, true],
                "lo de hoy, marcado solo aquí")
            md.ahora = Fechas.lee("2026-12-24 09:00")!
            igual(md.oculta("d"), false, "y mañana vuelve a salir")
            md.ahora = el23; ya = false
            Task {
                await md.deshacer(); ya = true
            }
            while !ya { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
            igual(md.oculta("d"), false, "y se puede deshacer")
        }
    }

    static func laSemana() {
        // El domingo, el lunes ya es de la semana siguiente
        let
            dom = Dia.de(
                J(
                    v: [
                        "generado": "2026-12-27 20:00:00",
                        "semana": [
                            "eventos": [],
                            "siguiente": [
                                ev("2026-12-28 10:00", "2026-12-28 11:00", "🎸 EXAMEN PRÁCTICO de guitarra", "personal"),
                                ev("2026-12-29 11:00", "2026-12-29 12:00", "📚 Programación, bloque 2", "estudio"),
                            ],
                        ],
                    ] as [String: Any])), noche27 = Fechas.lee("2026-12-27 20:00")!
        igual(dom.titular(noche27).1, "Mañana empiezas con Examen práctico de guitarra, a las 10:00", "el domingo se ve el lunes")
        igual(dom.proximoEstudio(noche27)?.titulo, "Programación, bloque 2", "y el próximo estudio")
        let guitarra = Dia.de(
            J(
                v: [
                    "generado": "2026-12-27 20:00:00",
                    "semana": [
                        "siguiente": [
                            ev("2026-12-28 00:00", "2026-12-28 23:59", "🎸 EXAMEN PRÁCTICO de guitarra en Soria", "personal", todo: true),
                            ev("2026-12-28 17:00", "2026-12-28 18:00", "Merienda", "familia"),
                        ]
                    ],
                ] as [String: Any]))
        igual(guitarra.titular(noche27).1, "Mañana: Examen práctico de guitarra en Soria", "un examen sin hora también se dice la víspera")
        igual(
            guitarra.titular(Fechas.lee("2026-12-28 09:00")!).0, "Merienda, a las 17:00",
            "y el mismo día, si hay algo con hora, eso (el examen sale debajo)")
        igual(dom.eventos.count, 0, "sin colarse en la semana")
        // Una semana con la app cerrada: lo guardado es de antes, pero los días se cuentan desde hoy
        let examen = { (id: String, f: String, n: Int) in
            ["id": id, "titulo": "Examen final de " + id, "asignatura": id, "fecha": f, "dias": n] as [String: Any]
        }
        let viejo = J(
            v: [
                "generado": "2026-12-20 20:00:00", "examenes": [examen("Óptica", "2026-12-22", 2), examen("Física", "2026-12-30", 10)],
                "plazos": [
                    "lista": [["fecha": "2026-12-22", "tipo": "examen", "que": "Óptica"], ["fecha": "2026-12-30", "que": "Física"]]
                ],
            ] as [String: Any])
        igual(Dia.de(viejo).finales.map(\.dias), [2, 10], "lo que dijo el panel")
        igual(Dia.de(viejo, noche27).finales.map(\.dias), [3], "el que ya ha pasado no sale en negativo, y el otro está más cerca")
        igual([Dia.de(viejo).plazos.count, Dia.de(viejo, noche27).plazos.count], [2, 1], "y con los plazos, igual")
        igual(Fechas.lee("2026-12-24 9:05").map(Fechas.hora), "9:05", "la hora guardada del reloj se vuelve a leer")
        // La semana de estudio: de lo pasado, lo hecho; de hoy en adelante, también lo puesto
        let est = Dia.de(
            J(
                v: [
                    "generado": "2026-12-24 12:00:00", "estudio_semana": ["2026-12-21": 75, "2026-12-22": 0, "2026-12-23": 10],
                    "semana": [
                        "eventos": [
                            ev("2026-12-21 10:00", "2026-12-21 11:00", "📚 Cálculo", "estudio"),
                            ev("2026-12-23 10:00", "2026-12-23 11:00", "📚 Álgebra", "estudio"),
                            ev("2026-12-24 16:30", "2026-12-24 18:00", "📚 Química", "estudio"),
                            ev("2026-12-26 11:00", "2026-12-26 13:30", "📚 Álgebra", "estudio"),
                        ]
                    ],
                ] as [String: Any]))
        let sm = est.semanaDeEstudio(t("12:00"), papel: ["2026-12-22": 50, "2026-12-24": 999], hoy: 25)
        igual(sm.map(\.hecho), [75, 50, 10, 25, 0, 0, 0], "semana de estudio: lo hecho, con lo de papel")
        igual(sm.map(\.previsto), [0, 0, 0, 90, 0, 150, 0], "semana de estudio: lo puesto, solo de hoy en adelante")
        igual(sm.map(\.cumplido), [true, false, false, false, false, false, false], "semana de estudio: los días completos")
        igual(
            est.semanaDeEstudio(Fechas.lee("2026-12-27 12:00")!, papel: [:], hoy: 0).map { Fechas.iso($0.fecha) }.first, "2026-12-21",
            "semana de estudio: el domingo sigue siendo la misma")
    }
}

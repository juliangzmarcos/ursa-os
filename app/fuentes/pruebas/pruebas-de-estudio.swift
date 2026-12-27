// pruebas-de-estudio.swift — la conversación, el camino a los finales, el cuatri, el rincón, la sala de examen, los sonidos y el test.
import SwiftUI

extension Pruebas {
    static func laCharla() {
        // La conversación
        let ms = J(v: [
            ["cuando": "2026-12-24T00:20:31.5", "el": "hola", "yo": "¡Hola!"],
            ["cuando": "2026-12-24T00:20:40", "el": "pásalo", "yo": "Vale", "cambios": ["a1", "a2"]], ["el": "sin fecha"],
        ]).l.compactMap(Mensaje.init)
        igual(ms.map(\.cambios), [[], ["a1", "a2"]], "charla: se lee, y lo raro se salta")
        igual(ms[1].cuando.timeIntervalSince(ms[0].cuando), 8.5, "charla: con segundos")
        let cb = { (q: String, e: String) in Cambio(J(v: ["id": "a", "que": q, "estado": e])) }
        igual(
            [
                cb("mover", "hecho").como, cb("crear", "hecho").como, cb("mover", "no").como, cb("mover", "propuesto").si,
                cb("recordar", "propuesto").si,
            ], ["Movido", "Puesto en tu calendario", "Se queda como estaba", "Sí, muévelo", "Sí, recuérdamelo"],
            "charla: lo que dice de un cambio")
        igual(String(Texto.bonito("Dos:\n- **uno**\n- dos").characters), "Dos:\n•  uno\n•  dos", "charla: puntos y negritas")
    }

    /// Cuatro bloques: uno de hace dos días sin hacer, uno hecho, el de hoy y el de mañana.
    static var unCamino: Camino {
        let bq = { (id: String, f: String, h: Bool) in
            ["id": id, "asig": "programacion", "n": 1, "que": "El for", "fecha": f, "hora": "11:30", "min": 75, "hecho": h] as [String: Any]
        }
        return Camino(
            J(
                v: [
                    "desde": "2026-12-22", "hasta": "2027-01-21", "libres": ["2026-12-31"],
                    "asignaturas": [["asig": "programacion", "nombre": "Programación", "examen": "2027-01-21"]],
                    "bloques": [
                        bq("a", "2026-12-22", false), bq("b", "2026-12-23", true), bq("c", "2026-12-24", false),
                        bq("d", "2026-12-25", false),
                    ],
                ] as [String: Any]))
    }
    static func elCamino() {
        // El camino a los finales
        let cm = unCamino
        igual(cm.siguiente(t("23:00"))?.id, "c", "camino: lo siguiente es lo de hoy, no lo que se quedó atrás")
        igual(cm.atrasados(t("12:00")).map(\.id), ["a"], "atrás: solo lo de otros días sin hacer")
        igual(
            [
                cm.atrasados(t("13:00")).map(\.id), cm.atrasados(Fechas.lee("2026-12-25 12:00")!).map(\.id),
                cm.atrasados(Fechas.lee("2027-01-06 12:00")!).map(\.id),
            ], [["a", "c"], ["a", "c"], ["c", "d"]], "atrás: lo de hoy, cuando acaba; y lo muy viejo se deja")
        var solo = cm; solo.bloques.removeFirst();
        igual(solo.atrasados(t("20:00")).count, 0, "atrás: uno solo de hoy lo lleva la tarjeta de Estudio")
        igual(
            [cm.atrasados(t("12:00")).count, cm.hechos.count, cm.dias(t("12:00"), entero: true).count], [1, 1, 31],
            "camino: lo de atrás, lo hecho y los días")
        igual(
            [cm.dias(t("12:00"), entero: false).first, cm.dias(t("12:00"), entero: false).last].map { $0.map(Fechas.iso) },
            ["2026-12-21", "2027-01-03"], "camino: de entrada, dos semanas")
        igual(ElCamino.cuando(cm.bloques[3], t("12:00")), "mañana · 11:30 · 1 h 15", "camino: cuándo")
        igual(Dia.de(J(v: nil)).camino.dias(t("12:00"), entero: true).count, 1, "camino: sin datos no revienta")
        igual(Fechas.navidad(Fechas.lee("2027-01-06")!) && !Fechas.navidad(Fechas.lee("2027-01-07")!), true, "la Navidad acaba en Reyes")
    }

    static func elCuatri() {
        // El cuatri
        let ct = Cuatri(
            J(
                v: [
                    "desde": "2026-09-08", "hasta": "2026-12-24", "min": 13421, "dias": ["2026-09-08": 93],
                    "horas": Array(repeating: 5, count: 9) + [60, 70, 80] + Array(repeating: 5, count: 12),
                    "proyectos": [["nombre": "transcriptor-clases", "guardados": 4], ["nombre": "ursa-os", "guardados": 164]],
                ] as [String: Any]))
        igual([ct?.semanas.count, ct?.semanas.first?.count, ct?.punta], [16, 7, 9], "cuatri: semanas de lunes a domingo y la hora punta")
        igual(ct?.semanas.first?.first.map(Fechas.iso), "2026-09-07", "cuatri: la primera semana empieza en lunes")
        igual([0, 1, 59, 60, 179, 180, 300].map(Cuatri.nivel), [0, 1, 1, 2, 3, 4, 5], "cuatri: los tonos")
        igual([Cuatri.miles(2710), Cuatri.miles(143)], ["2.710", "143"], "cuatri: los miles con su punto")
        igual(ct?.proyectos.map(\.nombre), ["Transcriptor clases", "UrsaOS"], "cuatri: los nombres")
        igual(Cuatri(J(v: nil)), nil, "cuatri: sin datos, nada")
    }

    static func elRincon() {
        // El rincón
        let viejo = try? JSONDecoder().decode(
            Reloj.self, from: Data(#"{"fase":"estudio","inicio":0,"minutos":50,"que":"X","conClaude":0}"#.utf8))
        igual(viejo?.bloque, nil, "rincón: un reloj de antes se sigue leyendo"); igual(viejo?.minutos, 50, "rincón: y entero")
        var rr = Reloj(fase: .estudio, inicio: t("16:30"), minutos: 50, que: "Álgebra · 1", conClaude: 0); rr.asig = "algebra-lineal";
        rr.objetivo = "la inversa"
        let hj = Hoja(rr)
        igual(
            ["algebra-lineal", "programacion", "fisica-ii", "filosofia", "historia-del-arte", ""].map {
                Hoja.pide($0).titulo
            },
            ["¿Cómo ha ido?", "¿Cómo ha ido?", "¿Cómo ha ido?", "Hoja en blanco", "Hoja en blanco", "Hoja en blanco"],
            "rincón: en las de hacer ejercicios, cómo ha ido; en las demás, contarlo sin mirar")
        igual(
            hj.paraClaude("Me ha salido: el det").contains("ha ido:\n\nMe ha salido: el det") && hj.paraClaude("").contains("la foto")
                && hj.paraClaude("x").contains("la inversa") && hj.paraClaude("x").contains("qué apunto"), true,
            "rincón: lo que le llega a Claude")
        rr.asig = "historia-del-arte"
        igual(
            Hoja(rr).paraClaude("El gótico").contains("sin mirar:\n\nEl gótico") && Hoja(rr).paraClaude("").contains("en un folio"), true,
            "rincón: y si era contarlo sin mirar")
        igual(
            Claude.enlace("universidad", hj.paraClaude(String(repeating: "ñ", count: 5000)))?.absoluteString.count ?? 99999 < 20000, true,
            "rincón: el enlace no se desmadra")
    }

    static func laSala() {
        // La sala de examen
        let sj: [String: Any] = [
            "id": "simulacro-a", "asig": "a", "nombre": "Álgebra", "fecha": "2027-01-10", "min": 180, "enunciado": "x/enunciado.pdf",
            "soluciones": "x/soluciones.pdf", "sobre": 10, "ritmo": [["P1", 25], ["P2", 30], ["repasar", 10]], "bloque": "a-2027-01-10",
        ]
        let si = Simulacro(J(v: sj))!;
        igual([si.ahora(0), si.ahora(24), si.ahora(25), si.ahora(60), si.ahora(500)], [0, 0, 1, 2, 2], "sala: por dónde tocaría ir")
        igual(Simulacro(J(v: sj.merging(["ritmo": [Any]()]) { _, b in b }))?.ahora(30) == nil, true, "sala: sin reparto, no se lo inventa");
        igual(Simulacro(J(v: sj.merging(["enunciado": ""]) { _, b in b })) == nil, true, "sala: sin enunciado, no hay simulacro")
        var exa = Examinandose(id: si.id, asig: "a", nombre: "Álgebra", inicio: t("16:00"), minutos: 180)
        igual([exa.quedan(t("16:00")), exa.quedan(t("18:59")), exa.quedan(t("22:00"))], [180, 1, 0], "sala: lo que queda");
        igual([exa.lleva(t("16:47")), exa.lleva(t("22:00"))], [47, 180], "sala: y lo que lleva, sin pasarse")
        igual(
            [
                exa.avisa(t("17:00")), exa.avisa(t("18:00")), exa.avisa(t("18:03")), exa.avisa(t("18:20")), exa.avisa(t("18:30")),
                exa.avisa(t("18:52")),
            ], [nil, 60, 60, nil, 30, 10], "sala: avisa a falta de 60, 30 y 10, y si llega tarde no")
        exa.dicho = 60; igual([exa.avisa(t("18:01")), exa.avisa(t("18:31"))], [nil, 30], "sala: cada aviso, una vez"); exa.fin = t("18:41");
        igual(exa.lleva(t("20:00")), 161, "sala: entregado, el reloj se para")
        igual(
            Examinandose(id: "b", asig: "b", nombre: "B", inicio: t("16:00"), minutos: 60).avisa(t("16:00")), nil,
            "sala: el de una hora no empieza diciendo que queda una hora")
        igual(
            [
                NotaDeSimulacro.lee("6,5", sobre: 10), NotaDeSimulacro.lee(" 31 ", sobre: 40), NotaDeSimulacro.lee("11", sobre: 10),
                NotaDeSimulacro.lee("-1", sobre: 10), NotaDeSimulacro.lee("bien", sobre: 10), NotaDeSimulacro.lee("", sobre: 10),
            ], [6.5, 31, nil, nil, nil, nil], "sala: la nota, si puede ser")
        let nd = NotaDeSimulacro(id: si.id, dia: "2027-01-10", nota: 6.5, sobre: 10, minutos: 161, fallos: "P3 el signo").paraClaude(si)
        igual(
            [
                nd.contains("6,5 de 10"), nd.contains("2 h 41 de 3 h"), nd.contains("P3 el signo"), nd.contains("x/soluciones.pdf"),
                nd.contains("estudio.md"),
            ], [true, true, true, true, true], "sala: a Claude le llega todo (\(nd))")
    }

    static func losSonidos() {
        // Los sonidos: ni se cortan ni se quedan mudos, y se apagan poco a poco
        for tipo in Ruido.Tipo.allCases {
            let r = Ruido(tipo); var tope: Float = 0, suma: Float = 0, corte: Float = 0, antes: Float = 0
            for i in 0..<(44100 * 14) {
                let x = r.siguiente(); tope = max(tope, abs(x)); if i > 44100 * 4 { suma += x * x };
                if i < 40 { corte = max(corte, abs(x - antes)) }; antes = x
            }
            let fuerza = (suma / Float(44100 * 10)).squareRoot()
            igual(
                tope < 0.89 && fuerza > 0.015 && fuerza < 0.16 && corte < 0.01, true,
                "sonido \(tipo.rawValue): tope \(tope), media \(fuerza), arranque \(corte)")
            r.volumen = 0; for _ in 0..<(44100 * 3) { antes = r.siguiente() }
            igual(abs(antes) < 0.01, true, "sonido \(tipo.rawValue): se apaga")
        }
    }

    static func elTest() {
        // El test
        let ex = Examinable(J(v: ["asig": "x", "nombre": "X", "dias": 1, "hay": 0, "espera": true] as [String: Any])),
            ex2 = Examinable(J(v: ["asig": "x", "nombre": "X", "dias": 23, "hay": 3] as [String: Any]))
        igual([ex.nota, ex2.nota], ["se abre con tu primer bloque", "en 23 días"], "test: cuándo se abre")
        igual(Pregunta(J(v: nil)), nil, "test: sin pregunta, ha terminado")
        // En el iPhone, con las que vienen adelantadas
        let q = { (id: String) -> [String: Any] in
            [
                "id": id, "asig": "x", "nombre": "X", "enunciado": "¿?", "opciones": ["a", "b"], "bien": 0, "porque": "Porque sí",
                "donde": "Tema 4",
            ]
        }
        let ts = J(v: [["1", "2", "3"].map(q), ["4", "5"].map(q)]).l
        var t = TestEnMano(), dicho: [String] = [], apunta: [String] = []
        let j = t.empezar(ts, espera: false)["pregunta"], p = Pregunta(j)
        igual(
            [p?.id, p.map { "\($0.n) de \($0.de)" }, j["bien"].hay ? "se ve" : ""], ["1", "1 de 3", ""],
            "test en el iPhone: sin decir la buena")
        // la sabe · la falla · se la inventa; y del otro, una mal hecha y una fallada
        for (id, n, como) in [("1", 0, 1), ("2", 1, 2), ("3", 0, 0), ("4", 1, 3), ("5", 1, 2)] {
            if id == "4" { _ = t.empezar(ts, espera: false) }
            guard let r = t.responder(id, n), t.responder(id, n) == nil, let s = t.seguir(id, como), t.seguir(id, como) == nil else {
                igual(false, true, "test en el iPhone: \(id)"); continue
            }
            dicho.append(r.dice["acierto"].b ? "bien" : "mal"); if !s.dice["fin"].s.isEmpty { dicho.append(s.dice["fin"].s) }
            for x in [r.apunta, s.apunta].compactMap({ $0 }) { apunta.append("\(x["id"]!) \(x["n"]!) \(x["como"]!)") }
        }
        igual(
            dicho,
            [
                "bien", "mal", "bien", "1 de 3 sabiendo el porqué. Las demás vuelven otro día, sin prisa 💛", "mal", "mal",
                "0 de 1 sabiendo el porqué. La que falta vuelve otro día, sin prisa 💛",
            ], "test en el iPhone: de principio a fin")
        igual(apunta, ["1 0 1", "2 1 2", "3 0 0", "4 1 2", "4 1 3", "5 1 2"], "test en el iPhone: lo que se le manda al Mac")
        igual(t.empezar(ts, espera: true)["pregunta"].hay, false, "test en el iPhone: hechos los dos, no repite")
        var u = TestEnMano(hechas: t.hechas)
        igual(u.empezar(ts, espera: false)["pregunta"].hay, false, "test en el iPhone: ni al abrir la app otra vez")
        igual(u.empezar(ts, espera: false, hoy: "2099-01-01")["pregunta"]["id"].s, "1", "test en el iPhone: otro día ya pueden volver")
        _ = u.responder("1", 1); var v = TestEnMano(hechas: u.hechas)
        let sigue = Pregunta(v.empezar(ts, espera: false, hoy: "2099-01-01")["pregunta"])
        igual(
            [sigue?.id, sigue.map { "\($0.n) de \($0.de)" }], ["2", "1 de 2"], "test en el iPhone: si se cierra a medias, las que quedaban")
    }

    /// Buscarle otro sitio a un rato de estudio que no se ha empezado.
    static func huecos() {
        func ev(_ a: String, _ b: String, _ tipo: String = "estudio", asig: String = "x", todo: Bool = false, que: String = "Estudio")
            -> Evento
        {
            Evento(
                J(
                    v: [
                        "inicio": a, "fin": b, "titulo": que, "titulo_corto": que, "calendario": "Universidad", "tipo": tipo,
                        "asignatura": asig, "todoElDia": todo,
                    ] as [String: Any]))!
        }
        let t = Fechas.lee("2026-12-24 17:31")!, e = ev("2026-12-24 16:30", "2026-12-24 18:00"),
            en = { (h: [Date]) in h.map { Fechas.iso($0).suffix(2) + " " + Fechas.hora2($0) } }
        var d = Dia();
        d.eventos = [
            ev("2026-12-24 11:45", "2026-12-24 13:45", "personal"), e, ev("2026-12-25 11:30", "2026-12-25 12:45"),
            ev("2026-12-26 11:00", "2026-12-26 13:30"),
        ]
        igual(en(Huecos.para(e, d, t)), ["24 17:45", "24 19:15", "25 09:30"], "huecos: hoy, más tarde y mañana antes de lo que hay")
        d.eventos.append(ev("2026-12-24 19:00", "2026-12-24 23:00", "familia"))
        igual(en(Huecos.para(e, d, t)), ["25 09:30"], "huecos: con la cena a las siete, hoy ya no cabe")
        d.camino.libres = ["2026-12-25"]
        igual(en(Huecos.para(e, d, t)), ["26 15:30"], "huecos: el día libre se salta")
        d.eventos.append(ev("2026-12-26", "2026-12-26", "personal", todo: true, que: "Sin estudiar (lo del puente)"))
        igual(en(Huecos.para(e, d, t)), [], "huecos: ni los de «Sin estudiar»; y de lo que no se sabe, nada")
        igual(
            [
                d.sinEmpezar(t, papel: nil)?.id, d.sinEmpezar(t, papel: Fechas.lee("2026-12-24 16:55")!)?.id,
                d.sinEmpezar(Fechas.lee("2026-12-24 16:35")!, papel: nil)?.id,
            ], [e.id, nil, nil], "huecos: sin empezar, solo pasados diez minutos y si no ha hecho nada")
        d.ultimoUni = Fechas.lee("2026-12-24 13:00")!;
        igual(d.sinEmpezar(t, papel: nil)?.id, e.id, "huecos: lo de la mañana no cuenta para la tarde")
        d.ultimoUni = Fechas.lee("2026-12-24 16:25")!;
        igual(d.sinEmpezar(t, papel: nil)?.id, nil, "huecos: si ya está con Claude, no molesta")
        igual(
            [
                Huecos.como(Fechas.lee("2026-12-24 18:30")!, t), Huecos.como(Fechas.lee("2026-12-25 09:30")!, t),
                Huecos.como(Fechas.lee("2026-12-26 10:00")!, t),
                Huecos.como(Fechas.lee("2026-12-25 09:30")!, Fechas.lee("2026-12-25 00:40")!),
            ],
            ["hoy a las 18:30", "mañana a las 9:30", "el sáb 26 a las 10:00", "el vie 25 a las 9:30"], "huecos: dicho como se dice")
        var r = Reloj(fase: .estudio, inicio: t, minutos: 10, que: "", conClaude: 0);
        igual(r.esArranque, true, "reloj: diez minutos es arrancar"); r.minutos = 25; igual(r.esArranque, false, "reloj: 25, un rato")
    }
}

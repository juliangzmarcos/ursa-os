// pruebas-del-grupo.swift — el WhatsApp de clase: leer los tres formatos, saber qué día es «el viernes», quedarse con lo que importa y no inventar.
import SwiftUI

extension Pruebas {
    /// Un .zip como los de WhatsApp, inventado: una foto que no lo es y el chat.
    static let zip =
        Data(
            base64Encoded:
                "UEsDBAoAAAAAAHcZml00l/dpyAAAAMgAAAASAAAAMDAwMDAwMDEtUEhPVE8uanBn7EmgvE1NVtMm56ZnnSSKlVbhkoAemcEk/URHNaoTrIZ1HV9u7TIedY5i6Q6RiUSAX0RBTXmWZuA7tHkoCqVBAWI4CKyAikTASdftE16iq4rojAQRbPRHl7Cz1S6/NFN8WCG1HCs3d8kMQnLUawqQcSzB9P238fZEHFpZ5sH07ZyaacyJVIyQTg/VlqTBqrnNlXZ88LS4HJrX3epZDQlTj5e+Zdwnx5rEbK98qpNuv8HCBDSqygspoqef6j8QWYKC1361l2bzJ91QSwMEFAAAAAgAdxmaXWj+uuhyAAAAugAAAAkAAABfY2hhdC50eHSLNtc31Dcy11GwtDI2sDI0ilXwzE4tslLwSVQoSi3LLM48vDlPISVVwfnwwpzk0px8hdRihdQchdzEohIgy9BIIVEhJxHEsDIw4IpGMswQKBALNKYo0UohvSgxOTOxGEXeCFMeZE9eaWpZvg5MBA+DCwBQSwECHgMKAAAAAAB3GZpdNJf3acgAAADIAAAAEgAAAAAAAAAAAAAApIEAAAAAMDAwMDAwMDEtUEhPVE8uanBnUEsBAh4DFAAAAAgAdxmaXWj+uuhyAAAAugAAAAkAAAAAAAAAAQAAAKSB+AAAAF9jaGF0LnR4dFBLBQYAAAAAAgACAHcAAACRAQAAAAA="
        )!
    static let delGrupo = """
        [4/1/27, 9:02:11] Física 1.º: \u{200E}Los mensajes y las llamadas están cifrados de extremo a extremo.
        \u{200E}[4/1/27, 9:03:22] Iker: \u{200E}imagen omitida
        [4/1/27, 18:20:00] ~ Vera: oye alguien sabe si mañana hay clase de termo?
        [4/1/27, 18:22:10] Iker: si si, normal
        [5/1/27, 11:40:01] Iker: ojo q el examen de Óptica lo han pasado del aula 1.2 a la 2.3
        [5/1/27, 11:43:30] Iker: si, el 14 a las 9
        [5/1/27, 12:05:10] ~ Vera: la entrega del informe de termo es el viernes 15 a las 23:59, lo ha dicho por correo
        [5/1/27, 12:06:55] Iker: quién se viene a comer? a las 2 en la cafe
        [6/1/27, 17:00:00] Iker: Han dicho en el foro que mañana NO hay clase de Cálculo, preguntadle a Lara (+44 20 7946 0000)
        [6/1/27, 17:02:00] Nico: ojalá cancelen también el examen jajaja
        [6/1/27, 17:40:00] Lara Gil: Chicos el lab 4 de programación se entrega el lunes no?
        [6/1/27, 17:42:00] ~ Vera: no, lo han movido al miércoles
        [7/1/27, 21:00:12] Lara Gil: Hacemos cena de clase el sábado 16 a las 21:30
        [7/1/27, 22:10:12] ~ Vera: Os paso lo del delegado:
        - En el final de Álgebra entran los temas 1 a 6, el 7 no
        - El lunes 18 no hay clase de Álgebra
        """
    static func elGrupo() {
        let antes = Persona.yo; defer { Persona.yo = antes }
        Persona.yo = Persona(
            J(v: [
                "claves": [
                    "algebra": ["algebra"], "optica": ["optica"], "termo": ["termodinamica"], "calculo": ["calculo", "calculus"],
                    "progra": ["programacion", "lab 0"],
                ]
            ]))
        cuandoEs(); leerElChat(); losRecados(); siempreEsVerdad(); yaLoSabia()
    }
    /// «El viernes a las 9», dicho un miércoles por la tarde.
    private static func cuandoEs() {
        let t = Fechas.lee("2027-01-06 17:00")!
        for (s, sale) in [
            ("mañana", "2027-01-07"), ("pasado mañana a las 9", "2027-01-08 09:00"), ("el lunes", "2027-01-11"),
            ("el miércoles", "2027-01-13"),
            ("este miércoles", "2027-01-06"), ("hoy a las 19:30", "2027-01-06 19:30"), ("el viernes 15 a las 23:59", "2027-01-15 23:59"),
            ("jue 14 a las 9:00", "2027-01-14 09:00"), ("el 20 por la tarde, a las 4", "2027-01-20 16:00"),
            ("el martes 12 de 12:00 a 13:00", "2027-01-12 12:00"),
            ("para el 15/1", "2027-01-15"), ("15/01/2027 a las 10h", "2027-01-15 10:00"), ("el 9 de febrero", "2027-02-09"),
            ("el 3 de enero", "2027-01-03"),
            ("sáb. 16", "2027-01-16"), ("the day after tomorrow at 9", "2027-01-08 09:00"), ("Thu 14 at 9:00", "2027-01-14 09:00"),
            ("Jan 22nd, 11:59 pm", "2027-01-22 23:59"), ("next Monday at 10am", "2027-01-11 10:00"), ("tomorrow", "2027-01-07"),
            ("los viernes de 9 a 11", "2027-01-08 09:00"),
            ("a las 9 de la mañana del lunes", "2027-01-11 09:00"), ("mañana por la mañana", "2027-01-07"),
            ("a las 9 y media del jueves", "2027-01-07 09:30"),
            ("el 31", "2027-01-31"), ("el 30 de febrero", ""), ("a las 9", ""), ("por la mañana", ""),
            ("entran los temas 1 a 6, el 7 no", ""), ("un 6.5 de media", ""),
            ("cuenta el 40% de la nota", ""), ("en la 3.1.B07", ""), ("el 2 de la hoja 3", ""), ("nada", ""),
        ] {
            let f = Grupo.fecha(s, desde: t)
            igual(f.map { Fechas.iso($0.0) + ($0.1 ? " " + Fechas.hora2($0.0) : "") } ?? "", sale, "grupo: cuándo es «\(s)»")
        }
        igual(
            Grupo.fecha("el examen es el 9 de enero", desde: Fechas.lee("2026-12-20 10:00")!).map { Fechas.iso($0.0) }, "2027-01-09",
            "grupo: en diciembre, enero es el del año que viene")
    }
    private static func leerElChat() {
        let t = Fechas.lee("2027-01-07 23:00")!, todo = { (_: String) in Date.distantPast }
        let c = Grupo.lee(delGrupo, desde: todo, ahora: t)!
        igual([c.mensajes, c.lineas.count], [12, 14], "grupo: ni lo de WhatsApp ni las fotos, y cada renglón de una lista, aparte")
        igual(c.lineas.map { Fechas.iso($0.cuando) + Fechas.hora2($0.cuando) }.first, "2027-01-0418:20", "grupo: cuándo se dijo")
        let texto = c.lineas.map(\.texto).joined(separator: "\n")
        igual(
            ["+1 (555) 010-0199", "+44 20 7946 0000", "900 000 000", "900 00 00 00", "600000000", "+34600000000"].map {
                Grupo.limpia("llama al \($0) ya")
            },
            Array(repeating: "llama al un número ya", count: 6), "grupo: teléfonos de aquí y de fuera")
        igual(
            ["en la 3.1.B07", "2027-01-05 09:01", "nota 8.35 de 10"].map(Grupo.limpia),
            ["en la 3.1.B07", "2027-01-05 09:01", "nota 8.35 de 10"], "grupo: lo que no es un teléfono")
        igual(["Iker", "Vera", "Nico", "7946", "Gil"].filter { texto.contains($0) }, [], "grupo: ni nombres ni teléfonos")
        igual(Grupo.lee(delGrupo, desde: { _ in Fechas.lee("2027-01-07 12:00")! }, ahora: t)?.mensajes, 2, "grupo: solo lo nuevo")
        igual(
            Grupo.lee(delGrupo + "\n[8/1/27, 9:00:00] Iker: hola", desde: todo, ahora: t)?.clave, c.clave,
            "grupo: el mismo chat, aunque haya crecido")
        let otros = [
            ("12/1/27, 8:15 - Olga creó el grupo\n12/1/27, 8:20 - +44 20 7946 0000: el quiz es mañana", "2027-01-12 08:20"),
            ("[18:40, 22/12/2026] Lara: el quiz es mañana", "2026-12-22 18:40"),
            ("[1/13/27, 6:40:12\u{202F}PM] Bruno: quiz tomorrow", "2027-01-13 18:40"),
            ("[13/1/27, 12:05:12 a. m.] Bruno: quiz mañana", "2027-01-13 00:05"),
            ("2027-01-05, 9:01 - Leo: quiz mañana", "2027-01-05 09:01"),
            // 3/1 y 4/1 podrían ser marzo y abril: en enero aún no han llegado
            ("3/1/27, 8:15 - Leo: quiz\n4/1/27, 8:15 - Leo: quiz mañana", "2027-01-04 08:15"),
            ("1/3/27, 8:15 - Leo: quiz\n1/4/27, 8:15 - Leo: quiz mañana", "2027-01-04 08:15"),
        ]
        for (s, sale) in otros {
            let x = Grupo.lee(s, desde: todo, ahora: Fechas.lee("2027-01-14 12:00")!)?.lineas.last
            igual(x.map { Fechas.iso($0.cuando) + " " + Fechas.hora2($0.cuando) }, sale, "grupo: formato «\(s.prefix(24))»")
        }
        igual(
            [Grupo.lee("Querido diario: hoy nada", desde: todo, ahora: t) == nil, Grupo.lee("", desde: todo, ahora: t) == nil],
            [true, true], "grupo: lo que no es un chat")
        // El .zip: el de verdad, y roto por cualquier sitio
        igual(Grupo.texto(de: zip)?.hasPrefix("[7/1/27, 9:30:12] Iker: La revisión"), true, "grupo: abre el .zip y coge el chat")
        igual(Grupo.texto(de: Data("[7/1/27".utf8)), "[7/1/27", "grupo: y el .txt tal cual")
        var rotos = 0
        for i in stride(from: 0, to: zip.count, by: 3) {
            var z = zip; z[i] ^= 0xFF; _ = Grupo.texto(de: z); _ = Grupo.texto(de: zip.prefix(i)); _ = Grupo.texto(de: zip.dropFirst(i));
            rotos += 3
        }
        igual(rotos > 500, true, "grupo: un .zip roto no la tira")
    }
    private static func losRecados() {
        let t = Fechas.lee("2027-01-07 12:00")!,
            c = Grupo.lee(delGrupo, desde: { _ in .distantPast }, ahora: Fechas.lee("2027-01-07 23:00")!)!, yo = Persona.yo
        let trozos = Grupo.trozos(c.lineas, claves: yo.claves.values.flatMap { $0 })
        let dichos = { (ia: [Int: [Grupo.Crudo]]) in
            Grupo.junta(trozos.enumerated().flatMap { Grupo.recados($1, ia: ia[$0], ahora: t, asigDe: yo.asignaturaDe) }).map {
                "\($0.tipo.rawValue) \($0.asig): \($0.que) (\($0.cuando))"
            }
        }
        igual(
            dichos([:]),
            [
                "clase calculo: Han dicho en el foro que mañana NO hay clase de Cálculo, preguntadle a Lara (un número) (jue 7 ene)",
                "entrega termo: La entrega del informe de termo es el viernes 15 a las 23:59, lo ha dicho por correo (vie 15 ene, 23:59)",
                "clase algebra: El lunes 18 no hay clase de Álgebra (lun 18 ene)",
                "examen optica: Ojo q el examen de Óptica lo han pasado del aula 1.2 a la 2.3 ()",
                "examen algebra: En el final de Álgebra entran los temas 1 a 6, el 7 no ()",
            ], "grupo: sin IA, lo que está claro; ni comidas, ni bromas, ni preguntas")
        // Con la IA: lo que cuenta bien se queda como ella lo dice; lo que se inventa, como estaba
        guard let k = trozos.firstIndex(where: { $0.contains { $0.texto.contains("al miércoles") } }),
            let n = trozos[k].firstIndex(where: { $0.texto.contains("al miércoles") }),
            let q = trozos[k].firstIndex(where: { $0.texto.contains("no?") }),
            let o = trozos.firstIndex(where: { $0.contains { $0.texto.contains("el 14") } }),
            let e = trozos[o].firstIndex(where: { $0.texto.contains("el 14") })
        else { igual(false, true, "grupo: los trozos llevan lo de alrededor"); return }
        let uno = { (tr: Int, x: Grupo.Crudo) in
            Grupo.comprueba(x, trozos[tr], ahora: t, asigDe: yo.asignaturaDe).map {
                "\($0.tipo.rawValue) \($0.asig): \($0.que) (\($0.cuando))"
            } ?? ""
        }
        igual(
            uno(o, .init(linea: e + 1, tipo: "examen", que: "El examen de Óptica es el 14 a las 9.")),
            "examen optica: El examen de Óptica es el 14 a las 9 (jue 14 ene, 9:00)",
            "grupo: la IA lo cuenta con lo de antes, y el día sale del mensaje")
        igual(
            uno(k, .init(linea: n + 1, tipo: "entrega", que: "El lab 4 de programación se entrega el lunes")),
            "entrega progra: No, lo han movido al miércoles (mié 13 ene)",
            "grupo: si cambia el día, vale lo que ponía")
        igual(
            uno(o, .init(linea: e + 1, tipo: "examen", que: "El examen de Óptica es el 21 a las 9")),
            "examen optica: Si, el 14 a las 9 (jue 14 ene, 9:00)",
            "grupo: un número que nadie ha dicho no pasa")
        igual(
            [
                uno(k, .init(linea: q + 1, tipo: "entrega", que: "El lab 4 se entrega el lunes")), uno(k, .init(linea: 99, que: "x")),
                uno(k, .init(linea: 0)),
            ], ["", "", ""], "grupo: ni una pregunta ni lo que no existe")
        igual(
            uno(k, .init(linea: n + 1, tipo: "fiesta", que: "")).hasPrefix("otro progra: No, lo han movido"), true,
            "grupo: sin frase, lo que ponía")
        igual(dichos([o: [.init(linea: 1, tipo: "charla", que: "")], k: []]).count, 5, "grupo: lo que está claro no lo puede tirar la IA")
        igual(
            trozos.map { Grupo.interesa($0) }.contains(true) && trozos.allSatisfy { $0.count <= 12 && Grupo.escrito($0).count < 2000 },
            true, "grupo: trozos que le caben")
        let r = Recado(
            tipo: .examen, que: "El examen pasa a la 2.3", fecha: Fechas.lee("2027-01-14 09:00"), conHora: true, donde: "aula 2.3",
            asig: "optica", dicho: t)
        igual(
            r.paraApuntar("Óptica"),
            "Óptica · El examen pasa a la 2.3 · jue 14 ene, 9:00 (del WhatsApp de clase, dicho el jue 7 ene; sin confirmar)",
            "grupo: lo que se apunta dice de dónde sale")
    }
    /// De cualquier mensaje suelto no se saca un número que no estuviera.
    private static func siempreEsVerdad() {
        let t = Fechas.lee("2027-01-07 12:00")!, l = [Grupo.Linea(cuando: t, texto: "El examen de Cálculo es el lunes a las 10 en la 4.1")]
        for (que, vale) in [
            ("El examen de Cálculo es el lunes a las 10 en la 4.1", true), ("Examen de Cálculo: lunes 11 a las 10", false),
            ("Hay que pagar la matrícula", false), ("El examen es el martes a las 10", false),
        ] {
            igual(
                Grupo.comprueba(.init(linea: 1, tipo: "examen", que: que), l, ahora: t, asigDe: { _ in "" })?.que, l[0].texto,
                "grupo: «\(que)» \(vale ? "vale" : "no vale")")
        }
        igual(
            ["progra", "el lab 0", "compu", "de algo", "ALGEBRA", "calculus", "termo"].map(Persona.yo.asignaturaDe),
            ["progra", "progra", "", "", "algebra", "calculo", "termo"], "grupo: las asignaturas, como se dicen en un chat")
    }
    private static func yaLoSabia() {
        let t = Fechas.lee("2027-01-07 12:00")!,
            r = { (que: String, f: String, h: Bool, donde: String) in
                Recado(tipo: .examen, que: que, fecha: Fechas.lee(f), conHora: h, donde: donde, asig: "optica", dicho: t)
            }
        let a = r("El examen de Óptica es el jueves 14 a las 9", "2027-01-14 09:00", true, ""),
            otraAula = r("El examen de Óptica del jueves 14 pasa a la 2.3", "2027-01-14", false, "aula 2.3")
        igual(
            [Grupo.yaDicho(a, a), Grupo.yaDicho(a, otraAula), Grupo.mismo(a, r("El examen de Óptica es el 21", "2027-01-21", false, ""))],
            [true, false, false], "grupo: lo decidido no vuelve, salvo que cambie")
        igual(Grupo.junta([otraAula, a, a]).count, 1, "grupo: lo mismo dicho tres veces es uno")
        let d = Dia.de(
            J(
                v: [
                    "generado": "2027-01-07 12:00:00",
                    "examenes": [
                        [
                            "titulo": "Final de Óptica", "asignatura": "optica", "nombre": "Óptica", "fecha": "2027-01-14", "hora": "09:00",
                            "donde": "Aula 1.2", "dias": 7,
                        ]
                    ],
                ] as [String: Any]))
        guard let f = d.finales.first else { igual(false, true, "grupo: el final de prueba"); return }
        igual(
            [a, otraAula, r("Es el 15", "2027-01-15", false, ""), r("A las 10", "2027-01-14 10:00", true, "")].map {
                Grupo.enAgenda($0, [], [f])
            },
            [.ya, .distinto("tú lo tienes en Aula 1.2"), .distinto("tú lo tienes el jue 14 ene"), .distinto("tú lo tienes a las 09:00")],
            "grupo: contra lo que ya está puesto")
        igual(
            Grupo.enAgenda(Recado(tipo: .clase, que: "x", asig: "optica", dicho: t), [], [f]), .nada,
            "grupo: una clase no se compara con el examen")
        igual(
            [r("El quiz de Óptica es en la 1.3", "2027-01-12", false, "aula 1.3"), r("La revisión del parcial", "2027-01-12", false, "")]
                .map {
                    Grupo.enAgenda($0, [], [f])
                }, [.nada, .nada], "grupo: un quiz o una revisión no son el final")
        MainActor.assumeIsolated {
            igual(
                [
                    DelGrupo.frase(mensajes: 0, nuevos: 0, tenia: 0), DelGrupo.frase(mensajes: 142, nuevos: 0, tenia: 0),
                    DelGrupo.frase(mensajes: 142, nuevos: 3, tenia: 1), DelGrupo.frase(mensajes: 9, nuevos: 0, tenia: 2),
                ],
                [
                    "No hay mensajes nuevos desde la última vez.", "142 mensajes leídos, y ningún recado: no te has perdido nada.",
                    "142 mensajes leídos. Otro ya lo tenías en tu agenda.",
                    "9 mensajes leídos, y nada que no supieras. Otros 2 ya los tenías en tu agenda.",
                ], "grupo: cómo se cuenta")
            igual(
                ["WhatsApp Chat - Física.zip", "_chat.txt", "Chat de WhatsApp con Lara.txt", "apuntes.zip", "foto-whatsapp.jpg"].map {
                    DelGrupo.esDelGrupo(URL(fileURLWithPath: "/x/" + $0))
                },
                [true, true, true, false, false], "grupo: se reconoce el fichero")
        }
    }
}

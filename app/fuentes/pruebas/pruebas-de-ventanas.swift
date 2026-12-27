// pruebas-de-ventanas.swift — que cada ventana quepa donde se le pide, que el menú tenga todas sus puertas, y lo que se ve fuera: widgets e iPhone.
import SwiftUI

extension Pruebas {
    /// Lo de las ventanas del 24 dic: qué nota necesita, las cajas del repaso, arrastrar en la semana, el mes y la actividad.
    static func ventanas() {
        let p = { (n: String, w: Double, x: Double?, mi: Double?) in Parte(nombre: n, peso: w, nota: x, minimo: mi) }
        var c = Calculo([p("Parcial", 50, 4, nil), p("Final", 50, nil, nil)])
        igual(c.nota(1), 6, "nota: con un 6 en el final aprueba"); igual(c.aprueba, true, "nota: y lo dice")
        c.puestas[1] = 5.9; igual([c.aprueba, c.frase == "Con 0,1 más llegas al 5"], [false, true], "nota: con un 5,9, no")
        igual(c.hace(falta: 9), nil, "nota: a un 9 ya no llega"); igual(c.ajustar(a: 9), false, "nota: y no toca nada");
        igual(c.nota(1), 5.9, "nota: se queda como estaba")
        var k = Calculo([p("Prácticas", 30, 7.9, nil), p("Trabajo", 20, nil, nil), p("Final", 50, nil, 4)])
        igual([k.nota(1), k.nota(2)], [3.2, 4], "nota: respeta el mínimo del final"); igual(k.aprueba, true, "nota: y aprueba")
        k.puestas = [1: 10, 2: 3.9]; igual([k.total > 5, k.aprueba], [true, false], "nota: sin el mínimo no aprueba aunque la media dé");
        igual(k.frase, "Final: hace falta un 4 como mínimo", "nota: y dice por qué")
        igual(Calculo([p("Todo", 100, 8, nil)]).hace(falta: 5), nil, "nota: si no queda nada, no hay nada que pedir")

        let cal = Asignatura(
            id: "calculo", nombre: "Cálculo", clases: 0, conApuntes: 0, sinApuntes: 0, vocabulario: 0, material: 0, ejercicios: 0,
            practica: 0, hojas: 0, apuntes: 0, temas: [], partes: [p("Parcial", 30, 4.4, nil), p("Examen final", 70, nil, nil)], verde: 0,
            amarillo: 0,
            rojo: 0,
            gris: 0)
        igual(
            [cal.frase(sinExamen: true), cal.frase(sinExamen: false)],
            ["Falta la nota del examen: con un 5,3, aprobada", "Te basta un 5,3 en lo que queda"],
            "nota: con el examen hecho no se le pide nada")

        let hoy = Fechas.lee("2026-12-24")!,
            cs = (0..<20).map { Tarjetita(asig: "A", pregunta: "p\($0)", respuesta: "r", esPregunta: false) }
        var j = Cajas()
        igual(j.tanda(cs, hoy), Array(0..<12), "cajas: la primera tanda, las doce primeras")
        j.contesta(cs[0], sabia: true, hoy); j.contesta(cs[1], sabia: false, hoy)
        igual(Array(j.tanda(cs, hoy).prefix(3)), [1, 2, 3], "cajas: la que falló vuelve hoy; la que sabía, no")
        let man = Fechas.lee("2026-12-25")!; igual(Array(j.tanda(cs, man).prefix(2)), [1, 0], "cajas: mañana, primero la más atrasada")
        j.contesta(cs[0], sabia: true, man);
        igual([j.de["p0"]?.toca ?? "", "\(j.sabidas)"], ["2026-12-28", "1"], "cajas: a los tres días, y ya cuenta como sabida")
        j.contesta(cs[0], sabia: false, man); igual(j.sabidas, 0, "cajas: si la falla, a la primera caja")
        for _ in 0..<9 { j.contesta(cs[0], sabia: true, man) }; igual(j.de["p0"]?.toca, "2027-01-29", "cajas: como mucho, a los 35 días")
        var cerca = Cajas(), dia = hoy, vistas: [Int] = []
        while Fechas.iso(dia) < "2027-01-03" {
            cerca.contesta(cs[0], sabia: true, dia, quedan: Fechas.dias(de: dia, a: Fechas.lee("2027-01-03")!));
            dia = Fechas.lee(cerca.de["p0"]!.toca)!; vistas.append(Fechas.cal.component(.day, from: dia))
        }
        igual(Array(vistas.prefix(4)), [25, 28, 31, 1], "cajas: con el examen el 3 de enero, vuelve hasta la víspera");
        cerca.contesta(cs[1], sabia: false, hoy, quedan: 5); igual(cerca.de["p1"]?.toca, "2026-12-24", "cajas: y la que falla, hoy mismo")
        igual(Voz.limpia("to round (redondear) / rounding"), "to round, rounding", "voz: sin lo del paréntesis")

        func ev(_ a: String, _ b: String, _ cal: String = "Universidad", _ tipo: String = "estudio", repite: Bool = false) -> Evento {
            Evento(
                J(
                    v: ["inicio": a, "fin": b, "titulo": "X", "titulo_corto": "X", "calendario": cal, "tipo": tipo, "repite": repite]
                        as [String: Any]))!
        }
        let t = Fechas.lee("2026-12-24 10:00")!, sem = (21...27).map { Fechas.lee("2026-12-\($0)")! },
            e = ev("2026-12-26 11:00", "2026-12-26 13:30")
        let cae = { (d: Int, m: Double) in
            let x = e.arrastrado(dias: d, minutos: m, semana: sem, h0: 9, h1: 21, ahora: t); return Fechas.iso(x) + " " + Fechas.hora2(x)
        }
        igual(
            [cae(1, -40), cae(-1, 7), cae(0, 0)], ["2026-12-27 10:15", "2026-12-25 11:00", "2026-12-26 11:00"],
            "arrastrar: de cuarto en cuarto de hora")
        igual(
            [cae(5, 0), cae(0, 900), cae(0, -900)], ["2026-12-27 11:00", "2026-12-26 18:30", "2026-12-26 09:00"],
            "arrastrar: sin salirse de lo que se ve")
        igual(cae(-4, 0), "2026-12-26 11:00", "arrastrar: al pasado, no")
        igual(
            [
                e.seMueve(t), ev("2026-12-26 11:00", "2026-12-26 12:00", "Clases", "clase").seMueve(t),
                ev("2026-12-26 11:00", "2026-12-26 12:00", repite: true).seMueve(t),
                ev("2027-01-12 11:00", "2027-01-12 12:00", "Universidad", "examen").seMueve(t),
                ev("2026-12-24 09:00", "2026-12-24 12:00").seMueve(t),
            ],
            [true, false, false, false, true], "arrastrar: solo lo suyo que no ha empezado, y lo de estudiar de hoy aunque haya pasado")
        let m = e.movido(a: Fechas.lee("2026-12-27 10:00")!);
        igual([Fechas.hora2(m.fin), "\(m.minutos)"], ["12:30", "150"], "arrastrar: dura lo mismo")
        let dias = VistaMes.dias(Fechas.lee("2027-01-01")!);
        igual([dias.count, Fechas.dias(de: Fechas.lee("2026-12-28")!, a: dias[0])], [35, 0], "mes: enero, de lunes a domingo")
        igual(VistaMes.dias(Fechas.lee("2027-02-01")!).count, 28, "mes: febrero de 2027 cabe justo en cuatro semanas")
        igual(
            [
                Fechas.semanas(de: Fechas.lee("2026-12-27")!, a: Fechas.lee("2026-12-28")!),
                Fechas.semanas(de: Fechas.lee("2026-12-24")!, a: Fechas.lee("2027-01-12")!),
            ], [1, 3], "mes: cuántas semanas hay hasta un día")
        igual(
            [nil, "", "1.9", "2.0", "3.0", "3.1", "10.2"].map { Novedad.esPrimera($0) }, [true, true, true, true, false, false, false],
            "lo nuevo: quien ya eligió mundo no vuelve a empezar por ahí")
        igual(ParteDeHoy.poner(ParteDeHoy.poner("", .atajos, false), .espera, false), "Te espera|Atajos", "hoy: se quitan dos tarjetas");
        igual(ParteDeHoy.poner("Te espera|Atajos|Otra", .espera, true), "Atajos", "hoy: y vuelven, sin lo que ya no existe")
        igual(
            Actividad.semanas(["2026-12-24": 2, "2026-12-21": 1, "2026-12-20": 5, "2026-01-01": 9], hoy, 3), [0, 5, 3],
            "actividad: por semanas, la de ahora al final")
    }

    /// El menú de cada mundo, en una ventana que no se enseña: están todas las puertas y cada una dice adónde va.
    /// (24 dic: salía dibujado y no dejaba ir a ninguna parte; en las fotos no se notaba. Los clics de verdad, en clics.swift.)
    @MainActor static func izquierda() {
        _ = NSApplication.shared; NSApp.setActivationPolicy(.prohibited)
        Clics.conNombres()
        let m = Modelo(), antes = m.estilo,
            v = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 800), styleMask: [.titled], backing: .buffered, defer: true)
        v.isReleasedWhenClosed = false
        v.contentView = NSHostingView(rootView: Ventana().environment(m).environment(Avisador()).environment(\.locale, Fechas.es))
        for t in Estilo.Tema.allCases {
            m.estilo = Estilo(t); v.layoutIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.25))
            igual(Set(Clics.menu(v).keys), Set(Modelo.Seccion.suyas.map(\.rawValue)), "\(t.rawValue): todas las puertas del menú")
        }
        m.estilo = antes; v.contentView = nil
    }

    /// Lo que se ve sin abrir la app: los widgets, los enlaces y lo que contesta Siri.
    static func deFuera() {
        func ev(_ a: String, _ b: String, _ que: String, _ tipo: String = "personal", todo: Bool = false) -> Evento {
            Evento(
                J(
                    v: [
                        "inicio": a, "fin": b, "titulo": que, "titulo_corto": que, "calendario": "Universidad", "tipo": tipo,
                        "todoElDia": todo,
                    ] as [String: Any]))!
        }
        let t = Fechas.lee("2026-12-24 17:31")!
        var d = Dia()
        d.eventos = [
            ev("2026-12-24", "2026-12-24", "Nochebuena", "festivo", todo: true), ev("2026-12-24 11:45", "2026-12-24 13:45", "Clase"),
            ev("2026-12-24 16:30", "2026-12-24 18:00", "Química, bloque 1", "estudio"),
            ev("2026-12-24 21:00", "2026-12-24 23:30", "Cena"), ev("2026-12-25 11:30", "2026-12-25 12:45", "Repaso", "estudio"),
            ev("2026-12-25 17:00", "2026-12-25 18:00", "Cine"),
        ]
        let q = d.quedan(t, 5)
        igual(q.map(\.titulo), ["Hoy", "Mañana"], "widget: hoy y mañana");
        igual(q.map { $0.evs.map(\.titulo) }, [["Nochebuena", "Cena"], ["Repaso", "Cine"]], "widget: lo de ahora no se repite")
        igual(d.quedan(t, 2).map { $0.evs.count }, [2], "widget: no se pasa de sitio");
        igual(Dia().quedan(t, 5).count, 0, "widget: sin nada, nada")
        let ms = d.momentos(t)
        igual(ms.first, t, "widget: empieza ya");
        igual(ms.contains(Fechas.lee("2026-12-24 18:00")!), true, "widget: cambia justo al acabar algo");
        igual(ms.contains(Fechas.lee("2026-12-25 00:00")!), true, "widget: y a medianoche")
        igual(ms, ms.sorted(), "widget: por orden"); igual(Set(ms).count, ms.count, "widget: sin repetir")
        igual(Dicho.ahora(d, t), "Ahora: Química, bloque 1. Hasta las 18:00. Después: Cena, a las 21:00.", "Siri: qué toca");
        igual(Dicho.examenes(d, t), "No tienes ningún examen a la vista.", "Siri: sin exámenes")
        d.plazos = ["Examen final de Química", "Examen práctico de guitarra en Soria", "EXAMEN de Física"].map {
            Plazo(J(v: ["titulo": $0, "fecha": "2027-01-12", "examen": true] as [String: Any]), uni: true)
        }.compactMap { $0 }
        igual(d.plazos.map(Dia.corto), ["Química", "Guitarra en Soria", "Física"], "widget: el nombre corto del examen")
        igual(Dicho.examenes(d, t).hasPrefix("Química: en 19 días."), true, "Siri: cuánto falta")
        // 25 dic: los widgets dicen lo importante primero, y el nombre no se corta
        let dos = { (x: String) -> [String] in
            let e = ev("2026-12-25 10:00", "2026-12-25 11:00", x).enDos; return [e.nombre, e.parte]
        }
        igual(
            [dos("Programación, bloque 1"), dos("Cena, con Ada"), dos("Física, repaso final")],
            [["Programación", "Bloque 1"], ["Cena, con Ada", ""], ["Física", "Repaso final"]], "widget: el nombre y la parte")
        let r1 = d.resumen(t, papel: 0), r2 = d.resumen(Fechas.lee("2026-12-24 18:30")!, papel: 90)
        igual([r1.arriba, r1.titulo, r1.detalle], ["Ahora", "Química", "Bloque 1, hasta las 18:00"], "widget: lo de ahora");
        igual(((r1.avance ?? 0) * 100).rounded(), 68, "widget: y por dónde va")
        igual([r2.arriba, r2.titulo], ["A las 21:00", "Cena"], "widget: lo siguiente");
        igual(r2.avance == nil, true, "widget: sin barra si no ha empezado")
        igual(d.preparado("") == nil, true, "widget: sin plan, sin barra");
        igual(Texto.limpio("el `for`, **ya**"), "el for, ya", "sin marcas de texto")
        igual(Estilo(J(v: Estilo(.papel, "Vino").json as [String: Any])), Estilo(.papel, "Vino"), "estilo: se guarda y se lee");
        igual(
            ["Osos", "Aurora", "Lofi", "Retro", "Cuaderno", "Serio", "Revista", "Terminal"].map {
                Estilo(J(v: ["tema": $0, "tinte": "Azul"])).id
            },
            [
                Estilo(), Estilo(), Estilo(.ciudad), Estilo(.ciudad), Estilo(.papel), Estilo(.papel), Estilo(.periodico, "Azul"),
                Estilo(.consola),
            ].map(\.id),
            "estilo: quien tenía uno de los de antes, el que más se le parece, con su color si lo hay")
        igual(
            Estilo.Tema.allCases.filter { FichaDelMundo.de[$0] == nil || $0.ficha.variantes.count < 2 || $0.ficha.tipos["otro"] == nil },
            [], "estilo: todos completos")
        igual(
            ["2026-12-25 17:40", "2026-12-25 18:10", "2026-06-21 21:30", "2026-06-21 21:55", "2026-06-21 06:50", "2026-12-25 07:50"].map {
                Estilo.noche(Fechas.lee($0)!)
            },
            [false, true, false, true, false, true], "estilo: en invierno anochece antes")
        igual(
            Semana(J(v: ["eventos": ["error": "sin permiso"], "plazos": []] as [String: Any])).sinCalendario, true,
            "sin permiso de Calendario se dice")
        igual(Semana(J(v: ["eventos": [], "plazos": []] as [String: Any])).sinCalendario, false, "una semana vacía es una semana vacía")
        igual(Estilo(J(v: ["tema": "Marciano", "tinte": 3] as [String: Any])), Estilo(), "estilo: si no se entiende, el de siempre")
        #if os(macOS)
            // A una hora fija del mundo: con la de cada sitio, en México la prueba fallaba y la app no se instalaba (25 dic)
            let luna = { (s: String) in
                (Luna.fase(ISO8601DateFormatter().date(from: s.replacingOccurrences(of: " ", with: "T") + ":00Z")!) * 100).rounded()
            }
            igual(
                [
                    abs(luna("2026-12-24 02:00") - 50) <= 2, abs(luna("2026-08-29 06:00") - 50) <= 4,
                    luna("2026-08-12 19:00") <= 3 || luna("2026-08-12 19:00") >= 97,
                ], [true, true, true], "oficina: la luna de verdad")
            let esc = Vida()
            igual(
                [
                    esc.fiesta("x", trabaja: false, t: 1) == nil, esc.fiesta("x", trabaja: true, t: 2) == nil,
                    esc.fiesta("x", trabaja: false, t: 5) == 0, esc.fiesta("x", trabaja: false, t: 6) == 1,
                ], [true, true, true, true], "oficina: papelitos al acabar, no antes")
        #endif
        let m = Modelo(), va = { (s: String) in m.abrir(URL(string: s)!) }
        igual(
            [va("ursaos://semana"), m.seccion == .semana, va("ursaos://UNI"), m.seccion == .uni], [true, true, true, true],
            "enlaces: a cada parte")
        igual(
            [va("ursaos://borrar"), va("https://semana"), va("ursaos:semana"), m.seccion == .uni], [false, false, false, true],
            "enlaces: lo que no conoce, nada")
        igual([va("ursaos://estudiar"), m.rincon, m.reloj == nil], [true, true, true], "enlaces: a estudiar, sin poner el reloj solo")
        igual([va("ursaos://hoy"), m.rincon], [true, false], "enlaces: y vuelta")
        var otro = d; let h = Modelo.huella(d, 0, t)
        otro.estudiado = 3; igual(Modelo.huella(otro, 0, t.addingTimeInterval(600)), h, "widgets: por tres minutos no se molestan");
        otro.eventos.removeLast(); igual(Modelo.huella(otro, 0, t) == h, false, "widgets: si cambia el día, sí")
    }
}

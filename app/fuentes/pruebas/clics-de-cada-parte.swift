// clics-de-cada-parte.swift — sin panel: cada parte de la app, sus botones y lo que hace cada uno.
import SwiftUI

extension Clics {
    /// Lo primero que se ve tras una mejora grande: se elige mundo ahí mismo, sin que se cierre, y al quedarse con uno ya no vuelve a salir.
    /// En la ventana más pequeña, el botón también se ve (el 25 dic se quedaba fuera).
    static func conNuevo(_ m: Modelo) {
        UserDefaults.standard.set("", forKey: "novedadesVistas")
        let v = deVerdad(m), de = m.estilo
        v.setContentSize(CGSize(width: 640, height: 480))
        igual(hasta(5) { m.ventanita == .mundos && hay(v, "Mundo Papel") }, true, "a quien llega le salen solos los mundos"); espera(0.5);
        foto(v, "nuevo")
        for t in [Estilo.Tema.consola, .papel] {
            pulsa(v, "Mundo \(t.rawValue)")
            igual(hasta(5) { m.estilo.tema == t && hay(v, "Me quedo en \(t.rawValue)") }, true, "y se cambia a \(t.rawValue) ahí mismo")
            espera(0.6); foto(v, "nuevo-\(t)")
        }
        pulsa(v, "Me quedo en Papel");
        igual(hasta(3) { m.ventanita == nil && !hay(v, "Mundo Papel") }, true, "se cierra al quedarse con uno")
        igual(UserDefaults.standard.string(forKey: "novedadesVistas"), Novedad.version, "sin volver a salir")
        // Quien ya tenía el suyo ve lo nuevo, con los mundos a un clic
        v.setContentSize(CGSize(width: 1180, height: 860)); espera(0.4)
        for t in Estilo.Tema.allCases {
            m.ventanita = .nuevo
            igual(
                hasta(3) { hay(v, "Modo mesa") && hay(v, "Los siete mundos") && !hay(v, "Mundo Papel") }, true,
                "\(t.rawValue): sale lo nuevo")
            espera(0.4); pulsa(v, "Los siete mundos"); _ = hasta(3) { hay(v, "Mundo \(t.rawValue)") }; espera(0.4)
            pulsa(v, "Mundo \(t.rawValue)"); _ = hasta(5) { hay(v, "Me quedo en \(t.rawValue)") }; espera(0.6); foto(v, "nuevo-grande-\(t)")
            igual(
                hay(v, "Poner tus fotos") || hay(v, "Añadir fotos"), t == .carrete,
                "\(t.rawValue): las fotos se ponen ahí mismo, y solo en Carrete")
            pulsa(v, "Me quedo en \(t.rawValue)")
            igual(hasta(3) { m.ventanita == nil && m.estilo.tema == t }, true, "y con \(t.rawValue), igual")
        }
        m.ponerEstilo(Estilo(.papel)); m.ventanita = .nuevo; _ = hasta(3) { hay(v, "Un mundo con tus fotos") }; espera(0.4);
        pulsa(v, "Un mundo con tus fotos")
        igual(hasta(3) { hay(v, "Mundo Carrete") } && m.estilo.tema == .papel, true, "las fotos llevan a los mundos, sin cambiar nada")
        pulsa(v, "‹ Lo nuevo"); igual(hasta(3) { hay(v, "Modo mesa") }, true, "y se vuelve")
        for (n, si) in [
            ("Buscar en tus apuntes", { m.seccion == .uni && m.duda != nil }),
            ("El WhatsApp de clase", { m.seccion == .uni && m.grupo.explicando }),
            ("Cuánto te queda de Claude", { m.seccion == .claude }),
        ] as [(String, () -> Bool)] {
            m.duda = nil; m.ventanita = .nuevo; _ = hasta(3) { hay(v, n) }; espera(0.4); pulsa(v, n)
            igual(hasta(4) { m.ventanita == nil && si() }, true, "«\(n)» lleva a su sitio")
            if m.grupo.explicando {
                let sitio = { boton(v, "Elegir el chat")?.sitio ?? .zero }
                igual(
                    hasta(3) { v.frame.contains(CGPoint(x: sitio().midX, y: sitio().midY)) }, true,
                    "y la tarjeta queda a la vista (\(sitio()), \(v.frame))")
            }
            foto(v, "nuevo-lleva-\(n.split(separator: " ").last!)"); m.grupo.explicando = false
        }
        m.ponerEstilo(de); v.orderOut(nil)
    }
    /// Cada parte: que haya botones, que todos digan qué son, que se puedan pulsar y que quepan.
    static func sinPanel(_ m: Modelo, _ v: NSWindow) {
        for s in Modelo.Seccion.allCases {
            m.seccion = s; espera(0.6)
            let b = botones(v)
            igual(b.count > (s == .oficina && m.mesas.isEmpty ? 1 : 2), true, "\(s.rawValue): hay botones (\(b.count))")
            let mudos = b.filter { $0.nombre.isEmpty }
            igual(mudos.count, 0, "\(s.rawValue): todos dicen qué son (\(mudos.map { "\($0.rol) \($0.sitio)" }))")
            foto(v, "\(s)")
            if CommandLine.arguments.contains("--lista") {
                print("\(s.rawValue): \(b.map { "\($0.nombre)\($0.vale ? "" : " (apagado)")" })")
            }
        }
        quieto(m, v)
        // Los apuntes: cada clase con su botón, y el resto al pedirlo
        m.clases = ["lista", "grabada", "nada", "dudosa", "apuntes"].enumerated().compactMap { i, e in
            ClaseHecha(J(v: ["id": "2026-12-1\(i)-x", "asig": "x", "nombre": "Clase \(i)", "inicio": "2026-12-1\(i) 09:00", "estado": e]))
        }
        m.asignatura = nil; m.seccion = .uni; espera(0.6)
        igual(
            [hay("Hacer los apuntes: Clase 0"), hay("Preparar: Clase 1"), hay("Es de esta: Clase 3")], [true, true, false],
            "apuntes: cada una, lo suyo, y solo tres")
        pulsa(v, "Ver las demás");
        igual([hay("Es de esta: Clase 3"), hay("Clase 4")], [true, false], "apuntes: y las demás, sin las hechas"); foto(v, "apuntes")
        igual(botones(v).contains { $0.nombre == "Dejar que mire" }, false, "apuntes: si el panel llega a las grabaciones, no pide nada")
        m.miraLaApp = true; espera(0.4);
        igual(botones(v).contains { $0.nombre == "Dejar que mire" }, true, "apuntes: si no llega, lo pide con un botón");
        foto(v, "apuntes-permiso")
        m.miraNotas = true; espera(0.4); igual(botones(v).contains { $0.nombre == "Dejar que mire" }, false, "apuntes: y una vez vale");
        m.miraLaApp = false; m.miraNotas = false; m.clases = []
        // El menú: cada puerta abre lo suyo
        var van: [Modelo.Seccion] = []
        for x in Modelo.Seccion.suyas.reversed() { if let r = menu(v)[x.rawValue] { clic(v, r) }; van.append(m.seccion) }
        igual(van, Modelo.Seccion.suyas.reversed(), "el menú: cada clic abre lo suyo")
        func hay(_ n: String) -> Bool { boton(v, n) != nil }
        func ve(_ s: Modelo.Seccion) { m.seccion = s; espera(0.5) }
        for k in ["masAtajos", "porDentro", "caminoEntero"] { UserDefaults.standard.set(false, forKey: k) }
        UserDefaults.standard.removeObject(forKey: "baraja")
        ve(.hoy)
        pulsa(v, "Más atajos"); igual(hay("Menos atajos"), true, "Hoy: «Más atajos» los abre")
        pulsa(v, "Buscar"); igual(m.buscando, true, "Hoy: «Buscar» abre el buscador"); m.buscando = false; espera(0.3)
        pulsa(v, "En papel"); igual(m.rincon, true, "Hoy: «En papel» abre el rincón"); pulsa(v, "Cerrar");
        igual(m.rincon, false, "y se cierra con la ✕")
        igual(hay("Organizador"), true, "Hoy: están todas"); let antes = botones(v).count
        UserDefaults.standard.set("Atajos|Abrir Claude en…|Entrada", forKey: "hoySin"); espera(0.5);
        igual(botones(v).count < antes - 8, true, "Hoy: sin las que se quitan en Ajustes"); UserDefaults.standard.set("", forKey: "hoySin")
        ve(.plazos)
        if hay("Más adelante") { pulsa(v, "Más adelante"); igual(m.verLejos, true, "Plazos: se abre lo de más adelante") }
        ve(.uni)
        if hay("Verlo entero") { pulsa(v, "Verlo entero"); igual(hay("Verlo entero"), false, "Uni: el camino entero") }
        ve(.repaso)
        if let t = m.dia.tarjetas.first {
            pulsa(v, "Tarjeta: \(t.pregunta)");
            igual(boton(v, "Lo sabía")?.vale, true, "Repaso: la tarjeta se gira y deja contestar")
            pulsa(v, "Lo sabía"); igual(boton(v, "Lo sabía")?.vale, false, "y pasa a la siguiente")
        }
        // Una asignatura en grande, y su nota
        if let a = m.dia.asignaturas.first(where: { !Calculo($0.partes).quedan.isEmpty && Calculo($0.partes).hace(falta: 7) != nil }) {
            ve(.uni); pulsa(v, "\(a.nombre): "); igual(m.asignatura, a.id, "Uni: al pulsar \(a.nombre) se abre"); espera(0.4)
            var q = Calculo(a.partes); q.ajustar(a: 7); pulsa(v, "Para un 7")
            let ve = botones(v).filter { $0.rol == "AXSlider" }; igual(ve.count, q.quedan.count, "con una barra por cada nota que queda");
            foto(v, "asignatura")
            igual(cosas(v.contentView!).contains { $0.nombre.hasPrefix(q.frase) }, true, "y «Para un 7» las coloca (\(q.frase))")
            pulsa(v, "Uni"); igual(m.asignatura, nil, "y se vuelve con «Uni»")
        }
        // La oficina: cada habitación es un botón que se puede pulsar, y el quiosco también
        m.mesas = [
            ("organizador", "libre", "recepcion"), ("universidad", "trabaja", "biblioteca"), ("coche", "espera", "garaje"),
            ("mente", "privada", "salon"),
        ].map {
            Mesa(
                J(v: [
                    "nombre": $0.0, "carpeta": $0.0, "estado": $0.1, "sala": $0.2, "pide": $0.1 == "espera" ? "Los milímetros" : "",
                    "para": "lo suyo", "cuando": "2026-12-24 09:00", "id": $0.1 == "trabaja" ? "local_6" : "",
                    "titulo": $0.1 == "trabaja" ? "Los ejercicios de hoy" : "",
                    "preguntas": $0.1 == "trabaja" ? [["id": "local_7", "pide": "¿Sigue en pie el examen?", "titulo": "El calendario"]] : [],
                ]))
        }
        m.hechoHoy = [
            Hecho(J(v: ["id": "", "area": "universidad", "titulo": "Archivada"])),
            Hecho(J(v: ["id": "local_1", "area": "coche", "titulo": "Se puede abrir"])),
        ]
        m.dia.noticias = [Noticia(J(v: ["titulo": "Un titular", "url": "https://a.es/1", "fuente": "Xataka"]))!]
        ve(.oficina)
        for x in m.mesas.map(\.letrero) + ["Noticias"] {
            igual(botones(v).first { $0.nombre.hasPrefix(x + ":") }?.vale, true, "la oficina: se puede entrar en \(x)")
        }
        igual(
            [botones(v).first { $0.nombre.contains("Archivada") }?.vale, botones(v).first { $0.nombre.contains("Se puede abrir") }?.vale],
            [false, true], "el tablón: lo archivado no se abre")
        igual(
            ["¿Sigue en pie el examen?", "Los ejercicios de hoy", "Los milímetros"].map { q in botones(v).contains { $0.nombre.contains(q) } },
            [true, true, true], "el tablón: la pregunta sale aunque en esa habitación se esté trabajando")
        foto(v, "oficina-pregunta")
        pulsa(v, "Universidad:"); espera(0.5)
        let ficha = NSApp.windows.filter { $0 !== v && $0.isVisible }.flatMap { cosas($0.contentView!) }.map(\.nombre)
        igual(
            ["Contestarle ›", "Seguir donde lo dejasteis ›"].map { q in ficha.contains { $0.hasPrefix(q) } }, [true, true],
            "su ficha: contestar a una y seguir con la otra")
        // Con muchas habitaciones y la ventana estrecha, el letrero se queda con la pregunta y deja sitio al nombre
        if ProcessInfo.processInfo.environment["URSA_CLICS_FOTOS"] != nil {
            let antes = v.frame.size, suyas = m.mesas
            m.mesas = (0..<9).map { i in
                Mesa(
                    J(v: [
                        "nombre": "sala \(i)", "letrero": i == 1 ? "Ordenadores antiguos" : "Sala \(i)", "estado": i % 3 == 1 ? "trabaja" : "libre",
                        "sala": Sala.allCases[i].rawValue, "cuando": "2026-12-24 09:00",
                        "preguntas": i % 3 == 1 ? (0...(i % 2)).map { ["id": "local_\($0)", "pide": "¿Sigue en pie el examen?"] } : [],
                    ]))
            }
            for ancho in [640.0, 900] { v.setContentSize(CGSize(width: ancho, height: 1300)); espera(0.6); foto(v, "oficina-\(Int(ancho))") }
            m.mesas = suyas; v.setContentSize(antes); espera(0.4)
        }
        m.mesas = []; m.hechoHoy = []; m.leer()
        ve(.proyectos); if hay("Ver las") { pulsa(v, "Ver las"); igual(hay("Ver menos"), true, "Proyectos: todas las ideas") }
        ve(.avisos)
        igual(
            [dice(v, "El grupo B pasa al aula 5"), dice(v, "Lo último")], [true, !m.avisos.isEmpty],
            "Avisos: el correo de hoy, y ningún título sin nada debajo")
        pulsa(v, "Cómo va UrsaOS por dentro");
        igual(UserDefaults.standard.bool(forKey: "porDentro"), true, "Avisos: cómo va por dentro")
        ve(.plazos); pulsa(v, "Lo demás"); igual(UserDefaults.standard.string(forKey: "quePlazos"), "Lo demás", "Plazos: el filtro");
        UserDefaults.standard.set("Todo", forKey: "quePlazos")
        m.ventanita = .atajos; igual(hasta(3) { v.attachedSheet?.contentView != nil }, true, "salen los atajos"); espera(0.6)
        if let h = v.attachedSheet {
            foto(h, "atajos"); igual(cosas(h.contentView!).contains { $0.nombre == "Cerrar" }, true, "con su «Cerrar»")
        }
        m.ventanita = nil; _ = hasta(3) { v.attachedSheet == nil }
        // En la ventana más pequeña cabe todo: si algo pide más ancho, la ventana crece (y en la de verdad se cortaría)
        UserDefaults.standard.set(true, forKey: "caminoEntero")
        for s in Modelo.Seccion.allCases {
            m.seccion = s; v.setContentSize(CGSize(width: 640, height: 2300)); espera(0.45)
            igual(Int(v.frame.width), 640, "\(s.rawValue) cabe en la ventana más pequeña"); foto(v, "estrecho-\(s)")
        }
        UserDefaults.standard.set(false, forKey: "caminoEntero"); v.setContentSize(CGSize(width: 1180, height: 2300)); espera(0.4)
    }
}

// pruebas-del-cartero.swift — lo que va y viene del iPhone por iCloud: los sobres cifrados, y el cartero contestando de verdad en una copia.
import CryptoKit
import SwiftUI

extension Pruebas {
    /// Lo del 25 de diciembre: las hojas, el cierre, el inglés, las estrellas y la IA del Mac.
    static func loDelDia25() {
        let h = HojaDeTema(
            J(v: [
                "fichero": "tema-1.md", "num": "1", "tema": "Ondas",
                "partes": [
                    [
                        "titulo": "En una hoja",
                        "bloques": [
                            ["t": "texto", "x": "Suma de ondas"],
                            [
                                "t": "tabla", "cab": ["#", "Fórmula", "Qué dice"], "filas": [["1", "Δ", "camino"], ["2", "λ", "onda"]],
                                "pre": 1,
                                "tapa": [2],
                            ],
                            ["t": "tabla", "cab": ["Día", "Hora"], "filas": [["lunes", "9"]], "tapa": []],
                            ["t": "codigo", "x": "print(1)"],
                            ["t": "punto", "x": "a: b", "q": "a", "a": "b"], ["t": "punto", "x": "suelto"], ["t": "raro", "x": "?"],
                        ],
                    ]
                ],
            ]))
        igual(h.tapas, ["0.1.0", "0.1.1", "0.3.0", "0.4.0"], "hojas: se tapa lo que contesta, y nada más")
        igual(h.partes[0].trozos.count, 6, "hojas: un trozo que no conoce se salta")
        let t = Fechas.lee("2026-12-25 10:00")!, d = ["optica/a": "2026-12-25", "optica/b": "2026-12-24", "optica/c": "2026-12-01"]
        igual(
            ["a", "b", "c", "x"].map { Salidas.cuando("optica", $0, t, d) }, ["hoy", "ayer", nil, nil],
            "hojas: cuándo le salió, y a las tres semanas ya no cuenta")
        igual(
            [("09:45", 15), ("00:00", -15), ("23:45", 15), ("nada", 15)].map { LoDelCierre.corre($0.0, $0.1) },
            ["10:00", "00:00", "23:45", "09:00"],
            "cierre: la hora no se sale del día")
        var c = LoDelCierre(
            J(v: [
                "manana": "2026-12-26", "levantarse": "09:30", "de": "borrador",
                "lista": [
                    ["titulo": "A", "tipo": "estudio", "accion": ["accion": "estudiar", "asig": "optica"]],
                    ["titulo": "B", "tipo": "colocar"],
                ],
            ]))!
        c.sube(c.lista[1]); c.sube(c.lista[0]); c.lista.append(.init(nueva: "C"))
        let g = J(v: c.paraGuardar("bien"))
        igual(g["lista"].l.map { $0["titulo"].s }, ["B", "A", "C"], "cierre: el orden que deja es el que guarda")
        igual(g["lista"].l[1]["accion"]["asig"].s, "optica", "cierre: cada cosa vuelve con su botón")
        igual(LoDelCierre(J(v: ["error": "x"])) == nil, true, "cierre: sin día, nada")
        let p = [CGPoint(x: 0, y: 0), CGPoint(x: 0.9, y: 0), CGPoint(x: 0.1, y: 0), CGPoint(x: 0.5, y: 0)]
        igual(Cielo.une(p).map { "\($0.0)\($0.1)" }, ["02", "23", "31"], "estrellas: cada una con la más cercana")
        igual([Cielo.une([]).count, Cielo.une([.zero]).count], [0, 0], "estrellas: una sola no se une a nada")
        let suyas = { (n: Int) in (0..<n).map { ["id": "e\($0)", "nombre": "N", "tipo": "sabe", "palabras": 50] as [String: Any] } }
        let todo = Cielo(
            J(v: [
                "grupos": (0..<12).map {
                    ["nombre": "G\($0)", "estrellas": suyas(40).map { $0.merging(["id": "\($0["id"]!)-\(UUID())"]) { _, b in b } }]
                },
                "hilos": [["no", "está"]],
            ]))
        igual(
            todo.estrellas.allSatisfy { (0...1).contains($0.sitio.x) && (0...1).contains($0.sitio.y) }, true,
            "estrellas: ninguna se sale del cielo")
        igual([todo.grupos.count, todo.dibujo.count, todo.hilos.count], [12, 12 * 39, 0], "estrellas: un hilo a ninguna parte se salta")
        var dia = Dia()
        dia.cosas = [Cosa(J(v: ["titulo": "Lo suyo", "de_mente": true])), Cosa(J(v: ["titulo": "Estudiar"]))].compactMap { $0 }
        let dato = IALocal.datos(dia, t)
        igual(
            [dato.contains("Lo suyo"), dato.contains("Estudiar"), dato.contains("nada con hora")], [false, true, true],
            "IA del Mac: lo privado no se le cuenta")
    }
    static func clasesHechas() {
        func c(_ e: String, _ mas: [String: Any] = [:]) -> ClaseHecha {
            ClaseHecha(
                J(
                    v: ["id": "2026-12-10-optica", "asig": "optica", "nombre": "Óptica", "inicio": "2026-12-10 09:00", "estado": e].merging(
                        mas
                    ) { _, b in b }))!
        }
        igual(c("grabada", ["min": 90, "fotos": 2]).frase, "Grabada, 1 h 30 · 2 fotos", "apuntes: qué hay de una clase")
        igual(c("grabada").paso, .preparar("Preparar", esEsta: false), "apuntes: con audio, se prepara")
        igual(c("dudosa").paso, .preparar("Es de esta", esEsta: true), "apuntes: si no se sabe de cuál es, lo dice él")
        igual(
            [c("lista").paso, c("sin-audio").paso], [.claude("Hacer los apuntes"), .claude("Hacer los apuntes")], "apuntes: y luego, Claude"
        )
        igual([c("haciendo").paso, c("apuntes").paso], [nil, nil], "apuntes: mientras tanto, nada que pulsar")
        igual(c("sin-audio", ["hojas": 1]).frase, "Sin audio · 1 cuaderno", "apuntes: también sin audio")
        igual(
            ClaseHecha(J(v: ["id": "x", "inicio": "2026-12-10 09:00", "estado": "otra cosa"])), nil,
            "apuntes: un estado que no conoce se salta")
        let ip = AppDelIPhone.de(J(v: ["aparato": "iPhone de Ada", "caduca": "2026-12-31 20:00"])), dia = { Fechas.lee($0)! }
        igual(
            [ip?.urge(dia("2026-12-28 10:00")), ip?.urge(dia("2026-12-30 20:00")), ip?.urge(dia("2027-01-02 10:00"))], [false, true, true],
            "iPhone: avisa el día antes de caducar");
        igual(AppDelIPhone.de(J(v: nil)), nil, "iPhone: sin app, nada")
        igual(
            [
                "20261210 141504-94720A8E.qta", "20261210 141504.m4a", "../20261210 141504.qta", "20261210 141504-x/../y.qta",
                "CloudRecordings.db",
            ].map(NotasDeVoz.esSuya), [true, true, false, false, false], "notas de voz: solo grabaciones")
        igual(ClaseHecha.recien([c("haciendo")], [c("lista")]).count, 1, "apuntes: avisa al acabar");
        igual(ClaseHecha.recien([c("lista")], [c("lista")]).count, 0, "apuntes: una vez");
        igual(ClaseHecha.recien([], [c("lista")]).count, 0, "apuntes: y no al abrir la app")
    }
    static func sobres() {
        let k = SymmetricKey(size: .bits256), d = Data(String(repeating: "hola, Ada. ", count: 400).utf8)
        let s = try! Sobre.cerrar(d, k, para: "estado")
        igual(try? Sobre.abrir(s, k, para: "estado"), d, "sobres: se abre igual que se cerró");
        igual(s.count < d.count / 4, true, "sobres: encogido")
        igual(try? Sobre.abrir(s, k, para: "carta X"), nil, "sobres: con otro nombre no vale");
        igual(try? Sobre.abrir(s, SymmetricKey(size: .bits256), para: "estado"), nil, "sobres: ni con otra clave")
        var roto = s; roto[roto.count / 2] ^= 1; igual(try? Sobre.abrir(roto, k, para: "estado"), nil, "sobres: ni tocado")
        igual(
            [Data(), Data([0]), Data(count: 40)].map { (try? Sobre.abrir($0, k, para: "estado")) == nil }, [true, true, true],
            "sobres: ni basura")
        igual(try? Sobre.abrir(Sobre.cerrar(Data([7]), k, para: "a"), k, para: "a"), Data([7]), "sobres: uno pequeño, sin encoger")
        igual(Sobre.clave(Sobre.texto(k)), k, "sobres: la clave va y vuelve en el código");
        igual(
            [Sobre.clave(""), Sobre.clave("abc"), Sobre.clave(Sobre.texto(k) + "AAAA")], [nil, nil, nil], "sobres: una clave mala no vale")
        let t = Date(), c = Carta(ruta: "/api/captura", cuerpo: ["texto": "x"], cuando: t), v = Carta(c.datos)
        igual([v?.id, v?.ruta, v?.cuerpo?["texto"] as? String], [c.id, "/api/captura", "x"], "cartas: ida y vuelta")
        igual(c.pega(t, []), nil, "cartas: esta se hace"); igual(c.pega(t, [c.id]), .repetida, "cartas: una sola vez");
        igual(c.pega(t.addingTimeInterval(86400), []), nil, "cartas: lo apuntado espera al Mac")
        igual(
            Carta(ruta: "/api/cambio", cuerpo: [:], cuando: t).pega(t.addingTimeInterval(86400), []), .vieja, "cartas: un «Sí» de ayer, no");
        igual(c.pega(t.addingTimeInterval(-3600), []), .vieja, "cartas: ni una del futuro")
        igual(
            ["hecho", "bloque", "captura", "test-hecho", "hecho-deshacer", "cambio", "preguntar"].filter {
                Carta(ruta: "/api/" + $0, cuerpo: [:], cuando: t).pega(t.addingTimeInterval(3 * 86400), []) == nil
            }, ["hecho", "bloque", "captura", "test-hecho"], "cartas: un ✓ espera a que se abra el Mac; un «Sí», no")
        igual(
            ["/api/abrir-fichero?x", "/api/buscar?q=a", "/api/app", "/clave", "/api/captura/../abrir-fichero"].map {
                Carta(ruta: $0, cuerpo: nil).pega(Date(), [])
            }, Array(repeating: .noSePuede, count: 5), "cartas: lo que no está en la lista, no")
        igual(
            [
                "estado.sobre", "../x.sobre", "Mis cosas.pdf", UUID().uuidString + ".sobre", UUID().uuidString + ".adjunto",
                UUID().uuidString + ".pdf",
            ].map(Apartado.esMia), [false, false, false, true, true, false], "cartas: solo borra las suyas")
        let hecho = Date(timeIntervalSince1970: 1_000), sem = "/api/semana?lunes=2026-12-28",
            hojas = "/api/baraja?asig=artes-y-letras&de=hojas"
        let a = Adelanto(
            try! JSONSerialization.data(withJSONObject: ["hecho": 1_000, "rutas": [sem: ["lunes": "2026-12-28"], hojas: ["asig": "x"]]]))!
        igual(a.para(sem, tras: nil)?["lunes"].s, "2026-12-28", "adelantado: la semana ya está, sin pedirla")
        igual(
            a.para("/api/baraja?asig=artes%2Dy%2Dletras&de=hojas", tras: nil)?["asig"].s, "x",
            "adelantado: aunque la dirección vaya escrita de otra forma")
        igual(a.para("/api/semana?lunes=2030-01-07", tras: nil) == nil, true, "adelantado: lo que no está, se pide")
        igual(
            [hecho.addingTimeInterval(-1), hecho, hecho.addingTimeInterval(1), .distantFuture].map { a.para(sem, tras: $0) != nil },
            [true, false, false, false], "adelantado: tras cambiar algo desde el iPhone, lo de antes no vale")
        igual([Data(), Data("{}".utf8), Data("[1]".utf8)].map { Adelanto($0) == nil }, [true, true, true], "adelantado: ni basura")
    }
}

/// El cartero del Mac, con una carpeta de mentira y un panel de prueba delante (URSA_CARTERO, URSA_APP_RAIZ y URSA_APP_PANEL). Aquí hacemos de iPhone.
@MainActor enum PruebasDelCartero {
    static func todas() -> Int32 {
        let e = ProcessInfo.processInfo.environment
        guard let r = e["URSA_CARTERO"], e["URSA_APP_RAIZ"] != nil, e["URSA_APP_PANEL"] != nil else { print("solo en una copia"); return 2 }
        // --sigue SEGUNDOS: enciende el cartero y se queda contestando, para probarlo con la app de iPhone en el simulador
        if let i = CommandLine.arguments.firstIndex(of: "--sigue") {
            let c = Cartero(); c.arrancar(); if !c.activo { c.encender() }
            print(c.enlace ?? c.fallo); fflush(stdout);
            RunLoop.main.run(until: Date().addingTimeInterval(Double(CommandLine.arguments[i + 1]) ?? 60)); return 0
        }
        var bien = 0, mal = 0
        func igual<T: Equatable>(_ a: T, _ b: T, _ que: String) {
            if a == b { bien += 1 } else { mal += 1; print("✗ \(que): \(a) ≠ \(b)") }
        }
        func hasta(_ s: Double, _ x: () -> Bool) -> Bool {
            let f = Date().addingTimeInterval(s);
            while Date() < f { if x() { return true }; RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }; return x()
        }
        let c = Cartero(), a = Apartado(raiz: URL(fileURLWithPath: r))
        igual(c.activo, false, "nace apagado"); c.encender(); igual([c.activo, c.fallo.isEmpty], [true, true], "se enciende")
        let k = Sobre.clave(String(c.enlace!.split(separator: "=")[1]))!
        igual(
            ((try? FileManager.default.attributesOfItem(atPath: Rutas.ursa + "/estado/cartero.json"))?[.posixPermissions] as? Int), 0o600,
            "la clave, solo para él")
        let sinPanel = CommandLine.arguments.contains("--sin-panel")
        igual(sinPanel || hasta(20) { a.lee("estado.sobre") != nil }, true, "manda el estado")
        let j = J(
            v: a.lee("estado.sobre").flatMap { try? Sobre.abrir($0, k, para: "estado") }.flatMap {
                try? JSONSerialization.jsonObject(with: $0)
            })
        if !sinPanel {
            igual(
                [j["estado"]["generado"].hay, j["mandado"].hay, j["estado"]["promesas"].hay, j["estado"]["diario"].hay],
                [true, true, false, false], "con lo de hoy, y sin lo privado")
        }
        func adelanto() -> Adelanto? {
            a.lee("adelanto.sobre").flatMap { try? Sobre.abrir($0, k, para: "adelanto") }.flatMap(Adelanto.init)
        }
        let esta = Fechas.iso(
            Calendar(identifier: .iso8601).dateInterval(of: .weekOfYear, for: Date())!.start.addingTimeInterval(7.5 * 86400))
        if !sinPanel {
            igual(hasta(30) { adelanto() != nil }, true, "manda lo adelantado")
            igual(adelanto()?.para("/api/semana?lunes=" + esta, tras: nil)?["eventos"].hay, true, "con la semana que viene dentro")
        }
        func manda(_ x: Carta, _ clave: SymmetricKey? = nil, adjunto: Data? = nil) {
            if let adjunto { try! a.escribe(Sobre.cerrar(adjunto, k, para: "adjunto " + x.id), "para-el-mac/\(x.id).adjunto") }
            try! a.escribe(Sobre.cerrar(x.datos, clave ?? k, para: "carta " + x.id), "para-el-mac/\(x.id).sobre")
        }
        func llega(_ x: Carta, _ s: Double = 20) -> J? {
            var d: Data?;
            _ = hasta(s) {
                d = a.lee("para-el-iphone/\(x.id).sobre"); return d != nil
            }
            return d.flatMap { try? Sobre.abrir($0, k, para: "respuesta " + x.id) }.flatMap { try? JSONSerialization.jsonObject(with: $0) }
                .map { J(v: $0) }
        }
        let apunta = Carta(ruta: "/api/captura", cuerpo: ["texto": "PRUEBA-URSA desde el iPhone"]); manda(apunta)
        if sinPanel {
            let pide = Carta(ruta: "/api/semana", cuerpo: nil); manda(pide)
            igual(llega(pide, 15)?["codigo"].n, 503, "sin panel: lo dice"); RunLoop.main.run(until: Date().addingTimeInterval(3))
            igual(a.cartas("para-el-mac"), ["\(apunta.id).sobre"], "sin panel: lo apuntado espera"); c.apagar();
            _ = hasta(5) { !FileManager.default.fileExists(atPath: r) }
            print("cartero sin panel: \(bien) bien, \(mal) mal"); return mal == 0 ? 0 : 1
        }
        let hola = Carta(ruta: "/api/hola", cuerpo: nil), antes = Date()
        manda(hola); igual(llega(hola)?["cuerpo"]["ok"].b, true, "contesta al saludo")
        igual(Date().timeIntervalSince(antes) < 1.5, true, "y al momento, sin esperar al reloj")
        let ra = llega(apunta); igual([ra?["codigo"].n, ra?["cuerpo"]["ok"].b == true ? 1 : 0], [200, 1], "apunta algo")
        igual(hasta(5) { a.cartas("para-el-mac").isEmpty }, true, "y recoge la carta")
        a.borra("para-el-iphone/\(apunta.id).sobre"); manda(apunta);
        igual(hasta(8) { a.cartas("para-el-mac").isEmpty }, true, "si vuelve la misma, la tira");
        igual(a.lee("para-el-iphone/\(apunta.id).sobre"), nil, "sin hacerla otra vez")
        let sem = Carta(ruta: "/api/semana?lunes=2026-12-21", cuerpo: nil),
            foto = Carta(ruta: "/api/entrada?nombre=pizarra.jpg", cuerpo: nil, conAdjunto: true),
            mala = Carta(ruta: "/api/abrir-fichero", cuerpo: ["ruta": "TAREAS.md"])
        let vieja = Carta(ruta: "/api/cambio", cuerpo: ["id": "x", "que": "si"], cuando: Date().addingTimeInterval(-3600)),
            ajena = Carta(ruta: "/api/captura", cuerpo: ["texto": "de otro"])
        manda(sem); manda(foto, adjunto: Data(repeating: 9, count: 300_000)); manda(mala); manda(vieja);
        manda(ajena, SymmetricKey(size: .bits256))
        igual(llega(sem)?["cuerpo"]["eventos"].hay, true, "pide una semana"); let f = llega(foto);
        igual([f?["codigo"].n == 200, f?["cuerpo"]["info"].s.hasPrefix("pizarra") == true], [true, true], "manda una foto")
        igual(llega(mala)?["cuerpo"]["info"].s, "Eso no se puede pedir desde el iPhone.", "lo que no está en la lista, no");
        igual(llega(vieja)?["cuerpo"]["ok"].b, false, "ni un «Sí» de hace una hora")
        let h = adelanto()?.hecho ?? .distantFuture, toca = Carta(ruta: "/api/hecho", cuerpo: ["fichero": "nada", "id": "nada"]);
        manda(toca)
        let cuando = llega(toca)?["cuando"].d ?? .infinity
        igual(hasta(20) { (adelanto()?.hecho ?? h) > h }, true, "tras un cambio, lo adelantado se rehace")
        igual((adelanto()?.hecho.timeIntervalSince1970 ?? 0) > cuando, true, "y es de después del cambio")
        igual(hasta(4) { a.cartas("para-el-mac") == ["\(ajena.id).sobre"] }, true, "la de otra clave ni la abre ni la borra")
        igual(c.ultima != nil, true, "y sabe cuándo fue la última")
        let otra = Cartero(); otra.arrancar();
        igual([otra.activo, otra.enlace == c.enlace], [true, true], "al volver a abrir la app, sigue")
        c.apagar(); igual(hasta(15) { !FileManager.default.fileExists(atPath: r) }, true, "al desenlazar, recoge lo suyo");
        igual(FileManager.default.fileExists(atPath: Rutas.ursa + "/estado/cartero.json"), false, "y la clave")
        print("cartero: \(bien) bien, \(mal) mal"); return mal == 0 ? 0 : 1
    }
}

/// El motor de verdad, con una carpeta de mentira (la prepara pruebas/motor-de-la-app.sh): un panel y un bot que solo duermen y un launchctl que solo apunta.

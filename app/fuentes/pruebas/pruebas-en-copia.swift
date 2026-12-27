// pruebas-en-copia.swift — las que necesitan una copia de la app con sus datos aparte: contra un panel, la sala de examen y el rincón, de principio a fin.
import SwiftUI

extension Pruebas {
    /// Apuntar, marcar, deshacer y ver otra semana, contra un panel de prueba (URSA_APP_PANEL). Nunca contra el de verdad.
    static func panel() -> Int32 {
        guard ProcessInfo.processInfo.environment["URSA_APP_PANEL"] != nil else { print("falta URSA_APP_PANEL"); return 2 }
        let dia = Dia.de(J.fichero(Rutas.estado))
        // Una de cada lista: la de la uni y la de fuera
        let filas =
            dia.cosas.filter { !$0.idHecho.isEmpty }.prefix(1).map { ($0.titulo, $0.fichero, $0.idHecho) }
            + ["recordatorios", "tareas"].compactMap { f in dia.plazos.first { $0.fichero == f }.map { ($0.titulo, f, $0.id) } }
        var listo = false
        Task {
            do {
                try await Panel.apuntar("prueba de la app: «ñ» & \"comillas\""); print("apuntar: bien")
                let s = try await Panel.semana(Fechas.lee("2027-01-11")!);
                print("semana del 11 ene: \(s.eventos.count) cosas y \(s.plazos.count) plazos")
                print("buscar: \(try await Panel.buscar("eigenvalues").count) resultados")
                let f = FileManager.default.temporaryDirectory.appendingPathComponent("prueba ñ & más.txt");
                try Data("hola".utf8).write(to: f)
                print("entrada: \(try await Panel.entrada(f))")
                try await Panel.hacer(Accion(icono: "", texto: "", nombre: "estudiar", p: ["asig": "calculo"])); print("hacer: bien")
                let x = Examen(); await x.mirar(); print("test: \(x.lista.map { "\($0.nombre) \($0.hay)\($0.espera ? " (espera)" : "")" })")
                if let a = x.lista.first(where: { $0.hay > 0 }) {
                    await x.empezar(a.id)
                    var i = 0
                    while let p = x.pregunta, i < 5 {
                        await x.responder(i % p.opciones.count)
                        guard let c = x.correccion else { throw Panel.Fallo(errorDescription: "test: sin corrección (\(x.aviso ?? ""))") }
                        print("   \(p.n)/\(p.de) \(c.acierto ? "bien" : "mal") · \(c.donde)")
                        await x.seguir(c.acierto ? 1 : 2); i += 1
                    }
                    print("   fin: \(x.fin ?? "¿?")"); if x.fin == nil { mal += 1 }
                }
                if let a = x.lista.first(where: \.espera) { await x.empezar(a.id); print("   \(a.nombre): \(x.aviso ?? "¿?")") }
                let of = try await Panel.oficina();
                print("oficina: \(of.map { "\($0.nombre) \($0.estado.rawValue)" }.joined(separator: ", "))"); if of.count < 9 { mal += 1 }
                do {
                    _ = try await Panel.bloque("programacion", "programacion-99", true); mal += 1;
                    print("✗ ha marcado un bloque que no existe")
                } catch { print("bloque que no existe: \(error.localizedDescription)") }
                print("preguntar: \(try await Panel.preguntar("/ahora")["info"].s.prefix(60))")
                // Un cambio ya propuesto en estado/cambios.json: «Sí», otra vez «Sí» y deshacer
                let md = Modelo(ahora: Date()); md.leerCharla()
                if let c = md.cambios.values.first(where: { $0.estado == "propuesto" }) {
                    for q in ["si", "si", "deshacer"] {
                        await md.decidir([c], q)
                        print("cambio \(q): \(md.cambios[c.id]?.estado ?? "¿?")")
                        if md.cambios[c.id]?.estado != (q == "si" ? "hecho" : "deshecho") { mal += 1 }
                    }
                }
                for (t, f, i) in filas {
                    let id = try await Panel.hecha(f, i); print("hecha: \(t) (\(f)) → \(id)"); try await Panel.deshacer(f, id);
                    print("deshacer: bien")
                }
            } catch { mal += 1; print("✗ \(error.localizedDescription)") }
            listo = true
        }
        while !listo { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        return mal == 0 ? 0 : 1
    }

    /// El simulacro de principio a fin. Como el rincón, solo en una copia.
    @MainActor static func sala() -> Int32 {
        guard Bundle.main.bundleIdentifier?.hasPrefix("local.ursaos.prueba") == true,
            ProcessInfo.processInfo.environment["URSA_APP_RAIZ"] != nil
        else {
            print("solo en una copia"); return 1
        }
        var bien = 0, mal = 0
        func igual<T: Equatable>(_ a: T, _ b: T, _ que: String) {
            if a == b { bien += 1 } else { mal += 1; print("✗ \(que): \(a) ≠ \(b)") }
        }
        try? FileManager.default.removeItem(atPath: Rutas.estudio); try? FileManager.default.removeItem(atPath: Rutas.simulacros);
        Examinandose.guardar(nil)
        let m = Modelo(); m.leer(); m.reloj = nil; m.enPapel = 0; m.enExamen = nil
        var avisos: [String] = []; m.alAcabar = { t, _ in avisos.append(t) }
        guard let s = m.dia.camino.simulacros.first(where: { $0.minutos == 180 }) else {
            print("✗ no hay ningún simulacro de tres horas"); return 1
        }
        func pasan(_ min: Double) {
            guard let e = m.enExamen else { return };
            m.enExamen = Examinandose(
                id: e.id, asig: e.asig, nombre: e.nombre, inicio: e.inicio.addingTimeInterval(-min * 60), minutos: e.minutos, fin: e.fin,
                dicho: e.dicho);
            m.ahora = Date(); m.mirarExamen()
        }
        func papel() -> Int { Reloj.porDia().values.reduce(0, +) }  // de madrugada, el rato es del día en que empezó
        m.empezarReloj("Otra cosa", 50); m.empezarExamen(s); igual(m.reloj, nil, "empezar para el reloj de estudiar");
        igual(m.enExamen?.minutos, 180, "tres horas"); igual(m.enVela != nil, true, "la pantalla no se apaga")
        igual(Examinandose.guardado(), m.enExamen, "aguanta aunque se cierre la app");
        igual(EnLaBarra.texto(m), "📝 3 h", "sale en la barra de arriba"); igual(m.simulacro(s.asig)?.id, s.id, "sigue pendiente")
        pasan(90); igual(avisos, [], "a la mitad, silencio"); pasan(31); pasan(1);
        igual(avisos, ["Quedan 60 minutos"], "avisa una vez a falta de una hora"); pasan(29); pasan(20);
        igual(avisos.count, 3, "y a falta de 30 y de 10")
        pasan(10); igual(avisos.last, "✋ Se acabó el tiempo", "se acaba solo");
        igual(m.enExamen?.fin != nil, true, "y espera a que se corrija"); igual(m.enVela == nil, true, "la pantalla ya puede apagarse");
        igual(papel(), 180, "cuentan las tres horas")
        let n = m.corregido(s, nota: 6.5, fallos: "  P3 el signo \n"); igual(m.enExamen, nil, "corregido, se cierra");
        igual(NotaDeSimulacro.de(s.id), n, "la nota queda guardada"); igual(n.fallos, "P3 el signo", "y lo que falló");
        igual(n.minutos, 180, "con lo que tardó")
        NotaDeSimulacro(id: s.id, dia: n.dia, nota: 7, sobre: 10, minutos: 180, fallos: "").guardar();
        igual(NotaDeSimulacro.todas().map(\.nota), [7], "corregir la nota no la repite")
        m.empezarExamen(s); pasan(40); m.dejarExamen(); igual(m.enExamen, nil, "si lo deja, se cierra");
        igual(papel(), 220, "el rato cuenta"); igual(NotaDeSimulacro.todas().count, 1, "sin nota nueva")
        avisos = []; m.empezarExamen(s); pasan(600); igual(m.enExamen?.fin, m.enExamen?.tope, "con el Mac cerrado, acaba a su hora");
        igual(avisos, [], "y no avisa a deshora")
        m.dejarExamen(); igual(papel(), 400, "ya contado, no se cuenta dos veces");
        igual(Examinandose.guardado(), nil, "no queda nada a medias")
        print("sala: \(bien) bien, \(mal) mal"); return mal == 0 ? 0 : 1
    }

    /// El rincón de principio a fin: el reloj, el descanso, la hoja y el sonido (mudo). Escribe en sus preferencias y en estado/, así que
    /// solo corre en una copia: con otro identificador (`local.ursaos.prueba`) y con URSA_APP_RAIZ.
    @MainActor static func rincon() -> Int32 {
        guard Bundle.main.bundleIdentifier?.hasPrefix("local.ursaos.prueba") == true,
            ProcessInfo.processInfo.environment["URSA_APP_RAIZ"] != nil
        else {
            print("solo en una copia"); return 1
        }
        var bien = 0, mal = 0
        func igual<T: Equatable>(_ a: T, _ b: T, _ que: String) {
            if a == b { bien += 1 } else { mal += 1; print("✗ \(que): \(a) ≠ \(b)") }
        }
        try? FileManager.default.removeItem(atPath: Rutas.estudio); try? FileManager.default.removeItem(atPath: Rutas.hojas)
        let m = Modelo(); m.leer(); m.reloj = nil; m.enPapel = 0
        var avisos: [String] = []; m.alAcabar = { t, _ in avisos.append(t) }
        let b = Rato(
            J(
                v: ["id": "algebra-lineal-1", "asig": "algebra-lineal", "n": 1, "que": "Sistemas", "fecha": "2026-12-26", "min": 150]
                    as [String: Any]))
        func papel() -> Int { Reloj.porDia().values.reduce(0, +) }  // de madrugada, el rato es del día en que empezó
        func pasan(_ min: Double) { m.reloj?.inicio.addTimeInterval(-min * 60); m.ahora = Date(); m.mirarReloj() }
        m.empezarReloj("Álgebra · 1", 50, bloque: b, objetivo: "la inversa")
        pasan(20); igual(m.reloj?.fase, .estudio, "a los 20 minutos sigue"); igual(m.estudiadoHoy, m.dia.estudiado + 20, "y ya cuenta")
        pasan(31); igual(m.reloj?.fase, .descanso, "a los 50, descanso"); igual(m.reloj?.asig, "algebra-lineal", "sin olvidar qué era");
        igual(papel(), 50, "50 minutos, ni uno más"); igual(m.hoja, nil, "la hoja, al volver")
        pasan(11); igual(m.reloj, nil, "acaba el descanso"); igual(m.hoja?.bloque, "algebra-lineal-1", "y sale la hoja");
        igual(m.hoja?.objetivo, "la inversa", "con lo que quería explicar"); igual(avisos.count, 2, "dos avisos")
        m.hoja?.guardar("A·A⁻¹", m.ahora); m.hoja?.guardar("  A·A⁻¹ = I  ", m.ahora); m.hoja?.guardar("   ", m.ahora)
        igual(Hoja.todas().map(\.texto), ["A·A⁻¹ = I"], "la hoja se guarda una vez, y vacía no");
        igual(Hoja.todas().last?.asig, "algebra-lineal", "con su asignatura")
        m.empezarReloj("Álgebra · 1", 50, bloque: b); igual(m.hoja, nil, "otro rato quita la hoja")
        pasan(20); m.contarReloj(); m.descansar(); igual(papel(), 70, "descansar antes cuenta lo hecho"); m.pararReloj();
        igual(papel(), 70, "y el descanso no suma")
        m.empezarReloj("X", 50); pasan(600); igual(m.reloj, nil, "con el Mac cerrado diez horas, se para");
        igual(m.hoja, nil, "y no sale con preguntas"); igual(Reloj.porDia().values.reduce(0, +), 120, "pero el rato cuenta, en su día");
        igual(avisos.count, 2, "ni avisa tarde")
        try? FileManager.default.removeItem(atPath: Rutas.estudio); m.enPapel = 0; avisos = []
        m.soloDiez(nil); igual([m.reloj?.minutos, m.rincon ? 1 : 0], [10, 1], "solo 10 minutos: el reloj y el rincón")
        pasan(10.1); igual(m.reloj, nil, "a los diez, se para"); igual(m.seguir?.minutos, 10, "y pregunta si sigue");
        igual(m.hoja, nil, "sin hoja"); igual(papel(), 10, "y cuentan"); igual(avisos, ["🌱 Ya has empezado"], "con su aviso")
        m.sigo(m.seguir!); igual([m.reloj?.minutos, m.seguir == nil ? 0 : 1], [40, 0], "si sigue, los 40 que faltan"); m.pararReloj();
        m.rincon = false
        igual(Reloj.guardado(), nil, "no queda ningún reloj guardado")
        Sonar.aqui.mudo = true; Sonar.aqui.poner(.lluvia); igual(Sonar.aqui.suena, .lluvia, "el sonido arranca"); Sonar.aqui.poner(.olas);
        igual(Sonar.aqui.suena, .olas, "y cambia sin parar")
        Sonar.aqui.poner(nil); igual(Sonar.aqui.suena, nil, "se apaga"); RunLoop.main.run(until: Date().addingTimeInterval(2.8));
        igual(Sonar.aqui.parado, true, "del todo")
        print("rincón: \(bien) bien, \(mal) mal"); return mal == 0 ? 0 : 1
    }
}

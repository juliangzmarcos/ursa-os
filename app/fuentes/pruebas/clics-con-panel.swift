// clics-con-panel.swift — con el panel de Ada delante: la semana, las hojas, el chat, el cielo, el cierre y todo seguido.
import SwiftUI

extension Clics {
    /// La semana con el ratón y el mes. El panel de prueba solo toca del Calendario lo que lleve PRUEBA-URSA en el nombre.
    static func conPanel(_ m: Modelo, _ v: NSWindow) {
        UserDefaults.standard.set(false, forKey: "verMes")
        m.seccion = .semana; espera(0.6)
        let esta = { (e: Evento) in Fechas.cal.isDate(e.inicio, equalTo: m.ahora, toGranularity: .weekOfYear) }
        guard let e = m.dia.eventos.first(where: { $0.seMueve(m.ahora) && $0.inicio > m.ahora && esta($0) }) else {
            print("(no hay nada que mover esta semana)"); return
        }
        let suyo = botones(v).first { $0.nombre.contains(e.titulo) && $0.nombre.contains(Fechas.hora(e.inicio)) }
        igual(suyo != nil, true, "el bloque «\(e.titulo)» se encuentra por su nombre")
        guard let b = suyo else { return }
        arrastra(v, b.sitio, 0, 90)
        igual(hasta(8) { m.propuesto != nil }, true, "arrastrar «\(e.titulo)» lo propone")
        espera(0.6); foto(v, "semana-arrastrar")
        igual(m.propuesto?.estado, "propuesto", "sin tocar nada todavía");
        print("   \(m.propuesto?.texto ?? "") \(m.propuesto?.aviso ?? "")")
        pulsa(v, "No"); igual(hasta(6) { m.propuesto == nil && m.mudanza == nil }, true, "con «No» vuelve a su sitio")
        arrastra(v, b.sitio, 0, 90); _ = hasta(8) { m.propuesto != nil }; espera(0.6)
        finge("calendario-cerrado"); pulsa(v, "Sí, muévelo")
        igual(hasta(12) { m.mensaje?.hasPrefix("No he podido") == true }, true, "si el Calendario no deja, lo dice")
        igual(m.mudanza == nil, true, "y no lo enseña movido"); finge("calendario-cerrado", false)
        m.propuesta = nil; m.mensaje = nil; espera(0.4)
        pulsa(v, "Semana siguiente");
        igual(hasta(8) { cosas(v.contentView!).contains { $0.nombre.hasPrefix("La semana que viene") } }, true, "la semana que viene")
        foto(v, "semana-siguiente")
        igual(hay(v, "Lógica") || botones(v).count > 8, true, "con sus cosas")
        UserDefaults.standard.set(true, forKey: "verMes"); espera(0.5)
        pulsa(v, "Mes siguiente");
        let suyos = m.dia.finales.filter { Fechas.mes($0.fecha) == Fechas.mes(Fechas.cal.date(byAdding: .month, value: 1, to: m.ahora)!) }
            .count
        igual(
            hasta(8) { botones(v).filter { $0.nombre.lowercased().contains("examen") }.count >= suyos }, true,
            "el mes que viene, con sus \(suyos) finales")
        foto(v, "mes")
        // Las barajas de una asignatura
        UserDefaults.standard.set(false, forKey: "verMes"); m.seccion = .repaso; espera(0.4)
        if let a = m.dia.asignaturas.first(where: { $0.vocabulario > 20 }) {
            UserDefaults.standard.removeObject(forKey: "cajas-" + a.id)
            pulsa(v, "Baraja: \(a.nombre)");
            igual(
                hasta(8) { botones(v).contains { $0.nombre.hasPrefix("Tarjeta: ") } }, true,
                "Repaso: la baraja de \(a.nombre) llega del panel")
            igual(botones(v).contains { $0.nombre.hasPrefix("Escuchar ") }, true, "con su altavoz")
            espera(0.5); foto(v, "baraja"); pulsa(v, "Tarjeta: "); espera(0.6); pulsa(v, "Lo sabía"); espera(0.3)
            igual(Cajas.guardadas(a.id).de.count, 1, "y se acuerda de la que ya sabía"); m.mazo = nil
        }
        m.seccion = .proyectos;
        igual(
            hasta(8) { cosas(v.contentView!).contains { $0.nombre.contains("cambios guardados") } }, true,
            "Proyectos: la actividad llega del panel");
        espera(0.5); foto(v, "proyectos")
        igual(
            botones(v).filter { $0.nombre.hasPrefix("Abrir Claude en") }.count, m.dia.repos.count, "y cada proyecto, con su botón de Claude"
        )
        m.seccion = .semana; UserDefaults.standard.set(true, forKey: "verMes"); espera(0.5); pulsa(v, "Mes siguiente");
        _ = hasta(8) { botones(v).contains { $0.nombre.contains("Examen de ") } }
        if let d = botones(v).first(where: { $0.nombre.contains("Examen de ") }) {
            clic(v, d.sitio);
            igual(
                hasta(6) { cosas(v.contentView!).contains { $0.nombre.hasPrefix("Semana del") || $0.nombre == "La semana que viene" } },
                true, "pulsar un día abre su semana")
        }
    }
    /// Lo que hay que saberse de un tema: leerlo, taparlo, decirlo y llevárselo a tarjetas.
    static func conHojas(_ m: Modelo, _ v: NSWindow) {
        guard let a = m.dia.asignaturas.max(by: { $0.hojas < $1.hojas }), a.hojas > 0 else {
            igual(false, true, "hojas: alguna asignatura tiene"); return
        }
        UserDefaults.standard.removeObject(forKey: "hojas-salidas"); UserDefaults.standard.removeObject(forKey: "hoja-" + a.id)
        m.seccion = .uni; m.asignatura = a.id; espera(0.6); pulsa(v, "Verlo tema a tema")
        igual(hasta(8) { hay(v, "Tapar las respuestas") }, true, "hojas: llega la primera"); espera(0.4); foto(v, "hoja-1")
        pulsa(v, "Tapar las respuestas"); espera(0.4)
        let tapadas = botones(v).filter { $0.nombre.hasPrefix("Destapar: ") }.count
        igual(tapadas > 1, true, "hojas: las respuestas, tapadas"); foto(v, "hoja-2")
        pulsa(v, "Destapar: "); espera(0.4)
        igual(botones(v).filter { $0.nombre.hasPrefix("Destapar: ") }.count, tapadas - 1, "hojas: se destapa la que se toca")
        for _ in 0..<60 where hay(v, "Destapar la siguiente") { pulsa(v, "Destapar la siguiente") }
        igual(hay(v, "Me ha salido"), true, "hojas: al acabar, si le ha salido"); pulsa(v, "Me ha salido"); espera(0.4)
        igual(Salidas.todas().count, 1, "hojas: y se acuerda"); espera(3); foto(v, "hoja-3")
        pulsa(v, "En tarjetas")
        igual(hasta(8) { hay(v, "Tarjeta: ") }, true, "hojas: también en tarjetas"); espera(0.5); foto(v, "hoja-4")
        igual(m.mazo, Mazo.deHojas(a.id), "hojas: las de sus fórmulas"); m.mazo = nil
        m.asignatura = nil; igual(m.enHojas, false, "hojas: al salir de la asignatura, se cierran")
    }
    /// El chat: practicar inglés, con lo que corrige, y la IA del Mac cuando Claude no puede (el panel de la prueba lleva un Claude que falla).
    static func conChat(_ m: Modelo, _ v: NSWindow) {
        let alta = v.frame.size; v.setContentSize(NSSize(width: 1180, height: 760)); m.seccion = .claude; espera(0.6)
        igual(hay(v, "What should I do now?"), false, "inglés: apagado de entrada")
        pulsa(v, "En inglés"); espera(0.3); igual(hay(v, "What should I do now?"), true, "inglés: propone cómo empezar")
        var x = Mensaje(cuando: Date(), el: "Yesterday I go to the lab and I have 20 years", yo: "Nice! What did you do there? 🔬")
        x.ingles = true
        x.arreglos = [
            .init(mal: "Yesterday I go", bien: "Yesterday I went", por: "pasado simple"),
            .init(mal: "I have 20 years", bien: "I am 20 years old", por: "la edad va con «to be»"),
        ]
        m.suelto = x; espera(0.4); igual(hay(v, "Escuchar I am 20 years old"), true, "inglés: enseña cómo se dice"); foto(v, "chat-1")
        pulsa(v, "En inglés"); m.suelto = nil
        finge("claude-sin-cupo"); Task { await m.preguntar("¿Qué me cundiría más esta tarde?") }
        igual(hasta(40) { m.suelto != nil }, true, "IA del Mac: contesta algo"); espera(0.5); foto(v, "chat-2")
        igual(m.suelto?.deMac.isEmpty == false, IALocal.hay, "IA del Mac: dice quién ha contestado");
        print("ha dicho: \(m.suelto?.yo ?? "nada")")
        finge("claude-sin-cupo", false); m.suelto = nil
        Task { await m.preguntar("¿Y si no?") }
        igual(hasta(20) { m.charla.last?.el == "¿Y si no?" }, true, "con Claude, se queda en la conversación"); espera(0.4);
        foto(v, "chat-3")
        v.setContentSize(alta)
    }
    /// Lo que Claude sabe de él: las estrellas, una elegida y sus vecinas.
    static func conCielo(_ m: Modelo, _ v: NSWindow) {
        m.seccion = .claude; espera(0.5); pulsa(v, "✨ Lo que sé de ti"); igual(m.verCielo, true, "cielo: se abre desde el chat")
        igual(hasta(10) { hay(v, "Star: ") }, true, "cielo: salen las estrellas"); let alta = v.frame.size;
        v.setContentSize(NSSize(width: 1180, height: 760)); espera(1.6); foto(v, "cielo-1")
        pulsa(v, "Star: "); espera(0.5); igual(hay(v, "Leerlo entero"), true, "cielo: dice lo que sabe"); foto(v, "cielo-2")
        m.verCielo = false; espera(0.4); m.cerrando = true; _ = hasta(8) { hay(v, "That’s fine") }; espera(0.5); foto(v, "cielo-3");
        m.cerrando = false
        v.setContentSize(alta)
    }
    /// El cierre del día: se abre desde «Hoy», se toca el plan y se guarda.
    static func conCierre(_ m: Modelo, _ v: NSWindow) {
        m.seccion = .hoy; m.hacer(.cierre); igual(m.cerrando, true, "cierre: se abre en la app, no en Claude")
        igual(hasta(12) { hay(v, "That’s fine") }, true, "cierre: llega el plan"); espera(0.5); foto(v, "cierre-1")
        let quitar = botones(v).filter { $0.nombre.hasPrefix("Mañana no: ") }.count
        igual(quitar > 0, true, "cierre: con cosas para mañana")
        pulsa(v, "Un cuarto de hora después"); pulsa(v, "Mañana no: "); espera(0.4)
        igual(botones(v).filter { $0.nombre.hasPrefix("Mañana no: ") }.count, quitar - 1, "cierre: se quita lo que no quiere");
        foto(v, "cierre-2")
        pulsa(v, "That’s fine"); igual(hasta(12) { hay(v, "Cerrar") && !hay(v, "That’s fine") }, true, "cierre: guardado")
        espera(0.6); foto(v, "cierre-3")
        igual(hasta(15) { m.dia.cerrado }, true, "cierre: y la app ya lo sabe")
        pulsa(v, "Cerrar"); espera(0.5); igual(m.cerrando, false, "cierre: se cierra")
    }
    /// De punta a punta con Ada (pruebas/demo.py --clics): la app, su panel y su calendario, que es un fichero.
    static func conAda(_ m: Modelo, _ v: NSWindow) {
        m.seccion = .hoy; espera(0.5); foto(v, "ada-1")
        let suOrden = m.porOrden.map(\.id), quien = m.dia.orden.quien
        pulsa(v, "Reorder"); igual(hasta(15) { m.dia.orden.rehecho && !m.reordenando }, true, "Ada: she reorders her day"); espera(0.4)
        igual(
            [m.porOrden.map(\.id) != suOrden, Set(m.porOrden.map(\.id)).isSuperset(of: suOrden)], [true, true],
            "another order, and nothing gets lost")
        foto(v, "ada-orden")
        pulsa(v, "Undo the new order"); igual(hasta(15) { !m.dia.orden.rehecho && !m.reordenando }, true, "Ada: and undoes it")
        igual([m.porOrden.map(\.id) == suOrden, m.dia.orden.quien == quien], [true, true], "everything as it was")
        igual(m.dia.camino.atrasados(m.ahora).count > 0, true, "Ada: something was left behind");
        let antes = m.dia.camino.atrasados(m.ahora).map(\.id)
        guard pulsa(v, "Find ") else { return }
        igual(hasta(12) { !m.porDecidir.isEmpty && !m.buscandoSitio }, true, "it finds it a slot"); espera(0.4); foto(v, "ada-2");
        let ids = m.recolocados
        pulsa(v, "Another time"); igual(hasta(12) { m.recolocados != ids && !m.buscandoSitio }, true, "and another one, if that doesn’t suit her"); espera(0.4)
        pulsa(v, m.porDecidir.count > 1 ? "Yes to all" : m.porDecidir.first?.si ?? "Yes");
        igual(hasta(20) { !m.porDecidir.isEmpty && m.porDecidir.allSatisfy { $0.estado == "hecho" } }, true, "with her yes, it moves");
        espera(0.4); foto(v, "ada-3")
        pulsa(v, "Done")
        igual(
            hasta(20) {
                m.leer(); return m.dia.camino.atrasados(m.ahora).allSatisfy { !antes.contains($0.id) }
            }, true, "and it’s no longer left behind");
        espera(0.4); foto(v, "ada-4")
        igual(hay(v, "Find "), false, "the card goes away")
        // Y lo de la noche, con lo que sabe Claude de Ada: es lo que ve quien la prueba sin instalar nada
        let alta = v.frame.size; v.setContentSize(NSSize(width: 1180, height: 760))
        m.cerrando = true; igual(hasta(8) { hay(v, "That’s fine") }, true, "Ada: her end of the day"); espera(1); foto(v, "ada-5")
        pulsa(v, "That’s fine"); igual(hasta(8) { m.dia.cerrado }, true, "Ada: tomorrow’s ready"); espera(0.5); foto(v, "ada-6");
        m.cerrando = false
        m.verCielo = true;
        igual(hasta(8) { hay(v, "Star: ") }, true, "Ada: what Claude knows about her");
        espera(2.5); foto(v, "ada-7"); m.verCielo = false
        m.seccion = .uni; espera(0.6); foto(v, "ada-8"); v.setContentSize(alta)
    }
}

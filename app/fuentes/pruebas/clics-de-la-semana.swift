// clics-de-la-semana.swift — con el panel de Ada: el parte, la revisión del domingo, reservar un hueco desde ⌘K y el modo discreto (25 dic 2026).
import SwiftUI

extension Clics {
    static func dice(_ v: NSWindow, _ t: String) -> Bool { cosas(v.contentView!).contains { $0.nombre.contains(t) } }

    static func conSemana(_ m: Modelo, _ v: NSWindow) {
        let copiado = { Portapapeles.suyo.string(forType: .string) ?? "" }
        // El parte
        Portapapeles.suyo.clearContents(); m.seccion = .proyectos
        igual(hasta(8) { boton(v, "Copiar")?.vale == true }, true, "parte: llega el de hoy"); espera(0.4); foto(v, "parte-1")
        pulsa(v, "Copiar")
        igual([copiado().contains("Medidas del tubo"), copiado().contains("Estudio: ")], [true, true], "parte: se copia para pegarlo")
        igual(hay(v, "Copiado"), true, "parte: y lo dice")
        pulsa(v, "La semana"); igual(hasta(8) { dice(v, "Cuaderno de rutas") && hay(v, "Copiar") }, true, "parte: el de la semana")
        espera(0.4); foto(v, "parte-2")
        // La revisión: es una hoja aparte, con su ventana
        igual(Revision.ultima() != nil, true, "revisión: la app sabe que hay una")
        m.ventanita = .revision
        igual(hasta(8) { v.attachedSheet.map { hay($0, "Hacerla con Claude") } ?? false }, true, "revisión: se abre con lo escrito")
        if let h = v.attachedSheet { espera(0.4); foto(h, "revision"); pulsa(h, "Cerrar") }
        igual(hasta(6) { m.ventanita == nil }, true, "revisión: y se cierra")
        // Un hueco: elegirlo lo propone, y sin el «Sí» no se toca nada
        m.seccion = .hoy; m.buscando = true; espera(0.6)
        let filas = Buscador.deHuecos("hueco de 45 para Llamar a Leo", m.dia, m.ahora)
        igual(filas.isEmpty, false, "hueco: hay alguno")
        m.buscando = false
        if let f = filas.first, case .reservar(let d, let n, let que) = f.que {
            m.seccion = .semana; Task { await m.reservar(d, n, que) }
            igual(hasta(10) { m.propuesto?.estado == "propuesto" }, true, "hueco: lo propone")
            igual(m.propuesto?.texto.contains("Llamar a Leo"), true, "hueco: con su nombre"); espera(0.4); foto(v, "hueco")
            pulsa(v, "No"); igual(hasta(6) { m.propuesto == nil }, true, "hueco: con «No», nada")
        }
        // El modo discreto
        m.seccion = .hoy; espera(0.5)
        let suyos = m.dia.eventos.filter { $0.tapado?.titulo != $0.titulo }.map(\.titulo)
        igual(suyos.isEmpty, false, "discreto: Ada tiene cosas personales esta semana")
        m.ponerDiscreto(true)
        igual(hasta(6) { hay(v, "Quitar") }, true, "discreto: avisa de que está puesto"); espera(0.4); foto(v, "discreto-1")
        for s in Modelo.Seccion.suyas {
            m.seccion = s; espera(0.7)
            let visto = cosas(v.contentView!).map(\.nombre).joined(separator: " | ")
            igual(suyos.filter { visto.contains($0) }, [], "discreto: nada personal en \(s.rawValue)")
        }
        m.seccion = .semana; UserDefaults.standard.set(true, forKey: "verMes"); espera(1.5)
        let mes = cosas(v.contentView!).map(\.nombre).joined(separator: " | ")
        igual(suyos.filter { mes.contains($0) }, [], "discreto: ni en el mes"); foto(v, "discreto-2")
        UserDefaults.standard.set(false, forKey: "verMes"); m.seccion = .hoy; espera(0.5)
        pulsa(v, "Quitar"); igual(hasta(6) { !m.discreto && !Discreto.si }, true, "discreto: se quita de un toque")
        igual(hasta(6) { m.dia.eventos.contains { suyos.contains($0.titulo) } }, true, "discreto: y vuelve todo")
    }
}

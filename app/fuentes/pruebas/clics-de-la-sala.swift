// clics-de-la-sala.swift — un simulacro de principio a fin.
import PDFKit
import SwiftUI

extension Clics {
    /// Qué PDF hay delante, si de verdad se ha abierto y tiene páginas. (En las fotos sale en blanco: lo pinta el sistema por su cuenta.)
    static func enSala(_ v: NSWindow) -> String? {
        func pdf(_ x: NSView) -> PDFView? { (x as? PDFView) ?? x.subviews.lazy.compactMap { pdf($0) }.first }
        guard let p = v.contentView.flatMap({ pdf($0) }), let d = p.document, d.pageCount > 0, p.frame.width > 300, p.scaleFactor > 0.3
        else { return nil }
        return d.documentURL?.lastPathComponent
    }
    /// La sala de examen: entrar, prepararse, empezar, entregar y corregir. Va aparte (--con-sala), para que cada tanda acabe en un minuto.
    static func conSala(_ m: Modelo, _ v: NSWindow) {
        guard let s = m.dia.camino.simulacros.first else { igual("ninguno", "uno", "sala: hay un simulacro que hacer"); return }
        m.abrirSala(s); espera(0.6); igual(m.sala?.id, s.id, "sala: se abre"); foto(v, "sala-preparar")
        pulsa(v, "Lo tengo en papel"); igual(hay(v, "Imprimirlo sin verlo"), true, "sala: en papel, se puede imprimir");
        pulsa(v, "Leerlo aquí"); igual(hay(v, "Imprimirlo sin verlo"), false, "sala: y en pantalla, no hace falta")
        pulsa(v, "El móvil, en otra habitación"); pulsa(v, "Empezar"); igual(m.enExamen?.id, s.id, "sala: empieza"); espera(0.8);
        igual(enSala(v), "enunciado.pdf", "sala: con el enunciado delante"); foto(v, "sala-examen");
        igual(
            [hay(v, "He terminado"), hay(v, "Dejarlo"), hay(v, "Abrir las soluciones")], [true, true, false],
            "sala: durante el examen, ni rastro de las soluciones")
        pulsa(v, "Cerrar"); igual(m.sala == nil, true, "sala: se cierra");
        igual(m.enExamen?.fin == nil && m.enExamen != nil, true, "y el tiempo sigue"); m.seccion = .hoy; espera(0.5);
        pulsa(v, "Volver a la sala"); igual(m.sala?.id, s.id, "Hoy: se vuelve desde la tarjeta")
        m.entregar(); espera(0.6); foto(v, "sala-corregir"); igual(hasta(3) { enSala(v) == nil }, true, "sala: al entregar, nada abierto");
        pulsa(v, "Abrir las soluciones"); espera(0.6); igual(enSala(v), "soluciones.pdf", "sala: y ahora sí, las soluciones");
        igual(
            [hay(v, "Lo corrijo luego"), botones(v).first { $0.nombre == "Solo guardarlo" }?.vale == true], [true, false],
            "sala: sin nota no se guarda")
        pulsa(v, "Lo corrijo luego"); m.seccion = .hoy; espera(0.5);
        igual(hay(v, "Corregirlo ›"), true, "Hoy: recuerda que falta corregirlo"); m.dejarExamen(); espera(0.3)
    }
}

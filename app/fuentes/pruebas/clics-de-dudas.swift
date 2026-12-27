// clics-de-dudas.swift — «¿Qué no te sale?» con el panel de Ada delante: desde Uni, desde una asignatura y desde ⌘K.
import SwiftUI

extension Clics {
    private static func escribe(_ v: NSWindow, _ t: String) {
        for c in t {
            for k in [NSEvent.EventType.keyDown, .keyUp] {
                v.sendEvent(
                    NSEvent.keyEvent(
                        with: k, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                        windowNumber: v.windowNumber,
                        context: nil, characters: String(c), charactersIgnoringModifiers: String(c), isARepeat: false, keyCode: 0)!)
            }
        }
    }
    private static func lee(_ v: NSWindow, _ t: String) -> Bool { cosas(v.contentView!).contains { $0.nombre.contains(t) } }
    static func conDudas(_ m: Modelo, _ v: NSWindow) {
        UserDefaults.standard.removeObject(forKey: "dudas")
        let alta = v.frame.size
        m.seccion = .uni; espera(0.6)
        igual(hay(v, "Buscar en tus apuntes"), true, "dudas: la puerta, en Uni"); foto(v, "duda-uni")
        pulsa(v, "Buscar en tus apuntes"); espera(0.5); igual(m.duda != nil, true, "dudas: se abre")
        v.setContentSize(NSSize(width: 1180, height: 820)); espera(0.3)
        v.makeKey(); espera(0.2); escribe(v, "por que se juntan las franjas si separo las rendijas")
        igual(hasta(8) { hay(v, "Apunte: Cada cuánto sale una franja") }, true, "dudas: lo encuentra con sus palabras")
        igual(hasta(8) { lee(v, "se juntan") }, true, "dudas: y lo enseña abierto"); espera(0.6); foto(v, "duda-1")
        // La solución, tapada hasta que la pide
        igual(lee(v, "4,5 mm"), false, "dudas: la solución no se ve"); pulsa(v, "Ver: El problema de clase"); espera(0.5)
        igual(lee(v, "4,5 mm"), true, "dudas: y al pulsarla, sí"); foto(v, "duda-2")
        pulsa(v, "Esconder: El problema de clase"); espera(0.4); igual(lee(v, "4,5 mm"), false, "dudas: se vuelve a tapar")
        pulsa(v, "Después: Por qué dos bombillas");
        igual(hasta(6) { lee(v, "Cada una cambia de fase") }, true, "dudas: el apartado de al lado")
        pulsa(v, "Antes: Cada cuánto"); igual(hasta(6) { hay(v, "Ver: El problema de clase") }, true, "dudas: y vuelta")
        // Otra, sin salir
        pulsa(v, "Borrar lo escrito"); espera(0.4)
        igual(hay(v, "por que se juntan las franjas"), true, "dudas: se acuerda de la última"); foto(v, "duda-3")
        escribe(v, "polarizers");
        igual(
            hasta(8) { hay(v, "Apunte: Luz natural y luz polarizada") || hay(v, "Apunte: La ley de Malus") }, true,
            "dudas: también en inglés")
        pulsa(v, "Borrar lo escrito"); espera(0.3); escribe(v, "agujeros negros supermasivos")
        igual(hasta(12) { hay(v, "Preguntárselo a Claude") }, true, "dudas: si no está, lo dice y ofrece a Claude"); espera(0.4);
        foto(v, "duda-4")
        // Estrecha
        pulsa(v, "Borrar lo escrito"); espera(0.3); escribe(v, "separar dos colores")
        _ = hasta(8) { hay(v, "Apunte: Separar dos colores") }
        v.setContentSize(NSSize(width: 700, height: 900)); espera(0.7); foto(v, "duda-5")
        igual(hay(v, "Que me lo explique Claude"), true, "dudas: en una ventana estrecha se lee igual")
        // Un apartado largo: lo que contesta está abajo del todo, y el botón baja hasta ahí
        pulsa(v, "Borrar lo escrito"); espera(0.3); escribe(v, "donde cae la mancha en la pantalla")
        v.setContentSize(NSSize(width: 700, height: 520))
        igual(hasta(8) { hay(v, "Ir a donde lo dice") }, true, "dudas: en un apartado largo, ofrece ir a la línea"); espera(0.5)
        let linea = { cosas(v.contentView!).last { $0.nombre.contains("la mancha cae en") }?.sitio ?? .zero }
        let seLee = { v.frame.contains(CGPoint(x: linea().midX, y: linea().midY)) }
        igual(seLee(), false, "dudas: al abrirlo no se ve"); pulsa(v, "Ir a donde lo dice")
        igual(hasta(3) { seLee() }, true, "dudas: y al pulsarlo, sí (\(linea()), \(v.frame))"); espera(0.4); foto(v, "duda-8")
        v.setContentSize(NSSize(width: 1180, height: 820)); espera(0.3)
        pulsa(v, "Uni"); espera(0.4); m.duda = nil
        // Desde una asignatura
        m.seccion = .uni; m.asignatura = "termodinamica"; espera(0.6)
        igual(hay(v, "Una duda"), true, "dudas: y en cada asignatura"); pulsa(v, "Una duda"); espera(0.5); escribe(v, "el fallo de siempre")
        igual(hasta(8) { hay(v, "Apunte: El rendimiento de Carnot") }, true, "dudas: desde una asignatura, lo suyo va delante")
        pulsa(v, "Termodinámica"); espera(0.4);
        igual([m.duda == nil, m.asignatura == "termodinamica"], [true, true], "dudas: y se vuelve a ella")
        // Desde ⌘K
        m.asignatura = nil; m.seccion = .hoy; espera(0.3); m.buscando = true; espera(0.5); escribe(v, "gafas de sol")
        igual(hasta(8) { hay(v, "El ángulo de Brewster") }, true, "dudas: en ⌘K sale el apartado"); foto(v, "duda-6")
        pulsa(v, "El ángulo de Brewster"); espera(0.5)
        igual([m.seccion == .uni, m.duda?.sitio?.asig == "optica", m.buscando], [true, true, false], "dudas: y ⌘K lleva allí")
        igual(hasta(8) { lee(v, "Lo que se refleja en el agua") }, true, "dudas: ya abierto por donde es"); espera(0.5); foto(v, "duda-7")
        m.duda = nil; v.setContentSize(alta)
    }
}

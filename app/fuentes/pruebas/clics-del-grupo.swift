// clics-del-grupo.swift — con el panel de Ada delante: soltar el WhatsApp de clase, y que apuntar, quitar y deshacer hagan lo que dicen.
import SwiftUI

extension Clics {
    static func conGrupo(_ m: Modelo, _ v: NSWindow) {
        m.asignatura = nil; m.seccion = .uni; espera(0.6)
        let quedan = { botones(v).filter { $0.nombre.hasPrefix("Apuntar: ") }.count }
        igual(quedan(), 3, "grupo: lo de la última vez sigue ahí"); foto(v, "grupo-1")
        // Uno se quita y vuelve; otro se apunta
        pulsa(v, "Quitar: "); igual(hasta(4) { quedan() == 2 && hay(v, "Deshacer") }, true, "grupo: se quita")
        pulsa(v, "Deshacer"); igual(hasta(4) { quedan() == 3 }, true, "grupo: y se deshace")
        let captura = { Rutas.ursa + "/casa/dev/CAPTURA.md" }
        let antes = (try? String(contentsOfFile: captura(), encoding: .utf8)) ?? ""
        pulsa(v, "Apuntar: "); igual(hasta(8) { quedan() == 2 }, true, "grupo: apuntado, ya no está")
        let ahora = (try? String(contentsOfFile: captura(), encoding: .utf8)) ?? ""
        igual(
            [ahora.count > antes.count, ahora.contains("(del WhatsApp de clase, dicho el")], [true, true],
            "grupo: en la captura, y dice de dónde sale")
        // Un chat nuevo, soltado donde se sueltan los apuntes. Lo entiende uno de mentira, que se inventa un aula
        // Todo de ayer: así vale a cualquier hora del día a la que se pasen las pruebas
        let ayer = Fechas.cal.dateComponents([.day, .month, .year], from: Fechas.cal.date(byAdding: .day, value: -1, to: m.ahora)!)
        let hora = { (h: Int) in "[\(ayer.day!)/\(ayer.month!)/\(ayer.year!), \(h):15:00]" },
            dentro = Fechas.cal.component(.day, from: Fechas.cal.date(byAdding: .day, value: 5, to: m.ahora)!)
        let chat =
            "\(hora(8)) Leo: buenas\n\(hora(8)) Olga: la entrega del informe de Óptica es el \(dentro) a las 14:00\n"
            + "\(hora(20)) Leo: el quiz de Termodinámica pasa a la 1.3\n\(hora(20)) Olga: quién viene a comer?"
        let f = FileManager.default.temporaryDirectory.appendingPathComponent(
            "WhatsApp Chat - Prueba \(ProcessInfo.processInfo.processIdentifier).txt")
        try? Data(chat.utf8).write(to: f); defer { try? FileManager.default.removeItem(at: f) }
        var preguntas = 0
        m.grupo.entiende = { t in
            preguntas += 1; try? await Task.sleep(for: .seconds(0.6))
            return t.enumerated().filter { $1.texto.contains("quiz") }.map { i, _ in
                .init(linea: i + 1, tipo: "examen", que: "El quiz de Termodinámica es en la 9.9")
            }
        }
        m.seccion = .hoy; Task { await m.meter([f], en: nil) }
        igual(hasta(6) { m.seccion == .uni && hay(v, "Parar") }, true, "grupo: soltado en otra parte, va a Uni y dice que está leyendo");
        foto(v, "grupo-2")
        igual(hasta(12) { m.grupo.leyendo == nil && quedan() == 4 }, true, "grupo: salen los dos nuevos"); espera(0.4); foto(v, "grupo-3")
        let dicen = m.grupo.recados(m.ahora).map(\.que)
        igual(
            [dicen.contains { $0.contains("9.9") }, dicen.contains { $0.contains("pasa a la 1.3") }], [false, true],
            "grupo: lo que la IA se inventa no sale")
        igual([preguntas > 0, m.grupo.dicho.hasPrefix("4 mensajes leídos.")], [true, true], "grupo: cuenta lo leído")
        // El mismo otra vez: ni un mensaje nuevo, ni nada repetido
        m.grupo.abre(f, m); espera(0.2); igual(hasta(8) { m.grupo.leyendo == nil }, true, "grupo: otra vez el mismo")
        igual([m.grupo.dicho, "\(quedan())"], ["No hay mensajes nuevos desde la última vez.", "4"], "grupo: no se repite")
        let guardado = (try? String(contentsOfFile: Rutas.grupo, encoding: .utf8)) ?? ""
        igual(["buenas", "comer", "Leo", "Olga"].filter { guardado.contains($0) }, [], "grupo: ni los mensajes ni los nombres se guardan")
        // Pegado del WhatsApp del Mac, y algo que no es un chat
        m.grupo.lee("mi lista de la compra", m, pegado: true);
        igual(hasta(5) { m.grupo.dicho.hasPrefix("Eso no son mensajes") }, true, "grupo: lo que no es un chat, lo dice")
        // Parar a la mitad deja lo que está claro
        m.grupo.entiende = { _ in
            try? await Task.sleep(for: .seconds(30)); return nil
        }
        m.grupo.lee("\(hora(21)) Leo: mañana no hay clase de Laboratorio", m, pegado: true)
        igual(hasta(5) { hay(v, "Parar") }, true, "grupo: se puede parar"); espera(0.4); pulsa(v, "Parar")
        igual(hasta(5) { m.grupo.leyendo == nil && quedan() == 5 }, true, "grupo: parado, lo claro sale igual"); espera(0.3);
        foto(v, "grupo-4")
        // Al enseñar la pantalla, no se ve
        m.ponerDiscreto(true); espera(0.5); igual(quedan(), 0, "grupo: en modo discreto, tapado"); m.ponerDiscreto(false); espera(0.4)
        // Y en grande, cómo se saca
        pulsa(v, "¿Cómo se saca?"); espera(0.5)
    }
}

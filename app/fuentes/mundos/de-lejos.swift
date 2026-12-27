// de-lejos.swift — el modo mesa (26 dic 2026): el Mac encima de la mesa mientras se estudia en papel. Aquí, qué se lee desde la silla: la
// hora, lo de ahora y lo que viene. Cómo se dibuja lo pone cada mundo (bosque-lejos.swift, papel-lejos.swift…); la ventana, mac/modo-mesa.swift.
#if os(macOS)
    import SwiftUI

    struct DeLejos {
        let t: Date
        /// Lo de ahora: el reloj de estudiar si está en marcha y, si no, lo del calendario.
        var ahora: Resumen
        /// Cuándo acaba, para pintar lo que queda.
        var fin: Date?
        var color = Tono.estudio
        var luego: [Luego] = []
        struct Luego: Identifiable { let id: String, hora: String, titulo: String, color: Color, manana: Bool }

        var hora: String { Fechas.hora(t) }
        var fecha: String { Texto.mayuscula(Fechas.larga(t)) }
        var noche: Bool { Estilo.noche(t) }
        /// «Ahora: Óptica» en un renglón, para quien no ve la pantalla.
        var dicho: String {
            ([hora, "\(ahora.arriba): \(ahora.titulo)", ahora.detalle]
                + luego.map { "\($0.manana ? "Tomorrow at" : "At") \($0.hora), \($0.titulo)" })
                .filter { !$0.isEmpty }.joined(separator: ". ")
        }
        /// Cuánto se agranda todo: 1 en una ventana de 1440 × 900.
        static func escala(_ s: CGSize) -> CGFloat { max(0.40, min(s.width / 1440, s.height / 900)) }

        init(_ dia: Dia, _ t: Date, papel: Int = 0, reloj: Reloj? = nil, recordar: String? = nil) {
            self.t = t
            let hoy = dia.conHora(t), deAhora = hoy.first { $0.inicio <= t && t < $0.fin }, vienen = hoy.filter { $0.inicio > t }
            var luego = vienen
            if let r = reloj {
                let q = r.quedan(t), min = q == 1 ? "1 min left" : "\(q) min left"
                ahora =
                    r.fase == .descanso
                    ? Resumen(arriba: "Break", titulo: min, detalle: "Get up, drink some water and look far away", avance: r.parte(t))
                    : Resumen(
                        arriba: min, titulo: r.que.isEmpty ? "Studying" : r.que,
                        detalle: r.objetivo.map { "You’ll be able to explain: \($0)" } ?? "Until \(Fechas.hora(r.fin))", avance: r.parte(t))
                fin = r.fin
            } else if let q = recordar {
                ahora = Resumen(
                    arriba: "Back to it?", titulo: q.isEmpty ? "Ready for another" : q, detalle: "Say out loud what you remember, without looking")
            } else {
                ahora = dia.resumen(t, papel: papel); fin = deAhora?.fin
                if let e = deAhora ?? vienen.first { color = Tono.de(e.tipo) }
                if deAhora == nil, ahora.arriba.hasPrefix("At ") { luego = Array(vienen.dropFirst()) }  // lo siguiente ya sale en grande
            }
            let l = { (e: Evento, m: Bool) in
                Luego(id: e.id, hora: Fechas.hora(e.inicio), titulo: e.titulo, color: Tono.de(e.tipo), manana: m)
            }
            self.luego = luego.prefix(3).map { l($0, false) }
            if self.luego.isEmpty { self.luego = dia.conHora(t.addingTimeInterval(86400)).prefix(3).map { l($0, true) } }
        }
    }

    extension Mundo {
        /// Para un mundo que no traiga el suyo: su noche y la hora encima.
        func deLejos(_ d: DeLejos) -> AnyView {
            AnyView(
                GeometryReader { g in
                    let k = DeLejos.escala(g.size)
                    VStack(spacing: 14 * k) {
                        Text(d.hora).font(.rotulo(250 * k)).monospacedDigit()
                        Text(d.ahora.titulo).font(.rotulo(54 * k))
                        Text(d.ahora.detalle).font(.system(size: 28 * k)).opacity(0.8)
                    }.foregroundStyle(.white).frame(width: g.size.width, height: g.size.height)
                }.background { Noche(d.t).equatable() })
        }
    }

    /// Lo que llega cada segundo o cada minuto sin que se note: la hora cambia de cifra y no de golpe.
    extension View {
        func cambiaSola<V: Equatable>(_ v: V) -> some View { contentTransition(.numericText()).animation(.snappy(duration: 0.5), value: v) }
    }
#endif

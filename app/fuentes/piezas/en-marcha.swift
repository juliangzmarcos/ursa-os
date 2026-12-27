// en-marcha.swift — todo lo que se mueve en la app pasa por aquí (25 dic 2026).
// Con la ventana tapada, minimizada o la pantalla apagada, SwiftUI no para una animación: la redibuja sin descanso, y un oso de dos dedos gastaba un
// procesador entero. Aquí se paran solas cuando no se ven y si el Mac pide menos movimiento, y van a la mitad en otra app o ahorrando batería.
import SwiftUI

extension EnvironmentValues {
    /// Si se ve la ventana en la que está. En el Mac lo mira MiraSiSeVe; en el iPhone lo que no se ve ya lo para el sistema.
    var seVe: Bool {
        get { self[ClaveSeVe.self] }
        set { self[ClaveSeVe.self] = newValue }
    }
}
private struct ClaveSeVe: EnvironmentKey { static let defaultValue: Bool = true }

/// Para grabar un vídeo (mac/foto.swift): el reloj se lleva a mano, cuadro a cuadro. Así sale fluido aunque dibujar cada uno tarde lo suyo.
@MainActor @Observable final class RelojAMano {
    static let yo = RelojAMano()
    /// Cuántos segundos van de grabación. Sin nada, no se está grabando y manda el reloj de verdad.
    var van: Double?
    /// Cuándo empezó. Con una hora fija, la misma toma sale siempre igual.
    @ObservationIgnored var empieza = Date()
    var hora: Date? { van.map { empieza.addingTimeInterval($0) } }
    /// Lo que se habría escrito ya de un texto, una letra cada `tecleo` segundos, tras un momento de `pausa`.
    @ObservationIgnored var pausa = 1.2
    @ObservationIgnored var tecleo = 0.075
    func escrito(_ t: String) -> String { String(t.prefix(max(0, Int(((van ?? 0) - pausa) / tecleo)))) }
    /// Cuánto ha caído la tarde en el bosque, de 0 a 1: a cámara rápida se tiene que notar.
    @ObservationIgnored var cae = 0.0
}

/// Un dibujo que cambia tantas veces por segundo. Al dibujo le llega la fecha de cada cuadro.
struct EnMarcha<C: View>: View {
    @Environment(\.accessibilityReduceMotion) private var quieto
    @Environment(\.seVe) private var seVe
    #if os(macOS)
        @Environment(\.controlActiveState) private var activa
        private var aMedias: Bool { activa == .inactive || ProcessInfo.processInfo.isLowPowerModeEnabled }
    #else
        private var aMedias: Bool { ProcessInfo.processInfo.isLowPowerModeEnabled }
    #endif
    let cuadros: Double
    var parado = false
    /// Si solo se mueve de verdad un rato de cada tanto (el oso anda 3 segundos de cada 14), el resto del tiempo va a la tercera parte.
    var rato: (cada: Double, dura: Double)?
    @ViewBuilder let dibujo: (Date) -> C
    var body: some View {
        let n = aMedias ? cuadros / 2 : cuadros, para = parado || quieto || !seVe
        if let h = RelojAMano.yo.hora {
            dibujo(h)
        } else if let rato, !para {
            TimelineView(ARatos(cada: rato.cada, dura: rato.dura, cuadros: n, reposo: n / 3)) { dibujo($0.date) }
        } else {
            TimelineView(.animation(minimumInterval: 1 / n, paused: para)) { dibujo($0.date) }
        }
    }
}

/// Un reloj con dos ritmos: `cuadros` por segundo mientras pasa algo, y `reposo` el resto (cero: ni se despierta).
struct ARatos: TimelineSchedule {
    let cada: Double, dura: Double, cuadros: Double
    var reposo = 0.0
    func entries(from d: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        var t = d.timeIntervalSinceReferenceDate, primera = true
        return AnyIterator {
            if primera { primera = false; return d }
            let r = t.truncatingRemainder(dividingBy: cada), falta = cada - r + 1e-6
            t += r < dura ? 1 / cuadros : reposo > 0 ? min(1 / reposo, falta) : falta; return Date(timeIntervalSinceReferenceDate: t)
        }
    }
}

/// Lo que pasa de vez en cuando (una bandada, un tubo que falla): solo se dibuja mientras pasa, y entre una vez y otra no gasta nada.
struct CadaRato<C: View>: View {
    @Environment(\.accessibilityReduceMotion) private var quieto
    @Environment(\.seVe) private var seVe
    let cada: Double, dura: Double, cuadros: Double
    /// Le llega por dónde va, de 0 a 1, y qué vez es.
    @ViewBuilder let dibujo: (Double, Int) -> C
    var body: some View {
        if let h = RelojAMano.yo.hora {
            en(h)
        } else if seVe && !quieto {
            TimelineView(ARatos(cada: cada, dura: dura, cuadros: cuadros)) { en($0.date) }
        }
    }
    @ViewBuilder private func en(_ d: Date) -> some View {
        let t = d.timeIntervalSinceReferenceDate, u = t.truncatingRemainder(dividingBy: cada) / dura
        if u < 1 { dibujo(u, Int(t / cada)) }
    }
}

/// Lo que cambia con el reloj: en punto de cada minuto, y nada mientras no se ve.
struct CadaMinuto<C: View>: View {
    @Environment(\.seVe) private var seVe
    @ViewBuilder let dibujo: (Date) -> C
    var body: some View { TimelineView(EnPunto(parado: !seVe)) { dibujo($0.date) } }
}
struct EnPunto: TimelineSchedule {
    let parado: Bool
    func entries(from d: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        var t = d, primera = true
        return AnyIterator {
            if primera { primera = false; return d }
            if parado { return nil }
            t = Date(timeIntervalSinceReferenceDate: (t.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60 + 60); return t
        }
    }
}

// osa.swift — la Osa de la semana (25 dic 2026): siete estrellas, siete días. La que se enciende es la de un día con algo hecho
// (Dia.estrellas). Está donde antes había una Osa quieta: el menú de la ventana y la barra de arriba del Mac.
import SwiftUI

struct OsaDeLaSemana: View {
    @Environment(Modelo.self) var m
    var color = Color.white
    var body: some View {
        let dice = Self.dice(m.estrellas)
        Osa(color: color, encendidas: m.estrellas).help(dice).accessibilityHidden(false).accessibilityElement().accessibilityLabel(dice)
    }
    static func dice(_ e: [Bool]) -> String {
        let n = e.filter { $0 }.count
        switch n {
        case 0: return "Your week: each day with something done lights a star"
        case 7: return "The whole Bear! All seven days with something done"
        default: return "Your week: \(n) \(n == 1 ? "day" : "days") with something done"
        }
    }
}

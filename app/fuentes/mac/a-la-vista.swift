// a-la-vista.swift — que se note que el modo discreto está puesto (discreto.swift), y quitarlo de un toque.
import SwiftUI

/// La página, con el aviso arriba: la empuja un poco en vez de taparle algo.
struct PantallaConAviso: View {
    @Environment(Modelo.self) var m
    var body: some View {
        Pantalla().padding(.top, AvisoDiscreto.sitio(m)).overlay(alignment: .top) { AvisoDiscreto() }.animation(.snappy, value: m.discreto)
    }
}

struct AvisoDiscreto: View {
    @Environment(Modelo.self) var m
    /// Lo que ocupa. Quien coloca cosas según la ventana entera, como el mapa del bosque, tiene que contarlo.
    static func sitio(_ m: Modelo) -> CGFloat { m.discreto ? 46 : 0 }
    var body: some View {
        if m.discreto {
            HStack(spacing: 10) {
                Label("Private mode", systemImage: "eyeglasses").fontWeight(.medium)
                Button("Turn off") { m.ponerDiscreto(false) }.buttonStyle(.plain).underline().help("Show everything again (⇧⌘D)")
            }
            .font(.callout).padding(.horizontal, 14).padding(.vertical, 7).background(Tono.tinta, in: .capsule).foregroundStyle(Tono.fondo)
            .padding(.top, 10).transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

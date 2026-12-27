// retratos.swift — los osos de cerca: la cara, para las listas, y su habitación vista de frente, para la ficha.
import SwiftUI

/// La cara de un oso, en su círculo.
struct CaraDeOso: View {
    @Environment(Modelo.self) var m
    let quien: String
    var lado: CGFloat = 34, duerme = false
    var body: some View {
        let gorro = Fechas.navidad(m.ahora)
        Canvas { c, s in
            let e = s.width / 86
            var d = c
            d.scaleBy(x: e, y: e); d.translateBy(x: -67, y: gorro ? -10 : -17)
            Oso.cabeza(&d, quien, y: 0, t: 1, duerme: duerme, contento: !duerme, mira: 0, gorro: gorro)
        }
        .frame(width: lado, height: lado).background(Oso.pelaje(quien).1.opacity(0.35), in: .circle).clipShape(.circle).opacity(
            duerme ? 0.75 : 1
        ).accessibilityHidden(true)
    }
}

/// Su habitación de frente, con él dentro: trabajando, saludando si te espera o durmiendo si hace días que nadie le pide nada.
struct RetratoDeSala: View {
    @Environment(Modelo.self) var m
    @Environment(\.accessibilityReduceMotion) var quieto
    let mesa: Mesa
    var body: some View {
        let noche = Estilo.noche(m.ahora) || Estilo.yo.tema == .ciudad, gorro = Fechas.navidad(m.ahora),
            duerme = mesa.estado == .libre && mesa.dias(m.ahora) > 0
        EnMarcha(cuadros: 15) { ya in
            Canvas { c, s in
                let t = ya.timeIntervalSinceReferenceDate, w = Double(s.width), h = Double(s.height)
                let luz: Bombilla = duerme || mesa.estado == .vacia ? .tenue : .encendida
                let o = Obra(
                    c: c, v: Mirada(o: CGPoint(x: 0, y: h - 2), ancho: CGVector(dx: 1, dy: 0), fondo: CGVector(dx: 0, dy: -0.34)), luz: luz)
                o.paredes(mesa.sala, w, h, noche: noche)
                if luz == .encendida { o.resplandor(w, h, Path(CGRect(origin: .zero, size: s))) }
                o.deFrente(mesa.sala, w)
                if mesa.estado == .privada {
                    for y in stride(from: 0.0, to: h, by: 9) {
                        let r = CGRect(x: -2, y: y, width: w + 4, height: 7.4)
                        c.fill(Path(r), with: .color(Color(0xe9d3a2, 0xd8b877)));
                        c.stroke(Path(r), with: .color(.black.opacity(0.25)), lineWidth: 0.7)
                    }
                    return
                }
                guard mesa.estado != .vacia else { return }
                let gesto: Gesto = duerme ? .duerme : mesa.estado == .espera ? .saluda : mesa.sala.gesto
                var d = c
                d.translateBy(x: w * 0.5, y: h - 8); d.scaleBy(x: 1.15, y: 1.15)
                OsoEntero.dibuja(d, mesa.disfraz, Rutina.Sitio(p: .zero, gesto: gesto, hacia: 0, lleva: 1), t: quieto ? 1 : t, gorro: gorro)
            }
        }
        .accessibilityHidden(true)
    }
}

// salidas-lejos.swift — el modo mesa de Salidas: el panel grande del aeropuerto. Cada cifra es una paleta y solo gira la que cambia; detrás, por
// el ventanal, siguen despegando aviones.
#if os(macOS)
    import SwiftUI

    struct SalidasDeLejos: View {
        let d: DeLejos
        var body: some View {
            GeometryReader { g in
                let k = DeLejos.escala(g.size), s = g.size, h = d.hora.count < 5 ? "0" + d.hora : d.hora, marfil = Color(0xf4f1e6, 0xf4f1e6)
                VStack(spacing: 0) {
                    ZStack {
                        Pista(ahora: d.t, nieva: Vista.epoca(d.t) == .invierno, vuelo: AnyView(AvionQueDespega(noche: d.noche)))
                        HStack(spacing: 9 * k) {
                            ForEach(Array(h.enumerated()), id: \.offset) { i, q in
                                if q == ":" {
                                    VStack(spacing: 44 * k) {
                                        ForEach(0..<2, id: \.self) { _ in Circle().fill(marfil).frame(width: 25 * k, height: 25 * k) }
                                    }.padding(.horizontal, 13 * k)
                                } else {
                                    Paletas(texto: String(q), alto: (290 * k).rounded(), espera: Double(i) * 0.05)
                                }
                            }
                        }
                        .padding(26 * k).background(Color(0x0e0f12, 0x0e0f12), in: .rect(cornerRadius: 14 * k)).overlay {
                            RoundedRectangle(cornerRadius: 14 * k).strokeBorder(Color(0x3b3d44, 0x3b3d44), lineWidth: 3 * k)
                        }
                        .background(alignment: .top) {  // cuelga del techo
                            HStack(spacing: 420 * k) {
                                ForEach(0..<2, id: \.self) { _ in
                                    Rectangle().fill(Color(0x3b3d44, 0x3b3d44)).frame(width: 8 * k, height: 500 * k)
                                }
                            }.offset(y: -490 * k)
                        }
                        .shadow(color: .black.opacity(0.5), radius: 22 * k, y: 10 * k)
                    }.frame(height: s.height * 0.535).clipped()
                    // El rótulo amarillo, con lo de ahora
                    HStack(spacing: 24 * k) {
                        Image(systemName: "airplane.departure").font(.system(size: 42 * k, weight: .bold)).foregroundStyle(Señal.color)
                            .frame(
                                width: 84 * k, height: 84 * k
                            ).background(Señal.tinta, in: .rect(cornerRadius: 8 * k))
                        Text(d.ahora.titulo).font(.custom("HelveticaNeue-Bold", fixedSize: 58 * k)).kerning(-1.4 * k).lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Spacer(minLength: 10)
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(d.ahora.arriba).font(.custom("HelveticaNeue-Bold", fixedSize: 27 * k))
                            Text(d.ahora.detalle).font(.system(size: 23 * k, weight: .medium)).opacity(0.8).lineLimit(1).minimumScaleFactor(
                                0.6)
                        }.layoutPriority(1)
                    }
                    .foregroundStyle(Señal.tinta).padding(.horizontal, 26 * k).frame(height: 116 * k).background {
                        ZStack(alignment: .bottomLeading) {
                            Señal.color
                            if let a = d.ahora.avance {
                                Rectangle().fill(Señal.tinta).frame(width: s.width * min(1, max(0, a)), height: 9 * k)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 9 * k) {
                        let alto = (50 * k).rounded(), caben = Paletas.cuantas(s.width - 104 * k, alto), l = d.luego
                        ForEach(0..<3, id: \.self) { i in
                            let x = l.indices.contains(i) ? l[i] : nil
                            HStack(spacing: alto * 0.42) {
                                Paletas(
                                    texto: x.map { $0.hora.count < 5 ? "0" + $0.hora : $0.hora } ?? "", n: 5, alto: alto, color: Señal.color
                                )
                                Paletas(
                                    texto: x?.titulo ?? (i == 0 ? "No queda nada más" : ""), n: max(4, caben - 5 - 9 - 1), alto: alto,
                                    espera: 0.1 * Double(i))
                                Paletas(
                                    texto: x.map { $0.manana ? "Mañana" : "A su hora" } ?? "", n: 9, alto: alto,
                                    color: Color(0x9fd6a0, 0x9fd6a0))
                            }
                        }
                    }.padding(.top, 26 * k).frame(maxHeight: .infinity, alignment: .top)
                }.frame(width: s.width, height: s.height)
            }.background { Terminal() }
        }
    }
#endif

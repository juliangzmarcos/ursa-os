// salidas-hoy.swift — la portada de Salidas: el rótulo colgado delante del ventanal, el panel con el día y las tarjetas de embarque.
import SwiftUI

struct HoyEnSalidas: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("hoySin") private var sin = ""
    @State private var ancho: CGFloat = 0
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Rotulo(ancho: ancho)
                VStack(spacing: 18) {
                    AvisosDeHoy()
                    if !ParteDeHoy.quitadas(sin).contains(.dia) { PanelDeSalidas(ancho: ancho - (movil ? 28 : 48)) }
                    Barra(pista: "What do you need?")
                    if ancho >= 1040 {
                        HStack(alignment: .top, spacing: 18) {
                            VStack(spacing: 18) { PartesDeHoy([.orden, .noticias, .colocar], estrecha: false) }.frame(maxWidth: .infinity)
                            VStack(spacing: 18) { PartesDeHoy([.espera, .atras, .estudio, .promesa], estrecha: true) }.frame(
                                width: (ancho - 84) * 0.30)
                            VStack(spacing: 18) { PartesDeHoy([.cuenta, .claude, .atajos, .entrada], estrecha: true) }.frame(
                                width: (ancho - 84) * 0.28)
                        }
                    } else if ancho >= 700 {
                        HStack(alignment: .top, spacing: 18) {
                            VStack(spacing: 18) { PartesDeHoy([.orden, .cuenta, .noticias, .colocar], estrecha: true) }.frame(
                                maxWidth: .infinity)
                            VStack(spacing: 18) {
                                PartesDeHoy([.espera, .atras, .estudio, .promesa, .claude, .atajos, .entrada], estrecha: true)
                            }.frame(maxWidth: .infinity)
                        }
                    } else {
                        PartesDeHoy(
                            [.espera, .atras, .estudio, .promesa, .orden, .cuenta, .claude, .noticias, .atajos, .entrada, .colocar],
                            estrecha: true)
                    }
                }.padding(.horizontal, movil ? 14 : 24)
            }.padding(.bottom, 30)
        }
        .mide($ancho)
    }
}

/// Lo de ahora, en grande, colgado del techo con el ventanal detrás.
private struct Rotulo: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let ancho: CGFloat
    var body: some View {
        let a = LoDeArriba(m), corto = ancho < 700
        ZStack(alignment: .bottom) {
            // En el iPhone el ventanal llega arriba del todo, por detrás de la hora
            Pista(ahora: m.ahora, nieva: Vista.epoca(m.ahora) == .invierno, vuelo: AnyView(AvionQueDespega(noche: Estilo.noche(m.ahora))))
                .frame(height: (corto ? 190 : 236) + (movil ? 70 : 0)).padding(.top, movil ? -70 : 0).padding(.bottom, corto ? 40 : 34)
            VStack(spacing: 0) {
                HStack {
                    ForEach(0..<2, id: \.self) { i in
                        Rectangle().fill(Color(0x3b3d44, 0x3b3d44)).frame(width: 5, height: 300); if i == 0 { Spacer() }
                    }
                }.padding(.horizontal, 70).frame(height: 20, alignment: .bottom)
                let texto = VStack(alignment: .leading, spacing: 1) {
                    Text(a.grande).font(.custom("HelveticaNeue-Bold", fixedSize: corto ? 23 : min(38, ancho / 27))).kerning(-0.9).lineLimit(
                        2
                    ).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: corto)
                    if !a.detalle.isEmpty {
                        Text(a.detalle).font(.system(size: corto ? 13 : 15, weight: .medium)).opacity(0.78).lineLimit(2).fixedSize(
                            horizontal: false, vertical: true)
                    }
                }
                let boton = Button {
                    m.hacer(a.accion)
                } label: {
                    HStack(spacing: 8) {
                        Text(a.accion.texto); Image(systemName: "arrow.right")
                    }.font(.system(size: 14, weight: .bold)).foregroundStyle(Color(0xf4f1e6, 0xf4f1e6)).padding(.horizontal, 16).frame(
                        height: 40
                    ).background(Señal.tinta, in: .rect(cornerRadius: 5)).contentShape(.rect)
                }.buttonStyle(.plain)
                Group {
                    if corto {
                        VStack(alignment: .leading, spacing: 11) {
                            texto; boton
                        }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        HStack(spacing: 18) {
                            Image(systemName: "airplane.departure").font(.system(size: 30, weight: .bold)).foregroundStyle(Señal.color)
                                .frame(width: 60, height: 60).background(Señal.tinta, in: .rect(cornerRadius: 6));
                            texto; Spacer(minLength: 12); boton
                        }.padding(.leading, 14).padding(.trailing, 18).padding(.vertical, 13)
                    }
                }.foregroundStyle(Señal.tinta).background {
                    RoundedRectangle(cornerRadius: 7).fill(Señal.color).shadow(color: .black.opacity(0.5), radius: 10, y: 6)
                }.overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.28)).frame(height: 1.5).padding(.horizontal, 6) }
            }.padding(.horizontal, movil ? 14 : 24)
        }
        .overlay(alignment: .topLeading) {
            Text([a.fecha, a.grados].filter { !$0.isEmpty }.joined(separator: "   ")).font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(0xf4f1e6, 0xf4f1e6)).padding(.horizontal, 11).frame(height: 28).background(
                    Señal.tinta, in: .rect(cornerRadius: 4)
                ).padding(.leading, movil ? 14 : 24).padding(.top, 14)
        }
    }
}

/// El panel: cada cosa con hora es una salida.
private struct PanelDeSalidas: View {
    @Environment(Modelo.self) var m
    let ancho: CGFloat
    var body: some View {
        let hoy = m.dia.conHora(m.ahora), man = hoy.isEmpty, l = man ? m.dia.conHora(m.ahora.addingTimeInterval(86400)) : hoy
        let alto: CGFloat = ancho < 560 ? 23 : 27, caben = Paletas.cuantas(ancho - 36, alto), puerta = caben >= 50 ? min(12, caben / 5) : 0,
            estado = caben >= 34 ? 14 : 0
        let destino = caben - 5 - puerta - estado - (1 + (puerta > 0 ? 1 : 0) + (estado > 0 ? 1 : 0))
        let quedan = Dictionary(m.dia.pendientes(m.ahora, papel: m.papelHoy).map { ($0.evento.id, $0.minutos) }) { a, _ in a }
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "airplane.departure").font(.system(size: 17, weight: .bold)).foregroundStyle(Señal.color)
                Text(man ? "Tomorrow’s departures" : "Today’s departures").font(.custom("HelveticaNeue-Bold", fixedSize: 19)).kerning(-0.3)
                    .accessibilityAddTraits(.isHeader);
                Spacer(minLength: 0)
                Paletas(
                    texto: Fechas.hora(m.ahora).count < 5 ? "0" + Fechas.hora(m.ahora) : Fechas.hora(m.ahora), alto: 28, color: Señal.color)
            }.padding(.bottom, 13)
            fila(alto, destino, puerta, estado) { t, _ in
                AnyView(Text(t).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Señal.color))
            }.accessibilityHidden(true).frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(l.enumerated()), id: \.element.id) { i, e in
                    let (dice, k) = man ? ("On time", Color(0xf4f1e6, 0xf4f1e6)) : Self.estado(e, m.ahora, quedan[e.id]),
                        ya = !man && e.fin <= m.ahora && quedan[e.id] == nil
                    ConFicha(SinEstilo()) {
                        e.ficha
                    } etiqueta: {
                        HStack(spacing: Paletas.ancho(alto) + 3) {
                            Paletas(
                                texto: Fechas.hora(e.inicio).count < 5 ? "0" + Fechas.hora(e.inicio) : Fechas.hora(e.inicio), n: 5,
                                alto: alto, color: ya ? Self.apagado : Señal.color, espera: Double(i) * 0.12)
                            Paletas(
                                texto: e.titulo
                                    + (e.detalle.isEmpty || e.titulo.count + e.detalle.count + 2 > destino ? "" : ": " + e.detalle),
                                n: destino, alto: alto, color: ya ? Self.apagado : Color(0xf4f1e6, 0xf4f1e6), espera: Double(i) * 0.12 + 0.1
                            )
                            if puerta > 0 {
                                Paletas(
                                    texto: e.lugar, n: puerta, alto: alto, color: ya ? Self.apagado : Color(0xf4f1e6, 0xf4f1e6),
                                    espera: Double(i) * 0.12 + 0.3)
                            }
                            if estado > 0 { Paletas(texto: dice, n: estado, alto: alto, color: k, espera: Double(i) * 0.12 + 0.4) }
                        }
                    }.accessibilityLabel("\(Fechas.hora(e.inicio)), \(e.titulo), \(e.lugar.isEmpty ? "" : e.lugar + ", ")\(dice)")
                }
                // Un panel de verdad tiene más filas que vuelos. Si no hay ninguno, lo dice la primera
                ForEach(l.count..<max(l.count, 5), id: \.self) { i in
                    let libre = l.isEmpty && i == 0
                    HStack(spacing: Paletas.ancho(alto) + 3) {
                        Paletas(texto: "", n: 5, alto: alto)
                        Paletas(texto: libre ? "Nothing with a time" : "", n: destino, alto: alto, color: Color(0xf4f1e6, 0xf4f1e6))
                        if puerta > 0 { Paletas(texto: "", n: puerta, alto: alto) }
                        if estado > 0 { Paletas(texto: libre ? "Free" : "", n: estado, alto: alto, color: Self.verde) }
                    }.accessibilityElement(children: .ignore).accessibilityLabel("Nothing with a time").accessibilityHidden(!libre)
                }
            }.padding(.top, 7).frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Color(0xf4f1e6, 0xf4f1e6)).padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 10).fill(Color(0x08090b, 0x08090b)).strokeBorder(Color(0x33353c, 0x33353c), lineWidth: 2).shadow(
                color: .black.opacity(0.5), radius: 10, y: 6)
        }
    }
    private static let apagado = Color(0x74736c, 0x74736c)
    private static let verde = Color(0x7fe3a0, 0x7fe3a0)
    /// En qué está cada salida.
    private static func estado(_ e: Evento, _ t: Date, _ falta: Int?) -> (String, Color) {
        let rojo = Color(0xff7a66, 0xff7a66), crema = Color(0xf4f1e6, 0xf4f1e6),
            min = Int(e.inicio.timeIntervalSince(t) / 60)
        if e.inicio <= t, t < e.fin { return ("Boarding", verde) }
        if e.fin <= t { return falta.map { ("\($0) min left", rojo) } ?? ("Departed", apagado) }
        if min <= 15 { return ("Last call", rojo) }
        return min <= 90 ? ("In \(min) min", Señal.color) : ("On time", crema)
    }
    private func fila(_ alto: CGFloat, _ d: Int, _ p: Int, _ e: Int, _ que: @escaping (String, Int) -> AnyView) -> some View {
        HStack(spacing: Paletas.ancho(alto) + 3) {
            ForEach([("Time", 5), ("To", d), ("Gate", p), ("Status", e)].filter { $0.1 > 0 }, id: \.0) { t, n in
                que(t, n).frame(width: Paletas.medida(n, alto), alignment: .leading)
            }
        }
    }
}

/// Un avión que despega cada medio minuto y cruza el ventanal.
struct AvionQueDespega: View {
    let noche: Bool
    var body: some View {
        Deriva(clave: "vuelo \(noche)") { s in
            let e = 0.34 * s.height / 210, w = 264 * e, h = 110 * e, de = noche
            guard
                let im = CGImage.de(
                    Canvas { c, t in Pista.avion(c, CGPoint(x: t.width / 2, y: 70 * e), e, Color(0xe0a400, 0xe0a400), de, false) }.frame(
                        width: w, height: h))
            else { return [] }
            let l = CALayer(im, CGRect(x: 0, y: 0, width: w, height: h)), n = 24, vuela = 22.0, cada = 34.0;
            l.anchorPoint = CGPoint(x: 0.5, y: 70 / 110)
            let u = (0...n).map { Double($0) / Double(n) }, momentos = u.map { $0 * vuela / cada } + [1]
            let camino = u.map { CGPoint(x: -w / 2 + (s.width + w) * $0, y: s.height * (0.50 - 0.42 * pow($0, 1.6))) }
            l.lleva("position", (camino + [camino[n]]) as [Any], cada, desde: 0.40, tiempos: momentos)
            l.lleva("transform.rotation.z", (u + [1]).map { -9 * min(1, $0 * 2) * .pi / 180 }, cada, desde: 0.40, tiempos: momentos)
            if noche {
                let roja = CALayer(0xff5a4a, CGRect(x: w / 2 - 2, y: 70 * e - 2, width: 5, height: 5), 2.5);
                roja.lleva("opacity", [1, 0], 1.42, aSaltos: true, cuadros: 8); l.addSublayer(roja)
            }
            return [l]
        }
    }
}

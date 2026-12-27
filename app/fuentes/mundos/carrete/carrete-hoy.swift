// carrete-hoy.swift — la portada de Carrete: la foto del día, en papel o proyectada en la pared, con lo de ahora al lado; y el día revelado en
// una hoja de contactos, con lo que toca rodeado con el lápiz graso.
import SwiftUI

struct HoyEnCarrete: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("hoySin") private var sin = ""
    @State private var ancho: CGFloat = 0
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Arriba(ancho: ancho - (movil ? 28 : 56))
                AvisosDeHoy()
                if ParteDeHoy.dia.sale(m, sin: sin, movil: movil) { HojaDeContactos(ancho: ancho - (movil ? 28 : 56)) }
                Barra(pista: "What do you need?")
                if ancho >= 1040 {
                    HStack(alignment: .top, spacing: 22) {
                        VStack(spacing: 24) { PartesDeHoy([.orden, .noticias, .colocar], estrecha: false) }.frame(maxWidth: .infinity)
                        VStack(spacing: 24) { PartesDeHoy([.espera, .atras, .estudio, .promesa], estrecha: true) }.frame(
                            width: (ancho - 100) * 0.30)
                        VStack(spacing: 24) { PartesDeHoy([.cuenta, .claude, .atajos, .entrada], estrecha: true) }.frame(
                            width: (ancho - 100) * 0.28)
                    }
                } else if ancho >= 700 {
                    HStack(alignment: .top, spacing: 22) {
                        VStack(spacing: 24) { PartesDeHoy([.orden, .cuenta, .noticias, .colocar], estrecha: true) }.frame(
                            maxWidth: .infinity)
                        VStack(spacing: 24) {
                            PartesDeHoy([.espera, .atras, .estudio, .promesa, .claude, .atajos, .entrada], estrecha: true)
                        }.frame(
                            maxWidth: .infinity)
                    }
                } else {
                    PartesDeHoy(
                        [.espera, .atras, .estudio, .promesa, .orden, .cuenta, .claude, .noticias, .atajos, .entrada, .colocar],
                        estrecha: true)
                }
                #if os(iOS)
                    Enlace()
                #endif
            }
            .padding(.horizontal, movil ? 14 : 28).padding(.top, movil ? 12 : 26).padding(.bottom, 34)
        }
        .mide($ancho)
    }
}

/// La foto y, a su lado, qué hay ahora.
private struct Arriba: View {
    @Environment(Modelo.self) var m
    @Environment(\.colorScheme) var luz
    let ancho: CGFloat
    var body: some View {
        let c = CuartoOscuro.yo.copia, forma = c?.forma ?? 1.5, uno = ancho < 620
        // Entera, sin recortar: en papel o en la pared, una foto de pie sigue de pie
        let alto = uno ? min(300, ancho / forma) : min(330, ancho * 0.50 / forma), w = min(ancho, alto * forma)
        let orden =
            uno ? AnyLayout(VStackLayout(alignment: .leading, spacing: 22)) : AnyLayout(HStackLayout(alignment: .center, spacing: 40))
        orden {
            LaFoto(copia: c, ancho: w, alto: alto, dia: m.ahora).frame(maxWidth: uno ? .infinity : nil)
            texto(uno).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, uno ? 4 : 12).onAppear { CuartoOscuro.yo.pide() }
        .background(alignment: .trailing) {
            if luz == .dark, !uno { HazConPolvo(foto: CGSize(width: w, height: alto)).padding(.trailing, -28) }
        }
    }
    private func texto(_ uno: Bool) -> some View {
        let a = LoDeArriba(m)
        return VStack(alignment: .leading, spacing: 9) {
            Text([a.fecha, a.grados].filter { !$0.isEmpty }.joined(separator: ", ")).font(.borde(15)).foregroundStyle(Tono.acento)
            Text(a.grande).font(.custom("Futura-Medium", fixedSize: uno ? 27 : min(40, max(27, ancho / 27)))).kerning(-0.6).lineLimit(4)
                .minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
            if !a.detalle.isEmpty {
                Text(a.detalle).font(.system(size: 15.5)).foregroundStyle(.secondary).lineLimit(3).fixedSize(
                    horizontal: false, vertical: true)
            }
            if !a.todoElDia.isEmpty { Text(a.todoElDia.joined(separator: ", ")).font(.system(size: 14, weight: .medium)).lineLimit(2) }
            Button {
                m.hacer(a.accion)
            } label: {
                Text(a.accion.texto)
            }.buttonStyle(BotonPanel(fuerte: true)).fixedSize().padding(.top, 9)
        }
    }
}

/// De día, una copia en papel encima de otras dos del mismo carrete. De noche, la pared iluminada.
private struct LaFoto: View {
    @Environment(\.colorScheme) var luz
    let copia: CuartoOscuro.Copia?, ancho: CGFloat, alto: CGFloat, dia: Date
    var body: some View {
        let oscuro = luz == .dark, margen: CGFloat = oscuro ? 0 : 10
        ZStack {
            if oscuro {
                // La luz que rebota alrededor. Con una máscara y no con «blur»: cuesta lo mismo que una foto quieta
                if let b = copia?.borrosa {
                    Image(decorative: b, scale: 1).resizable().interpolation(.high).frame(width: ancho * 1.5, height: alto * 1.62).mask {
                        EllipticalGradient(
                            stops: [
                                .init(color: .black, location: 0.5), .init(color: .black.opacity(0.35), location: 0.74),
                                .init(color: .clear, location: 1),
                            ],
                            endRadiusFraction: 0.5)
                    }.opacity(0.8)
                }
            } else {
                let otras = Array(CuartoOscuro.yo.tira(3).dropFirst().enumerated())
                ForEach(otras, id: \.offset) { i, e in
                    FotoChica(estilo: e, trozo: i).padding(margen).background(Color(0xfdfcf9, 0xfdfcf9)).frame(
                        width: ancho * 0.86, height: alto * 0.88
                    )
                    .shadow(color: .black.opacity(0.26), radius: 5, y: 3).rotationEffect(.degrees(i == 0 ? 4.2 : -5.4)).offset(
                        x: i == 0 ? ancho * 0.08 : -ancho * 0.06, y: i == 0 ? alto * 0.05 : -alto * 0.01)
                }
            }
            Group {
                if let im = copia?.entera {
                    Image(decorative: im, scale: 1).resizable().interpolation(.high).scaledToFill()
                } else {
                    Color(0x26242a, 0x26242a)
                }
            }
            .frame(width: max(1, ancho - margen * 2), height: max(1, alto - margen * 2)).clipped().allowsHitTesting(false)
            .overlay(alignment: .bottomTrailing) {
                Fechador(dia: dia, alto: min(17, max(11, ancho / 30))).padding(.trailing, 14).padding(.bottom, 12)
            }
            .overlay {
                if oscuro {
                    // Un proyector ilumina más el centro que las esquinas
                    RadialGradient(
                        colors: [.white.opacity(0.07), .black.opacity(0.30)], center: .center, startRadius: 30, endRadius: ancho * 0.62)
                }
            }
            .padding(margen).background { if !oscuro { Color(0xfdfcf9, 0xfdfcf9).shadow(color: .black.opacity(0.32), radius: 10, y: 7) } }
        }
        .frame(width: ancho, height: alto).accessibilityElement(children: .ignore).accessibilityLabel("Today’s photo")
        .accessibilityAddTraits(.isImage)
    }
}

/// El haz que sale de la derecha y el polvo que se ve flotar en él.
private struct HazConPolvo: View {
    let foto: CGSize
    private static func haz(_ s: CGSize, _ foto: CGSize, _ f: Double) -> Path {
        let o = CGPoint(x: s.width + 26, y: s.height * 0.62), a = (s.height - foto.height) / 2, b = a + foto.height
        return Path {
            $0.move(to: o); $0.addLine(to: CGPoint(x: foto.width, y: a + foto.height * f));
            $0.addLine(to: CGPoint(x: foto.width, y: b - foto.height * f)); $0.closeSubpath()
        }
    }
    var body: some View {
        ZStack {
            Canvas { c, s in  // unos dentro de otros: así el borde se deshace
                for i in 0..<9 {
                    c.fill(
                        Self.haz(s, foto, Double(i) * 0.022 - 0.03),
                        with: .linearGradient(
                            Gradient(colors: [.white.opacity(0.026), .white.opacity(0.002)]),
                            startPoint: CGPoint(x: s.width + 26, y: s.height * 0.62),
                            endPoint: CGPoint(x: foto.width, y: s.height * 0.62)))
                }
            }
            Deriva(clave: "polvo \(Int(foto.width))x\(Int(foto.height))") { s in
                var d = Dado(5); let x = foto.width, aire = CALayer(), solo = CAShapeLayer(); aire.frame = CGRect(origin: .zero, size: s)
                solo.path = Self.haz(s, foto, 0).cgPath; aire.mask = solo
                aire.sublayers = (0..<46).map { _ in
                    let f = d.tira(), v = d.entre(-7, 7), px = x + (s.width - x) * f, cae = d.entre(2, 7), r = d.entre(0.6, 1.9),
                        dura = s.height / cae
                    let l = CALayer(0xffffff, CGRect(x: 0, y: 0, width: r * 2, height: r * 2), r)
                    l.lleva(
                        "position",
                        (0...40).map { i -> Any in
                            let t = Double(i) / 40 * dura; return CGPoint(x: px + sin(t * 0.25 + f * 40) * v, y: t * cae)
                        }, dura, desde: d.tira(), cuadros: 15)
                    l.lleva(
                        "opacity", (0...12).map { 0.10 + 0.30 * abs(sin(Double($0) / 12 * Double.pi)) }, Double.pi / 0.4, desde: d.tira(),
                        cuadros: 8);
                    return l
                }
                return [aire]
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// El día en una hoja de contactos: cada cosa con hora es un fotograma. Lo de ahora, rodeado; lo pasado, apagado.
private struct HojaDeContactos: View {
    @Environment(Modelo.self) var m
    let ancho: CGFloat
    var body: some View {
        let hoy = m.dia.conHora(m.ahora), man = hoy.isEmpty, l = man ? m.dia.conHora(m.ahora.addingTimeInterval(86400)) : hoy
        let caben = max(2, Int((ancho - 40) / 168)),
            filas = l.isEmpty ? [] : stride(from: 0, to: l.count, by: caben).map { Array(l[$0..<min($0 + caben, l.count)]) }
        let sig = man ? nil : hoy.first { $0.fin > m.ahora }?.id
        VStack(spacing: 9) {
            ForEach(Array(filas.enumerated()), id: \.offset) { n, f in
                HStack(spacing: 5) {
                    // La cola de la película, con lo que es
                    Text(n > 0 ? "" : man ? "TOMORROW" : "TODAY").font(.borde(12)).kerning(1).foregroundStyle(Pelicula.borde).fixedSize()
                        .rotationEffect(.degrees(-90))
                        .frame(width: 26).accessibilityLabel(man ? "Tomorrow" : "Your day").accessibilityHidden(n > 0)
                    ForEach(Array(f.enumerated()), id: \.element.id) { i, e in
                        ConFicha(SinEstilo()) {
                            e.ficha
                        } etiqueta: {
                            Contacto(e: e, n: n * caben + i, ahora: man ? .distantPast : m.ahora, sigue: e.id == sig)
                        }
                    }
                    // Si la última fila va más corta, la película sigue sin exponer
                    if f.count < caben, filas.count > 1 {
                        ForEach(f.count..<caben, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                    }
                }
                .padding(.vertical, 15).padding(.trailing, 14).padding(.leading, 6).background {
                    Tira(eje: .horizontal, paso: 13, hueco: CGSize(width: 6.6, height: 5), margen: 4.4, desde: 6).fill(
                        Pelicula.negro, style: FillStyle(eoFill: true)
                    ).shadow(color: .black.opacity(0.3), radius: 7, y: 4)
                }
            }
        }
    }
}

private struct Contacto: View {
    @Environment(\.colorScheme) var luz
    let e: Evento, n: Int, ahora: Date, sigue: Bool
    var body: some View {
        let ya = e.fin <= ahora, color = Tono.de(e.tipo).siempre(.dark)
        ZStack(alignment: .topLeading) {
            // Emulsión del color de lo que es, con más luz por un lado
            Rectangle().fill(
                LinearGradient(
                    colors: [color.mix(with: .black, by: 0.36), color.mix(with: .black, by: 0.70)], startPoint: .topTrailing,
                    endPoint: .bottomLeading))
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(Fechas.hora(e.inicio)).font(.custom("Futura-Medium", fixedSize: 19)).monospacedDigit()
                    Text("a " + Fechas.hora(e.fin)).font(.borde(12)).opacity(0.72)
                }
                Spacer(minLength: 0)
                Text(e.titulo).font(.system(size: 13.5, weight: .semibold)).lineLimit(2).multilineTextAlignment(.leading)
                    .minimumScaleFactor(0.85)
                if !e.lugar.isEmpty { Text(e.lugar).font(.system(size: 11.5)).opacity(0.78).lineLimit(1) }
            }.foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 8)
            Color.black.opacity(ya ? 0.52 : 0)
        }
        .frame(maxWidth: .infinity, minHeight: 92, maxHeight: 92).clipShape(.rect(cornerRadius: 2))
        .overlay(alignment: .topTrailing) {
            Text("\(n / 2 + 1)\(n % 2 == 1 ? "A" : "")").font(.borde(10.5)).foregroundStyle(Pelicula.borde).padding(.trailing, 6).padding(
                .top, 5
            )
            .accessibilityHidden(true)
        }
        .overlay {
            if sigue {
                Trazo(que: .rodeo, semilla: n + 6, grosor: 3.6, color: Tono.acento.siempre(.dark)).padding(.horizontal, -9).padding(
                    .vertical, -10)
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(
            "\(Fechas.hora(e.inicio)), \(e.titulo)" + (e.lugar.isEmpty ? "" : ", " + e.lugar) + (ya ? ", already over" : ""))
    }
}

// carrete.swift — el mundo Carrete: la mesa de un fotógrafo, con las fotos de quien lo usa. El menú es una tira de película; los bloques, copias
// en papel con su título en cinta Dymo; una cuenta atrás, una diapositiva. De día, sobre la mesa de luz; de noche, con el proyector encendido.
import SwiftUI

struct MundoCarrete: Mundo {
    func ventana(_ dentro: AnyView) -> AnyView { AnyView(VentanaDeCarrete(dentro: dentro)) }
    func fondo(_ s: Modelo.Seccion) -> AnyView { AnyView(MesaDeLuz()) }
    func noche(_ dia: Date) -> AnyView { AnyView(SalaDeProyeccion()) }
    /// Un marco de diapositiva.
    func cajaDeNoche() -> AnyView {
        let r = RoundedRectangle(cornerRadius: 7)
        return AnyView(r.fill(Color(0x17161a, 0x17161a).opacity(0.93)).overlay { r.strokeBorder(.white.opacity(0.16)) })
    }
    #if os(macOS)
        func deLejos(_ d: DeLejos) -> AnyView { AnyView(CarreteDeLejos(d: d)) }
    #endif
    func hoy() -> AnyView { AnyView(HoyEnCarrete()) }

    func bloque(_ b: Cuadro) -> AnyView { AnyView(CopiaConTitulo(b: b)) }
    func caja(_ color: Color?, _ radio: CGFloat) -> AnyView { AnyView(PapelDeFoto()) }
    func titulo(_ texto: String, _ nota: String) -> AnyView {
        AnyView(
            NombreYNota(alineado: .center, debajo: 7, nota: nota.isEmpty ? nil : Text(nota).font(.system(size: 14))) {
                Dymo(texto, alto: 38, color: Tono.acento, tinta: Tono.sobre)
            }.padding(.leading, 2))
    }
    /// Un gomet de color, de los de marcar las copias.
    func etiqueta(_ texto: Text, _ color: Color) -> AnyView {
        AnyView(
            HStack(spacing: 5) {
                Circle().fill(color).overlay(alignment: .topLeading) { Circle().fill(.white.opacity(0.4)).frame(width: 3).padding(1.4) }
                    .frame(width: 9, height: 9)
                texto.font(.borde(12.5)).foregroundStyle(.secondary)
            }.lineLimit(1).fixedSize())
    }
    /// Una diapositiva con el símbolo en la ventana.
    func icono(_ simbolo: String, _ color: Color, _ lado: CGFloat) -> AnyView {
        AnyView(
            ZStack {
                RoundedRectangle(cornerRadius: lado * 0.13).fill(Pelicula.marco).overlay {
                    RoundedRectangle(cornerRadius: lado * 0.13).strokeBorder(Tono.linea, lineWidth: 1)
                }
                Rectangle().fill(color.opacity(0.2)).padding(.horizontal, lado * 0.13).padding(.vertical, lado * 0.17)
                Image(systemName: simbolo).font(.system(size: lado * 0.38, weight: .semibold)).foregroundStyle(color)
            }.frame(width: lado, height: lado))
    }
    func boton(_ b: BotonCrudo) -> AnyView {
        let r = RoundedRectangle(cornerRadius: 3)
        switch b.clase {
        case .fuerte:
            return AnyView(
                b.texto.font(.custom("Futura-Medium", fixedSize: 14)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 14).frame(
                    maxWidth: .infinity, minHeight: 36
                ).foregroundStyle(Tono.sobre).background { r.fill(Tono.acento).brightness(b.encima ? 0.06 : 0) }.opacity(
                    b.pulsado ? 0.75 : 1
                )
                .contentShape(.rect))
        case .panel:
            // Una copia suelta: al pasar por encima, se levanta de la mesa
            return AnyView(
                b.texto.font(.system(size: 13, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 12).frame(
                    maxWidth: .infinity, minHeight: 36, alignment: .leading
                ).background {
                    r.fill(Pelicula.marco).overlay { r.strokeBorder(Tono.linea, lineWidth: 1) }.shadow(
                        color: .black.opacity(b.encima ? 0.28 : 0.10), radius: b.encima ? 6 : 1.5, y: b.encima ? 4 : 1)
                }.offset(y: b.encima && !b.pulsado ? -1 : 0).contentShape(.rect))
        case .mini:
            let c = b.color ?? Tono.tinta
            return AnyView(
                b.texto.font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize().padding(.horizontal, 10).frame(height: 24)
                    .foregroundStyle(b.encima ? Tono.carta : c).background { r.fill(b.encima ? c : c.opacity(0.08)) }.overlay {
                        r.strokeBorder(c.opacity(b.encima ? 0 : 0.42), lineWidth: 1)
                    }.opacity(b.pulsado ? 0.7 : 1).contentShape(.rect))
        case .fila:
            return AnyView(
                b.texto.contentShape(.rect).padding(.horizontal, 8).background(
                    Tono.acento.opacity(b.pulsado ? 0.20 : b.encima ? 0.10 : 0), in: r
                ).padding(.horizontal, -8))
        }
    }
    /// Las cuatro esquinas de enfocar. Enfocado, está hecho.
    func casilla(_ color: Color, encima: Bool) -> AnyView {
        AnyView(
            Esquinas(largo: 5.5).stroke(encima ? color : Tono.tinta.opacity(0.6), style: StrokeStyle(lineWidth: 1.6, lineCap: .square))
                .padding(1)
                .overlay { if encima { Image(systemName: "checkmark").font(.system(size: 9.5, weight: .black)).foregroundStyle(color) } }
                .frame(width: 20, height: 20).contentShape(.rect))
    }
    /// El visor: al escribir, enfoca.
    func escribir(_ campo: AnyView, simbolo: String, activo: Bool, compacta: Bool) -> AnyView {
        AnyView(
            HStack(spacing: 11) {
                Image(systemName: simbolo).font(.system(size: 14, weight: .medium)).foregroundStyle(activo ? Tono.acento : .secondary)
                    .frame(
                        width: 20)
                campo
            }
            .padding(.leading, 17).padding(.trailing, 13).frame(minHeight: compacta ? 40 : 48).background { PapelDeFoto() }.overlay {
                Esquinas(largo: 11).stroke(
                    activo ? Tono.acento : Tono.tinta.opacity(0.42), style: StrokeStyle(lineWidth: activo ? 2.4 : 1.5, lineCap: .square)
                ).padding(6).allowsHitTesting(false)
            })
    }
    func numero(_ n: Int) -> AnyView { AnyView(Fotograma(n: n)) }
    func raya() -> AnyView { AnyView(Rectangle().fill(Tono.linea).frame(height: 1).frame(maxWidth: .infinity)) }
    func anillo(_ v: Double, _ color: Color, _ grosor: CGFloat, _ centro: AnyView) -> AnyView {
        AnyView(Objetivo(v: v, color: color, grosor: grosor).overlay { centro })
    }
    /// Pegado con cuatro cantoneras, como en un álbum.
    func hueco(_ dentro: AnyView, _ color: Color?, _ radio: CGFloat) -> AnyView {
        AnyView(
            dentro.padding(13).frame(maxWidth: .infinity, alignment: .leading).background {
                (color ?? Tono.tinta).opacity(color == nil ? 0.045 : 0.10)
            }
            .overlay { Cantoneras().fill(color ?? Tono.tinta.opacity(0.8)).allowsHitTesting(false) })
    }
    func cuenta(_ c: DiasPara) -> AnyView {
        AnyView(
            HStack(spacing: 13) {
                Diapositiva(dias: c.dias, palabra: c.palabra, color: c.color, primera: c.primera)
                LineasDeCuenta(c: c)
            }.padding(.vertical, 2))
    }
    func pestana(_ texto: String, elegida: Bool, encima: Bool) -> AnyView {
        AnyView(
            Text(texto).font(.custom("Futura-Medium", fixedSize: 13)).foregroundStyle(
                elegida ? Color(0x18181b, 0x18181b) : Color(0xf3f0ea, 0xf3f0ea).opacity(encima ? 1 : 0.8)
            ).padding(.horizontal, 13).frame(height: 25).background(elegida ? Pelicula.luz : .white.opacity(encima ? 0.14 : 0.05))
                .contentShape(.rect))
    }
    /// Un trozo de tira.
    func pestanas(_ dentro: AnyView) -> AnyView {
        AnyView(
            dentro.padding(.horizontal, 5).padding(.vertical, 8).background {
                Tira(eje: .horizontal, paso: 9, hueco: CGSize(width: 4.6, height: 3), margen: 2.4).fill(
                    Pelicula.negro, style: FillStyle(eoFill: true))
            })
    }
    /// El mando de la cámara: con el punto rojo a la vista, encendido.
    func interruptor(_ si: Bool, encima: Bool) -> AnyView {
        let r = RoundedRectangle(cornerRadius: 4)
        return AnyView(
            r.fill(Pelicula.negro).frame(width: 40, height: 22).overlay(alignment: .leading) {
                Circle().fill(Color(0xff4b3a, 0xff4b3a)).frame(width: 7, height: 7).padding(.leading, 6.5).opacity(si ? 1 : 0)
            }.overlay(alignment: si ? .trailing : .leading) {
                RoundedRectangle(cornerRadius: 3).fill(Color(0xe9e7e2, 0xcfccc6)).frame(width: 19, height: 18).overlay {
                    HStack(spacing: 2.5) {
                        ForEach(0..<3, id: \.self) { _ in Rectangle().fill(.black.opacity(0.28)).frame(width: 1, height: 10) }
                    }
                }.padding(2)
            }.overlay { r.strokeBorder(.white.opacity(encima ? 0.35 : 0.12), lineWidth: 1) })
    }
}

/// La película: el soporte, la letra naranja de los bordes y la luz que la atraviesa. Iguales de día y de noche.
enum Pelicula {
    static let negro = Color(0x151315, 0x070607)
    static let borde = Color(0xf5a742, 0xf5a742)
    static let luz = Color(0xfbf6ea, 0xfbf6ea)
    /// El cartón de las diapositivas.
    static let marco = Color(0xfdfcf9, 0x2b2a2f)
}
extension Font {
    /// La letra estrecha de los bordes y de la cinta.
    static func borde(_ t: CGFloat) -> Font { .custom("DINAlternate-Bold", fixedSize: t) }
}

// ---------------------------------------------------------------- las piezas

/// Cinta Dymo: plástico de color con las letras en relieve. Va en mayúsculas porque la máquina no tiene otras.
struct Dymo: View {
    let texto: String, alto: CGFloat
    var color = Color(0x232228, 0x45434c), tinta = Color.white
    init(_ t: String, alto: CGFloat = 23, color: Color? = nil, tinta: Color? = nil) {
        texto = t; self.alto = alto
        if let color { self.color = color }
        if let tinta { self.tinta = tinta }
    }
    var body: some View {
        Text(verbatim: texto.uppercased()).font(.borde(alto * 0.56)).kerning(alto * 0.062).lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(tinta)
            .shadow(color: tinta.opacity(0.55), radius: 0.7).padding(.leading, alto * 0.42).padding(.trailing, alto * 0.36).frame(
                height: alto
            )
            .background {
                color.overlay {
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.28), location: 0), .init(color: .white.opacity(0.05), location: 0.16),
                            .init(color: .clear, location: 0.6), .init(color: .black.opacity(0.22), location: 1),
                        ], startPoint: .top, endPoint: .bottom)
                }.clipShape(.rect(cornerRadius: 1.5)).shadow(color: .black.opacity(0.3), radius: 1.6, y: 1.2)
            }.accessibilityLabel(texto).accessibilityAddTraits(.isHeader)
    }
}

/// El papel de las copias: casi sin redondear, con su sombra sobre la mesa.
struct PapelDeFoto: View {
    @Environment(\.colorScheme) var luz
    var body: some View {
        let r = RoundedRectangle(cornerRadius: 3)
        r.fill(Tono.carta).overlay { r.strokeBorder(luz == .dark ? .white.opacity(0.09) : .black.opacity(0.05), lineWidth: 1) }
            .shadow(color: .black.opacity(luz == .dark ? 0.5 : 0.10), radius: 1, y: 1).shadow(
                color: .black.opacity(luz == .dark ? 0.4 : 0.13), radius: 11, y: 6)
    }
}

/// Un bloque: la copia, con el título en su cinta, pegada en el borde de arriba.
private struct CopiaConTitulo: View {
    let b: Cuadro
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { b.contenido }
            .padding(.horizontal, 17).padding(.top, b.titulo == nil ? 16 : 29).padding(.bottom, 17).frame(
                maxWidth: .infinity, alignment: .topLeading
            )
            .background { PapelDeFoto() }
            .overlay(alignment: .topLeading) {
                if let t = b.titulo {
                    Dymo(t, color: b.color == nil ? nil : Tono.acento, tinta: b.color == nil ? nil : Tono.sobre).rotationEffect(
                        .degrees(Pulso.azar(t.count, 3) * 0.7), anchor: .leading
                    ).padding(.trailing, b.nota.isEmpty ? 16 : 100).offset(x: 13, y: -8)
                }
            }
            .overlay(alignment: .topTrailing) {
                Text(b.nota).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1).padding(.trailing, 17).padding(.top, 8)
            }
            .padding(.top, b.titulo == nil ? 0 : 8)
    }
}

/// Las esquinas de un rectángulo: el recuadro de enfocar.
struct Esquinas: Shape {
    let largo: CGFloat
    func path(in r: CGRect) -> Path {
        Path { p in
            for (x, y, a, b) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1, 1), (r.maxX, r.maxY, -1, -1), (r.minX, r.maxY, 1, -1)] {
                p.move(to: CGPoint(x: x, y: y + largo * b)); p.addLine(to: CGPoint(x: x, y: y));
                p.addLine(to: CGPoint(x: x + largo * a, y: y))
            }
        }
    }
}
private struct Cantoneras: Shape {
    func path(in r: CGRect) -> Path {
        let l = 11.0
        return Path { p in
            for (x, y, a, b) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1, 1), (r.maxX, r.maxY, -1, -1), (r.minX, r.maxY, 1, -1)] {
                p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x + l * a, y: y)); p.addLine(to: CGPoint(x: x, y: y + l * b));
                p.closeSubpath()
            }
        }
    }
}

/// Un trozo de película, con sus agujeros de verdad: por ellos se ve la mesa. Se rellena con `eoFill`.
struct Tira: Shape {
    let eje: Axis, paso: CGFloat, hueco: CGSize, margen: CGFloat
    /// Desde dónde se cuentan los agujeros, para que casen con los fotogramas.
    var desde: CGFloat = 0
    func path(in r: CGRect) -> Path {
        Path { p in
            p.addRect(r)
            guard paso > 3 else { return }
            let largo = eje == .vertical ? r.height : r.width, k = hueco.width * 0.24
            var a = (desde.truncatingRemainder(dividingBy: paso)) - paso
            while a < largo {
                let c = a + (paso - (eje == .vertical ? hueco.height : hueco.width)) / 2
                for lado in 0..<2 {
                    let h =
                        eje == .vertical
                        ? CGRect(
                            x: lado == 0 ? r.minX + margen : r.maxX - margen - hueco.width, y: r.minY + c, width: hueco.width,
                            height: hueco.height)
                        : CGRect(
                            x: r.minX + c, y: lado == 0 ? r.minY + margen : r.maxY - margen - hueco.height, width: hueco.width,
                            height: hueco.height)
                    if r.contains(h) { p.addRoundedRect(in: h, cornerSize: CGSize(width: k, height: k)) }
                }
                a += paso
            }
        }
    }
}

/// El número de una lista: su fotograma. El primero, con luz detrás.
private struct Fotograma: View {
    let n: Int
    var body: some View {
        Text("\(n)").font(.borde(15)).foregroundStyle(n == 1 ? Color(0x18181b, 0x18181b) : Pelicula.borde).frame(width: 30, height: 18)
            .background(
                n == 1 ? Pelicula.luz : .clear
            ).padding(.vertical, 6).background {
                Tira(eje: .horizontal, paso: 6, hueco: CGSize(width: 3, height: 2.4), margen: 1.8).fill(
                    Pelicula.negro, style: FillStyle(eoFill: true))
            }
    }
}

/// El objetivo visto de frente: lo hecho, en la escala; y el punto rojo, por donde va.
private struct Objetivo: View {
    let v: Double, color: Color, grosor: CGFloat
    var body: some View {
        Canvas { c, s in
            let l = min(s.width, s.height), o = CGPoint(x: s.width / 2, y: s.height / 2), r = l / 2 - 1, f = min(1, max(0, v)),
                g = max(3, grosor * 0.62)
            // El moleteado de fuera
            for i in 0..<72 {
                let a = Double(i) / 72 * 2 * .pi
                c.stroke(
                    Path {
                        $0.move(to: CGPoint(x: o.x + r * cos(a), y: o.y + r * sin(a)))
                        $0.addLine(to: CGPoint(x: o.x + (r - 3.4) * cos(a), y: o.y + (r - 3.4) * sin(a)))
                    }, with: .color(Tono.tinta.opacity(0.5)), lineWidth: 1.1)
            }
            let m = r - 6 - g / 2, ini = -Double.pi / 2
            c.stroke(
                Path(ellipseIn: CGRect(x: o.x - m, y: o.y - m, width: m * 2, height: m * 2)), with: .color(Tono.tinta.opacity(0.13)),
                lineWidth: g)
            if f > 0 {
                c.stroke(
                    Path {
                        $0.addArc(center: o, radius: m, startAngle: .radians(ini), endAngle: .radians(ini + f * 2 * .pi), clockwise: false)
                    },
                    with: .color(color), lineWidth: g)
            }
            let a = ini + f * 2 * .pi, q = CGPoint(x: o.x + m * cos(a), y: o.y + m * sin(a)), p = g / 2 + 1.6
            c.fill(Path(ellipseIn: CGRect(x: q.x - p, y: q.y - p, width: p * 2, height: p * 2)), with: .color(Color(0xe0352b, 0xff5a48)))
            c.stroke(Path(ellipseIn: CGRect(x: q.x - p, y: q.y - p, width: p * 2, height: p * 2)), with: .color(Tono.carta), lineWidth: 1.2)
        }
    }
}

/// Los días que faltan, en la ventana de una diapositiva.
private struct Diapositiva: View {
    let dias: Int, palabra: String, color: Color, primera: Bool
    var body: some View {
        let l: CGFloat = primera ? 66 : 54, r = RoundedRectangle(cornerRadius: 5)
        VStack(spacing: 1) {
            ZStack {
                Rectangle().fill(Color(0x17161a, 0x0c0b0d))
                Rectangle().fill(color.siempre(.dark).opacity(0.24))
                Text("\(dias)").font(.custom("Futura-Bold", fixedSize: dias > 99 ? l * 0.30 : l * 0.42)).foregroundStyle(
                    color.siempre(.dark)
                ).shadow(color: color.siempre(.dark).opacity(0.7), radius: 5)
            }.frame(width: l * 0.76, height: l * 0.56)
            Text(palabra).font(.borde(10)).foregroundStyle(.secondary).frame(height: 11)
        }.padding(.top, l * 0.10).frame(width: l, height: l, alignment: .top).background {
            r.fill(Pelicula.marco).overlay { r.strokeBorder(Tono.linea, lineWidth: 1) }.shadow(
                color: .black.opacity(0.22), radius: 2.5, y: 1.5)
        }
    }
}

/// La fecha de las cámaras de antes, quemada en una esquina de la foto.
struct Fechador: View {
    let dia: Date
    var alto: CGFloat = 15
    var body: some View {
        let c = Fechas.cal.dateComponents([.day, .month, .year], from: dia)
        let texto = String(format: "%2d %2d '%02d", c.day ?? 1, c.month ?? 1, (c.year ?? 2026) % 100)
        Canvas { g, _ in
            var x = alto * 0.14
            for l in texto {
                if let n = l.wholeNumberValue { g.fill(Self.cifra(n, x, alto), with: .color(Color(0xffa03a, 0xffa03a))) }
                if l == "'" {
                    g.fill(
                        Path(CGRect(x: x, y: alto * 0.06, width: alto * 0.11, height: alto * 0.26)), with: .color(Color(0xffa03a, 0xffa03a))
                    )
                }
                x += l == "'" ? alto * 0.26 : l == " " ? alto * 0.44 : alto * 0.72
            }
        }
        .frame(width: alto * 5.6, height: alto * 1.1).shadow(color: Color(0xff5a14, 0xff5a14).opacity(0.95), radius: alto * 0.16).shadow(
            color: Color(0xff3c00, 0xff3c00).opacity(0.5), radius: alto * 0.5
        ).accessibilityHidden(true)
    }
    /// Siete segmentos: qué se enciende en cada número.
    private static let luces: [[Int]] = [
        [0, 1, 2, 3, 4, 5], [1, 2], [0, 1, 6, 4, 3], [0, 1, 6, 2, 3], [5, 6, 1, 2], [0, 5, 6, 2, 3], [0, 5, 4, 3, 2, 6], [0, 1, 2],
        [0, 1, 2, 3, 4, 5, 6],
        [0, 1, 2, 3, 5, 6],
    ]
    static func cifra(_ n: Int, _ x: CGFloat, _ h: CGFloat) -> Path {
        let w = h * 0.52, g = h * 0.115, s = h * 0.03, m = h / 2
        let sitios = [
            CGRect(x: g / 2 + s, y: 0, width: w - g - s * 2, height: g),
            CGRect(x: w - g, y: g / 2 + s, width: g, height: m - g / 2 - s * 2),
            CGRect(x: w - g, y: m + s, width: g, height: m - g / 2 - s * 2),
            CGRect(x: g / 2 + s, y: h - g, width: w - g - s * 2, height: g),
            CGRect(x: 0, y: m + s, width: g, height: m - g / 2 - s * 2), CGRect(x: 0, y: g / 2 + s, width: g, height: m - g / 2 - s * 2),
            CGRect(x: g / 2 + s, y: m - g / 2, width: w - g - s * 2, height: g),
        ]
        var p = Path()
        for i in luces[n] { p.addRoundedRect(in: sitios[i].offsetBy(dx: x, dy: 0), cornerSize: CGSize(width: g * 0.3, height: g * 0.3)) }
        return p.applying(CGAffineTransform(a: 1, b: 0, c: -0.08, d: 1, tx: h * 0.08, ty: 0))  // un poco echadas, como las de verdad
    }
}

// ---------------------------------------------------------------- la mesa y la sala

/// De día, la mesa de luz: blanca por dentro, con un eco de los colores de la foto. De noche, la misma sala a oscuras.
struct MesaDeLuz: View {
    @Environment(\.colorScheme) var luz
    var body: some View {
        let oscuro = luz == .dark, c = CuartoOscuro.yo
        ZStack {
            Tono.fondo
            if let b = c.copia?.borrosa {
                GeometryReader { g in
                    Image(decorative: b, scale: 1).resizable().interpolation(.high).scaledToFill().frame(
                        width: g.size.width, height: g.size.height
                    )
                    .clipped().opacity(oscuro ? 0.26 : 0.20)
                }
            }
            if oscuro {
                RadialGradient(
                    colors: [.black.opacity(0.18), .black.opacity(0.62)], center: .init(x: 0.42, y: 0.24), startRadius: 120, endRadius: 900)
            } else {
                RadialGradient(
                    colors: [.white.opacity(0.85), .white.opacity(0)], center: .init(x: 0.5, y: 0.3), startRadius: 40, endRadius: 760)
            }
        }.allowsHitTesting(false).accessibilityHidden(true).onAppear { c.pide() }
    }
}

/// Lo de detrás de lo que ocupa la ventana entera: la foto en la pared, con las luces apagadas, y el haz del proyector por arriba.
struct SalaDeProyeccion: View {
    var body: some View {
        let c = CuartoOscuro.yo
        GeometryReader { g in
            ZStack {
                Color(0x0b0a0c, 0x0b0a0c)
                if let im = c.copia?.entera {
                    Image(decorative: im, scale: 1).resizable().interpolation(.high).scaledToFill().frame(
                        width: g.size.width, height: g.size.height
                    )
                    .clipped().opacity(0.62)
                }
                // Por el centro se queda callada: ahí van las letras
                RadialGradient(
                    colors: [.black.opacity(0.78), .black.opacity(0.30)], center: .center, startRadius: 80,
                    endRadius: max(g.size.width, g.size.height) * 0.62)
                Canvas { l, s in
                    // Un haz dentro de otro: así el borde se deshace
                    for i in 0..<10 {
                        let f = Double(i) * 0.022, o = CGPoint(x: s.width + 20, y: -20)
                        let haz = Path {
                            $0.move(to: o); $0.addLine(to: CGPoint(x: -s.width * 0.05, y: s.height * (0.16 + f)));
                            $0.addLine(
                                to: CGPoint(x: -s.width * 0.05, y: s.height * (1.05 - f)));
                            $0.closeSubpath()
                        }
                        l.fill(
                            haz,
                            with: .linearGradient(
                                Gradient(colors: [.white.opacity(0.020), .white.opacity(0.001)]), startPoint: o,
                                endPoint: CGPoint(x: 0, y: s.height * 0.7)))
                    }
                }
            }
        }.onAppear { c.pide() }
    }
}

// ---------------------------------------------------------------- la ventana

private struct VentanaDeCarrete: View {
    let dentro: AnyView
    var body: some View {
        GeometryReader { g in
            HStack(spacing: 0) {
                MenuEnTira(ancho: g.size.width < 940 ? 82 : 168, alto: g.size.height)
                dentro
            }.frame(width: g.size.width, height: g.size.height).background { MesaDeLuz() }
        }.ignoresSafeArea()
    }
}

/// El menú: una tira de diapositivas a contraluz, con una foto del carrete en cada parte. Se ve encendida la que está puesta.
private struct MenuEnTira: View {
    @Environment(Modelo.self) var m
    let ancho: CGFloat, alto: CGFloat
    var body: some View {
        let estrecho = ancho < 120, cola: CGFloat = AManoDelMenu.todas.isEmpty ? 16 : 84, cabeza = semaforo.height + 12
        let puertas = m.menu, una = min(74, max(34, (alto - cabeza - cola) / CGFloat(max(1, puertas.count)))),
            banda: CGFloat = estrecho ? 12 : 17
        let fotos = CuartoOscuro.yo.tira(puertas.count)
        VStack(spacing: 0) {
            Color.clear.frame(height: cabeza)
            ForEach(Array(puertas.enumerated()), id: \.element.id) { i, p in
                BotonDelMenu(p: p) { e in
                    Cuadradito(p: p, n: i, estrecho: estrecho, foto: fotos[i], encima: e, alto: una).padding(.horizontal, banda)
                }.frame(height: una)
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(AManoDelMenu.todas) { a in
                    Button {
                        a.hacer(m)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: a.simbolo).font(.system(size: 12, weight: .semibold)).frame(width: 18)
                            if !estrecho { Text(a.id).font(.custom("Futura-Medium", fixedSize: 13)); Spacer(minLength: 0) }
                        }.foregroundStyle(Pelicula.borde).frame(maxWidth: .infinity, minHeight: 28).contentShape(.rect)
                    }.buttonStyle(.plain).help(a.dice).accessibilityLabel(a.id)
                }
            }.padding(.horizontal, banda + 4).padding(.bottom, 12)
        }
        .frame(width: ancho, height: alto).background {
            Tira(
                eje: .vertical, paso: una / 4, hueco: CGSize(width: estrecho ? 6 : 8.5, height: min(8, una / 4 * 0.5)),
                margen: estrecho ? 3 : 4.2, desde: cabeza
            ).fill(Pelicula.negro, style: FillStyle(eoFill: true)).shadow(color: .black.opacity(0.35), radius: 9, x: 3)
        }
        .padding(.leading, 0)
    }
}

private struct Cuadradito: View {
    let p: PuertaDelMenu, n: Int, estrecho: Bool, foto: Estilo, encima: Bool, alto: CGFloat
    var body: some View {
        let velo = p.elegida ? 0.0 : encima ? 0.36 : 0.56
        ZStack {
            FotoChica(estilo: foto, trozo: n).saturation(p.elegida ? 1 : 0.7).overlay { Color.black.opacity(velo) }
            if p.elegida {
                LinearGradient(colors: [.black.opacity(0.62), .black.opacity(0.10)], startPoint: .leading, endPoint: .trailing)
            }
            HStack(spacing: 9) {
                Image(systemName: p.s.icono).font(.system(size: estrecho ? 16 : 14, weight: .medium)).frame(width: 20)
                if !estrecho {
                    Text(p.s.rawValue).font(.custom("Futura-Medium", fixedSize: 15)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
            }.foregroundStyle(.white.opacity(p.elegida || encima ? 1 : 0.86)).shadow(color: .black.opacity(0.7), radius: 2, y: 1).padding(
                .horizontal, estrecho ? 0 : 10)
        }
        // El número, como en el borde de la película: 1, 1A, 2, 2A…
        .overlay(alignment: .bottomTrailing) {
            if !estrecho {
                Text("\(n / 2 + 1)\(n % 2 == 1 ? "A" : "")").font(.borde(10)).foregroundStyle(Pelicula.borde).padding(.trailing, 5).padding(
                    .bottom, 2)
            }
        }
        .overlay(alignment: .topTrailing) {
            if p.esperan > 0 { Circle().fill(Color(0xff5a45, 0xff5a45)).frame(width: 8, height: 8).padding(5) }
        }
        .clipShape(.rect(cornerRadius: 2)).padding(.vertical, 2)
        .overlay {
            // La elegida, rodeada con el lápiz graso
            if p.elegida {
                Trazo(que: .rodeo, semilla: 4, grosor: 3.4, color: Tono.acento.siempre(.dark)).padding(.horizontal, -9).padding(
                    .vertical, -6)
            }
        }
        .frame(height: alto)
    }
}

// salidas.swift — el mundo Salidas: la terminal de un aeropuerto. Lo que manda va en rótulos amarillos, lo que tiene hora en el panel de
// letras que giran, y cada bloque es una tarjeta de embarque de papel.
import SwiftUI

struct MundoSalidas: Mundo {
    func ventana(_ dentro: AnyView) -> AnyView { AnyView(VentanaDeSalidas(dentro: dentro)) }
    func fondo(_ s: Modelo.Seccion) -> AnyView { AnyView(Terminal()) }
    #if os(macOS)
        func deLejos(_ d: DeLejos) -> AnyView { AnyView(SalidasDeLejos(d: d)) }
    #endif
    func hoy() -> AnyView { AnyView(HoyEnSalidas()) }

    func bloque(_ b: Cuadro) -> AnyView { AnyView(TarjetaDeEmbarque(b: b)) }
    func caja(_ color: Color?, _ radio: CGFloat) -> AnyView {
        AnyView(PapelDeBillete(corte: nil).fill(Tono.carta).environment(\.colorScheme, .light))
    }
    func noche(_ dia: Date) -> AnyView { AnyView(NocheEnLaPista(dia: dia)) }
    func cajaDeNoche() -> AnyView {
        AnyView(
            Color(0x17181c, 0x17181c).opacity(0.96).overlay(alignment: .top) { Señal.color.frame(height: 3) }.clipShape(
                .rect(cornerRadius: 5)))
    }
    func titulo(_ texto: String, _ nota: String) -> AnyView {
        AnyView(
            NombreYNota(alineado: .center, separa: 14, debajo: 8, nota: nota.isEmpty ? nil : Text(nota).font(.system(size: 14))) {
                HStack(spacing: 11) {
                    Image(systemName: "arrow.right").font(.system(size: 19, weight: .heavy)).foregroundStyle(Señal.color).frame(
                        width: 34, height: 34
                    ).background(Señal.tinta, in: .rect(cornerRadius: 4))
                    Text(texto).font(.custom("HelveticaNeue-Bold", fixedSize: 27)).kerning(-0.6).lineLimit(1)
                }.foregroundStyle(Señal.tinta).padding(.leading, 8).padding(.trailing, 18).frame(height: 50).background(
                    Señal.color, in: .rect(cornerRadius: 5))
            })
    }
    /// Una etiqueta de equipaje.
    func etiqueta(_ texto: Text, _ color: Color) -> AnyView {
        AnyView(
            HStack(spacing: 4) {
                Circle().fill(Tono.fondo).frame(width: 4, height: 4); texto.font(.system(size: 11, weight: .bold))
            }.foregroundStyle(Tono.fondo).lineLimit(1).fixedSize()
                .padding(.leading, 5).padding(.trailing, 7).frame(height: 18).background(
                    color,
                    in: UnevenRoundedRectangle(topLeadingRadius: 9, bottomLeadingRadius: 9, bottomTrailingRadius: 2, topTrailingRadius: 2)))
    }
    /// Un pictograma: blanco sobre negro, como los de los pasillos.
    func icono(_ simbolo: String, _ color: Color, _ lado: CGFloat) -> AnyView {
        AnyView(
            Image(systemName: simbolo).font(.system(size: lado * 0.46, weight: .semibold)).foregroundStyle(Señal.color).frame(
                width: lado, height: lado
            ).background(Señal.tinta, in: .rect(cornerRadius: 4)))
    }
    func boton(_ b: BotonCrudo) -> AnyView {
        let r = RoundedRectangle(cornerRadius: 5)
        switch b.clase {
        case .fuerte:
            return AnyView(
                b.texto.font(.system(size: 13.5, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 14).frame(
                    maxWidth: .infinity, minHeight: 36
                ).foregroundStyle(Señal.tinta)
                    .background { r.fill(Señal.color).brightness(b.encima ? 0.05 : 0) }.overlay {
                        r.strokeBorder(Señal.tinta.opacity(0.18), lineWidth: 1)
                    }.opacity(b.pulsado ? 0.75 : 1).contentShape(.rect))
        case .panel:
            return AnyView(
                b.texto.font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 12).frame(
                    maxWidth: .infinity, minHeight: 36
                )
                .foregroundStyle(b.encima ? Tono.fondo : Tono.tinta).background(b.encima ? Tono.tinta : .clear, in: r).overlay {
                    r.strokeBorder(Tono.tinta.opacity(0.7), lineWidth: 1.4)
                }.opacity(b.pulsado ? 0.7 : 1).contentShape(.rect))
        case .mini:
            return AnyView(
                b.texto.font(.system(size: 12, weight: .bold)).lineLimit(1).fixedSize().padding(.horizontal, 9).frame(height: 24)
                    .foregroundStyle(b.encima ? Tono.tinta : Tono.fondo)
                    .background(b.encima ? Señal.color : (b.color ?? Tono.tinta), in: .rect(cornerRadius: 4)).opacity(b.pulsado ? 0.7 : 1)
                    .contentShape(.rect))
        case .fila:
            return AnyView(
                b.texto.contentShape(.rect).padding(.horizontal, 8).background(
                    b.encima || b.pulsado ? Señal.color.opacity(b.pulsado ? 0.55 : 0.32) : .clear, in: .rect(cornerRadius: 4)
                ).padding(.horizontal, -8))
        }
    }
    func casilla(_ color: Color, encima: Bool) -> AnyView {
        AnyView(
            RoundedRectangle(cornerRadius: 3).fill(encima ? AnyShapeStyle(Señal.color) : AnyShapeStyle(.clear)).overlay {
                RoundedRectangle(cornerRadius: 3).strokeBorder(Tono.tinta.opacity(0.75), lineWidth: 1.5)
            }
            .overlay { if encima { Image(systemName: "checkmark").font(.system(size: 11, weight: .black)).foregroundStyle(Señal.tinta) } }
            .frame(width: 19, height: 19).contentShape(.rect))
    }
    /// El mostrador de información.
    func escribir(_ campo: AnyView, simbolo: String, activo: Bool, compacta: Bool) -> AnyView {
        AnyView(
            HStack(spacing: 11) {
                Text("i").font(.custom("HelveticaNeue-Bold", fixedSize: 19)).foregroundStyle(Señal.tinta).frame(width: 26, height: 26)
                    .background(Señal.color, in: .rect(cornerRadius: 4));
                campo
            }.padding(.leading, 8).padding(.trailing, 10).frame(minHeight: compacta ? 38 : 44).background(
                Color(0x1f2025, 0x1f2025), in: .rect(cornerRadius: 6)
            ).overlay {
                RoundedRectangle(cornerRadius: 6).strokeBorder(activo ? Señal.color : .white.opacity(0.16), lineWidth: activo ? 2 : 1)
            }.environment(\.colorScheme, .dark).foregroundStyle(Color(0xf4f1e6, 0xf4f1e6)))
    }
    func numero(_ n: Int) -> AnyView { AnyView(Paletas(texto: "\(n)", alto: 27, color: n == 1 ? Señal.color : Color(0xf4f1e6, 0xf4f1e6))) }
    func raya() -> AnyView {
        AnyView(
            PuntosDeCorte().stroke(Tono.tinta.opacity(0.32), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [0.5, 4.5])).frame(
                height: 1
            ).frame(maxWidth: .infinity))
    }
    /// Una esfera con sus minutos marcados.
    func anillo(_ v: Double, _ color: Color, _ grosor: CGFloat, _ centro: AnyView) -> AnyView {
        AnyView(
            ZStack {
                Canvas { c, s in
                    let r = Double(min(s.width, s.height)) / 2 - 1, o = CGPoint(x: s.width / 2, y: s.height / 2),
                        q = Int((min(1, max(0, v)) * 60).rounded())
                    for i in 0..<60 {
                        let a = (Double(i) / 60 - 0.25) * Double.vuelta, l = i % 5 == 0 ? 7.0 : 4.5
                        c.stroke(
                            Path {
                                $0.move(to: o.hacia(a, r)); $0.addLine(to: o.hacia(a, r - l))
                            }, with: .color(i < q ? color : Tono.tinta.opacity(0.28)), lineWidth: i < q ? 2.4 : 1.4)
                    }
                }
                centro
            })
    }
    /// Se recorta por la línea de puntos.
    func hueco(_ dentro: AnyView, _ color: Color?, _ radio: CGFloat) -> AnyView {
        AnyView(
            dentro.padding(13).frame(maxWidth: .infinity, alignment: .leading).overlay {
                RoundedRectangle(cornerRadius: 6).strokeBorder(
                    color ?? Tono.tinta.opacity(0.45), style: StrokeStyle(lineWidth: 1.3, dash: [4, 3.5]))
            })
    }
    func cuenta(_ c: DiasPara) -> AnyView {
        AnyView(
            HStack(spacing: 12) {
                VStack(spacing: 2) {
                    Paletas(
                        texto: c.dias < 10 ? "0\(c.dias)" : "\(c.dias)", alto: c.dias > 99 ? 24 : c.primera ? 34 : 28,
                        color: c.primera ? Señal.color : Color(0xf4f1e6, 0xf4f1e6));
                    Text(c.palabra).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.secondary)
                }.frame(width: 48)
                LineasDeCuenta(c: c)
            }.padding(.vertical, 3))
    }

    func pestana(_ texto: String, elegida: Bool, encima: Bool) -> AnyView {
        AnyView(
            Text(texto).font(.custom("HelveticaNeue-Bold", fixedSize: 13)).foregroundStyle(
                elegida ? Señal.tinta : Color(0xf4f1e6, 0xf4f1e6)
            ).padding(.horizontal, 13).frame(height: 28)
                .background(elegida ? Señal.color : Color(0x2c2e35, 0x2c2e35).opacity(encima ? 1 : 0.75), in: .rect(cornerRadius: 4))
                .contentShape(.rect))
    }
    func pestanas(_ dentro: AnyView) -> AnyView { dentro }
    func interruptor(_ si: Bool, encima: Bool) -> AnyView {
        AnyView(
            Paletas(texto: si ? "YES" : "NO", n: 3, alto: 25, color: si ? Color(0x7fe3a0, 0x7fe3a0) : Color(0x9a988f, 0x9a988f)).opacity(
                encima ? 0.85 : 1))
    }
}

/// El amarillo de los rótulos (o el color que se elija) y el negro de encima: iguales de día y de noche.
enum Señal {
    static var color: Color { Tono.acento.siempre(.dark) }
    static let tinta = Color(0x141517, 0x141517)
}

private struct PuntosDeCorte: Shape {
    func path(in r: CGRect) -> Path {
        Path {
            $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        }
    }
}

/// El papel de la tarjeta, con sus dos mordiscos a la altura del corte.
struct PapelDeBillete: Shape {
    let corte: CGFloat?
    func path(in r: CGRect) -> Path {
        let p = Path(roundedRect: r, cornerRadius: 9)
        guard let y = corte, r.height > y + 10 else { return p }
        var m = Path(); for x in [r.minX, r.maxX] { m.addEllipse(in: CGRect(x: x - 6.5, y: r.minY + y - 6.5, width: 13, height: 13)) }
        return p.subtracting(m)
    }
}

/// Un bloque: la banda de color arriba, el papel debajo y, si hay sitio, su resguardo con el código de barras.
private struct TarjetaDeEmbarque: View {
    let b: Cuadro
    @State private var ancho: CGFloat = 0
    var body: some View {
        let banda: CGFloat = b.titulo == nil ? 0 : 36, resguardo = ancho > 560 && b.titulo != nil
        VStack(alignment: .leading, spacing: 0) {
            if let t = b.titulo {
                HStack(spacing: 9) {
                    Image(systemName: b.simbolo ?? "airplane").font(.system(size: 13, weight: .bold)).accessibilityHidden(true)
                    Text(t).font(.custom("HelveticaNeue-Bold", fixedSize: 15.5)).kerning(-0.2).accessibilityAddTraits(.isHeader);
                    Spacer(minLength: 8)
                    if !b.nota.isEmpty { Text(b.nota).font(.system(size: 12, weight: .medium)).opacity(0.75).lineLimit(1) }
                }.foregroundStyle(b.color == nil ? Color(0xf4f1e6, 0xf4f1e6) : Señal.tinta).padding(.horizontal, 15).frame(height: banda)
                    .background(b.color == nil ? Color(0x2c2e35, 0x2c2e35) : Señal.color)
            }
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 11) { b.contenido }.padding(.horizontal, 15).padding(.top, 15).padding(.bottom, 14)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                if resguardo {
                    Rectangle().fill(.clear).frame(width: 1).overlay {
                        VLinea().stroke(Tono.tinta.opacity(0.4), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [0.5, 4.5]))
                    }
                    Barras(texto: b.titulo ?? "").frame(width: 34).padding(.horizontal, 17).padding(.vertical, 16)
                }
            }.fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Tono.tinta).environment(\.colorScheme, .light)
        .background { PapelDeBillete(corte: nil).fill(Color(0xf3efe3, 0xf3efe3)) }.clipShape(
            PapelDeBillete(corte: banda == 0 ? nil : banda)
        )
        .shadow(color: .black.opacity(0.45), radius: 7, y: 4)
        .mide($ancho)
    }
}
private struct VLinea: Shape {
    func path(in r: CGRect) -> Path {
        Path {
            $0.move(to: CGPoint(x: r.midX, y: r.minY + 4)); $0.addLine(to: CGPoint(x: r.midX, y: r.maxY - 4))
        }
    }
}
/// Un código de barras: las rayas salen del texto, así que cada tarjeta tiene el suyo.
private struct Barras: View {
    let texto: String
    var body: some View {
        Canvas { c, s in
            var y = 0.0, i = 0; let l = texto.unicodeScalars.map { Int($0.value) }
            while y < min(s.height, 150), !l.isEmpty {
                let v = l[i % l.count] + i * 7, a = Double(v % 4) * 0.9 + 1.1;
                c.fill(Path(CGRect(x: 0, y: y, width: s.width, height: a)), with: .color(Tono.tinta.opacity(0.85)));
                y += a + Double(v / 4 % 3) * 0.9 + 1.2; i += 1
            }
        }.accessibilityHidden(true)
    }
}

/// La terminal, a oscuras, con el ventanal al fondo.
struct Terminal: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Color(0x101114, 0x101114); LinearGradient(colors: [.clear, Color(0x1c1d22, 0x1c1d22)], startPoint: .center, endPoint: .bottom)
            // El suelo pulido, que refleja las luces del techo
            Canvas { c, s in
                for i in 0..<Int(s.width / 180 + 1) {
                    let x = Double(i) * 180 + 60;
                    c.fill(Path(ellipseIn: CGRect(x: x, y: s.height * 0.5, width: 90, height: 12)), with: .color(.white.opacity(0.035)))
                }
            }.frame(height: 90)
        }.accessibilityHidden(true)
    }
}

private struct VentanaDeSalidas: View {
    @Environment(Modelo.self) var m
    let dentro: AnyView
    var body: some View {
        GeometryReader { g in
            let estrecho = g.size.width < 940
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 5) {
                    Color.clear.frame(height: semaforo.height + 4)
                    if !estrecho {
                        Paletas(
                            texto: Fechas.hora(m.ahora).count < 5 ? "0" + Fechas.hora(m.ahora) : Fechas.hora(m.ahora), alto: 42,
                            color: Señal.color
                        ).padding(.leading, 6).padding(.bottom, 12)
                    }
                    ForEach(Array(m.menu.enumerated()), id: \.element.id) { i, p in
                        BotonDelMenu(p: p) { e in
                            HStack(spacing: 11) {
                                // La puerta
                                Text("A\(i + 1)").font(.custom("HelveticaNeue-Bold", fixedSize: 15)).foregroundStyle(
                                    p.elegida ? Señal.color : Señal.tinta
                                ).frame(width: 34, height: 26).background(p.elegida ? Señal.tinta : Señal.color, in: .rect(cornerRadius: 4))
                                    .overlay(alignment: .topTrailing) {
                                        if p.esperan > 0 {
                                            Circle().fill(Color(0xff5a45, 0xff5a45)).frame(width: 9, height: 9).offset(x: 3, y: -3)
                                        }
                                    }
                                if !estrecho {
                                    Text(p.s.rawValue).font(
                                        .custom(p.elegida ? "HelveticaNeue-Bold" : "HelveticaNeue-Medium", fixedSize: 15)
                                    ).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 0)
                                    if p.elegida { Image(systemName: "arrow.right").font(.system(size: 12, weight: .heavy)) }
                                }
                            }.foregroundStyle(p.elegida ? Señal.tinta : Color(0xf4f1e6, 0xf4f1e6)).padding(.horizontal, 6).frame(height: 36)
                                .background(p.elegida ? Señal.color : e ? .white.opacity(0.08) : .clear, in: .rect(cornerRadius: 5))
                        }
                    }
                    Spacer(minLength: 0)
                    ForEach(AManoDelMenu.todas) { a in
                        Button {
                            a.hacer(m)
                        } label: {
                            HStack(spacing: 11) {
                                Image(systemName: a.simbolo).font(.system(size: 13, weight: .semibold)).foregroundStyle(
                                    Color(0xf4f1e6, 0xf4f1e6)
                                ).frame(width: 34, height: 26).background(Color(0x2f5fa8, 0x2f5fa8), in: .rect(cornerRadius: 4))
                                if !estrecho { Text(a.id).font(.custom("HelveticaNeue-Medium", fixedSize: 14)); Spacer(minLength: 0) }
                            }.padding(.horizontal, 6).frame(height: 34).contentShape(.rect)
                        }.buttonStyle(.plain).foregroundStyle(Color(0xf4f1e6, 0xf4f1e6)).help(a.dice).accessibilityLabel(a.id)
                    }
                }.padding(.horizontal, 10).padding(.bottom, 14).frame(width: estrecho ? 78 : 186).background(Color(0x08090b, 0x08090b))
                dentro
            }.frame(width: g.size.width, height: g.size.height).background { Terminal() }
        }.ignoresSafeArea()
    }
}

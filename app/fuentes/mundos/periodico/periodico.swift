// periodico.swift — el mundo Periódico: sin cajas ni iconos. Se separa con filetes, se manda con la letra, y solo hay tinta y un color.
import SwiftUI

struct MundoPeriodico: Mundo {
    func ventana(_ dentro: AnyView) -> AnyView { AnyView(VentanaDePeriodico(dentro: dentro)) }
    func fondo(_ s: Modelo.Seccion) -> AnyView { AnyView(Tono.fondo) }
    func noche(_ dia: Date) -> AnyView { AnyView(NocheEnPortada(dia: dia)) }
    func cajaDeNoche() -> AnyView {
        AnyView(
            Color(0x1a1815, 0x1a1815).overlay(alignment: .top) { Rectangle().fill(Tono.tinta).frame(height: 2) }
                .overlay(alignment: .bottom) { Rectangle().fill(Tono.tinta.opacity(0.5)).frame(height: 0.7) })
    }
    #if os(macOS)
        func deLejos(_ d: DeLejos) -> AnyView { AnyView(PortadaDeLejos(d: d)) }
    #endif
    func hoy() -> AnyView { AnyView(PortadaDelDia()) }

    func bloque(_ b: Cuadro) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 10) {
                Rectangle().fill(b.color == nil ? Tono.tinta : Tono.acento).frame(height: b.color == nil ? 1.5 : 4)
                if let t = b.titulo {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(t).font(.system(size: 19, weight: .bold, design: .serif)).kerning(-0.2).accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 6)
                        if !b.nota.isEmpty {
                            Text(b.nota).font(.system(size: 12.5, design: .serif)).italic().foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
                b.contenido
            }.padding(.bottom, 8).frame(maxWidth: .infinity, alignment: .topLeading))
    }
    func caja(_ color: Color?, _ radio: CGFloat) -> AnyView {
        AnyView(Tono.fondo.overlay { Rectangle().strokeBorder(Tono.tinta.opacity(0.55), lineWidth: 0.8) })
    }
    func titulo(_ texto: String, _ nota: String) -> AnyView {
        AnyView(
            NombreYNota(debajo: 2, nota: nota.isEmpty ? nil : Text(nota).font(.system(size: 16, design: .serif)).italic()) {
                titular(texto)
            })
    }
    private func titular(_ texto: String) -> Text { Text(texto).font(.system(size: 46, weight: .black, design: .serif)).kerning(-1.4) }
    func etiqueta(_ texto: Text, _ color: Color) -> AnyView {
        AnyView(texto.font(.system(size: 12, weight: .bold, design: .serif)).foregroundStyle(Tono.acento).lineLimit(1).fixedSize())
    }
    /// Aquí no hay iconos: una capitular con lo que sea.
    func icono(_ simbolo: String, _ color: Color, _ lado: CGFloat) -> AnyView {
        AnyView(Rectangle().fill(Tono.tinta).frame(width: 7, height: 7).frame(width: 14, height: lado * 0.6))
    }
    func boton(_ b: BotonCrudo) -> AnyView {
        switch b.clase {
        case .fuerte, .panel:
            let f = b.clase == .fuerte, lleno = f != b.encima
            return AnyView(
                b.texto.font(.system(size: 14, weight: .semibold, design: .serif)).lineLimit(1).minimumScaleFactor(0.7).padding(
                    .horizontal, 12
                ).frame(maxWidth: .infinity, minHeight: 36)
                    .foregroundStyle(lleno ? Tono.fondo : Tono.tinta).background(lleno ? Tono.tinta : .clear).overlay {
                        Rectangle().strokeBorder(Tono.tinta, lineWidth: 1)
                    }.opacity(b.pulsado ? 0.7 : 1).contentShape(.rect))
        case .mini:
            return AnyView(
                b.texto.font(.system(size: 13, weight: .semibold, design: .serif)).lineLimit(1).fixedSize().underline(b.encima)
                    .foregroundStyle(b.color == nil ? Tono.tinta : Tono.acento).padding(.vertical, 3).overlay(alignment: .bottom) {
                        if !b.encima { Rectangle().fill((b.color == nil ? Tono.tinta : Tono.acento).opacity(0.5)).frame(height: 0.8) }
                    }
                    .padding(.horizontal, 3).opacity(b.pulsado ? 0.6 : 1).contentShape(.rect))
        case .fila:
            return AnyView(
                b.texto.contentShape(.rect).padding(.horizontal, 6).background(Tono.tinta.opacity(b.pulsado ? 0.10 : b.encima ? 0.05 : 0))
                    .padding(.horizontal, -6))
        }
    }
    func casilla(_ color: Color, encima: Bool) -> AnyView {
        AnyView(
            Rectangle().strokeBorder(Tono.tinta, lineWidth: 1).frame(width: 15, height: 15).overlay {
                if encima { Text(verbatim: "✕").font(.system(size: 14, weight: .black, design: .serif)).foregroundStyle(Tono.acento) }
            }.frame(width: 21, height: 21).contentShape(.rect))
    }
    /// Cartas al director.
    func escribir(_ campo: AnyView, simbolo: String, activo: Bool, compacta: Bool) -> AnyView {
        AnyView(
            VStack(spacing: 0) {
                Rectangle().fill(Tono.tinta).frame(height: activo ? 2 : 0.8);
                campo.font(.system(size: 15, design: .serif)).padding(.horizontal, 2).frame(minHeight: compacta ? 34 : 40);
                Rectangle().fill(Tono.tinta).frame(height: activo ? 2 : 0.8)
            })
    }
    func numero(_ n: Int) -> AnyView {
        AnyView(
            Text("\(n)").font(.system(size: 27, weight: .black, design: .serif)).foregroundStyle(n == 1 ? Tono.acento : Tono.tinta).frame(
                width: 25, height: 28))
    }
    func raya() -> AnyView { AnyView(Rectangle().fill(Tono.tinta.opacity(0.35)).frame(height: 0.7).frame(maxWidth: .infinity)) }
    /// Una tarta grabada: el trozo hecho, rayado.
    func anillo(_ v: Double, _ color: Color, _ grosor: CGFloat, _ centro: AnyView) -> AnyView {
        AnyView(
            ZStack {
                Canvas { c, s in
                    let r = min(s.width, s.height) / 2 - 1, o = CGPoint(x: s.width / 2, y: s.height / 2), dentro = r * 0.74,
                        a = Angle.degrees(-90), b = Angle.degrees(-90 + 360 * min(1, max(0, v)))
                    var t = Path(); t.addArc(center: o, radius: r, startAngle: a, endAngle: b, clockwise: false);
                    t.addArc(center: o, radius: dentro, startAngle: b, endAngle: a, clockwise: true); t.closeSubpath()
                    var d = c;
                    if v > 0 {
                        d.clip(to: t);
                        for x in stride(from: -s.height, through: s.width, by: 3) {
                            d.stroke(
                                Path {
                                    $0.move(to: CGPoint(x: x, y: s.height)); $0.addLine(to: CGPoint(x: x + s.height, y: 0))
                                }, with: .color(color), lineWidth: 1.8)
                        }
                    }
                    for q in [r, dentro] {
                        c.stroke(
                            Path(ellipseIn: CGRect(x: o.x - q, y: o.y - q, width: q * 2, height: q * 2)), with: .color(Tono.tinta),
                            lineWidth: 0.9)
                    }
                }
                centro
            })
    }
    /// Un recuadro, de los de fondo gris.
    func hueco(_ dentro: AnyView, _ color: Color?, _ radio: CGFloat) -> AnyView {
        AnyView(
            dentro.padding(13).frame(maxWidth: .infinity, alignment: .leading).background(Tono.tinta.opacity(0.055)).overlay(
                alignment: .top
            ) { Rectangle().fill(color == nil ? Tono.tinta : Tono.acento).frame(height: 2) })
    }
    func cuenta(_ c: DiasPara) -> AnyView {
        AnyView(
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(c.dias)").font(.system(size: c.primera ? 50 : 34, weight: .black, design: .serif)).kerning(-1).lineLimit(1)
                        .minimumScaleFactor(0.5).foregroundStyle(
                            c.primera ? Tono.acento : Tono.tinta
                        ).frame(width: 62, alignment: .trailing)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(c.titulo).font(.system(size: c.primera ? 17 : 14.5, weight: .semibold, design: .serif)).fixedSize(
                            horizontal: false, vertical: true);
                        Text("\(c.palabra) · \(c.cuando)").font(.system(size: 12.5, design: .serif)).italic().foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.padding(.vertical, 3)
                raya()
            })
    }

    func pestana(_ texto: String, elegida: Bool, encima: Bool) -> AnyView {
        AnyView(
            Text(texto).font(.system(size: 14, weight: elegida ? .black : .regular, design: .serif)).underline(encima && !elegida).padding(
                .horizontal, 9
            ).frame(height: 26).overlay(alignment: .bottom) {
                if elegida { Rectangle().fill(Tono.acento).frame(height: 3).padding(.horizontal, 9) }
            }.contentShape(.rect))
    }
    func pestanas(_ dentro: AnyView) -> AnyView { dentro }
    /// Táchese lo que no proceda.
    func interruptor(_ si: Bool, encima: Bool) -> AnyView {
        AnyView(
            HStack(spacing: 5) {
                Text("Yes").fontWeight(si ? .black : .regular).strikethrough(!si, color: Tono.acento).opacity(si ? 1 : 0.5);
                Text("/").opacity(0.4);
                Text("No").fontWeight(si ? .regular : .black).strikethrough(si, color: Tono.acento).opacity(si ? 0.5 : 1)
            }.font(.system(size: 14.5, design: .serif)).underline(encima).frame(height: 22))
    }
}

/// Dos filetes, uno gordo y otro fino.
struct Doble: View {
    var body: some View {
        VStack(spacing: 2) {
            Rectangle().frame(height: 2.6); Rectangle().frame(height: 0.8)
        }.foregroundStyle(Tono.tinta).accessibilityHidden(true)
    }
}

private struct VentanaDePeriodico: View {
    @Environment(Modelo.self) var m
    let dentro: AnyView
    var body: some View {
        GeometryReader { g in
            let corto = g.size.width < 900, portada = m.seccion == .hoy
            VStack(spacing: 0) {
                HStack(spacing: 18) {
                    // Encima, lo que va en letra pequeña
                    let a = LoDeArriba(m)
                    Text(a.fecha).padding(.leading, semaforo.width + 6); Spacer(minLength: 0)
                    if !portada {
                        Text(Cabecero.nombre).font(.system(size: 19, weight: .black, design: .serif)).kerning(-0.3).foregroundStyle(
                            Tono.tinta);
                        Spacer(minLength: 0)
                    }
                    if !corto || portada { Text([a.grados, Cabecero.edicion(m.ahora)].filter { !$0.isEmpty }.joined(separator: "  ·  ")) }
                }.font(.system(size: 12, design: .serif)).italic().foregroundStyle(.secondary).lineLimit(1).frame(
                    height: semaforo.height + 6
                ).padding(.trailing, 28)
                if portada { Cabecero(ancho: g.size.width).padding(.horizontal, 28) }
                VStack(spacing: 0) {
                    if portada { Doble() } else { Rectangle().fill(Tono.tinta).frame(height: 0.8) }
                    HStack(spacing: 0) {
                        ForEach(m.menu) { p in
                            BotonDelMenu(p: p) { e in
                                HStack(spacing: 4) {
                                    Text(p.s == .hoy ? "Front page" : p.s.rawValue).underline(e && !p.elegida);
                                    if p.esperan > 0 { Text("\(p.esperan)").foregroundStyle(p.elegida ? Tono.fondo : Tono.acento) }
                                }
                                .font(.system(size: corto ? 12.5 : 14, weight: p.elegida ? .bold : .medium, design: .serif)).lineLimit(1)
                                .fixedSize().padding(.horizontal, corto ? 6 : 11).frame(maxHeight: .infinity).foregroundStyle(
                                    p.elegida ? Tono.fondo : Tono.tinta
                                ).background(p.elegida ? Tono.tinta : .clear)
                            }
                        }
                        Spacer(minLength: 4)
                        if !corto {
                            ForEach(AManoDelMenu.todas) { a in
                                Button {
                                    a.hacer(m)
                                } label: {
                                    Text(a.id).font(.system(size: 14, design: .serif)).italic().padding(.horizontal, 9).frame(
                                        maxHeight: .infinity
                                    ).contentShape(.rect)
                                }.buttonStyle(.plain).help(a.dice).accessibilityLabel(a.id)
                            }
                        }
                    }.frame(height: 31)
                    Rectangle().fill(Tono.tinta).frame(height: 0.8)
                }.padding(.horizontal, 28)
                dentro
            }.frame(width: g.size.width, height: g.size.height).background { Tono.fondo }
        }.ignoresSafeArea()
    }
}

/// El nombre del periódico.
struct Cabecero: View {
    let ancho: CGFloat
    static var nombre: String { Persona.yo.nombre.isEmpty ? "The Gazette" : "The \(Persona.yo.nombre) Gazette" }
    static func edicion(_ t: Date) -> String {
        let h = Fechas.cal.component(.hour, from: t);
        return h < 6 || h >= 21 ? "Night edition" : h < 14 ? "Morning edition" : "Afternoon edition"
    }
    var body: some View {
        Text(Self.nombre).font(.system(size: min(76, ancho / 13), weight: .black, design: .serif)).kerning(-1.6).lineLimit(1)
            .minimumScaleFactor(0.5).frame(maxWidth: .infinity).padding(.bottom, 8).padding(.top, 0)
    }
}

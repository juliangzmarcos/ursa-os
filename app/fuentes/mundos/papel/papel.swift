// papel.swift — el mundo Papel: un cuaderno bueno. Casi nada lleva caja: se separa con aire y con rayas finas, y lo que se dice al margen
// está escrito a mano. Lo que pide que se le mire va en una ficha, pegada con cinta.
import SwiftUI

struct MundoPapel: Mundo {
    func ventana(_ dentro: AnyView) -> AnyView { AnyView(VentanaDePapel(dentro: dentro)) }
    func fondo(_ s: Modelo.Seccion) -> AnyView { AnyView(HojaDePapel()) }
    func noche(_ dia: Date) -> AnyView { AnyView(NocheEnPapel(dia: dia)) }
    func cajaDeNoche() -> AnyView {
        AnyView(
            RoundedRectangle(cornerRadius: 3).fill(Tono.carta.opacity(0.94)).overlay {
                Trazo(que: .caja, semilla: 5, grosor: 1.1, color: Tono.tinta.opacity(0.4))
            })
    }
    #if os(macOS)
        func deLejos(_ d: DeLejos) -> AnyView { AnyView(PapelDeLejos(d: d)) }
    #endif
    func hoy() -> AnyView { AnyView(HoyEnPapel()) }

    func bloque(_ b: Cuadro) -> AnyView {
        let t = VStack(alignment: .leading, spacing: 11) {
            if let titulo = b.titulo {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(titulo).font(.system(size: 18, weight: .semibold)).kerning(-0.2).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 6)
                    if !b.nota.isEmpty { Text(b.nota).font(.aMano(16)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7) }
                }
            }
            b.contenido
        }.frame(maxWidth: .infinity, alignment: .topLeading)
        guard let c = b.color else { return AnyView(t.padding(.vertical, 6)) }
        return AnyView(
            t.padding(.horizontal, 18).padding(.vertical, 17).background { caja(nil, 14) }.overlay(alignment: .top) {
                Rectangle().fill(c.opacity(0.34)).frame(width: 74, height: 19).rotationEffect(.degrees(-1.6)).offset(y: -9)
                    .accessibilityHidden(true)
            })
    }
    func caja(_ color: Color?, _ radio: CGFloat) -> AnyView {
        let r = RoundedRectangle(cornerRadius: Estilo.radio(radio), style: .continuous)
        return AnyView(
            r.fill(Tono.carta).shadow(color: .black.opacity(0.07), radius: 9, y: 3).overlay {
                r.strokeBorder(Tono.tinta.opacity(0.09), lineWidth: 1)
            })
    }
    func titulo(_ texto: String, _ nota: String) -> AnyView {
        AnyView(
            NombreYNota(debajo: 11, nota: nota.isEmpty ? nil : Text(nota).font(.aMano(19))) {
                Text(texto).font(.system(size: 32, weight: .semibold)).kerning(-0.7).background(alignment: .bottom) {
                    Trazo(que: .subrayado, semilla: texto.count, grosor: 2.2, color: Tono.acento.opacity(0.75)).frame(height: 11).offset(
                        y: 9)
                }
            }.padding(.bottom, 8))
    }
    func icono(_ simbolo: String, _ color: Color, _ lado: CGFloat) -> AnyView {
        AnyView(
            Image(systemName: simbolo).font(.system(size: lado * 0.5, weight: .light)).foregroundStyle(Tono.tinta).frame(
                width: lado, height: lado))
    }
    func boton(_ b: BotonCrudo) -> AnyView {
        let r = RoundedRectangle(cornerRadius: 10, style: .continuous)
        switch b.clase {
        case .fuerte, .panel:
            let f = b.clase == .fuerte
            return AnyView(
                b.texto.font(.system(size: 13, weight: f ? .semibold : .medium)).lineLimit(1).minimumScaleFactor(0.7).padding(
                    .horizontal, 13
                ).frame(maxWidth: .infinity, minHeight: 35)
                    .foregroundStyle(f ? Tono.fondo : Tono.tinta).background(
                        f ? Tono.acento.opacity(b.encima ? 0.86 : 1) : Tono.tinta.opacity(b.encima ? 0.05 : 0), in: r
                    )
                    .overlay { if !f { r.strokeBorder(Tono.tinta.opacity(0.24)) } }.opacity(b.pulsado ? 0.75 : 1).contentShape(.rect))
        case .mini:
            return AnyView(
                b.texto.font(.system(size: 12, weight: .medium)).lineLimit(1).fixedSize().padding(.horizontal, 10).padding(.vertical, 4.5)
                    .foregroundStyle(b.color ?? Tono.tinta)
                    .background((b.color ?? Tono.tinta).opacity(b.encima ? 0.1 : 0), in: .capsule).overlay {
                        Capsule(style: .circular).strokeBorder((b.color ?? Tono.tinta).opacity(0.32))
                    }
                    .opacity(b.pulsado ? 0.6 : 1).contentShape(.capsule))
        case .fila:
            return AnyView(
                b.texto.contentShape(.rect).padding(.horizontal, 8).background(
                    Tono.tinta.opacity(b.pulsado ? 0.08 : b.encima ? 0.04 : 0), in: .rect(cornerRadius: 8)
                ).padding(.horizontal, -8))
        }
    }
    func casilla(_ color: Color, encima: Bool) -> AnyView {
        AnyView(
            Canvas { c, s in
                let r = CGRect(origin: .zero, size: s).insetBy(dx: 3.5, dy: 3.5)
                c.stroke(Pulso.caja(r, 7), with: .color(Tono.tinta.opacity(0.75)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                if encima {
                    c.stroke(
                        Pulso.visto(r.insetBy(dx: -1, dy: -2), 1), with: .color(Tono.personal),
                        style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                }
            }.frame(width: 23, height: 23).contentShape(.rect))
    }
    func escribir(_ campo: AnyView, simbolo: String, activo: Bool, compacta: Bool) -> AnyView {
        AnyView(
            VStack(spacing: 3) {
                HStack(spacing: 11) {
                    Image(systemName: simbolo).font(.system(size: 15, weight: .light)).foregroundStyle(.secondary).frame(width: 18); campo
                }.padding(.horizontal, 4).frame(minHeight: compacta ? 34 : 40)
                Trazo(que: .raya, semilla: 11, grosor: activo ? 1.8 : 1.1, color: Tono.tinta.opacity(activo ? 0.9 : 0.35)).frame(height: 5)
            })
    }
    func numero(_ n: Int) -> AnyView {
        AnyView(
            Text("\(n)").font(.aMano(20)).foregroundStyle(Tono.tinta).frame(width: 28, height: 28).background {
                if n == 1 { Trazo(que: .vuelta, semilla: 5, grosor: 1.6, color: Tono.acento) }
            })
    }
    func raya() -> AnyView { AnyView(Rectangle().fill(Tono.tinta.opacity(0.12)).frame(height: 1).frame(maxWidth: .infinity)) }
    /// Un círculo a lápiz, repasado con tinta hasta donde se lleva.
    func anillo(_ v: Double, _ color: Color, _ grosor: CGFloat, _ centro: AnyView) -> AnyView {
        AnyView(
            ZStack {
                Canvas { c, s in
                    let r = CGRect(origin: .zero, size: s).insetBy(dx: 5, dy: 5)
                    c.stroke(
                        Pulso.vuelta(r, 4), with: .color(Tono.tinta.opacity(0.22)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                    if v > 0 {
                        for (i, k) in [0.0, 1.6].enumerated() {
                            c.stroke(
                                Pulso.vuelta(r.insetBy(dx: k, dy: k), 4 + i, hasta: min(1.02, v)), with: .color(color),
                                style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        }
                    }
                }
                centro
            })
    }
    /// Sin caja: una raya al lado, como lo que se apunta en el margen.
    func hueco(_ dentro: AnyView, _ color: Color?, _ radio: CGFloat) -> AnyView {
        AnyView(
            dentro.padding(.leading, 14).padding(.vertical, 5).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .leading)
            {
                Capsule().fill((color ?? Tono.tinta).opacity(color == nil ? 0.2 : 0.75)).frame(width: 2.5)
            })
    }
    /// El número, a mano; el más cercano, rodeado.
    func cuenta(_ c: DiasPara) -> AnyView {
        AnyView(
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("\(c.dias)").font(.aMano(33)).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, c.dias > 99 ? 7 : 0)
                        .foregroundStyle(c.color).frame(
                            width: 52, height: 46
                        ).background {
                            if c.primera { Trazo(que: .vuelta, semilla: 6, grosor: 1.8, color: c.color) }
                        }
                    LineasDeCuenta(c: c, t: 14); Text(c.palabra).font(.aMano(16)).foregroundStyle(.secondary)
                }.padding(.vertical, 5)
                raya()
            })
    }

    /// Rodeada a mano, como lo del menú.
    func pestana(_ texto: String, elegida: Bool, encima: Bool) -> AnyView {
        AnyView(
            Text(texto).font(.system(size: 13.5, weight: elegida ? .semibold : .regular)).underline(encima && !elegida, pattern: .dot)
                .padding(.horizontal, 12).frame(height: 28)
                .overlay {
                    if elegida { Trazo(que: .vuelta, semilla: texto.count, grosor: 1.6, color: Tono.acento).padding(.horizontal, 1) }
                }.contentShape(.rect))
    }
    func pestanas(_ dentro: AnyView) -> AnyView { dentro }
    func interruptor(_ si: Bool, encima: Bool) -> AnyView {
        AnyView(
            Canvas { c, s in
                let r = CGRect(origin: .zero, size: s).insetBy(dx: 2, dy: 3), p = Path(roundedRect: r, cornerRadius: r.height / 2),
                    b = CGRect(x: si ? r.maxX - r.height : r.minX, y: r.minY, width: r.height, height: r.height).insetBy(dx: 2.5, dy: 2.5)
                if si {
                    var d = c; d.clip(to: p);
                    for x in stride(from: r.minX - r.height, through: r.maxX, by: 4) {
                        d.stroke(
                            Pulso.raya(CGPoint(x: x, y: r.maxY), CGPoint(x: x + r.height, y: r.minY), Int(x), tiembla: 0.5),
                            with: .color(Tono.acento.opacity(0.75)), lineWidth: 1.3)
                    }
                }
                c.stroke(p, with: .color(Tono.tinta.opacity(encima ? 0.95 : 0.7)), lineWidth: 1.4);
                c.fill(Path(ellipseIn: b), with: .color(si ? Tono.acento : Tono.fondo));
                c.stroke(Pulso.vuelta(b, 4), with: .color(Tono.tinta.opacity(0.85)), lineWidth: 1.3)
            }.frame(width: 42, height: 25))
    }
}

/// La hoja: papel cálido con sus puntitos, como los cuadernos de planificar.
struct HojaDePapel: View {
    var body: some View {
        Canvas { c, s in
            var p = Path()
            for x in stride(from: 13.0, through: s.width, by: 26) {
                for y in stride(from: 13.0, through: s.height, by: 26) {
                    p.addEllipse(in: CGRect(x: x - 0.7, y: y - 0.7, width: 1.4, height: 1.4))
                }
            }
            c.fill(p, with: .color(Tono.tinta.opacity(0.13)))
        }.background(Tono.fondo).accessibilityHidden(true)
    }
}

private struct VentanaDePapel: View {
    @Environment(Modelo.self) var m
    let dentro: AnyView
    var body: some View {
        GeometryReader { g in
            let corto = g.size.width < 900
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 1) {
                    OsaDeLaSemana(color: Tono.tinta).frame(width: corto ? 34 : 52).padding(.leading, corto ? 3 : 12).padding(.bottom, 20)
                    ForEach(m.menu) { p in
                        BotonDelMenu(p: p) { e in
                            HStack(spacing: 10) {
                                Image(systemName: p.s.icono).font(.system(size: 14, weight: .light)).frame(width: 20)
                                if !corto { Text(p.s.rawValue).font(.system(size: 14.5, weight: p.elegida ? .semibold : .regular)) }
                                if p.esperan > 0, !corto { Text("\(p.esperan)").font(.aMano(16)).foregroundStyle(Tono.examen) }
                                if !corto { Spacer(minLength: 0) }
                            }
                            .foregroundStyle(p.elegida || e ? Tono.tinta : Tono.tinta.opacity(0.62)).padding(.horizontal, corto ? 8 : 13)
                            .frame(height: 35)
                            .background {
                                if p.elegida {
                                    Trazo(que: .vuelta, semilla: p.s.rawValue.count + 2, grosor: 1.7, color: Tono.acento).padding(
                                        .trailing, corto ? 0 : 22
                                    ).padding(.vertical, -1)
                                }
                            }
                        }
                    }
                    Spacer(minLength: 10)
                    ForEach(AManoDelMenu.todas) { a in
                        Button {
                            a.hacer(m)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: a.simbolo).font(.system(size: 14, weight: .light)).frame(width: 20);
                                if !corto { Text(a.id).font(.system(size: 14)).underline(pattern: .dot) }
                            }.padding(.horizontal, corto ? 8 : 13).frame(height: 32).contentShape(.rect)
                        }.buttonStyle(.plain).help(a.dice).accessibilityLabel(a.id)
                    }
                }
                .padding(.top, semaforo.height + 16).padding(.bottom, 18).padding(.leading, 12).frame(
                    width: corto ? 62 : 176, alignment: .leading)
                dentro
            }
            .frame(width: g.size.width, height: g.size.height).background { HojaDePapel() }
        }.ignoresSafeArea()
    }
}

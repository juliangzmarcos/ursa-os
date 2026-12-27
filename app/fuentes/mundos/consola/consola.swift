// consola.swift — el mundo Consola: una terminal de verdad. Todo es texto en una rejilla: los marcos son de caracteres, los avances son
// bloques, los botones van entre corchetes y el menú es la barra de abajo, con sus números (⌘1…⌘9).
import SwiftUI

struct MundoConsola: Mundo {
    func ventana(_ dentro: AnyView) -> AnyView { AnyView(VentanaDeConsola(dentro: dentro)) }
    func fondo(_ s: Modelo.Seccion) -> AnyView { AnyView(Tono.fondo) }
    func noche(_ dia: Date) -> AnyView { AnyView(NocheEnConsola()) }
    func cajaDeNoche() -> AnyView { AnyView(Tono.fondo.overlay { Marco() }) }
    #if os(macOS)
        func deLejos(_ d: DeLejos) -> AnyView { AnyView(ConsolaDeLejos(d: d)) }
    #endif
    func hoy() -> AnyView { AnyView(HoyEnConsola()) }

    func bloque(_ b: Cuadro) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 10) { b.contenido }.padding(.horizontal, 15).padding(.top, 19).padding(.bottom, 14).frame(
                maxWidth: .infinity, alignment: .topLeading
            )
            .background { Marco(color: b.color == nil ? nil : Tono.acento).padding(.top, 8) }
            .overlay(alignment: .topLeading) {
                HStack(spacing: 0) {
                    if let t = b.titulo {
                        Text(" " + t.lowercased() + " ").fontWeight(.bold).foregroundStyle(b.color == nil ? Tono.acento : Tono.fondo)
                            .background(b.color == nil ? Tono.fondo : Tono.acento).accessibilityAddTraits(.isHeader)
                    }; Spacer(minLength: 12);
                    if !b.nota.isEmpty { Text(" " + b.nota + " ").foregroundStyle(.secondary).background(Tono.fondo).lineLimit(1) }
                }.font(.mono(12.5)).padding(.horizontal, 13)
            })
    }
    func caja(_ color: Color?, _ radio: CGFloat) -> AnyView { AnyView(Tono.fondo.overlay { Marco(color: color) }) }
    /// La orden que lo habría sacado.
    func titulo(_ texto: String, _ nota: String) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 9) {
                    Text("❯").foregroundStyle(Tono.acento); Text("ursa \(texto.lowercased())").fontWeight(.bold); Cursor()
                }.font(.mono(21))
                if !nota.isEmpty { Text("# " + nota).font(.mono(13)).foregroundStyle(.secondary) }
            })
    }
    func etiqueta(_ texto: Text, _ color: Color) -> AnyView {
        AnyView(Text("#\(texto)").font(.mono(11.5)).foregroundStyle(color).lineLimit(1).fixedSize())
    }
    func icono(_ simbolo: String, _ color: Color, _ lado: CGFloat) -> AnyView {
        AnyView(Text("▪").font(.mono(lado * 0.5)).foregroundStyle(color).frame(width: 16, height: lado * 0.7))
    }
    func boton(_ b: BotonCrudo) -> AnyView {
        let k = b.color ?? Tono.tinta
        switch b.clase {
        case .fuerte:
            return AnyView(
                b.texto.font(.mono(12.5)).fontWeight(.bold).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 10).frame(
                    maxWidth: .infinity, minHeight: 29
                ).foregroundStyle(Tono.fondo).background(Tono.acento.opacity(b.pulsado ? 0.7 : b.encima ? 0.86 : 1)).contentShape(.rect))
        case .panel:
            return AnyView(
                HStack(spacing: 0) {
                    Text("[ "); b.texto.lineLimit(1).minimumScaleFactor(0.6); Text(" ]")
                }.font(.mono(12.5)).frame(maxWidth: .infinity, minHeight: 29).foregroundStyle(b.encima ? Tono.fondo : Tono.tinta)
                    .background(b.encima ? Tono.tinta : Tono.tinta.opacity(0.05)).opacity(b.pulsado ? 0.7 : 1).contentShape(.rect))
        case .mini:
            return AnyView(
                HStack(spacing: 0) {
                    Text("["); b.texto; Text("]")
                }.font(.mono(12)).lineLimit(1).fixedSize().padding(.horizontal, 3).padding(.vertical, 3).foregroundStyle(
                    b.encima ? Tono.fondo : k
                ).background(b.encima ? k : .clear).opacity(b.pulsado ? 0.6 : 1).contentShape(.rect))
        case .fila:
            return AnyView(
                b.texto.contentShape(.rect).padding(.horizontal, 8).background(Tono.tinta.opacity(b.pulsado ? 0.16 : b.encima ? 0.08 : 0))
                    .overlay(alignment: .leading) { if b.encima { Rectangle().fill(Tono.acento).frame(width: 2) } }.padding(.horizontal, -8)
            )
        }
    }
    func casilla(_ color: Color, encima: Bool) -> AnyView {
        AnyView(
            Text(encima ? "[x]" : "[ ]").font(.mono(13)).foregroundStyle(encima ? Tono.acento : Tono.tinta.opacity(0.7)).fixedSize()
                .contentShape(.rect))
    }
    func escribir(_ campo: AnyView, simbolo: String, activo: Bool, compacta: Bool) -> AnyView {
        AnyView(
            HStack(spacing: 9) {
                Text("❯").font(.mono(14)).fontWeight(.bold).foregroundStyle(Tono.acento); campo
            }.padding(.horizontal, 12).frame(minHeight: compacta ? 34 : 40).background { Marco(color: activo ? Tono.acento : nil) })
    }
    func numero(_ n: Int) -> AnyView {
        AnyView(
            Text(n < 10 ? "0\(n)" : "\(n)").font(.mono(13)).fontWeight(.bold).foregroundStyle(
                n == 1 ? Tono.acento : Tono.tinta.opacity(0.55)
            ).frame(width: 22, height: 20))
    }
    func raya() -> AnyView {
        AnyView(
            Discontinua().stroke(Tono.tinta.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [5, 3])).frame(height: 1).frame(
                maxWidth: .infinity))
    }
    /// Un cuadrado que se va cerrando.
    func anillo(_ v: Double, _ color: Color, _ grosor: CGFloat, _ centro: AnyView) -> AnyView {
        AnyView(
            ZStack {
                Rectangle().inset(by: 2).stroke(Tono.tinta.opacity(0.22), style: StrokeStyle(lineWidth: 3, dash: [3, 2]));
                Rectangle().inset(by: 2).trim(from: 0, to: min(1, max(0, v))).stroke(
                    color, style: StrokeStyle(lineWidth: 3, dash: [3, 2]));
                centro
            })
    }
    func hueco(_ dentro: AnyView, _ color: Color?, _ radio: CGFloat) -> AnyView {
        AnyView(
            dentro.padding(.leading, 13).padding(.vertical, 3).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .leading)
            { Rectangle().fill(color ?? Tono.tinta.opacity(0.35)).frame(width: 2) })
    }
    /// T-09  Examen final…  y la barra que se vacía.
    func cuenta(_ c: DiasPara) -> AnyView {
        AnyView(
            HStack(alignment: .top, spacing: 12) {
                Text("T-" + (c.dias < 10 ? "0" : "") + "\(c.dias)").font(.mono(16)).fontWeight(.bold).foregroundStyle(c.color)
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.titulo).font(.mono(13)).fixedSize(horizontal: false, vertical: true);
                    Text(c.cuando).font(.mono(11.5)).foregroundStyle(.secondary);
                    Bloques(v: 1 - min(1, Double(c.dias) / 30), color: c.color)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.vertical, 4))
    }

    func pestana(_ texto: String, elegida: Bool, encima: Bool) -> AnyView {
        AnyView(
            Text(" \(texto.lowercased()) ").font(.mono(13)).fontWeight(elegida ? .bold : .regular).foregroundStyle(
                elegida ? Tono.fondo : Tono.tinta
            ).background(elegida ? Tono.acento : encima ? Tono.tinta.opacity(0.14) : .clear).frame(height: 26).contentShape(.rect))
    }
    func pestanas(_ dentro: AnyView) -> AnyView {
        AnyView(
            HStack(spacing: 2) {
                Text("[").foregroundStyle(.secondary); dentro; Text("]").foregroundStyle(.secondary)
            }.font(.mono(13)))
    }
    func interruptor(_ si: Bool, encima: Bool) -> AnyView {
        AnyView(
            Text(si ? "[ on]" : "[off]").font(.mono(13)).fontWeight(.bold).foregroundStyle(si ? Tono.acento : Tono.tinta.opacity(0.55))
                .background(encima ? Tono.tinta.opacity(0.14) : .clear))
    }
}

private struct Discontinua: Shape {
    func path(in r: CGRect) -> Path {
        Path {
            $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        }
    }
}

/// Un marco de línea doble en las esquinas, como los de las aplicaciones de terminal.
struct Marco: View {
    var color: Color?
    var body: some View {
        Canvas { c, s in
            let r = CGRect(origin: .zero, size: s).insetBy(dx: 0.5, dy: 0.5), k = color ?? Tono.tinta.opacity(0.32), l = 7.0
            c.stroke(Path(r), with: .color(color?.opacity(0.7) ?? Tono.tinta.opacity(0.26)), lineWidth: 1)
            for (x, y, a, b) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1, 1), (r.minX, r.maxY, 1, -1), (r.maxX, r.maxY, -1, -1)] {
                c.stroke(
                    Path {
                        $0.move(to: CGPoint(x: x + a * l, y: y)); $0.addLine(to: CGPoint(x: x, y: y));
                        $0.addLine(to: CGPoint(x: x, y: y + b * l))
                    }, with: .color(k.opacity(1)), lineWidth: 2)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
/// El cursor. Parpadea solo donde se escribe la orden.
struct Cursor: View {
    var body: some View {
        EnMarcha(cuadros: 4) { ya in
            Rectangle().fill(Tono.acento).frame(width: 11, height: 20).opacity(
                Int(ya.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? 1 : 0.15)
        }.accessibilityHidden(true)
    }
}

private struct VentanaDeConsola: View {
    @Environment(Modelo.self) var m
    let dentro: AnyView
    var body: some View {
        GeometryReader { g in
            let corto = g.size.width < 1090, justo = g.size.width < 780
            VStack(spacing: 0) {
                // La barra de título de la terminal
                Text(
                    "\(Persona.yo.nombre.isEmpty ? "ursa" : Texto.sinTildes(Persona.yo.nombre.lowercased())) — ursa \(m.seccion.rawValue.lowercased()) — \(Int(g.size.width / 7.8))×\(Int(g.size.height / 17))"
                ).font(.mono(12)).foregroundStyle(.secondary).frame(maxWidth: .infinity).frame(height: semaforo.height).background(
                    Tono.tinta.opacity(0.06))
                dentro
                HStack(spacing: 0) {
                    if !justo { Text(" [ursa] ").fontWeight(.bold) }
                    ForEach(Array(m.menu.enumerated()), id: \.element.id) { i, p in
                        BotonDelMenu(p: p) { e in
                            Text("\(i + 1):\(p.s.rawValue.lowercased())\(p.elegida ? "*" : p.esperan > 0 ? "!" : "")").fontWeight(
                                p.elegida || p.esperan > 0 ? .bold : .regular
                            ).lineLimit(1).fixedSize().padding(.horizontal, justo ? 3 : corto ? 4 : 7).frame(maxHeight: .infinity)
                                .foregroundStyle(p.elegida || e ? Tono.acento : Tono.fondo).background(
                                    p.elegida ? Tono.fondo : e ? Tono.fondo.opacity(0.75) : .clear)
                        }
                    }
                    Spacer(minLength: 6)
                    if !corto {
                        ForEach(AManoDelMenu.todas) { a in
                            Button {
                                a.hacer(m)
                            } label: {
                                Text(a.id.lowercased()).underline().padding(.horizontal, 6).frame(maxHeight: .infinity).contentShape(.rect)
                            }.buttonStyle(.plain).help(a.dice).accessibilityLabel(a.id)
                        }
                    }
                    Text(justo ? "\(Fechas.hora(m.ahora)) " : " \(Fechas.hora(m.ahora)) \(Fechas.corta(m.ahora)) ").lineLimit(1).fixedSize()
                }.font(.mono(corto ? 11.5 : 12.5)).foregroundStyle(Tono.fondo).frame(height: 26).background(Tono.acento)
            }.frame(width: g.size.width, height: g.size.height).background { Tono.fondo }
        }.ignoresSafeArea()
    }
}

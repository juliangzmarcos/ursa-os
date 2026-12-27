// ciudad.swift — el mundo Ciudad: una torre de noche. Lo de fuera es azul y está a oscuras; cada bloque es una habitación con la luz
// encendida, con sus paredes, su forjado y su lámpara. El menú son los botones del ascensor.
import SwiftUI

struct MundoCiudad: Mundo {
    func ventana(_ dentro: AnyView) -> AnyView { AnyView(VentanaDeCiudad(dentro: dentro)) }
    func fondo(_ s: Modelo.Seccion) -> AnyView {
        #if os(iOS)
            let luna = CGPoint(x: 0.88, y: 0.262)  // el título llega de lado a lado: la luna, debajo, a la derecha del botón
        #else
            let luna = CGPoint(x: 0.88, y: 0.13)
        #endif
        return AnyView(
            Horizonte(lunaEn: luna, conLuna: s == .hoy, soloCielo: s == .oficina).equatable().overlay(
                Color(0x0f1a36, 0x0f1a36).opacity(s == .hoy ? 0 : 0.55)))
    }
    func noche(_ dia: Date) -> AnyView {
        AnyView(
            Horizonte(luna: Luna.fase(dia), lunaEn: CGPoint(x: 0.86, y: 0.15), alto: 0.5).overlay(Color(0x0b1430, 0x0b1430).opacity(0.4)))
    }
    func cajaDeNoche() -> AnyView {
        let r = RoundedRectangle(cornerRadius: Estilo.radio(18))
        return AnyView(r.fill(Color(0x0f1a3c, 0x0f1a3c).opacity(0.95)).overlay { r.strokeBorder(Color(0x5a72b4, 0x5a72b4), lineWidth: 2) })
    }
    func hoy() -> AnyView { AnyView(HoyEnLaTorre()) }
    #if os(macOS)
        func deLejos(_ d: DeLejos) -> AnyView { AnyView(CiudadDeLejos(d: d)) }
    #endif

    func bloque(_ b: Cuadro) -> AnyView { AnyView(Habitacion(b: b)) }
    func caja(_ color: Color?, _ radio: CGFloat) -> AnyView { AnyView(ParedConLuz()) }
    /// Un rótulo de neón.
    func titulo(_ texto: String, _ nota: String) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 4) {
                Text(texto.uppercased()).font(.rotulo(35)).kerning(1).neon(Tono.acento)
                if !nota.isEmpty { Text(nota).foregroundStyle(Tono.tinta.opacity(0.8)) }
            })
    }
    func icono(_ simbolo: String, _ color: Color, _ lado: CGFloat) -> AnyView {
        AnyView(
            Image(systemName: simbolo).font(.system(size: lado * 0.46, weight: .semibold)).foregroundStyle(color).frame(
                width: lado, height: lado))
    }
    func boton(_ b: BotonCrudo) -> AnyView { AnyView(BotonDeCiudad(b: b)) }
    func casilla(_ color: Color, encima: Bool) -> AnyView {
        AnyView(
            RoundedRectangle(cornerRadius: 5).strokeBorder(Tono.tinta.opacity(encima ? 1 : 0.6), lineWidth: 1.8).background {
                if encima { RoundedRectangle(cornerRadius: 5).fill(Tono.tinta.opacity(0.12)) }
            }
            .overlay { if encima { Image(systemName: "checkmark").font(.system(size: 10, weight: .black)).foregroundStyle(Tono.tinta) } }
            .frame(width: 21, height: 21).contentShape(.rect))
    }
    /// El telefonillo del portal.
    func escribir(_ campo: AnyView, simbolo: String, activo: Bool, compacta: Bool) -> AnyView {
        AnyView(
            HStack(spacing: 11) {
                Image(systemName: simbolo).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tono.acento).frame(width: 18); campo
            }
            .padding(.leading, 14).padding(.trailing, 8).frame(minHeight: compacta ? 38 : 45).background {
                RoundedRectangle(cornerRadius: 7).fill(Color(0xfff7dc, 0x0d1733)).overlay {
                    RoundedRectangle(cornerRadius: 7).strokeBorder(
                        activo ? Tono.acento : Color(0x1d2540, 0x4a5b8c), lineWidth: activo ? 2 : 1.4)
                }
            })
    }
    func numero(_ n: Int) -> AnyView {
        AnyView(
            Text("\(n)").font(.rotulo(17)).foregroundStyle(n == 1 ? Color(0xffd35c, 0x14213d) : Tono.tinta).frame(width: 26, height: 26)
                .background(n == 1 ? AnyShapeStyle(Tono.tinta) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 4)).overlay {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(Tono.tinta, lineWidth: 1.6)
                })
    }
    func raya() -> AnyView { AnyView(Rectangle().fill(Tono.tinta.opacity(0.18)).frame(height: 1.2).frame(maxWidth: .infinity)) }
    /// Un reloj de fachada: doce marcas y la aguja.
    func anillo(_ v: Double, _ color: Color, _ grosor: CGFloat, _ centro: AnyView) -> AnyView {
        AnyView(
            ZStack {
                Canvas { c, s in
                    let r = Double(min(s.width, s.height)) / 2 - 2, o = CGPoint(x: s.width / 2, y: s.height / 2)
                    c.fill(
                        Path(ellipseIn: CGRect(x: o.x - r, y: o.y - r, width: r * 2, height: r * 2)),
                        with: .color(Color(0xfff7dc, 0x0d1733)));
                    c.stroke(
                        Path(ellipseIn: CGRect(x: o.x - r, y: o.y - r, width: r * 2, height: r * 2)), with: .color(Tono.tinta),
                        lineWidth: 1.8)
                    for i in 0..<12 {
                        let a = (Double(i) / 12 - 0.25) * Double.vuelta, ya = Double(i) / 12 < v - 0.001, l = r * 0.20
                        c.stroke(
                            Path {
                                $0.move(to: o.hacia(a, r - 2.5)); $0.addLine(to: o.hacia(a, r - 2.5 - l))
                            }, with: .color(ya ? color : Tono.tinta.opacity(0.28)),
                            style: StrokeStyle(lineWidth: ya ? 3.4 : 1.6, lineCap: .round))
                    }
                }
                centro
            })
    }
    /// Una nota pegada en la pared.
    func hueco(_ dentro: AnyView, _ color: Color?, _ radio: CGFloat) -> AnyView {
        AnyView(
            dentro.padding(12).frame(maxWidth: .infinity, alignment: .leading).background {
                RoundedRectangle(cornerRadius: 4).fill(Color(0xfff7dc, 0x1a2950)).overlay(alignment: .leading) {
                    Rectangle().fill(color ?? .clear).frame(width: 5)
                }.clipShape(.rect(cornerRadius: 4)).overlay {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(Tono.tinta.opacity(0.45), lineWidth: 1.2)
                }
            })
    }
    /// Un cartel de los de «faltan tantos días».
    func cuenta(_ c: DiasPara) -> AnyView {
        AnyView(
            HStack(spacing: 13) {
                VStack(spacing: -4) {
                    Text("\(c.dias)").font(.rotulo(29)).foregroundStyle(c.primera ? Color(0xffd35c, 0xffd35c) : Tono.tinta);
                    Text(c.palabra).font(.system(size: 10, weight: .semibold)).foregroundStyle(
                        c.primera ? Color(0xf6ecd2, 0xf6ecd2) : Tono.tinta.opacity(0.7))
                }
                .frame(width: 52, height: 48).background(
                    c.primera ? Color(0x1d2540, 0x0d1733) : Color(0xfff7dc, 0x1a2950), in: .rect(cornerRadius: 4)
                ).overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(Tono.tinta, lineWidth: 1.5) }
                LineasDeCuenta(c: c, t: 13.5)
            }.padding(.vertical, 4))
    }

    /// Un rótulo encendido entre los apagados.
    func pestana(_ texto: String, elegida: Bool, encima: Bool) -> AnyView {
        AnyView(
            Text(texto).font(.system(size: 13, weight: .bold)).foregroundStyle(
                elegida ? Color(0x14213d, 0x14213d) : Color(0xf6ecd2, 0xf6ecd2).opacity(encima ? 1 : 0.7)
            ).padding(.horizontal, 13).frame(height: 26)
                .background {
                    if elegida {
                        RoundedRectangle(cornerRadius: 3).fill(Tono.acento).environment(\.colorScheme, .dark).neon(
                            Tono.acento, fuerza: 0.35)
                    }
                }.contentShape(.rect))
    }
    func pestanas(_ dentro: AnyView) -> AnyView {
        AnyView(
            dentro.padding(3).background(Color(0x0a0f1e, 0x0a0f1e), in: .rect(cornerRadius: 5)).overlay {
                RoundedRectangle(cornerRadius: 5).strokeBorder(Color(0x5f6d92, 0x5f6d92), lineWidth: 1.5)
            })
    }
    /// El de la luz.
    func interruptor(_ si: Bool, encima: Bool) -> AnyView {
        AnyView(
            RoundedRectangle(cornerRadius: 3).fill(Color(0x1d2540, 0x1d2540)).frame(width: 40, height: 22)
                .overlay(alignment: si ? .trailing : .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(si ? Color(0xffd45e, 0xffd45e) : Color(0x7f89a6, 0x7f89a6)).frame(
                        width: 18, height: 16
                    ).shadow(color: si ? Color(0xffb400, 0xffb400).opacity(0.9) : .clear, radius: 4).padding(3)
                }.opacity(encima ? 0.9 : 1))
    }
}

extension View {
    /// Letra de neón: blanca por dentro y el color alrededor.
    func neon(_ k: Color, fuerza: Double = 1) -> some View {
        foregroundStyle(k).shadow(color: k.opacity(0.85 * fuerza), radius: 1.2).shadow(color: k.opacity(0.55 * fuerza), radius: 9).shadow(
            color: k.opacity(0.35 * fuerza), radius: 24)
    }
}

/// La pared encendida, con su forjado arriba y abajo.
struct ParedConLuz: View {
    var sala: Sala?
    var body: some View {
        let k = Pigmento(0xf5d67f).con(Pigmento(sala?.colores.pared ?? 0xf5d67f), 0.75)
        ZStack {
            LinearGradient(colors: [k.por(1.03).color, k.por(0.95).color], startPoint: .top, endPoint: .bottom)
            GeometryReader { g in
                RadialGradient(
                    colors: [Color(0xfff8d2, 0xfff8d2).opacity(0.85), Color(0xfff3b8, 0xfff3b8).opacity(0)],
                    center: UnitPoint(x: 0.5, y: 0.04), startRadius: 0, endRadius: max(160, g.size.width * 0.55))
            }
            VStack(spacing: 0) {
                Forjado(alto: 6); Spacer(minLength: 0); Forjado(alto: 8)
            }
        }
        .overlay { Rectangle().strokeBorder(Color(0x10182e, 0x10182e), lineWidth: 1.6) }.overlay {
            Rectangle().strokeBorder(Color(0x6c7894, 0x6c7894), lineWidth: 4).padding(-4)
        }
        .shadow(color: Color(0xffd35c, 0xffd35c).opacity(0.16), radius: 16).environment(\.colorScheme, .light)
    }
}
struct Forjado: View {
    var alto: CGFloat = 12
    var body: some View {
        Rectangle().fill(
            LinearGradient(colors: [Color(0x8a96b0, 0x8a96b0), Color(0x5c6784, 0x5c6784)], startPoint: .top, endPoint: .bottom)
        ).frame(height: alto)
            .overlay(alignment: .bottom) { Rectangle().fill(Color(0x10182e, 0x10182e)).frame(height: 1.4) }.overlay(alignment: .top) {
                Rectangle().fill(Color(0x10182e, 0x10182e)).frame(height: 1.4)
            }
    }
}

extension EnvironmentValues {
    /// En la torre de «Hoy», qué habitación es cada bloque: con sus muebles abajo.
    var habitacion: Sala? {
        get { self[ClaveHabitacion.self] }
        set { self[ClaveHabitacion.self] = newValue }
    }
}
private struct ClaveHabitacion: EnvironmentKey { static let defaultValue: Sala? = nil }

/// Un bloque es una habitación. En la torre lleva además su suelo y sus muebles, y ocupa toda la planta.
private struct Habitacion: View {
    @Environment(\.habitacion) var sala
    @Environment(Modelo.self) var m: Modelo?
    let b: Cuadro
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let t = b.titulo {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(t.uppercased()).font(.rotulo(17.5)).kerning(0.5).foregroundStyle(Tono.tinta).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 6)
                    if !b.nota.isEmpty {
                        Text(b.nota).font(.system(size: 12, weight: .medium)).foregroundStyle(Tono.tinta.opacity(0.7)).lineLimit(1)
                    }
                }
            }
            b.contenido
            if let sala {
                Spacer(minLength: 0);
                Suelo(sala: sala, quien: b.titulo ?? sala.rawValue, gorro: Fechas.navidad(m?.ahora ?? .now)).padding(.horizontal, -18)
                    .padding(.bottom, -18)
            }
        }
        .foregroundStyle(Tono.tinta).padding(.horizontal, 18).padding(.top, 19).padding(.bottom, 18)
        .frame(maxWidth: .infinity, maxHeight: sala == nil ? nil : .infinity, alignment: .topLeading).background { ParedConLuz(sala: sala) }
        .clipped().environment(\.colorScheme, .light)
    }
}

/// La franja de abajo de una habitación, con sus muebles: vistos de frente y un poco desde arriba.
private struct Suelo: View {
    let sala: Sala, quien: String, gorro: Bool
    var body: some View {
        Canvas { c, s in
            let o = Obra(
                c: c, v: Mirada(o: CGPoint(x: 0, y: s.height - 7), ancho: CGVector(dx: 1, dy: 0), fondo: CGVector(dx: 0, dy: -0.30)))
            o.cara([o.v.p(0, 0, 0), o.v.p(s.width, 0, 0), o.v.p(s.width, 100, 0), o.v.p(0, 100, 0)], sala.colores.suelo)
            o.cuadro(0, 0, s.width, 4, sala.colores.suelo, borde: false)
            o.deFrente(sala, s.width)
        }.frame(height: 92).overlay { OsoDeSala(sala: sala, quien: quien, gorro: gorro) }.accessibilityHidden(true)
    }
}

/// Quien trabaja en ella: va y viene por delante de los muebles y hace lo que toca allí.
private struct OsoDeSala: View {
    @Environment(\.accessibilityReduceMotion) var quieto
    let sala: Sala, quien: String, gorro: Bool
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, y = g.size.height - 11, n = Double(quien.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 60)
            let r = Rutina(
                desde: CGPoint(x: w * 0.34, y: y),
                pasos: [
                    Paso(p: CGPoint(x: w * 0.34, y: y), dura: 11, gesto: .quieto),
                    Paso(p: CGPoint(x: w * 0.58, y: y), dura: 9, gesto: sala.gesto),
                    Paso(p: CGPoint(x: w * 0.80, y: y), dura: 7, gesto: .saluda),
                    Paso(p: CGPoint(x: w * 0.58, y: y), dura: 12, gesto: sala.gesto),
                ], prisa: 0.7
            ) { [$0, $1] }
            EnMarcha(cuadros: 10) { ya in
                Canvas { c, _ in
                    let t = quieto ? n : ya.timeIntervalSinceReferenceDate + n, s = r.en(t), e = 0.8
                    c.translateBy(x: s.p.x * (1 - e), y: s.p.y * (1 - e)); c.scaleBy(x: e, y: e);
                    OsoEntero.dibuja(c, quien, s, t: t, gorro: gorro)
                }
            }
        }.allowsHitTesting(false)
    }
}

private struct BotonDeCiudad: View {
    @Environment(\.colorScheme) var luz
    let b: BotonCrudo
    var body: some View {
        let dentro = luz == .light, letrero = Color(0xffd35c, 0x14213d), r = RoundedRectangle(cornerRadius: 5)
        switch b.clase {
        case .fuerte:
            // Un letrero encendido: dentro, oscuro con la letra de luz; en la calle, al revés
            b.texto.font(.rotulo(15)).kerning(0.3).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 13).frame(
                maxWidth: .infinity, minHeight: 37
            ).foregroundStyle(letrero)
                .background(
                    dentro ? Color(0x1d2540, 0x1d2540).opacity(b.encima ? 0.88 : 1) : Tono.acento.opacity(b.encima ? 0.88 : 1), in: r
                ).opacity(b.pulsado ? 0.8 : 1).contentShape(.rect)
        case .panel:
            b.texto.font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 13).frame(
                maxWidth: .infinity, minHeight: 37
            ).foregroundStyle(Tono.tinta)
                .background(Color(0xfff7dc, 0x1a2950).opacity(b.encima ? 1 : 0.72), in: r).overlay {
                    r.strokeBorder(Tono.tinta.opacity(0.7), lineWidth: 1.4)
                }.opacity(b.pulsado ? 0.7 : 1).contentShape(.rect)
        case .mini:
            b.texto.font(.system(size: 12, weight: .bold)).lineLimit(1).fixedSize().padding(.horizontal, 10).padding(.vertical, 4.5)
                .foregroundStyle(b.color ?? Tono.tinta)
                .background(Color(0xfff7dc, 0x1a2950).opacity(b.encima ? 1 : 0.6), in: .rect(cornerRadius: 4)).overlay {
                    RoundedRectangle(cornerRadius: 4).strokeBorder((b.color ?? Tono.tinta).opacity(0.6), lineWidth: 1.3)
                }.opacity(b.pulsado ? 0.6 : 1).contentShape(.rect)
        case .fila:
            b.texto.contentShape(.rect).padding(.horizontal, 8).background(
                Tono.tinta.opacity(b.pulsado ? 0.14 : b.encima ? 0.07 : 0), in: .rect(cornerRadius: 4)
            ).padding(.horizontal, -8)
        }
    }
}

// ---------------------------------------------------------------- la ventana

private struct VentanaDeCiudad: View {
    @Environment(Modelo.self) var m
    let dentro: AnyView
    var body: some View {
        GeometryReader { g in
            let corto = g.size.width < 900
            HStack(spacing: 0) {
                Ascensor(corto: corto).padding(.leading, 14).padding(.vertical, 14).padding(.top, semaforo.height - 4)
                dentro
            }
            .frame(width: g.size.width, height: g.size.height)
            .background {
                ZStack {
                    Horizonte(conLuna: m.seccion == .hoy, soloCielo: m.seccion == .oficina).equatable()
                    // En el chat se escribe directamente sobre la calle, sin tarjetas: las ventanas, casi apagadas
                    Color(0x0f1a36, 0x0f1a36).opacity(m.seccion == .hoy ? 0.12 : m.seccion == .claude ? 0.84 : 0.62)
                }
            }
        }.ignoresSafeArea()
    }
}

/// La botonera: arriba la pantallita con la planta, y un botón redondo para cada parte.
private struct Ascensor: View {
    @Environment(Modelo.self) var m
    let corto: Bool
    var body: some View {
        VStack(alignment: corto ? .center : .leading, spacing: 5) {
            HStack(spacing: 7) {
                Image(systemName: "arrowtriangle.up.fill").font(.system(size: 9));
                if !corto {
                    Text(m.seccion.rawValue.uppercased()).font(.rotulo(19)).kerning(1.4).lineLimit(1).minimumScaleFactor(0.6);
                    Spacer(minLength: 0)
                }
            }
            .neon(Tono.acento, fuerza: 0.7).padding(.horizontal, 11).frame(height: 38).frame(maxWidth: .infinity).background(
                Color(0x070c1c, 0x070c1c), in: .rect(cornerRadius: 5)
            ).overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.black.opacity(0.6)) }.padding(.bottom, 9)
            ForEach(m.menu) { p in
                BotonDelMenu(p: p) { e in
                    HStack(spacing: 11) {
                        Pulsador(simbolo: p.s.icono, si: p.elegida, encima: e).overlay(alignment: .topTrailing) {
                            if p.esperan > 0 {
                                Circle().fill(Color(0xff5a4a, 0xff5a4a)).frame(width: 10, height: 10).overlay {
                                    Circle().strokeBorder(Color(0x26365c, 0x26365c), lineWidth: 2)
                                }
                            }
                        }
                        if !corto {
                            Text(p.s.rawValue.uppercased()).font(.rotulo(15)).kerning(0.8).foregroundStyle(
                                p.elegida ? Tono.acento : Color(0xdfe5f2, 0xdfe5f2).opacity(e ? 1 : 0.8));
                            Spacer(minLength: 0)
                        }
                    }.frame(height: 38)
                }
            }
            Spacer(minLength: 8)
            ForEach(AManoDelMenu.todas) { a in
                Button {
                    a.hacer(m)
                } label: {
                    HStack(spacing: 11) {
                        Pulsador(simbolo: a.simbolo, si: false, encima: false);
                        if !corto {
                            Text(a.id.uppercased()).font(.rotulo(13)).kerning(0.4).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(
                                Color(0xdfe5f2, 0xdfe5f2).opacity(0.8));
                            Spacer(minLength: 0)
                        }
                    }.frame(height: 36).contentShape(.rect)
                }.buttonStyle(.plain).help(a.dice).accessibilityLabel(a.id)
            }
        }
        .padding(corto ? 9 : 13).frame(width: corto ? 56 : 166).frame(maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 9).fill(
                LinearGradient(
                    colors: [Color(0x3a4d7c, 0x3a4d7c), Color(0x26365c, 0x26365c)], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Color(0x7f90b8, 0x7f90b8).opacity(0.55), lineWidth: 1) }
            .overlay {
                VStack {
                    HStack {
                        tornillo; Spacer(); tornillo
                    }; Spacer();
                    HStack {
                        tornillo; Spacer(); tornillo
                    }
                }.padding(5)
            }.shadow(color: .black.opacity(0.45), radius: 14, y: 6)
        }
    }
    private var tornillo: some View { Circle().fill(Color(0x18233f, 0x18233f)).frame(width: 4, height: 4) }
}
private struct Pulsador: View {
    let simbolo: String, si: Bool, encima: Bool
    var body: some View {
        Image(systemName: simbolo).font(.system(size: 13, weight: .semibold)).foregroundStyle(
            si ? Color(0x14213d, 0x14213d) : Color(0xe8edf8, 0xe8edf8)
        ).frame(width: 32, height: 32)
            .background {
                Circle().fill(
                    si
                        ? AnyShapeStyle(Tono.acento)
                        : AnyShapeStyle(
                            LinearGradient(
                                colors: [Color(0x55689a, 0x55689a), Color(0x33456f, 0x33456f)], startPoint: .top, endPoint: .bottom)))
            }
            .overlay { Circle().strokeBorder(si ? Tono.acento : Color(0x92a3cc, 0x92a3cc).opacity(encima ? 1 : 0.6), lineWidth: 1.6) }
            .shadow(color: si ? Tono.acento.opacity(0.75) : .clear, radius: 10)
    }
}

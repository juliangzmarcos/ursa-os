// bosque.swift — el mundo Bosque: la ventana entera es un bosque visto desde el aire, y lo demás flota encima en paneles de cristal.
// Cambia con la hora, la estación y el hemisferio. La portada, con el sendero del día, está en bosque-hoy.swift.
import SwiftUI

struct MundoBosque: Mundo {
    func ventana(_ dentro: AnyView) -> AnyView { AnyView(VentanaDelBosque(dentro: dentro)) }
    func fondo(_ s: Modelo.Seccion) -> AnyView { AnyView(Niebla(clara: s == .hoy)) }
    func noche(_ dia: Date) -> AnyView { AnyView(NocheEnElBosque(dia: dia)) }
    func hoy() -> AnyView { AnyView(HoyEnElBosque()) }
    #if os(macOS)
        func deLejos(_ d: DeLejos) -> AnyView { AnyView(BosqueDeLejos(d: d)) }
    #endif

    func bloque(_ b: Cuadro) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 13) {
                CabezaDeBloque(b: b, t: 15, peso: .medium)
                b.contenido
            }
            .padding(.horizontal, 18).padding(.vertical, 16).frame(maxWidth: .infinity, alignment: .topLeading).background {
                Cristal(radio: 22)
            })
    }
    func caja(_ color: Color?, _ radio: CGFloat) -> AnyView { AnyView(Cristal(radio: radio * 1.15)) }
    /// Con el paisaje detrás, un tinte no basta: no se leía.
    func aviso(_ dentro: AnyView, _ color: Color) -> AnyView {
        AnyView(dentro.padding(.horizontal, 16).padding(.vertical, 13).frame(maxWidth: .infinity, alignment: .leading).carta(radio: 16))
    }
    func titulo(_ texto: String, _ nota: String) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 4) {
                Text(texto).font(.system(size: 34, weight: .medium)).kerning(-0.6)
                if !nota.isEmpty { Text(nota).font(.system(size: 14)).foregroundStyle(.secondary) }
            })
    }
    func boton(_ b: BotonCrudo) -> AnyView { AnyView(BotonDelBosque(b: b)) }
    func escribir(_ campo: AnyView, simbolo: String, activo: Bool, compacta: Bool) -> AnyView {
        AnyView(
            HStack(spacing: 10) {
                Image(systemName: simbolo).font(.system(size: 14)).foregroundStyle(.secondary).frame(width: 18); campo
            }
            .padding(.leading, 16).padding(.trailing, 7).frame(minHeight: compacta ? 38 : 44).background { Cristal(radio: 22) }
            .overlay {
                if activo { RoundedRectangle(cornerRadius: 22, style: .circular).strokeBorder(Tono.tinta.opacity(0.55), lineWidth: 1.5) }
            })
    }
    func numero(_ n: Int) -> AnyView {
        AnyView(
            Text("\(n)").font(.system(size: 13, weight: .medium).monospacedDigit()).foregroundStyle(
                n == 1 ? AnyShapeStyle(Tono.fondo) : AnyShapeStyle(.primary)
            )
            .frame(width: 26, height: 26).background {
                if n == 1 { Circle().fill(Tono.tinta) } else { Circle().strokeBorder(Tono.tinta.opacity(0.22)) }
            })
    }
    func anillo(_ v: Double, _ color: Color, _ grosor: CGFloat, _ centro: AnyView) -> AnyView {
        AnyView(
            ZStack {
                Canvas { c, s in  // un dial de rayitas
                    let r = Double(min(s.width, s.height)) / 2, o = CGPoint(x: s.width / 2, y: s.height / 2), n = r > 34 ? 60 : 40
                    for i in 0..<n {
                        let a = (Double(i) / Double(n) - 0.25) * Double.vuelta, l = max(4, Double(grosor)),
                            si = Double(i) < min(1, v) * Double(n)
                        var p = Path(); p.move(to: o.hacia(a, r - l)); p.addLine(to: o.hacia(a, r))
                        c.stroke(
                            p, with: .color(si ? color : Tono.tinta.opacity(0.2)),
                            style: StrokeStyle(lineWidth: r > 34 ? 2 : 1.5, lineCap: .round))
                    }
                }
                centro
            })
    }
}

/// Dónde cae cada cosa en la ventana: lo necesitan el dibujo (por dónde va el claro) y la portada (dónde pone las paradas).
struct PlanoDelBosque {
    let s: CGSize
    static let menu: CGFloat = 80
    /// Con sitio, todo a la vez sobre el bosque. Si no, el sendero arriba y lo demás debajo.
    var amplio: Bool { s.width >= 980 && s.height >= 640 }
    var columna: CGFloat { min(356, max(312, s.width * 0.28)) }
    var bajos: CGFloat { 172 }
    var sendero: CGRect {
        let x = Self.menu + 46, y: CGFloat = 262
        return CGRect(x: x, y: y, width: s.width - x - columna - 74, height: min(520, max(120, s.height - y - bajos - 62)))
    }
    var costa: Double { s.width - columna - 2 }
}

// ---------------------------------------------------------------- la ventana

private struct VentanaDelBosque: View {
    @Environment(Modelo.self) var m
    @Environment(\.colorScheme) var luz
    let dentro: AnyView
    @State private var escena = Lienzo.yo
    var body: some View {
        GeometryReader { g in
            let p = PlanoDelBosque(s: g.size),
                v = Vista(g.size, m.ahora, sendero: p.amplio ? p.sendero : nil, costa: p.amplio ? p.costa : nil),
                despejado = m.seccion == .hoy, alAire = despejado && p.amplio
            ZStack(alignment: .topLeading) {
                Tono.fondo
                if let q = escena.puesto {
                    Image(decorative: q.nitido, scale: q.vista.escala).resizable().scaledToFill().frame(
                        width: g.size.width, height: g.size.height
                    ).clipped().allowsHitTesting(false)
                        .id(q.vista).transition(.opacity)
                    if !despejado { Velo(q: q, asoma: true).transition(.opacity) }
                }
                dentro.environment(\.niebla, !despejado).padding(.leading, alAire ? 0 : PlanoDelBosque.menu)
                    .frame(width: g.size.width, height: g.size.height)
                RielDelBosque().padding(.leading, 12).padding(.top, semaforo.height + 12).padding(.bottom, 12)
            }
            .animation(.easeInOut(duration: 0.35), value: despejado)
            .onAppear { escena.pide(v) }.onChange(of: v) { _, n in escena.pide(n) }
        }
        .coordinateSpace(.named("bosque")).ignoresSafeArea()
    }
}

/// Fuera de la portada el bosque se queda en la niebla, para leer bien; por la izquierda, detrás del menú, asoma.
private struct Velo: View {
    @Environment(\.colorScheme) var luz
    let q: Pintado
    var asoma = false
    var body: some View {
        let osc = luz == .dark, bruma = osc ? Color(0x0c141e, 0x0c141e) : Color(0xf1f5f3, 0xf1f5f3)
        ZStack {
            Image(decorative: q.borroso, scale: 1).resizable().interpolation(.high); bruma.opacity(osc ? 0.76 : 0.84)
        }
        .mask {
            if asoma {
                HStack(spacing: 0) {
                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0), location: 0.35), .init(color: .black.opacity(0.75), location: 0.72),
                            .init(color: .black, location: 1),
                        ], startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: 168)
                    Color.black
                }
            } else {
                Color.black
            }
        }
    }
}
/// El bosque sin ventana: en el iPhone y en las hojas sueltas. En «Hoy», despejado.
struct Niebla: View {
    @Environment(Modelo.self) var m
    var clara = false
    @State private var escena = Lienzo.yo
    var body: some View {
        GeometryReader { g in
            ZStack {
                Tono.fondo
                if let q = escena.puesto {
                    if clara {
                        Image(decorative: q.nitido, scale: q.vista.escala).resizable().scaledToFill().frame(
                            width: g.size.width, height: g.size.height
                        ).clipped()
                    } else {
                        Velo(q: q)
                    }
                }
            }.onAppear { if escena.puesto == nil { escena.pide(Vista(g.size, m.ahora)) } }
        }
    }
}

/// Un cristal: el trozo de bosque que tiene detrás, desenfocado, con un velo claro de día y oscuro de noche.
extension EnvironmentValues {
    var niebla: Bool {
        get { self[ClaveNiebla.self] }
        set { self[ClaveNiebla.self] = newValue }
    }
}
private struct ClaveNiebla: EnvironmentKey { static let defaultValue: Bool = false }
struct Cristal: View {
    @Environment(\.colorScheme) var luz
    /// Dentro de la niebla el cristal es más blanco: si no, las cajas salen más oscuras que lo de alrededor.
    @Environment(\.niebla) var niebla
    var radio: CGFloat = 20, denso = true
    @State private var escena = Lienzo.yo
    var body: some View {
        let r = RoundedRectangle(cornerRadius: radio, style: .continuous), osc = luz == .dark
        GeometryReader { g in
            let f = g.frame(in: .named("bosque"))
            if let q = escena.puesto {
                let k = CGSize(width: q.vista.ancho, height: q.vista.alto)
                Image(decorative: q.borroso, scale: 1).resizable().interpolation(.high).frame(width: k.width, height: k.height).offset(
                    x: -f.minX, y: -f.minY
                )
                // La foto es del tamaño de la ventana: recortada no se ve, pero se llevaba los clics de todo lo que hay debajo (25 dic)
                .allowsHitTesting(false)
            }
        }
        .overlay { osc ? Color(0x101a22, 0x101a22).opacity(denso ? 0.5 : 0.34) : Color.white.opacity(niebla ? 0.83 : denso ? 0.6 : 0.42) }
        .clipShape(r).overlay {
            r.strokeBorder(
                LinearGradient(
                    colors: [.white.opacity(osc ? 0.22 : 0.75), .white.opacity(osc ? 0.05 : 0.2)], startPoint: .topLeading,
                    endPoint: .bottomTrailing),
                lineWidth: 1)
        }
        .shadow(color: .black.opacity(osc ? 0.22 : 0.07), radius: 18, y: 8)
    }
}

/// El menú: un riel de cristal con los símbolos. Al acercarse se abre y salen los nombres.
private struct RielDelBosque: View {
    @Environment(Modelo.self) var m
    @State private var abierto = false
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            OsaDeLaSemana().frame(width: 32).frame(width: 40).padding(.bottom, 14)
            ForEach(m.menu) { p in
                BotonDelMenu(p: p) { e in
                    fila(p.s.icono, p.s.rawValue, elegida: p.elegida, encima: e, punto: p.esperan > 0)
                }
                if [.oficina, .plazos, .repaso].contains(p.s) || p.s == .plazos && !Modelo.Seccion.suyas.contains(.uni) {
                    Rectangle().fill(.white.opacity(0.16)).frame(width: 18, height: 1).frame(width: 40).padding(.vertical, 5)
                }
            }
            Spacer(minLength: 8)
            ForEach(AManoDelMenu.todas) { a in
                Button {
                    a.hacer(m)
                } label: {
                    Encima { e in fila(a.simbolo, a.id, elegida: false, encima: e, punto: false) }
                }.buttonStyle(.plain).help(a.dice).accessibilityLabel(a.id)
            }
        }
        .padding(.vertical, 14).padding(.horizontal, 7).frame(width: abierto ? 172 : 54, alignment: .leading).clipped()
        .background { Cristal(radio: 27, denso: abierto) }.environment(\.colorScheme, .dark).foregroundStyle(.white)
        .onHover { h in withAnimation(.snappy(duration: 0.22)) { abierto = h } }
    }
    private func fila(_ icono: String, _ nombre: String, elegida: Bool, encima: Bool, punto: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icono).font(.system(size: 15, weight: .medium)).frame(width: 40, height: 36).overlay(alignment: .topTrailing)
            {
                if punto { Circle().fill(Color(0xffc65c, 0xffc65c)).frame(width: 7, height: 7).padding(7) }
            }
            if abierto { Text(nombre).font(.system(size: 13, weight: elegida ? .semibold : .medium)).fixedSize(); Spacer(minLength: 0) }
        }
        .foregroundStyle(elegida ? Color(0x10201a, 0x10201a) : .white.opacity(encima ? 1 : 0.86))
        .background(elegida ? .white.opacity(0.92) : .white.opacity(encima ? 0.16 : 0), in: .rect(cornerRadius: 20, style: .continuous))
    }
}

/// Todo lo que se pulsa es una píldora; lo importante, en negro (de noche, en blanco).
private struct BotonDelBosque: View {
    @Environment(\.colorScheme) var luz
    let b: BotonCrudo
    var body: some View {
        let osc = luz == .dark, negro = osc ? Color.white : Color(0x0f1613, 0x0f1613)
        switch b.clase {
        case .panel, .fuerte:
            let f = b.clase == .fuerte
            b.texto.font(.system(size: 13, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 14).frame(
                maxWidth: .infinity, minHeight: 36, alignment: .center
            )
            .foregroundStyle(f ? (osc ? Color(0x0f1613, 0x0f1613) : .white) : Tono.tinta)
            .background(
                f
                    ? negro.opacity(b.encima ? 0.84 : 1)
                    : (osc ? Color.white.opacity(b.encima ? 0.2 : 0.11) : Color.white.opacity(b.encima ? 0.95 : 0.6)), in: .capsule
            )
            .scaleEffect(b.pulsado ? 0.98 : 1).contentShape(.capsule)
        case .mini:
            b.texto.font(.system(size: 12, weight: .medium)).lineLimit(1).fixedSize().padding(.horizontal, 11).padding(.vertical, 5)
                .foregroundStyle(Tono.tinta)
                .background(
                    b.color == nil ? Tono.tinta.opacity(b.encima ? 0.14 : 0.07) : b.color!.opacity(b.encima ? 0.34 : 0.22), in: .capsule
                ).opacity(b.pulsado ? 0.6 : 1)
                .contentShape(.capsule)
        case .fila:
            b.texto.contentShape(.rect).padding(.horizontal, 8).background(
                Tono.tinta.opacity(b.pulsado ? 0.1 : b.encima ? 0.055 : 0), in: .rect(cornerRadius: 11, style: .continuous)
            ).padding(.horizontal, -8)
        }
    }
}

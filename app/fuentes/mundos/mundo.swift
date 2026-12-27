// mundo.swift — lo que un mundo puede dibujar a su manera. Las pantallas no saben en cuál están: piden «un bloque», «un botón», «un
// avance», y el mundo elegido lo dibuja. Todo tiene una forma de serie (abajo), así que un mundo nuevo solo escribe lo que cambia.
import SwiftUI

@MainActor protocol Mundo {
    // La ventana
    /// Todo lo que se ve: lo de detrás, el menú y dónde va cada parte.
    func ventana(_ dentro: AnyView) -> AnyView
    /// Lo de detrás de cada parte cuando no hay ventana que lo ponga: el iPhone, una hoja suelta, una foto.
    func fondo(_ s: Modelo.Seccion) -> AnyView
    /// Lo de detrás de lo que ocupa la ventana entera (noches.swift), y las cajas que van encima. Se lee en blanco.
    func noche(_ dia: Date) -> AnyView
    func cajaDeNoche() -> AnyView
    /// La portada, compuesta a su manera con las partes de «Hoy» (hoy.swift).
    func hoy() -> AnyView
    #if os(macOS)
        /// El modo mesa: la hora, lo de ahora y lo que viene, para leerlo desde la silla (de-lejos.swift).
        func deLejos(_ d: DeLejos) -> AnyView
    #endif

    // Las piezas
    func bloque(_ b: Cuadro) -> AnyView
    func caja(_ color: Color?, _ radio: CGFloat) -> AnyView
    func titulo(_ texto: String, _ nota: String) -> AnyView
    func etiqueta(_ texto: Text, _ color: Color) -> AnyView
    func icono(_ simbolo: String, _ color: Color, _ lado: CGFloat) -> AnyView
    func boton(_ b: BotonCrudo) -> AnyView
    func casilla(_ color: Color, encima: Bool) -> AnyView
    /// Donde se apunta y se pregunta.
    func escribir(_ campo: AnyView, simbolo: String, activo: Bool, compacta: Bool) -> AnyView
    func numero(_ n: Int) -> AnyView
    func raya() -> AnyView
    func anillo(_ v: Double, _ color: Color, _ grosor: CGFloat, _ centro: AnyView) -> AnyView
    /// Algo aparte dentro de un bloque: una propuesta, una pregunta. En los mundos sin cajas, sin caja.
    func hueco(_ dentro: AnyView, _ color: Color?, _ radio: CGFloat) -> AnyView
    /// Lo que Hoy pide o avisa, suelto en la página: que falta un permiso, que hay versión nueva.
    func aviso(_ dentro: AnyView, _ color: Color) -> AnyView
    /// Tantos días para algo.
    func cuenta(_ c: DiasPara) -> AnyView
    /// Una de varias («Semana · Mes») y lo que las junta.
    func pestana(_ texto: String, elegida: Bool, encima: Bool) -> AnyView
    func pestanas(_ dentro: AnyView) -> AnyView
    func interruptor(_ si: Bool, encima: Bool) -> AnyView
}

/// Una fila de la cuenta atrás.
struct DiasPara {
    let dias: Int, titulo: String, cuando: String, color: Color
    /// La primera es la que más cerca está.
    var primera = false
    var palabra: String { dias == 1 ? "día" : "días" }
}

/// Un trozo de pantalla con su título. Dónde empieza y dónde acaba lo dice cada mundo: con un cristal, con una raya, con una pared…
struct Cuadro {
    var titulo: String?, simbolo: String?
    let nota: String, color: Color?, contenido: AnyView
}

/// Un botón antes de vestirlo.
struct BotonCrudo {
    enum Clase { case panel, fuerte, mini, fila }
    let clase: Clase, texto: AnyView
    let color: Color?
    let encima: Bool, pulsado: Bool
}

@MainActor enum Mundos {
    static let todos: [Estilo.Tema: any Mundo] = [
        .bosque: MundoBosque(), .papel: MundoPapel(), .ciudad: MundoCiudad(), .periodico: MundoPeriodico(), .consola: MundoConsola(),
        .salidas: MundoSalidas(), .carrete: MundoCarrete(),
    ]
    static var yo: any Mundo { todos[Estilo.yo.tema]! }
}

// ---------------------------------------------------------------- de serie

extension Mundo {
    func ventana(_ dentro: AnyView) -> AnyView {
        AnyView(
            HStack(spacing: 0) {
                MenuDeSerie().frame(width: 176)
                dentro
            }.background { Tono.fondo.ignoresSafeArea() })
    }
    func fondo(_ s: Modelo.Seccion) -> AnyView { AnyView(Tono.fondo) }
    func noche(_ dia: Date) -> AnyView { AnyView(CieloDeNoche()) }
    func cajaDeNoche() -> AnyView {
        let r = RoundedRectangle(cornerRadius: Estilo.radio(18), style: .continuous)
        return AnyView(r.fill(.black.opacity(0.5)).overlay { r.strokeBorder(.white.opacity(0.12)) })
    }
    func hoy() -> AnyView { AnyView(HoyDeSerie()) }

    func bloque(_ b: Cuadro) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 12) {
                CabezaDeBloque(b: b)
                b.contenido
            }
            .padding(.horizontal, 18).padding(.vertical, 16).frame(maxWidth: .infinity, alignment: .topLeading).background {
                caja(b.color, 18)
            })
    }
    func caja(_ color: Color?, _ radio: CGFloat) -> AnyView {
        let r = RoundedRectangle(cornerRadius: Estilo.radio(radio), style: .continuous)
        return AnyView(r.fill(Tono.carta).overlay { r.strokeBorder(Tono.linea, lineWidth: 1) })
    }
    func titulo(_ texto: String, _ nota: String) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 3) {
                Text(texto).font(.rotulo(30))
                if !nota.isEmpty { Text(nota).foregroundStyle(.secondary) }
            })
    }
    /// Un punto de su color y la palabra: sin pastilla.
    func etiqueta(_ texto: Text, _ color: Color) -> AnyView {
        AnyView(
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 6, height: 6)
                texto.font(.system(size: 11.5, weight: .medium)).foregroundStyle(.secondary)
            }.lineLimit(1).fixedSize())
    }
    func icono(_ simbolo: String, _ color: Color, _ lado: CGFloat) -> AnyView {
        AnyView(
            Image(systemName: simbolo).font(.system(size: lado * 0.5, weight: .regular)).foregroundStyle(color).frame(
                width: lado, height: lado))
    }
    func boton(_ b: BotonCrudo) -> AnyView {
        let r = RoundedRectangle(cornerRadius: Estilo.radio(b.clase == .mini ? 8 : 10), style: .continuous)
        switch b.clase {
        case .panel, .fuerte:
            let f = b.clase == .fuerte
            return AnyView(
                b.texto.font(.system(size: 13, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 34, alignment: f ? .center : .leading)
                    .foregroundStyle(f ? AnyShapeStyle(Tono.fondo) : AnyShapeStyle(.primary))
                    .background(f ? Tono.tinta.opacity(b.encima ? 0.86 : 1) : Tono.tinta.opacity(b.encima ? 0.1 : 0.05), in: r)
                    .contentShape(.rect))
        case .mini:
            return AnyView(
                b.texto.font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize().padding(.horizontal, 10).padding(.vertical, 4)
                    .foregroundStyle(b.color.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.primary))
                    .background((b.color ?? Tono.tinta).opacity((b.color == nil ? 0.055 : 0.13) + (b.encima ? 0.06 : 0)), in: r)
                    .opacity(b.pulsado ? 0.6 : 1).contentShape(.rect))
        case .fila:
            return AnyView(
                b.texto.contentShape(.rect).padding(.horizontal, 8).background(
                    Tono.tinta.opacity(b.pulsado ? 0.09 : b.encima ? 0.05 : 0), in: .rect(cornerRadius: Estilo.radio(9))
                ).padding(.horizontal, -8))
        }
    }
    func casilla(_ color: Color, encima: Bool) -> AnyView {
        AnyView(
            Circle().strokeBorder(encima ? color : Tono.tinta.opacity(0.45), lineWidth: 1.5).background {
                if encima { Circle().fill(color.opacity(0.16)) }
            }
            .overlay { if encima { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(color) } }
            .frame(width: 20, height: 20).contentShape(.circle))
    }
    func escribir(_ campo: AnyView, simbolo: String, activo: Bool, compacta: Bool) -> AnyView {
        let r = compacta ? 11.0 : 14.0
        return AnyView(
            HStack(spacing: 10) {
                Image(systemName: simbolo).font(.system(size: 14)).foregroundStyle(.secondary).frame(width: 18); campo
            }
            .padding(.leading, 13).padding(.trailing, 8).frame(minHeight: compacta ? 38 : 44).background { caja(nil, r) }
            .overlay { if activo { RoundedRectangle(cornerRadius: Estilo.radio(r)).strokeBorder(Tono.acento.opacity(0.6), lineWidth: 2) } })
    }
    func numero(_ n: Int) -> AnyView {
        AnyView(
            Text("\(n)").font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(n == 1 ? AnyShapeStyle(Tono.fondo) : AnyShapeStyle(.primary)).frame(width: 26, height: 26)
                .background(n == 1 ? AnyShapeStyle(Tono.tinta) : AnyShapeStyle(Tono.suave), in: .circle))
    }
    func raya() -> AnyView { AnyView(Rectangle().fill(Tono.linea).frame(height: 1).frame(maxWidth: .infinity)) }
    func anillo(_ v: Double, _ color: Color, _ grosor: CGFloat, _ centro: AnyView) -> AnyView {
        AnyView(AnilloLiso(valor: v, color: color, grosor: grosor) { centro })
    }
    func hueco(_ dentro: AnyView, _ color: Color?, _ radio: CGFloat) -> AnyView {
        AnyView(
            dentro.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(
                color?.opacity(0.09) ?? Tono.tinta.opacity(0.05), in: .rect(cornerRadius: Estilo.radio(radio))))
    }
    func aviso(_ dentro: AnyView, _ color: Color) -> AnyView { hueco(dentro, color, 16) }
    func cuenta(_ c: DiasPara) -> AnyView {
        AnyView(
            hueco(
                AnyView(
                    HStack(spacing: 12) {
                        VStack(spacing: -2) {
                            Text("\(c.dias)").font(.rotulo(27, .bold).monospacedDigit()).foregroundStyle(c.color)
                            Text(c.palabra).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                        }.frame(width: 44)
                        LineasDeCuenta(c: c)
                    }), nil, 13))
    }
    func pestana(_ texto: String, elegida: Bool, encima: Bool) -> AnyView {
        AnyView(
            Text(texto).font(.system(size: 13, weight: elegida ? .semibold : .medium)).foregroundStyle(
                elegida ? AnyShapeStyle(Tono.fondo) : AnyShapeStyle(.primary)
            ).padding(.horizontal, 13).frame(height: 26)
                .background(elegida ? AnyShapeStyle(Tono.tinta) : AnyShapeStyle(Tono.tinta.opacity(encima ? 0.08 : 0)), in: Pastilla())
                .contentShape(.rect))
    }
    func pestanas(_ dentro: AnyView) -> AnyView {
        AnyView(dentro.padding(3).background(Tono.suave, in: Pastilla()).overlay { Pastilla().strokeBorder(Tono.linea, lineWidth: 1) })
    }
    func interruptor(_ si: Bool, encima: Bool) -> AnyView {
        AnyView(
            Pastilla().fill(si ? Tono.acento : Tono.tinta.opacity(encima ? 0.26 : 0.18)).frame(width: 38, height: 22)
                .overlay(alignment: si ? .trailing : .leading) {
                    Pastilla().fill(.white).frame(width: 18, height: 18).shadow(color: .black.opacity(0.25), radius: 1, y: 1).padding(2)
                })
    }
}

/// Qué es y cuándo, en dos líneas.
struct LineasDeCuenta: View {
    let c: DiasPara
    var t: CGFloat = 13
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(c.titulo).font(.system(size: t, weight: .medium)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Text(c.cuando).font(.system(size: t - 1)).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// El título de un bloque y, a la derecha, su nota.
struct CabezaDeBloque: View {
    let b: Cuadro
    var t: CGFloat = 16, peso = Font.Weight.semibold
    var body: some View {
        if let titulo = b.titulo {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(titulo).font(.rotulo(t, peso)).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if !b.nota.isEmpty { Text(b.nota).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1) }
            }
        }
    }
}

// ---------------------------------------------------------------- el menú

/// Una parte del menú, lista para vestirla: qué es, si está elegida y si hay algo esperando dentro.
struct PuertaDelMenu: Identifiable {
    let s: Modelo.Seccion, elegida: Bool, esperan: Int
    var id: String { s.id }
}

extension Modelo {
    var menu: [PuertaDelMenu] {
        Seccion.suyas.map { s in
            #if os(macOS)
                PuertaDelMenu(s: s, elegida: s == seccion, esperan: s == .oficina ? dia.sesiones.count : 0)
            #else
                PuertaDelMenu(s: s, elegida: s == seccion, esperan: 0)
            #endif
        }
    }
}

/// Un botón del menú: lleva a su parte y se lo dice a quien no ve la pantalla. Lo de dentro lo pinta cada mundo.
struct BotonDelMenu<C: View>: View {
    @Environment(Modelo.self) var m
    let p: PuertaDelMenu
    @ViewBuilder let dentro: (Bool) -> C
    @State private var encima = false
    var body: some View {
        Button {
            m.seccion = p.s
        } label: {
            dentro(encima).contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { encima = $0 }.accessibilityLabel(
            "Ir a \(p.s.rawValue)" + (p.esperan > 0 ? ", \(p.esperan) esperando" : "")
        )
        .accessibilityAddTraits(p.elegida ? .isSelected : [])
    }
}

/// Las dos cosas que se hacen desde cualquier parte: hablar con el organizador y ponerse a estudiar.
struct AManoDelMenu: Identifiable {
    let id: String, simbolo: String, dice: String, hacer: @MainActor (Modelo) -> Void
    @MainActor static var todas: [AManoDelMenu] {
        #if os(macOS)
            [AManoDelMenu(id: "Organizador", simbolo: "safari", dice: "Tu chat de siempre con Claude") { $0.hacer(.organizador) }]
                + (Persona.yo.estudios.isEmpty
                    ? []
                    : [
                        AManoDelMenu(id: "Estudiar", simbolo: "book", dice: "Abre Claude en \(Persona.yo.estudios)") { _ in
                            Claude.estudiar(nil)
                        }
                    ])
        #else
            []
        #endif
    }
}

private struct MenuDeSerie: View {
    @Environment(Modelo.self) var m
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(m.menu) { p in
                BotonDelMenu(p: p) { e in
                    HStack(spacing: 9) {
                        Image(systemName: p.s.icono).frame(width: 20)
                        Text(p.s.rawValue).fontWeight(p.elegida ? .semibold : .regular)
                        Spacer(minLength: 0)
                        if p.esperan > 0 { Text("\(p.esperan)").font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
                    }
                    .padding(.horizontal, 10).frame(height: 30).background(
                        Tono.tinta.opacity(p.elegida ? 0.1 : e ? 0.05 : 0), in: .rect(cornerRadius: Estilo.radio(8)))
                }
            }
            Spacer()
            ForEach(AManoDelMenu.todas) { a in
                Button(a.id) { a.hacer(m) }.buttonStyle(BotonPanel()).help(a.dice)
            }
        }
        .padding(12).padding(.top, 30)
    }
}

/// Dónde están los tres botones de la ventana: ahí arriba, a la izquierda, no se pone nada.
let semaforo = CGSize(width: 78, height: 30)

extension View {
    /// Lo que mide de ancho el sitio que le dan, **no** lo que lleva dentro. Si una página se midiera a sí misma, una línea larga la
    /// ensancharía, cambiaría de columnas, volvería a medir… y no acabaría nunca (25 dic: Salidas se quedaba colgada al estirar).
    func mide(_ ancho: Binding<CGFloat>) -> some View {
        frame(minWidth: 0, maxWidth: .infinity).onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            ancho.wrappedValue = $0
        }
    }
}

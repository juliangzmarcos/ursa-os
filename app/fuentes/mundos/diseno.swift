// diseno.swift — las piezas que usan todas las pantallas. Aquí se dice qué son y qué hacen; cómo se ven lo dibuja cada mundo (mundo.swift).
import SwiftUI

// ---------------------------------------------------------------- bloques

/// Un trozo de pantalla con su título. Con `color`, algo que pide que se le mire.
struct Tarjeta<C: View>: View {
    var titulo: String?, nota: String = "", color: Color?
    @ViewBuilder var contenido: C
    var body: some View {
        let (simbolo, texto) = Dibujo.partir(titulo ?? "")
        Mundos.yo.bloque(
            Cuadro(titulo: titulo == nil ? nil : texto, simbolo: simbolo, nota: nota, color: color, contenido: AnyView(contenido)))
    }
}

extension View {
    /// Algo suelto encima del fondo: donde se escribe, una respuesta, una ficha.
    func carta(_ color: Color? = nil, radio: CGFloat = 18) -> some View { modifier(ConCarta(color: color, radio: radio)) }
    /// Algo aparte dentro de un bloque.
    func hueco(_ color: Color? = nil, radio: CGFloat = 12) -> some View { Mundos.yo.hueco(AnyView(self), color, radio) }
    /// Algo que Hoy pide o avisa, suelto en la página.
    func aviso(_ color: Color) -> some View { Mundos.yo.aviso(AnyView(self), color) }
    /// Una fila que se puede pulsar: se ilumina al pasar por encima.
    func fila() -> some View { buttonStyle(BotonFila()) }
}

/// Encima de una carta. Hay mundos en los que dentro es de día aunque fuera sea de noche (Ciudad): lo de dentro cambia de color con ella.
private struct ConCarta: ViewModifier {
    let color: Color?, radio: CGFloat
    func body(content: Content) -> some View {
        let c = content.background { Mundos.yo.caja(color, radio) }
        if let l = Estilo.ficha.dentro { c.foregroundStyle(Tono.tinta).environment(\.colorScheme, l) } else { c }
    }
}

/// Título de cada pantalla.
struct Titulo: View {
    let texto: String, nota: String
    init(_ t: String, _ nota: String = "") { texto = t; self.nota = nota }
    var body: some View { Mundos.yo.titulo(texto, nota).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader) }
}

/// De qué va algo: «Viaje», «Cena», «hecho»…
struct Etiqueta: View {
    let texto: String, color: Color
    var body: some View { Mundos.yo.etiqueta(Text(con: texto), color) }
}

/// El dibujo de cada cosa, en su hueco. Lo que llega es un emoji (así están en sus ficheros); lo que se ve, su símbolo.
struct Emoji: View {
    let e: String, color: Color
    var lado: CGFloat = 34
    var body: some View {
        Group {
            if let s = Dibujo.simbolo(e) {
                Mundos.yo.icono(s, color, lado)
            } else {
                Text(e).font(.system(size: lado * 0.5)).frame(width: lado, height: lado)
            }
        }.accessibilityHidden(true)
    }
}

/// Cómo lleva un tema: verde, amarillo o rojo, con su palabra.
struct Semaforo: View {
    let color: Color, dice: String
    init(_ c: Color, _ d: String) { color = c; dice = d }
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8); Text(dice)
        }
    }
}

/// La línea que separa dos cosas.
struct Raya: View {
    var body: some View { Mundos.yo.raya().accessibilityHidden(true) }
}

struct Anillo<C: View>: View {
    var valor: Double, color: Color, grosor: CGFloat = 9
    @ViewBuilder var centro: C
    var body: some View { Mundos.yo.anillo(valor, color, grosor, AnyView(centro)) }
}

struct Numero: View {
    let n: Int
    var body: some View { Mundos.yo.numero(n) }
}

// ---------------------------------------------------------------- botones

struct Encima<C: View>: View {
    @ViewBuilder let dentro: (Bool) -> C
    @State private var encima = false
    var body: some View { dentro(encima).onHover { encima = $0 }.animation(.easeOut(duration: 0.12), value: encima) }
}

/// Los que ocupan su sitio entero: «Organizador», «Con Claude»… El fuerte es el que toca pulsar: solo uno por bloque.
struct BotonPanel: ButtonStyle {
    var fuerte = false
    func makeBody(configuration c: Configuration) -> some View {
        Encima { e in
            Mundos.yo.boton(
                BotonCrudo(clase: fuerte ? .fuerte : .panel, texto: AnyView(c.label), color: nil, encima: e, pulsado: c.isPressed))
        }
    }
}
/// Los pequeños: «Abrir ›», «Empezar ›», «✓ Hecho».
struct BotonMini: ButtonStyle {
    var color: Color?
    func makeBody(configuration c: Configuration) -> some View {
        Encima { e in Mundos.yo.boton(BotonCrudo(clase: .mini, texto: AnyView(c.label), color: color, encima: e, pulsado: c.isPressed)) }
    }
}
struct BotonFila: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        Encima { e in Mundos.yo.boton(BotonCrudo(clase: .fila, texto: AnyView(c.label), color: nil, encima: e, pulsado: c.isPressed)) }
    }
}
struct SinEstilo: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        Encima { e in c.label.contentShape(.rect).brightness(e ? -0.02 : 0).opacity(c.isPressed ? 0.7 : 1) }
    }
}

/// Marcar algo como hecho.
struct Casilla: View {
    @Environment(Modelo.self) var m
    let titulo: String, fichero: String, id: String
    var color: Color = Tono.personal
    var body: some View {
        Button {
            Task { await m.marcar(titulo, fichero, id) }
        } label: {
            Encima { e in Mundos.yo.casilla(color, encima: e) }
        }
        .buttonStyle(.plain).help("Marcar como hecho").accessibilityLabel("Marcar como hecho: \(titulo)")
    }
}

/// Un botón que hace algo del panel.
struct BotonAccion: View {
    @Environment(Modelo.self) var m
    let a: Accion
    var body: some View {
        Button {
            m.hacer(a)
        } label: {
            HStack(spacing: 8) {
                if !a.icono.isEmpty { Dibujo(a.icono) }; Text(a.texto)
            }
        }
    }
}

// ---------------------------------------------------------------- la ficha: lo que sale al pulsar algo

struct Ficha {
    var etiqueta: String, color: Color, titulo: String, cuando = "", filas: [(String, String)] = [], texto = "", acciones: [Accion] = [],
        evento: Evento? = nil
}

struct VistaFicha: View {
    @Environment(\.dismiss) var cerrar
    @Environment(Modelo.self) var m
    let f: Ficha
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Etiqueta(texto: f.etiqueta, color: f.color)
            Text(f.titulo).font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            if !f.cuando.isEmpty { Text(f.cuando).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            let filas = f.filas.filter { !$0.1.isEmpty }
            if !filas.isEmpty {
                Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 6) {
                    ForEach(Array(filas.enumerated()), id: \.offset) { _, r in
                        GridRow {
                            Text(r.0).foregroundStyle(.secondary); Text(r.1).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .font(.callout)
            }
            if !f.texto.isEmpty {
                // Con la nota larga (las de RECORDATORIOS.md lo son), que se pueda bajar
                let t = Text(f.texto).font(.callout).foregroundStyle(.secondary).textSelection(.enabled).fixedSize(
                    horizontal: false, vertical: true
                ).frame(maxWidth: .infinity, alignment: .leading)
                if f.texto.count > 420 { ScrollView { t }.frame(height: 170) } else { t }
            }
            if let e = f.evento, e.seMueve(m.ahora) {
                let h = Huecos.para(e, m.dia, m.ahora)
                if !h.isEmpty {
                    Text("Pasarlo a un rato libre").font(.callout.weight(.semibold)).padding(.top, 2)
                    ForEach(h, id: \.self) { d in
                        Button {
                            cerrar(); Task { await m.mover(e, a: d) }
                        } label: {
                            HStack(spacing: 8) {
                                Dibujo("🔀"); Text(Texto.mayuscula(Huecos.como(d, m.ahora)))
                            }
                        }.buttonStyle(BotonPanel())
                    }
                }
            }
            ForEach(f.acciones) { a in
                Button {
                    cerrar(); m.hacer(a)
                } label: {
                    HStack(spacing: 8) {
                        Dibujo(a.icono); Text(a.texto)
                    }
                }.buttonStyle(BotonPanel())
            }
        }
        .padding(18).frame(width: 340, alignment: .leading)
    }
}

/// Cualquier cosa que al pulsarla enseña su ficha al lado.
struct ConFicha<L: View, E: ButtonStyle>: View {
    let estilo: E, ficha: () -> Ficha
    @ViewBuilder let etiqueta: L
    @State private var abierta = false
    init(_ estilo: E = BotonFila(), ficha: @escaping () -> Ficha, @ViewBuilder etiqueta: () -> L) {
        self.estilo = estilo; self.ficha = ficha; self.etiqueta = etiqueta()
    }
    var body: some View {
        Button {
            abierta = true
        } label: {
            etiqueta
        }.buttonStyle(estilo)
            .popover(isPresented: $abierta, arrowEdge: .trailing) { VistaFicha(f: ficha()) }
    }
}

/// Elegir una de unas pocas.
struct UnaDeVarias<T: Hashable>: View {
    let nombre: String, opciones: [T], dice: (T) -> String
    @Binding var cual: T
    init(_ nombre: String, _ opciones: [T], _ cual: Binding<T>, dice: @escaping (T) -> String) {
        self.nombre = nombre; self.opciones = opciones; self.dice = dice; _cual = cual
    }
    var body: some View {
        Mundos.yo.pestanas(
            AnyView(HStack(spacing: 2) { ForEach(opciones, id: \.self) { o in Una(texto: dice(o), si: o == cual) { cual = o } } })
        )
        .accessibilityElement(children: .contain).accessibilityLabel(nombre)
    }
    private struct Una: View {
        let texto: String, si: Bool, toca: () -> Void
        @State private var encima = false
        var body: some View {
            Button(action: toca) { Mundos.yo.pestana(texto, elegida: si, encima: encima) }.buttonStyle(.plain).onHover { encima = $0 }
                .accessibilityLabel(texto).accessibilityAddTraits(si ? .isSelected : [])
        }
    }
}

/// Encendido o apagado.
struct Interruptor: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View { Boton(c: c) }
    private struct Boton: View {
        let c: Configuration
        @State private var encima = false
        var body: some View {
            Button {
                withAnimation(.snappy(duration: 0.18)) { c.isOn.toggle() }
            } label: {
                Mundos.yo.interruptor(c.isOn, encima: encima).contentShape(.rect)
            }.buttonStyle(.plain).onHover { encima = $0 }
                .accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
        }
    }
}

/// El nombre de una página y su nota al lado; si no caben los dos en una línea, la nota debajo. Para `titulo` de cada mundo.
struct NombreYNota<N: View>: View {
    var alineado = VerticalAlignment.firstTextBaseline, separa: CGFloat = 16
    let debajo: CGFloat, nota: Text?
    @ViewBuilder let nombre: () -> N
    var body: some View {
        if let nota {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: alineado, spacing: separa) {
                    nombre().lineLimit(1).fixedSize(); nota.foregroundStyle(.secondary).lineLimit(1)
                }
                VStack(alignment: .leading, spacing: debajo) {
                    nombre(); nota.foregroundStyle(.secondary)
                }
            }
        } else {
            nombre()
        }
    }
}

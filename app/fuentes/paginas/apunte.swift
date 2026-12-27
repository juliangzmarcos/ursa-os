// apunte.swift — pinta un trozo de apuntes: títulos, listas, tablas y código. Llega ya partido del panel (hojas.py): aquí no se lee Markdown,
// salvo las negritas y el código de dentro de una línea. Lo que contesta a algo se puede tapar, para decirlo antes de verlo.
import SwiftUI

struct Trozo: Equatable {
    enum Tipo: String { case titulo, texto, punto, tabla, codigo, cita, tapado }
    let t: Tipo, x: String, marca: String, nivel: Int, pregunta: String, respuesta: String, cab: [String], filas: [[String]],
        pre: Int, tapa: Set<Int>  // qué columna de la tabla pregunta y cuáles contestan
    let dentro: [Trozo]  // lo que los apuntes esconden («la solución: hazlo tú primero»)
    init?(_ j: J) {
        guard let t = Tipo(rawValue: j["t"].s) else { return nil }
        self.t = t; x = j["x"].s; marca = j["m"].s; nivel = j["n"].n; pregunta = j["q"].s; respuesta = j["a"].s
        cab = j["cab"].l.map(\.s); filas = j["filas"].l.map { $0.l.map(\.s) }; pre = j["pre"].n; tapa = Set(j["tapa"].l.map(\.n))
        dentro = j["dentro"].l.compactMap(Trozo.init)
    }
    /// Cuántas cosas se pueden tapar: cada fila de una tabla, un trozo de código o lo que explica una palabra.
    var tapas: Int {
        switch t {
        case .tabla: tapa.isEmpty ? 0 : filas.count
        case .codigo: 1
        case .punto: respuesta.isEmpty ? 0 : 1
        default: 0
        }
    }
    /// Lo ancha que va cada columna, según lo que lleva dentro: así la de «§ 5» no se come media tabla.
    var anchos: [Double] {
        cab.indices.map { c in
            Double(min(140, max(7, ([cab] + filas).map { $0.indices.contains(c) ? $0[c].count : 0 }.max() ?? 7))).squareRoot()
        }
    }
}

/// Lo que hay que saberse de un tema.
struct HojaDeTema: Identifiable, Equatable {
    struct Parte: Equatable { let titulo: String, trozos: [Trozo] }
    let id: String, num: String, tema: String, ruta: String, partes: [Parte]
    init(_ j: J) {
        id = j["fichero"].s; num = j["num"].s; tema = j["tema"].s; ruta = j["ruta"].s
        partes = j["partes"].l.map { Parte(titulo: $0["titulo"].s, trozos: $0["bloques"].l.compactMap(Trozo.init)) }
    }
    /// Todo lo que se puede tapar, en el orden en que se lee: «parte.trozo.fila».
    var tapas: [String] {
        partes.enumerated().flatMap { p, x in x.trozos.enumerated().flatMap { i, t in (0..<t.tapas).map { "\(p).\(i).\($0)" } } }
    }
}

/// Las columnas de una fila, con su parte del ancho. Todas las filas de la tabla llevan las mismas.
struct Columnas: Layout {
    let partes: [Double]
    var hueco: CGFloat = 16
    private func anchos(_ w: CGFloat) -> [CGFloat] {
        let suma = max(1, partes.reduce(0, +)), util = max(0, w - hueco * CGFloat(max(0, partes.count - 1)))
        return partes.map { util * $0 / suma }
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 600, a = anchos(w)
        return CGSize(
            width: w,
            height: zip(subviews, a).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }.max() ?? 0)
    }
    func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = r.minX
        for (s, a) in zip(subviews, anchos(r.width)) {
            s.place(at: CGPoint(x: x, y: r.minY), proposal: ProposedViewSize(width: a, height: nil)); x += a + hueco
        }
    }
}

struct Apunte: View {
    let trozos: [Trozo], parte: Int
    var tapado = false
    @Binding var vistos: Set<String>
    var marca: Int?  // el trozo que contesta a lo que buscaba (duda.swift)
    static let aqui = "aqui"
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(trozos.enumerated()), id: \.offset) { i, t in
                if i == marca { trozo(t, i).modifier(Marcado()).id(Self.aqui) } else { trozo(t, i) }
            }
        }
        .font(.system(size: 14))
    }
    @ViewBuilder private func trozo(_ t: Trozo, _ i: Int) -> some View {
        switch t.t {
        case .titulo: Text(Texto.bonito(t.x)).font(.system(size: 15, weight: .bold)).padding(.top, i == 0 ? 0 : 8)
        case .texto: linea(t.x)
        case .cita:
            linea(t.x).foregroundStyle(.secondary).padding(.leading, 12).overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2).fill(Tono.acento.opacity(0.5)).frame(width: 3)
            }
        case .punto: punto(t, i)
        case .codigo:
            ScrollView(.horizontal) {
                Text(t.x).font(.system(size: 13, design: .monospaced)).lineSpacing(3).textSelection(.enabled).fixedSize().padding(12)
            }
            .scrollIndicators(.hidden).frame(maxWidth: .infinity, alignment: .leading).background(
                Tono.acento.opacity(0.06), in: .rect(cornerRadius: Estilo.radio(10))
            )
            .modifier(tapa(i, 0, "el ejemplo"))
        case .tabla: tabla(t, i)
        case .tapado: escondido(t, i)
        }
    }
    /// Lo que sus apuntes esconden, escondido: se abre cuando ya lo ha intentado.
    private func escondido(_ t: Trozo, _ i: Int) -> some View {
        let id = "\(parte).\(i).dentro", abierto = vistos.contains(id)
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy(duration: 0.25)) { if abierto { vistos.remove(id) } else { vistos.insert(id) } }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: abierto ? "eye" : "eye.slash").font(.system(size: 12, weight: .semibold)).foregroundStyle(Tono.acento)
                    linea(t.x).fontWeight(.medium).textSelection(.disabled); Spacer(minLength: 0)
                }.padding(.horizontal, 12).padding(.vertical, 9).background(
                    Tono.acento.opacity(0.08), in: .rect(cornerRadius: Estilo.radio(10))
                ).contentShape(.rect)
            }.buttonStyle(.plain).accessibilityLabel("\(abierto ? "Esconder" : "Ver"): \(Texto.limpio(t.x))")
            if abierto { AnyView(Apunte(trozos: t.dentro, parte: (parte + 1) * 1000 + i, vistos: $vistos)).padding(.leading, 12) }
        }
    }
    private func linea(_ s: String) -> some View {
        Text(Texto.bonito(s)).lineSpacing(3).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
    }
    private func punto(_ t: Trozo, _ i: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(t.marca).fontWeight(.semibold).foregroundStyle(Tono.acento).frame(minWidth: 16, alignment: .trailing)
            if tapado && !t.respuesta.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    linea(t.pregunta); linea(t.respuesta).frame(maxWidth: .infinity, alignment: .leading).modifier(tapa(i, 0, t.pregunta))
                }
            } else {
                linea(t.x)
            }
        }
        .padding(.leading, CGFloat(t.nivel) * 20)
    }
    private func tabla(_ t: Trozo, _ i: Int) -> some View {
        let anchos = t.anchos
        return VStack(alignment: .leading, spacing: 0) {
            if t.cab.contains(where: { !$0.isEmpty }) {
                Columnas(partes: anchos) {
                    ForEach(t.cab.indices, id: \.self) { Text(Texto.bonito(t.cab[$0])).font(.caption.weight(.semibold)) }
                }
                .foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 7)
            }
            ForEach(t.filas.indices, id: \.self) { f in
                Rectangle().fill(Tono.linea).frame(height: 1)
                Columnas(partes: anchos) {
                    ForEach(t.filas[f].indices, id: \.self) { c in
                        if c <= t.pre {
                            linea(t.filas[f][c]).fontWeight(.medium)
                        } else if !t.tapa.contains(c) {
                            linea(t.filas[f][c]).foregroundStyle(t.tapa.isEmpty ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        } else {
                            linea(t.filas[f][c]).frame(maxWidth: .infinity, alignment: .leading).modifier(
                                tapa(i, f, t.filas[f][t.pre], principal: c == t.tapa.min()))
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
            }
        }
        .background(Tono.acento.opacity(0.03), in: .rect(cornerRadius: Estilo.radio(12))).overlay {
            RoundedRectangle(cornerRadius: Estilo.radio(12)).strokeBorder(Tono.linea)
        }
    }
    private func tapa(_ i: Int, _ f: Int, _ que: String, principal: Bool = true) -> Tapa {
        let id = "\(parte).\(i).\(f)"
        return Tapa(si: tapado && !vistos.contains(id), que: Texto.limpio(que), principal: principal) { vistos.insert(id) }
    }
}

/// Aquí está lo que buscaba.
private struct Marcado: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(.horizontal, 12).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading)
            .background(Tono.acento.opacity(0.11), in: .rect(cornerRadius: Estilo.radio(10)))
            .overlay(alignment: .leading) { Capsule().fill(Tono.acento).frame(width: 3).padding(.vertical, 8) }
    }
}

/// Lo que esconde la respuesta. Ocupa lo mismo, para que al destaparla no se mueva nada.
struct Tapa: ViewModifier {
    let si: Bool, que: String
    var principal = true  // de las que tapan la misma fila, la que oye un lector de pantalla
    let quita: () -> Void
    func body(content: Content) -> some View {
        content.opacity(si ? 0 : 1).accessibilityHidden(si).overlay {
            if si {
                Button {
                    withAnimation(.snappy(duration: 0.25)) { quita() }
                } label: {
                    RoundedRectangle(cornerRadius: Estilo.radio(8)).fill(Tono.acento.opacity(0.13)).overlay {
                        Image(systemName: "eye.slash").font(.system(size: 11, weight: .semibold)).foregroundStyle(Tono.acento.opacity(0.55))
                    }.contentShape(.rect)
                }
                .buttonStyle(.plain).help("Dilo antes de verlo").accessibilityLabel("Destapar: \(que)").accessibilityHidden(!principal)
                .transition(.opacity)
            }
        }
    }
}

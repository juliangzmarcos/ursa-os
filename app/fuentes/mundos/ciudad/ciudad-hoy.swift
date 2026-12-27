// ciudad-hoy.swift — la portada de Ciudad: la torre partida por la mitad. En la azotea, el luminoso con lo de ahora; debajo, planta a planta,
// una habitación por cada cosa del día; y a pie de calle, el quiosco con las noticias.
import SwiftUI

struct HoyEnLaTorre: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("hoySin") private var sin = ""
    @State private var ancho: CGFloat = 900
    private static let sala: [ParteDeHoy: Sala] = [
        .espera: .recepcion, .atras: .garaje, .promesa: .gimnasio, .orden: .oficina, .dia: .despacho, .colocar: .garaje,
        .estudio: .biblioteca,
        .cuenta: .banco, .noticias: .noticias, .claude: .taller, .atajos: .salon, .entrada: .cafeteria,
    ]
    /// Qué va en cada planta. Lo que no sale hoy, no ocupa.
    private func plantas(_ por: Int) -> [[ParteDeHoy]] {
        let sale = { (p: ParteDeHoy) in p.sale(m, sin: sin, movil: movil) }
        let orden: [ParteDeHoy] = [.dia, .orden, .estudio, .espera, .atras, .cuenta, .promesa, .claude, .atajos, .colocar]
        let l = orden.filter(sale); var r: [[ParteDeHoy]] = []
        for i in stride(from: 0, to: l.count, by: por) { r.append(Array(l[i..<min(l.count, i + por)])) }
        // Que no quede una sola en la última planta si cabe repartirlas mejor
        if por > 1, r.count > 1, r.last!.count == 1, r[r.count - 2].count > 1 { r[r.count - 1].insert(r[r.count - 2].removeLast(), at: 0) }
        return r
    }
    var body: some View {
        let por = ancho >= 1000 ? 3 : ancho >= 700 ? 2 : 1,
            bajo = [ParteDeHoy.noticias, .entrada].filter { $0.sale(m, sin: sin, movil: movil) }
        ScrollView {
            VStack(spacing: 0) {
                Azotea(estrecho: por == 1).padding(.horizontal, movil ? 4 : 12)
                VStack(spacing: 0) {
                    Forjado(alto: 15).padding(.horizontal, -9)
                    ForEach(plantas(por), id: \.self) { l in
                        HStack(alignment: .top, spacing: 9) {
                            ForEach(l) { p in
                                p.vista(true).environment(\.habitacion, Self.sala[p] ?? .oficina).frame(
                                    maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            }
                        }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 5)
                    }
                    if !bajo.isEmpty {
                        let forma = por == 1 ? AnyLayout(VStackLayout(spacing: 9)) : AnyLayout(HStackLayout(alignment: .top, spacing: 9))
                        Forjado(alto: 11).padding(.horizontal, -9)
                        forma {
                            if bajo.contains(.noticias) {
                                OsoDeLasNoticias().environment(\.habitacion, .noticias).frame(maxHeight: .infinity, alignment: .top)
                            }
                            if bajo.contains(.entrada) {
                                Tarjeta(titulo: "Buzón") { Entrada().environment(\.enBloque, true) }.environment(\.habitacion, .cafeteria)
                                    .frame(maxWidth: por == 1 ? .infinity : 340, maxHeight: .infinity, alignment: .top)
                            }
                        }.fixedSize(horizontal: false, vertical: true).padding(.top, 5)
                    }
                }
                .padding(.horizontal, 9).background {
                    Rectangle().fill(Color(0x5c6784, 0x5c6784)).overlay {
                        Rectangle().strokeBorder(Color(0x10182e, 0x10182e), lineWidth: 1.6)
                    }
                }.padding(.horizontal, movil ? 8 : ancho > 1100 ? 44 : 24)
                Acera(ahora: m.ahora)
            }
            .frame(maxWidth: 1240).frame(maxWidth: .infinity)
        }
        .mide($ancho)
    }
}

/// Arriba del todo: el luminoso sobre su andamio, y la terraza.
private struct Azotea: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let estrecho: Bool
    var body: some View {
        let a = LoDeArriba(m)
        VStack(alignment: .leading, spacing: 0) {
            Text((a.fecha + (a.grados.isEmpty ? "" : " · " + a.grados)).uppercased()).font(.rotulo(13.5)).kerning(1.6).foregroundStyle(
                Tono.tinta.opacity(0.85))
            Text(a.grande.uppercased()).font(.rotulo(estrecho ? 32 : 46)).kerning(0.5).neon(Tono.acento).lineLimit(2).minimumScaleFactor(
                0.6
            ).fixedSize(horizontal: false, vertical: true).padding(.top, 3)
            HStack(alignment: .center, spacing: 18) {
                if !a.detalle.isEmpty {
                    Text(a.detalle).font(.system(size: 16, weight: .medium)).foregroundStyle(Tono.tinta).lineLimit(2).fixedSize(
                        horizontal: false, vertical: true)
                }
                Button {
                    m.hacer(a.accion)
                } label: {
                    Text(a.accion.texto)
                }.buttonStyle(BotonPanel(fuerte: true)).fixedSize()
                Spacer(minLength: 0)
            }.padding(.top, 9)
            AvisosDeHoy().padding(.top, 10)
            Terraza(ahora: m.ahora, disfraz: m.dia.disfraz(m.ahora)).frame(height: estrecho ? 104 : 118).padding(.top, 6).overlay(
                alignment: .bottomLeading
            ) {
                Barra(pista: "Pregúntame").frame(maxWidth: estrecho ? .infinity : 520).padding(.horizontal, estrecho ? 8 : 22).padding(
                    .bottom, 14)
            }
        }.padding(.top, movil ? 14 : 34).padding(.horizontal, movil ? 8 : 20)
    }
}

/// La terraza: la barandilla, las plantas, la sombrilla y la guirnalda de luces.
private struct Terraza: View {
    let ahora: Date, disfraz: String
    var body: some View {
        Canvas { c, s in
            let o = Obra(c: c, v: Mirada(o: CGPoint(x: 0, y: s.height), ancho: CGVector(dx: 1, dy: 0), fondo: CGVector(dx: 0, dy: -0.12))),
                w = s.width, nieva = [12, 1, 2].contains(Fechas.cal.component(.month, from: ahora))
            let x0 = w > 700 ? 590.0 : w  // a la izquierda está el telefonillo
            if x0 < w {
                o.arbol(x0 + 26, 60, 62, nieve: nieva); o.planta(x0 + 62, 30, 34)
                if Fechas.navidad(ahora) {
                    o.abeto(w - 60, 40, 0, 1.05)
                } else {
                    o.sombrilla(w - 110, 40); o.velador(w - 110, 20); o.planta(w - 30, 50, 44)
                }
            }
            // La barandilla de cristal
            for x in stride(from: 0.0, through: w, by: 74) { o.caja(min(x, w - 3), 0, 0, 3, 2, 34, 0x9aa7c0) }
            c.fill(Path(CGRect(x: 0, y: s.height - 32, width: w, height: 32)), with: .color(Color(0xbfe0ff, 0xbfe0ff).opacity(0.10)));
            o.caja(0, 0, 33, w, 2, 2.6, 0x9aa7c0)
            // La guirnalda, de lado a lado
            if x0 < w {
                var g = Path(); let a = CGPoint(x: x0 - 20, y: 20), b = CGPoint(x: w - 4, y: 14), m = CGPoint(x: (a.x + b.x) / 2, y: 58);
                g.move(to: a); g.addQuadCurve(to: b, control: m); c.stroke(g, with: .color(Color(0x0a1128, 0x0a1128)), lineWidth: 1.4)
                for i in 1..<16 {
                    let hilo = a.curva(b, tira: m, Double(i) / 16), q = CGPoint(x: hilo.x, y: hilo.y + 4),
                        k: UInt32 = Fechas.navidad(ahora) ? [0xffd35c, 0xff6a55, 0x8dfa8a, 0x5fd8ff][i % 4] : 0xffe08a
                    c.fill(
                        Path(ellipseIn: CGRect(x: q.x - 9, y: q.y - 9, width: 18, height: 18)),
                        with: .radialGradient(
                            Gradient(colors: [Color(k, k).opacity(0.5), .clear]), center: q, startRadius: 0, endRadius: 9));
                    c.fill(Path(ellipseIn: CGRect(x: q.x - 2.6, y: q.y - 2.6, width: 5.2, height: 5.2)), with: .color(Color(k, k)))
                }
            }
        }.accessibilityHidden(true)
    }
}

/// La calle: la acera, dos farolas, el buzón y un paso de cebra.
private struct Acera: View {
    let ahora: Date
    var body: some View {
        Canvas { c, s in
            let
                o = Obra(
                    c: c, v: Mirada(o: CGPoint(x: 0, y: s.height - 26), ancho: CGVector(dx: 1, dy: 0), fondo: CGVector(dx: 0, dy: -0.34))),
                w = s.width
            o.cara([o.v.p(0, 0, 0), o.v.p(w, 0, 0), o.v.p(w, 100, 0), o.v.p(0, 100, 0)], 0x9a8a7c);
            for x in stride(from: 0.0, to: w, by: 58) { o.linea((x, 0, 0), (x, 100, 0), 0x7f7064, 1) }
            c.fill(Path(CGRect(x: 0, y: s.height - 26, width: w, height: 26)), with: .color(Color(0x2a3040, 0x2a3040)));
            for x in stride(from: 20.0, to: w, by: 92) {
                c.fill(Path(CGRect(x: x, y: s.height - 14, width: 44, height: 3)), with: .color(Color(0xf0e6c4, 0xf0e6c4).opacity(0.7)))
            }
            for x in [w * 0.10, w * 0.52, w * 0.92] { o.farola(x, 60) }
            o.velador(w * 0.24, 46); o.velador(w * 0.33, 30); o.sombrilla(w * 0.285, 62, 0xc0452f); o.arbol(w * 0.72, 62, 56);
            o.buzon(w * 0.62, 40)
        }.frame(height: 118).accessibilityHidden(true)
    }
}

// bosque-hoy.swift — la portada del Bosque. Con sitio, el día es un sendero: sale de la cabaña por la mañana y sube hasta la noche, y cada
// cosa del día es una parada en su hora. El oso va por donde vas tú. Con la ventana pequeña y en el iPhone, lo mismo en tarjetas.
import SwiftUI

struct HoyEnElBosque: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    var body: some View {
        GeometryReader { g in
            #if os(macOS)
                // El claro está pintado en la ventana entera: con un aviso arriba, lo de encima tiene que seguir contando desde el mismo sitio
                let aviso = AvisoDiscreto.sitio(m), p = PlanoDelBosque(s: CGSize(width: g.size.width, height: g.size.height + aviso))
                if p.amplio && !movil { Mirador(p: p, aviso: aviso).offset(y: -aviso) } else { Vereda(ancho: g.size.width) }
            #else
                Vereda(ancho: g.size.width)
            #endif
        }
    }
}

/// Lo que se lee directamente encima del bosque: en blanco, con una sombra que lo despega de los árboles y de la nieve.
struct SobreElBosque: ViewModifier {
    func body(content: Content) -> some View {
        content.foregroundStyle(.white).shadow(color: .black.opacity(0.45), radius: 14, y: 2).shadow(
            color: .black.opacity(0.35), radius: 2, y: 1)
    }
}

private struct FraseGrande: View {
    @Environment(Modelo.self) var m
    var t: CGFloat = 38
    var body: some View {
        let a = LoDeArriba(m)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(a.fecha)
                if let w = a.tiempo {
                    Text("·").opacity(0.6); Image(systemName: w.simbolo).symbolRenderingMode(.hierarchical); Text(a.grados)
                }
            }.font(.system(size: 13.5, weight: .medium)).opacity(0.95)
            Text(a.grande).font(.system(size: t, weight: .medium)).kerning(-t * 0.018).lineLimit(2).minimumScaleFactor(0.65).fixedSize(
                horizontal: false, vertical: true)
            if !a.detalle.isEmpty { Text(a.detalle).font(.system(size: 16)).opacity(0.95).lineLimit(2) }
        }.modifier(SobreElBosque())
    }
}

/// El botón de lo que toca: la única mancha negra (de noche, blanca) de arriba.
private struct LoQueToca: View {
    @Environment(Modelo.self) var m
    @Environment(\.colorScheme) var luz
    @Environment(\.movil) var movil
    var body: some View {
        // En el iPhone no caben: se deslizan, por debajo de los bordes de la pantalla
        if movil {
            ScrollView(.horizontal) { fila.padding(.horizontal, 20) }.scrollIndicators(.hidden).scrollClipDisabled().padding(
                .horizontal, -20)
        } else {
            fila
        }
    }
    private var fila: some View {
        let a = LoDeArriba(m), osc = luz == .dark
        return HStack(spacing: 8) {
            Button {
                m.hacer(a.accion)
            } label: {
                Text(con: "\(a.accion.icono) \(a.accion.texto)").font(.system(size: 13.5, weight: .medium)).lineLimit(1).fixedSize()
                    .padding(.horizontal, 17).frame(height: 38)
                    .foregroundStyle(osc ? Color(0x0f1613, 0x0f1613) : .white).background(
                        osc ? .white.opacity(0.94) : Color(0x0f1613, 0x0f1613), in: .capsule
                    )
                    .contentShape(.capsule)
            }.buttonStyle(SinEstilo())
            ForEach(a.todoElDia.prefix(3), id: \.self) { t in
                Text(t).font(.system(size: 13, weight: .medium)).lineLimit(1).padding(.horizontal, 13).frame(height: 38).background {
                    Cristal(radio: 19, denso: false)
                }
                .environment(\.colorScheme, .dark).foregroundStyle(.white)
            }
        }
    }
}

/// Sin sitio para el sendero: el bosque detrás y las tarjetas en fila.
private struct Vereda: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @Environment(\.colorScheme) private var luz
    /// Detrás de la hora del iPhone está el bosque, y no una tarjeta.
    @State private var despejado = true
    let ancho: CGFloat
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 14) {
                    FraseGrande(t: movil ? 31 : 34); LoQueToca()
                }.padding(.top, movil ? 40 : 54).padding(.bottom, 10).padding(.horizontal, 4)
                Barra().onGeometryChange(for: Bool.self) {
                    $0.frame(in: .global).minY > 46
                } action: {
                    despejado = $0
                }
                AvisosDeHoy()
                ColumnasDeHoy(ancho: ancho - 48, hueco: 14)
                #if os(iOS)
                    Enlace()
                #endif
            }
            .padding(.horizontal, movil ? 16 : 24).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(alignment: .top) {
            // Sube más que la página: con el aviso de arriba, o por detrás de la hora en el iPhone, se le veía el borde
            LinearGradient(colors: [.black.opacity(0.42), .black.opacity(0)], startPoint: .top, endPoint: .bottom).frame(
                height: movil ? 440 : 350
            )
            .offset(y: movil ? -120 : -50).allowsHitTesting(false)
        }
        #if os(iOS)
            .modifier(ConHoraEnBlanco(si: despejado && luz == .light))
        #endif
    }
}

#if os(macOS)
    /// Con sitio: la frase, el sendero, los datos abajo y, a la derecha, lo que hay que hacer.
    private struct Mirador: View {
        @Environment(Modelo.self) var m
        @AppStorage("hoySin") private var sin = ""
        let p: PlanoDelBosque, aviso: CGFloat
        private static let abajo: [ParteDeHoy] = [.cuenta, .promesa, .claude]
        var body: some View {
            let x = PlanoDelBosque.menu + 14, medio = p.s.width - x - p.columna - 34
            let abajo = Self.abajo.filter { $0.sale(m, sin: sin) }
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [.black.opacity(0.5), .black.opacity(0.22), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 300)
                    .allowsHitTesting(false)
                Sendero(caja: p.sendero)
                VStack(alignment: .leading, spacing: 18) {
                    Barra().frame(maxWidth: 560)
                    FraseGrande().frame(maxWidth: medio, alignment: .leading).padding(.top, 8)
                    LoQueToca()
                }.frame(width: medio, alignment: .leading).offset(x: x, y: 14 + aviso)
                HStack(spacing: 12) {
                    ForEach(abajo) { b in
                        Group {
                            switch b {
                            case .cuenta: DialesDelBosque()
                            case .promesa: PromesaDelBosque()
                            default: ClaudeDelBosque()
                            }
                        }
                        .padding(16).frame(maxWidth: b == .cuenta ? .infinity : 250, maxHeight: .infinity, alignment: .topLeading)
                        .background { Cristal(radio: 22, denso: false) }
                    }
                }
                .frame(width: medio, height: p.bajos).environment(\.colorScheme, .dark).foregroundStyle(.white)
                .offset(x: x, y: p.s.height - p.bajos - 14)
                ScrollView {
                    VStack(spacing: 12) {
                        AvisosDeHoy()
                        PartesDeHoy(
                            [.espera, .atras, .orden, .estudio, .colocar, .noticias, .atajos, .entrada]
                                + (abajo.contains(.claude) ? [] : [.claude]), estrecha: true)
                    }.padding(.vertical, 14).padding(.top, aviso)
                }
                .scrollIndicators(.never).frame(width: p.columna, height: p.s.height).offset(x: p.s.width - p.columna - 14)
            }
            .frame(width: p.s.width, height: p.s.height, alignment: .topLeading)
        }
    }

    // ---------------------------------------------------------------- lo de abajo

    private struct Encabeza: View {
        let t: String
        init(_ t: String) { self.t = t }
        var body: some View { Text(t).font(.system(size: 13, weight: .medium)).opacity(0.85).accessibilityAddTraits(.isHeader) }
    }

    /// Los días que faltan, en diales: cuanto más lleno, más cerca.
    private struct DialesDelBosque: View {
        @Environment(Modelo.self) var m
        var body: some View {
            VStack(alignment: .leading, spacing: 10) {
                Encabeza("Countdown")
                ViewThatFits(in: .horizontal) {
                    fila(4); fila(3); fila(2); fila(1)
                }.frame(maxHeight: .infinity)
            }
        }
        private func fila(_ n: Int) -> some View {
            HStack(alignment: .top, spacing: 14) {
                ForEach(CuentaAtras.cuales(m).prefix(n)) { p in
                    let d = p.dias(m.ahora)
                    ConFicha(SinEstilo()) {
                        p.ficha(m.ahora)
                    } etiqueta: {
                        VStack(spacing: 7) {
                            Anillo(valor: max(0.03, 1 - Double(d) / 45), color: d <= 14 ? Color(0xffc65c, 0xffc65c) : .white, grosor: 8) {
                                VStack(spacing: -3) {
                                    Text("\(d)").font(.system(size: 25, weight: .medium).monospacedDigit());
                                    Text(d == 1 ? "day" : "days").font(.system(size: 10)).opacity(0.8)
                                }
                            }.frame(width: 76, height: 76)
                            Text(p.titulo).font(.system(size: 12, weight: .medium)).lineLimit(1).truncationMode(.tail)
                            Text(Fechas.corta(p.fecha)).font(.system(size: 11)).opacity(0.75).padding(.top, -5)
                        }.frame(width: 104)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private struct PromesaDelBosque: View {
        @Environment(Modelo.self) var m
        var body: some View {
            let d = m.dia, hay = !d.promesa.isEmpty
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Encabeza(hay ? "Today’s promise" : "Your promises"); Spacer();
                    if hay, !d.promesaHora.isEmpty { Text(d.promesaHora).font(.system(size: 12)).opacity(0.8) }
                }
                Text(hay ? Texto.mayuscula(d.promesa) : "A small one for today?").font(.system(size: 16, weight: .medium)).lineLimit(3)
                    .minimumScaleFactor(0.85)
                    .help(d.promesa)
                Spacer(minLength: 0)
                if hay {
                    Text(
                        d.promesaEstado == "cumplida"
                            ? "Kept. You can trust yourself"
                            : d.promesaEstado == "fallada" ? "It didn’t happen. Tomorrow, a smaller one" : "Anything more is a bonus"
                    )
                    .font(.system(size: 12)).opacity(0.85).lineLimit(1).minimumScaleFactor(0.8)
                } else {
                    Button("Promise something") { m.hacer(Accion(icono: "", texto: "", nombre: "promesa")) }.buttonStyle(BotonMini())
                }
                HStack(spacing: 8) {
                    Racha(racha: d.racha); Text("\(d.cumplidas) of \(d.promesas)").font(.system(size: 12).monospacedDigit()).opacity(0.85)
                }
            }
        }
    }

    private struct ClaudeDelBosque: View {
        @Environment(Modelo.self) var m
        var body: some View {
            VStack(alignment: .leading, spacing: 9) {
                Encabeza("Open Claude in…")
                Button("Organizer") { m.hacer(.organizador) }.buttonStyle(BotonPanel(fuerte: true)).help("Your usual chat")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(Accion.claude.prefix(4)) { a in
                        Button(a.texto) { m.hacer(a) }.buttonStyle(.plain).font(.system(size: 12, weight: .medium)).lineLimit(1)
                            .minimumScaleFactor(0.75).padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, minHeight: 27).background(.white.opacity(0.13), in: .capsule).contentShape(.capsule)
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- el sendero

    /// Una parada: su hora, lo que es y dónde cae en el sendero.
    private struct Parada: Identifiable {
        let e: Evento, queda: Int?, f: Double, hasta: Double, estado: Estado
        enum Estado { case pasada, ahora, siguiente, luego }
        var id: String { e.id }
    }

    struct Sendero: View {
        @Environment(Modelo.self) var m
        @Environment(\.colorScheme) var luz
        @State private var manana = false
        let caja: CGRect
        /// En el modo mesa: sin botones, y las pastillas hasta el borde.
        var deLejos = false
        var body: some View {
            let man = m.ahora.addingTimeInterval(86400), hoy = m.dia.conHora(m.ahora), luego = m.dia.conHora(man)
            let solo = hoy.isEmpty && !luego.isEmpty, es = solo || manana ? luego : hoy, v = Curva(por: Vista.trazado(caja), cada: 3)
            let (l, horas) = paradas(es, solo || manana ? nil : m.ahora), nieva = Vista.epoca(m.ahora) == .invierno && luz != .dark
            ZStack(alignment: .topLeading) {
                Canvas { c, _ in linea(c, v, l, horas, nieva) }.allowsHitTesting(false).accessibilityHidden(true)
                JuntoAlSendero(esquiva: esquiva(v, l, horas, conOso: !solo && !manana), deLejos: deLejos) {
                    ForEach(l) { p in
                        let q = v.en(p.f)
                        Rectangle().fill(.white.opacity(p.estado == .pasada ? 0.4 : 0.9)).frame(width: 1.5).layoutValue(
                            key: Ancla.self, value: Ancla.Valor(p: q.p, palo: true))
                        ConFicha(SinEstilo()) {
                            p.e.ficha
                        } etiqueta: {
                            PastillaDeCristal(p: p)
                        }.layoutValue(key: Ancla.self, value: Ancla.Valor(p: q.p, palo: false))
                    }
                }
                if !solo && !manana { elOso(v, horas) }
                if deLejos {
                } else if solo || manana || !luego.isEmpty && Fechas.cal.component(.hour, from: m.ahora) >= 18 {
                    mañana(solo)
                }
            }
        }
        /// Cada cosa en su hora, separadas lo justo para que se lean.
        private func paradas(_ es: [Evento], _ t: Date?) -> ([Parada], ClosedRange<Double>) {
            func h(_ d: Date) -> Double {
                let c = Fechas.cal.dateComponents([.hour, .minute], from: d); return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
            }
            let i = min(8, es.map { h($0.inicio) }.min()?.rounded(.down) ?? 8),
                f = max(22, es.map { max(h($0.inicio) + 0.5, h($0.fin)) }.max()?.rounded(.up) ?? 22), r = i...f
            let quedan = Dictionary(m.dia.pendientes(m.ahora, papel: m.papelHoy).map { ($0.evento.id, $0.minutos) }) { a, _ in a }
            var fs = es.map { Self.sitio(h($0.inicio), r) }
            let paso = min(0.115, 0.9 / Double(max(1, es.count)))
            for k in fs.indices.dropFirst() { fs[k] = max(fs[k], fs[k - 1] + paso) }
            if let u = fs.last, u > 0.965 {  // no caben al final: se recogen hacia atrás
                fs[fs.count - 1] = 0.965
                for k in fs.indices.dropLast().reversed() { fs[k] = min(fs[k], fs[k + 1] - paso) }
            }
            var sig = t != nil && es.contains { $0.inicio <= t! && t! < $0.fin }
            let l = es.enumerated().map { k, e in
                let est: Parada.Estado
                if let t, e.inicio <= t, t < e.fin {
                    est = .ahora
                } else if let t, e.fin <= t {
                    est = .pasada
                } else {
                    est = sig ? .luego : .siguiente; sig = true
                }
                return Parada(
                    e: e, queda: t == nil ? nil : quedan[e.id], f: fs[k],
                    hasta: min(k + 1 < fs.count ? fs[k + 1] - 0.012 : 0.985, max(fs[k], Self.sitio(h(e.fin), r))), estado: est)
            }
            return (l, r)
        }
        static func sitio(_ h: Double, _ r: ClosedRange<Double>) -> Double {
            0.075 + 0.9 * min(1, max(0, (h - r.lowerBound) / (r.upperBound - r.lowerBound)))
        }

        /// Los ratos libres que se escriben: cuánto y en qué parte del camino.
        private func libres(_ v: Curva, _ l: [Parada]) -> [(String, Double)] {
            zip(l, l.dropFirst()).compactMap { a, b in
                let min = Int(b.e.inicio.timeIntervalSince(a.e.fin) / 60)
                return min >= 45 && (b.f - a.hasta) * v.largo > 112 ? ("\(Fechas.duracion(min)) free", (a.hasta + b.f) / 2) : nil
            }
        }
        private func esquiva(_ v: Curva, _ l: [Parada], _ r: ClosedRange<Double>, conOso: Bool) -> [CGRect] {
            let q = dondeVa(v, r).0
            return libres(v, l).map { t, f in
                let p = v.en(f).p; return CGRect(x: p.x - 38, y: p.y - 16, width: 76, height: 32)
            } + [CGRect(x: caja.maxX - 100, y: caja.minY - 56, width: 130, height: 38)]
                + (conOso ? [CGRect(x: q.x - 24, y: q.y - 58, width: 48, height: 58)] : [])
        }
        /// El camino: a puntos lo libre, entero lo que ocupa cada cosa, y escrito a lo largo cuánto hay entre una y otra.
        private func linea(_ c: GraphicsContext, _ v: Curva, _ l: [Parada], _ r: ClosedRange<Double>, _ nieva: Bool) {
            let tinta = nieva ? Color(0x35506a, 0x35506a) : .white
            func tramo(_ a: Double, _ b: Double) -> Path {
                var p = Path(); let n = max(2, Int((b - a) * 90)); p.addLines((0...n).map { v.en(a + (b - a) * Double($0) / Double(n)).p });
                return p
            }
            func puntos(_ p: Path) {
                c.stroke(p, with: .color(tinta.opacity(0.85)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.5, 7]))
            }
            // Lo que hay libre entre medias va escrito en el propio camino, como el nombre de un río en un mapa: ahí se cortan los puntos
            let dichos =
                l.isEmpty
                ? stride(from: r.lowerBound + 2, through: r.upperBound - 1, by: 3).map { ("\(Int($0)):00", Self.sitio($0, r)) }
                : libres(v, l)
            var desde = 0.045
            for (t, f) in dichos {
                let medio = (rotulo(c, v, t, en: f, tinta) / 2 + 7) / v.largo
                if f - medio > desde { puntos(tramo(desde, f - medio)) }
                desde = f + medio
            }
            if desde < 0.985 { puntos(tramo(desde, 0.985)) }
            for p in l where p.hasta > p.f + 0.004 {
                c.stroke(
                    tramo(p.f, p.hasta), with: .color(.white.opacity(p.estado == .pasada ? 0.3 : 0.95)),
                    style: StrokeStyle(lineWidth: 8, lineCap: .round))
                c.stroke(
                    tramo(p.f, p.hasta), with: .color(Tono.de(p.e.tipo).opacity(p.estado == .pasada && p.queda == nil ? 0.35 : 1)),
                    style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            }
            for p in l {
                let q = v.en(p.f).p, k = 6.5
                c.fill(Path(ellipseIn: CGRect(x: q.x - k, y: q.y - k, width: 2 * k, height: 2 * k)), with: .color(.white))
                c.fill(
                    Path(ellipseIn: CGRect(x: q.x - 4, y: q.y - 4, width: 8, height: 8)),
                    with: .color(Tono.de(p.e.tipo).opacity(p.estado == .pasada && p.queda == nil ? 0.5 : 1)))
            }
        }
        /// Letra a letra, siguiendo la curva. Devuelve lo que ocupa.
        private func rotulo(_ c: GraphicsContext, _ v: Curva, _ s: String, en f: Double, _ k: Color) -> Double {
            let letras = s.map { c.resolve(Text(String($0)).font(.system(size: 12, weight: .semibold)).foregroundStyle(k)) }
            let anchos = letras.map { max(3.4, $0.measure(in: CGSize(width: 99, height: 99)).width) + 0.3 }
            let largo = anchos.reduce(0, +); var x = f * v.largo - largo / 2, s = c
            s.addFilter(.shadow(color: .black.opacity(0.4), radius: 1.4, y: 0.6))
            for (t, w) in zip(letras, anchos) {
                // El giro, mirando un poco antes y un poco después: en una curva cerrada, letra a letra se pisan
                let q = [-14.0, -7, 0, 7, 14].map { v.en((x + w / 2 + $0) / v.largo).p }; var d = s
                d.translateBy(x: q.map(\.x).reduce(0, +) / 5, y: q.map(\.y).reduce(0, +) / 5)
                d.rotate(by: .radians(atan2(q[4].y - q[0].y, q[4].x - q[0].x))); d.draw(t, at: .zero, anchor: .center)
                x += w
            }
            return largo
        }
        /// Por dónde va el día. Antes de empezar y al acabar, en la cabaña.
        private func dondeVa(_ v: Curva, _ r: ClosedRange<Double>) -> (CGPoint, casa: Bool) {
            let c = Fechas.cal.dateComponents([.hour, .minute], from: m.ahora), h = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
            let casa = m.dia.titular(m.ahora, papel: m.papelHoy).0.hasPrefix("That’s it") || !r.contains(h)
            return (v.en(casa ? 0.055 : Self.sitio(h, r)).p, casa)
        }
        private func elOso(_ v: Curva, _ r: ClosedRange<Double>) -> some View {
            let (q, casa) = dondeVa(v, r)
            return EnMarcha(cuadros: 10, rato: (14, 3)) { ya in
                Canvas { c, _ in
                    let t = ya.timeIntervalSinceReferenceDate, anda = !casa && t.truncatingRemainder(dividingBy: 14) < 3
                    c.scaleBy(x: 0.72, y: 0.72)
                    OsoEntero.dibuja(
                        c, m.dia.disfraz(m.ahora),
                        Rutina.Sitio(p: CGPoint(x: 52, y: 92), gesto: anda ? nil : casa ? .saluda : .quieto, hacia: 1, lleva: t),
                        t: anda ? t : t * 0.5)
                }
            }
            .frame(width: 76, height: 74).offset(x: q.x - 38, y: q.y - 68).allowsHitTesting(false).accessibilityHidden(true)
        }
        private func mañana(_ solo: Bool) -> some View {
            Group {
                if solo {
                    Text("Tomorrow").font(.system(size: 13, weight: .medium)).padding(.horizontal, 14).frame(height: 30).background {
                        Cristal(radio: 15, denso: false)
                    }
                } else {
                    Button(manana ? "‹ Back to today" : "See tomorrow ›") { withAnimation(.smooth) { manana.toggle() } }.buttonStyle(.plain)
                        .font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 14).frame(height: 30).background { Cristal(radio: 15, denso: false) }.contentShape(.capsule)
                }
            }.environment(\.colorScheme, .dark).foregroundStyle(.white).offset(x: caja.maxX - 96, y: caja.minY - 52)
        }
    }

    /// La hora y qué es. La de ahora (o la siguiente) es la negra.
    private struct PastillaDeCristal: View {
        @Environment(\.colorScheme) var luz
        let p: Parada
        var body: some View {
            let fuerte = p.estado == .ahora || p.estado == .siguiente, osc = luz == .dark, ya = p.estado == .pasada && p.queda == nil
            HStack(spacing: 7) {
                Text(Fechas.hora(p.e.inicio)).fontWeight(.semibold).monospacedDigit()
                Text(p.e.titulo).lineLimit(1).frame(maxWidth: 150).fixedSize(horizontal: true, vertical: false)
                if let q = p.queda {
                    Text("\(Fechas.duracion(q)) left").foregroundStyle(
                        fuerte && !osc ? Color(0xffc65c, 0xffc65c) : Color(0x9a5f00, 0x9a5f00)
                    ).fontWeight(.semibold)
                }
            }
            .font(.system(size: 12.5)).padding(.horizontal, 12).frame(height: 28).foregroundStyle(
                fuerte && !osc ? .white : Color(0x121a16, 0x121a16)
            )
            .background(fuerte && !osc ? Color(0x0f1613, 0x0f1613) : .white.opacity(ya ? 0.62 : fuerte ? 1 : 0.92), in: .capsule)
            .overlay { if fuerte && osc { Capsule(style: .circular).strokeBorder(Color(0xffc65c, 0xffc65c), lineWidth: 2) } }
            .shadow(color: .black.opacity(0.22), radius: 6, y: 3).contentShape(.capsule)
        }
    }

    // ---------------------------------------------------------------- dónde va cada pastilla

    private struct Ancla: LayoutValueKey {
        struct Valor { var p = CGPoint.zero, palo = false }
        static let defaultValue = Valor()
    }
    /// Cada pastilla, encima o debajo de su punto: donde no pise ni a otra ni al camino. Con su palito, que la clava en su hora.
    private struct JuntoAlSendero: Layout {
        var esquiva: [CGRect] = [], deLejos = false
        func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            p.replacingUnspecifiedDimensions()
        }
        func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            var puestas: [CGRect] = []
            let puntos = subviews.map { $0[Ancla.self].p }
            for k in stride(from: 1, to: subviews.count, by: 2) {
                let v = subviews[k], a = v[Ancla.self].p, t = v.sizeThatFits(.unspecified),
                    derecha = deLejos ? b.width - 24 : b.width - PlanoDelBosque(s: b.size).columna - 30,
                    izquierda = deLejos ? 24 : PlanoDelBosque.menu + 8
                var mejor = CGRect.zero, nota = Double.infinity
                for alto in [22.0, 38, 54, 74, 96] {
                    for arriba in [true, false] {
                        for dx in [0.0, 0.32, -0.32] {
                            let x = min(max(izquierda, a.x - t.width / 2 + dx * t.width), derecha - t.width)
                            let r = CGRect(x: x, y: arriba ? a.y - alto - t.height : a.y + alto - 6, width: t.width, height: t.height)
                            var n = alto * 0.7 + abs(dx) * 24 + (arriba ? 0 : 5)
                            for q in puestas {
                                let i = q.insetBy(dx: -8, dy: -7).intersection(r); if !i.isNull { n += 400 + i.width * i.height }
                            }
                            for q in esquiva { let i = q.intersection(r); if !i.isNull { n += 180 + i.width * i.height * 0.5 } }
                            for q in puntos where r.insetBy(dx: -9, dy: -9).contains(q) { n += 160 }
                            if a.x < r.minX + 8 || a.x > r.maxX - 8 { n += 260 }  // el palito tiene que tocarla
                            if n < nota { nota = n; mejor = r }
                        }
                    }
                }
                puestas.append(mejor)
                v.place(at: CGPoint(x: b.minX + mejor.minX, y: b.minY + mejor.minY), proposal: ProposedViewSize(t))
                let y0 = min(a.y, mejor.minY > a.y ? mejor.minY : mejor.maxY), y1 = max(a.y, mejor.minY > a.y ? mejor.minY : mejor.maxY)
                subviews[k - 1].place(
                    at: CGPoint(x: b.minX + a.x - 0.75, y: b.minY + y0), proposal: ProposedViewSize(width: 1.5, height: max(0, y1 - y0)))
            }
        }
    }
#endif

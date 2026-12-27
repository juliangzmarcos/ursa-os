// carrete-lejos.swift — el modo mesa de Carrete: un pase de sus fotos a pantalla completa, una por minuto y acercándose despacio, con la hora
// quemada en la esquina como en las cámaras de antes. Abajo, los negativos de lo que viene.
#if os(macOS)
    import SwiftUI

    struct CarreteDeLejos: View {
        @Environment(Modelo.self) var m
        let d: DeLejos
        var body: some View {
            GeometryReader { g in
                let k = DeLejos.escala(g.size)
                ZStack(alignment: .bottom) {
                    Color(0x0b0a0c, 0x0b0a0c)
                    Pase(t: d.t, elegida: m.estilo)
                    LinearGradient(
                        stops: [.init(color: .black.opacity(0), location: 0.34), .init(color: .black.opacity(0.80), location: 1)],
                        startPoint: .top, endPoint: .bottom)
                    VStack(spacing: 34 * k) {
                        HStack(alignment: .bottom, spacing: 40 * k) {
                            VStack(alignment: .leading, spacing: 6 * k) {
                                Text(d.fecha).font(.custom("Futura-Medium", fixedSize: 26 * k)).opacity(0.85)
                                Text(d.ahora.arriba).font(.custom("Futura-Medium", fixedSize: 28 * k)).foregroundStyle(Pelicula.borde)
                                    .padding(.top, 14 * k)
                                Text(d.ahora.titulo).font(.custom("Futura-Medium", fixedSize: 80 * k)).kerning(-1.6 * k).lineLimit(2)
                                    .minimumScaleFactor(0.55)
                                if !d.ahora.detalle.isEmpty { Text(d.ahora.detalle).font(.system(size: 27 * k)).opacity(0.9).lineLimit(2) }
                            }.foregroundStyle(.white).shadow(color: .black.opacity(0.55), radius: 12 * k)
                            Spacer(minLength: 0)
                            HoraQuemada(texto: d.hora, alto: 172 * k)
                        }.padding(.horizontal, 62 * k)
                        Negativos(d: d, k: k).frame(height: 128 * k)
                    }
                }
            }
        }
    }

    /// Una foto por minuto. Se acerca despacio, y una deja paso a la otra.
    private struct Pase: View {
        let t: Date, elegida: Estilo
        @State private var puesta: (id: String, im: CGImage)?
        private var toca: Estilo {
            let l = CuartoOscuro.yo.fotos, n = Int(t.timeIntervalSinceReferenceDate / 60)
            if elegida.foto != nil, !l.isEmpty { return Estilo(.carrete, foto: l[n % l.count]) }
            let s = FotoDeSerie.allCases, i = s.firstIndex { $0.rawValue == elegida.variante.nombre } ?? 0
            return Estilo(.carrete, s[(i + (Paletas.paradas ? 0 : n)) % s.count].rawValue)
        }
        var body: some View {
            let e = toca
            Group {
                if Paletas.paradas {
                    if let im = Carrete.imagen(e, Carrete.lado) {
                        Image(decorative: im, scale: 1).resizable().interpolation(.high).scaledToFill()
                    }
                } else {
                    FotosQueSeAcercan(foto: puesta)
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity).clipped()
            .task(id: e.id) {
                guard !Paletas.paradas, puesta?.id != e.id,
                    let im = await Task.detached(priority: .utility, operation: { Carrete.imagen(e, Carrete.lado) }).value,
                    !Task.isCancelled
                else { return }
                puesta = (e.id, im)
            }.accessibilityHidden(true)
        }
    }
    /// Cada foto se acerca despacio mientras se ve y deja sitio a la siguiente fundiéndose con ella.
    private struct FotosQueSeAcercan: Puente {
        @Environment(\.seVe) private var seVe
        @Environment(\.accessibilityReduceMotion) private var quieto
        let foto: (id: String, im: CGImage)?
        func hazla() -> Pantalla { Pantalla() }
        func ponla(_ v: Pantalla) { if let foto { v.pon(foto.id, foto.im) }; v.anda(seVe && !quieto) }
        final class Pantalla: CajaDeCapas {
            override func layout() {
                super.layout();
                sinMoverse {
                    for l in caja.sublayers ?? [] { l.bounds.size = bounds.size; l.position = CGPoint(x: bounds.midX, y: bounds.midY) }
                }
            }
            override func rehaz() {}
            func pon(_ id: String, _ im: CGImage) {
                guard id != clave else { return }
                clave = id; let viejas = caja.sublayers ?? [], l = CALayer(im, bounds); l.contentsGravity = .resizeAspectFill;
                l.isGeometryFlipped = false
                let z = CABasicAnimation(keyPath: "transform.scale"); z.fromValue = 1; z.toValue = 1.10; z.duration = 75;
                z.fillMode = .forwards
                z.isRemovedOnCompletion = false; z.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 30, preferred: 15);
                l.add(z, forKey: "acerca")
                sinMoverse { caja.addSublayer(l) }
                guard !viejas.isEmpty else { return }
                CATransaction.begin(); CATransaction.setCompletionBlock { viejas.forEach { $0.removeFromSuperlayer() } }
                let f = CABasicAnimation(keyPath: "opacity"); f.fromValue = 0; f.toValue = 1; f.duration = 1.8; l.add(f, forKey: "aparece");
                CATransaction.commit()
            }
        }
    }

    /// La hora con los segmentos naranjas del fechador, en grande.
    private struct HoraQuemada: View {
        let texto: String, alto: CGFloat
        var body: some View {
            let k = Color(0xffa03a, 0xffa03a), l = Array(texto), ancho = l.reduce(0.0) { $0 + ($1 == ":" ? alto * 0.34 : alto * 0.72) }
            Canvas { g, _ in
                var x = alto * 0.05
                for q in l {
                    if let n = q.wholeNumberValue {
                        g.fill(Fechador.cifra(n, x, alto), with: .color(k))
                    } else {
                        for y in [0.27, 0.66] {
                            g.fill(
                                Path(
                                    roundedRect: CGRect(x: x + alto * 0.03, y: alto * y, width: alto * 0.105, height: alto * 0.105),
                                    cornerRadius: alto * 0.02), with: .color(k))
                        }
                    }
                    x += q == ":" ? alto * 0.34 : alto * 0.72
                }
            }
            .frame(width: ancho, height: alto * 1.02).shadow(color: Color(0xff5a14, 0xff5a14).opacity(0.9), radius: alto * 0.07).shadow(
                color: Color(0xff3c00, 0xff3c00).opacity(0.45), radius: alto * 0.24
            ).accessibilityHidden(true)
        }
    }

    /// La tira de abajo: lo de ahora, encendiéndose de izquierda a derecha, y lo que viene.
    private struct Negativos: View {
        let d: DeLejos, k: CGFloat
        var body: some View {
            let n = d.luego.count + 1
            HStack(spacing: 8 * k) {
                ForEach(0..<n, id: \.self) { i in
                    let l = i == 0 ? nil : d.luego[i - 1], c = l?.color ?? d.color
                    ZStack(alignment: .bottomLeading) {
                        Rectangle().fill(c.siempre(.dark).opacity(i == 0 ? 0.34 : 0.24))
                        if i == 0 {
                            GeometryReader { g in
                                Rectangle().fill(c.siempre(.dark).opacity(0.62)).frame(
                                    width: g.size.width * min(1, max(0, d.ahora.avance ?? 0)))
                            }
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(l.map { ($0.manana ? "Tomorrow, " : "") + $0.hora } ?? d.ahora.arriba).font(
                                .custom("Futura-Medium", fixedSize: 18 * k)
                            ).foregroundStyle(
                                Pelicula.borde)
                            Text(l?.titulo ?? d.ahora.titulo).font(.custom("Futura-Medium", fixedSize: 26 * k)).foregroundStyle(.white)
                                .lineLimit(1).minimumScaleFactor(
                                    0.6)
                        }.padding(.horizontal, 16 * k).padding(.bottom, 9 * k)
                    }.clipShape(.rect(cornerRadius: 3 * k))
                }
            }
            .padding(.vertical, 25 * k).padding(.horizontal, 12 * k).background {
                Tira(eje: .horizontal, paso: 25 * k, hueco: CGSize(width: 13 * k, height: 9.5 * k), margen: 8 * k).fill(
                    Pelicula.negro.opacity(0.94), style: FillStyle(eoFill: true))
            }
        }
    }
#endif

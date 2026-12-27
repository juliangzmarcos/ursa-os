// noches.swift — la noche de cada mundo: lo de detrás de todo lo que ocupa la ventana entera (el cierre del día, el cielo, el rincón de
// estudio, la sala de examen y tu cuatri). Encima se lee en blanco: son oscuras, y por el centro se quedan calladas.
import SwiftUI

struct Noche: View, Equatable {
    /// El día, sin la hora: así no se vuelve a dibujar cada minuto.
    let dia: Date
    init(_ t: Date) { dia = Fechas.cal.startOfDay(for: t) }
    var body: some View {
        Mundos.yo.noche(dia).overlay(alignment: .bottom) {  // el pie, más oscuro: ahí van los botones y las notas
            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.62)], startPoint: .top, endPoint: .bottom).frame(height: 190)
        }
        .clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}

extension View {
    /// Una caja encima de la noche.
    func enLaNoche(_ margen: CGFloat = 18) -> some View { padding(margen).background { Mundos.yo.cajaDeNoche() } }
}

private func k(_ h: UInt32) -> Color { Color(h, h) }

/// La de serie: las estrellas y el resplandor de la luna.
struct CieloDeNoche: View {
    var body: some View {
        LinearGradient(colors: [k(0x0b1030), k(0x1b2350), k(0x35305f)], startPoint: .top, endPoint: .bottom)
            .overlay {
                Canvas { c, s in
                    var d = Dado(41)
                    for _ in 0..<130 {
                        let r = d.entre(1.2, 3.8), p = CGPoint(x: d.tira() * s.width, y: d.tira() * s.height * 0.85)
                        c.fill(
                            Path(ellipseIn: CGRect(x: p.x, y: p.y, width: r, height: r)), with: .color(.white.opacity(d.entre(0.15, 0.7))))
                    }
                }
            }
            .overlay(alignment: .topLeading) { Luz(color: k(0xfdf3cf).opacity(0.16), radio: 260).offset(x: -80, y: -120) }
    }
}

/// El mismo bosque de la ventana, cuando ya se ha hecho de noche.
struct NocheEnElBosque: View {
    let dia: Date
    @State private var hecho: CGImage?
    var body: some View {
        GeometryReader { g in
            let v = vista(g.size)
            ZStack {
                k(0x0a141c)
                if let im = Lienzo.alMomento ? Lienzo.trae(v)?.nitido : hecho {
                    Image(decorative: im, scale: 2).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                        .transition(.opacity)
                }
                RadialGradient(
                    colors: [.black.opacity(0.62), .black.opacity(0.26)], center: .center, startRadius: 60,
                    endRadius: max(g.size.width, g.size.height) * 0.6)
            }
            .task(id: v) {
                guard !Lienzo.alMomento else { return }
                if hecho != nil { try? await Task.sleep(for: .milliseconds(260)) }  // al estirar la ventana, solo al parar
                guard !Task.isCancelled, let p = await Task.detached(priority: .userInitiated, operation: { Lienzo.trae(v) }).value,
                    !Task.isCancelled
                else { return }
                withAnimation(.easeInOut(duration: 0.4)) { hecho = p.nitido }
            }
        }
    }
    private func vista(_ s: CGSize) -> Vista {
        var v = Vista(s, dia)
        v.luz = .noche
        return v
    }
}

/// Papel negro y lápiz blanco.
struct NocheEnPapel: View {
    let dia: Date
    var body: some View {
        k(0x151a18).overlay {
            Canvas { c, s in
                let lapiz = k(0xe9ebe4), fino = StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round)
                let ancho = Double(s.width), alto = Double(s.height) * 0.74
                for i in 0..<Int(s.width * s.height / 15000) {
                    let p = CGPoint(x: (Pulso.azar(i, 1) + 1) / 2 * ancho, y: (Pulso.azar(i, 2) + 1) / 2 * alto),
                        r = 1.6 + (Pulso.azar(i, 3) + 1) * 1.7, brazos = i % 5 == 0 ? 3 : 2
                    var aspa = Path()
                    for b in 0..<brazos {
                        let a = Double(b) * Double.pi / Double(brazos) + Pulso.azar(i, 4) * 0.3
                        aspa.move(to: p.hacia(a, -r)); aspa.addLine(to: p.hacia(a, r))
                    }
                    c.stroke(aspa, with: .color(lapiz.opacity(0.16 + (Pulso.azar(i, 5) + 1) * 0.14)), style: fino)
                }
                // La luna: su círculo, y la parte con luz a rayas
                let r = 31.0, o = CGPoint(x: s.width * 0.87, y: max(74, s.height * 0.17)),
                    disco = CGRect(x: o.x - r, y: o.y - r, width: r * 2, height: r * 2)
                var luz = c
                luz.clip(to: Luna.trazo(Luna.fase(dia), o, r))
                for i in 0..<15 {
                    let y = disco.minY - r + Double(i) * 6.5
                    luz.stroke(
                        Pulso.raya(CGPoint(x: disco.minX - 4, y: y + r), CGPoint(x: disco.maxX + 4, y: y), i),
                        with: .color(lapiz.opacity(0.6)),
                        style: fino)
                }
                c.stroke(Pulso.vuelta(disco, 4, hasta: 1.04), with: .color(lapiz.opacity(0.55)), style: fino)
                // Los montes, de tres rayas, y unos abetos en la de delante
                for i in 0..<3 {
                    let q = Double(i), base = s.height * (0.80 + q * 0.07), alto = s.height * (0.11 - q * 0.025)
                    let y = { (x: Double) in base - alto * (0.6 * sin(x / 210 + q * 2.1) + 0.4 * sin(x / 83 + q * 4)) }
                    var monte = Path()
                    monte.move(to: CGPoint(x: -4, y: y(-4)))
                    for x in stride(from: 0.0, through: s.width + 12, by: 12) {
                        monte.addLine(to: CGPoint(x: x, y: y(x) + Pulso.azar(i + 60, Int(x)) * 0.7))
                    }
                    c.stroke(monte, with: .color(lapiz.opacity(0.16 + q * 0.07)), style: fino)
                    guard i == 2 else { continue }
                    for n in 0..<Int(s.width / 58) {
                        let x = (Double(n) + 0.5 + Pulso.azar(n, 71) * 0.4) * 58, h = 15 + (Pulso.azar(n, 72) + 1) * 7, pie = y(x)
                        var abeto = Path()
                        abeto.move(to: CGPoint(x: x, y: pie)); abeto.addLine(to: CGPoint(x: x, y: pie - h))
                        for f in [0.25, 0.5, 0.75] {
                            let a = h * 0.34 * (1.15 - f)
                            abeto.move(to: CGPoint(x: x - a, y: pie - h * f + a * 0.5))
                            abeto.addLine(to: CGPoint(x: x, y: pie - h * f - a * 0.3))
                            abeto.addLine(to: CGPoint(x: x + a, y: pie - h * f + a * 0.5))
                        }
                        c.stroke(abeto, with: .color(lapiz.opacity(0.32)), style: fino)
                    }
                }
            }
        }
    }
}

/// La portada en negro, y la luna a puntos de tinta.
struct NocheEnPortada: View {
    let dia: Date
    var body: some View {
        k(0x14120f).overlay {
            Canvas { c, s in
                let paso = 7.0, r = min(s.width, s.height) * 0.30, o = CGPoint(x: s.width * 0.86, y: s.height * 0.24),
                    llena = Luna.trazo(Luna.fase(dia), o, r), n = Int(hypot(s.width, s.height) / paso) + 2
                var tinta = Path()
                for i in -n...n {
                    for j in 0...n {
                        let q = CGPoint(x: Double(i + j) * paso * 0.7071, y: Double(j - i) * paso * 0.7071)
                        guard q.x > 0, q.y > 0, q.x < s.width, q.y < s.height else { continue }
                        let d = hypot(q.x - o.x, q.y - o.y) / r, suelo = max(0, q.y / s.height - 0.66) * 0.5
                        // Dentro, más clara por el centro; alrededor, un resplandor que se apaga
                        let luz = d < 1 && llena.contains(q) ? 0.92 - d * d * 0.42 : max(0, 1.75 - d) * 0.09
                        let g = paso * 0.60 * (luz + suelo).squareRoot()
                        if g > 0.5 { tinta.addEllipse(in: CGRect(x: q.x - g, y: q.y - g, width: g * 2, height: g * 2)) }
                    }
                }
                c.fill(tinta, with: .color(k(0xf0ece0).opacity(0.30)))
            }
        }
        .overlay(alignment: .top) {
            VStack(spacing: 3) {
                Rectangle().fill(k(0xf0ece0).opacity(0.75)).frame(height: 3); Rectangle().fill(k(0xf0ece0).opacity(0.75)).frame(height: 0.8)
            }
        }
    }
}

/// El cielo, escrito a máquina.
struct NocheEnConsola: View {
    var body: some View {
        Tono.fondo.overlay {
            Canvas { c, s in
                for y in stride(from: 0.0, through: s.height, by: 3) {
                    c.fill(Path(CGRect(x: 0, y: y, width: s.width, height: 1)), with: .color(.white.opacity(0.018)))
                }
                let letras = [".", "·", "+", "*"].map { c.resolve(Text($0).font(.mono(13)).foregroundStyle(Tono.acento)) }
                let w = 8.0, h = 17.0
                var d = Dado(23)
                for f in 0..<Int(s.height / h) {
                    for x in 0..<Int(s.width / w) where d.tira() < 0.014 {
                        let t = d.tira()
                        var una = c
                        una.opacity = d.entre(0.18, 0.6)
                        una.draw(
                            letras[t < 0.45 ? 0 : t < 0.75 ? 1 : t < 0.92 ? 2 : 3], at: CGPoint(x: Double(x) * w, y: (Double(f) + 0.5) * h))
                    }
                }
                // La Osa Mayor, en su rejilla
                let osa = [(0, 1), (6, 0), (10, 2), (15, 3), (17, 7), (26, 8), (26, 3)],
                    o = CGPoint(x: Double(s.width) - 27 * w - 40, y: 5 * h)
                let sitio = { (p: (Int, Int)) in CGPoint(x: o.x + Double(p.0) * w, y: o.y + Double(p.1) * h * 0.72) }
                for (a, b) in zip(osa.indices, osa.indices.dropFirst()) + [(3, 6)] {
                    let p = sitio(osa[a]), q = sitio(osa[b]), n = Int(hypot(q.x - p.x, q.y - p.y) / 10)
                    for i in 1..<max(2, n) {
                        let f = Double(i) / Double(n)
                        var una = c
                        una.opacity = 0.4
                        una.draw(letras[1], at: CGPoint(x: p.x + (q.x - p.x) * f, y: p.y + (q.y - p.y) * f))
                    }
                }
                for p in osa { c.draw(letras[3], at: sitio(p)) }
            }
        }
    }
}

/// La pista a la una de la madrugada, desde dentro de la terminal.
struct NocheEnLaPista: View {
    let dia: Date
    var body: some View {
        Canvas { c, s in
            // La pista, a su tamaño y abajo: el resto es cielo
            let t = dia.addingTimeInterval(3600), alto = min(s.height, 330), arriba = s.height - alto
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Pista.cielo(t).0))
            var d = Dado(19)
            for _ in 0..<Int(s.width * arriba / 5200) {
                let r = d.entre(0.6, 1.5), p = CGPoint(x: d.entre(0, s.width), y: d.entre(0, arriba + alto * 0.2))
                c.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: r, height: r)), with: .color(.white.opacity(d.entre(0.25, 0.8))))
            }
            var abajo = c
            abajo.translateBy(x: 0, y: arriba)
            Pista.fondo(abajo, CGSize(width: s.width, height: alto), t, Vista.epoca(dia) == .invierno)
        }
        .overlay { LinearGradient(colors: [k(0x101114).opacity(0.2), k(0x101114).opacity(0.5)], startPoint: .top, endPoint: .bottom) }
    }
}

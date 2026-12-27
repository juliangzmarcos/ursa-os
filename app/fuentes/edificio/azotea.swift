// azotea.swift — lo de fuera del edificio que no son habitaciones: la azotea, con el luminoso de lo que queda para el próximo examen; el bajo,
// con el neón y el café; y la calle.
import SwiftUI

extension Fachada {
    // -------------------------------------------------------------- arriba
    func azotea(_ c: GraphicsContext, _ m: Materiales) {
        guard let p = torre.plantas.last else { return }
        let o = Obra(c: c, v: p.miradaDeArriba(torre.losa), tinta: Pigmento(noche ? 0x10182e : 0x2b3346)), r = p.derecha, l = p.izquierda
        // De atrás hacia delante
        deposito(o, r * 0.16, l * 0.86)
        o.arbol(r * 0.52, l * 0.80, 44, nieve: nieve); o.arbol(r * 0.88, l * 0.62, 40, 0x5f9a4a, nieve: nieve)
        luminoso(o, r * 0.07, l * 0.50)
        o.caja(r * 0.02, l * 0.52, 0, 30, l * 0.34, 9, 0x8a5230);
        for i in 0..<5 {
            o.planta(r * 0.02 + 15, l * (0.56 + Double(i) * 0.07), 17, [0x4f8a4a, 0xc06a8c, 0x5f9a4a, 0xe0a33c, 0x4f8a4a][i])
        }
        if navidad { o.abeto(r * 0.82, l * 0.26, 0, 0.9) } else { o.sombrilla(r * 0.80, l * 0.24); o.velador(r * 0.80, l * 0.18) }
        o.planta(r - 18, l * 0.10, 30); o.planta(r * 0.05, l - 14, 30)
    }
    /// El depósito de agua, sobre sus patas.
    private func deposito(_ o: Obra, _ x: Double, _ d: Double) {
        for (a, b) in [(-11.0, 11.0), (11, 11), (-11, -11), (11, -11)] {
            o.linea((x + a, d + b, 0), (x + a * 0.8, d + b * 0.8, 20), 0x5a4634, 2.6)
        }
        o.rollo(x, d, 20, 17, 30, 0x9a6a42)
        for z in [27.0, 37, 45] {
            let a = o.v.p(x, d, z);
            o.c.stroke(
                Path {
                    $0.move(to: CGPoint(x: a.x - 17, y: a.y));
                    $0.addQuadCurve(to: CGPoint(x: a.x + 17, y: a.y), control: CGPoint(x: a.x, y: a.y + 13))
                }, with: .color(o.trazo.opacity(0.6)), lineWidth: 1)
        }
        let t = o.v.p(x, d, 50),
            q = Path {
                $0.move(to: CGPoint(x: t.x - 20, y: t.y + 1)); $0.addLine(to: CGPoint(x: t.x, y: t.y - 17));
                $0.addLine(to: CGPoint(x: t.x + 20, y: t.y + 1));
                $0.addQuadCurve(to: CGPoint(x: t.x - 20, y: t.y + 1), control: CGPoint(x: t.x, y: t.y + 15))
            }
        o.c.fill(q, with: .color(o.color(nieve ? 0xf2f6fa : 0x7a4a34))); o.c.stroke(q, with: .color(o.trazo), lineWidth: 1)
    }
    /// Lo que queda para el próximo examen, en bombillas y sobre su andamio. Sin exámenes, el nombre del edificio.
    private func luminoso(_ o: Obra, _ x: Double, _ d: Double) {
        let w = 176.0, h = 44.0, z = 20.0
        for f in [0.12, 0.5, 0.88] { o.linea((x + w * f, d, 0), (x + w * f, d, z), 0x3a4152, 3) }
        o.caja(x, d, z, w, 7, h, 0x1a2138)
        var g = o.c; let e = o.v.p(x, d, z + h); g.concatenate(CGAffineTransform(a: 1, b: o.v.ancho.dy, c: 0, d: 1, tx: e.x, ty: e.y))
        for i in 0..<Int(w / 11) {
            for y in [4.5, h - 4.5] {
                g.fill(
                    Path(ellipseIn: CGRect(x: 6 + Double(i) * 11 - 1.6, y: y - 1.6, width: 3.2, height: 3.2)),
                    with: .color(Materiales.c(0xffe08a, noche ? 1 : 0.8)))
            }
        }
        let partes = cuenta.split(separator: "|", maxSplits: 1).map(String.init), k = Materiales.c(0xffd35c)
        var luz = g; if noche { luz.addFilter(.shadow(color: k.opacity(0.9), radius: 5)) }
        let grande = Text(partes.first ?? "").font(.custom("AvenirNextCondensed-Heavy", size: 22)).foregroundStyle(k)
        guard partes.count > 1 else { luz.draw(grande, at: CGPoint(x: w / 2, y: h / 2)); return }
        luz.draw(grande, at: CGPoint(x: w / 2, y: h * 0.38))
        let nombre = g.resolve(Text(partes[1]).font(.system(size: 9.5, weight: .bold).width(.condensed)).foregroundStyle(.white)),
            m = nombre.measure(in: CGSize(width: w - 24, height: 13))
        g.draw(nombre, in: CGRect(x: (w - m.width) / 2, y: h * 0.62, width: m.width, height: 13))
    }
    // -------------------------------------------------------------- el bajo: la entrada, con el neón, y el café
    func bajo(_ c: GraphicsContext, _ m: Materiales) {
        let p = torre.plantas[0], a = Alzado(c: c, p: p, m: m), z = p.alto, l = p.izquierda, r = p.derecha
        a.tira(.izquierda, 0, l, 0, z, Materiales.c(m.izquierda)); a.tira(.derecha, 0, r, 0, z, Materiales.c(0x5a3420))
        // El muro de cristal, con lo que se refleja
        let cristal = a.trazado(.izquierda, 10, l - 10, 4, z - 4); var g = c; g.clip(to: cristal)
        g.fill(
            cristal,
            with: .linearGradient(
                Gradient(
                    colors: noche ? [Materiales.c(0x16356a), Materiales.c(0x0d1c3e)] : [Materiales.c(0x9ccbe0), Materiales.c(0x5f97b8)]),
                startPoint: p.p(.izquierda, 0, z), endPoint: p.p(.izquierda, 0, 0)))
        let v = Alzado(c: g, p: p, m: m)
        for (s, w) in [(40.0, 26.0), (78, 9), (190, 34), (300, 16)] {
            g.fill(
                Path {
                    $0.addLines([
                        p.p(.izquierda, s, 0), p.p(.izquierda, s + w, 0), p.p(.izquierda, s + w + 60, z), p.p(.izquierda, s + 60, z),
                    ]); $0.closeSubpath()
                }, with: .color(.white.opacity(noche ? 0.07 : 0.25)))
        }
        for s in stride(from: 10.0, through: l, by: 34) { v.raya(.izquierda, (s, 0), (s, z), m.tinta.opacity(0.75), 1.2) };
        for y in [z * 0.36, z * 0.68] { v.raya(.izquierda, (0, y), (l, y), m.tinta.opacity(0.75), 1.2) }
        // La puerta, encendida, junto a la esquina
        let luz = Materiales.c(noche ? 0xffdf8a : 0xeef6f8); a.tira(.izquierda, 22, 64, 0, 62, luz, borde: 1.6);
        a.raya(.izquierda, (43, 0), (43, 62), m.tinta, 1.4); for s in [39.0, 47] { a.raya(.izquierda, (s, 24), (s, 36), m.tinta, 2) }
        a.tira(.izquierda, 16, 70, 64, 71, Materiales.c(0xc0452f), borde: 1.2)
        c.stroke(cristal, with: .color(m.tinta), lineWidth: 1.4)
        neon(a, l, z); cafe(c, m, a, r, z)
    }
    /// La Osa Mayor y el nombre, en neón.
    private func neon(_ a: Alzado, _ l: Double, _ z: Double) {
        var d = a.plano(.izquierda, l - 24, z - 10); let k = Materiales.c(noche ? 0xffe04a : 0x17305e), w = min(l - 110, 300.0)
        if noche { d.addFilter(.shadow(color: Materiales.c(0xffc53d, 0.95), radius: 7)) }
        let t = d.resolve(Text(nombre).font(.custom("AvenirNextCondensed-Heavy", size: 30)).kerning(1).foregroundStyle(k)),
            m = t.measure(in: CGSize(width: 900, height: 60)), e = min(1, w / m.width)
        var g = d; g.scaleBy(x: e, y: e); g.draw(t, at: CGPoint(x: 0, y: 6), anchor: .topLeading)
        let estrellas: [(x: Double, y: Double)] = [(0, 0.10), (0.22, 0), (0.40, 0.14), (0.60, 0.26), (0.66, 0.62), (1, 0.66), (0.98, 0.28)]
        let bajo = 48 * Double(e) + 4, osa = estrellas.map { CGPoint(x: 6 + $0.x * 66, y: bajo + $0.y * 34) }
        d.stroke(
            Path {
                $0.addLines(osa); $0.addLine(to: osa[3])
            }, with: .color(k.opacity(0.75)), lineWidth: 1.4);
        for q in osa { d.fill(Path(ellipseIn: CGRect(x: q.x - 2.6, y: q.y - 2.6, width: 5.2, height: 5.2)), with: .color(k)) }
    }
    private func cafe(_ c: GraphicsContext, _ m: Materiales, _ a: Alzado, _ r: Double, _ z: Double) {
        let p = torre.plantas[0], corte = r * 0.60
        for (s, w, sala) in [(12.0, corte - 20, Sala.cafeteria), (corte + 4, r - corte - 14, noticias > 0 ? .noticias : .salon)] {
            let v = p.mirada(.derecha, s, w),
                q = Path {
                    $0.addLines([v.p(0, 0, 9), v.p(w, 0, 9), v.p(w, 0, z - 22), v.p(0, 0, z - 22)]); $0.closeSubpath()
                }
            var d = c; d.clip(to: q); let o = Obra(c: d, v: v); o.paredes(sala, w, z, noche: noche);
            if noche { o.resplandor(w, z - 18, q) }; o.rayos(w, z); o.amueblar(sala, w, z - 18, noche: noche, ahora: ahora);
            o.delante(sala, w, trabaja: true)
            if cerrado { c.fill(q, with: .color(Materiales.c(0x0c1530, 0.80))) }
            c.stroke(q, with: .color(m.tinta), lineWidth: 1.6)
            for i in 1..<max(2, Int(w / 62)) {
                let x = s + w * Double(i) / Double(max(2, Int(w / 62))); a.raya(.derecha, (x, 9), (x, z - 22), Materiales.c(0x5a3420), 3.4);
                a.raya(.derecha, (x - 1.9, 9), (x - 1.9, z - 22), m.tinta, 0.8);
                a.raya(.derecha, (x + 1.9, 9), (x + 1.9, z - 22), m.tinta, 0.8)
            }
        }
        // Los rótulos, en su viga, y los toldos
        for (s, w, t) in [(12.0, corte - 20, "CAFÉ DE LA OSA"), (corte + 4, r - corte - 14, noticias > 0 ? "NOTICIAS" : "SALÓN")] {
            a.tira(.derecha, s, s + w, z - 21, z - 4, Materiales.c(0x3d2214), borde: 1.2)
            var d = a.plano(.derecha, s + w / 2, z - 12.5);
            let
                x = d.resolve(
                    Text(t).font(.system(size: 11, weight: .bold, design: .serif)).kerning(2).foregroundStyle(Materiales.c(0xffdf8a))),
                e = min(1, (w - 10) / x.measure(in: CGSize(width: 600, height: 30)).width)
            ; d.scaleBy(x: e, y: e); d.draw(x, at: .zero)
        }
    }

    // -------------------------------------------------------------- la calle
    func calle(_ c: GraphicsContext, _ m: Materiales) {
        let p = torre.plantas[0], e = p.esquina, w = torre.tamano.width, h = torre.tamano.height, f = p.cae + 0.02
        let y = { (x: Double) in e.y - f * abs(x - e.x) }
        // Las casas de al lado, para que el edificio pise en algún sitio
        for (x, a, t) in [(-10.0, 96.0, 150.0), (72, 70, 104), (w - 92, 104, 132), (w - 160, 72, 88)] {
            let q = CGRect(x: x, y: y(x + a / 2) - t, width: a, height: t + 60);
            c.fill(Path(q), with: .color(Materiales.c(noche ? 0x141f3f : 0x8fa9b8)));
            c.stroke(Path(q), with: .color(m.tinta.opacity(0.8)), lineWidth: 1); ventanitas(c, q)
        }
        let acera = Path {
            $0.addLines([CGPoint(x: 0, y: y(0)), e, CGPoint(x: w, y: y(w)), CGPoint(x: w, y: h), CGPoint(x: 0, y: h)]); $0.closeSubpath()
        }
        c.fill(
            acera,
            with: .linearGradient(
                Gradient(
                    colors: noche ? [Materiales.c(0x8a6f5c), Materiales.c(0x4a4658)] : [Materiales.c(0xd8cbb8), Materiales.c(0xc4baae)]),
                startPoint: CGPoint(x: 0, y: e.y - 60), endPoint: CGPoint(x: 0, y: h)))
        var d = c; d.clip(to: acera)
        // Las losas: a lo largo de cada fachada y hacia la calle
        for i in 1..<9 {
            let z = Double(i) * (6 + Double(i) * 1.6);
            d.stroke(
                Path {
                    $0.move(to: CGPoint(x: 0, y: y(0) + z)); $0.addLine(to: CGPoint(x: e.x, y: e.y + z));
                    $0.addLine(to: CGPoint(x: w, y: y(w) + z))
                }, with: .color(m.tinta.opacity(0.18)), lineWidth: 1)
        }
        for i in -16...16 {
            let x = e.x + Double(i) * 46;
            d.stroke(
                Path {
                    $0.move(to: CGPoint(x: x, y: y(x))); $0.addLine(to: CGPoint(x: x + Double(i) * 9, y: h + 20))
                }, with: .color(m.tinta.opacity(0.14)), lineWidth: 1)
        }
        // La luz que sale del café
        if noche && !cerrado {
            d.fill(
                acera,
                with: .radialGradient(
                    Gradient(colors: [Materiales.c(0xffc868, 0.75), .clear]), center: CGPoint(x: e.x + p.derecha * 0.45, y: e.y - 20),
                    startRadius: 0, endRadius: 230))
        }
        if nieve { d.fill(acera, with: .color(.white.opacity(noche ? 0.16 : 0.5))) }
    }
    private func ventanitas(_ c: GraphicsContext, _ q: CGRect) {
        var d = Dado(UInt64(q.width * 7 + q.height))
        for y in stride(from: q.minY + 10, to: q.maxY - 60, by: 15) {
            for x in stride(from: q.minX + 8, to: q.maxX - 10, by: 13) {
                c.fill(
                    Path(CGRect(x: x, y: y, width: 7, height: 9)),
                    with: .color(noche ? (d.tira() < 0.42 ? Materiales.c(0xffd98a, 0.9) : .white.opacity(0.05)) : .white.opacity(0.35)))
            }
        }
    }
}

// salas.swift — las habitaciones del edificio: las paredes, el suelo y qué mueble va en cada una. Cuál le toca a cada carpeta lo dice el
// panel (sesiones.sala_de). Para añadir una: su caso, sus dos colores y sus muebles, aquí.
import SwiftUI

enum Sala: String, CaseIterable {
    case recepcion, biblioteca, gimnasio, enfermeria, banco, despacho, garaje, salon, taller, noticias, oficina, cafeteria, jardin

    /// Pared y suelo, con la luz encendida.
    var colores: (pared: UInt32, suelo: UInt32) {
        switch self {
        case .recepcion: (0xf6d873, 0xd6ab70)
        case .biblioteca: (0xf0cb6a, 0xb57f4e)
        case .gimnasio: (0xf3de88, 0xb9c4c6)
        case .enfermeria: (0xe9edcf, 0xd5e0dc)
        case .banco: (0xecd987, 0xb3a78c)
        case .despacho: (0xf5d571, 0x8f9db6)
        case .garaje: (0xe2d79f, 0xa3a9ac)
        case .salon: (0xf5cf86, 0xc2935f)
        case .taller: (0xf4d268, 0xb98f5e)
        case .noticias: (0xf4c885, 0xb98a62)
        case .oficina: (0xf6da7e, 0xcbb286)
        case .cafeteria: (0xf0b45f, 0x9a5b38)
        case .jardin: (0xbfe0c4, 0x7fb06a)
        }
    }
    /// Lo que hace aquí cuando se levanta de la mesa.
    var gesto: Gesto {
        switch self {
        case .recepcion: .usa("📌")
        case .biblioteca: .lee
        case .gimnasio: .pesas
        case .enfermeria: .usa("🩺")
        case .banco: .usa("🪙")
        case .despacho: .usa("🖍️")
        case .garaje: .usa("🧽")
        case .taller: .usa("🔨")
        case .noticias: .usa("📰")
        case .jardin: .usa("🌷")
        case .salon, .oficina, .cafeteria: .usa("☕️")
        }
    }
    /// Dónde se sienta a trabajar y dónde está lo otro que hace: a lo ancho (de 0 a 1) y hacia el fondo.
    var silla: (x: Double, d: Double) {
        switch self {
        case .gimnasio: (0.24, 24)
        case .garaje: (0.17, 30)
        case .salon: (0.34, 34)
        case .cafeteria: (0.30, 58)
        case .jardin: (0.38, 34)
        default: (0.27, 50)
        }
    }
    var otra: (x: Double, d: Double) {
        switch self {
        case .gimnasio: (0.55, 30)
        case .biblioteca: (0.62, 30)
        case .garaje: (0.33, 14)
        case .cafeteria: (0.66, 26)
        default: (0.60, 26)
        }
    }
}

extension Obra {
    /// Las paredes, el suelo y la luz. `w` es lo ancha que es la habitación y `h` lo alta.
    func paredes(_ s: Sala, _ w: Double, _ h: Double, noche: Bool) {
        let k = s.colores, a = h + 60  // la pared sigue por detrás del forjado de arriba
        cara([v.p(0, 0, 0), v.p(w, 0, 0), v.p(w, 100, 0), v.p(0, 100, 0)], k.suelo)
        suelo(s, w)
        cuadro(0, 0, w, a, k.pared)
        if v.costado < 0 { cara([v.p(w, 0, 0), v.p(w, 100, 0), v.p(w, 100, a), v.p(w, 0, a)], k.pared, 0.86) }
        if v.costado > 0 { cara([v.p(0, 0, 0), v.p(0, 100, 0), v.p(0, 100, a), v.p(0, 0, a)], k.pared, 0.86) }
        cuadro(0, 0, w, 4, k.suelo, borde: false); linea((0, 100, 4), (w, 100, 4), 0x8a6a40, 0.8)
        if v.costado != 0 {  // la puerta, por la que entran y salen
            let x = v.costado < 0 ? w : 0; cara([v.p(x, 30, 0), v.p(x, 58, 0), v.p(x, 58, 64), v.p(x, 30, 64)], 0x8a5a38);
            punto(x, 35, 30, 1.5, 0xf0c25a)
        }
    }
    private func suelo(_ s: Sala, _ w: Double) {
        let k = s.colores.suelo, f = Pigmento(k).por(0.88).por(luz.tinte).color
        func raya(_ a: (Double, Double), _ b: (Double, Double)) {
            c.stroke(
                Path {
                    $0.move(to: v.p(a.0, a.1, 0)); $0.addLine(to: v.p(b.0, b.1, 0))
                }, with: .color(f), lineWidth: 1)
        }
        switch s {
        case .garaje, .despacho, .jardin: break
        case .gimnasio, .enfermeria, .banco, .cafeteria, .oficina:
            for d in stride(from: 25.0, to: 100, by: 25) { raya((0, d), (w, d)) };
            for x in stride(from: 32.0, to: w, by: 32) { raya((x, 0), (x, 100)) }
        default: for d in stride(from: 14.0, to: 100, by: 14) { raya((0, d), (w, d)) }
        }
    }
    /// El resplandor de la lámpara en la pared, y la penumbra de los rincones.
    func resplandor(_ w: Double, _ h: Double, _ dentro: Path) {
        guard luz == .encendida else { return }
        let q = v.p(w * 0.5, 100, h * 0.86)
        c.fill(
            dentro,
            with: .radialGradient(
                Gradient(colors: [Color(0xfff6c4, 0xfff6c4).opacity(0.62), Color(0xfff0a8, 0xfff0a8).opacity(0)]), center: q,
                startRadius: 0, endRadius: w * 0.52))
    }

    /// Todo lo que no se mueve de cada una.
    func amueblar(_ s: Sala, _ w: Double, _ h: Double, noche: Bool, ahora: Date) {
        let p = pared(h)
        switch s {
        case .recepcion:
            p.corcho(w * 0.40, 44, 56, 34); p.reloj(w * 0.31, 74, 8, ahora); p.ventana(w * 0.70, 38, w * 0.22, 40, noche: noche)
            planta(w - 17, 72, 40); archivador(w * 0.52, 74, 2, 34); alfombra(w * 0.44, 10, w * 0.42, 34, 0xc0573f)
        case .biblioteca:
            estanteria(w * 0.46, 82, w * 0.27, 74, 2); estanteria(w * 0.74, 82, w * 0.22, 74, 7);
            p.ventana(w * 0.08, 40, w * 0.28, 38, noche: noche)
            sofa(w * 0.66, 28, 58, 0x3f7f78); planta(13, 80, 36)
        case .gimnasio:
            p.ventana(w * 0.05, 34, w * 0.40, 44, noche: noche); p.cartelito(w * 0.86, 42, 22, 32, 0x232a3d, 0xffd35c)
            cinta(w * 0.44, 66); pesas(w * 0.68, 78); banco(w * 0.66, 26); alfombra(w * 0.10, 8, w * 0.36, 36, 0x2f7f8f)
        case .enfermeria:
            p.ventana(w * 0.10, 38, w * 0.26, 38, noche: noche, persiana: true); p.cuadro(w * 0.68, 44, 26, 26, 0xffffff);
            p.cuadro(w * 0.68 + 10.5, 48, 5, 18, 0xc0392b, borde: false); p.cuadro(w * 0.68 + 4, 54.5, 18, 5, 0xc0392b, borde: false)
            camilla(w * 0.58, 58); planta(w - 13, 26, 28); archivador(8, 76, 1, 42)
        case .banco:
            p.cartelito(w * 0.12, 44, 54, 30, 0x5f3519, 0xf6efdc); cajaFuerte(w * 0.60, 66); monedas(w * 0.52, 44, 5);
            monedas(w * 0.565, 38, 3); planta(w - 15, 60, 36); lampara(w * s.silla.x, h - 2, 0x2f7f5f)
        case .despacho:
            p.pizarra(w * 0.50, 42, w * 0.34, 36); p.ventana(w * 0.07, 38, w * 0.30, 40, noche: noche, persiana: true);
            sofa(w * 0.58, 46, 66, 0x3b5a8f); planta(w - 13, 74, 42); caja(w * 0.62, 14, 0, 38, 18, 11, 0x96643a)
        case .garaje:
            p.herramientas(w * 0.40, 42); p.ventana(w * 0.05, 44, w * 0.22, 30, noche: noche); coche(w - 104, 34); cajas(6, 74, 5);
            rollo(w * 0.36, 60, 0, 8, 24, 0xc0452f)
        case .salon:
            p.cartelito(w * 0.44, 48, 34, 26, 0x5f3519, 0x8fc3d9); p.ventana(w * 0.72, 36, w * 0.21, 42, noche: noche);
            estanteria(8, 82, 34, 56, 3); sofa(w * 0.40, 56, 78, 0xa3516a); alfombra(w * 0.28, 12, w * 0.46, 38, 0xe0a33c);
            caja(w * 0.42, 24, 0, 40, 18, 10, 0x96643a); planta(w - 15, 60, 40)
        case .taller:
            p.herramientas(w * 0.42, 44); p.ventana(w * 0.07, 40, w * 0.24, 36, noche: noche); bancoDeTrabajo(w * 0.52, 66);
            telescopio(w - 24, 34); cajas(w * 0.46, 26, 2)
        case .noticias:
            p.cuadro(w * 0.42, 38, w * 0.40, 40, 0x2a3040); p.cuadro(w * 0.42 + 3, 41, w * 0.40 - 6, 34, 0x2f6fae, borde: false);
            p.cuadro(w * 0.42 + 3, 41, w * 0.40 - 6, 9, 0xc0392b, borde: false)
            for i in 0..<3 { rollo(w * 0.58 + Double(i) * 17, 52, 0, 7, 9 + Double(i % 2) * 4, 0xf3ead4) }; planta(w - 13, 64, 36);
            p.reloj(w * 0.24, 68, 9, ahora)
        case .oficina:
            p.ventana(w * 0.06, 38, w * 0.34, 40, noche: noche, persiana: true); p.corcho(w * 0.50, 44, 48, 32);
            archivador(w * 0.50, 76, 3, 40); planta(w - 13, 70, 42); escritorio(w * 0.62, 28, 56); pantalla(w * 0.66, 34, 26, viva: false)
        case .cafeteria:
            p.cuadro(w * 0.08, 44, 44, 32, 0x2f3a34);
            for i in 0..<4 {
                p.linea(
                    (w * 0.08 + 5, 100, 70 - Double(i) * 6.5), (w * 0.08 + 34 - Double(i % 2) * 9, 100, 70 - Double(i) * 6.5), 0xf6efdc, 1.3
                )
            }
            estanteria(w * 0.42, 84, 52, 60, 5); nevera(w * 0.42 + 58, 76); lampara(w * 0.30, h - 2); lampara(w * 0.62, h - 2)
        case .jardin:
            arbol(w * 0.74, 56, 74); arbol(w * 0.12, 74, 54, 0x3f7f5a); planta(w * 0.56, 24, 22, 0xc06a8c);
            planta(w * 0.90, 22, 20, 0xe0a33c)
        }
    }
    /// Lo que va por delante de quien trabaja: su mesa y su pantalla, de espaldas a la calle no, de lado: se le ve la cara.
    func delante(_ s: Sala, _ w: Double, trabaja: Bool) {
        let x = w * s.silla.x, d = s.silla.d - 27
        switch s {
        case .gimnasio, .garaje, .jardin, .salon: break
        case .cafeteria:
            barra(w * 0.06, d - 2, w * 0.48); cafetera(w * 0.10, d + 2, 30.2); rollo(w * 0.36, d + 6, 30.2, 5, 7, 0xf0bd3c);
            rollo(w * 0.43, d + 6, 30.2, 5, 5, 0xe9b08a)
        default:
            escritorio(x - 34, d, 68, 22, s == .despacho || s == .enfermeria ? 0xe9e4d6 : 0xb9824c)
            // De espaldas: se ve la tapa del portátil y, si trabaja, la luz que le da en la cara
            caja(x + 6, d + 7, 26, 20, 2, 13, trabaja ? 0x49546e : 0x39435a); punto(x + 16, d + 7, 32.5, 1.6, trabaja ? 0xffe08a : 0x6a7284)
            rollo(x - 25, d + 9, 26, 2.8, 5, 0xc0452f); caja(x - 15, d + 5, 26, 13, 9, 2.4, 0xfdfbf0)
        }
    }

    /// En la torre de Ciudad la pared es para leer: solo van los muebles bajos, de lado a lado, y quien esté allí.
    func deFrente(_ s: Sala, _ w: Double) {
        let der = w - 18
        switch s {
        case .oficina:
            archivador(14, 70, 3, 38); escritorio(w * 0.42, 34, 66); pantalla(w * 0.42 + 8, 42, 26, 26, 16); silla(w * 0.42 + 84, 30);
            planta(der, 50, 44)
        case .despacho:
            mesa(w * 0.14, 40, w * 0.40); for i in 0..<3 { silla(w * 0.14 + 22 + Double(i) * w * 0.13, 20, 0x3b5a8f) };
            pantalla(w * 0.62, 60, 0, 40, 34); planta(der, 60, 46)
        case .biblioteca:
            estanteria(12, 72, w * 0.26, 52, 2); sofa(w * 0.38, 30, 80, 0x3f7f78); caja(w * 0.70, 26, 0, 34, 18, 10, 0x96643a);
            rollo(w * 0.70 + 9, 34, 10, 3, 5, 0xc0452f); planta(der, 60, 40)
        case .recepcion:
            barra(w * 0.10, 40, w * 0.36, 0x96643a); punto(w * 0.16, 44, 34, 3.4, 0xf0bd3c, borde: true); sofa(w * 0.58, 40, 72, 0xb0573f);
            planta(der, 50, 42)
        case .garaje: cajas(14, 40, 7); cajas(w * 0.34, 54, 5, 2); coche(w - 118, 30)
        case .gimnasio: cinta(16, 46); pesas(w * 0.36, 58); banco(w * 0.66, 26); planta(der, 70, 38)
        case .banco:
            cajaFuerte(16, 50); monedas(72, 40, 6); monedas(84, 34, 4); monedas(94, 44, 2); escritorio(w * 0.46, 34, 64);
            planta(der, 54, 42)
        case .taller: bancoDeTrabajo(18, 52); cajas(w * 0.42, 40, 4); telescopio(w * 0.72, 30); planta(der, 70, 36)
        case .salon:
            sofa(20, 46, 82, 0xa3516a); caja(w * 0.42, 24, 0, 42, 18, 10, 0x96643a); estanteria(w * 0.60, 74, 58, 48, 4);
            planta(der, 50, 42)
        case .noticias:
            quiosco(24, 40); silla(116, 40, 0xc0452f); mesa(w * 0.40, 46, 90); caja(w * 0.40 + 10, 50, 25, 24, 12, 5, 0xfdfbf0);
            caja(w * 0.40 + 42, 50, 25, 26, 12, 9, 0xfdfbf0); estanteria(w * 0.66, 76, 84, 46, 1); planta(der, 50, 42)
        case .cafeteria:
            barra(16, 46, w * 0.42); cafetera(26, 50, 30.2); rollo(66, 52, 30.2, 5, 8, 0xf0bd3c); velador(w * 0.60, 34);
            velador(w * 0.78, 48); planta(der, 60, 40)
        case .enfermeria: camilla(18, 44); archivador(w * 0.50, 66, 2, 36); planta(der, 50, 38)
        case .jardin: arbol(30, 50, 56); planta(w * 0.5, 40, 30); arbol(der - 10, 50, 48)
        }
    }
}

// paletas.swift — las letras de un panel de aeropuerto: cada una en su paleta partida por la mitad, que gira hasta dar con la suya.
import SwiftUI

/// Una línea de letras. Solo se mueve cuando cambia lo que dice; el resto del tiempo es un dibujo quieto.
struct Paletas: View {
    @Environment(\.accessibilityReduceMotion) var quieto
    let texto: String
    /// Cuántas paletas tiene; las que sobran se quedan vacías y lo que no cabe no se ve.
    var n: Int?
    var alto: CGFloat = 26
    var color = Color(0xf4f1e6, 0xf4f1e6)
    /// Lo que tarda en empezar a girar, para que la fila entre de izquierda a derecha.
    var espera = 0.0
    @State private var desde: Date?

    static let abecedario = Array("ABCDEFGHIJKLMNÑOPQRSTUVWXYZ0123456789:")
    static func ancho(_ alto: CGFloat) -> CGFloat { (alto * 0.64).rounded() }
    static func cuantas(_ w: CGFloat, _ alto: CGFloat) -> Int { max(1, Int((w + 1.5) / (ancho(alto) + 1.5))) }
    static func medida(_ n: Int, _ alto: CGFloat) -> CGFloat { CGFloat(n) * (ancho(alto) + 1.5) - 1.5 }

    var body: some View {
        let l = Array(texto.uppercased()), n = n ?? l.count
        EnMarcha(cuadros: 24, parado: desde == nil) { ya in
            Canvas { c, s in
                let w = Self.ancho(alto), pasa = desde.map { ya.timeIntervalSince($0) }
                for i in 0..<n {
                    let r = CGRect(x: CGFloat(i) * (w + 1.5), y: 0, width: w, height: alto), suya = i < l.count ? l[i] : " "
                    var letra = suya, medio = false
                    if let pasa {
                        // Cada paleta para cuando le toca: más tarde cuanto más a la derecha
                        let fin = espera + 0.25 + Double(i) * 0.022 + Double((i * 7) % 5) * 0.05
                        if pasa < espera {
                            letra = " "
                        } else if pasa < fin {
                            let k = Int(pasa * 18) + i * 5
                            letra = suya == " " && i >= l.count ? " " : Self.abecedario[k % Self.abecedario.count]; medio = k % 2 == 0
                        }
                    }
                    pinta(c, r, letra, medio)
                }
            }
        }
        .frame(width: Self.medida(n, alto), height: alto)
        .onAppear { gira() }.onChange(of: texto) { gira() }
        .accessibilityElement(children: .ignore).accessibilityLabel(texto)
    }
    /// En las fotos no giran.
    nonisolated(unsafe) static var paradas = false
    private func gira() {
        guard !quieto, !Self.paradas else { return }
        desde = .now
        let fin = espera + 0.7 + Double(n ?? texto.count) * 0.022
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(fin)); desde = nil
        }
    }
    private func pinta(_ c: GraphicsContext, _ r: CGRect, _ letra: Character, _ medio: Bool) {
        let g = max(1, alto / 42), p = Path(roundedRect: r, cornerRadius: 2 * g)  // en grande (el modo mesa), todo a escala
        c.fill(
            p,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color(0x2b2c31, 0x2b2c31), location: 0), .init(color: Color(0x222327, 0x222327), location: 0.49),
                    .init(color: Color(0x1b1c20, 0x1b1c20), location: 0.5), .init(color: Color(0x232429, 0x232429), location: 1),
                ]), startPoint: CGPoint(x: r.minX, y: r.minY), endPoint: CGPoint(x: r.minX, y: r.maxY)))
        if letra != " " {
            let t = c.resolve(
                Text(String(letra)).font(.custom("HelveticaNeue-CondensedBold", fixedSize: alto * 0.78)).foregroundStyle(color))
            var d = c; d.clip(to: p); if medio { d.opacity = 0.55 }
            d.draw(t, at: CGPoint(x: r.midX, y: r.midY + alto * 0.01), anchor: .center)
        }
        // La juntura y sus dos bisagras
        c.fill(Path(CGRect(x: r.minX, y: r.midY - 0.5 * g, width: r.width, height: 1.1 * g)), with: .color(.black.opacity(0.75)))
        if medio { c.fill(Path(CGRect(x: r.minX, y: r.midY, width: r.width, height: r.height * 0.28)), with: .color(.black.opacity(0.35))) }
        for x in [r.minX, r.maxX - 1.6 * g] {
            c.fill(Path(CGRect(x: x, y: r.midY - 2 * g, width: 1.6 * g, height: 4 * g)), with: .color(Color(0x5a5b60, 0x5a5b60)))
        }
    }
}

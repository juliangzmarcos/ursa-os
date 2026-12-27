// deriva.swift — lo que se mueve despacio sin cambiar de forma (una nube, un tren, una foto que se acerca) lo lleva la tarjeta gráfica con Core
// Animation (26 dic 2026). SwiftUI vuelve a dibujar la ventana en cada cuadro, y el modo mesa se deja puesto horas: así va más suave y no gasta.
import SwiftUI

/// Unas capas con su animación puesta (`lleva`). Se montan al saber lo que mide, y otra vez si cambia la medida o la clave.
struct Deriva: View {
    let clave: String
    let monta: (CGSize) -> [CALayer]
    var body: some View {
        Group {
            if Paletas.paradas {  // en una foto, cada capa donde la deja quien la monta
                GeometryReader { g in if let i = Self.foto(monta(g.size), g.size) { Image(decorative: i, scale: 2) } }
            } else {
                Capas(clave: clave, monta: monta)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
    private static func foto(_ l: [CALayer], _ s: CGSize) -> CGImage? {
        CGImage.pintada(s) { c in
            c.translateBy(x: 0, y: s.height); c.scaleBy(x: 1, y: -1)
            let caja = CALayer(); caja.frame = CGRect(origin: .zero, size: s); caja.isGeometryFlipped = true; caja.sublayers = l;
            caja.render(in: c)
        }
    }

    private struct Capas: Puente {
        @Environment(\.seVe) var seVe
        @Environment(\.accessibilityReduceMotion) var quieto
        let clave: String, monta: (CGSize) -> [CALayer]
        func hazla() -> CajaDeCapas { CajaDeCapas() }
        func ponla(_ v: CajaDeCapas) {
            v.monta = monta; if v.clave != clave { v.clave = clave; v.rehaz() }
            v.anda(seVe && !quieto)
        }
    }
}

// Una vista de las de antes dentro de SwiftUI, igual en el Mac que en el iPhone
#if os(macOS)
    typealias VistaDelSistema = NSView
    protocol Puente: NSViewRepresentable { associatedtype V: NSView; func hazla() -> V; func ponla(_ v: V) }
    extension Puente {
        func makeNSView(context: Context) -> V { hazla() }
        func updateNSView(_ v: V, context: Context) { ponla(v) }
    }
#else
    typealias VistaDelSistema = UIView
    protocol Puente: UIViewRepresentable { associatedtype V: UIView; func hazla() -> V; func ponla(_ v: V) }
    extension Puente {
        func makeUIView(context: Context) -> V { hazla() }
        func updateUIView(_ v: V, context: Context) { ponla(v) }
    }
#endif

/// Donde viven las capas: con el origen arriba, sorda al ratón, y con un reloj que se para cuando nadie mira.
class CajaDeCapas: VistaDelSistema {
    let caja = CALayer()
    var clave = "", monta: ((CGSize) -> [CALayer])?
    private var medida = CGSize.zero
    override init(frame: CGRect) {
        super.init(frame: frame); caja.masksToBounds = true
        #if os(macOS)
            wantsLayer = true; caja.isGeometryFlipped = true; layer?.addSublayer(caja)
        #else
            isUserInteractionEnabled = false; layer.addSublayer(caja)
        #endif
    }
    required init?(coder: NSCoder) { nil }
    #if os(macOS)
        override func hitTest(_ p: NSPoint) -> NSView? { nil }
        override func layout() { super.layout(); mide() }
    #else
        override func layoutSubviews() { super.layoutSubviews(); mide() }
    #endif
    private func mide() {
        guard bounds.size != medida else { return }
        medida = bounds.size; sinMoverse { caja.frame = bounds }; rehaz()
    }
    func rehaz() { if medida.width > 1, medida.height > 1 { sinMoverse { caja.sublayers = monta?(medida) } } }
    /// Al pararse se queda donde iba, y desde ahí sigue.
    func anda(_ si: Bool) {
        guard (caja.speed != 0) != si else { return }
        if si {
            let t = caja.timeOffset; caja.speed = 1; caja.timeOffset = 0; caja.beginTime = 0;
            caja.beginTime = caja.convertTime(CACurrentMediaTime(), from: nil) - t
        } else {
            let t = caja.convertTime(CACurrentMediaTime(), from: nil); caja.speed = 0; caja.timeOffset = t
        }
    }
    func sinMoverse(_ f: () -> Void) { CATransaction.begin(); CATransaction.setDisableActions(true); f(); CATransaction.commit() }
}

extension CALayer {
    convenience init(_ im: CGImage?, _ r: CGRect) { self.init(); contents = im; frame = r; contentsScale = 2 }
    convenience init(_ color: UInt32, _ r: CGRect, _ radio: CGFloat = 0) {
        self.init(); backgroundColor = Pigmento(color).cg(); frame = r; cornerRadius = radio
    }
    /// Pasa por esos valores sin fin. `desde`, de 0 a 1: por dónde va al empezar, y donde se queda si no hay movimiento. `tiempos`: en qué
    /// momento toca cada uno.
    func lleva(
        _ que: String, _ valores: [Any], _ dura: Double, desde: Double = 0, tiempos: [Double]? = nil, aSaltos: Bool = false,
        cuadros: Float = 30
    ) {
        let t = tiempos ?? valores.indices.map { Double($0) / Double(max(1, valores.count - 1)) },
            i = max(0, (t.lastIndex { $0 <= desde }) ?? 0)
        let f = i + 1 < t.count && !aSaltos ? (desde - t[i]) / max(1e-9, t[i + 1] - t[i]) : 0, a = valores[i],
            b = valores[min(i + 1, valores.count - 1)]
        func entre(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * f }
        if let a = a as? CGPoint, let b = b as? CGPoint {
            let p = CGPoint(x: entre(a.x, b.x), y: entre(a.y, b.y))
            #if os(macOS)
                setValue(NSValue(point: p), forKeyPath: que)
            #else
                setValue(NSValue(cgPoint: p), forKeyPath: que)
            #endif
        } else if let a = (a as? NSNumber)?.doubleValue, let b = (b as? NSNumber)?.doubleValue {
            setValue(entre(a, b), forKeyPath: que)
        }
        let k = CAKeyframeAnimation(keyPath: que)
        k.values = valores; k.keyTimes = tiempos?.map { NSNumber(value: $0) }; k.duration = dura; k.timeOffset = desde * dura;
        k.repeatCount = .infinity
        k.calculationMode = aSaltos ? .discrete : .linear; k.isRemovedOnCompletion = false
        k.preferredFrameRateRange = CAFrameRateRange(minimum: min(8, cuadros), maximum: cuadros * 2, preferred: cuadros);
        add(k, forKey: que)
    }
}

extension CGImage {
    /// Un dibujo hecho una vez, con el origen abajo como en Core Graphics.
    static func pintada(_ s: CGSize, escala: CGFloat = 2, _ pinta: (CGContext) -> Void) -> CGImage? {
        guard s.width >= 1, s.height >= 1, let r = CGColorSpace(name: CGColorSpace.sRGB),
            let c = CGContext(
                data: nil, width: Int(s.width * escala), height: Int(s.height * escala), bitsPerComponent: 8, bytesPerRow: 0, space: r,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        c.scaleBy(x: escala, y: escala); pinta(c); return c.makeImage()
    }
    /// Una vista de SwiftUI, hecha dibujo para que la mueva la tarjeta gráfica.
    @MainActor static func de(_ v: some View, escala: CGFloat = 2) -> CGImage? {
        let r = ImageRenderer(content: v); r.scale = escala; return r.cgImage
    }
}

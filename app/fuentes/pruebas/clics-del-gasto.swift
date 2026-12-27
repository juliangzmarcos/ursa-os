// clics-del-gasto.swift — que no gaste cuando nadie la mira: con la ventana tapada, cada parte de cada mundo casi no usa el procesador.
// Nació el 25 dic: con otra ventana encima, un oso animado de «Hoy» tenía ocupado uno entero. También salta si algo se recoloca sin parar.
import SwiftUI

extension Clics {
    /// Los segundos de procesador que lleva gastados esta prueba.
    private static func gastado() -> Double {
        var r = rusage(); getrusage(RUSAGE_SELF, &r)
        return Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6
    }
    /// Como en la app de verdad, con el bucle de siempre. Con el de «espera», macOS recoloca la ventana sin parar y salía un 100 % que no era (26 dic).
    private static func corre(_ s: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + s) {
            NSApp.stop(nil)  // no para hasta que llega algo: se le manda un aviso vacío
            NSApp.postEvent(
                NSEvent.otherEvent(
                    with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, subtype: 0,
                    data1: 0,
                    data2: 0)!, atStart: true)
        }
        NSApp.run()
    }
    private static func gasto(_ s: Double) -> Int {
        let antes = gastado(), desde = Date(); corre(s)
        return Int((gastado() - antes) / Date().timeIntervalSince(desde) * 100)
    }
    /// Lo que gasta una vez asentado: la primera vez pinta el paisaje, y con el Mac ocupado eso tarda más. Lo que gasta siempre de más no baja nunca.
    private static func asentado(_ tope: Int, _ s: Double = 1) -> Int {
        var menos = gasto(s)
        for _ in 0..<15 where menos >= tope { menos = min(menos, gasto(s)) }
        return menos
    }
    static func conGasto(_ m: Modelo) {
        let v = deVerdad(m), de = m.estilo; m.ventanita = nil; v.setContentSize(CGSize(width: 1180, height: 860))
        let sitios =
            Estilo.Tema.allCases.map { ($0, Modelo.Seccion.hoy) }
            + Modelo.Seccion.allCases.filter { $0 != .hoy }.map { (Estilo.Tema.bosque, $0) } + [(.ciudad, .oficina), (.consola, .claude)]
        for (t, s) in sitios {
            m.seccion = s == .plazos ? .semana : .plazos; if m.estilo.tema != t { m.ponerEstilo(Estilo(t)) }
            espera(0.4); m.seccion = s; espera(1.2)  // siempre se entra de nuevas, desde otra parte
            let g = asentado(30, 1.2)
            if CommandLine.arguments.contains("--cuanto") { print("\(g) % · \(t.rawValue), \(s.rawValue)") }
            igual(g < 30, true, "\(t.rawValue), \(s.rawValue): tapada, no gasta (\(g) %)")
        }
        seParaTapado()
        m.ponerEstilo(de); v.orderOut(nil)
    }
    /// Lo que se mueve se para al taparlo y sigue al volver. Contando dibujos: el procesador depende de la hora (de noche el oso está en su cabaña).
    private static func seParaTapado() {
        final class Cuenta { var n = 0 }
        let c = Cuenta(),
            h = Hueco(contentRect: NSRect(x: -4000, y: 0, width: 90, height: 90), styleMask: [.titled], backing: .buffered, defer: false)
        h.isReleasedWhenClosed = false; h.alphaValue = 0; h.ignoresMouseEvents = true; h.aLaVista = true
        h.contentView = NSHostingView(
            rootView: EnMarcha(cuadros: 20) { d in
                Text(verbatim: "\(d.timeIntervalSinceReferenceDate)").onChange(of: d) { c.n += 1 }
            }.modifier(MiraSiSeVe()))
        h.orderBack(nil); corre(1.5)
        func veces() -> Int { corre(0.5); c.n = 0; corre(1); return c.n }
        let antes = veces(); h.aLaVista = false; let tapada = veces(); h.aLaVista = true; let luego = veces(); h.orderOut(nil)
        igual(
            [antes > 4, tapada < 2, luego > 4], [true, true, true],
            "lo que se mueve se para al taparlo y sigue al volver (\(antes), \(tapada) y \(luego) dibujos en un segundo)")
    }
    /// UrsaOS … --pruebas-clics --con-vista: lo que gasta cada página de cada mundo a la vista. Solo lo cuenta: con la ventana delante de todo, casi
    /// transparente, porque a una que no se ve de verdad macOS le mueve las cosas sin freno y la medida no vale.
    static func conVista(_ m: Modelo) {
        guard let v = deVerdad(m) as? Hueco else { return }
        let de = m.estilo; m.ventanita = nil; v.setContentSize(CGSize(width: 1320, height: 860));
        v.setFrameOrigin(NSScreen.main?.frame.origin ?? .zero)
        v.alphaValue = 0.004; v.orderFrontRegardless(); v.aLaVista = true
        for t in mundos {
            m.ponerEstilo(Estilo(t)); var l: [String] = []
            for s in [Modelo.Seccion.hoy, .semana, .oficina] {
                m.seccion = s; espera(0.6); corre(1.6); l.append("\(s.rawValue) \((0..<3).map { _ in gasto(1) }.min() ?? 0) %")
            }
            print("a la vista: \(t.rawValue) · " + l.joined(separator: " · "))
        }
        m.ponerEstilo(de); v.orderOut(nil)
    }
    /// Lo que está moviendo la tarjeta gráfica (deriva.swift): dónde va cada capa en este instante.
    private static func capas(_ v: NSView) -> [CajaDeCapas] { (v as? CajaDeCapas).map { [$0] } ?? v.subviews.flatMap(capas) }
    private static func pose(_ l: CALayer) -> [Double] {
        (l.sublayers ?? []).flatMap { x -> [Double] in
            let p = x.presentation() ?? x; return [p.position.x, p.position.y, p.transform.m11, Double(p.opacity)]
        }
    }
    /// El modo mesa se deja puesto horas: a la vista, que se mueva y gaste poco; tapado, nada de nada.
    static func conMesa(_ m: Modelo) {
        guard let v = deVerdad(m) as? Hueco else { return }
        let de = m.estilo, a = CommandLine.arguments; m.ventanita = nil; v.setContentSize(CGSize(width: 1512, height: 945))
        if a.contains("--con-pantalla") {
            v.setFrameOrigin(NSScreen.main?.frame.origin ?? .zero); v.alphaValue = 0.004; v.orderFrontRegardless()
        }
        m.mesa = true
        for t in mundos {
            v.aLaVista = true; m.ponerEstilo(Estilo(t)); espera(1); corre(2)
            let si = a.contains("--cuanto") ? (0..<4).map { _ in gasto(1) }.min() ?? 0 : asentado(60)
            func poses() -> [Double] { capas(v.contentView!).flatMap { pose($0.caja) } }
            let p1 = poses(); corre(0.5); let p2 = poses()
            if let i = a.firstIndex(of: "--capas"), i + 1 < a.count {  // para mirarlas: las fotos de siempre no las sacan
                for (n, c) in capas(v.contentView!).enumerated() {
                    let im = CGImage.pintada(c.bounds.size, escala: 1) { x in
                        x.setFillColor(CGColor(gray: 0.35, alpha: 1)); x.fill(c.bounds); x.translateBy(x: 0, y: c.bounds.height);
                        x.scaleBy(x: 1, y: -1); (c.caja.presentation() ?? c.caja).render(in: x)
                    }
                    if let im, let d = NSBitmapImageRep(cgImage: im).representation(using: .png, properties: [:]) {
                        try? d.write(to: URL(fileURLWithPath: "\(a[i + 1])/\(t.rawValue)-\(n).png"))
                    }
                }
            }
            v.aLaVista = false; corre(0.6); let no = asentado(20), p3 = poses(); corre(0.5); let p4 = poses()
            v.aLaVista = true; corre(0.5); let p5 = poses()
            if a.contains("--cuanto") { print("modo mesa: \(si) % a la vista, \(no) % tapado, \(p1.count / 4) capas · \(t.rawValue)") }
            igual([si < 60, no < 20], [true, true], "\(t.rawValue): el modo mesa gasta poco (\(si) % a la vista, \(no) % tapado)")
            if !p1.isEmpty {
                igual(
                    [p1 != p2, p3 == p4, p4 != p5], [true, true, true],
                    "\(t.rawValue): se mueve a la vista, se para tapado y sigue al volver")
            }
            if t == .carrete || t == .ciudad { igual(p1.isEmpty, false, "\(t.rawValue): hay algo que mover") }
        }
        // Y se sale: con el botón, con la tecla Esc, o empezando un rato
        m.mesa = false; m.reloj = nil; v.aLaVista = true; espera(0.4)
        func abre() -> Bool { m.abrirMesa(); return hasta(3) { m.mesa && hay(v, "Salir (esc)") } }
        igual(abre(), true, "el modo mesa se abre"); espera(0.5); pulsa(v, "Salir (esc)")
        igual(hasta(3) { !m.mesa && !hay(v, "Salir (esc)") }, true, "y se sale con su botón")
        igual(abre(), true, "otra vez"); espera(0.5)
        let esc = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: v.windowNumber, context: nil,
            characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53)
        if let esc { _ = v.performKeyEquivalent(with: esc) }
        igual(hasta(3) { !m.mesa }, true, "y con la tecla Esc")
        igual(abre(), true, "y otra"); espera(0.5); pulsa(v, "Empezar un rato")
        igual(hasta(3) { !m.mesa && m.rincon }, true, "empezar un rato lleva al rincón"); m.rincon = false
        m.mesa = false; m.ponerEstilo(de); v.orderOut(nil)
    }
}

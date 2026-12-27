// clics-de-los-mundos.swift — en los siete mundos: que el menú quepa y abra lo suyo, que la página se pueda pulsar y que aguante al estirar la ventana.
import SwiftUI

extension Clics {
    /// Con «--mundos Bosque,Papel», solo esos: así las tandas largas se reparten y van a la vez.
    static var mundos: [Estilo.Tema] {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--mundos"), i + 1 < a.count else { return Estilo.Tema.allCases }
        let l = a[i + 1].split(separator: ",").map { Texto.sinTildes($0.lowercased()) }
        return Estilo.Tema.allCases.filter { l.contains(Texto.sinTildes($0.rawValue.lowercased())) }
    }
    /// Los estilos y los colores, pulsados en Ajustes: se guardan, los coge toda la app y ninguna pantalla se queda sin botones.
    static func conEstilos(_ m: Modelo, _ v: NSWindow) {
        let w = Hueco(contentRect: NSRect(x: -4000, y: 0, width: 620, height: 460), styleMask: [.titled], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false; w.alphaValue = 0; w.ignoresMouseEvents = true
        w.contentView = NSHostingView(rootView: ElegirEstilo().environment(m).padding()); w.orderBack(nil); espera(0.5)
        func guardado() -> String { (try? String(contentsOfFile: Rutas.estilo, encoding: .utf8)) ?? "" }
        for t in mundos.reversed() {
            pulsa(w, "Mundo \(t.rawValue)")
            igual([m.estilo.tema, Estilo.yo.tema], [t, t], "estilo \(t.rawValue): lo coge toda la app")
            igual(guardado().contains(t.rawValue), true, "estilo \(t.rawValue): se guarda")
            for c in t.ficha.variantes {
                pulsa(w, "Variante \(c.nombre)");
                igual([m.estilo.variante == c, guardado().contains(c.nombre)], [true, true], "\(t.rawValue) \(c.nombre)")
            }
            for s in Modelo.Seccion.allCases {
                m.seccion = s; espera(0.4)
                igual(botones(v).count > (s == .oficina && m.mesas.isEmpty ? 1 : 2), true, "\(t.rawValue), \(s.rawValue): hay botones")
                foto(v, "\(t)-\(s)")
            }
        }
    }
    /// Lo que se ve del menú, para compararlo consigo mismo.
    static func retrato(_ v: NSWindow) -> Data? {
        let l = menu(v).values
        guard let x = v.contentView, let a = l.first, let b = x.bitmapImageRepForCachingDisplay(in: x.bounds) else { return nil }
        x.cacheDisplay(in: x.bounds, to: b)
        let u = l.reduce(a) { $0.union($1) }, r = x.convert(v.convertFromScreen(u), from: nil), e = CGFloat(b.pixelsWide) / x.bounds.width
        let arriba = x.isFlipped ? r.minY : x.bounds.height - r.maxY
        return b.cgImage?.cropping(to: CGRect(x: r.minX * e, y: arriba * e, width: r.width * e, height: r.height * e)).map {
            NSBitmapImageRep(cgImage: $0)
        }?.representation(using: .png, properties: [:])
    }
    /// Se desliza lo de la derecha, se va y vuelve el foco, se releen los datos: el menú sigue igual (los iconos se borraban, 24 dic).
    static func quieto(_ m: Modelo, _ v: NSWindow) {
        func ruedas(_ x: NSView) -> [NSScrollView] { ((x as? NSScrollView).map { [$0] } ?? []) + x.subviews.flatMap(ruedas) }
        func avisa(_ ns: [NSNotification.Name]) {
            for n in ns { NotificationCenter.default.post(name: n, object: n.rawValue.hasPrefix("NSWindow") ? v : NSApp) }; espera(0.3)
        }
        m.seccion = .hoy; v.setContentSize(NSSize(width: 1100, height: 720)); espera(0.6)
        guard let r = ruedas(v.contentView!).max(by: { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) }),
            var antes = retrato(v)
        else { igual("nada", "el menú", "el menú"); return }
        // El fondo tarda un poco en pintarse al tamaño nuevo: hasta que se quede quieto
        _ = hasta(5) {
            espera(0.3); let x = retrato(v) ?? antes; defer { antes = x }; return x == antes
        }
        for k in 0..<24 {
            r.contentView.scroll(to: NSPoint(x: 0, y: CGFloat(k % 12) * 70)); r.reflectScrolledClipView(r.contentView); espera(0.02)
        }
        let luego = retrato(v)
        if let d = ProcessInfo.processInfo.environment["URSA_CLICS_FOTOS"], luego != antes {
            try? antes.write(to: URL(fileURLWithPath: d + "/menu-antes.png"));
            try? luego?.write(to: URL(fileURLWithPath: d + "/menu-luego.png"))
        }
        igual(luego == antes, true, "el menú: al deslizar, sigue igual"); foto(v, "deslizado")
        avisa([NSWindow.didResignKeyNotification, NSWindow.didResignMainNotification, NSApplication.didResignActiveNotification]); m.leer();
        m.ahora = Date(); espera(0.3)
        avisa([NSWindow.didBecomeKeyNotification, NSWindow.didBecomeMainNotification, NSApplication.didBecomeActiveNotification])
        igual(menu(v).count, Modelo.Seccion.suyas.count, "el menú: y al volver a la ventana, están todas")
        v.setContentSize(NSSize(width: 1180, height: 2300)); espera(0.4)
    }
    /// El menú de cada mundo, pulsando con el ratón cada puerta, en la ventana de siempre y en la más pequeña: todas caben y todas abren lo suyo.
    static func conLado(_ m: Modelo) {
        let v = deVerdad(m)
        for t in mundos.reversed() {
            m.estilo = Estilo(t)
            for (an, al) in [(1180, 860), (640, 480)] {
                v.setContentSize(NSSize(width: an, height: al)); espera(0.5); print("· \(t.rawValue) \(an)×\(al)"); fflush(stdout)
                let dentro = v.convertToScreen(v.contentView!.frame).insetBy(dx: -1, dy: -1), l = menu(v)
                igual(
                    Modelo.Seccion.suyas.filter { !(l[$0.rawValue].map(dentro.contains) ?? false) }.map(\.rawValue), [],
                    "\(t.rawValue), \(an)×\(al): caben todas las puertas");
                foto(v, "menu-\(t)-\(an)")
                var malas: [String] = []
                for s in Modelo.Seccion.suyas.reversed() {
                    if let r = menu(v)[s.rawValue] { clic(v, r) }; if m.seccion != s { malas.append(s.rawValue) }
                }
                igual(malas, [], "\(t.rawValue), \(an)×\(al): cada puerta abre lo suyo")
                // Y lo de dentro de la página, que con algo invisible delante se queda sordo (25 dic: la foto del cristal de Bosque)
                m.seccion = .plazos; espera(0.3); var sordos: [String] = []
                for f in ["Uni", "Lo demás", "Todo"] {
                    if let b = botones(v).first(where: { $0.nombre == f }) { clic(v, b.sitio) }
                    if UserDefaults.standard.string(forKey: "quePlazos") != f { sordos.append(f) }
                }
                igual(sordos, [], "\(t.rawValue), \(an)×\(al): se puede pulsar dentro de la página")
            }
        }
    }
    /// Lo mismo, estirando la ventana poco a poco, con cada mundo y con lo que se pone encima.
    static func conAnchos(_ m: Modelo) {
        let v = deVerdad(m)
        let empieza = Date()
        func di(_ s: String) { print(String(format: "· %.1f s · ", Date().timeIntervalSince(empieza)) + s); fflush(stdout) }
        for t in mundos.reversed() {
            m.estilo = Estilo(t); m.seccion = .hoy; espera(0.3); di("\(t.rawValue)")
            for an in stride(from: 640, through: 1360, by: 45) { v.setContentSize(NSSize(width: an, height: 700)); espera(0.03) }
            igual(Int(v.contentView!.bounds.width), 1360, "\(t.rawValue): la ventana mide lo que se le pide")
        }
        for (s, a) in [(Modelo.Seccion.hoy, nil), (.uni, m.dia.asignaturas.first?.id), (.oficina, nil), (.semana, nil)]
            as [(Modelo.Seccion, String?)]
        {
            m.seccion = s; m.asignatura = a; di("\(s.rawValue) \(a ?? "")"); v.setContentSize(NSSize(width: 1040, height: 780)); espera(0.4)
            for x in stride(from: 1040, through: 640, by: -31) { v.setContentSize(NSSize(width: x, height: 600)); espera(0.04) }
            igual(v.contentView!.bounds.width < 680, true, "\(s.rawValue): cabe en una ventana pequeña")
        }
        m.asignatura = nil; m.seccion = .hoy; v.setContentSize(NSSize(width: 1040, height: 780)); espera(0.4)
        for (n, k) in [
            ("rincón", \Modelo.rincon), ("cuatri", \.verCuatri), ("cierre", \.cerrando), ("estrellas", \.verCielo),
            ("buscador", \.buscando), ("modo mesa", \.mesa),
        ] as [(String, ReferenceWritableKeyPath<Modelo, Bool>)] {
            di(n)
            for _ in 0..<2 { m[keyPath: k] = true; espera(0.5); m[keyPath: k] = false; espera(0.4) }
            igual(menu(v).count, Modelo.Seccion.suyas.count, "\(n): se quita y todo sigue en su sitio")
        }
    }
}

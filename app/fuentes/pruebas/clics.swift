// clics.swift — UrsaOS --pruebas-clics: abre cada parte en una ventana que no se ve y pulsa con el ratón (de mentira) lo que hay.
// Nació el 24 dic: el panel de la izquierda salía perfecto en las fotos y no dejaba pulsar. Solo en una copia (bundle id de prueba).
// Aquí, las manos (buscar un botón, pulsar, arrastrar, esperar) y qué tanda toca. Todas a la vez: python3 pruebas/todo.py
import SwiftUI

@MainActor enum Clics {
    /// Siempre activa para SwiftUI, aunque no lo esté: si no, el primer clic solo la despertaría.
    final class Hueco: NSWindow {
        override var isKeyWindow: Bool { true }
        override var isMainWindow: Bool { true }
        override var canBecomeKey: Bool { true }
        /// Transparente y con la pantalla encendida, macOS la da por vista y sus animaciones giran sin freno. Aquí manda la prueba
        var aLaVista = false {
            didSet { NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: self) }
        }
        override var occlusionState: NSWindow.OcclusionState { aLaVista ? .visible : [] }
        override func constrainFrameRect(_ r: NSRect, to s: NSScreen?) -> NSRect { r }  // fuera de la pantalla se queda
    }
    static var bien = 0, mal = 0
    /// Sin esto SwiftUI no dice qué botones hay: es lo que hace un lector de pantalla al llegar.
    static func conNombres() {
        NSApp.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface")
    }
    static func igual<T: Equatable>(_ a: T, _ b: T, _ que: String) {
        if a == b { bien += 1 } else { mal += 1; print("✗ \(que): \(a) ≠ \(b)") }
    }
    static func espera(_ s: Double) {
        let fin = Date().addingTimeInterval(s)
        while Date() < fin {
            if let e = NSApp.nextEvent(matching: .any, until: Date().addingTimeInterval(0.02), inMode: .default, dequeue: true) {
                NSApp.sendEvent(e)
            }
        }
    }
    /// Todo lo que un lector de pantalla puede encontrar: qué es, cómo se llama y dónde está.
    static func cosas(_ x: Any, _ n: Int = 0) -> [(rol: String, nombre: String, sitio: CGRect, vale: Bool)] {
        guard n < 60, let e = x as? NSObject else { return [] }
        // Las piezas de SwiftUI contestan a lo mismo que NSAccessibilityProtocol, pero no dicen que lo son
        func lee(_ k: String) -> Any? { e.responds(to: Selector((k))) ? e.value(forKey: k) : nil }
        let r = lee("accessibilityRole") as? String ?? "",
            t =
                [lee("accessibilityLabel"), lee("accessibilityTitle"), lee("accessibilityValue")].compactMap { $0 as? String }.first {
                    !$0.isEmpty
                } ?? ""
        return [(r, t, (lee("accessibilityFrame") as? NSValue)?.rectValue ?? .zero, lee("isAccessibilityEnabled") as? Bool ?? true)]
            + (r == "AXScrollBar" ? [] : lee("accessibilityChildren") as? [Any] ?? []).flatMap { cosas($0, n + 1) }
    }
    static func botones(_ v: NSWindow) -> [(rol: String, nombre: String, sitio: CGRect, vale: Bool)] {
        cosas(v.contentView!).filter {
            ["AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton", "AXSlider"].contains($0.rol)
        }
    }
    /// Las puertas del menú que hay en la ventana, por su nombre.
    static func menu(_ v: NSWindow) -> [String: CGRect] {
        Dictionary(
            botones(v).filter { $0.nombre.hasPrefix("Ir a ") && $0.vale && $0.sitio.width > 8 }.map {
                (String($0.nombre.dropFirst(5).split(separator: ",")[0]), $0.sitio)
            }, uniquingKeysWith: { a, _ in a })
    }
    static func clic(_ v: NSWindow, _ s: CGRect) {
        let p = v.convertPoint(fromScreen: CGPoint(x: s.midX, y: s.midY))
        for k in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            NSApp.postEvent(
                NSEvent.mouseEvent(
                    with: k, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: v.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!, atStart: false)
        }
        espera(0.35)
    }
    /// Coger algo y soltarlo en otro sitio.
    static func arrastra(_ v: NSWindow, _ s: CGRect, _ dx: CGFloat, _ dy: CGFloat) {
        let a = v.convertPoint(fromScreen: CGPoint(x: s.midX, y: s.midY))
        func suelta(_ k: NSEvent.EventType, _ f: CGFloat) {
            NSApp.postEvent(
                NSEvent.mouseEvent(
                    with: k, location: CGPoint(x: a.x + dx * f, y: a.y - dy * f), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: v.windowNumber, context: nil, eventNumber: 0,
                    clickCount: 1, pressure: 1)!, atStart: false)
            espera(0.04)
        }
        suelta(.leftMouseDown, 0); for i in 1...8 { suelta(.leftMouseDragged, CGFloat(i) / 8) }; suelta(.leftMouseUp, 1); espera(0.2)
    }
    /// Una foto de la ventana tal cual (con lo que haya traído el panel), si se pide: URSA_CLICS_FOTOS=carpeta.
    static func foto(_ v: NSWindow, _ nombre: String) {
        guard let d = ProcessInfo.processInfo.environment["URSA_CLICS_FOTOS"], let x = v.contentView,
            let b = x.bitmapImageRepForCachingDisplay(in: x.bounds)
        else { return }
        if let g = NSGraphicsContext(bitmapImageRep: b) {
            NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = g;
            x.effectiveAppearance.performAsCurrentDrawingAppearance {
                NSColor.windowBackgroundColor.setFill(); x.bounds.fill()
            }; g.flushGraphics(); NSGraphicsContext.restoreGraphicsState()
        }
        x.cacheDisplay(in: x.bounds, to: b);
        try? b.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(d)/\(nombre).png"))
    }
    /// Espera a que pase algo, sin pasarse.
    static func hasta(_ s: Double, _ q: () -> Bool) -> Bool {
        let fin = Date().addingTimeInterval(s); while !q() && Date() < fin { espera(0.1) }; return q()
    }
    /// Lo que dice, sin el dibujo de delante: cada mundo pone el suyo.
    static func solo(_ x: String) -> String { let t = Texto.sinEmoji(x); return t.isEmpty ? x : t }
    /// Un botón por su nombre, o por cómo empieza.
    static func boton(_ v: NSWindow, _ nombre: String) -> (rol: String, nombre: String, sitio: CGRect, vale: Bool)? {
        let l = botones(v), q = solo(nombre)
        return l.first { solo($0.nombre) == q } ?? l.first { solo($0.nombre).hasPrefix(q) }
    }
    @discardableResult static func pulsa(_ v: NSWindow, _ nombre: String) -> Bool {
        guard let b = boton(v, nombre) else {
            mal += 1; print("✗ no encuentro «\(nombre)»: \(botones(v).map(\.nombre))"); return false
        }
        clic(v, b.sitio); return true
    }
    static func hay(_ v: NSWindow, _ n: String) -> Bool { botones(v).contains { $0.nombre.contains(solo(n)) } }
    /// Un día malo, de mentira: el panel de Ada (pruebas/demo.py) mira si está ese fichero en su carpeta.
    static func finge(_ que: String, _ si: Bool = true) {
        let r = Rutas.ursa + "/" + que
        if si { FileManager.default.createFile(atPath: r, contents: nil) } else { try? FileManager.default.removeItem(atPath: r) }
    }
    /// La ventana de verdad, con su barra de arriba: el 25 dic se cerraba al cambiar de tamaño, porque ella y lo de dentro se corregían sin parar.
    /// Si vuelve, macOS cierra esta prueba.
    static func deVerdad(_ m: Modelo) -> NSWindow {
        let v = Hueco(
            contentRect: NSRect(x: -4000, y: 0, width: 1040, height: 780), styleMask: [.titled, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        v.isReleasedWhenClosed = false; v.alphaValue = 0; v.ignoresMouseEvents = true
        let c = NSHostingController(
            rootView: Ventana().modifier(ConEstilo()).environment(m).environment(Avisador()).environment(\.locale, Fechas.es).frame(
                minWidth: 640, minHeight: 480))
        c.sceneBridgingOptions = .all; v.contentViewController = c; v.orderBack(nil); espera(1); return v
    }

    static func todos() -> Int32 {
        Persona.yo = Pruebas.ada
        guard Bundle.main.bundleIdentifier?.hasPrefix("local.ursaos.prueba") == true,
            ProcessInfo.processInfo.environment["URSA_APP_RAIZ"] != nil
        else { print("solo en una copia"); return 2 }  // con dos a la vez, cada una con el suyo
        _ = NSApplication.shared; NSApp.setActivationPolicy(.accessory); NSApp.finishLaunching()
        Portapapeles.suyo = NSPasteboard(name: .init("local.ursaos.prueba"))
        UserDefaults.standard.set(Novedad.version, forKey: "novedadesVistas"); UserDefaults.standard.set("Todo", forKey: "quePlazos")
        if CommandLine.arguments.contains("--claro") { NSApp.appearance = NSAppearance(named: .aqua) }
        let m = Modelo(); m.leer()
        let v = Hueco(
            contentRect: NSRect(x: -4000, y: 0, width: 1180, height: 2300), styleMask: [.titled], backing: .buffered, defer: false)
        v.isReleasedWhenClosed = false; v.alphaValue = 0
        v.contentView = NSHostingView(
            rootView: Ventana().modifier(MiraSiSeVe()).environment(m).environment(Avisador()).environment(\.locale, Fechas.es))
        v.ignoresMouseEvents = true  // al ratón de verdad, ni caso
        v.orderBack(nil)
        conNombres()
        espera(1)
        // Con un panel de prueba delante (URSA_APP_PANEL), solo lo que habla con él: lo demás ya lo mira la otra tanda, y pueden ir a la vez
        if CommandLine.arguments.contains("--con-lado") {
            conLado(m)
        } else if CommandLine.arguments.contains("--con-anchos") {
            conAnchos(m)
        } else if CommandLine.arguments.contains("--con-estilos") {
            conEstilos(m, v)
        } else if CommandLine.arguments.contains("--con-ada") {
            conAda(m, v)
        } else if CommandLine.arguments.contains("--con-gasto") {
            conGasto(m)
        } else if CommandLine.arguments.contains("--con-vista") {
            conVista(m)
        } else if CommandLine.arguments.contains("--con-mesa") {
            conMesa(m)
        } else if CommandLine.arguments.contains("--con-nuevo") {
            conNuevo(m)
        } else if CommandLine.arguments.contains("--con-semana") {
            conSemana(m, v)
        } else if CommandLine.arguments.contains("--con-hojas") {
            conHojas(m, v)
        } else if CommandLine.arguments.contains("--con-chat") {
            conChat(m, v)
        } else if CommandLine.arguments.contains("--con-cielo") {
            conCielo(m, v)
        } else if CommandLine.arguments.contains("--con-cierre") {
            conCierre(m, v)
        } else if CommandLine.arguments.contains("--con-grupo") {
            conGrupo(m, v)
        } else if CommandLine.arguments.contains("--con-dudas") {
            conDudas(m, v)
        } else if CommandLine.arguments.contains("--con-sala") {
            conSala(m, v)
        } else if CommandLine.arguments.contains("--con-panel") {
            conPanel(m, v)
        } else {
            sinPanel(m, v)
        }
        print("clicks: \(bien) right, \(mal) wrong"); return mal == 0 ? 0 : 1
    }
}

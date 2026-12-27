// paleta.swift — ⌃⌥U desde cualquier programa (24 dic 2026): sale el buscador encima de lo que estés haciendo, preguntas o apuntas y al cerrarlo
// sigues donde estabas. No pide permisos: es el registro de atajos de macOS, no mira lo que tecleas.
import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Un panel que recibe el teclado sin traer la app al frente.
private final class PanelSuelto: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ s: Any?) { orderOut(nil) }
}

final class Paleta: NSObject, NSWindowDelegate {
    static let tecla = "⌃⌥U"
    private let m: Modelo, a: Avisador
    private var panel: PanelSuelto?, atajo: EventHotKeyRef?, manejador: EventHandlerRef?
    private(set) static var ocupado = false  // otro programa ya usa el atajo
    private(set) static var suya: Paleta?

    init(_ m: Modelo, _ a: Avisador) {
        self.m = m; self.a = a
        super.init()
        Self.suya = self
        UserDefaults.standard.register(defaults: ["atajo": true])
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.ponerOQuitar()
        }
        ponerOQuitar()
    }
    private func ponerOQuitar() {
        let si = UserDefaults.standard.bool(forKey: "atajo")
        if si, atajo == nil {
            if manejador == nil {
                var tipo = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
                InstallEventHandler(
                    GetEventDispatcherTarget(),
                    { _, _, yo in
                        if let yo { Unmanaged<Paleta>.fromOpaque(yo).takeUnretainedValue().pulsado() }
                        return noErr
                    }, 1, &tipo, Unmanaged.passUnretained(self).toOpaque(), &manejador)
            }
            Self.ocupado =
                RegisterEventHotKey(
                    UInt32(kVK_ANSI_U), UInt32(controlKey | optionKey), EventHotKeyID(signature: 0x5552_5341, id: 1),
                    GetEventDispatcherTarget(), 0, &atajo) != noErr
        } else if !si, let x = atajo {
            UnregisterEventHotKey(x); atajo = nil; Self.ocupado = false
        }
    }
    private func pulsado() { DispatchQueue.main.async { self.alternar() } }
    var aLaVista: Bool { panel?.isVisible ?? false }

    func alternar() {
        if aLaVista { cerrar(); return }
        let p = panel ?? hecho()
        panel = p
        // Se hace nuevo cada vez: empieza vacío y con el cursor dentro
        p.contentView = NSHostingView(
            rootView: Buscador(fuera: true, cerrar: { [weak self] in self?.cerrar() }).modifier(ConEstilo(rehacer: false)).environment(m)
                .environment(a).environment(\.locale, Fechas.es))
        let raton = NSEvent.mouseLocation, s = (NSScreen.screens.first { $0.frame.contains(raton) } ?? NSScreen.main)?.visibleFrame ?? .zero
        p.setFrame(NSRect(x: s.midX - 380, y: s.maxY - s.height * 0.14 - 640, width: 760, height: 640), display: true)
        p.makeKeyAndOrderFront(nil)
        m.leer()
    }
    func cerrar() { panel?.orderOut(nil); panel?.contentView = nil }
    func windowDidResignKey(_ n: Notification) { cerrar() }

    private func hecho() -> PanelSuelto {
        let p = PanelSuelto(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        p.level = .floating; p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.hidesOnDeactivate = false;
        p.isReleasedWhenClosed = false; p.animationBehavior = .utilityWindow
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]  // también encima de algo a pantalla completa
        p.delegate = self
        return p
    }
}

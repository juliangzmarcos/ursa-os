// testigo.swift — si una ventana se ve o no, para que lo que se mueve descanse (en-marcha.swift).
import SwiftUI

/// macOS sabe si otra ventana la tapa entera, si está minimizada, en otro escritorio o con la pantalla apagada.
struct MiraSiSeVe: ViewModifier {
    @State private var seVe = true
    func body(content: Content) -> some View {
        content.environment(\.seVe, seVe).background { Testigo { if seVe != $0 { seVe = $0 } }.accessibilityHidden(true) }
    }

    private struct Testigo: NSViewRepresentable {
        let dice: (Bool) -> Void
        func makeNSView(context: Context) -> Vista { Vista() }
        func updateNSView(_ v: Vista, context: Context) { v.dice = dice }
    }
    private final class Vista: NSView {
        var dice: (Bool) -> Void = { _ in }
        private var oye: NSObjectProtocol?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let oye { NotificationCenter.default.removeObserver(oye) }
            guard let window else { oye = nil; return }
            oye = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main
            ) {
                [weak self] _ in MainActor.assumeIsolated { self?.mira() }
            }
            // Si no llega a verse nunca, macOS no avisa
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(1)); self?.mira()
            }
        }
        private func mira() { if let window { dice(window.occlusionState.contains(.visible)) } }
    }
}

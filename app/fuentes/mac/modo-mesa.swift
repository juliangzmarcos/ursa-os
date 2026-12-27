// modo-mesa.swift — el modo mesa (26 dic 2026): el Mac a pantalla completa mientras se estudia en papel, para mirarlo de reojo desde la silla.
// Lo que dice está en mundos/de-lejos.swift y lo dibuja cada mundo. Con el cargador puesto la pantalla no se apaga; con batería, sí.
#if os(macOS)
    import IOKit.ps
    import SwiftUI

    extension Modelo {
        /// Desde el menú, el buscador o el rincón. A pantalla completa, y al salir se queda la ventana como estaba.
        @MainActor func abrirMesa() {
            aLaVista?(); withAnimation(.smooth(duration: 0.5)) { mesa = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                guard mesa, NSApp.isActive, let v = NSApp.keyWindow, !v.styleMask.contains(.fullScreen) else { return }
                mesaEn = v; v.toggleFullScreen(nil)
            }
        }
        @MainActor func cerrarMesa() {
            withAnimation(.smooth(duration: 0.3)) { mesa = false }
            if let v = mesaEn, v.styleMask.contains(.fullScreen) { v.toggleFullScreen(nil) }
            mesaEn = nil
        }
        /// Lo que se lee en ese momento.
        func deLejos(_ t: Date) -> DeLejos { DeLejos(dia, t, papel: papelHoy, reloj: reloj, recordar: hoja?.que) }
    }

    /// Que no se apague la pantalla mientras se mira y haya cargador. Si nadie toca nada en tres horas se deja estar: sería un Mac olvidado.
    @MainActor final class EnVela {
        nonisolated static let mucho = 3.0 * 3600
        private var permiso: NSObjectProtocol?
        nonisolated static func conCargador() -> Bool {
            guard let i = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return false }
            return IOPSGetProvidingPowerSourceType(i)?.takeUnretainedValue() as String? == kIOPMACPowerKey
        }
        nonisolated static func toca(seVe: Bool, cargador: Bool, quieto: TimeInterval) -> Bool { seVe && cargador && quieto < mucho }
        func mira(_ seVe: Bool, _ quieto: TimeInterval) {
            let si = Self.toca(seVe: seVe, cargador: Self.conCargador(), quieto: quieto)
            if si, permiso == nil {
                permiso = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Modo mesa")
            } else if !si {
                suelta()
            }
        }
        func suelta() { if let p = permiso { ProcessInfo.processInfo.endActivity(p); permiso = nil } }
    }

    struct ModoMesa: View {
        @Environment(Modelo.self) var m
        @Environment(\.seVe) private var seVe
        @State private var mandos = true
        @State private var toque = Date()
        @State private var vela = EnVela()
        var body: some View {
            CadaMinuto { t in
                let d = m.deLejos(Paletas.paradas ? m.ahora : max(t, m.ahora))
                Mundos.yo.deLejos(d).frame(maxWidth: .infinity, maxHeight: .infinity).clipped().accessibilityElement(children: .ignore)
                    .accessibilityLabel(d.dicho).onChange(of: t) { vela.mira(seVe, -toque.timeIntervalSinceNow) }
            }
            .ignoresSafeArea().contentShape(.rect)
            .overlay(alignment: .topTrailing) {
                HStack(spacing: 9) {
                    if m.reloj == nil {
                        mando("Empezar un rato") {
                            m.cerrarMesa(); m.abrirRincon()
                        }
                    }
                    mando("Salir (esc)") { m.cerrarMesa() }.keyboardShortcut(.cancelAction)
                }
                .padding(20).opacity(mandos ? 1 : 0).animation(.easeInOut(duration: 0.4), value: mandos).environment(\.colorScheme, .dark)
            }
            .onContinuousHover { f in
                if case .active = f {
                    toque = Date(); if !mandos { mandos = true }
                }
            }
            .task(id: toque) {  // sin mover el ratón, solo queda el dibujo
                guard !Paletas.paradas, (try? await Task.sleep(for: .seconds(3))) != nil else { return }
                mandos = false; if NSApp.isActive { NSCursor.setHiddenUntilMouseMoves(true) }
            }
            .onAppear {
                if Paletas.paradas { mandos = false } else { vela.mira(seVe, 0) }
            }
            .onChange(of: seVe) { _, si in vela.mira(si, -toque.timeIntervalSinceNow) }.onDisappear { vela.suelta() }
        }
        private func mando(_ t: String, _ que: @escaping () -> Void) -> some View {
            Button(action: que) {
                Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 14).frame(height: 32)
                    .background(
                        .black.opacity(0.55), in: Pastilla()
                    ).overlay { Pastilla().strokeBorder(.white.opacity(0.18)) }.contentShape(.rect)
            }.buttonStyle(.plain)
        }
    }
#endif

// version-nueva.swift — si se instala otra versión con la app abierta, lo dice ella, y se cierra y se abre con un botón (27 dic 2026).
import AppKit
import Observation
import SwiftUI

/// construir.sh deja dentro la huella del código (version.txt). Al cambiar la app del disco, esa huella deja de ser la de la que está abierta.
@MainActor @Observable final class VersionNueva {
    static let yo = VersionNueva()
    var hay = false
    @ObservationIgnored private let leer: () -> String?
    @ObservationIgnored private let mia: String?
    init(leer: @escaping () -> String? = VersionNueva.laDelDisco) { self.leer = leer; mia = leer() }

    func mirar() { if let mia, let esa = leer(), esa != mia { hay = true } }
    /// Solo la instalada: a una copia de pruebas la construyen cien veces mientras está abierta.
    func velar() {
        guard Motor.puede else { return }
        Task { while !hay { mirar(); try? await Task.sleep(for: .seconds(30)) } }
    }
    /// Se apaga como con ⌘Q, y la abre otra vez un recado que espera a que haya acabado del todo: antes, macOS solo la traería delante.
    func estrenar() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = Self.recado(getpid(), Bundle.main.bundlePath)
        if (try? p.run()) != nil { NSApp.terminate(nil) }
    }

    nonisolated static func recado(_ pid: Int32, _ app: String, abre: String = "/usr/bin/open") -> [String] {
        ["-c", "while kill -0 $1 2>/dev/null; do sleep 0.2; done; exec \"$3\" \"$2\"", "estrenar", "\(pid)", app, abre]
    }
    nonisolated static func laDelDisco() -> String? {
        try? String(contentsOf: Bundle.main.bundleURL.appending(path: "Contents/Resources/version.txt"), encoding: .utf8)
    }
}

struct HayVersionNueva: View {
    private let version = VersionNueva.yo
    var body: some View {
        if version.hay {
            HStack(spacing: 14) {
                Image(systemName: "sparkles").font(.title2).foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("There’s a new version").fontWeight(.semibold)
                    Text("I’ll close and open again by myself, in a few seconds.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Try it now") { version.estrenar() }.buttonStyle(.borderedProminent)
            }
            .aviso(Tono.acento)
        }
    }
}

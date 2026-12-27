// motor.swift — la app enciende UrsaOS por dentro y lo apaga al cerrarse (25 dic 2026).
// Qué lleva, cuándo le toca a cada cosa y cómo se vigila está en automaticas/motor.py. Aquí solo se arranca, se para y se enseña en Ajustes.
import AppKit
import Observation
import SwiftUI

struct Pieza: Decodable, Identifiable, Equatable {
    let id, nombre, que, cuando, fallo, falta: String
    let encendida, fija: Bool
}

/// Lo que cuenta motor.py --piezas. `dentro`: está puesto (lo dice el instalador). `vivo`: ahora mismo, en marcha.
struct LoDeDentro: Decodable, Equatable {
    var dentro = false, vivo = false, piezas: [Pieza] = []
}

@MainActor @Observable final class Motor {
    private(set) var hay: LoDeDentro
    private(set) var cambiando = false
    var dice: String?
    init(hay: LoDeDentro = LoDeDentro()) { self.hay = hay }

    @ObservationIgnored private var proceso: Process?
    @ObservationIgnored private var cerrando = false
    @ObservationIgnored private var fallos = 0
    @ObservationIgnored private var despierta: NSObjectProtocol?
    private static let entorno = ProcessInfo.processInfo.environment
    private static var guion: String { Rutas.ursa + "/automaticas/motor.py" }

    /// Solo la instalada. Ni la demostración ni una copia de pruebas encienden nada (salvo la que prueba justo esto, con su carpeta de mentira).
    static var puede: Bool {
        guard !Demo.si, FileManager.default.fileExists(atPath: guion) else { return false }
        if entorno["URSA_MOTOR_PRUEBA"] != nil { return entorno["URSA_APP_RAIZ"] != nil }
        return entorno["URSA_APP_RAIZ"] == nil && Bundle.main.bundleIdentifier == "local.ursaos.app"
    }
    private var esMio: Bool { J.fichero(Rutas.ursa + "/estado/motor.json")["dentro"].b }
    var pid: Int32? { proceso?.isRunning == true ? proceso?.processIdentifier : nil }

    func encender() {
        guard Self.puede, !cerrando, pid == nil, esMio else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        p.arguments = [Self.guion, "--padre", "\(getpid())"]
        p.environment = Self.entorno.merging(["URSA_REABRIR": Bundle.main.bundlePath]) { $1 }
        p.standardInput = FileHandle.nullDevice; p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        let nacio = Date()
        p.terminationHandler = { [weak self] q in
            let c = q.terminationStatus
            Task { @MainActor [weak self] in self?.seHaParado(c, Date().timeIntervalSince(nacio)) }
        }
        do { try p.run() } catch { return seHaParado(1, 0) }
        proceso = p
        // Con la ventana cerrada, macOS duerme a las apps que no se ven: esta tiene trabajo
        if despierta == nil {
            despierta = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "UrsaOS está en marcha")
        }
    }

    /// Sale con 75 cuando ha cambiado su código y quiere volver a empezar. Con otra cosa se ha caído: se levanta, cada vez con más calma.
    private func seHaParado(_ c: Int32, _ vivio: TimeInterval) {
        proceso = nil
        guard !cerrando, esMio else { return }
        fallos = c == 75 || vivio > 60 ? 0 : fallos + 1
        let espera = fallos == 0 ? 0.2 : min(300, 5 * pow(2, Double(fallos - 1)))
        Task {
            try? await Task.sleep(for: .seconds(espera)); encender(); await mirar()
        }
    }

    /// Al salir de la app. No vuelve hasta que está todo parado: si no, el panel se quedaría suelto y la próxima vez serían dos.
    func apagar() {
        cerrando = true
        guard let p = proceso, p.isRunning else { return }
        p.terminate()
        let fin = Date().addingTimeInterval(9)
        while p.isRunning, Date() < fin { usleep(30_000) }
        if p.isRunning { kill(p.processIdentifier, SIGKILL) }
    }

    func mirar() async {
        guard Self.puede, let d = await Self.pregunta(["--piezas"]), let x = try? JSONDecoder().decode(LoDeDentro.self, from: d) else {
            return
        }
        if x != hay { hay = x }
    }
    func poner(_ id: String, _ si: Bool) async { await manda(["--poner", id, si ? "si" : "no"]) }

    private func manda(_ a: [String]) async {
        guard Self.puede, !cambiando else { return }
        cambiando = true; dice = nil
        defer { cambiando = false }
        let r = (await Self.pregunta(a)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        if r?["ok"] as? Bool != true { dice = r?["info"] as? String ?? "No ha contestado. Prueba otra vez." }
        await mirar()
    }

    nonisolated private static func pregunta(_ a: [String]) async -> Data? {
        let g = await guion
        return await Task.detached {
            let p = Process(), tubo = Pipe()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/python3"); p.arguments = [g] + a
            p.standardOutput = tubo; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
            guard (try? p.run()) != nil else { return nil }
            let d = tubo.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            return d
        }.value
    }
}

/// En Ajustes: lo que hace UrsaOS por su cuenta, con un interruptor para cada cosa.
struct AjusteDeDentro: View {
    @Environment(Motor.self) var motor
    var body: some View {
        if !motor.hay.piezas.isEmpty {
            Section {
                ForEach(motor.hay.piezas.filter { !$0.fija || !$0.fallo.isEmpty }) { p in
                    Toggle(isOn: Binding(get: { p.encendida }, set: { si in Task { await motor.poner(p.id, si) } })) {
                        Text(p.nombre)
                        Text(p.que + (p.cuando == "siempre" ? "" : " · " + p.cuando))
                        if !p.fallo.isEmpty {
                            Text(p.fallo).foregroundStyle(Tono.plazo)
                        } else if !p.falta.isEmpty {
                            Text(p.falta).foregroundStyle(Tono.plazo)
                        }
                    }.disabled(p.fija || (!p.falta.isEmpty && !p.encendida))
                }
                if let d = motor.dice { Text(d).font(.callout).foregroundStyle(Tono.plazo) }
            } header: {
                Text("Lo que hace por su cuenta")
            } footer: {
                Text(
                    motor.hay.dentro
                        ? "Mientras UrsaOS esté abierta. El botón rojo solo quita la ventana; ⌘Q lo apaga todo."
                        : "Ahora no hace nada: falta pasar el instalador (instalar.command, en la carpeta de UrsaOS).")
            }
            .disabled(motor.cambiando)
            .task { while !Task.isCancelled { await motor.mirar(); try? await Task.sleep(for: .seconds(4)) } }
        }
    }
}

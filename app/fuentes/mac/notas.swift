// notas.swift — las grabaciones de Notas de Voz, desde la app (24 dic 2026). macOS no deja al panel mirar en los datos de otras apps, y pedir acceso
// a todo el disco para esto sería demasiado. Así que mira la app, y solo cuando su dueño pulsa «Dejar que mire»: ahí macOS le pregunta a él. Ese
// permiso se olvida al cerrar la app, así que al volver a abrirla no se mira nada hasta que lo pulse otra vez: ninguna pregunta sale sola.
// Solo se lee. Al panel le llega de cada una el nombre (que es su hora) y cuánto dura; el audio, solo el de la clase que se prepara.
import AVFoundation
import SQLite3
import SwiftUI

enum NotasDeVoz {
    static var carpeta: URL {
        ProcessInfo.processInfo.environment["URSA_NOTAS_DE_VOZ"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
                "Library/Group Containers/group.com.apple.VoiceMemos.shared/Recordings")
    }
    struct Grabacion: Equatable { let nombre: String, minutos: Double }
    static func esSuya(_ n: String) -> Bool { n.range(of: #"^\d{8} \d{6}\b[^/]*\.(qta|m4a)$"#, options: .regularExpression) != nil }
    /// Las de los últimos dos meses, sin las borradas ni los arranques en falso. Falla si macOS no deja.
    static func lista(_ ahora: Date = Date()) throws -> [Grabacion] {
        let hay = Set(try FileManager.default.contentsOfDirectory(atPath: carpeta.path).filter(esSuya))
        let desde = Fechas.iso(ahora.addingTimeInterval(-60 * 86400)).replacingOccurrences(of: "-", with: "")
        var db: OpaquePointer?, q: OpaquePointer?, out: [Grabacion] = []
        defer { sqlite3_finalize(q); sqlite3_close(db) }
        guard
            sqlite3_open_v2(
                "file:" + (carpeta.path + "/CloudRecordings.db").addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
                    + "?mode=ro", &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK,
            sqlite3_prepare_v2(
                db, "SELECT ZPATH, ZDURATION FROM ZCLOUDRECORDING WHERE ZPATH IS NOT NULL AND ZEVICTIONDATE IS NULL", -1, &q, nil)
                == SQLITE_OK
        else { return porFicheros(hay.filter { $0.prefix(8) >= desde }) }
        while sqlite3_step(q) == SQLITE_ROW {
            guard let t = sqlite3_column_text(q, 0) else { continue }
            let n = String(cString: t), s = sqlite3_column_double(q, 1)
            if hay.contains(n), n.prefix(8) >= desde, s >= 60 { out.append(Grabacion(nombre: n, minutos: s / 60)) }
        }
        return Array(out.sorted { $0.nombre > $1.nombre }.prefix(150))
    }
    /// Sin su lista: lo que dura cada una se le pregunta al propio audio.
    private static func porFicheros(_ hay: Set<String>) -> [Grabacion] {
        hay.sorted(by: >).prefix(60).compactMap { n in
            guard let a = try? AVAudioFile(forReading: carpeta.appendingPathComponent(n)), a.fileFormat.sampleRate > 0 else { return nil }
            let s = Double(a.length) / a.fileFormat.sampleRate
            return s >= 60 ? Grabacion(nombre: n, minutos: s / 60) : nil
        }
    }
}

extension Modelo {
    /// Le cuenta al panel qué grabaciones hay. Fuera del hilo de la pantalla: la primera vez se queda esperando a que conteste a macOS.
    @MainActor @discardableResult func mandarGrabaciones() async -> Bool {
        guard miraNotas else { return false }
        guard let l = await Task.detached(operation: { try? NotasDeVoz.lista() }).value else { miraNotas = false; return false }
        return (try? await Panel.grabaciones(l.map { ["nombre": $0.nombre, "min": $0.minutos] })) != nil
    }
    @MainActor func dejarMirar() {
        miraNotas = true
        Task {
            if await mandarGrabaciones() {
                await mirarClases()
            } else {
                await decir("macOS no me ha dejado. Arrastra aquí la grabación desde Notas de Voz.")
            }
        }
    }
    /// Si el panel no llega a la grabación, se la acerca la app: una copia, a la carpeta de su clase.
    @MainActor func acercar(_ id: String) async throws {
        guard miraLaApp, let c = clases.first(where: { $0.id == id }) else { return }
        for n in c.audios where NotasDeVoz.esSuya(n) {
            _ = try await Panel.entrada(NotasDeVoz.carpeta.appendingPathComponent(n), clase: id)
        }
    }
}

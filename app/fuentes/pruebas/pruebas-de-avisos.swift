// pruebas-de-avisos.swift — cuándo se avisa de que toca estudiar, y cuándo hay que callarse.
import SwiftUI

extension Pruebas {
    static func losAvisos() {
        let d = dia()
        // Los avisos de estudiar
        let id = d.estudio(t("16:00"))[0].id
        igual(Toques.que(d, t("16:29"), dados: [], saltados: []), nil, "antes de la hora, nada")
        let a = Toques.que(d, t("16:31"), dados: [], saltados: [])
        igual(a?.titulo, "📚 Toca Química, bloque 1", "a la hora")
        igual(Toques.que(d, t("16:32"), dados: [a!.clave], saltados: []), nil, "una sola vez")
        let b = Toques.que(d, t("16:52"), dados: [a!.clave], saltados: [])
        igual(b?.titulo, "🌱 ¿Empezamos con 10 minutos?", "a los 20 min, si no ha empezado")
        igual(Toques.que(dia(uni: "16:35", min: 5), t("16:52"), dados: [a!.clave], saltados: []), nil, "si ya está estudiando, callado")
        igual(
            Toques.que(dia(uni: "10:15", min: 5), t("16:52"), dados: [a!.clave], saltados: [])?.clave, b?.clave,
            "lo de la mañana no cuenta como empezar")
        igual(Toques.que(d, t("16:52"), dados: [a!.clave], saltados: [id]), nil, "«Hoy no» es que no")
        let l = [id: t("16:46")]
        igual(Toques.que(d, t("16:40"), dados: [a!.clave], saltados: [], luego: l), nil, "«En 15 min»: espera")
        let c = Toques.que(d, t("16:47"), dados: [a!.clave], saltados: [], luego: l)
        igual(c?.titulo, "📚 Toca Química, bloque 1", "«En 15 min»: vuelve")
        igual(Toques.que(d, t("16:55"), dados: [a!.clave, c!.clave], saltados: [], luego: l), nil, "y no se repite")
        let noche = Toques.que(d, t("19:40"), dados: [a!.clave, b!.clave], saltados: [])
        igual(noche?.titulo, "🌙 Aún puedes sacar un rato", "por la tarde, si no ha hecho nada")
        igual(Toques.que(dia(uni: "18:00", min: 80), t("19:40"), dados: [], saltados: []), nil, "si ha hecho algo, no")
        igual(Toques.que(d, t("19:40"), dados: [a!.clave, b!.clave, noche!.clave], saltados: []), nil, "como mucho dos empujones")
        igual(Toques.que(d, Fechas.lee("2026-12-26 11:05")!, dados: [], saltados: []), nil, "un día sin bloques, nada")
        let rec = Reloj(fase: .estudio, inicio: el23, minutos: 50, que: "", conClaude: 0),
            des = Reloj(fase: .descanso, inicio: el23, minutos: 10, que: "", conClaude: 0)
        igual(
            [rec.recuerdaMovil(el23), rec.recuerdaMovil(el23.addingTimeInterval(600)), des.recuerdaMovil(el23)], [true, false, false],
            "lo del móvil, solo al empezar")
        // Estudiar en papel también es empezar (23 dic: un rato por la mañana callaba los avisos de la tarde)
        igual(Toques.que(d, t("16:52"), dados: [a!.clave], saltados: [], papel: t("16:45")), nil, "si está estudiando en papel, callado")
        igual(
            Toques.que(d, t("16:52"), dados: [a!.clave], saltados: [], papel: t("10:50"))?.clave, b?.clave,
            "lo de papel de la mañana no calla la tarde")
        igual(
            Toques.que(d, t("19:40"), dados: [a!.clave, b!.clave], saltados: [], papel: t("11:00")), nil,
            "si ha hecho algo en papel, sin el de la noche")
    }

    /// Se instala otra con esta abierta (27 dic: se abrió un minuto antes de que llegara la nueva, y se quedó la de antes).
    @MainActor static func laVersionNueva() {
        var disco: String? = "una"
        let v = VersionNueva { disco }
        v.mirar(); igual(v.hay, false, "versión nueva: la misma, nada que decir")
        disco = nil; v.mirar(); igual(v.hay, false, "versión nueva: a medio copiar, tampoco")
        disco = "otra"; v.mirar(); igual(v.hay, true, "versión nueva: otra, sí")
        // El recado no la abre hasta que la de antes ha acabado: si no, macOS traería delante la vieja
        let casa = FileManager.default.temporaryDirectory.appending(path: "estrenar-\(getpid())"), hecho = casa.appending(path: "abierta")
        defer { try? FileManager.default.removeItem(at: casa) }
        let abre = casa.appending(path: "abre").path
        try? FileManager.default.createDirectory(at: casa, withIntermediateDirectories: true)
        try? "#!/bin/sh\nprintf %s \"$1\" > '\(hecho.path)'\n".write(toFile: abre, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: abre)
        func lanza(_ que: String, _ a: [String]) -> Process {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: que); p.arguments = a; try? p.run(); return p
        }
        let vieja = lanza("/bin/sleep", ["0.6"])
        let recado = lanza("/bin/sh", VersionNueva.recado(vieja.processIdentifier, "/Una carpeta/Una app.app", abre: abre))
        usleep(300_000); igual(FileManager.default.fileExists(atPath: hecho.path), false, "estrenarla: con la vieja abierta, espera")
        vieja.waitUntilExit(); recado.waitUntilExit()
        igual(try? String(contentsOf: hecho, encoding: .utf8), "/Una carpeta/Una app.app", "estrenarla: al cerrarse, abre la nueva")
    }
}

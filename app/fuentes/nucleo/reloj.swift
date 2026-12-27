// reloj.swift — estudiar en papel con reloj: 50 minutos y 10 de descanso. Con Claude el reloj lo lleva él (skill estudiar);
// este es para cuando no está, que hasta ahora no contaba en ningún sitio.
import Foundation

struct Reloj: Codable, Equatable {
    enum Fase: String, Codable { case estudio, descanso }
    var fase: Fase, inicio: Date, minutos: Int, que: String, conClaude: Int  // conClaude: lo que Claude ya contaba al empezar
    var asig: String? = nil, bloque: String? = nil, objetivo: String? = nil  // del rincón: qué bloque es y qué quiere poder explicar

    static let rato = 50, descanso = 10, arranque = 10  // arranque: «solo 10 minutos», para cuando cuesta empezar (huecos.swift)
    var esArranque: Bool { fase == .estudio && minutos <= Reloj.arranque }
    var fin: Date { inicio.addingTimeInterval(Double(minutos) * 60) }
    func quedan(_ t: Date) -> Int { max(0, Int((fin.timeIntervalSince(t) / 60).rounded(.up))) }
    func parte(_ t: Date) -> Double { min(1, max(0, t.timeIntervalSince(inicio) / Double(minutos * 60))) }

    /// Los primeros minutos de cada rato, lo del móvil. Lo quiso así, un recordatorio y ya, sin silenciarle nada (23 dic).
    func recuerdaMovil(_ t: Date) -> Bool { fase == .estudio && t.timeIntervalSince(inicio) < 300 }

    // ---- lo guardado: el reloj en marcha sobrevive a cerrar la app; los ratos hechos, en estado/estudio-app.json
    static func guardado() -> Reloj? {
        UserDefaults.standard.data(forKey: "reloj").flatMap { try? JSONDecoder().decode(Reloj.self, from: $0) }
    }
    static func guardar(_ r: Reloj?) { UserDefaults.standard.set(r.flatMap { try? JSONEncoder().encode($0) }, forKey: "reloj") }

    /// Cuándo acabó el último rato en papel de hoy: con eso se sabe si el bloque de ahora está empezado.
    static func ultimo(_ t: Date) -> Date? {
        J.fichero(Rutas.estudio).l.filter { $0["dia"].s == Fechas.iso(t) }.compactMap { r in
            Fechas.lee(r["dia"].s + " " + r["hora"].s)?.addingTimeInterval(Double(r["minutos"].n) * 60)
        }.max()
    }
    static func hoy(_ t: Date) -> Int {
        J.fichero(Rutas.estudio).l.filter { $0["dia"].s == Fechas.iso(t) }.reduce(0) { $0 + $1["minutos"].n }
    }
    static func porDia() -> [String: Int] {
        J.fichero(Rutas.estudio).l.reduce(into: [:]) { $0[$1["dia"].s, default: 0] += $1["minutos"].n }
    }
    /// Solo cuenta lo que Claude no ha contado ya, para no sumar dos veces el mismo rato.
    static func cuenta(_ r: Reloj, hasta t: Date, claude: Int) -> Int {
        max(0, Int(min(t, r.fin).timeIntervalSince(r.inicio) / 60) - max(0, claude - r.conClaude))
    }
    static func apunta(_ r: Reloj, _ minutos: Int) {
        guard minutos > 0 else { return }
        let ya = J.fichero(Rutas.estudio).l.compactMap { $0.v as? [String: Any] }
        let todo = ya + [["dia": Fechas.iso(r.inicio), "hora": Fechas.hora(r.inicio), "minutos": minutos, "que": r.que]]
        if let d = try? JSONSerialization.data(withJSONObject: todo, options: [.prettyPrinted, .sortedKeys]) {
            try? d.write(to: URL(fileURLWithPath: Rutas.estudio), options: .atomic)
        }
    }
}

extension Modelo {
    func empezarReloj(_ que: String, _ minutos: Int = Reloj.rato, bloque: Rato? = nil, objetivo: String = "") {
        ahora = Date()
        poner(
            Reloj(
                fase: .estudio, inicio: ahora, minutos: minutos, que: que, conClaude: dia.estudiado, asig: bloque?.asig, bloque: bloque?.id,
                objetivo: objetivo.isEmpty ? nil : objetivo))
        #if os(macOS)
            hoja = nil; seguir = nil
        #endif
    }
    func descansar() {
        ahora = Date();
        poner(
            Reloj(
                fase: .descanso, inicio: ahora, minutos: Reloj.descanso, que: reloj?.que ?? "", conClaude: 0, asig: reloj?.asig,
                bloque: reloj?.bloque, objetivo: reloj?.objetivo))
    }
    /// Apunta lo que lleva, sin pararlo: para descansar antes de tiempo.
    func contarReloj() { ahora = Date(); sumar() }
    func pararReloj() { ahora = Date(); sumar(); poner(nil) }

    private func poner(_ r: Reloj?) { reloj = r; Reloj.guardar(r); velar() }
    /// Estudiando en papel nadie toca el Mac, y con batería se duerme al minuto: el aviso del descanso no llegaba. Mientras
    /// corre el reloj no se duerme solo (la pantalla sí se apaga, y cerrar la tapa lo duerme igual).
    func velar() {
        #if os(macOS)
            if reloj != nil, despierto == nil {
                despierto = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Study clock")
            } else if reloj == nil, let d = despierto {
                ProcessInfo.processInfo.endActivity(d); despierto = nil
            }
        #endif
    }
    private func sumar() {
        guard let r = reloj, r.fase == .estudio else { return }
        Reloj.apunta(r, Reloj.cuenta(r, hasta: ahora, claude: dia.estudiado))
        enPapel = Reloj.hoy(ahora); ultimoPapel = Reloj.ultimo(ahora)
    }
    /// Cada 20 s: si ha terminado el rato, lo cuenta y pasa al descanso; si ha terminado el descanso, avisa.
    func mirarReloj() {
        guard let r = reloj else { if enPapel > 0, Reloj.hoy(ahora) == 0 { enPapel = 0; ultimoPapel = nil }; return }
        guard ahora >= r.fin else { return }
        sumar()
        // Si el Mac ha estado cerrado, ya no viene a cuento avisar
        let tarde = ahora.timeIntervalSince(r.fin) > 900
        if r.esArranque {  // eran solo 10: ni descanso ni hoja, solo si quiere seguir
            poner(nil)
            #if os(macOS)
                if !tarde { seguir = r }
            #endif
            if !tarde { alAcabar?("🌱 You’ve started", "That was the hard part. Keep going or stop here? Both are fine.") }
            return
        }
        if r.fase == .estudio && !tarde {
            alAcabar?("☕ A 10-minute break", "Done: \(r.minutos) min. Get up, drink some water, no screens.")
            descansar()
        } else {
            if !tarde {
                alAcabar?(
                    "📖 Back to it?",
                    r.que.isEmpty
                        ? "Phone away and, before you go on, say out loud what you remember from the last session."
                        : "Phone away and, before you go on, say out loud what you remember from \(r.que).")
            }
            poner(nil)
            #if os(macOS)
                if !tarde { hoja = Hoja(r) }  // en el rincón, cómo ha ido
            #endif
        }
    }
    /// Lo estudiado hoy: con Claude y en papel, con lo que lleva el reloj ahora mismo.
    /// Lo de hoy que Claude no ve: lo apuntado en papel y lo que lleva el reloj.
    var papelHoy: Int { estudiadoHoy - dia.estudiado }
    var estudiadoHoy: Int {
        dia.estudiado + enPapel + (reloj.map { $0.fase == .estudio ? Reloj.cuenta($0, hasta: ahora, claude: dia.estudiado) : 0 } ?? 0)
    }
}

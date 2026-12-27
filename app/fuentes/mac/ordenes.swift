// ordenes.swift — UrsaOS sin abrir UrsaOS (24 dic 2026): estas órdenes salen en Spotlight, en Atajos y se le pueden decir a Siri.
// Lo que contestan sale del mismo día que enseña la app. Ninguna gasta cupo de Claude ni cambia el calendario.
import AppIntents
import SwiftUI

enum Dicho {
    /// «Ahora: Química, bloque 1. Hasta las 18:00. Después: Cena, a las 21:00.»
    static func ahora(_ d: Dia, _ t: Date, papel: Int = 0) -> String {
        let (a, b) = d.titular(t, papel: papel), actual = d.conHora(t).first { $0.inicio <= t && t < $0.fin }
        let luego = actual.flatMap { x in d.conHora(t).first { $0.inicio >= x.fin } }
        return ([a, b].filter { !$0.isEmpty } + (luego.map { ["Después: \($0.titulo), a las \(Fechas.hora($0.inicio))"] } ?? [])).map {
            $0.hasSuffix("!") ? $0 : $0 + "."
        }.joined(separator: " ")
    }
    /// «Guitarra en Soria: en 4 días. Química: en 19 días.»
    static func examenes(_ d: Dia, _ t: Date) -> String {
        let ex = d.examenes(t).prefix(4)
        guard !ex.isEmpty else { return "No tienes ningún examen a la vista." }
        return ex.map { p in "\(Dia.corto(p)): \(p.falta(t))." }.joined(separator: " ")
    }
}

private struct Sinopsis: View {
    let finales: Bool
    var body: some View {
        let m = UrsaOSApp.modelo
        Group {
            if finales {
                WidgetFinales(dia: m.dia, ahora: m.ahora, talla: .medio)
            } else {
                WidgetDia(dia: m.dia, ahora: m.ahora, papel: m.papelHoy, talla: .medio)
            }
        }
        .frame(height: 158).environment(\.locale, Fechas.es)
    }
}

struct QueTocaAhora: AppIntent {
    static let title: LocalizedStringResource = "¿Qué toca ahora?"
    static let description = IntentDescription("Lo que tienes ahora y lo que viene después.")
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        UrsaOSApp.modelo.leer()
        return .result(
            dialog: "\(Dicho.ahora(UrsaOSApp.modelo.dia, Date(), papel: UrsaOSApp.modelo.papelHoy))", view: Sinopsis(finales: false))
    }
}

struct CuantoFalta: AppIntent {
    static let title: LocalizedStringResource = "¿Cuánto falta para mis exámenes?"
    static let description = IntentDescription("Los días que quedan para cada examen.")
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        UrsaOSApp.modelo.leer()
        return .result(dialog: "\(Dicho.examenes(UrsaOSApp.modelo.dia, Date()))", view: Sinopsis(finales: true))
    }
}

struct ApuntarAlgo: AppIntent {
    static let title: LocalizedStringResource = "Apuntar en UrsaOS"
    static let description = IntentDescription("Lo guarda en «Capturas» y Claude lo pone en su sitio.")
    static var parameterSummary: some ParameterSummary { Summary("Apuntar \(\.$que)") }
    @Parameter(title: "Qué", requestValueDialog: "¿Qué apunto?") var que: String
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let t = que.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw $que.needsValueError("¿Qué apunto?") }
        try await Panel.apuntar(t)
        return .result(dialog: "Apuntado. Claude lo coloca en su sitio.")
    }
}

struct EmpezarAEstudiar: AppIntent {
    static let title: LocalizedStringResource = "Empezar a estudiar"
    static let description = IntentDescription("Abre el rincón de estudio con lo que toca.")
    static let supportedModes: IntentModes = .foreground
    @MainActor func perform() async throws -> some IntentResult { UrsaOSApp.modelo.abrirRincon(); return .result() }
}

struct SoloDiez: AppIntent {
    static let title: LocalizedStringResource = "Estudiar solo 10 minutos"
    static let description = IntentDescription("Un reloj de 10 minutos con lo que toca. Al acabar, sigues o lo dejas.")
    static let supportedModes: IntentModes = .foreground
    @MainActor func perform() async throws -> some IntentResult {
        let m = UrsaOSApp.modelo
        m.leer()
        if m.reloj == nil {
            m.soloDiez(
                m.dia.sinEmpezar(m.ahora, papel: m.ultimoPapel) ?? m.dia.pendiente(m.ahora, papel: m.papelHoy)?.evento
                    ?? m.dia.proximoEstudio(m.ahora))
        } else {
            m.abrirRincon()
        }  // con uno en marcha, no se lo cambia
        return .result()
    }
}

struct BuscarUnaDuda: AppIntent {
    static let title: LocalizedStringResource = "Buscar en mis apuntes"
    static let description = IntentDescription("Dices la duda con tus palabras y te lleva al apunte donde está.")
    static let supportedModes: IntentModes = .foreground
    static var parameterSummary: some ParameterSummary { Summary("Buscar \(\.$duda) en mis apuntes") }
    @Parameter(title: "Qué no te sale", requestValueDialog: "¿Qué no te sale?") var duda: String
    @MainActor func perform() async throws -> some IntentResult {
        let m = UrsaOSApp.modelo
        m.aLaVista?(); m.asignatura = nil; m.seccion = .uni; m.duda = Duda(texto: duda)
        return .result()
    }
}

struct Ordenes: AppShortcutsProvider {
    static let shortcutTileColor: ShortcutTileColor = .purple
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QueTocaAhora(),
            phrases: ["Qué toca ahora en \(.applicationName)", "Qué hago ahora en \(.applicationName)", "Mi día en \(.applicationName)"],
            shortTitle: "¿Qué toca ahora?", systemImageName: "sun.max")
        AppShortcut(
            intent: ApuntarAlgo(), phrases: ["Apunta en \(.applicationName)", "Apuntar en \(.applicationName)"], shortTitle: "Apuntar",
            systemImageName: "square.and.pencil")
        AppShortcut(
            intent: SoloDiez(), phrases: ["Diez minutos con \(.applicationName)", "Solo diez minutos en \(.applicationName)"],
            shortTitle: "Solo 10 minutos", systemImageName: "leaf")
        AppShortcut(
            intent: EmpezarAEstudiar(), phrases: ["Vamos a estudiar con \(.applicationName)", "Estudiar con \(.applicationName)"],
            shortTitle: "Estudiar", systemImageName: "book")
        AppShortcut(
            intent: CuantoFalta(), phrases: ["Cuánto falta para mis exámenes en \(.applicationName)", "Exámenes en \(.applicationName)"],
            shortTitle: "Mis exámenes", systemImageName: "graduationcap")
        AppShortcut(
            intent: BuscarUnaDuda(), phrases: ["Busca en mis apuntes con \(.applicationName)", "Tengo una duda en \(.applicationName)"],
            shortTitle: "Buscar una duda", systemImageName: "text.magnifyingglass")
    }
}

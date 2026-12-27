// ordenes.swift — UrsaOS sin abrir UrsaOS (24 dic 2026): estas órdenes salen en Spotlight, en Atajos y se le pueden decir a Siri.
// Lo que contestan sale del mismo día que enseña la app. Ninguna gasta cupo de Claude ni cambia el calendario.
import AppIntents
import SwiftUI

enum Dicho {
    /// «Ahora: Química, bloque 1. Hasta las 18:00. Después: Cena, a las 21:00.»
    static func ahora(_ d: Dia, _ t: Date, papel: Int = 0) -> String {
        let (a, b) = d.titular(t, papel: papel), actual = d.conHora(t).first { $0.inicio <= t && t < $0.fin }
        let luego = actual.flatMap { x in d.conHora(t).first { $0.inicio >= x.fin } }
        return ([a, b].filter { !$0.isEmpty } + (luego.map { ["After that: \($0.titulo), at \(Fechas.hora($0.inicio))"] } ?? [])).map {
            $0.hasSuffix("!") ? $0 : $0 + "."
        }.joined(separator: " ")
    }
    /// «Guitarra en Soria: en 4 días. Química: en 19 días.»
    static func examenes(_ d: Dia, _ t: Date) -> String {
        let ex = d.examenes(t).prefix(4)
        guard !ex.isEmpty else { return "You have no exams in sight." }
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
    static let title: LocalizedStringResource = "What’s next?"
    static let description = IntentDescription("What you have now and what comes after.")
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        UrsaOSApp.modelo.leer()
        return .result(
            dialog: "\(Dicho.ahora(UrsaOSApp.modelo.dia, Date(), papel: UrsaOSApp.modelo.papelHoy))", view: Sinopsis(finales: false))
    }
}

struct CuantoFalta: AppIntent {
    static let title: LocalizedStringResource = "How long until my exams?"
    static let description = IntentDescription("The days left until each exam.")
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        UrsaOSApp.modelo.leer()
        return .result(dialog: "\(Dicho.examenes(UrsaOSApp.modelo.dia, Date()))", view: Sinopsis(finales: true))
    }
}

struct ApuntarAlgo: AppIntent {
    static let title: LocalizedStringResource = "Note in UrsaOS"
    static let description = IntentDescription("It’s saved to your quick notes and Claude files it.")
    static var parameterSummary: some ParameterSummary { Summary("Note \(\.$que)") }
    @Parameter(title: "What", requestValueDialog: "What should I note?") var que: String
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let t = que.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw $que.needsValueError("What should I note?") }
        try await Panel.apuntar(t)
        return .result(dialog: "Noted. Claude will file it.")
    }
}

struct EmpezarAEstudiar: AppIntent {
    static let title: LocalizedStringResource = "Start studying"
    static let description = IntentDescription("Opens the study nook with what’s next.")
    static let supportedModes: IntentModes = .foreground
    @MainActor func perform() async throws -> some IntentResult { UrsaOSApp.modelo.abrirRincon(); return .result() }
}

struct SoloDiez: AppIntent {
    static let title: LocalizedStringResource = "Study for just 10 minutes"
    static let description = IntentDescription("A 10-minute clock with what’s next. When it ends, carry on or stop.")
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
    static let title: LocalizedStringResource = "Search my notes"
    static let description = IntentDescription("Say your question in your own words and it takes you to the note that explains it.")
    static let supportedModes: IntentModes = .foreground
    static var parameterSummary: some ParameterSummary { Summary("Search for \(\.$duda) in my notes") }
    @Parameter(title: "What you don’t get", requestValueDialog: "What don’t you get?") var duda: String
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
            phrases: ["What’s next in \(.applicationName)", "What should I do now in \(.applicationName)", "My day in \(.applicationName)"],
            shortTitle: "What’s next?", systemImageName: "sun.max")
        AppShortcut(
            intent: ApuntarAlgo(), phrases: ["Note this in \(.applicationName)", "Note in \(.applicationName)"], shortTitle: "Note it",
            systemImageName: "square.and.pencil")
        AppShortcut(
            intent: SoloDiez(), phrases: ["Ten minutes with \(.applicationName)", "Just ten minutes in \(.applicationName)"],
            shortTitle: "Just 10 minutes", systemImageName: "leaf")
        AppShortcut(
            intent: EmpezarAEstudiar(), phrases: ["Let’s study with \(.applicationName)", "Study with \(.applicationName)"],
            shortTitle: "Study", systemImageName: "book")
        AppShortcut(
            intent: CuantoFalta(), phrases: ["How long until my exams in \(.applicationName)", "Exams in \(.applicationName)"],
            shortTitle: "My exams", systemImageName: "graduationcap")
        AppShortcut(
            intent: BuscarUnaDuda(), phrases: ["Search my notes with \(.applicationName)", "I have a question in \(.applicationName)"],
            shortTitle: "Look up a question", systemImageName: "text.magnifyingglass")
    }
}

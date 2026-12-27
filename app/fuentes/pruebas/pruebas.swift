// pruebas.swift — las cuentas de la app, comprobadas: UrsaOS --pruebas (las pasa construir.sh). Aquí, lo común; cada tema, en su fichero.
import SwiftUI

enum Pruebas {
    /// Alguien inventado, para que las pruebas no dependan de quién la use.
    static let ada = Persona(
        J(
            v: [
                "nombre": "Ada", "raiz": "/tmp/dev", "estudios": "universidad", "personal": "personal", "proyectos": "proyectos",
                "dudas": "pruebas/dudas", "promesas": "personal/mente", "fuera": "viaje|✈️|🚆", "hay": true, "campus": "Moodle",
                "sin": ["notas-de-voz"], "calendarios": ["Personal", "Universidad"],
                "tiempo": ["ciudad": "Soria", "lat": 41.76, "lon": -2.46, "zona": "Europe/Madrid"],
                "accesos": [
                    ["icono": "🎓", "texto": "Universidad", "nombre": "universidad", "carpeta": "universidad"],
                    ["icono": "🚗", "texto": "Coche", "nombre": "area", "area": "coche", "carpeta": "personal/coche"],
                ],
            ] as [String: Any]))

    static var mal = 0, bien = 0
    static func igual<T: Equatable>(_ a: T, _ b: T, _ que: String) {
        if a == b { bien += 1 } else { mal += 1; print("✗ \(que): \(a) ≠ \(b)") }
    }
    static func ev(_ i: String, _ f: String, _ t: String, _ tipo: String, todo: Bool = false) -> [String: Any] {
        ["inicio": i, "fin": f, "titulo_corto": t, "tipo": tipo, "todoElDia": todo, "lugar": ""]
    }
    static func dia(uni: String = "", min: Int = 0) -> Dia {
        Dia.de(
            J(
                v: [
                    "generado": "2026-12-24 16:00:00",
                    "semana": [
                        "eventos": [
                            ev(
                                "2026-12-24 16:30", "2026-12-24 18:00",
                                "📚 Química, bloque 1: enlaces y geometría, con ejemplos (1 h 30)", "estudio"),
                            ev("2026-12-24 11:45", "2026-12-24 13:45", "🎸 Clase de guitarra con Leo en Soria", "personal"),
                            ev(
                                "2026-12-22 00:00", "2026-12-27 23:59", "🚆 Pirineos, del 22 al 27 — vuelta el dom 27", "personal",
                                todo: true),
                        ]
                    ],
                    "actividad": [
                        "fecha": "2026-12-24", "areas": uni.isEmpty ? [] : [["area": "universidad", "minutos": min, "ultimo": uni]],
                    ],
                    "promesas": ["error": "algo"], "examenes": ["error": "algo"],
                ] as [String: Any]))
    }
    static func t(_ h: String) -> Date { Fechas.lee("2026-12-24 " + h)! }
    static let el23 = Fechas.lee("2026-12-23 18:00")!

    /// This edition’s own checks: what the app understands when you write to it in English, and how it says things back. Everything else (the maths, the
    /// drawings, the clicks) is checked on the Spanish original, which this is generated from.
    static func todas() -> Int32 {
        Persona.yo = ada
        whatYouWrite(); titles(); whenItIs(); howItSpeaks()
        print("\(bien) right, \(mal) wrong")
        return mal == 0 ? 0 : 1
    }

    private static func whatYouWrite() {
        igual(
            ["what do I have on Monday", "when is the exam", "buy batteries", "Meet Noa", "do I have an exam?", "comb"].map(Texto.esPregunta),
            [true, true, false, false, true, false], "a note or a question")
        igual(
            ["remind me to call Ada", "Move Algebra to 17:00", "alert me at 9", "renew the insurance", "put the washing on", "moving boxes"].map(Texto.esEncargo),
            [true, true, true, false, false, false], "what Claude is asked for isn’t just written down")
        let p = { (s: String) in Huecos.pide(s).map { "\($0.minutos) \($0.que)" } }
        igual(
            [
                "gap", "gap 90", "gap of 2 h", "free slot of an hour and a half for the dentist", "free slot 1h30 to Call Leo", "half an hour free",
                "when do I have two hours?", "gap 1 h 15",
            ].map(p), ["60 ", "90 ", "120 ", "90 The dentist", "90 Call Leo", "30 ", "120 ", "75 "], "asking for a slot")
        igual(["when do I have an exam?", "buy eggs", "what do I have tomorrow?"].map { p($0) == nil }, [true, true, true], "what isn’t a slot")
        igual(
            [Buscador.propias("report").contains { if case .parte = $0.que { true } else { false } }, Buscador.propias("screen").first?.que == .discreto(true)],
            [true, true], "⌘K: the report and private mode")
    }

    private static func titles() {
        igual(
            ["FINAL EXAM: Optics", "Final exam: Optics", "Optics final exam", "Exam: Optics", "Midterm: Calculus", "Calculus midterm"].map(Texto.examenDe),
            ["Optics", "Optics", "Optics", "Optics", "Calculus", "Calculus"], "what the exam is about")
        igual(
            ["Final exam: Optics", "Midterm", "Practical exam in guitar", "Optics exam", "Study for the optics exam", "Review the exam", "Example", "Optics, block 2"].map(Texto.esExamen),
            [true, true, true, true, false, false, false, false], "what’s an exam and what’s studying for it")
        let d = Dia.de(J(v: [:] as [String: Any])), plazos = ["Final exam: Chemistry", "Practical exam: guitar in Soria", "Physics exam"].map {
            Plazo(J(v: ["titulo": $0, "fecha": "2027-01-12", "examen": true] as [String: Any]), uni: true)
        }.compactMap { $0 }
        _ = d
        igual(plazos.map(Dia.corto), ["Chemistry", "Guitar in Soria", "Physics"], "widget: the short name of an exam")
    }

    private static func whenItIs() {
        let t = Fechas.lee("2027-01-06 17:00")!      // a Wednesday
        for (s, out) in [
            ("tomorrow", "2027-01-07"), ("the day after tomorrow at 9", "2027-01-08 09:00"), ("on Monday", "2027-01-11"), ("next Monday at 10am", "2027-01-11 10:00"),
            ("today at 19:30", "2027-01-06 19:30"), ("Friday 15 at 23:59", "2027-01-15 23:59"), ("Thu 14 at 9:00", "2027-01-14 09:00"), ("Jan 22nd, 11:59 pm", "2027-01-22 23:59"),
            ("on the 9th of February", "2027-02-09"), ("on 9 February", "2027-02-09"), ("topics 1 to 6 are in, 7 isn’t", ""), ("a 6.5 on average", ""), ("it counts 40% of the mark", ""),
        ] {
            let f = Grupo.fecha(s, desde: t)
            igual(f.map { Fechas.iso($0.0) + ($0.1 ? " " + Fechas.hora2($0.0) : "") } ?? "", out, "class chat: when “\(s)” is")
        }
    }

    private static func howItSpeaks() {
        igual([Saludo.de(t("09:00")), Saludo.de(t("22:00"))], ["Good morning, Ada", "Good evening, Ada"], "the greeting")
        igual(Modelo.Seccion.suyas.map(\.rawValue).sorted(), ["Alerts", "Claude", "Deadlines", "Office", "Projects", "Review", "Today", "Uni", "Week"], "the menu")
        igual(Estilo.Tema.allCases.map(\.rawValue).sorted(), ["City", "Console", "Departures", "Film", "Forest", "Newspaper", "Paper"], "the seven worlds")
        let left = ["Mon 28 Dec", "Tue 5", "with Claude"].map { x in
            Dia.de(J(v: ["generado": "2026-12-23 18:00:00", "plazos": ["lista": [["fecha": "2026-12-28", "hora": "", "titulo": "Lab — \(x)", "donde": "", "asignatura": "", "id": "a"]]]] as [String: Any])).plazos.map(\.detalle).first ?? "?"
        }
        igual(left, ["", "", "with Claude"], "a deadline doesn’t say its date twice")
    }
}

// fechas.swift — las fechas y los textos en español: «vie 25 dic», «1 h 30», «a, b y c», el saludo de cada hora.
import Foundation

enum Fechas {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.locale = es; c.firstWeekday = 2; return c
    }()
    static let es = Locale(identifier: "en_GB")
    private static func f(_ formato: String) -> DateFormatter {
        let d = DateFormatter(); d.locale = es; d.dateFormat = formato; return d
    }
    private static let entera = f("yyyy-MM-dd HH:mm"), dia = f("yyyy-MM-dd"), hora_ = f("H:mm"), larga_ = f("EEEE d MMMM"),
        corta_ = f("EEE d MMM"), semana_ = f("EEEE"), mes_ = f("MMM"), mesEntero_ = f("LLLL yyyy")
    /// «2026-12-24T00:20:31.5…»: con segundos, para que dos mensajes del mismo minuto no se confundan.
    static func leeConSegundos(_ s: String) -> Date? {
        lee(s).map { $0.addingTimeInterval(s.count > 17 ? Double(s.dropFirst(17)) ?? 0 : 0) }
    }
    static func lee(_ s: String) -> Date? {
        let t = s.replacingOccurrences(of: "T", with: " ")
        return entera.date(from: String(t.prefix(16))) ?? dia.date(from: String(t.prefix(10)))
    }
    static func hora(_ d: Date) -> String { hora_.string(from: d) }
    /// «09:05», como lo quiere el panel.
    static func hora2(_ d: Date) -> String { String(format: "%02d:%02d", cal.component(.hour, from: d), cal.component(.minute, from: d)) }
    static func larga(_ d: Date) -> String { larga_.string(from: d) }
    static func corta(_ d: Date) -> String { corta_.string(from: d) }
    static func mesEntero(_ d: Date) -> String { mesEntero_.string(from: d) }
    static func mes(_ d: Date) -> String { mes_.string(from: d) }
    static func iso(_ d: Date) -> String { dia.string(from: d) }
    static func diaSemana(_ d: Date) -> String { semana_.string(from: d) }
    static func navidad(_ t: Date) -> Bool {
        let c = Fechas.cal.dateComponents([.month, .day], from: t);
        return c.month == 12 && (c.day ?? 0) >= 8 || c.month == 1 && (c.day ?? 9) <= 6
    }
    static func dias(de a: Date, a b: Date) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
    }
    /// Cuántas semanas hay de la de `a` a la de `b`.
    static func semanas(de a: Date, a b: Date) -> Int {
        let l = { (d: Date) in cal.dateInterval(of: .weekOfYear, for: d)!.start }
        return Int((Double(dias(de: l(a), a: l(b))) / 7).rounded())
    }
    static func duracion(_ min: Int) -> String {
        min < 60 ? "\(min) min" : min % 60 == 0 ? "\(min / 60) h" : "\(min / 60) h \(min % 60)"
    }
}

enum Texto {
    /// «a, b y c»
    static func y(_ l: [String]) -> String { l.count < 2 ? l.joined() : l.dropLast().joined(separator: ", ") + " and " + l.last! }
    static func sinEmoji(_ s: String) -> String {
        var t = Substring(s)
        while let c = t.first, !(c.isLetter || c.isNumber || "¿¡«(".contains(c)) { t = t.dropFirst() }
        return String(t)
    }
    static func partir(_ s: String) -> (String, String) {
        var t = sinEmoji(limpio(s))
        if let r = t.range(of: #"\s*\(\d+ (h|min)( \d+)?\)$"#, options: .regularExpression) { t.removeSubrange(r) }
        guard let r = t.range(of: #"(?i)(?<!\bexam)(?<!\bmidterm): | — "#, options: .regularExpression) else { return (t, "") }
        return (String(t[..<r.lowerBound]), String(t[r.upperBound...]))
    }
    /// «EXAMEN FINAL de Cálculo» → «Examen final de Cálculo»
    static func sinGritar(_ s: String) -> String {
        guard let r = s.range(of: #"^(\p{Lu}{4,} )?EXAM\b"#, options: .regularExpression) else { return s }
        return mayuscula(s[r].lowercased()) + s[r.upperBound...]
    }
    /// «EXAMEN FINAL de Óptica» → «Óptica»
    static func examenDe(_ s: String) -> String {
        guard let r = s.range(of: #"^((final|practical|mock|oral|written) )?(exam|midterm)(:| of| in| on| for) (the )?"#, options: [.regularExpression, .caseInsensitive]),
            r.upperBound < s.endIndex
        else { return sinGritar(s.replacingOccurrences(of: #" ((final|practical|mock|oral|written) )?(exam|midterm)$"#, with: "", options: [.regularExpression, .caseInsensitive])) }
        return mayuscula(String(s[r.upperBound...]))
    }
    /// Lo que contesta Claude, con sus puntos y sus negritas en vez de guiones y asteriscos.
    static func bonito(_ s: String) -> AttributedString {
        let t = s.replacingOccurrences(of: #"(?m)^(\s*)[-*] "#, with: "$1•  ", options: .regularExpression)
        return (try? AttributedString(markdown: t, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(t)
    }
    /// Sin las marcas de Markdown («el `for` desde la base»), para donde se pinta tal cual.
    static func limpio(_ s: String) -> String { s.replacingOccurrences(of: #"`|\*\*"#, with: "", options: .regularExpression) }
    static func mayuscula(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
    static func mes(_ d: Date) -> String { String(Fechas.mesEntero(d).prefix { $0 != " " }) }
    /// «40» o «12,5»: sin el «,0» de sobra.
    static func peso(_ n: Double) -> String { n == n.rounded() ? "\(Int(n))" : coma(n) }
    /// «iphone-remoto» → «iPhone remoto», para leerlo.
    static func proyecto(_ s: String) -> String {
        mayuscula(s.replacingOccurrences(of: "-", with: " ")).replacingOccurrences(of: "Ursa os", with: "UrsaOS").replacingOccurrences(
            of: "Iphone", with: "iPhone"
        ).replacingOccurrences(of: "Economico", with: "Economico").replacingOccurrences(of: "Videos", with: "Videos")
    }
    static func coma(_ n: Double) -> String { String(format: "%.1f", n).replacingOccurrences(of: ".", with: ".") }
    static func sinTildes(_ s: String) -> String { s.folding(options: .diacriticInsensitive, locale: Fechas.es) }
    /// ¿Es un examen? Lo dice cómo empieza: «Examen de Óptica».
    static func esExamen(_ s: String) -> Bool { s.range(of: #"^(final |practical |oral |midterm )?(exam|midterm)\b|^(?!(study|revis|review|prep|practi[cs]|book|regist|sign|print|mark|check|buy|pay|mock)\w*\b).*\b(exam|midterm)$"#, options: [.regularExpression, .caseInsensitive]) != nil }
    static func normal(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Fechas.es) }
    /// ¿Es una pregunta para Claude o algo que apuntar?
    /// Algo que se le pide a Claude, no que se apunta: «recuérdame…», «pasa Álgebra a las cinco».
    static func esEncargo(_ s: String) -> Bool {
        normal(s.trimmingCharacters(in: .whitespacesAndNewlines)).range(
            of: #"^(remind me|let me know|alert me|warn me|tell me when|reschedule|swap)\b|^(move|push|put|bring|delay|postpone)\b.*\b(to|at|until|till|by|for|forward|back)\b.*(\d|\b(mon|tues|wednes|thurs|fri|satur|sun)day\b|today|tomorrow|tonight|week|noon|midday)"#,
            options: .regularExpression) != nil
    }
    static func esPregunta(_ s: String) -> Bool {
        let t = normal(s.trimmingCharacters(in: .whitespacesAndNewlines))
        return esEncargo(s) || t.hasPrefix("¿") || t.hasSuffix("?")
            || t.range(
                of: #"^(what|which|when|how|where|who|whose|why|can|could|should|do|does|did|is|are|am|will|have) "#,
                options: .regularExpression) != nil
    }
}

enum Saludo {
    static func de(_ t: Date) -> String {
        let quien = Persona.yo.nombre.isEmpty ? "" : ", " + Persona.yo.nombre
        switch Fechas.cal.component(.hour, from: t) {
        case 5..<14: return "Good morning" + quien
        case 14..<21: return "Good afternoon" + quien
        default: return "Good evening" + quien
        }
    }
}

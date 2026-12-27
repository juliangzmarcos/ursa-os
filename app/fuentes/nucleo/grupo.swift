// grupo.swift — el WhatsApp de clase (26 dic 2026): de un chat exportado, solo los recados (exámenes, entregas, aulas y clases que cambian).
// Los mensajes son de otras personas: se leen en la memoria de la app y se olvidan. No se guardan, no van al panel ni a Claude, y de quién dijo
// cada cosa no queda nada. Aquí están las cuentas: leer el chat, quedarse con los trozos que importan y comprobar cada recado contra lo que
// ponía. Quien lo entiende es la IA del aparato (ia-local.swift); si no la hay, unas reglas más sencillas.
import CryptoKit
import Foundation

/// Lo que se saca del chat. Es lo único que se guarda, hasta que se apunta o se descarta.
struct Recado: Codable, Equatable, Identifiable {
    enum Tipo: String, Codable, CaseIterable { case examen, entrega, aula, clase, otro }
    var tipo: Tipo, que: String, fecha: Date? = nil, conHora = false, donde = "", asig = "", dicho: Date
    var id: String { Grupo.huella(self) }
    /// Al organizador, que es quien lo coloca. Se dice de dónde sale: nadie lo ha confirmado.
    func paraApuntar(_ nombre: String) -> String {
        let trozos = [
            nombre.isEmpty ? nil : nombre, que, cuando.isEmpty ? nil : cuando, sitio.isEmpty ? nil : sitio,
        ].compactMap { $0 }
        return trozos.joined(separator: " · ") + " (from the class WhatsApp, said on \(Fechas.corta(dicho)); unconfirmed)"
    }
    /// El aula, si no va ya en la frase.
    var sitio: String {
        donde.isEmpty || Texto.normal(que).contains(Texto.normal(donde).replacingOccurrences(of: "room ", with: "")) ? "" : donde
    }
    var cuando: String { fecha.map { Fechas.corta($0) + (conHora ? ", \(Fechas.hora($0))" : "") } ?? "" }
}

enum Grupo {
    struct Linea: Equatable { let cuando: Date, texto: String }
    struct Chat: Equatable { var clave = "", mensajes = 0, lineas: [Linea] = [] }
    /// Lo que contesta la IA de uno de los mensajes, aún sin comprobar.
    struct Crudo: Equatable { var linea = 0, tipo = "", que = "" }

    // MARK: Leer el chat

    /// «[22/12/26, 18:40:12] Lara: …» (iPhone), «22/12/26, 18:40 - Lara: …» (Android) y «[18:40, 22/12/2026] Lara: …» (copiado del ordenador).
    private static let cabecera = regla(
        #"^\[?(?:(\d{1,4})[./-](\d{1,2})[./-](\d{1,4}),?\s+(\d{1,2})[:.](\d{2})(?:[:.]\d{2})?(?:\s*([ap])\.?\s*m\.?)?"#
            + #"|(\d{1,2})[:.](\d{2})(?:\s*([ap])\.?\s*m\.?)?,\s+(\d{1,4})[./-](\d{1,2})[./-](\d{1,4}))(?:\]\s*|\s+-\s+)"#)
    private static let sobra = regla(
        #"<(?:multimedia omitido|media omitted|adjunto:[^>]*|attached:[^>]*|se edit[oó] este mensaje\.?|this message was edited\.?)>"#
            + #"|\b(?:imagen|foto|audio|v[ií]deo|nota de v[ií]deo|sticker|gif|documento|tarjeta de contacto) omitid[oa]\b"#
            + #"|\b(?:image|photo|audio|video|video note|sticker|gif|document|contact card) omitted\b"#)
    private static let delSistema = regla(
        #"cifrados de extremo a extremo|end-to-end encrypted|^(?:se elimin[oó]|eliminaste) este mensaje|^this message was deleted|^you deleted this message"#
            + #"|^(?:llamada|videollamada|missed) |^(?:creaste|cre[oó]) (?:el|este) grupo|created (?:this )?group|se uni[oó] (?:usando|al grupo)|sali[oó] del grupo"#
    )
    static func regla(_ s: String) -> NSRegularExpression {
        // Están escritas aquí: si una falla, la ven las pruebas
        try! NSRegularExpression(pattern: s, options: [.anchorsMatchLines, .caseInsensitive])
    }
    static func hay(_ r: NSRegularExpression, _ s: String) -> Bool { r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }
    private static func cambia(_ r: NSRegularExpression, _ s: String, _ por: String) -> String {
        r.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: por)
    }
    private static let mencion = regla("@\u{2068}[^\u{2069}]*\u{2069}"), marcas = regla(#"[\u200E\u200F\u202A-\u202E\u2066-\u2069\uFEFF]"#),
        enlace = regla(#"https?://\S+|\bwww\.\S+"#), correo = regla(#"[\w.+-]+@[\w-]+(?:\.[\w-]+)+"#),
        telefono = regla(#"(?<![\d.])(?:\+\d[\d ()-]{6,}\d|[6-9]\d{2}(?:[ -]?\d{2}){3}|[6-9]\d{2}(?:[ -]?\d{3}){2}|\d{8,})(?![\d.])"#)

    /// Quién es quién no importa: ni nombres, ni teléfonos, ni correos llegan más allá de aquí.
    static func limpia(_ s: String) -> String {
        var x = cambia(sobra, s, "")
        for (r, por) in [(enlace, "a link"), (correo, "an email address"), (telefono, "a number")] { x = cambia(r, x, por) }
        return x.replacingOccurrences(of: #"^\s*[-–—•*·]+\s*"#, with: "", options: .regularExpression).split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    /// El chat, desde el día que se pida. nil si no lo es. Lo más nuevo, al final.
    static func lee(_ crudo: String, desde: (String) -> Date, ahora: Date) -> Chat? {
        let s = cambia(marcas, cambia(mencion, crudo, "someone"), ""), n = s as NSString
        let cabezas = cabecera.matches(in: s, range: NSRange(location: 0, length: n.length))
        guard let primera = cabezas.first else { return nil }
        let num = { (m: NSTextCheckingResult, i: Int) -> Int in
            m.range(at: i).location == NSNotFound ? -1 : Int(n.substring(with: m.range(at: i))) ?? -1
        }
        // Tres números: si es día/mes o mes/día lo dicen los que pasan de 12, y si no, que las fechas no vayan hacia atrás ni lleguen a mañana
        let copiado = { (m: NSTextCheckingResult) in m.range(at: 1).location == NSNotFound }
        let tres = cabezas.map { m in copiado(m) ? (num(m, 10), num(m, 11), num(m, 12)) : (num(m, 1), num(m, 2), num(m, 3)) }
        let dia = { (x: (Int, Int, Int), alReves: Bool) -> Int in  // 20270108, para compararlas sin hacer cuentas
            if x.0 > 31 { return x.0 * 10000 + x.1 * 100 + x.2 }
            let (d, m) = alReves ? (x.1, x.0) : (x.0, x.1)
            return (x.2 < 100 ? 2000 + x.2 : x.2) * 10000 + m * 100 + d
        }
        let bien = { (r: Bool) -> Bool in
            let l = tres.map { dia($0, r) },
                tope = Int(Fechas.iso(ahora.addingTimeInterval(86400)).replacingOccurrences(of: "-", with: "")) ?? 0
            return zip(l, l.dropFirst()).allSatisfy { $0 <= $1 } && (l.last ?? 0) <= tope
        }
        let alReves =
            tres.contains { $0.0 > 12 } ? false : tres.contains { $0.1 > 12 } ? true : !bien(false) && bien(true)
        let cuando = { (i: Int) -> Date? in
            let m = cabezas[i], x = dia(tres[i], alReves), k = copiado(m) ? 7 : 4, mes = x / 100 % 100
            var h = num(m, k); let r = m.range(at: k + 2)
            if r.location != NSNotFound { h = h % 12 + (n.substring(with: r).lowercased() == "p" ? 12 : 0) }
            guard (1...12).contains(mes), (1...31).contains(x % 100), (0..<24).contains(h) else { return nil }
            return Fechas.cal.date(from: DateComponents(year: x / 10000, month: mes, day: x % 100, hour: h, minute: num(m, k + 1)))
        }
        // El mismo chat empieza siempre igual, se llame como se llame el fichero
        let clave = SHA256.hash(
            data: Data(
                n.substring(with: NSRange(location: primera.range.location, length: min(160, n.length - primera.range.location))).utf8)
        )
        .prefix(6).map { String(format: "%02x", $0) }.joined()
        var chat = Chat(clave: clave); let limite = desde(clave)
        for i in cabezas.indices.reversed() {
            guard let c = cuando(i) else { continue }
            if c < limite { break }
            let a = NSMaxRange(cabezas[i].range), b = i + 1 < cabezas.count ? cabezas[i + 1].range.location : n.length,
                cuerpo = n.substring(with: NSRange(location: a, length: max(0, b - a)))
            // Quién lo dice se tira aquí mismo. Lo que no lleva nombre es de WhatsApp («Olga creó el grupo»)
            guard let p = cuerpo.range(of: ":"), cuerpo[..<p.lowerBound].count < 90, !cuerpo[..<p.lowerBound].contains("\n") else {
                continue
            }
            let texto = cuerpo[p.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
            if hay(delSistema, texto) { continue }
            // El delegado lo manda todo junto, en una lista: cada renglón cuenta como un mensaje
            let renglones = texto.split(whereSeparator: \.isNewline).map { limpia(String($0)) }.filter { $0.count > 1 }
            if renglones.isEmpty { continue }
            chat.mensajes += 1
            chat.lineas += renglones.reversed().map { Linea(cuando: c, texto: String($0.prefix(500))) }
        }
        chat.lineas.reverse()
        return chat
    }

    // MARK: Los trozos que importan

    private static let deUni = regla(
        #"\b(?:exam\w*|parcial\w*|final(?:es)?|quiz\w*|tests?|controles|control|recuperacion|revision|entreg\w*|deadline|due|plazos?|submi\w+|assignment\w*"#
            + #"|homework|deberes|trabajo|informe|memoria|proyecto|project|practicas?|labs?|laboratorio|aulas?|clases?|class(?:es)?|lectures?|rooms?|edificio"#
            + #"|horarios?|timetables?|cancel\w*|postpon\w*|suspend\w*|aplaz\w*|tutorias?|tutorials?|office hours|seminarios?|seminars?|presentaci\w+|presentation|moodle|campus|notas?|grades?|marks?|temario|syllabus|coursework|essay"#
            + #"|temas? \d|topics? \d|units? \d|chapters? \d|formulas?|calculadora|calculators?|cheat ?sheet|chuleta|hoja \d|ejercicios?|exercises?|problem set|profes?\w*|lecturer|teacher|asistencia|attendance|matricula\w*|secretaria)\b"#
    )
    /// Los mensajes que hablan de clase, con los de alrededor (la respuesta suele ir dos más abajo), en trozos que le quepan a la IA.
    static func trozos(_ l: [Linea], claves: [String] = []) -> [[Linea]] {
        let suyas =
            claves.isEmpty ? nil : regla(#"\b(?:"# + claves.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|") + ")")
        var van = Set<Int>()
        for (i, x) in l.enumerated() {
            let n = Texto.normal(x.texto)
            guard hay(deUni, n) || suyas.map({ hay($0, n) }) == true else { continue }
            van.insert(i)
            for paso in [-1, 1] {
                for k in 1...3 {
                    let j = i + k * paso
                    guard l.indices.contains(j), abs(l[j].cuando.timeIntervalSince(l[j - paso].cuando)) < 3600 else { break }
                    van.insert(j)
                }
            }
        }
        var salen: [[Linea]] = [], letras = 0, antes = -2
        for i in van.sorted() {
            let cabe = letras + l[i].texto.count < 1300 && (salen.last?.count ?? 0) < 12
            if antes == i - 1, cabe, l[i].cuando.timeIntervalSince(l[antes].cuando) < 7200 {
                salen[salen.count - 1].append(l[i]); letras += l[i].texto.count
            } else {
                salen.append([l[i]]); letras = l[i].texto.count
            }
            antes = i
        }
        return salen
    }
    /// Como lo lee la IA: numerado, con el día y la hora, y sin nombres.
    static func escrito(_ t: [Linea]) -> String {
        t.enumerated().map { "\($0 + 1). [\(Fechas.diaSemana($1.cuando)) \(Fechas.hora($1.cuando))] \($1.texto)" }.joined(separator: "\n")
    }

    // MARK: Comprobar cada recado

    private static let numeros = regla(#"\d+"#), pregunta = regla(#"[?¿]\s*\S{0,3}$"#),
        deseo = regla(#"\b(?:ojala|imagina\w*|estaria bien|seria la leche|quien pudiera|imagine|i wish|hopefully|would be (?:nice|great|cool))\b"#),
        cambioDeClase = regla(#"\b(?:no hay|no class|cancel\w*|suspend\w*|aplaz\w*|postpon\w*|se pasa|cambi\w+|chang\w+|mueve\w*|movido|moved|online)\b"#),
        ocio = regla(
            #"\b(?:cena\w*|comida|comer|fiesta\w*|cumple\w*|birras?|cerve\w*|quedada|futbol|padel|regalo|bizum|viaje|discoteca|botellon)\b"#
        ),
        risa = regla(#"(?:ja){2,}|(?:je){2,}|(?:ha){2,}|\bxd+\b|\blol\b|\blmao\b|jsjs"#),
        sitio = regla(
            #"\b(?:aula|sala|room|lab|laboratorio|edificio|building|despacho|a la|al|en la|en el|to) (?:aula )?([a-z]?\d+(?:\.[a-z]?\d+[a-z]?)+|(?<=(?:aula|sala|room|edificio|despacho) )[a-z]?\d+[a-z]?\b|magna)"#
        )
    /// El aula, si se dice. Si salen dos («del aula 1.2 a la 2.3»), la última.
    static func aula(_ s: String) -> String {
        let n = Texto.normal(s) as NSString
        return sitio.matches(in: n as String, range: NSRange(location: 0, length: n.length)).last.map {
            "room " + n.substring(with: $0.range(at: 1)).uppercased()
        } ?? ""
    }
    private static func cifras(_ s: String) -> [String] {
        let n = s as NSString
        return numeros.matches(in: s, range: NSRange(location: 0, length: n.length)).map {
            n.substring(with: $0.range).drop { $0 == "0" }.description
        }
    }
    /// Las palabras con contenido, por su raíz: «entregamos» y «entrega» son la misma.
    static func raices(_ s: String) -> Set<String> {
        let vacias: Set<String> = [
            "para", "este", "esta", "como", "pero", "sobre", "desde", "hasta", "with", "that", "this", "from", "tiene", "tienen", "sera",
            "sido", "hacer",
        ]
        return Set(
            Texto.normal(s).components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count > 3 && !vacias.contains($0) }.map
            { String($0.prefix(5)) })
    }
    private static func recorta(_ s: String, _ n: Int) -> String {
        guard s.count > n else { return s }
        let c = s.prefix(n); return (c.lastIndex(of: " ").map { String(c[..<$0]) } ?? String(c)) + "…"
    }

    /// Los mensajes que podrían llevar un recado: por esos se le pregunta a la IA, uno a uno, para que no se salte ninguno.
    static func candidatos(_ t: [Linea]) -> [Int] {
        t.indices.filter { i in
            let x = t[i].texto, n = Texto.normal(x)
            if hay(ocio, n), !hay(deExamen, n), !hay(deEntrega, n), aula(x).isEmpty { return false }
            return n.count > 6 && !hay(pregunta, x) && !hay(deseo, n)
                && (hay(deUni, n) || hay(cambioDeClase, n) || !aula(x).isEmpty || fecha(x, desde: t[i].cuando) != nil)
        }
    }
    /// ¿Merece la pena preguntarle a la IA por este trozo? Tarda un par de segundos con cada uno.
    static func interesa(_ t: [Linea]) -> Bool {
        candidatos(t).contains { i in
            let n = Texto.normal(t[i].texto)
            return hay(deExamen, n) || hay(deEntrega, n) || hay(cambioDeClase, n) || hay(sinFecha, n) || !aula(n).isEmpty
                || fecha(n, desde: t[i].cuando) != nil
        }
    }
    /// Un recado vale si lo que dice estaba en el chat: los números, todos, y las palabras, casi todas. Si no, se pone lo que ponía. La fecha y el
    /// aula no se le piden a la IA, que a veces se las inventa: salen de las palabras del mensaje.
    static func comprueba(_ x: Crudo, _ t: [Linea], ahora: Date, asigDe: (String) -> String) -> Recado? {
        let suya = x.linea - 1, valen = candidatos(t); guard valen.contains(suya) else { return nil }
        // «no, lo han movido al miércoles», y la IA cuenta el lunes de antes: vale lo que ponía
        let diasQue = diasDe(x.que),
            choca = { (i: Int) in
                let d = diasDe(t[i].texto); return !d.isEmpty && !diasQue.isSubset(of: d)
            }
        // A veces cuenta un mensaje con el número de otro: si no se parece al suyo, es del que más se parece
        let senas = { (s: String) in raices(s).union(cifras(s)) }, dichas = senas(x.que),
            casan = { (i: Int) in dichas.intersection(senas(t[i].texto)).count },
            otro = valen.max { casan($0) < casan($1) } ?? suya,
            i = dichas.isEmpty || choca(suya) || casan(suya) > 0 || casan(otro) * 2 < dichas.count ? suya : otro
        let todo = t.map(\.texto).joined(separator: " · "), que = raices(x.que)
        let fiel =
            !que.isEmpty && Set(cifras(x.que)).isSubset(of: Set(cifras(todo)))
            && Double(que.intersection(raices(todo)).count) >= Double(que.count) * 0.6 && !choca(i)
        return recado(fiel ? x.que : t[i].texto, t, i, ahora, asigDe, si: Recado.Tipo(rawValue: x.tipo) ?? .otro)
    }
    private static func recado(_ que: String, _ t: [Linea], _ i: Int, _ ahora: Date, _ asigDe: (String) -> String, si dice: Recado.Tipo?)
        -> Recado?
    {
        let l = t[i], n = Texto.normal(que), f = fecha(l.texto, desde: l.cuando),
            limpio = que.trimmingCharacters(in: .whitespaces.union(.init(charactersIn: ".,;·")))
        let tipo =
            hay(deExamen, n)
            ? .examen
            : hay(deEntrega, n) ? .entrega : hay(deClase, n) ? .clase : dice ?? (!aula(n).isEmpty ? .aula : hay(sinFecha, n) ? .otro : nil)
        guard let tipo, limpio.count > 3 else { return nil }
        // «no, el miércoles»: la asignatura es la de lo que se hablaba justo antes
        let asig = [que, l.texto, t[...i].reversed().map(\.texto).joined(separator: " · ")].lazy.map(asigDe).first { !$0.isEmpty } ?? ""
        let r = Recado(
            tipo: tipo, que: Texto.mayuscula(recorta(limpio, 140)), fecha: f?.0, conHora: f?.1 ?? false, donde: aula(l.texto), asig: asig,
            dicho: l.cuando)
        return vale(r, ahora) ? r : nil
    }
    private static func diasDe(_ s: String) -> Set<String> {
        let n = Texto.normal(s) as NSString
        return Set(
            semana.matches(in: n as String, range: NSRange(location: 0, length: n.length)).map { n.substring(with: $0.range(at: 1)) })
    }
    /// Lo que ya ha pasado no hace falta contarlo; y lo suelto, sin fecha ni sitio, solo si es de un examen, una entrega o una clase.
    static func vale(_ r: Recado, _ ahora: Date) -> Bool {
        if let f = r.fecha { return r.conHora ? f > ahora.addingTimeInterval(-3600) : Fechas.dias(de: ahora, a: f) >= 0 }
        return ahora.timeIntervalSince(r.dicho) < 21 * 86400
    }
    private static let
        deExamen = regla(
            #"\b(?:exam\w*|parcial\w*|quiz\w*|tests?|midterms?|finales|finals|the final|(?<!al )(?<!proyecto )final (?:exam|de (?!la |el |los |las |semana|curso|clase|mes|ano)\w+))\b"#
        ),
        deEntrega = regla(#"\b(?:entreg\w*|deadline|due|submi\w+|hand (?:it )?in|plazo|se cierra|cierran?|closes)\b"#),
        deClase = regla(#"\b(?:clases?|class|lecture|seminario|tutoria)\b"#),
        // Lo que importa aunque no lleve fecha: que salgan las notas, qué entra y qué se puede llevar
        sinFecha = regla(
            #"\b(?:subid\w+|colgad\w+|salid\w+|publicad\w+) (?:ya )?(?:las |la )?notas?\b|\b(?:marks|grades) (?:are )?(?:out|up|posted|published)\b|\bentran? (?:el |los |del |hasta |solo |tambien )*temas?\b|\bcovers? (?:only |up to )?(?:topics?|units?|chapters?)\b|\bse puede (?:llevar|usar|tener)\b|\b(?:you can|we can) (?:bring|use|have)\b"#
                + #"|\b(?:sin|con|dejan|llevad|traed) (?:la )?(?:calculadora|una hoja|hoja de|chuleta|formulario)|\b(?:no|with|without|bring) (?:an? |the |your )?(?:calculators?|formula sheet|notes)|\b(?:open|closed) book\b|\bcheat ?sheet\b"#
        )
    /// Lo que se ve sin IA, por el número de su mensaje: habla de un examen, una entrega o una clase, y lleva fecha, aula o que cambia. Va tal cual.
    static func conReglas(_ t: [Linea], ahora: Date, asigDe: (String) -> String) -> [Int: Recado] {
        candidatos(t).reduce(into: [:]) { salen, i in
            let n = Texto.normal(t[i].texto)
            guard !hay(risa, n), !hay(ocio, n), let r = recado(t[i].texto, t, i, ahora, asigDe, si: nil),
                r.fecha != nil || !r.donde.isEmpty || hay(cambioDeClase, n) || hay(sinFecha, n)
            else { return }
            salen[i + 1] = r
        }
    }
    /// Los de un trozo. La IA los cuenta mejor y encuentra más; pero lo que las reglas ven claro no lo puede tirar.
    static func recados(_ t: [Linea], ia: [Crudo]?, ahora: Date, asigDe: (String) -> String) -> [Recado] {
        var salen = conReglas(t, ahora: ahora, asigDe: asigDe)
        let suyos = (ia ?? []).compactMap { comprueba($0, t, ahora: ahora, asigDe: asigDe) }
        salen = salen.filter { r in !suyos.contains { mismo($0, r.value) } }
        return salen.sorted { $0.key < $1.key }.map(\.value) + suyos
    }

    // MARK: ¿Es el mismo? ¿Ya lo tenía?

    static func huella(_ r: Recado) -> String {
        [r.tipo.rawValue, r.asig, r.fecha.map(Fechas.iso) ?? "", raices(r.que).sorted().joined(separator: "-")].joined(separator: "|")
    }
    /// Lo mismo dicho dos veces. Con la misma fecha basta con que se parezcan; si uno no la dice, tienen que decir casi lo mismo.
    static func mismo(_ a: Recado, _ b: Recado) -> Bool {
        guard a.tipo == b.tipo || a.tipo == .otro || b.tipo == .otro, a.asig == b.asig || a.asig.isEmpty || b.asig.isEmpty else {
            return false
        }
        let (x, y) = (raices(a.que), raices(b.que)), comunes = Double(x.intersection(y).count)
        if let d = a.fecha, let e = b.fecha { return Fechas.iso(d) == Fechas.iso(e) && comunes >= Double(min(x.count, y.count)) * 0.5 }
        return comunes >= Double(max(x.count, y.count)) * 0.65 && comunes > 0
    }
    /// Sin repetidos: de los iguales se queda el último que se dijo, con la fecha o el sitio que tuviera el otro.
    static func junta(_ l: [Recado]) -> [Recado] {
        l.sorted { $0.dicho < $1.dicho }.reduce(into: [Recado]()) { salen, r in
            guard let i = salen.firstIndex(where: { mismo($0, r) }) else { salen.append(r); return }
            var x = r; let a = salen[i]
            if x.que.count < a.que.count * 2 / 3 { x.que = a.que }; if x.tipo == .otro { x.tipo = a.tipo }
            if x.fecha == nil { x.fecha = a.fecha; x.conHora = a.conHora }
            if x.donde.isEmpty { x.donde = a.donde }; if x.asig.isEmpty { x.asig = a.asig }
            salen[i] = x
        }.sorted { ($0.fecha ?? .distantFuture, $0.dicho) < ($1.fecha ?? .distantFuture, $1.dicho) }
    }
    /// Ya se decidió sobre él. Si ahora trae otra hora u otra aula, no: hay que volver a decirlo.
    static func yaDicho(_ a: Recado, _ r: Recado) -> Bool {
        let todo = { (x: Recado) in Set(cifras([x.que, x.donde, x.cuando].joined(separator: " "))) }
        return mismo(a, r) && todo(r).isSubset(of: todo(a))
    }
    enum EnAgenda: Equatable {
        case nada, ya
        case distinto(String)
    }
    private static let otroExamen = regla(
        #"\b(?:quiz\w*|parcial\w*|midterms?|control(?:es)?|tests?|revision|review|recuperacion|notas?)\b"#)
    /// Lo que dice el grupo, contra lo que ya está puesto: si es lo mismo, no hay nada que hacer; si no cuadra, se avisa.
    static func enAgenda(_ r: Recado, _ plazos: [Plazo], _ finales: [Final]) -> EnAgenda {
        guard !r.asig.isEmpty, r.tipo == .examen || r.tipo == .entrega else { return .nada }
        let esElFinal = r.tipo == .examen && !hay(otroExamen, Texto.normal(r.que))
        let cifrasDe = { (s: String) in Set(cifras(s)) }
        if esElFinal, let f = finales.first(where: { $0.asignatura == r.asig }),
            r.fecha == nil || abs(Fechas.dias(de: r.fecha!, a: f.fecha)) < 15
        {
            if let d = r.fecha, Fechas.iso(d) != Fechas.iso(f.fecha) { return .distinto("you have it on \(Fechas.corta(f.fecha))") }
            if r.fecha != nil, r.conHora, !f.hora.isEmpty, !f.hora.hasPrefix(Fechas.hora(r.fecha!)),
                !f.hora.hasPrefix(Fechas.hora2(r.fecha!))
            {
                return .distinto("you have it at \(f.hora)")
            }
            if !r.donde.isEmpty, !f.donde.isEmpty, cifrasDe(r.donde) != cifrasDe(f.donde) { return .distinto("you have it in \(f.donde)") }
            return r.fecha != nil || (!r.donde.isEmpty && !f.donde.isEmpty) ? .ya : .nada
        }
        guard let d = r.fecha else { return .nada }
        let suyos = plazos.filter {
            $0.asignatura == r.asig && (r.tipo == .examen ? $0.tipo == "examen" : $0.entrega) && abs(Fechas.dias(de: d, a: $0.fecha)) < 15
                && !(r.tipo == .examen && !esElFinal && Texto.normal($0.titulo).contains("final"))
        }
        guard let p = suyos.min(by: { abs($0.fecha.timeIntervalSince(d)) < abs($1.fecha.timeIntervalSince(d)) }) else { return .nada }
        return Fechas.iso(p.fecha) == Fechas.iso(d)
            ? .ya : .distinto("you have \(r.tipo == .examen ? "an exam" : "an assignment") on \(Fechas.corta(p.fecha))")
    }

    // MARK: «El viernes a las 9» → cuándo es

    private static let dias = ["domingo", "lunes", "martes", "miercoles", "jueves", "viernes", "sabado"],
        diasEn = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"],
        meses = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"],
        mesesEn = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    private static let
        deMes =
            "(ene(?:ro)?|feb(?:rero|ruary)?|mar(?:zo|ch)?|abr(?:il)?|apr(?:il)?|mayo?|jun(?:io|e)?|jul(?:io|y)?|ago(?:sto)?|aug(?:ust)?|sep(?:t|tiembre|tember)?"
            + "|set(?:iembre)?|oct(?:ubre|ober)?|nov(?:iembre|ember)?|dic(?:iembre)?|dec(?:ember)?|jan(?:uary)?)",
        diaMes = regla(#"\b(\d{1,2})(?:st|nd|rd|th|º)?(?: de | of | )?"# + deMes + #"\b"#),
        // «mar 12» es martes 12: con el mes delante, solo en inglés
        mesDia = regla(
            #"\b(jan(?:uary)?|feb(?:ruary)?|march|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?) (\d{1,2})(?:st|nd|rd|th)?\b(?![:.]\d)"#
        ),
        barras = regla(#"(?<![\d./:-])(\d{1,2})[/-](\d{1,2})(?:[/-](\d{2,4}))?(?![\d/.-])"#),
        semana = regla(
            #"\b(domingo|lunes|martes|miercoles|jueves|viernes|sabado|sunday|monday|tuesday|wednesday|thursday|friday|saturday|(?:lun|mar|mie|jue|vie|sab|dom)\b\.?(?! de)|(?:mon|tues?|wed|thu(?:rs?)?|fri|sat|sun)\b\.?(?= (?:the )?\d))(?: dia)?"#
                + #"(?: (?:the )?(\d{1,2})(?:st|nd|rd|th)?\b(?![:.]\d))?"#),
        elDia = regla(
            #"\b(?:el dia|dia|el|para el|on the) (\d{1,2})(?:st|nd|rd|th)?\b(?![:.,]\d|\s*(?:de la|h\b|%|/|puntos|ejercicios|hojas|temas))"#
        ),
        contados = regla(
            #"\b(?:temas?|ejercicios?|problemas?|apartados?|paginas?|hojas?|capitulos?|units?|chapters?|preguntas?|exercises?)\b"#),
        deTalATal = regla(#"\b(?:de|from) (\d{1,2})(?:[:.](\d{2}))? (?:a|to) (\d{1,2})(?:[:.]\d{2})?\b"#),
        hora = regla(
            #"\b(?:a las?|at|around|before|until|from|sobre las|antes de las|hasta las|desde las|de|by) (\d{1,2})(?:[:.](\d{2}))?(?:\s*h\b)?(?:\s*(?:(am|pm)\b|y (media|cuarto)\b))?(?:\s*(?:de|por) la (manana|tarde|noche))?"#
                + #"|\b(\d{1,2})[:.](\d{2})\s*(am|pm)?\b(?:\s*(?:de|por) la (manana|tarde|noche))?|\b(\d{1,2})\s*(am|pm|h)\b"#)

    /// Cuándo es lo que dice un mensaje, contado desde el día en que se escribió. true si lleva hora.
    static func fecha(_ texto: String, desde t: Date) -> (Date, Bool)? {
        let
            s = Texto.normal(texto).replacingOccurrences(
                of: #"\bpasado manana\b|\b(?:the )?day after tomorrow\b"#, with: "pasadomanana", options: .regularExpression),
            n = s as NSString,
            todo = NSRange(location: 0, length: n.length)
        let g = { (m: NSTextCheckingResult, i: Int) -> String? in
            m.range(at: i).location == NSNotFound ? nil : n.substring(with: m.range(at: i))
        }
        let hoy = Fechas.cal.startOfDay(for: t), dentro = { (k: Int) in Fechas.cal.date(byAdding: .day, value: k, to: hoy)! }
        let deMesYDia = { (m: Int, d: Int, a: Int?) -> Date? in
            guard (1...12).contains(m), (1...31).contains(d) else { return nil }
            let y = Fechas.cal.component(.year, from: t)
            guard let x = Fechas.cal.date(from: DateComponents(year: a.map { $0 < 100 ? 2000 + $0 : $0 } ?? y, month: m, day: d)),
                Fechas.cal.component(.day, from: x) == d
            else { return nil }
            // «el 9 de enero», dicho en diciembre
            return a == nil && x < dentro(-60) ? Fechas.cal.date(byAdding: .year, value: 1, to: x) : x
        }
        let mes = { (x: String) in
            let k = String(x.prefix(3)); return (meses.firstIndex(of: k) ?? mesesEn.firstIndex(of: k) ?? (k == "set" ? 8 : -1)) + 1
        }
        var dia: Date?
        if let m = diaMes.firstMatch(in: s, range: todo), let d = Int(g(m, 1)!) {
            guard let x = deMesYDia(mes(g(m, 2)!), d, nil) else { return nil }  // «el 30 de febrero» no es ningún día
            dia = x
        }
        if dia == nil, let m = mesDia.firstMatch(in: s, range: todo), let d = Int(g(m, 2)!) { dia = deMesYDia(mes(g(m, 1)!), d, nil) }
        if dia == nil, let m = barras.firstMatch(in: s, range: todo), let d = Int(g(m, 1)!), let k = Int(g(m, 2)!) {
            dia = deMesYDia(k, d, g(m, 3).flatMap(Int.init))
        }
        let suelto = { (d: Int) -> Date? in  // «el 9»: el de este mes o, si ya pasó, el del que viene
            guard (1...31).contains(d) else { return nil }
            return (0..<3).compactMap { k -> Date? in
                let c = Fechas.cal.dateComponents(
                    [.year, .month],
                    from: Fechas.cal.date(
                        byAdding: .month, value: k, to: Fechas.cal.date(from: Fechas.cal.dateComponents([.year, .month], from: hoy))!)!)
                let x = Fechas.cal.date(from: DateComponents(year: c.year, month: c.month, day: d))
                return x.flatMap { Fechas.cal.component(.day, from: $0) == d ? $0 : nil }
            }.first { $0 >= hoy }
        }
        if dia == nil, let m = semana.firstMatch(in: s, range: todo),
            let dicho = g(m, 1).map({ $0.replacingOccurrences(of: ".", with: "") }),  // «sáb. 16»
            let k = dias.firstIndex(where: { $0.hasPrefix(dicho.prefix(6)) }) ?? diasEn.firstIndex(where: { $0.hasPrefix(dicho.prefix(3)) })
        {
            if let d = g(m, 2).flatMap({ Int($0) }), let x = suelto(d), Fechas.cal.component(.weekday, from: x) == k + 1 {
                dia = x
            } else {
                let falta = (k + 1 - Fechas.cal.component(.weekday, from: t) + 7) % 7
                // «el lunes», dicho un lunes, es el que viene
                dia = dentro(falta == 0 && s.range(of: #"\b(este|hoy|this|today)\b"#, options: .regularExpression) == nil ? 7 : falta)
            }
        }
        if dia == nil {
            if s.contains("pasadomanana") {
                dia = dentro(2)
            } else if s.range(of: #"(?<!la )(?<!por la )(?<!de )\bmanana\b|\btomorrow\b|\btmrw\b"#, options: .regularExpression) != nil {
                dia = dentro(1)
            } else if s.range(of: #"\b(hoy|today|esta (tarde|noche|manana)|tonight)\b"#, options: .regularExpression) != nil {
                dia = dentro(0)
            }
        }
        // «entran los temas 1 a 6, el 7 no»: ahí, un número suelto no es un día
        if dia == nil, let m = elDia.firstMatch(in: s, range: todo), let d = Int(g(m, 1)!),
            n.substring(with: m.range).contains("dia") || !hay(contados, s)
        {
            dia = suelto(d)
        }
        guard let dia else { return nil }
        if !hay(contados, s), let m = deTalATal.firstMatch(in: s, range: todo), let a = Int(g(m, 1)!), let b = Int(g(m, 3)!),
            (7..<22).contains(a), (a + 1...a + 6).contains(b)
        {
            return (Fechas.cal.date(bySettingHour: a, minute: g(m, 2).flatMap { Int($0) } ?? 0, second: 0, of: dia)!, true)
        }
        for m in hora.matches(in: s, range: todo) {
            var h = -1, min = 0, tarde = "", hayMarca = false
            if let x = g(m, 1) {
                h = Int(x)!; min = g(m, 2).flatMap { Int($0) } ?? (g(m, 4) == "media" ? 30 : g(m, 4) == "cuarto" ? 15 : 0);
                tarde = g(m, 3) ?? g(m, 5) ?? ""
                hayMarca = !n.substring(with: m.range).hasPrefix("de ") || g(m, 2) != nil || !tarde.isEmpty  // «de 9 temas» no es una hora
                if n.substring(with: m.range).hasPrefix("by "), g(m, 2) == nil, tarde.isEmpty { hayMarca = false }
            } else if let x = g(m, 6) {
                h = Int(x)!; min = Int(g(m, 7)!)!; tarde = g(m, 8) ?? g(m, 9) ?? ""; hayMarca = true
            } else if let x = g(m, 10) {
                h = Int(x)!; tarde = g(m, 11) == "h" ? "" : g(m, 11)!; hayMarca = true
            }
            guard hayMarca, (0..<25).contains(h), (0..<60).contains(min) else { continue }
            if ["pm", "tarde", "noche"].contains(tarde), h < 12 {
                h += 12
            } else if ["am", "manana"].contains(tarde), h == 12 {
                h = 0
            } else if tarde.isEmpty, (1...7).contains(h) {
                h += 12
            }  // a las 5, sin más, es por la tarde
            if h == 24 { h = 23; min = 59 }
            return (Fechas.cal.date(bySettingHour: h, minute: min, second: 0, of: dia)!, true)
        }
        return (dia, false)
    }

    // MARK: El fichero

    /// El texto de lo que exporta WhatsApp: un .txt, o un .zip con el .txt dentro. De las fotos y los audios, ni mirar.
    static func texto(de d: Data) -> String? {
        let t = d.starts(with: [0x50, 0x4B]) ? Zip.texto(d) : d
        return t.flatMap { $0.count > 80_000_000 ? nil : String(data: $0, encoding: .utf8) ?? String(data: $0, encoding: .utf16) }
    }
}

/// Lo justo de un .zip: sacar el .txt. (Foundation no los abre, y así vale también en el iPhone.)
enum Zip {
    static func texto(_ d: Data) -> Data? {
        let b = [UInt8](d.suffix(66_000)),
            n2 = { (x: Data, i: Int) -> Int in i + 2 <= x.count ? Int(x[x.startIndex + i]) | Int(x[x.startIndex + i + 1]) << 8 : -1 },
            n4 = { (x: Data, i: Int) -> Int in i + 4 <= x.count ? n2(x, i) | n2(x, i + 2) << 16 : -1 }
        guard b.count > 22,
            let fin = (0...(b.count - 22)).reversed().first(where: {
                b[$0] == 0x50 && b[$0 + 1] == 0x4B && b[$0 + 2] == 5 && b[$0 + 3] == 6
            })
        else { return nil }
        let base = d.count - b.count + fin
        var i = n4(d, base + 16), mejor: (nombre: String, metodo: Int, largo: Int, entero: Int, donde: Int)?
        for _ in 0..<max(0, n2(d, base + 10)) {
            guard i >= 0, i + 46 <= base, n4(d, i) == 0x0201_4B50 else { break }
            let ln = n2(d, i + 28),
                nombre = String(decoding: d[(d.startIndex + i + 46)..<min(d.endIndex, d.startIndex + i + 46 + ln)], as: UTF8.self)
            if nombre.lowercased().hasSuffix(".txt"), mejor == nil || nombre.hasSuffix("_chat.txt") {
                mejor = (nombre, n2(d, i + 10), n4(d, i + 20), n4(d, i + 24), n4(d, i + 42))
            }
            i += 46 + ln + n2(d, i + 30) + n2(d, i + 32)
        }
        guard let x = mejor, x.donde >= 0, x.donde + 30 <= d.count, x.entero < 80_000_000, n4(d, x.donde) == 0x0403_4B50 else { return nil }
        let a = x.donde + 30 + n2(d, x.donde + 26) + n2(d, x.donde + 28)
        guard x.largo > 0, a + x.largo <= d.count else { return nil }
        let dentro = d[(d.startIndex + a)..<(d.startIndex + a + x.largo)]
        return x.metodo == 0 ? Data(dentro) : x.metodo == 8 ? try? (Data(dentro) as NSData).decompressed(using: .zlib) as Data : nil
    }
}

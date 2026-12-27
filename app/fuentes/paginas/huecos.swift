// huecos.swift — cuando la hora de un rato de estudio ha pasado y no se ha empezado (24 dic 2026): empezar con solo 10 minutos, o pasarlo
// a un rato que de verdad esté libre. Lo que se le atraganta es empezar, no estudiar: aquí no se reprocha nada, se dan dos salidas.
import SwiftUI

enum Huecos {
    /// Cuándo se estudia: mañana y tarde, dejando la comida. En minutos desde las 0:00.
    static let ratos = [(9 * 60 + 30, 14 * 60 + 15), (15 * 60 + 30, 21 * 60 + 30)]
    static let margen = 10  // entre una cosa y la siguiente

    /// El primer rato libre de ese día donde quepa, de cuarto en cuarto de hora. Hoy, desde dentro de 10 minutos.
    static func primero(_ minutos: Int, _ d: Date, _ dia: Dia, _ t: Date, menos: Evento? = nil, desde: Date? = nil) -> Date? {
        let c = Fechas.cal, cero = c.startOfDay(for: d), limite = max(t.addingTimeInterval(600), desde ?? .distantPast)
        let ocupado = dia.conHora(d).filter { $0.id != menos?.id }.map {
            ($0.inicio.addingTimeInterval(Double(-margen * 60)), $0.fin.addingTimeInterval(Double(margen * 60)))
        }
        for (a, b) in ratos {
            for m in stride(from: a, through: b - minutos, by: 15) {
                let i = cero.addingTimeInterval(Double(m * 60)), f = i.addingTimeInterval(Double(minutos * 60))
                if i >= limite, !ocupado.contains(where: { $0.0 < f && $0.1 > i }) { return i }
            }
        }
        return nil
    }
    /// Hasta tres sitios: el primero de hoy, otro más tarde y el primero del siguiente día que se pueda. Los días sin estudiar, no.
    static func para(_ e: Evento, _ dia: Dia, _ t: Date) -> [Date] {
        let c = Fechas.cal, n = max(15, e.minutos)
        var res: [Date] = []
        if let a = primero(n, t, dia, t, menos: e) {
            res.append(a)
            if let b = primero(n, t, dia, t, menos: e, desde: a.addingTimeInterval(5400)) { res.append(b) }
        }
        for i in 1...4 {
            let d = c.date(byAdding: .day, value: i, to: t)!
            // de más allá no se sabe qué hay
            guard c.startOfDay(for: d) <= (dia.eventos + dia.siguientes).map(\.inicio).max() ?? t, !descansa(d, dia) else { continue }
            if let a = primero(n, d, dia, t, menos: e) { res.append(a); break }
        }
        return res.filter { $0 != e.inicio }
    }
    /// «hueco de hora y media para el dentista» → 90 y «El dentista». nil si no está pidiendo un hueco.
    static func pide(_ q: String) -> (minutos: Int, que: String)? {
        let t = Texto.normal(q)
        guard t.contains(#/\b(gaps?|slots?|free (time|hours?)|(hours?|minutes?|mins?|h) free)\b/#) || t.contains(#/\bwhen (am i|can i|do i have)\b.*(\d|hour|while|free)/#) else { return nil }
        let para = q.range(of: " for ", options: .caseInsensitive) ?? q.range(of: " to ", options: .caseInsensitive), que = para.map { String(q[$0.upperBound...]) } ?? ""
        return (
            cuanto(Texto.normal(para.map { String(q[..<$0.lowerBound]) } ?? q)), Texto.mayuscula(que.trimmingCharacters(in: .whitespaces))
        )
    }
    /// Cuánto rato dice, en minutos; sin decirlo, una hora.
    static func cuanto(_ t: String) -> Int {
        let letras = ["one": 1, "an": 1, "two": 2, "three": 3, "four": 4], y = t.contains("and a half") ? 30 : 0
        let min: Int
        if let r = t.firstMatch(of: #/(\d{1,2})\s?h(?:ours?|rs?)?\b\s?(?:and )?(\d{1,2})?/#) {
            min = Int(r.1)! * 60 + (r.2.flatMap { Int($0) } ?? y)
        } else if let r = t.firstMatch(of: #/(\d{1,2})h(\d{2})/#) {
            min = Int(r.1)! * 60 + Int(r.2)!
        } else if let r = t.firstMatch(of: #/\b(\d{2,3})\b/#) {
            min = Int(r.1)!
        } else if t.contains("half an hour") {
            min = 30
        } else if let r = t.firstMatch(of: #/\b(one|an|two|three|four) hours?/#) {
            min = letras[String(r.1)]! * 60 + y
        } else {
            min = 60 + y
        }
        return Swift.min(300, max(15, min))
    }
    /// Los próximos sitios donde cabe, uno por día, hasta donde se ve el calendario.
    static func libres(_ minutos: Int, _ dia: Dia, _ t: Date, cuantos: Int = 3) -> [Date] {
        let hasta = (dia.eventos + dia.siguientes).map(\.inicio).max() ?? t
        return Array(
            (0..<10).lazy.compactMap { i -> Date? in
                let d = Fechas.cal.date(byAdding: .day, value: i, to: t)!
                return Fechas.cal.startOfDay(for: d) <= hasta ? primero(minutos, d, dia, t) : nil
            }.prefix(cuantos))
    }
    static func descansa(_ d: Date, _ dia: Dia) -> Bool {
        dia.camino.libres.contains(Fechas.iso(d))
            || dia.delDia(d).contains { $0.todoElDia && Texto.normal($0.crudo).contains("no study") }
    }
    /// «hoy a las 18:30», «mañana a las 10:00», «el sáb 26 a las 10:00».
    static func como(_ d: Date, _ t: Date) -> String {
        let n = Fechas.dias(de: t, a: d)
        // De madrugada «mañana» no se sabe cuál es: se dice el día
        let que =
            Fechas.cal.component(.hour, from: t) < 5 || n > 1
            ? "\(String(Fechas.diaSemana(d).prefix(3))) \(Fechas.cal.component(.day, from: d))" : n == 0 ? "today" : "tomorrow"
        return "\(que) at \(Fechas.hora(d))"
    }
}

extension Dia {
    /// El rato de estudio de hoy que ya tenía que haber empezado y no ha empezado, ni con Claude ni en papel.
    func sinEmpezar(_ t: Date, papel: Date?) -> Evento? {
        let ya = marcados(t)
        return estudio(t).last { e in
            e.inicio.addingTimeInterval(600) <= t
                && ![ultimoUni, papel].compactMap { $0 }.contains { $0 >= e.inicio.addingTimeInterval(-600) } && !ya.contains(e.id)
        }
    }
    /// Los ratos de hoy con su ✓ en el camino. Si hay dos de la misma asignatura y uno hecho, el primero: la hora no vale, que se mueven.
    private func marcados(_ t: Date) -> Set<String> {
        let hoy = Fechas.iso(t)
        var res: Set<String> = [], quedan: [String: Int] = [:]
        for b in camino.bloques where b.hecho && Fechas.iso(b.fecha) == hoy { quedan[b.asig, default: 0] += 1 }
        for e in estudio(t) where quedan[e.asignatura, default: 0] > 0 { quedan[e.asignatura]! -= 1; res.insert(e.id) }
        return res
    }
    /// Lo de estudiar de hoy cuya hora ya ha pasado y no está hecho, y cuánto le falta. Lo que lleve hoy cuenta, sea a la hora que sea.
    func pendiente(_ t: Date, papel: Int) -> (evento: Evento, minutos: Int)? { pendientes(t, papel: papel).first }
    func pendientes(_ t: Date, papel: Int) -> [(evento: Evento, minutos: Int)] {
        var res: [(evento: Evento, minutos: Int)] = []
        let ya = marcados(t), ratos = estudio(t)
        var lleva = max(0, estudiado + papel - ratos.filter { ya.contains($0.id) }.reduce(0) { $0 + $1.minutos })
        for e in ratos where e.fin <= t && !ya.contains(e.id) {
            if e.minutos - lleva >= 10 { res.append((e, e.minutos - lleva)) }
            lleva = max(0, lleva - e.minutos)
        }
        return res
    }
}

// mes.swift — el mes entero (24 dic 2026): los exámenes y los plazos primero, y abajo de cada día, cuánto estudio hay puesto.
import SwiftUI

struct VistaMes: View {
    @Environment(Modelo.self) var m
    @Binding var mes: Bool
    let abrir: (Date) -> Void  // ir a la semana de ese día
    @State private var salto = 0
    @State private var datos: [String: Semana] = [:]
    @State private var fallo: String?
    private var uno: Date { Fechas.cal.date(byAdding: .month, value: salto, to: Fechas.cal.dateInterval(of: .month, for: m.ahora)!.start)! }
    private var clave: String { String(Fechas.iso(uno).prefix(7)) }

    /// De lunes a domingo, las semanas que tocan ese mes.
    static func dias(_ uno: Date) -> [Date] {
        let c = Fechas.cal, ini = c.dateInterval(of: .weekOfYear, for: uno)!.start,
            ultimo = c.date(byAdding: .day, value: -1, to: c.date(byAdding: .month, value: 1, to: uno)!)!
        let n = (Fechas.dias(de: ini, a: ultimo) / 7 + 1) * 7
        return (0..<n).map { c.date(byAdding: .day, value: $0, to: ini)! }
    }
    var body: some View {
        let dias = Self.dias(uno), s = datos[clave].map { m.discreto ? $0.paraEnsenar : $0 },
            min =
                s.map { x in
                    x.eventos.filter {
                        $0.tipo == "estudio" && Fechas.cal.isDate($0.inicio, equalTo: uno, toGranularity: .month) && $0.fin > m.ahora
                    }.reduce(0) { $0 + $1.minutos }
                } ?? 0
        HStack(alignment: .center, spacing: 8) {
            Titulo(Texto.mayuscula(Fechas.mesEntero(uno)), min > 0 ? "\(Fechas.duracion(min)) of study to come" : "")
            Spacer()
            SemanaOMes(mes: $mes)
            Button {
                salto -= 1
            } label: {
                Image(systemName: "chevron.left")
            }.buttonStyle(BotonMini()).help("Previous month").accessibilityLabel("Previous month")
            Button("This one") { salto = 0 }.buttonStyle(BotonMini()).disabled(salto == 0)
            Button {
                salto += 1
            } label: {
                Image(systemName: "chevron.right")
            }.buttonStyle(BotonMini()).help("Next month").accessibilityLabel("Next month")
        }
        if let fallo { Label(fallo, systemImage: "exclamationmark.triangle").foregroundStyle(Tono.plazo) }
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(dias.prefix(7), id: \.self) {
                    Text(Texto.mayuscula(String(Fechas.diaSemana($0).prefix(3)))).font(.system(size: 12, weight: .medium)).foregroundStyle(
                        .secondary
                    ).frame(maxWidth: .infinity)
                }
            }.padding(.bottom, 8)
            ForEach(0..<dias.count / 7, id: \.self) { f in
                HStack(spacing: 0) {
                    ForEach(dias[(f * 7)..<(f * 7 + 7)], id: \.self) { d in
                        DiaDelMes(
                            dia: d, semana: s ?? Semana(), ahora: m.ahora, fuera: !Fechas.cal.isDate(d, equalTo: uno, toGranularity: .month)
                        ) { abrir(d) }
                        .overlay(alignment: .top) { Rectangle().fill(Tono.linea).frame(height: 0.5) }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .padding(14).carta().overlay { if s == nil && fallo == nil { ProgressView() } }
        .task(id: "\(clave) \(m.dia.generado?.timeIntervalSince1970 ?? 0)") {
            do { datos[clave] = try await Panel.mes(clave); fallo = nil } catch is CancellationError {} catch {
                if !Task.isCancelled && datos[clave] == nil { fallo = error.localizedDescription }
            }
        }
    }
}

private struct DiaDelMes: View {
    let dia: Date, semana: Semana, ahora: Date, fuera: Bool, abrir: () -> Void
    @State private var encima = false

    /// Lo del día, lo importante primero: exámenes, plazos y lo demás por horas. Lo que dura varios días, solo donde empieza la semana.
    private var cosas: [(texto: String, color: Color, fuerte: Bool)] {
        let evs = semana.eventos.filter { $0.esDe(dia) }, pl = semana.plazos.filter { Fechas.cal.isDate($0.fecha, inSameDayAs: dia) }
        let lunes = Fechas.cal.component(.weekday, from: dia) == 2
        let ex = pl.filter { $0.tipo == "examen" }, suyos = Set(ex.map { Texto.normal($0.titulo).prefix(24) })
        let corto = { (t: String) in
            "🎓 " + t.replacingOccurrences(of: #"^(Final exam|Practical exam|Mock exam|Exam)(:| of| in| on)? "#, with: "", options: .regularExpression)
        }
        var todas: [(texto: String, color: Color, fuerte: Bool)] = ex.map { (corto($0.titulo), Tono.examen, true) }
        for e in evs where e.tipo == "examen" && !suyos.contains(Texto.normal(e.titulo).prefix(24)) {
            todas.append((corto(e.titulo), Tono.examen, true))
        }
        for e in evs where e.todoElDia && e.tipo != "examen" && (!e.deVariosDias || lunes || Fechas.cal.isDate(e.inicio, inSameDayAs: dia))
        {
            todas.append((e.titulo, Tono.de(e.tipo), true))
        }
        for p in pl where p.tipo != "examen" { todas.append((p.titulo, p.tipo == "personal" ? Tono.personal : Tono.plazo, false)) }
        for e in evs where !e.todoElDia && e.tipo != "examen" {
            todas.append(("\(Fechas.hora(e.inicio)) \(e.titulo)", Tono.de(e.tipo), false))
        }
        return todas
    }
    var body: some View {
        let hoy = Fechas.cal.isDate(dia, inSameDayAs: ahora), ya = Fechas.dias(de: ahora, a: dia) < 0, c = cosas,
            min = semana.eventos.filter { $0.tipo == "estudio" && $0.esDe(dia) }.reduce(0) { $0 + $1.minutos }
        Button(action: abrir) {
            GeometryReader { g in
                let caben = max(0, Int((g.size.height - 40) / 19)), n = c.count > caben ? max(0, caben - 1) : c.count
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Fechas.cal.component(.day, from: dia))").font(
                        .system(size: 13, weight: hoy ? .bold : .medium).monospacedDigit()
                    ).foregroundStyle(hoy ? AnyShapeStyle(Tono.sobre) : AnyShapeStyle(.primary))
                        .frame(width: 24, height: 24).background { if hoy { Circle().fill(Tono.examen) } }
                    ForEach(Array(c.prefix(n).enumerated()), id: \.offset) { _, x in
                        HStack(spacing: 4) {
                            if !x.fuerte { Circle().fill(x.color).frame(width: 6, height: 6) }
                            Text(x.texto).font(.system(size: 11, weight: x.fuerte ? .semibold : .regular)).lineLimit(1).foregroundStyle(
                                x.fuerte ? AnyShapeStyle(x.color.mix(with: .primary, by: 0.35)) : AnyShapeStyle(.primary))
                        }
                        .padding(.horizontal, x.fuerte ? 5 : 1).frame(
                            maxWidth: .infinity, minHeight: 17, maxHeight: 17, alignment: .leading
                        ).background(x.fuerte ? x.color.opacity(0.16) : .clear, in: .rect(cornerRadius: Estilo.radio(5)))
                    }
                    if c.count > n {
                        Text("+\(c.count - n) more").font(.system(size: 10.5)).foregroundStyle(.secondary).padding(.leading, 2)
                    }
                    Spacer(minLength: 0)
                    if min > 0 {
                        Capsule().fill(Tono.estudio.opacity(0.75)).frame(
                            width: max(8, (g.size.width - 14) * CGFloat(Swift.min(min, 360)) / 360), height: 4
                        ).help("\(Fechas.duracion(min)) of study")
                    }
                }
                .padding(7).frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
            }
            .background(encima ? Tono.acento.opacity(0.07) : Fechas.cal.isDateInWeekend(dia) ? Color.primary.opacity(0.025) : .clear)
            .contentShape(.rect)
            .opacity(fuera ? 0.35 : ya ? 0.6 : 1)
        }
        .buttonStyle(.plain).onHover { encima = $0 }
        .accessibilityLabel(
            Texto.mayuscula(Fechas.larga(dia))
                + (c.isEmpty ? "" : ": " + c.map { $0.texto.replacingOccurrences(of: "🎓 ", with: "Exam: ") }.joined(separator: ", ")))
    }
}

// widgets.swift — lo que se ve en el escritorio del Mac y en la pantalla del iPhone sin abrir la app: tu día, la cuenta atrás y el estudio
// (24 dic 2026; rehechos el 25). Aquí, el dibujo; quién lo pinta y cada cuánto, en app/widgets/. Nada de mente: el escritorio lo ve
// cualquiera.
import SwiftUI

enum Talla: String, CaseIterable { case chico, medio, grande, tira, redondo, linea }

/// Lo primero que se lee: cuándo, qué y el detalle, cada cosa en su renglón.
struct Resumen: Equatable {
    var arriba: String, titulo: String, detalle: String
    var avance: Double?  // de lo que está pasando ahora
}

extension Evento {
    /// «Programación, bloque 1» → «Programación» y «Bloque 1»: así lo importante cabe entero.
    var enDos: (nombre: String, parte: String) {
        guard
            let r = titulo.range(
                of: #", (block|step|part|topic|unit|class|session|review) .+$"#, options: [.regularExpression, .caseInsensitive])
        else { return (titulo, "") }
        return (String(titulo[..<r.lowerBound]), Texto.mayuscula(String(titulo[r].dropFirst(2))))
    }
}

extension Dia {
    /// Lo que viene después de lo de ahora, hoy y mañana, hasta llenar los renglones que hay. Lo de varios días no: ya se sabe.
    func quedan(_ t: Date, _ sitio: Int) -> [(titulo: String, evs: [Evento])] {
        let manana = Fechas.cal.date(byAdding: .day, value: 1, to: t)!
        let sueltos = { (d: Date) in delDia(d).filter { $0.todoElDia && !$0.deVariosDias } }
        let hoy = Array((sueltos(t) + conHora(t).filter { $0.inicio > t }).prefix(sitio)),
            libres = sitio - hoy.count - (hoy.isEmpty ? 0 : 1)
        let otros = Array((sueltos(manana) + conHora(manana)).prefix(max(0, libres)))
        return [("Today", hoy), ("Tomorrow", otros)].filter { !$0.1.isEmpty }
    }
    /// Los exámenes que vienen, también los de fuera de la uni.
    func examenes(_ t: Date) -> [Plazo] { plazos.filter { $0.tipo == "examen" && $0.dias(t) >= 0 } }
    /// «Examen final de Química» → «Química»; «Examen práctico de guitarra en Soria» → «Guitarra en Soria».
    static func corto(_ p: Plazo) -> String {
        Texto.mayuscula(
            p.titulo.replacingOccurrences(
                of: #"^(Final exam|Practical exam|Exam|Midterm)(:| of| in| on)? | (final |practical )?(exam|midterm)$"#, with: "", options: [.regularExpression, .caseInsensitive]))
    }
    /// Cuándo cambia lo que dice el widget: cada diez minutos un rato, y al empezar y acabar cada cosa.
    func momentos(_ t: Date) -> [Date] {
        let paso = (0..<13).map { t.addingTimeInterval(Double($0) * 600) },
            cortes =
                delDia(t).filter { !$0.todoElDia }.flatMap { [$0.inicio, $0.fin] } + [
                    Fechas.cal.startOfDay(for: t.addingTimeInterval(86400))
                ]
        return Array(Set(paso + cortes.filter { $0 > t && $0 < t.addingTimeInterval(86400) })).sorted()
    }

    /// Lo mismo que `titular`, en tres renglones y sin que la hora parta el nombre.
    func resumen(_ t: Date, papel: Int) -> Resumen {
        let hoy = conHora(t)
        if let e = hoy.first(where: { $0.inicio <= t && t < $0.fin }) {
            let (nombre, parte) = e.enDos
            return Resumen(
                arriba: "Now", titulo: nombre,
                detalle: Texto.mayuscula([parte, "until \(Fechas.hora(e.fin))"].filter { !$0.isEmpty }.joined(separator: ", ")),
                avance: t.timeIntervalSince(e.inicio) / max(60, e.fin.timeIntervalSince(e.inicio)))
        }
        if let e = hoy.first(where: { $0.inicio > t }) {
            let (nombre, parte) = e.enDos
            return Resumen(
                arriba: "At \(Fechas.hora(e.inicio))", titulo: nombre,
                detalle: [parte, Texto.mayuscula(e.detalle)].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        let (a, b) = titular(t, papel: papel)
        if a.hasPrefix("Still to do: "), let e = pendiente(t, papel: papel)?.evento {
            return Resumen(
                arriba: "Still to do", titulo: e.enDos.nombre, detalle: [e.enDos.parte, b].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        if a.hasPrefix("Today: ") { return Resumen(arriba: "Today", titulo: String(a.dropFirst(5)), detalle: b) }
        return Resumen(arriba: Texto.mayuscula(Fechas.diaSemana(t)), titulo: a, detalle: b)
    }
    /// Lo que lleva preparado de una asignatura: pasos hechos de los que hay hasta el examen.
    func preparado(_ asig: String) -> (hechos: Int, de: Int)? {
        let b = camino.bloques.filter { $0.asig == asig }
        return asig.isEmpty || b.isEmpty ? nil : (b.filter(\.hecho).count, b.count)
    }
}

// ---------------------------------------------------------------- piezas

/// «11:30  Programación», con las horas en su columna para que todo quede alineado.
private struct Renglon: View {
    let e: Evento
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Group {
                if e.todoElDia {
                    Image(systemName: Tono.icono(e.tipo)).font(.system(size: 9.5)).foregroundStyle(Tono.de(e.tipo))
                } else {
                    Text(Fechas.hora(e.inicio)).monospacedDigit().foregroundStyle(Tono.de(e.tipo))
                }
            }
            .font(.system(size: 12, weight: .semibold)).fixedSize().frame(width: 38, alignment: .leading)
            Text(e.enDos.nombre).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
        }
    }
}

private struct Rotulo: View {
    let texto: String
    init(_ t: String) { texto = t }
    var body: some View { Text(texto).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1) }
}

// ---------------------------------------------------------------- tu día

struct WidgetDia: View {
    let dia: Dia, ahora: Date, papel: Int, talla: Talla
    var body: some View {
        let r = dia.resumen(ahora, papel: papel), luego = dia.conHora(ahora).filter { $0.inicio > ahora }
        switch talla {
        case .chico: portada(r, titulo: 20, luego: r.avance == nil ? luego.dropFirst().first : luego.first)
        case .medio:
            HStack(spacing: 0) {
                portada(r, titulo: 19, luego: nil).frame(width: 158)
                lista(5).padding(.horizontal, 12).padding(.vertical, 14).frame(
                    maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        case .grande:
            VStack(alignment: .leading, spacing: 0) {
                portada(r, titulo: 24, luego: nil).frame(height: 112)
                VStack(alignment: .leading, spacing: 10) {
                    let cosas = dia.cosas.filter { !$0.privada && !$0.pasada(ahora) }.prefix(3)
                    if !cosas.isEmpty {
                        VStack(alignment: .leading, spacing: 7) {
                            Rotulo("Today, in order")
                            ForEach(Array(cosas.enumerated()), id: \.offset) { i, c in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text("\(i + 1)").font(.system(size: 11, weight: .bold)).foregroundStyle(
                                        i == 0 ? Tono.sobre : .secondary
                                    )
                                    .frame(width: 18, height: 18)
                                    .background(i == 0 ? AnyShapeStyle(Tono.acento) : AnyShapeStyle(Tono.suave), in: .circle)
                                    Text(c.titulo).font(.system(size: 13, weight: i == 0 ? .semibold : .medium)).lineLimit(1)
                                }
                            }
                        }
                        Divider()
                    }
                    lista(cosas.count == 3 ? 4 : cosas.isEmpty ? 8 : 5)
                }
                .padding(.horizontal, 16).padding(.vertical, 14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        case .tira:
            VStack(alignment: .leading, spacing: 1) {
                Text(r.arriba).font(.caption.weight(.semibold)).opacity(0.75)
                Text(r.titulo).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                if !r.detalle.isEmpty { Text(r.detalle).font(.caption).lineLimit(1).opacity(0.85) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .redondo, .linea:
            Label(luego.first.map { "\(Fechas.hora($0.inicio)) \($0.enDos.nombre)" } ?? r.titulo, systemImage: "sun.max").lineLimit(1)
        }
    }
    /// Lo de hoy y lo de mañana. Lo que ya dice la portada no se repite.
    private func lista(_ sitio: Int) -> some View {
        let q = dia.quedan(ahora, sitio)
        return VStack(alignment: .leading, spacing: 7) {
            if q.isEmpty { Text("Nothing else with a time").font(.system(size: 12)).foregroundStyle(.secondary) }
            ForEach(q, id: \.titulo) { g in
                Rotulo(g.titulo).padding(.top, g.titulo == q.first?.titulo ? 0 : 3)
                ForEach(g.evs) { Renglon(e: $0) }
            }
            Spacer(minLength: 0)
        }
    }
    private func portada(_ r: Resumen, titulo: CGFloat, luego: Evento?) -> some View {
        let oso: CGFloat = talla == .grande ? 78 : 56
        return VStack(alignment: .leading, spacing: 3) {
            Text(r.arriba).font(.system(size: talla == .grande ? 13 : 12, weight: .semibold)).opacity(0.85).lineLimit(1)
            Text(r.titulo).font(.rotulo(titulo, .bold)).lineLimit(2).minimumScaleFactor(0.7)
            if !r.detalle.isEmpty { Text(r.detalle).font(.system(size: talla == .grande ? 13 : 12)).opacity(0.9).lineLimit(2) }
            Spacer(minLength: 0)
            Group {
                if let a = r.avance {
                    Barrita2(valor: a)
                } else if let e = luego {
                    Text("Then, \(e.enDos.nombre)").font(.system(size: 11, weight: .medium)).opacity(0.8).lineLimit(2)
                }
            }
            .padding(.trailing, Estilo.conOsos ? oso + 6 : 0)
        }
        .foregroundStyle(Estilo.ficha.sobreDibujo).padding(.horizontal, talla == .grande ? 16 : 14).padding(.vertical, 14)
        .padding(.leading, 0).padding(.trailing, talla == .grande && Estilo.conOsos ? oso : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { Portada(ahora: ahora) }
        .overlay(alignment: .bottomTrailing) {
            OsoAsomado(ahora: ahora, quien: dia.disfraz(ahora), contento: r.avance != nil).frame(width: oso).padding(
                .trailing, talla == .grande ? 16 : 8)
        }
        .clipped()
    }
}

/// Lo que va de lo de ahora, sobre la portada.
private struct Barrita2: View {
    let valor: Double
    var body: some View {
        GeometryReader { g in
            Pastilla().fill(Estilo.ficha.sobreDibujo.opacity(0.25)).overlay(alignment: .leading) {
                Pastilla().fill(Estilo.ficha.sobreDibujo).frame(width: max(6, g.size.width * min(1, valor)))
            }
        }.frame(height: 6).padding(.bottom, 3)
    }
}

// ---------------------------------------------------------------- la cuenta atrás

struct WidgetFinales: View {
    let dia: Dia, ahora: Date, talla: Talla
    var body: some View {
        let ex = dia.examenes(ahora)
        if let p = ex.first {
            let d = p.dias(ahora)
            switch talla {
            case .redondo:
                VStack(spacing: -3) {
                    Text("\(d)").font(.system(size: 24, weight: .bold, design: .rounded));
                    Text(d == 1 ? "day" : "days").font(.system(size: 10, weight: .medium))
                }
            case .linea: Label("\(Dia.corto(p)), \(p.falta(ahora))", systemImage: "graduationcap").lineLimit(1)
            case .tira:
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(ex.prefix(3)) { x in
                        HStack {
                            Text(Dia.corto(x)).lineLimit(1); Spacer(minLength: 4);
                            Text("\(x.dias(ahora)) d").fontWeight(.bold).monospacedDigit()
                        }.font(.system(size: 13))
                    }
                }
            case .chico: elPrimero(p, d)
            case .medio:
                tabla(ex.prefix(4)).padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, maxHeight: .infinity)
            case .grande:
                VStack(alignment: .leading, spacing: 14) {
                    tabla(ex.prefix(4)).frame(height: 38 * CGFloat(min(4, ex.count)))
                    Divider()
                    calendario(ex)
                }
                .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        } else {
            Text(talla == .redondo ? "0" : "No exams in sight").font(.system(size: 13)).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).padding(8)
        }
    }
    private func color(_ p: Plazo) -> Color { p.asignatura.isEmpty ? Tono.plazo : Camino.color(p.asignatura, dia.asignaturas) }

    private func elPrimero(_ p: Plazo, _ d: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(d)").font(.system(size: 52, weight: .heavy)).monospacedDigit().foregroundStyle(
                    d <= 7 ? AnyShapeStyle(Tono.examen) : AnyShapeStyle(color(p)))
                Text(d == 1 ? "day" : "days").font(.system(size: 15, weight: .semibold)).foregroundStyle(.secondary)
            }
            .padding(.top, -8)
            Spacer(minLength: 0)
            Text(Dia.corto(p)).font(.system(size: 15, weight: .bold)).lineLimit(2).minimumScaleFactor(0.8)
            Text(
                [Texto.mayuscula(Fechas.corta(p.fecha)), p.hora.components(separatedBy: "–")[0]].filter { !$0.isEmpty }.joined(
                    separator: ", ")
            ).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1).padding(.top, 2)
            if let x = dia.preparado(p.asignatura) {
                Barrita(trozos: [(Double(x.hechos) / Double(x.de), color(p))], alto: 6).padding(.top, 8)
            }
        }
        .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    /// Una fila por examen: los días, cuál es y cuánto lleva preparado.
    private func tabla(_ l: ArraySlice<Plazo>) -> some View {
        VStack(spacing: 0) {
            ForEach(l) { p in
                let d = p.dias(ahora)
                HStack(spacing: 12) {
                    Text("\(d)").font(.system(size: 23, weight: .heavy)).monospacedDigit().foregroundStyle(d <= 7 ? Tono.examen : color(p))
                        .frame(width: 36, alignment: .trailing)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Dia.corto(p)).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        Text(Texto.mayuscula(Fechas.corta(p.fecha))).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if let x = dia.preparado(p.asignatura) {
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("\(x.hechos) of \(x.de)").font(.system(size: 10.5, weight: .medium)).monospacedDigit().foregroundStyle(
                                .secondary)
                            Barrita(trozos: [(Double(x.hechos) / Double(x.de), color(p))], alto: 5).frame(width: 74)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
    }
    /// Las semanas que quedan hasta el último: cada examen en su color y un punto los días de estudiar.
    private func calendario(_ ex: [Plazo]) -> some View {
        let c = Fechas.cal, lunes = c.dateInterval(of: .weekOfYear, for: ahora)!.start,
            semanas = min(5, max(3, Fechas.semanas(de: ahora, a: ex.last!.fecha) + 1))
        let por = Dictionary(ex.map { (Fechas.iso($0.fecha), $0) }, uniquingKeysWith: { a, _ in a }),
            estudia = Set(dia.camino.bloques.map { Fechas.iso($0.fecha) })
        return VStack(spacing: 5) {
            HStack(spacing: 0) {
                ForEach(Array("MTWTFSS".enumerated()), id: \.offset) { _, l in
                    Text(String(l)).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            ForEach(0..<semanas, id: \.self) { s in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        let d = c.date(byAdding: .day, value: s * 7 + i, to: lunes)!, k = Fechas.iso(d),
                            hoy = c.isDate(d, inSameDayAs: ahora), pasado = d < c.startOfDay(for: ahora)
                        ZStack {
                            if let p = por[k] { Circle().fill(color(p)) } else if hoy { Circle().strokeBorder(Tono.acento, lineWidth: 1.8) }
                            Text("\(c.component(.day, from: d))").font(.system(size: 11.5, weight: hoy || por[k] != nil ? .bold : .medium))
                                .monospacedDigit().foregroundStyle(por[k] != nil ? Tono.sobre : pasado ? .secondary : .primary).opacity(
                                    pasado ? 0.45 : 1)
                            if por[k] == nil && !pasado && estudia.contains(k) {
                                Circle().fill(Tono.estudio).frame(width: 3.5, height: 3.5).offset(y: 9.5)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }
}

// ---------------------------------------------------------------- el estudio

struct WidgetEstudio: View {
    let dia: Dia, ahora: Date, papel: [String: Int], talla: Talla
    var body: some View {
        let hoy = papel[Fechas.iso(ahora)] ?? 0, meta = dia.estudio(ahora).reduce(0) { $0 + $1.minutos }, hecho = dia.estudiado + hoy,
            falta = dia.pendiente(ahora, papel: hoy)?.evento, sig = falta ?? dia.proximoEstudio(ahora)
        switch talla {
        case .medio, .grande:
            HStack(spacing: 20) {
                loDeHoy(meta, hecho, sig).frame(width: 124, alignment: .leading); semana(hecho)
            }
            .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        case .redondo:
            Gauge(value: min(1, meta > 0 ? Double(hecho) / Double(meta) : 0)) {
                Image(systemName: "book.fill")
            } currentValueLabel: {
                Image(systemName: "book.fill")
            }.gaugeStyle(.accessoryCircularCapacity)
        case .tira, .linea:
            Label(
                falta.map { "Still to do: \($0.enDos.nombre)" } ?? sig.map {
                    "\(Texto.mayuscula(Huecos.como($0.inicio, ahora))): \($0.enDos.nombre)"
                } ?? "No study today", systemImage: "book.fill"
            ).lineLimit(2)
        case .chico: loDeHoy(meta, hecho, sig).padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
    /// El anillo con lo que lleva dentro y, debajo, qué toca.
    private func loDeHoy(_ meta: Int, _ hecho: Int, _ sig: Evento?) -> some View {
        let listo = hecho > 0 && hecho >= meta
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                AnilloLiso(valor: meta > 0 ? Double(hecho) / Double(meta) : hecho > 0 ? 1 : 0, color: Tono.estudio, grosor: 7) {
                    Image(systemName: listo ? "checkmark" : "book.fill").font(.system(size: 16, weight: .bold)).foregroundStyle(
                        Tono.estudio)
                }
                .padding(3.5).frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 0) {
                    Text(hecho > 0 ? Fechas.duracion(hecho) : meta > 0 ? Fechas.duracion(meta) : "Free").font(
                        .system(size: 16, weight: .bold)
                    ).lineLimit(1).minimumScaleFactor(0.7)
                    Text(
                        listo && meta > 0
                            ? "done!"
                            : hecho > 0 ? (meta > 0 ? "of \(Fechas.duracion(meta))" : "bonus") : meta > 0 ? "for today" : "for today"
                    ).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if let e = sig {
                Text(e.enDos.nombre).font(.system(size: 14, weight: .bold)).lineLimit(2).minimumScaleFactor(0.8)
                Text(
                    [
                        e.enDos.parte,
                        e.fin < ahora
                            ? "when you can"
                            : Fechas.cal.isDate(e.inicio, inSameDayAs: ahora)
                                ? Fechas.hora(e.inicio) : String(Fechas.corta(e.inicio).prefix(6)),
                    ].filter { !$0.isEmpty }.joined(separator: " · ")
                )
                .font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1).padding(.top, 2).frame(
                    maxWidth: .infinity, alignment: .leading)
            } else {
                Text("Nothing in sight").font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }
    private func semana(_ hecho: Int) -> some View {
        let ds = dia.semanaDeEstudio(ahora, papel: papel, hoy: hecho),
            tope = Double(max(60, ds.map { max($0.hecho, $0.previsto) }.max() ?? 60)), suma = ds.reduce(0) { $0 + $1.hecho }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Rotulo("This week"); Spacer(minLength: 4);
                if suma > 0 {
                    Text(Fechas.duracion(suma)).font(.system(size: 12, weight: .bold)).foregroundStyle(Tono.estudio).lineLimit(1)
                }
            }
            GeometryReader { g in
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(ds) { d in
                        let alto = { (m: Int) in max(5, (g.size.height - 19) * Double(m) / tope) }
                        VStack(spacing: 5) {
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: Estilo.radio(5)).fill(
                                    Tono.estudio.opacity(d.previsto + d.hecho > 0 ? 0.2 : 0.09)
                                ).frame(height: alto(max(d.previsto, d.hecho)))
                                if d.hecho > 0 {
                                    RoundedRectangle(cornerRadius: Estilo.radio(5)).fill(Tono.estudio).frame(height: alto(d.hecho))
                                }
                            }
                            Text(String(Fechas.diaSemana(d.fecha).prefix(1)).uppercased()).font(
                                .system(size: 10, weight: d.esHoy ? .heavy : .medium)
                            ).foregroundStyle(d.esHoy ? AnyShapeStyle(Tono.acento) : AnyShapeStyle(.secondary)).frame(height: 14)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
    }
}

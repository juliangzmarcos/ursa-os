// semana.swift — la semana por horas, como en el panel: los plazos arriba, cada cosa en su sitio y una raya en la hora que es.
// Lo suyo se arrastra a otra hora y en un hueco se pone algo nuevo (mover.swift). Y el mes entero, en mes.swift.
import SwiftUI

struct VistaSemana: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @State private var salto = 0
    @State private var otra: Semana?
    @State private var fallo: String?
    @AppStorage("verMes") private var mes = false

    private var lunes: Date {
        let l = Fechas.cal.dateInterval(of: .weekOfYear, for: m.ahora)!.start
        return Fechas.cal.date(byAdding: .day, value: 7 * salto, to: l)!
    }
    @ViewBuilder private var flechas: some View {
        Button {
            salto -= 1
        } label: {
            Image(systemName: "chevron.left")
        }.buttonStyle(BotonMini()).help("Semana anterior").accessibilityLabel("Semana anterior")
        Button("Esta") { salto = 0 }.buttonStyle(BotonMini()).disabled(salto == 0)
        Button {
            salto += 1
        } label: {
            Image(systemName: "chevron.right")
        }.buttonStyle(BotonMini()).help("Semana siguiente").accessibilityLabel("Semana siguiente")
    }
    var body: some View {
        let dias = (0..<7).map { Fechas.cal.date(byAdding: .day, value: $0, to: lunes)! }
        var s = Semana()
        if salto == 0 {
            s.eventos = m.dia.eventos; s.plazos = m.dia.plazosSemana
        } else if let otra {
            s = m.discreto ? otra.paraEnsenar : otra
        }
        let min = s.eventos.filter { $0.tipo == "estudio" && !$0.todoElDia }.reduce(0) { $0 + $1.minutos }
        s.eventos = m.conMudanza(s.eventos)
        return VStack(alignment: .leading, spacing: 14) {
            if movil {  // las flechas, aquí: al lado del título no caben en todos los mundos
                HStack(spacing: 8) {
                    SemanaOPlazos(); Spacer(minLength: 0); flechas
                }.padding(.horizontal, 16)
            }
            if m.dia.sinCalendario { SinCalendario().padding(.horizontal, movil ? 16 : 0) }
            if mes && !movil {
                VistaMes(mes: $mes) { d in
                    salto = Fechas.semanas(de: m.ahora, a: d); mes = false
                }
            } else {
                HStack(alignment: .center, spacing: 8) {
                    Titulo(
                        salto == 0 ? "Esta semana" : salto == 1 ? "La semana que viene" : "Semana del \(Fechas.corta(dias[0]))",
                        min > 0 ? "\(Fechas.duracion(min)) de estudio puestas" : "")
                    Spacer(minLength: 0)
                    if !movil {
                        SemanaOMes(mes: $mes); flechas
                    }
                }
                .padding(.horizontal, movil ? 16 : 0)
                #if os(macOS)
                    if salto == 0 { AvisoDeRevision() }
                #endif
                if let fallo { Label(fallo, systemImage: "exclamationmark.triangle").foregroundStyle(Tono.plazo) }
                if movil {
                    SemanaEnLista(dias: dias, semana: s, ahora: m.ahora).overlay {
                        if salto != 0 && otra == nil && fallo == nil { ProgressView() }
                    }
                } else {
                    Calendario(dias: dias, semana: s, ahora: m.ahora).padding(14).carta().overlay {
                        if salto != 0 && otra == nil && fallo == nil { ProgressView() }
                    }
                    Leyenda()
                }
            }
        }
        .padding(movil ? .top : .all, movil ? 16 : 24)  // en el iPhone, la lista llega a los bordes y pasa por debajo de las pestañas
        .task(id: "\(salto) \(m.propuesto?.estado == "hecho" || m.propuesto?.estado == "deshecho" ? m.propuesto!.estado : "")") {
            guard salto != 0 else { fallo = nil; return }
            if m.propuesto == nil { otra = nil }  // tras un cambio, sin parpadeo
            do { otra = try await Panel.semana(lunes); fallo = nil } catch is CancellationError {} catch {
                if !Task.isCancelled {
                    fallo = movil ? error.localizedDescription : "No puedo ver esa semana: el panel de UrsaOS está parado."
                }
            }
        }
    }
}

/// En el iPhone, la semana y los plazos comparten pestaña.
struct SemanaOPlazos: View {
    @Environment(Modelo.self) var m
    var body: some View {
        UnaDeVarias("Semana o plazos", [false, true], Binding(get: { m.seccion == .plazos }, set: { m.seccion = $0 ? .plazos : .semana })) {
            $0 ? "Plazos" : "Semana"
        }
    }
}

/// Siete columnas no caben en un iPhone: los días uno debajo de otro, desde hoy. Los que no tienen nada, no salen.
struct SemanaEnLista: View {
    let dias: [Date], semana: Semana, ahora: Date
    var body: some View {
        let quedan = dias.filter { Fechas.dias(de: ahora, a: $0) >= 0 }, van = quedan.isEmpty ? dias : quedan  // una semana pasada, entera
        let llenos = van.filter { d in
            semana.eventos.contains { $0.esDe(d) } || semana.plazos.contains { Fechas.cal.isDate($0.fecha, inSameDayAs: d) }
        }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if llenos.isEmpty { Label("Nada puesto", systemImage: "checkmark.seal").foregroundStyle(.secondary) }
                ForEach(llenos, id: \.self) { d in
                    let n = Fechas.dias(de: ahora, a: d), evs = semana.eventos.filter { $0.esDe(d) },
                        pl = semana.plazos.filter { Fechas.cal.isDate($0.fecha, inSameDayAs: d) }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(
                            (n == 0 ? "Hoy, " : n == 1 ? "Mañana, " : "")
                                + (n == 0 || n == 1 ? Fechas.larga(d) : Texto.mayuscula(Fechas.larga(d)))
                        ).font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(n == 0 ? AnyShapeStyle(Tono.examen) : AnyShapeStyle(.secondary))
                        Tarjeta {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(evs.filter(\.todoElDia)) { e in
                                    ConFicha {
                                        e.ficha
                                    } etiqueta: {
                                        tira(e.titulo, Tono.de(e.tipo))
                                    }
                                }
                                ForEach(pl) { p in
                                    ConFicha {
                                        p.ficha(ahora)
                                    } etiqueta: {
                                        tira(
                                            "🚩 " + p.titulo + (p.detalle.isEmpty ? "" : ": " + p.detalle),
                                            p.tipo == "examen" ? Tono.examen : Tono.plazo)
                                    }
                                }
                                ForEach(evs.filter { !$0.todoElDia }) { e in
                                    ConFicha {
                                        e.ficha
                                    } etiqueta: {
                                        FilaEvento(e: e, ahora: ahora)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }
    private func tira(_ t: String, _ c: Color) -> some View {
        Text(t).font(.callout.weight(.semibold)).lineLimit(2).multilineTextAlignment(.leading).foregroundStyle(
            c.mix(with: .primary, by: 0.35)
        ).padding(.horizontal, 10).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading).background(c.opacity(0.14), in: .rect(cornerRadius: Estilo.radio(8)))
    }
}

/// Arriba, a la derecha: la semana por horas o el mes entero.
struct SemanaOMes: View {
    @Binding var mes: Bool
    var body: some View {
        UnaDeVarias("Semana o mes", [false, true], $mes.animation(.snappy)) { $0 ? "Mes" : "Semana" }.padding(.trailing, 6)
    }
}

/// Qué es cada color. En los mundos de una sola tinta no hay nada que explicar.
private struct Leyenda: View {
    private var hace: Bool { Set(Estilo.ficha.tipos.values.map { $0.resolve(in: EnvironmentValues()) }).count > 4 }
    var body: some View { if hace { puntos } }
    private var puntos: some View {
        HStack(spacing: 16) {
            ForEach(["clase", "plazo", "examen", "estudio", "deporte", "personal", "familia"], id: \.self) { t in
                HStack(spacing: 5) {
                    Circle().fill(Tono.de(t)).frame(width: 8, height: 8); Text(Tono.nombre(t)).lineLimit(1)
                }
            }
        }
        .font(.callout).foregroundStyle(.secondary)
    }
}

struct Calendario: View {
    @Environment(Modelo.self) var m
    let dias: [Date], semana: Semana, ahora: Date
    @State private var arrastre: (e: Evento, a: Date)?  // lo que lleva cogido
    private let margen: CGFloat = 40

    /// Las horas que se ven: de 9 a 21 como poco, desde lo primero que haya y hasta una hora después de lo último, para poder arrastrarlo a más tarde.
    static func horas(_ evs: [Evento]) -> (Int, Int) {
        let c = evs.filter { !$0.todoElDia }, h = { (d: Date) in Fechas.cal.component(.hour, from: d) }
        let a = c.map { h($0.inicio) }.min() ?? 9
        let b =
            c.map {
                Fechas.cal.isDate($0.inicio, inSameDayAs: $0.fin)
                    ? h($0.fin) + (Fechas.cal.component(.minute, from: $0.fin) > 0 ? 1 : 0) : 24
            }.max() ?? 21
        return (max(6, min(9, a)), min(24, max(21, b + 1)))
    }
    var body: some View {
        let (h0, h1) = Self.horas(semana.eventos), n = CGFloat(h1 - h0)
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                Color.clear.frame(width: margen, height: 1)
                ForEach(dias, id: \.self) { d in
                    let hoy = Fechas.cal.isDate(d, inSameDayAs: ahora)
                    VStack(spacing: 2) {
                        Text(Fechas.diaSemana(d).prefix(3)).font(.system(size: 12)).foregroundStyle(
                            hoy ? AnyShapeStyle(Tono.examen) : AnyShapeStyle(.secondary))
                        Text("\(Fechas.cal.component(.day, from: d))").font(.system(size: 17, weight: .semibold).monospacedDigit())
                            .foregroundStyle(hoy ? AnyShapeStyle(Tono.sobre) : AnyShapeStyle(.primary))
                            .frame(width: 30, height: 30).background { if hoy { Circle().fill(Tono.examen) } }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            // Lo que dura varios días (un viaje), en una sola tira
            ForEach(semana.eventos.filter(\.deVariosDias)) { e in
                let a = max(0, Fechas.dias(de: dias[0], a: e.inicio)), b = min(6, Fechas.dias(de: dias[0], a: e.fin)), c = Tono.de(e.tipo)
                if a <= b {
                    GeometryReader { g in
                        let w = (g.size.width - margen) / 7
                        ConFicha(SinEstilo()) {
                            e.ficha
                        } etiqueta: {
                            Text(e.titulo).font(.system(size: 11, weight: .semibold)).lineLimit(1).foregroundStyle(
                                c.mix(with: .primary, by: 0.35)
                            ).padding(.horizontal, 8)
                                .frame(width: w * CGFloat(b - a + 1) - 4, height: 21, alignment: .leading).background(
                                    c.opacity(0.16), in: .rect(cornerRadius: Estilo.radio(6)))
                        }
                        .offset(x: margen + w * CGFloat(a) + 2)
                    }
                    .frame(height: 21)
                }
            }
            HStack(alignment: .top, spacing: 0) {
                Color.clear.frame(width: margen, height: 1)
                ForEach(dias, id: \.self) { d in
                    Arriba(dia: d, semana: semana, ahora: ahora).padding(.horizontal, 2).frame(maxWidth: .infinity, alignment: .top)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            GeometryReader { g in
                // Llena la ventana si cabe; si no, se baja
                let alto = max(34, (g.size.height - 8) / n), ancho = (g.size.width - margen) / 7
                ScrollView(.vertical) {
                    ZStack(alignment: .topLeading) {
                        ForEach(0...Int(n), id: \.self) { i in
                            HStack(spacing: 6) {
                                Text(i == 0 || i == Int(n) ? "" : "\(h0 + i):00").font(.system(size: 10.5).monospacedDigit())
                                    .foregroundStyle(.tertiary).frame(width: margen - 6, alignment: .trailing)
                                Rectangle().fill(Tono.linea).frame(height: 0.5)
                            }
                            .frame(height: 14).offset(y: CGFloat(i) * alto - 7)
                        }
                        HStack(spacing: 0) {
                            Color.clear.frame(width: margen)
                            ForEach(dias, id: \.self) { d in
                                Columna(
                                    dia: d, eventos: semana.eventos.filter { !$0.todoElDia && $0.esDe(d) }, h0: h0, h1: h1, alto: alto,
                                    ahora: ahora, arrastre: arrastre
                                ) { e, x, fin in
                                    let a = e.arrastrado(
                                        dias: Int((x.width / ancho).rounded()), minutos: Double(x.height / alto) * 60, semana: dias, h0: h0,
                                        h1: h1,
                                        ahora: ahora)
                                    if fin {
                                        arrastre = nil; Task { await m.mover(e, a: a) }
                                    } else if arrastre?.a != a || arrastre?.e != e {
                                        arrastre = (e, a)
                                    }
                                }.frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .frame(height: alto * n)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }
}

/// Lo de todo el día y los plazos: tres a la vista y el resto en «+N».
private struct Arriba: View {
    let dia: Date, semana: Semana, ahora: Date
    @State private var todos = false
    var body: some View {
        let cosas: [(String, Color, Ficha)] =
            semana.plazos.filter { Fechas.cal.isDate($0.fecha, inSameDayAs: dia) }.map {
                ($0.titulo, $0.tipo == "examen" ? Tono.examen : Tono.plazo, $0.ficha(ahora))
            }
            + semana.eventos.filter { $0.todoElDia && !$0.deVariosDias && $0.esDe(dia) }.map { ($0.titulo, Tono.de($0.tipo), $0.ficha) }
        let visibles = todos ? cosas : Array(cosas.prefix(cosas.count > 3 ? 2 : 3))
        VStack(spacing: 3) {
            ForEach(Array(visibles.enumerated()), id: \.offset) { _, c in
                ConFicha(SinEstilo()) {
                    c.2
                } etiqueta: {
                    Text(c.0).font(.system(size: 11, weight: .semibold)).lineLimit(2).multilineTextAlignment(.leading).foregroundStyle(
                        c.1.mix(with: .primary, by: 0.35)
                    )
                    .padding(.horizontal, 6).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading).background(
                        c.1.opacity(0.16), in: .rect(cornerRadius: Estilo.radio(6)))
                }
            }
            if cosas.count > 3 {
                Button(todos ? "Menos" : "+\(cosas.count - visibles.count) más") { todos.toggle() }.buttonStyle(.plain).font(
                    .system(size: 11)
                ).foregroundStyle(.secondary)
            }
        }
    }
}

private struct Columna: View {
    let dia: Date, eventos: [Evento], h0: Int, h1: Int, alto: CGFloat, ahora: Date
    let arrastre: (e: Evento, a: Date)?, mueve: (Evento, CGSize, Bool) -> Void
    @State private var hueco: Date?  // por dónde pasa el ratón, si está libre
    @State private var nuevo: Date?
    /// La media hora que hay en ese punto, si es de las que quedan por venir.
    private func libre(_ p: CGPoint) -> Date? {
        let d = Fechas.cal.startOfDay(for: dia).addingTimeInterval((Double(h0) + Double(Int(p.y / alto * 2)) / 2) * 3600)
        return d > ahora && !eventos.contains { $0.inicio < d.addingTimeInterval(1800) && $0.fin > d } ? d : nil
    }
    private func y(_ d: Date) -> CGFloat {
        let m = d.timeIntervalSince(Fechas.cal.startOfDay(for: dia)) / 3600 - Double(h0)
        return CGFloat(min(max(m, 0), Double(h1 - h0))) * alto
    }
    var body: some View {
        let hoy = Fechas.cal.isDate(dia, inSameDayAs: ahora), cols = Semana.columnas(eventos)
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                Rectangle().fill(hoy ? Tono.examen.opacity(0.05) : .clear).contentShape(.rect)
                    .onContinuousHover { f in if case .active(let p) = f, arrastre == nil { hueco = libre(p) } else { hueco = nil } }
                    .onTapGesture(coordinateSpace: .local) { p in nuevo = libre(p) }
                    .accessibilityHidden(true)
                if let h = nuevo ?? hueco, arrastre == nil {
                    Text("+ \(Fechas.hora(h))").font(.system(size: 11, weight: .medium).monospacedDigit()).foregroundStyle(Tono.acento)
                        .padding(.leading, 8).padding(.top, 3)
                        .frame(width: max(0, g.size.width - 6), height: max(18, alto - 3), alignment: .topLeading).background(
                            Tono.acento.opacity(0.1), in: .rect(cornerRadius: Estilo.radio(7))
                        )
                        .popover(isPresented: Binding(get: { nuevo != nil }, set: { if !$0 { nuevo = nil } }), arrowEdge: .trailing) {
                            NuevoEvento(cuando: h)
                        }
                        .offset(x: 3, y: y(h) + 1).allowsHitTesting(false)
                }
                Rectangle().fill(Tono.linea).frame(width: 0.5)
                if hoy {  // por detrás de los bloques: por delante tachaba el título
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Tono.examen).frame(height: 1.5);
                        Circle().fill(Tono.examen).frame(width: 7, height: 7).offset(x: -3)
                    }
                    .frame(height: 7).offset(y: y(ahora) - 3.5).allowsHitTesting(false).accessibilityHidden(true)
                }
                ForEach(eventos) { e in
                    let (c, de) = cols[e.id] ?? (0, 1), ancho = (g.size.width - 6) / CGFloat(de), h = max(22, y(e.fin) - y(e.inicio) - 2)
                    ConFicha(SinEstilo()) {
                        e.ficha
                    } etiqueta: {
                        Bloque(e: e, alto: h, pasado: e.fin < ahora)
                    }
                    .frame(width: ancho - 1, height: h).opacity(arrastre?.e == e ? 0.35 : 1)
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 7, coordinateSpace: .global).onChanged { mueve(e, $0.translation, false) }.onEnded {
                            mueve(e, $0.translation, true)
                        }, isEnabled: e.seMueve(ahora)
                    )
                    .offset(x: 3 + CGFloat(c) * ancho, y: y(e.inicio) + 1)
                }
                if let x = arrastre, Fechas.cal.isDate(x.a, inSameDayAs: dia) {  // dónde caería
                    let e = x.e.movido(a: x.a), h = max(22, y(e.fin) - y(e.inicio) - 2)
                    Bloque(e: e, alto: h, pasado: false).frame(width: max(0, g.size.width - 7), height: h).shadow(
                        color: .black.opacity(0.3), radius: 10, y: 5
                    ).offset(x: 3, y: y(e.inicio) + 1).allowsHitTesting(false)
                }
            }
        }
    }
}

private struct Bloque: View {
    let e: Evento, alto: CGFloat, pasado: Bool
    var body: some View {
        let c = Tono.de(e.tipo), propuesto = e.tipo == "estudio"
        VStack(alignment: .leading, spacing: 1) {
            // Los cortos, en una línea con la hora delante
            if alto < 36 {
                Text("\(Fechas.hora(e.inicio)) \(e.titulo)").font(.system(size: 11, weight: .semibold)).lineLimit(1)
            } else {
                // «Termodinámica, bloque 2», en dos: si no, la coma se quedaba sola en su línea
                let caben = max(1, Int((alto - 22) / 14)), (nombre, parte) = caben > 1 ? e.enDos : (e.titulo, "")
                Text(nombre).lineLimit(parte.isEmpty && nombre.contains(" ") ? caben : 1).minimumScaleFactor(0.8).multilineTextAlignment(
                    .leading
                )
                .font(.system(size: 11.5, weight: .semibold))
                if !parte.isEmpty { Text(parte).font(.system(size: 11.5, weight: .semibold)).lineLimit(caben - 1) }
                Text("\(Fechas.hora(e.inicio))–\(Fechas.hora(e.fin))").font(.system(size: 10.5).monospacedDigit()).opacity(0.75).lineLimit(
                    1)
            }
        }
        .foregroundStyle(c.mix(with: .primary, by: 0.45))
        .padding(.leading, 8).padding(.trailing, 3).padding(.vertical, 3).frame(
            maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading
        )
        .background {
            RoundedRectangle(cornerRadius: Estilo.radio(7)).fill(Tono.carta);
            RoundedRectangle(cornerRadius: Estilo.radio(7)).fill(c.opacity(propuesto ? 0.08 : 0.17))
        }
        .overlay {
            if propuesto {
                RoundedRectangle(cornerRadius: Estilo.radio(7)).strokeBorder(
                    c.opacity(0.8), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
            }
        }
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: Estilo.radio(7), bottomLeadingRadius: Estilo.radio(7)).fill(c).frame(width: 3)
        }
        .clipShape(.rect(cornerRadius: Estilo.radio(7))).opacity(pasado ? 0.55 : 1)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(e.titulo), \(Fechas.hora(e.inicio))–\(Fechas.hora(e.fin))")
    }
}

// papel-hoy.swift — la portada de Papel: la semana arriba, la tarjeta del paisaje con lo de ahora, tu lista y, al lado, las horas del día con
// lo que se diría al margen escrito a mano: cuánto hueco hay, por dónde vas y qué se quedó sin hacer.
import SwiftUI

struct HoyEnPapel: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("hoySin") private var sin = ""
    @State private var ancho: CGFloat = 900
    var body: some View {
        let dos = ancho >= 800, dia = ParteDeHoy.dia.sale(m, sin: sin, movil: movil)
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                saludo
                if dos {
                    HStack(alignment: .top, spacing: 40) {
                        VStack(alignment: .leading, spacing: 26) {
                            Paisajito(); Barra(); AvisosDeHoy()
                            PartesDeHoy([.espera, .atras, .promesa, .orden, .colocar, .noticias], estrecha: false)
                        }.frame(maxWidth: .infinity)
                        VStack(alignment: .leading, spacing: 26) {
                            if dia { HorasDelDia() }
                            PartesDeHoy([.estudio, .cuenta, .claude, .atajos, .entrada], estrecha: true)
                        }.frame(width: min(370, ancho * 0.37))
                    }
                } else {
                    Paisajito(); Barra(); AvisosDeHoy()
                    PartesDeHoy([.espera, .atras, .estudio, .promesa, .orden], estrecha: true)
                    if dia { HorasDelDia() }
                    PartesDeHoy([.cuenta, .claude, .noticias, .atajos, .entrada, .colocar], estrecha: true)
                }
                #if os(iOS)
                    Enlace()
                #endif
            }
            .padding(.horizontal, movil ? 18 : 30).padding(.top, movil ? 14 : 30).padding(.bottom, 34).frame(maxWidth: 1240).frame(
                maxWidth: .infinity)
        }
        .mide($ancho)
    }
    private var saludo: some View {
        let a = LoDeArriba(m), nombre = Persona.yo.nombre,
            hola = nombre.isEmpty ? a.saludo : a.saludo.replacingOccurrences(of: nombre, with: ""),
            forma = ancho >= 660 ? AnyLayout(HStackLayout(alignment: .bottom)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
        return forma {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(Text(verbatim: hola))\(Text(verbatim: nombre).bold())").font(.system(size: 31)).kerning(-0.7)
                Text(a.fecha + (a.grados.isEmpty ? "" : ", " + a.grados)).font(.aMano(19)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            LaSemana()
        }
    }
}

/// Los siete días, con un punto por cada cosa. El de hoy, en tinta.
private struct LaSemana: View {
    @Environment(Modelo.self) var m
    var body: some View {
        let hoy = Fechas.cal.startOfDay(for: m.ahora),
            lunes = Fechas.cal.date(byAdding: .day, value: -((Fechas.cal.component(.weekday, from: hoy) + 5) % 7), to: hoy)!
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { i in
                let d = Fechas.cal.date(byAdding: .day, value: i, to: lunes)!, es = d == hoy, n = m.dia.conHora(d).count,
                    examen = m.dia.plazos.contains { $0.tipo == "examen" && Fechas.cal.isDate($0.fecha, inSameDayAs: d) }
                Button {
                    m.seccion = .semana
                } label: {
                    VStack(spacing: 3) {
                        Text(["L", "M", "X", "J", "V", "S", "D"][i]).font(.system(size: 10.5, weight: .medium)).opacity(0.65)
                        Text("\(Fechas.cal.component(.day, from: d))").font(
                            .system(size: 15, weight: es ? .semibold : .regular).monospacedDigit())
                        HStack(spacing: 2) { ForEach(0..<min(4, n), id: \.self) { _ in Circle().frame(width: 3, height: 3) } }.frame(
                            height: 3
                        ).opacity(0.7)
                    }
                    .frame(width: 36, height: 51).foregroundStyle(es ? Tono.fondo : d < hoy ? Tono.tinta.opacity(0.5) : Tono.tinta)
                    .background(es ? Tono.acento : .clear, in: .rect(cornerRadius: 11))
                    .overlay { if examen { Trazo(que: .vuelta, semilla: i + 3, grosor: 1.6, color: Tono.examen).padding(-2) } }
                    .contentShape(.rect)
                }.buttonStyle(.plain).accessibilityLabel(Fechas.larga(d) + (n == 0 ? "" : ", \(n) things"))
            }
        }
    }
}

/// La tarjeta grande: lo de ahora, sobre las montañas, y cuánto llevas del día.
private struct Paisajito: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    var body: some View {
        let a = LoDeArriba(m), todas = m.dia.cosas.count, hechas = m.dia.cosas.filter { m.oculta($0.idHecho) || $0.pasada(m.ahora) }.count
        VStack(alignment: .leading, spacing: 4) {
            Spacer(minLength: 0)
            Text(a.grande).font(.system(size: movil ? 24 : 28, weight: .semibold)).kerning(-0.5).lineLimit(2).minimumScaleFactor(0.7)
            if !a.detalle.isEmpty { Text(a.detalle).font(.system(size: 15)).opacity(0.92).lineLimit(2) }
            if !a.todoElDia.isEmpty { Text(a.todoElDia.joined(separator: ", ")).font(.aMano(18)).lineLimit(1) }
            HStack(alignment: .bottom, spacing: 18) {
                if todas > 0 {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(hechas) of \(todas) things for today").font(.system(size: 12, weight: .medium)).opacity(0.9)
                        GeometryReader { g in
                            Capsule().fill(.white.opacity(0.32)).overlay(alignment: .leading) {
                                Capsule().fill(.white).frame(width: g.size.width * Double(hechas) / Double(todas))
                            }
                        }.frame(height: 3).frame(maxWidth: 210)
                    }
                }
                Spacer(minLength: 0)
                Button {
                    m.hacer(a.accion)
                } label: {
                    Text(a.accion.texto).font(.system(size: 13.5, weight: .semibold)).lineLimit(1).fixedSize().foregroundStyle(
                        Color(0x1d2823, 0x1d2823)
                    ).padding(.horizontal, 17).frame(height: 36).background(.white, in: .rect(cornerRadius: 11)).contentShape(.rect)
                }.buttonStyle(SinEstilo())
            }.padding(.top, 10)
        }
        .foregroundStyle(.white).padding(20).frame(maxWidth: .infinity, alignment: .bottomLeading).frame(height: movil ? 226 : 262)
        .background {
            Montes(ahora: m.ahora).overlay {
                LinearGradient(colors: [.black.opacity(0), .black.opacity(0.46)], startPoint: .top, endPoint: .bottom)
            }
        }
        .clipShape(.rect(cornerRadius: 18, style: .continuous))
    }
}

/// Las horas a la izquierda y cada cosa ocupando lo que dura. Lo de ahora, en verde salvia; entre medias, lo que uno se apuntaría al margen.
private struct HorasDelDia: View {
    @Environment(Modelo.self) var m
    var body: some View {
        let man = m.ahora.addingTimeInterval(86400), hoy = m.dia.conHora(m.ahora), es = hoy.isEmpty ? m.dia.conHora(man) : hoy
        let quedan = Dictionary(m.dia.pendientes(m.ahora, papel: m.papelHoy).map { ($0.evento.id, $0.minutos) }) { a, _ in a }
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(hoy.isEmpty ? "Tomorrow" : "Your day").font(.system(size: 18, weight: .semibold)).accessibilityAddTraits(.isHeader)
                Spacer(); if !hoy.isEmpty { Text("it’s \(Fechas.hora(m.ahora))").font(.aMano(17)).foregroundStyle(.secondary) }
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(es.enumerated()), id: \.element.id) { i, e in
                    let libre = i > 0 ? Int(e.inicio.timeIntervalSince(es[i - 1].fin) / 60) : 0
                    if libre >= 30 { margen(libre, entre: !hoy.isEmpty && es[i - 1].fin <= m.ahora && m.ahora < e.inicio, e) }
                    ConFicha(SinEstilo()) {
                        e.ficha
                    } etiqueta: {
                        fila(
                            e, ahora: !hoy.isEmpty && e.inicio <= m.ahora && m.ahora < e.fin, pasada: !hoy.isEmpty && e.fin <= m.ahora,
                            queda: hoy.isEmpty ? nil : quedan[e.id])
                    }.padding(.top, i > 0 && libre < 30 ? 6 : 0)
                }
            }
        }
    }
    private func margen(_ min: Int, entre: Bool, _ sig: Evento) -> some View {
        HStack(spacing: 6) {
            Color.clear.frame(width: 46)
            Canvas { c, s in
                c.stroke(
                    Pulso.flecha(CGPoint(x: 24, y: s.height / 2 + 1), CGPoint(x: 6, y: s.height - 5), curva: 0.35),
                    with: .color(Tono.tinta.opacity(0.55)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            }.frame(width: 28)
            Text(
                entre
                    ? "you are here, \(Fechas.duracion(max(1, Int(sig.inicio.timeIntervalSince(m.ahora) / 60)))) to go"
                    : "\(Fechas.duracion(min)) free"
            ).font(.aMano(17)).foregroundStyle(entre ? Tono.examen : Tono.tinta.opacity(0.62))
        }.frame(height: Swift.min(46, 26 + CGFloat(min) / 14))
    }
    private func fila(_ e: Evento, ahora: Bool, pasada: Bool, queda: Int?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(Fechas.hora(e.inicio)).font(.system(size: 13).monospacedDigit()).foregroundStyle(.secondary).frame(
                width: 40, alignment: .trailing
            ).padding(.top, 10)
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.titulo).font(.system(size: 14, weight: .semibold)).lineLimit(2).strikethrough(
                        pasada && queda == nil, color: Tono.tinta.opacity(0.5))
                    let s = [e.detalle.isEmpty ? "" : Texto.mayuscula(e.detalle), e.lugar].filter { !$0.isEmpty }.joined(separator: ", ")
                    if !s.isEmpty { Text(s).font(.system(size: 12)).opacity(0.72).lineLimit(2) }
                    if let q = queda {
                        Text("\(Fechas.duracion(q)) left").font(.aMano(17)).foregroundStyle(ahora ? Tono.tinta : Tono.examen)
                    }
                }
                Spacer(minLength: 0)
                Text(Fechas.duracion(e.minutos)).font(.system(size: 12)).opacity(0.6)
            }
            .padding(.horizontal, 13).padding(.vertical, 9).frame(
                minHeight: Swift.min(118, max(40, CGFloat(e.minutos) * 0.62)), alignment: .top
            )
            .background {
                let r = RoundedRectangle(cornerRadius: 11, style: .continuous)
                if ahora {
                    r.fill(Color(0xc5d5bb, 0x3f5a48))
                } else {
                    r.fill(Tono.carta).overlay { r.strokeBorder(Tono.tinta.opacity(0.1)) }
                }
            }
            .overlay(alignment: .leading) {
                UnevenRoundedRectangle(topLeadingRadius: 11, bottomLeadingRadius: 11).fill(Tono.de(e.tipo)).frame(width: 3.5)
            }
            .opacity(pasada && queda == nil ? 0.6 : 1)
        }
    }
}

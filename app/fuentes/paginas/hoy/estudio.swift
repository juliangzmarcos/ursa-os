// estudio.swift — la tarjeta de estudio de «Hoy»: cuánto llevas, cuánto falta y empezar.
import SwiftUI

/// Lo que cuenta es el total de horas del día, no la hora a la que empieza.
struct Estudio: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    var compacto = false
    var body: some View {
        let hoy = m.dia.estudio(m.ahora), meta = hoy.reduce(0) { $0 + $1.minutos }, hecho = m.estudiadoHoy
        let sig = m.dia.pendiente(m.ahora, papel: m.papelHoy)?.evento ?? hoy.first { $0.fin > m.ahora } ?? (hecho < meta ? hoy.last : nil),
            siguiente = m.dia.proximoEstudio(m.ahora)
        Tarjeta(titulo: compacto ? nil : "Study", nota: hecho > 0 && meta == 0 ? "today, \(Fechas.duracion(hecho))" : "") {
            #if os(macOS)
                if let e = m.enExamen {
                    EnLaSala(e: e, s: m.dia.camino.simulacros.first { $0.id == e.id })
                } else {
                    normal(hoy, meta, hecho, sig, siguiente)
                }
            #else
                normal(hoy, meta, hecho, sig, siguiente)
            #endif
        }
    }
    @ViewBuilder private func normal(_ hoy: [Evento], _ meta: Int, _ hecho: Int, _ sig: Evento?, _ siguiente: Evento?) -> some View {
        Group {
            if let r = m.reloj {
                HStack(spacing: 14) {
                    Anillo(valor: r.parte(m.ahora), color: r.fase == .estudio ? Tono.estudio : Tono.personal, grosor: 7) {
                        Text("\(r.quedan(m.ahora))").font(.title3.weight(.bold).monospacedDigit())
                    }.frame(width: 58, height: 58)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.fase == .estudio ? "Studying on paper" : "Break").fontWeight(.semibold)
                        Text(
                            r.fase == .descanso
                                ? "No screens. Back at \(Fechas.hora(r.fin))"
                                : r.que.isEmpty ? "Until \(Fechas.hora(r.fin))" : "\(r.que) · until \(Fechas.hora(r.fin))"
                        ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        if r.recuerdaMovil(m.ahora) { Text(con: "📵 Leave your phone outside").font(.callout.weight(.medium)) }
                    }
                }
                HStack {
                    Button(r.fase == .estudio ? "Stop and log it" : "I’m back") {
                        if r.fase == .estudio { m.pararReloj() } else { m.empezarReloj(r.que) }
                    }.buttonStyle(BotonPanel())
                    if r.fase == .descanso { Button("I’m stopping here") { m.pararReloj() }.buttonStyle(BotonPanel()) }
                    #if os(macOS)
                        if r.fase == .estudio {
                            Button(con: "🕯️ To the nook") { m.abrirRincon() }.buttonStyle(BotonPanel()).help("Just the clock, nothing else")
                        }
                    #endif
                }
            } else {
                if meta > 0 {
                    HStack(spacing: 14) {
                        Anillo(valor: Double(hecho) / Double(meta), color: Tono.estudio, grosor: 7) {
                            Image(systemName: hecho >= meta ? "checkmark" : "book.fill").font(.title3.weight(.semibold)).foregroundStyle(
                                Tono.estudio)
                        }
                        .frame(width: 58, height: 58)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(hecho == 0 ? "Today, \(Fechas.duracion(meta))" : "\(Fechas.duracion(hecho)) so far").font(
                                .title3.weight(.semibold))
                            Text(
                                hecho >= meta
                                    ? "Today’s study, done!" : hecho == 0 ? "Whenever suits you" : "of \(Fechas.duracion(meta))"
                            ).font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    if let e = sig {
                        Text(e.titulo + (e.detalle.isEmpty ? "" : ": " + e.detalle)).font(.callout).fixedSize(
                            horizontal: false, vertical: true)
                    }
                } else if let e = siguiente {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Not today").font(.title3.weight(.semibold))
                        Text(
                            "\(Texto.mayuscula(Fechas.dias(de: m.ahora, a: e.inicio) == 1 ? "tomorrow" : Fechas.diaSemana(e.inicio))), at \(Fechas.hora(e.inicio)): \(e.titulo)"
                        ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text("No study planned these days").foregroundStyle(.secondary)
                }
                if let e = hecho < meta ? m.dia.sinEmpezar(m.ahora, papel: m.ultimoPapel) : nil { AunCuenta(e: e) }
                #if os(macOS)
                    if let s = m.dia.camino.simulacro(m.ahora) {
                        Button(con: "📝 Enter the exam room") { m.abrirSala(s) }.buttonStyle(BotonPanel(fuerte: true)).help(
                            "Today’s mock exam, just like the real one")
                    }
                #endif
                HStack {
                    Button(con: "📖 With Claude") { conClaude(sig) }.buttonStyle(
                        BotonPanel(fuerte: sig != nil && hecho < meta && m.dia.sinEmpezar(m.ahora, papel: m.ultimoPapel) == nil)
                    ).help("Opens Claude in your studies folder, and it keeps the time")
                    if !movil { enPapel }  // con el móvil, fuera
                }
            }
        }
    }
    @ViewBuilder private var enPapel: some View {
        #if os(macOS)
            Button(con: "🕯️ On paper") { m.abrirRincon() }.buttonStyle(BotonPanel()).help(
                "The nook: 50 minutes, a 10-minute break and how it went. It counts towards your day")
        #endif
    }
    private func conClaude(_ e: Evento?) {
        #if os(iOS)
            m.hacer(Accion(icono: "", texto: "", nombre: "estudiar", p: ["asig": e?.asignatura ?? ""]))
        #else
            Claude.estudiar(e)
        #endif
    }
}

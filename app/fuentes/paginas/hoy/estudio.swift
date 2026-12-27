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
        Tarjeta(titulo: compacto ? nil : "Estudio", nota: hecho > 0 && meta == 0 ? "hoy, \(Fechas.duracion(hecho))" : "") {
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
                        Text(r.fase == .estudio ? "Estudiando en papel" : "Descanso").fontWeight(.semibold)
                        Text(
                            r.fase == .descanso
                                ? "Sin pantallas. Vuelves a las \(Fechas.hora(r.fin))"
                                : r.que.isEmpty ? "Hasta las \(Fechas.hora(r.fin))" : "\(r.que) · hasta las \(Fechas.hora(r.fin))"
                        ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        if r.recuerdaMovil(m.ahora) { Text(con: "📵 Deja el móvil fuera").font(.callout.weight(.medium)) }
                    }
                }
                HStack {
                    Button(r.fase == .estudio ? "Parar y contarlo" : "Ya vuelvo") {
                        if r.fase == .estudio { m.pararReloj() } else { m.empezarReloj(r.que) }
                    }.buttonStyle(BotonPanel())
                    if r.fase == .descanso { Button("Lo dejo") { m.pararReloj() }.buttonStyle(BotonPanel()) }
                    #if os(macOS)
                        if r.fase == .estudio {
                            Button(con: "🕯️ Al rincón") { m.abrirRincon() }.buttonStyle(BotonPanel()).help("Solo el reloj, sin nada más")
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
                            Text(hecho == 0 ? "Hoy, \(Fechas.duracion(meta))" : "Llevas \(Fechas.duracion(hecho))").font(
                                .title3.weight(.semibold))
                            Text(
                                hecho >= meta
                                    ? "¡Lo de hoy, hecho!" : hecho == 0 ? "A la hora que te venga bien" : "de \(Fechas.duracion(meta))"
                            ).font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    if let e = sig {
                        Text(e.titulo + (e.detalle.isEmpty ? "" : ": " + e.detalle)).font(.callout).fixedSize(
                            horizontal: false, vertical: true)
                    }
                } else if let e = siguiente {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Hoy no toca").font(.title3.weight(.semibold))
                        Text(
                            "\(Texto.mayuscula(Fechas.dias(de: m.ahora, a: e.inicio) == 1 ? "mañana" : Fechas.diaSemana(e.inicio))), a las \(Fechas.hora(e.inicio)): \(e.titulo)"
                        ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text("Nada de estudio puesto estos días").foregroundStyle(.secondary)
                }
                if let e = hecho < meta ? m.dia.sinEmpezar(m.ahora, papel: m.ultimoPapel) : nil { AunCuenta(e: e) }
                #if os(macOS)
                    if let s = m.dia.camino.simulacro(m.ahora) {
                        Button(con: "📝 Entrar en la sala de examen") { m.abrirSala(s) }.buttonStyle(BotonPanel(fuerte: true)).help(
                            "El simulacro de hoy, como el de verdad")
                    }
                #endif
                HStack {
                    Button(con: "📖 Con Claude") { conClaude(sig) }.buttonStyle(
                        BotonPanel(fuerte: sig != nil && hecho < meta && m.dia.sinEmpezar(m.ahora, papel: m.ultimoPapel) == nil)
                    ).help("Abre Claude en universidad y él lleva el reloj")
                    if !movil { enPapel }  // con el móvil, fuera
                }
            }
        }
    }
    @ViewBuilder private var enPapel: some View {
        #if os(macOS)
            Button(con: "🕯️ En papel") { m.abrirRincon() }.buttonStyle(BotonPanel()).help(
                "El rincón: 50 minutos, 10 de descanso y cómo ha ido. Cuenta en tu día")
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

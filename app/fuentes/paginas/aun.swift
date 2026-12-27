// aun.swift — cuando un rato de estudio se pasa de hora sin empezar: diez minutos y ya se verá, o a otro hueco (24 dic 2026).
import SwiftUI

/// Dentro de «Estudio»: las dos salidas.
struct AunCuenta: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let e: Evento
    var body: some View {
        let h = Huecos.para(e, m.dia, m.ahora)
        VStack(alignment: .leading, spacing: 8) {
            Text(con: "🌱 Aún estás a tiempo. ¿Cómo lo hacemos?").font(.callout.weight(.semibold)).fixedSize(
                horizontal: false, vertical: true)
            #if os(macOS)
                Button("Solo 10 minutos") { m.soloDiez(e) }.buttonStyle(BotonPanel(fuerte: true)).help(
                    "Un reloj de 10 minutos. Al acabar, sigues o lo dejas: las dos valen")
            #endif
            if e.seMueve(m.ahora), !h.isEmpty {
                ForEach(h.prefix(2), id: \.self) { d in
                    Button(con: "🔀 \(Texto.mayuscula(Huecos.como(d, m.ahora)))") { Task { await m.mover(e, a: d) } }.buttonStyle(
                        BotonPanel())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if os(macOS)
    extension Modelo {
        /// Un reloj de 10 minutos con lo que tocaba, en el rincón.
        func soloDiez(_ e: Evento?) {
            let b =
                e.flatMap { e in
                    dia.camino.bloques.first { $0.asig == e.asignatura && !$0.hecho && Fechas.cal.isDate($0.fecha, inSameDayAs: e.inicio) }
                } ?? dia.camino.siguiente(ahora)
            empezarReloj(e?.titulo ?? "", Reloj.arranque, bloque: b)
            abrirRincon(b)
        }
        /// Los 40 que faltan para el rato entero.
        func sigo(_ r: Reloj) {
            empezarReloj(
                r.que, Reloj.rato - Reloj.arranque, bloque: dia.camino.bloques.first { $0.id == r.bloque }, objetivo: r.objetivo ?? "")
        }
    }
#endif

// recolocar.swift — lo de estudiar que se quedó sin hacer: buscarle sitio de una vez, o decir que ya está (24 dic 2026).
// Los ratos los busca automaticas/recolocar.py, sin gastar nada de Claude, y no se toca el calendario hasta el «Sí».
import SwiftUI

extension Camino {
    /// Los que se enseñan en «Hoy»: lo que quedó de otros días. Lo de hoy lo lleva la tarjeta de Estudio, salvo que ya sean dos.
    /// La víspera o un simulacro de un día que ya pasó no se arrastran, y lo de hace más de dos semanas tampoco (ATRAS, igual).
    func atrasados(_ t: Date) -> [Rato] {
        let l = bloques.filter { b in
            guard b.n > 0, !b.hecho, Fechas.dias(de: b.fecha, a: t) <= 14 else { return false }
            guard Fechas.dias(de: t, a: b.fecha) >= 0 else { return true }
            guard Fechas.cal.isDate(t, inSameDayAs: b.fecha), let i = Fechas.lee(Fechas.iso(b.fecha) + " " + b.hora), !b.hora.isEmpty else {
                return false
            }
            return i.addingTimeInterval(Double(b.minutos * 60)) <= t
        }
        return l.count > 1 || l.contains { Fechas.dias(de: t, a: $0.fecha) < 0 } ? l : []
    }
}

extension Modelo {
    /// Pide sitio para todo lo que se quedó atrás. `otro`: los que acaba de proponer, no.
    @MainActor func recolocar(otro: Bool = false) async {
        guard !buscandoSitio else { return }
        buscandoSitio = true; defer { buscandoSitio = false }
        do {
            let j = try await Panel.recolocar(otro), cs = j["cambios"].l.map(Cambio.init)
            for c in cs { cambios[c.id] = c }
            recolocados = cs.map(\.id); dichoAlRecolocar = j["info"].s
            await traerCharla()  // los que se han quedado en «no»
            if cs.isEmpty { await decir(j["info"].s) }
        } catch { await decir(error.localizedDescription) }
    }
    var porDecidir: [Cambio] { recolocados.compactMap { cambios[$0] } }
}

/// La tarjeta de «Hoy». Sin reproches: qué quedó, y las dos salidas.
struct SeQuedoAtras: View {
    @Environment(Modelo.self) var m
    @AppStorage("atrasNo") private var hoyNo = ""
    static func hoyNo(_ t: Date) -> Bool { UserDefaults.standard.string(forKey: "atrasNo") == Fechas.iso(t) }
    var enCamino = false
    var body: some View {
        let l = m.dia.camino.atrasados(m.ahora), cs = m.porDecidir
        if !cs.isEmpty || !l.isEmpty && (enCamino || hoyNo != Fechas.iso(m.ahora)) {
            if enCamino {
                dentro(l, cs).hueco()
            } else {
                Tarjeta(titulo: "🧩 Se quedó atrás", nota: l.count > 1 ? "\(l.count) bloques" : "", color: Tono.estudio) { dentro(l, cs) }
            }
        }
    }
    @ViewBuilder private func dentro(_ l: [Rato], _ cs: [Cambio]) -> some View {
        let faltan = cs.filter { $0.estado == "propuesto" }
        VStack(alignment: .leading, spacing: 10) {
            if cs.isEmpty {
                if enCamino {
                    Text(con: "🧩 \(l.count == 1 ? "Un bloque se quedó" : "\(l.count) bloques se quedaron") sin hacer. No pasa nada.").font(
                        .callout.weight(.semibold))
                }
                ForEach(l.prefix(4)) { b in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(nombre(b)), bloque \(b.n)").fontWeight(.semibold)
                            Text(b.que).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                        Button("Ya lo hice") { Task { await m.marcar(b, true) } }.buttonStyle(BotonMini()).help(
                            "Le pone su ✓ en el plan del examen"
                        )
                        .accessibilityLabel("Ya hice \(nombre(b)), bloque \(b.n)")
                    }
                }
                if l.count > 4 { Text("y \(l.count - 4) más").font(.callout).foregroundStyle(.secondary) }
                HStack(spacing: 8) {
                    Button(con: l.count == 1 ? "🔀 Buscarle sitio" : "🔀 Buscarles sitio") { Task { await m.recolocar() } }.buttonStyle(
                        BotonPanel(fuerte: true)
                    ).help("Mira tu calendario y propone un rato. No cambia nada hasta que digas que sí")
                    if !enCamino { Button("Hoy no") { hoyNo = Fechas.iso(m.ahora) }.buttonStyle(BotonPanel()).help("No sale más hoy") }
                    if m.buscandoSitio { ProgressView().controlSize(.small) }
                }
                .disabled(m.buscandoSitio)
            } else {
                if !faltan.isEmpty, !m.dichoAlRecolocar.isEmpty {
                    Text(m.dichoAlRecolocar).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(cs, id: \.id) { TarjetaCambio(c: $0) }
                HStack(spacing: 8) {
                    if faltan.count > 1 {
                        Button("Sí a todo") { Task { await m.decidir(faltan, "si") } }.buttonStyle(BotonMini(color: Tono.acento))
                    }
                    if !faltan.isEmpty {
                        Button(con: "🔁 Otro rato") { Task { await m.recolocar(otro: true) } }.buttonStyle(BotonMini()).help(
                            "Esos no: busca otros")
                    } else {
                        Button("Listo") { m.recolocados = [] }.buttonStyle(BotonMini())
                    }
                    if m.buscandoSitio { ProgressView().controlSize(.small) }
                }
                .disabled(m.buscandoSitio || !m.decidiendo.isEmpty)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func nombre(_ b: Rato) -> String { m.dia.camino.asignaturas.first { $0.id == b.asig }?.nombre ?? b.asig }
}

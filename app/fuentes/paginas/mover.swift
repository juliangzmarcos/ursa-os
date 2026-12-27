// mover.swift — cambiar el calendario con el ratón (24 dic 2026): arrastrar algo a otra hora, o pulsar en un hueco para poner algo nuevo.
// Va por el mismo camino que lo que se pide hablando: el panel lo comprueba, lo escribe en cristiano y no toca nada hasta el «Sí».
import SwiftUI

extension Evento {
    /// Los que se pueden mover: suyos, con hora, que no se repiten ni han empezado. Clases y exámenes, no. Un rato de estudio de hoy,
    /// también si ya ha pasado su hora (cambios.py, igual).
    func seMueve(_ t: Date) -> Bool {
        !todoElDia && !repite && (inicio > t || tipo == "estudio" && inicio >= Fechas.cal.startOfDay(for: t.addingTimeInterval(-5 * 3600)))
            && Persona.yo.calendarios.contains(calendario) && !["examen", "clase", "festivo"].contains(tipo)
    }
    func movido(a d: Date) -> Evento { var e = self; e.fin = d.addingTimeInterval(fin.timeIntervalSince(inicio)); e.inicio = d; return e }
    /// Dónde cae al arrastrarlo: tantos días y tantos minutos, de cuarto en cuarto de hora, sin salirse de lo que se ve ni ir al pasado.
    func arrastrado(dias: Int, minutos: Double, semana: [Date], h0: Int, h1: Int, ahora: Date) -> Date {
        let c = Fechas.cal, i = (semana.firstIndex { c.isDate($0, inSameDayAs: inicio) } ?? 0) + dias,
            dia = semana[min(max(i, 0), semana.count - 1)]
        let de = Double(c.component(.hour, from: inicio) * 60 + c.component(.minute, from: inicio)),
            tope = Double(h1 * 60 - max(15, self.minutos))
        let m = min(max(((de + minutos) / 15).rounded() * 15, Double(h0 * 60)), max(Double(h0 * 60), tope))
        let d = c.startOfDay(for: dia).addingTimeInterval(m * 60)
        return d > ahora ? d : inicio
    }
}

extension Modelo {
    /// Lo que se acaba de proponer con el ratón, para enseñarlo abajo con su «Sí».
    var propuesto: Cambio? { propuesta.flatMap { cambios[$0] } }

    @MainActor @discardableResult func proponer(_ p: [String: Any]) async -> Cambio? {
        do {
            let c = Cambio(try await Panel.proponer(p))
            cambios[c.id] = c; propuesta = c.id
            return c
        } catch { mudanza = nil; Task { await decir(error.localizedDescription) }; return nil }
    }
    /// Un hueco elegido en ⌘K: se propone en el calendario de siempre y, como todo, espera a su «Sí».
    @MainActor func reservar(_ d: Date, _ minutos: Int, _ que: String) async {
        await proponer([
            "que": "crear", "titulo": que.isEmpty ? "Reservado" : que, "fecha": Fechas.iso(d), "hora": Fechas.hora2(d), "minutos": minutos,
            "calendario": Persona.yo.calendarios.first ?? "",
        ])
    }
    @MainActor func mover(_ e: Evento, a d: Date) async {
        guard d != e.inicio else { return }
        mudanza = (e.id, d)
        await proponer([
            "que": "mover", "inicio": Fechas.iso(e.inicio) + " " + Fechas.hora2(e.inicio), "titulo": e.crudo, "fecha": Fechas.iso(d),
            "hora": Fechas.hora2(d),
        ])
    }
    /// «Sí», «No» o «Deshacer» de lo de abajo.
    @MainActor func contestar(_ c: Cambio, _ que: String) async {
        await decidir([c], que)
        if que != "si" || cambios[c.id]?.estado != "hecho" { mudanza = nil }
        if que == "no" || (que == "si" && cambios[c.id]?.estado != "hecho") { propuesta = nil; return }
        try? await Task.sleep(for: .seconds(9))
        if propuesta == c.id { propuesta = nil; mudanza = nil }
    }
    /// Los eventos como quedarían con lo que se está moviendo.
    func conMudanza(_ evs: [Evento]) -> [Evento] {
        guard let x = mudanza else { return evs }
        return evs.map { $0.id == x.id ? $0.movido(a: x.a) : $0 }
    }
}

/// La tira de abajo: qué va a pasar, si choca con algo, y el «Sí».
struct LoPropuesto: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let c: Cambio
    var body: some View {
        let espera = m.decidiendo.contains(c.id),
            caja = movil ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 14))
        caja {
            HStack(spacing: 14) {
                Text(c.icono).font(.system(size: 22))
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.estado == "propuesto" ? c.texto : c.como).fontWeight(.semibold).fixedSize(horizontal: false, vertical: true)
                    if c.estado != "propuesto" {
                        Text(c.texto).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                    } else if !c.aviso.isEmpty {
                        Label(c.aviso, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(Tono.plazo)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                if movil { Spacer(minLength: 0) }
                if espera {
                    ProgressView().controlSize(.small)
                } else if c.estado == "propuesto" {
                    Button("No") { Task { await m.contestar(c, "no") } }.buttonStyle(BotonMini()).keyboardShortcut(.cancelAction)
                    Button(c.si) { Task { await m.contestar(c, "si") } }.buttonStyle(BotonMini(color: Tono.acento)).keyboardShortcut(
                        .defaultAction)
                } else if c.estado == "hecho" {
                    Button("Deshacer") { Task { await m.contestar(c, "deshacer") } }.buttonStyle(BotonMini())
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 13).frame(maxWidth: 640)
        .carta(radio: 18).overlay {
            RoundedRectangle(cornerRadius: Estilo.radio(18)).strokeBorder(Tono.acento.opacity(0.35))
        }
        .shadow(color: .black.opacity(0.18), radius: 18, y: 6).padding(16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

/// Lo que sale al pulsar en un hueco.
struct NuevoEvento: View {
    @Environment(Modelo.self) var m
    @Environment(\.dismiss) var cerrar
    @State var cuando: Date
    @State private var titulo = ""
    @State private var minutos = 60
    @AppStorage("calendarioNuevo") private var ultimo = ""
    private var calendario: String { Persona.yo.calendarios.contains(ultimo) ? ultimo : Persona.yo.calendarios.first ?? "" }
    @State private var choca: Cambio?
    @State private var va = false
    @FocusState private var dentro: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("¿Qué es?", text: $titulo).textFieldStyle(.plain).font(.title3.weight(.semibold)).focused($dentro).onSubmit { pon() }
            Raya()
            DatePicker("Cuándo", selection: $cuando, displayedComponents: [.date, .hourAndMinute]).datePickerStyle(.compact)
            Picker("Dura", selection: $minutos) {
                ForEach([30, 45, 60, 90, 120, 180, 240], id: \.self) { Text(Fechas.duracion($0)).tag($0) }
            }
            if Persona.yo.calendarios.count > 1 {
                Picker("Calendario", selection: Binding(get: { calendario }, set: { ultimo = $0 })) {
                    ForEach(Persona.yo.calendarios, id: \.self) { Text($0).tag($0) }
                }
            }
            if let c = choca {
                Label(c.aviso, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(Tono.plazo).fixedSize(
                    horizontal: false, vertical: true)
            }
            if calendario.isEmpty {
                Text(
                    "Aún no sé en qué calendario puedo escribir. Díselo a Claude en la carpeta de UrsaOS: «puedes apuntar en mi calendario Personal»."
                )
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Button(choca == nil ? "Ponerlo en mi calendario" : "Ponerlo igualmente") { pon() }.buttonStyle(BotonPanel(fuerte: true))
                .disabled(titulo.trimmingCharacters(in: .whitespaces).count < 2 || va || calendario.isEmpty)
        }
        .padding(18).frame(width: 330).onAppear { dentro = true }
        .onChange(of: cuando) { deja() }.onChange(of: minutos) { deja() }.onChange(of: titulo) { deja() }.onDisappear { deja() }
    }
    /// Si cambia algo después del aviso, lo de antes ya no vale.
    private func deja() { if let c = choca { choca = nil; Task { await m.decidir([c], "no") } }; if !va { m.propuesta = nil } }
    private func pon() {
        let t = titulo.trimmingCharacters(in: .whitespaces)
        guard t.count >= 2, !va else { return }
        va = true
        Task {
            if let c = choca { choca = nil; cerrar(); await m.contestar(c, "si"); return }
            guard
                let c = await m.proponer([
                    "que": "crear", "titulo": t, "fecha": Fechas.iso(cuando), "hora": Fechas.hora2(cuando), "minutos": minutos,
                    "calendario": calendario,
                ])
            else { va = false; return }
            // que lo vea antes de decir que sí
            if c.aviso.isEmpty { cerrar(); await m.contestar(c, "si") } else { m.propuesta = nil; choca = c; va = false }
        }
    }
}

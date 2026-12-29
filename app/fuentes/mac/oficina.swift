// oficina.swift — la página de la oficina: se le escribe lo que se necesita y ella sabe de quién es; debajo, el edificio (edificio/) o la lista
// (equipo.swift), lo que ha pasado hoy y los que trabajan solos.
import SwiftUI

struct VistaOficina: View {
    @Environment(Modelo.self) var m
    @State private var texto = ""
    @FocusState private var dentro: Bool
    @AppStorage("oficinaEnLista") private var enLista = false
    @State private var alto = 860.0
    /// Para el GIF de la portada: se escribe solo, letra a letra, y se ve al organizador ir hasta quien toca.
    var guion = ""
    var body: some View {
        let toca = texto.count < 3 ? nil : Mesa.para(texto, m.mesas)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    Titulo(
                        "La oficina",
                        texto.count >= 3 && toca == nil
                            ? "No tengo claro de quién es: se lo queda el organizador y él lo reparte."
                            : m.mesas.isEmpty ? "" : Self.frase(m.mesas));
                    Spacer(minLength: 8)
                    PilaDeLaOficina()
                    UnaDeVarias("Cómo se ve", [false, true], $enLista) { $0 ? "Lista" : "Edificio" }.fixedSize()
                }
                pedir(toca)
                if m.mesas.isEmpty {
                    Esperando(
                        titulo: "Abriendo la oficina", texto: "Voy a ver quién hay en cada habitación.",
                        siTarda: "El panel todavía no contesta. En cuanto lo haga, aquí sale el edificio.")
                } else if enLista {
                    Equipo(mesas: m.mesas, toca: toca)
                } else {
                    Edificio(
                        mesas: m.mesas, toca: toca, escribe: texto.count >= 3, alto: max(520, alto - 176)
                    ) {
                        FichaMesa(mesa: $0, cuando: $0.hace(m.ahora))
                    } deNoticias: {
                        FichaNoticias()
                    }
                }
                // En ancho, una al lado de otra
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 18) {
                        HoyEnLaOficina().frame(minWidth: 440); Turno(tareas: m.dia.tareas, ahora: m.ahora).frame(width: 380)
                    }
                    VStack(spacing: 18) {
                        HoyEnLaOficina(); Turno(tareas: m.dia.tareas, ahora: m.ahora)
                    }
                }
            }
            .padding(24).frame(maxWidth: 1400).frame(maxWidth: .infinity)
        }
        .onGeometryChange(for: Double.self) {
            $0.size.height
        } action: {
            alto = $0
        }
        .task { await m.mirarCupo() }
        .onChange(of: RelojAMano.yo.van) { if !guion.isEmpty { texto = RelojAMano.yo.escrito(guion) } }
        .task {
            while !Task.isCancelled {
                if NSApp.occlusionState.contains(.visible) || m.mesas.isEmpty, let x = try? await Panel.laOficina(), !x.mesas.isEmpty,
                    x.mesas != m.mesas || x.hoy != m.hechoHoy
                {
                    withAnimation(.snappy) {
                        m.mesas = x.mesas; m.hechoHoy = x.hoy
                    }
                }
                try? await Task.sleep(for: .seconds(m.mesas.isEmpty ? 1 : 4))
            }
        }
    }
    /// Se lo escribes a la oficina y ella sabe de quién es.
    private func pedir(_ toca: Mesa?) -> some View {
        HStack(spacing: 10) {
            Mundos.yo.escribir(
                AnyView(
                    TextField("¿Qué necesitas? Escríbelo y el organizador te lleva con quien toque", text: $texto).textFieldStyle(.plain)
                        .focused($dentro).onSubmit { manda(toca) }),
                simbolo: toca == nil ? "bubble.left" : "arrow.turn.down.right", activo: dentro, compacta: false)
            if !texto.isEmpty {
                Button("Llevárselo a \(toca?.letrero ?? "Organizador") ›") { manda(toca) }.buttonStyle(BotonPanel(fuerte: true)).fixedSize()
            }
        }
    }
    private func manda(_ toca: Mesa?) {
        let t = texto.trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty else { return }
        Claude.abrir(toca?.carpeta ?? Persona.yo.organizador, t); texto = ""
    }
    /// Cuántos trabajan y cuántas preguntas hay: una habitación puede estar en las dos cuentas.
    static func frase(_ mesas: [Mesa]) -> String {
        let trabajan = mesas.filter { $0.estado == .trabaja }.count, esperan = mesas.reduce(0) { $0 + $1.preguntas.count }
        let n = { (x: Int) in x < 6 ? ["", "uno", "dos", "tres", "cuatro", "cinco"][x] : "\(x)" }
        let a = trabajan == 0 ? "" : n(trabajan) + (trabajan == 1 ? " está trabajando" : " están trabajando"),
            b = esperan == 0 ? "" : esperan == 1 ? "tienes una pregunta por contestar" : "tienes \(n(esperan)) preguntas por contestar"
        return a.isEmpty && b.isEmpty
            ? "Todo tranquilo. Pulsa una habitación para hablar con su Claude."
            : Texto.mayuscula([a, b].filter { !$0.isEmpty }.joined(separator: " y ")) + "."
    }
}

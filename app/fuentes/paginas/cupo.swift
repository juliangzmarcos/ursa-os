// cupo.swift — cuánto queda de Claude (26 dic 2026): en la ventanita de la barra, bajo el chat y en la oficina. Lo mira el panel (panel/cupo.py)
// sin gastar nada y solo cuando alguien lo tiene delante; las palabras ya vienen puestas.
import SwiftUI

struct Cupo: Equatable {
    let titulo: String, detalle: String, queda: Double, poco: Bool, cuando: Date?
    init?(_ j: J) {
        guard j["hay"].b, !j["titulo"].s.isEmpty else { return nil }
        titulo = j["titulo"].s; detalle = j["detalle"].s; queda = min(1, max(0, j["queda"].d ?? 0)); poco = j["poco"].b
        cuando = Fechas.lee(j["cuando"].s)
    }
    /// En la barra y en la oficina: «53 %».
    var corto: String { "\(Int((queda * 100).rounded())) %" }
    var pila: String { "battery.\(queda > 0.85 ? 100 : queda > 0.6 ? 75 : queda > 0.35 ? 50 : queda > 0.05 ? 25 : 0)percent" }
    var color: Color { poco ? Tono.plazo : Tono.acento }
    /// Todo seguido. Si es de hace rato, se dice de cuándo.
    func dicho(_ ahora: Date) -> String {
        let vieja = cuando.map { ahora.timeIntervalSince($0) > 1800 } ?? false
        return "\(titulo). \(detalle)" + (vieja ? " Mirado a las \(Fechas.hora(cuando ?? ahora))." : "")
    }
}

extension Modelo {
    /// Al momento sale lo último que se supo; si es viejo, el panel lo pregunta y en unos segundos llega lo nuevo.
    @MainActor func mirarCupo() async {
        #if os(macOS)  // al iPhone le llega con lo demás
            for _ in 0..<6 {
                guard let j = try? await Panel.cupo() else { return }
                let c = Cupo(j); if c != cupo { cupo = c }
                guard j["mirando"].b, (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            }
        #endif
    }
}

/// En la ventanita de la barra: lo que queda, como una pila, y cuándo se renueva.
struct FilaDelCupo: View {
    @Environment(Modelo.self) var m
    var body: some View {
        if let c = m.cupo {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    Image(systemName: c.pila).foregroundStyle(c.color)
                    Text(c.titulo).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 0)
                }
                Barrita(trozos: [(c.queda, c.color)], alto: 6)
                if !c.detalle.isEmpty {
                    Text(c.detalle).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14).carta(radio: 14).accessibilityElement(children: .ignore).accessibilityLabel(c.dicho(m.ahora))
        }
    }
}

/// Bajo donde se escribe, en una línea.
struct LineaDelCupo: View {
    @Environment(Modelo.self) var m
    var body: some View {
        if let c = m.cupo {
            HStack(spacing: 6) {
                Image(systemName: c.pila).foregroundStyle(c.color).accessibilityHidden(true)
                Text(c.dicho(m.ahora)).lineLimit(2)
            }.font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#if os(macOS)
    /// En la oficina, donde se ve trabajar a todos: la pila y su número. Al pulsarla, lo demás.
    struct PilaDeLaOficina: View {
        @Environment(Modelo.self) var m
        @State private var abierta = false
        var body: some View {
            if let c = m.cupo {
                Button {
                    abierta = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: c.pila); Text(c.corto).monospacedDigit()
                    }
                }.buttonStyle(BotonMini(color: c.poco ? Tono.plazo : nil)).help(c.dicho(m.ahora)).accessibilityLabel(c.dicho(m.ahora))
                    .popover(isPresented: $abierta, arrowEdge: .bottom) { FilaDelCupo().padding(12).frame(width: 320) }
            }
        }
    }
#endif

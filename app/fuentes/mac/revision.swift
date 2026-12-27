// revision.swift — la revisión de la semana (25 dic 2026). Claude la deja escrita el domingo a las 20:00 y hasta ahora se quedaba en un fichero:
// aquí se lee, se puede volver a las de antes, y con un botón se hace con él.
import SwiftUI

struct Revision: Equatable {
    let fecha: Date?, trozos: [Trozo], otras: [String]
    init(_ j: J) { fecha = Fechas.lee(j["fecha"].s); trozos = j["bloques"].l.compactMap(Trozo.init); otras = j["otras"].l.map(\.s) }
    /// La última que hay, mirando la carpeta: así la semana sabe si tiene que enseñarla sin preguntar al panel.
    static func ultima() -> Date? {
        ((try? FileManager.default.contentsOfDirectory(atPath: Rutas.ursa + "/estado")) ?? []).compactMap {
            $0.hasPrefix("revision-") && $0.hasSuffix(".md") ? Fechas.lee(String($0.dropFirst(9).dropLast(3))) : nil
        }.max()
    }
    /// Se ofrece de domingo a miércoles; después ya es agua pasada, y sigue en ⌘K.
    static func reciente(_ t: Date) -> Date? { ultima().flatMap { (0...3).contains(Fechas.dias(de: $0, a: t)) ? $0 : nil } }
}

struct VistaRevision: View {
    @Environment(Modelo.self) var m
    let cerrar: () -> Void
    var fija: Revision?  // para las fotos
    @State private var r: Revision?
    @State private var cual = ""
    @State private var fallo: String?
    var body: some View {
        let r = fija ?? r
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("La semana, revisada").font(.rotulo(24, .bold))
                    if let f = r?.fecha { Text("La preparó Claude el \(Fechas.larga(f))").font(.callout).foregroundStyle(.secondary) }
                }
                Spacer()
                if let r, !r.otras.isEmpty {
                    Menu("Las de antes") { ForEach(r.otras, id: \.self) { f in Button(Fechas.lee(f).map(Fechas.larga) ?? f) { cual = f } } }
                        .menuStyle(.button).buttonStyle(BotonMini()).fixedSize()
                }
            }
            if let r, r.fecha != nil {
                ScrollView {
                    Apunte(trozos: r.trozos, parte: 0, vistos: .constant([])).frame(maxWidth: .infinity, alignment: .leading).padding(
                        .trailing, 6)
                }
            } else {
                Text(fallo ?? (r == nil ? "Un momento…" : "Todavía no hay ninguna. Claude la prepara los domingos a las 20:00."))
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack {
                Button("Cerrar") { cerrar() }.buttonStyle(BotonPanel()).keyboardShortcut(.cancelAction)
                if r?.fecha != nil {
                    Button("Hacerla con Claude") {
                        cerrar(); Claude.abrir(Persona.yo.organizador, "Vamos a hacer la revisión de la semana. Ya la tienes preparada.")
                    }.buttonStyle(BotonPanel(fuerte: true)).help("Abre el organizador, que decide contigo qué se cambia")
                }
            }
        }
        .padding(28).frame(width: 620, height: 640)
        .task(id: cual) {
            guard fija == nil else { return }
            do { let x = Revision(try await Panel.revisionJ(cual)); withAnimation(.snappy) { self.r = x } } catch {
                fallo = error.localizedDescription
            }
        }
    }
}

/// En la cabecera de la semana, los días en que toca mirarla.
struct AvisoDeRevision: View {
    @Environment(Modelo.self) var m
    var body: some View {
        if !m.discreto, let f = Revision.reciente(m.ahora) {
            Button {
                m.ventanita = .revision
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "checklist").foregroundStyle(Tono.acento)
                    Text("La semana, revisada")
                    Text("del \(Fechas.diaSemana(f))").foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                }
            }.fila().font(.callout)
        }
    }
}

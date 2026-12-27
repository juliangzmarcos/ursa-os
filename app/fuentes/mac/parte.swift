// parte.swift — «Tu parte» (25 dic 2026): lo que has hecho hoy, ayer o esta semana, listo para pegarlo en el grupo de prácticas o mandárselo al
// jefe. Lo escribe el panel (parte.py) con tus proyectos y tus listas: sin Claude, y sin nada privado.
import SwiftUI

struct ParteDelDia: Equatable {
    enum Cuando: String, CaseIterable { case hoy, ayer, semana }
    struct Proyecto: Equatable { let nombre: String, n: Int, minutos: Int, que: [String] }
    let titulo: String, proyectos: [Proyecto], estudio: Int, hecho: [String], texto: String
    init(_ j: J) {
        titulo = j["titulo"].s; estudio = j["estudio"].n; hecho = j["hecho"].l.map(\.s); texto = j["texto"].s
        proyectos = j["proyectos"].l.map {
            Proyecto(nombre: $0["nombre"].s, n: $0["n"].n, minutos: $0["minutos"].n, que: $0["que"].l.map(\.s))
        }
    }
    var vacio: Bool { proyectos.isEmpty && estudio == 0 && hecho.isEmpty }
}

extension Panel {
    static func parte(_ c: ParteDelDia.Cuando) async throws -> ParteDelDia { ParteDelDia(try await parteJ(c.rawValue)) }
}

struct TuParte: View {
    @Environment(Modelo.self) var m
    @State private var cuando = ParteDelDia.Cuando.hoy
    @State private var p: ParteDelDia?
    @State private var copiado = false
    var body: some View {
        Tarjeta(titulo: "Tu parte", nota: "para mandárselo a alguien") {
            HStack(spacing: 10) {
                UnaDeVarias("De cuándo", ParteDelDia.Cuando.allCases, $cuando) {
                    ["hoy": "Hoy", "ayer": "Ayer", "semana": "La semana"][$0.rawValue]!
                }
                Spacer(minLength: 0)
                Button(copiado ? "Copiado" : "Copiar") { copia() }.buttonStyle(BotonMini()).disabled(p?.vacio ?? true)
                    .help("Lo copia como texto, para pegarlo donde quieras")
            }
            if let p {
                if p.vacio { Text(cuando == .hoy ? "Hoy, de momento, nada guardado" : "Nada guardado").foregroundStyle(.secondary) }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(p.proyectos, id: \.nombre) { x in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(Texto.proyecto(x.nombre)).fontWeight(.semibold)
                                Text(
                                    "\(x.n) \(x.n == 1 ? "cambio" : "cambios")" + (x.minutos > 0 ? ", \(Fechas.duracion(x.minutos))" : "")
                                ).font(.callout).foregroundStyle(.secondary)
                            }
                            ForEach(x.que, id: \.self) {
                                Text($0).font(.callout).lineLimit(1).truncationMode(.tail).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if p.estudio > 0 { Text("Estudio: \(Fechas.duracion(p.estudio))").fontWeight(.medium) }
                    if !p.hecho.isEmpty {
                        Text("Terminado: " + p.hecho.joined(separator: "; ")).font(.callout).lineLimit(3).fixedSize(
                            horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .task(id: cuando) {
            copiado = false; if let x = try? await Panel.parte(cuando) { withAnimation(.snappy) { p = x } }
        }
    }
    private func copia() {
        guard let p, !p.vacio else { return }
        Portapapeles.pon(p.texto); copiado = true
    }
}

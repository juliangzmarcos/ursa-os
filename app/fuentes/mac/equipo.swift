// equipo.swift — la oficina en lista: quién es cada uno, qué está haciendo y a quién pedirle qué, para leerlo de un vistazo.
#if os(macOS)
    import SwiftUI

    struct Equipo: View {
        @Environment(Modelo.self) var m
        let mesas: [Mesa], toca: Mesa?
        @State private var abierta: String?
        /// Primero quien te pregunta algo, luego quien trabaja.
        private static let orden: [Mesa.Estado] = [.espera, .trabaja, .libre, .vacia, .privada]
        private static func turno(_ x: Mesa) -> Int { x.pregunta ? 0 : orden.firstIndex(of: x.estado)! }

        var body: some View {
            let l = mesas.enumerated().sorted {
                (Self.turno($0.element), $0.offset) < (Self.turno($1.element), $1.offset)
            }.map(\.element)
            Tarjeta(titulo: "El equipo") {
                VStack(spacing: 0) {
                    ForEach(l) { x in
                        if x.id != l.first?.id { Raya() }
                        Button {
                            abierta = x.id
                        } label: {
                            fila(x)
                        }
                        .fila().opacity(toca == nil || toca == x ? 1 : 0.35)
                        .popover(
                            isPresented: Binding(get: { abierta == x.id }, set: { if !$0, abierta == x.id { abierta = nil } }),
                            arrowEdge: .bottom
                        ) { FichaMesa(mesa: x, cuando: x.hace(m.ahora)) }
                        .accessibilityLabel("\(x.letrero): \(x.para). \(x.dice(m.ahora))")
                    }
                }
            }
            .animation(.easeOut(duration: 0.15), value: toca)
        }

        private func fila(_ x: Mesa) -> some View {
            let viva = x.estado == .trabaja || x.estado == .espera
            return HStack(spacing: 13) {
                CaraDeOso(quien: x.disfraz, lado: 38, duerme: x.estado == .vacia || x.estado == .libre && x.dias(m.ahora) > 0)
                VStack(alignment: .leading, spacing: 2) {
                    Text(x.letrero).font(.body.weight(.semibold))
                    Text(con: viva ? x.dice(m.ahora) : Texto.mayuscula(x.para)).font(.callout).foregroundStyle(viva ? .primary : .secondary)
                        .lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 12)
                Text(x.como(m.ahora)).font(.callout.weight(viva ? .medium : .regular)).foregroundStyle(viva ? x.color : .secondary)
                    .lineLimit(1)
            }.padding(.vertical, 5)
        }
    }
#endif

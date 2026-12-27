// bienvenida.swift — los primeros pasos de quien acaba de instalarlo (25 dic 2026). Los de cada perfil vienen de instalar/perfiles/*/perfil.json, con lo
// que hay que decirle a Claude; los dos últimos son de la app. El que se pulsa queda con su ✓, y se va sola al tenerlos todos, al quitarla o a los 15 días.
#if os(macOS)
    import SwiftUI

    struct Bienvenida: View {
        @Environment(Modelo.self) var m
        @AppStorage("bienvenidaVista") private var vista = false
        @AppStorage("bienvenidaHechos") private var hechos = ""  // los títulos de los que ha pulsado, uno por línea
        static let dias = 15
        static func toca(_ yo: Persona, hechos: String = "", ahora: Date = .now) -> Bool {
            guard let desde = yo.instalado, !yo.empezar.isEmpty,
                ahora < Calendar.current.date(byAdding: .day, value: dias, to: desde) ?? desde
            else { return false }
            return !titulos(yo).allSatisfy(Set(hechos.split(separator: "\n").map(String.init)).contains)
        }
        static func titulos(_ yo: Persona) -> [String] { yo.empezar.map(\.titulo) + [oficina, atajo] }
        static let oficina = "Date una vuelta por la oficina"
        static var atajo: String { "Pulsa \(Paleta.tecla) en cualquier programa" }

        var body: some View {
            if !vista && Self.toca(.yo, hechos: hechos, ahora: m.ahora) {
                Tarjeta(titulo: "Empieza por aquí") {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(Persona.yo.empezar.enumerated()), id: \.offset) { i, p in
                            paso(i + 1, p.titulo, p.detalle) { Claude.abrir(p.carpeta, p.dile) }
                        }
                        let n = Persona.yo.empezar.count
                        paso(n + 1, Self.oficina, "Cada carpeta tuya es una habitación con su oso.") { m.seccion = .oficina }
                        paso(n + 2, Self.atajo, "Para preguntar o apuntar sin cambiar de ventana.") { Paleta.suya?.alternar() }
                        Button("Ya está, quitar esto") { withAnimation(.snappy) { vista = true } }.buttonStyle(BotonMini()).padding(.top, 8)
                    }
                }
            }
        }
        private func paso(_ n: Int, _ t: String, _ s: String, _ hace: @escaping () -> Void) -> some View {
            let ya = hechos.split(separator: "\n").contains { $0 == t }
            return Button {
                if !ya { hechos += t + "\n" }
                hace()
            } label: {
                HStack(spacing: 13) {
                    Group { if ya { Image(systemName: "checkmark") } else { Text("\(n)") } }.font(.system(size: 13, weight: .bold))
                        .foregroundStyle(ya ? AnyShapeStyle(.secondary) : AnyShapeStyle(Tono.sobre)).frame(width: 26, height: 26)
                        .background(ya ? AnyShapeStyle(.quaternary) : AnyShapeStyle(Tono.acento), in: .circle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t).fontWeight(.medium).foregroundStyle(ya ? .secondary : .primary)
                        Text(s).font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0); Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .padding(.vertical, 8)
            }
            .buttonStyle(BotonFila()).accessibilityLabel(ya ? "\(t). Hecho" : t)
        }
    }
#endif

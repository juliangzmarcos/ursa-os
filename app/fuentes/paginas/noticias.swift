// noticias.swift — el oso de las noticias (24 dic 2026): los titulares que le tocan, con el porqué. Los elige el panel (noticias.py) sin gastar cupo.
import SwiftUI

/// Una noticia: al pulsarla se abre en el navegador.
struct FilaNoticia: View {
    @Environment(Modelo.self) var m
    @Environment(\.openURL) var abrir
    let n: Noticia
    @State private var encima = false
    var body: some View {
        Button {
            abrir(n.url)
        } label: {
            HStack(alignment: .top, spacing: 9) {
                Dibujo(n.emoji).frame(width: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: n.titulo).font(.callout.weight(.medium)).lineLimit(3).multilineTextAlignment(.leading).fixedSize(
                        horizontal: false, vertical: true
                    ).underline(encima)
                    Text(verbatim: [n.fuente, n.hace(m.ahora), n.porque].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption)
                        .foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { encima = $0 }.help("Abrir en \(n.url.host ?? "el navegador")")
    }
}

/// La tarjeta de «Hoy»: tres, y las demás si quiere.
struct OsoDeLasNoticias: View {
    @Environment(Modelo.self) var m
    @State private var todas = false
    var body: some View {
        if !m.dia.noticias.isEmpty {
            Tarjeta(titulo: Estilo.conOsos ? "🗞️ El oso de las noticias" : "🗞️ Noticias para ti") {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(m.dia.noticias.prefix(todas ? 12 : 3)) { FilaNoticia(n: $0) }
                    if m.dia.noticias.count > 3 {
                        Button(todas ? "Ver menos" : "Ver \(m.dia.noticias.count - 3) más") { withAnimation(.snappy) { todas.toggle() } }
                            .buttonStyle(.plain).font(.callout).foregroundStyle(Tono.acento)
                    }
                }
            }
        }
    }
}

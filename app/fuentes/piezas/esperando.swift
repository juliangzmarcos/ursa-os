// esperando.swift — lo que se ve mientras llega algo que todavía no está: quién lo trae, qué es y, si tarda más de la cuenta, qué hacer.
import SwiftUI

struct Esperando: View {
    let titulo: String, texto: String, siTarda: String
    /// A los cuántos segundos deja de ser normal.
    var tope = 20.0
    @State private var tarda = false
    var body: some View {
        Tarjeta {
            HStack(spacing: 16) {
                CaraDeOso(quien: "organizador", lado: 58, duerme: tarda)
                VStack(alignment: .leading, spacing: 5) {
                    Text(titulo).font(.system(size: 17, weight: .semibold))
                    Text(tarda ? siTarda : texto).font(.system(size: 13.5)).foregroundStyle(.secondary).fixedSize(
                        horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if !tarda { ProgressView().controlSize(.small) }
            }.accessibilityElement(children: .combine)
        }
        .task {
            try? await Task.sleep(for: .seconds(tope))
            if !Task.isCancelled { tarda = true }
        }
    }
}

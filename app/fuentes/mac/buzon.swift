// buzon.swift — mandar una idea o un fallo sobre UrsaOS (24 dic 2026). Se guarda en el Mac (panel/buzon.py); si esta copia tiene un sitio en GitHub,
// además abre la sugerencia ya escrita en el navegador, y la manda quien la escribe si quiere.
#if os(macOS)
    import SwiftUI

    struct Buzon: View {
        enum Tipo: String, CaseIterable, Identifiable {
            case idea, fallo, recomendacion
            var id: String { rawValue }
            var nombre: String { self == .idea ? "💡 Idea" : self == .fallo ? "🐞 Fallo" : "💬 Recomendación" }
            var pista: String {
                switch self {
                case .idea: "Me gustaría que…"
                case .fallo: "Qué hiciste, qué esperabas y qué pasó"
                case .recomendacion: "Lo que quieras contar"
                }
            }
        }
        @State private var tipo = Tipo.idea
        @State private var texto = ""
        @State private var enGitHub = false
        @State private var manda = false
        @State private var listo: String?
        @State private var fallo: String?
        @FocusState private var dentro: Bool
        let cerrar: () -> Void
        private var limpio: String { texto.trimmingCharacters(in: .whitespacesAndNewlines) }
        var body: some View {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Mandar una idea o un fallo").font(.system(size: 22, weight: .bold))
                    Text("Sirve para mejorar UrsaOS. Se guarda en este Mac.").foregroundStyle(.secondary)
                }
                if let l = listo {
                    VStack(spacing: 10) {
                        Dibujo("📬").font(.system(size: 44)); Text(l).font(.title3.weight(.semibold));
                        Text("¡Gracias!").foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity).padding(.vertical, 34)
                } else {
                    UnaDeVarias("Tipo", Tipo.allCases, $tipo) { $0.nombre }
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $texto).font(.body).scrollContentBackground(.hidden).focused($dentro).padding(8)
                        if texto.isEmpty {
                            Text(tipo.pista).foregroundStyle(.tertiary).padding(.horizontal, 13).padding(.vertical, 8).allowsHitTesting(
                                false)
                        }
                    }
                    .frame(height: 150).background(Tono.suave, in: .rect(cornerRadius: Estilo.radio(12)))
                    if !Persona.yo.repositorio.isEmpty {
                        Toggle("Abrirla también en GitHub, para revisarla y publicarla yo", isOn: $enGitHub)
                        if enGitHub {
                            Text("Lo que se publica en GitHub lo ve todo el mundo. Va lo que escribas y las versiones, nada más.").font(
                                .callout
                            ).foregroundStyle(.secondary)
                        }
                    }
                    if let f = fallo { Text(f).font(.callout).foregroundStyle(Tono.examen) }
                }
                HStack {
                    Spacer()
                    Button(listo == nil ? "Cancelar" : "Cerrar") { cerrar() }.buttonStyle(BotonMini()).keyboardShortcut(.cancelAction)
                    if listo == nil {
                        Button(manda ? "Guardando…" : "Guardar") { guardar() }.buttonStyle(BotonMini(color: Tono.acento)).keyboardShortcut(
                            .return, modifiers: .command
                        ).disabled(limpio.count < 4 || manda)
                    }
                }
            }
            .padding(28).frame(width: 480).onAppear { dentro = true }
        }
        private func guardar() {
            manda = true; fallo = nil
            Task {
                do {
                    let enlace = try await Panel.buzon(tipo.rawValue, limpio)
                    if enGitHub, let u = URL(string: enlace), u.host() == "github.com" { NSWorkspace.shared.open(u) }
                    listo = enGitHub && !enlace.isEmpty ? "Guardado. Termina en el navegador" : "Guardado en el buzón"
                } catch { fallo = error.localizedDescription }
                manda = false
            }
        }
    }
#endif

// buzon.swift — mandar una idea o un fallo sobre UrsaOS (24 dic 2026). Se guarda en el Mac (panel/buzon.py); si esta copia tiene un sitio en GitHub,
// además abre la sugerencia ya escrita en el navegador, y la manda quien la escribe si quiere.
#if os(macOS)
    import SwiftUI

    struct Buzon: View {
        enum Tipo: String, CaseIterable, Identifiable {
            case idea, fallo, recomendacion
            var id: String { rawValue }
            var nombre: String { self == .idea ? "💡 Idea" : self == .fallo ? "🐞 Bug" : "💬 Suggestion" }
            var pista: String {
                switch self {
                case .idea: "I’d like it to…"
                case .fallo: "What you did, what you expected and what happened"
                case .recomendacion: "Anything you want to say"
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
                    Text("Send an idea or a bug").font(.system(size: 22, weight: .bold))
                    Text("It helps make UrsaOS better. It’s saved on this Mac.").foregroundStyle(.secondary)
                }
                if let l = listo {
                    VStack(spacing: 10) {
                        Dibujo("📬").font(.system(size: 44)); Text(l).font(.title3.weight(.semibold));
                        Text("Thank you!").foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity).padding(.vertical, 34)
                } else {
                    UnaDeVarias("Type", Tipo.allCases, $tipo) { $0.nombre }
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $texto).font(.body).scrollContentBackground(.hidden).focused($dentro).padding(8)
                        if texto.isEmpty {
                            Text(tipo.pista).foregroundStyle(.tertiary).padding(.horizontal, 13).padding(.vertical, 8).allowsHitTesting(
                                false)
                        }
                    }
                    .frame(height: 150).background(Tono.suave, in: .rect(cornerRadius: Estilo.radio(12)))
                    if !Persona.yo.repositorio.isEmpty {
                        Toggle("Open it on GitHub too, so I can check it and post it myself", isOn: $enGitHub)
                        if enGitHub {
                            Text("Anything posted on GitHub is public. It includes what you write and the versions, nothing else.").font(
                                .callout
                            ).foregroundStyle(.secondary)
                        }
                    }
                    if let f = fallo { Text(f).font(.callout).foregroundStyle(Tono.examen) }
                }
                HStack {
                    Spacer()
                    Button(listo == nil ? "Cancel" : "Close") { cerrar() }.buttonStyle(BotonMini()).keyboardShortcut(.cancelAction)
                    if listo == nil {
                        Button(manda ? "Saving…" : "Save") { guardar() }.buttonStyle(BotonMini(color: Tono.acento)).keyboardShortcut(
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
                    listo = enGitHub && !enlace.isEmpty ? "Saved. Finish it in your browser" : "Saved in the mailbox"
                } catch { fallo = error.localizedDescription }
                manda = false
            }
        }
    }
#endif

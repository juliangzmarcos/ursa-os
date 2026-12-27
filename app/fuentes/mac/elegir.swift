// elegir.swift — en Ajustes, los mundos con una foto de cómo queda cada uno (las hace app/muestras.sh) y, debajo, las variantes del elegido.
#if os(macOS)
    import SwiftUI

    struct ElegirEstilo: View {
        @Environment(Modelo.self) var m
        var body: some View {
            VStack(alignment: .leading, spacing: 16) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 3), spacing: 16) {
                    ForEach(Estilo.Tema.allCases.prefix(6)) { BotonDeMundo(tema: $0) }
                }
                ForEach(Estilo.Tema.allCases.dropFirst(6)) { BotonDeMundo(tema: $0, tumbado: true) }
                Divider()
                if m.estilo.tema == .carrete { TusFotos() } else { Variantes() }
            }
            .padding(.vertical, 4)
        }
    }

    /// Las del mundo elegido.
    private struct Variantes: View {
        @Environment(Modelo.self) var m
        var body: some View {
            HStack(spacing: 6) {
                ForEach(m.estilo.tema.ficha.variantes) { c in
                    let si = m.estilo.variante == c
                    Button {
                        m.ponerEstilo(Estilo(m.estilo.tema, c.nombre))
                    } label: {
                        HStack(spacing: 6) {
                            Circle().fill(c.papel ?? c.color).frame(width: 13, height: 13).overlay {
                                Circle().strokeBorder(.primary.opacity(0.25), lineWidth: 0.5)
                            }.environment(\.colorScheme, m.estilo.tema.ficha.modo == .siempreDeNoche ? .dark : .light)
                            Text(c.nombre).font(.system(size: 12, weight: si ? .semibold : .regular)).lineLimit(1).fixedSize()
                        }
                        .padding(.horizontal, 9).frame(height: 26).background(.primary.opacity(si ? 0.12 : 0), in: .capsule)
                        .contentShape(.capsule)
                    }
                    .buttonStyle(.plain).accessibilityLabel("Variante \(c.nombre)").accessibilityAddTraits(si ? .isSelected : [])
                }
                Spacer(minLength: 0)
            }.foregroundStyle(.primary)
        }
    }

    /// Un mundo, con su foto y su nombre escrito con su letra. Al tocarlo cambia la app entera. `tumbado`: la foto a la izquierda, para el que
    /// ocupa una fila entera.
    struct BotonDeMundo: View {
        @Environment(Modelo.self) var m
        let tema: Estilo.Tema
        var conFrase = true, tumbado = false
        var anchoTumbado: CGFloat = 170
        var body: some View {
            let si = m.estilo.tema == tema, f = tema.ficha
            let forma =
                tumbado
                ? AnyLayout(HStackLayout(alignment: .center, spacing: 14)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
            Button {
                if !si { m.ponerMundo(tema) }
            } label: {
                forma {
                    Muestra(tema: tema, ahora: m.ahora).frame(maxWidth: tumbado ? anchoTumbado : .infinity).clipShape(
                        .rect(cornerRadius: 8)
                    ).overlay {
                        RoundedRectangle(cornerRadius: 8).strokeBorder(
                            si ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.15)), lineWidth: si ? 3 : 1)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        // con su letra, no con la del mundo en que se está
                        Text(tema.rawValue).font(f.rotula(15)).fontDesign(f.letra).padding(.top, tumbado ? 0 : 3)
                        if conFrase {
                            Text(f.dice).font(.system(size: 11.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    if tumbado { Spacer(minLength: 0) }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain).frame(maxWidth: .infinity, alignment: .topLeading)
            .accessibilityLabel("Mundo \(tema.rawValue): \(f.dice)").accessibilityAddTraits(si ? .isSelected : [])
        }
    }

    /// Una foto de «Hoy» en ese mundo, con un día inventado. Si no está (una copia sin terminar), su dibujo.
    struct Muestra: View {
        let tema: Estilo.Tema, ahora: Date
        private static let fotos: [Estilo.Tema: NSImage] = Dictionary(
            uniqueKeysWithValues: Estilo.Tema.allCases.compactMap { t in
                Bundle.main.url(forResource: Texto.sinTildes(t.rawValue.lowercased()), withExtension: "jpg", subdirectory: "muestras")
                    .flatMap(NSImage.init(contentsOf:)).map { (t, $0) }
            })
        var body: some View {
            Color.clear.aspectRatio(1180.0 / 780, contentMode: .fit).overlay {
                if let f = Self.fotos[tema] {
                    Image(nsImage: f).resizable().interpolation(.high).scaledToFill().allowsHitTesting(false)
                } else {
                    Portada(ahora: ahora, estilo: Estilo(tema))
                }
            }
        }
    }
#endif

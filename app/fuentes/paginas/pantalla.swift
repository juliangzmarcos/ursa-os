// pantalla.swift — lo que se ve en cada parte, igual en el Mac y en el iPhone.
import SwiftUI

/// Lo de la derecha, con el aviso de «hecho» abajo.
struct Pantalla: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    var fija: Modelo.Seccion?  // en el iPhone, cada pestaña la suya
    var body: some View {
        Group {
            if !m.hayDatos {
                Esperando(  // la primera vez, o el rato que tarda el panel en sacar el día
                    titulo: movil ? "I don’t have your day yet" : "Getting your day ready",
                    texto: movil
                        ? "I’m fetching it from your Mac."
                        : "The first time takes a few seconds: I’m reading your calendar, your deadlines and your folders. If your Mac asks about “python3”, that’s me: please allow it.",
                    siTarda: movil
                        ? "I can’t reach your Mac. I’ll fetch it as soon as it’s on and connected."
                        : "It’s taking longer than usual. Quit UrsaOS with ⌘Q and open it again; if nothing changes, Settings (⌘ and comma) shows what isn’t starting.",
                    tope: movil ? 12 : 45
                ).frame(maxWidth: 520).padding(24)
            } else {
                switch fija ?? m.seccion {
                case .hoy: VistaHoy()
                case .claude: VistaClaude()
                case .semana: VistaSemana()
                case .plazos: VistaPlazos()
                case .uni: VistaUni()
                case .repaso: VistaRepaso()
                case .oficina, .proyectos, .avisos: OtrasDelMac()
                }
            }
        }
        // Los mínimos, a 0 y siempre: sin ellos la ventana pregunta cuánto necesita lo de dentro, y «Hoy» contesta según el ancho que tenga en
        // ese instante. Al esconder la izquierda se corregían sin parar y macOS cerraba la app (25 dic)
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity).modifier(ConFondo(s: fija ?? m.seccion))
        .sensoryFeedback(.success, trigger: m.fiesta) { _, y in y != nil }.sensoryFeedback(.success, trigger: m.hecho?.id) { _, y in
            y != nil
        }.sensoryFeedback(.selection, trigger: m.propuesta) { _, y in y != nil }
        .overlay {
            Confeti(desde: m.fiesta).task(id: m.fiesta) { if m.fiesta != nil { try? await Task.sleep(for: .seconds(2.5)); m.fiesta = nil } }
        }
        .overlay(alignment: .bottom) {
            if let c = m.propuesto {
                LoPropuesto(c: c)
            } else if let h = m.hecho {
                HStack(spacing: 14) {
                    Label("Done: \(h.titulo)", systemImage: "checkmark.circle.fill").lineLimit(1)
                    Button("Undo") { Task { await m.deshacer() } }.controlSize(.small)
                }
                .padding(.horizontal, 16).padding(.vertical, 10).background(Tono.tinta, in: .capsule).foregroundStyle(Tono.fondo).padding(
                    16)
            } else if let t = m.mensaje {
                Text(t).padding(.horizontal, 16).padding(.vertical, 10).background(Tono.tinta, in: .capsule).foregroundStyle(Tono.fondo)
                    .padding(16)
            } else {
                #if os(iOS)
                    if !m.movil.lentas.isEmpty { PreguntandoAlMac() }
                #endif
            }
        }
        .animation(.snappy, value: m.propuesto).animation(.snappy, value: m.mensaje).animation(.snappy, value: m.hecho?.id)
    }
}

#if os(iOS)
    /// Lo que no viene adelantado va y vuelve por iCloud: se dice, y cuánto suele tardar.
    private struct PreguntandoAlMac: View {
        var body: some View {
            HStack(spacing: 9) {
                ProgressView().controlSize(.small).tint(Tono.fondo); Text("Asking your Mac: about 15 seconds")
            }
            .padding(.horizontal, 16).padding(.vertical, 10).background(Tono.tinta, in: .capsule).foregroundStyle(Tono.fondo).padding(16)
            .transition(.opacity)
        }
    }
#endif

/// En el Mac lo de detrás lo pone la ventana; en el iPhone, cada pestaña el suyo.
private struct ConFondo: ViewModifier {
    let s: Modelo.Seccion
    func body(content: Content) -> some View {
        #if os(macOS)
            content
        #else
            content.background { Mundos.yo.fondo(s).ignoresSafeArea() }
        #endif
    }
}

/// La oficina, «Proyectos» y «Avisos» van de cosas del Mac: el iPhone no las lleva.
struct OtrasDelMac: View {
    @Environment(Modelo.self) var m
    var body: some View {
        #if os(macOS)
            switch m.seccion {
            case .oficina: VistaOficina();
            case .proyectos: VistaProyectos();
            default: VistaAvisos()
            }
        #endif
    }
}

/// La letra y la luz de toda la ventana. Al cambiar de mundo se rehace entera: casi todo lo que pinta lo pregunta una vez.
struct ConEstilo: ViewModifier {
    @Environment(Modelo.self) var m
    var rehacer = true
    @ViewBuilder func body(content: Content) -> some View {
        let f = m.estilo.tema.ficha
        let suya = content.id(rehacer ? m.estilo.id : "").modifier(ConLetra(f: f)).tint(Tono.acento).modifier(
            ConLuz(oscuro: m.estilo.aOscuras(m.ahora)))
        #if os(macOS)
            suya.modifier(MiraSiSeVe())
        #else
            suya
        #endif
    }
}
/// La letra del mundo, en todo. Si es la de serie no se dice nada: decirlo cambiaría por ella las que van por su nombre (la de escribir a mano).
struct ConLetra: ViewModifier {
    let f: FichaDelMundo
    func body(content: Content) -> some View {
        content.fontDesign(f.letra == .default ? nil : f.letra).fontWidth(f.ancho == .standard ? nil : f.ancho)
    }
}
/// Hay mundos que son siempre de noche y otros que siguen la hora; los demás, lo que diga el Mac.
struct ConLuz: ViewModifier {
    let oscuro: Bool?
    func body(content: Content) -> some View {
        if let oscuro {
            content.environment(\.colorScheme, oscuro ? .dark : .light).preferredColorScheme(oscuro ? .dark : .light)
        } else {
            content
        }
    }
}

// permisos.swift — lo que «Hoy» te pide una vez para poder ayudarte: avisarte, abrirse sola y ver tu calendario.
import SwiftUI

/// Lo que hay que saber antes que nada: que falta un permiso, que lo que se ve es viejo, que acaba de llegar… Casi siempre, nada.
struct AvisosDeHoy: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    #if os(macOS)
        @Environment(Avisador.self) var avisador
    #endif
    var body: some View {
        #if os(macOS)
            if !movil {
                HayVersionNueva()
                if avisador.permiso == .sinPedir { PideAvisos() } else if avisador.preguntaInicio { PideInicio() }
            }
        #endif
        if m.dia.sinCalendario { SinCalendario() }  // antes que los primeros pasos: sin él no sale nada
        #if os(macOS)
            Bienvenida()
        #endif
        if let v = m.viejo {
            let dice =
                movil
                ? "Your Mac’s latest, \(v). It refreshes when you open it."
                : "What you see is \(v): UrsaOS’s panel isn’t updating."
            Label(dice, systemImage: movil ? "laptopcomputer.slash" : "clock.badge.exclamationmark").font(.callout).padding(12).frame(
                maxWidth: .infinity, alignment: .leading
            ).carta(radio: 12)
        }
    }
}

#if os(macOS)
    struct PideAvisos: View {
        @Environment(Avisador.self) var a
        var body: some View {
            HStack(spacing: 14) {
                Image(systemName: "bell.badge.fill").font(.title2).foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Shall I tell you when it’s time to study?").fontWeight(.semibold)
                    Text("And if there’s an urgent email or something only you can fix. Nothing else.").font(.callout).foregroundStyle(
                        .secondary)
                }
                Spacer()
                Button("Turn on alerts") { a.pedir() }.buttonStyle(.borderedProminent)
            }
            .aviso(Tono.acento)
        }
    }

    /// El segundo paso: cerrada no puede avisar.
    struct PideInicio: View {
        @Environment(Avisador.self) var a
        var body: some View {
            HStack(spacing: 14) {
                Image(systemName: "power").font(.title2).foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Shall I open when your Mac starts?").fontWeight(.semibold)
                    Text("I can’t alert you while I’m closed.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Not now") { a.noAlIniciar() }
                Button("Yes") { a.ponerAlIniciar(true) }.buttonStyle(.borderedProminent)
            }
            .aviso(Tono.acento)
        }
    }
#endif

/// Lo primero que le puede pasar a alguien que acaba de llegar: sin permiso, el día sale vacío y parece que no tiene nada (25 dic).
struct SinCalendario: View {
    @Environment(\.movil) var movil
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "calendar.badge.exclamationmark").font(.title2).foregroundStyle(Tono.plazo)
            VStack(alignment: .leading, spacing: 2) {
                Text("I can’t see your calendar").fontWeight(.semibold)
                Text(
                    movil
                        ? "Fix it on your Mac: System Settings → Privacy & Security → Calendars."
                        : "That’s why nothing shows. Turn on “python3” (or “Python”) in the list, and it appears in a few minutes."
                ).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            #if os(macOS)
                Button("Open the permissions") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
                }.buttonStyle(.borderedProminent)
            #endif
        }
        .aviso(Tono.plazo)
    }
}

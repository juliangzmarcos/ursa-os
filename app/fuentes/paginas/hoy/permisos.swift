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
                ? "Lo último de tu Mac, \(v). Se pone al día cuando lo abras."
                : "Lo que ves es \(v): el panel de UrsaOS no se está actualizando."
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
                    Text("¿Te aviso cuando toque estudiar?").fontWeight(.semibold)
                    Text("Y si hay un correo urgente o algo que tengas que arreglar tú. Nada más.").font(.callout).foregroundStyle(
                        .secondary)
                }
                Spacer()
                Button("Activar avisos") { a.pedir() }.buttonStyle(.borderedProminent)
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
                    Text("¿Me abro sola al encender el Mac?").fontWeight(.semibold)
                    Text("Si estoy cerrada, no puedo avisarte.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Ahora no") { a.noAlIniciar() }
                Button("Sí") { a.ponerAlIniciar(true) }.buttonStyle(.borderedProminent)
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
                Text("No puedo ver tu calendario").fontWeight(.semibold)
                Text(
                    movil
                        ? "Se arregla en tu Mac: Ajustes del Sistema → Privacidad y seguridad → Calendarios."
                        : "Por eso no sale nada. Activa «python3» (o «Python») en la lista, y en unos minutos aparece."
                ).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            #if os(macOS)
                Button("Abrir los permisos") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
                }.buttonStyle(.borderedProminent)
            #endif
        }
        .aviso(Tono.plazo)
    }
}

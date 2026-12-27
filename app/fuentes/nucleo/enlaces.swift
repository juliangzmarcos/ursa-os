// enlaces.swift — ursaos://semana abre la app en la Semana: lo usan los widgets. Cualquier página puede llamar a un enlace así, y por eso
// solo llevan de una parte a otra: no apuntan, ni marcan, ni ponen en marcha nada. El de enlazar el iPhone solo abre la pantalla que lo pregunta.
import SwiftUI

extension Modelo {
    static let enlaces: [String: Seccion] = [
        "hoy": .hoy, "claude": .claude, "oficina": .oficina, "semana": .semana, "plazos": .plazos, "uni": .uni, "repaso": .repaso,
        "proyectos": .proyectos, "avisos": .avisos,
    ]

    /// ¿Se ha entendido el enlace?
    @discardableResult func abrir(_ u: URL) -> Bool {
        if u.isFileURL {
            #if os(macOS)
                // El carrete que le ha pasado alguien, abierto con doble clic: se mete y se pone
                if u.pathExtension.lowercased() == Carrete.extensionDeFichero {
                    seccion = .hoy; Task { await decir(await meterEnElCarrete([u])) }
                    return true
                }
            #endif
            // El chat de clase, compartido desde WhatsApp en el iPhone
            guard ["zip", "txt"].contains(u.pathExtension.lowercased()), !Persona.yo.estudios.isEmpty else { return false }
            asignatura = nil; seccion = .uni;
            MainActor.assumeIsolated {
                grupo.cargar(); grupo.abre(u, self)
            }
            return true
        }
        guard u.scheme == "ursaos", let que = u.host()?.lowercased() else { return false }
        #if os(iOS)
            if que == "enlazar" {
                guard
                    let k = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "k" })?.value
                        .flatMap(Sobre.clave)
                else { return false }
                MainActor.assumeIsolated { movil.porEnlazar = k }; enlazando = true
                return true
            }
        #endif
        if que == "estudiar" {
            asignatura = nil
            #if os(macOS)
                if !rincon { abrirRincon() }
            #else
                seccion = .uni
            #endif
            return true
        }
        guard let s = Self.enlaces[que] else { return false }
        asignatura = nil; seccion = s
        #if os(macOS)
            if !conReloj { rincon = false }
        #endif
        return true
    }
    /// Con un reloj en marcha, el rincón no se quita solo.
    private var conReloj: Bool { reloj != nil }
}

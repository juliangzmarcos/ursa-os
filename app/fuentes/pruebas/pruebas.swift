// pruebas.swift — las cuentas de la app, comprobadas: UrsaOS --pruebas (las pasa construir.sh). Aquí, lo común; cada tema, en su fichero.
import SwiftUI

enum Pruebas {
    /// Alguien inventado, para que las pruebas no dependan de quién la use.
    static let ada = Persona(
        J(
            v: [
                "nombre": "Ada", "raiz": "/tmp/dev", "estudios": "universidad", "personal": "personal", "proyectos": "proyectos",
                "dudas": "pruebas/dudas", "promesas": "personal/mente", "fuera": "viaje|✈️|🚆", "hay": true, "campus": "Moodle",
                "sin": ["notas-de-voz"], "calendarios": ["Personal", "Universidad"],
                "tiempo": ["ciudad": "Soria", "lat": 41.76, "lon": -2.46, "zona": "Europe/Madrid"],
                "accesos": [
                    ["icono": "🎓", "texto": "Universidad", "nombre": "universidad", "carpeta": "universidad"],
                    ["icono": "🚗", "texto": "Coche", "nombre": "area", "area": "coche", "carpeta": "personal/coche"],
                ],
            ] as [String: Any]))

    static var mal = 0, bien = 0
    static func igual<T: Equatable>(_ a: T, _ b: T, _ que: String) {
        if a == b { bien += 1 } else { mal += 1; print("✗ \(que): \(a) ≠ \(b)") }
    }
    static func ev(_ i: String, _ f: String, _ t: String, _ tipo: String, todo: Bool = false) -> [String: Any] {
        ["inicio": i, "fin": f, "titulo_corto": t, "tipo": tipo, "todoElDia": todo, "lugar": ""]
    }
    static func dia(uni: String = "", min: Int = 0) -> Dia {
        Dia.de(
            J(
                v: [
                    "generado": "2026-12-24 16:00:00",
                    "semana": [
                        "eventos": [
                            ev(
                                "2026-12-24 16:30", "2026-12-24 18:00",
                                "📚 Química, bloque 1: enlaces y geometría, con ejemplos (1 h 30)", "estudio"),
                            ev("2026-12-24 11:45", "2026-12-24 13:45", "🎸 Clase de guitarra con Leo en Soria", "personal"),
                            ev(
                                "2026-12-22 00:00", "2026-12-27 23:59", "🚆 Pirineos, del 22 al 27 — vuelta el dom 27", "personal",
                                todo: true),
                        ]
                    ],
                    "actividad": [
                        "fecha": "2026-12-24", "areas": uni.isEmpty ? [] : [["area": "universidad", "minutos": min, "ultimo": uni]],
                    ],
                    "promesas": ["error": "algo"], "examenes": ["error": "algo"],
                ] as [String: Any]))
    }
    static func t(_ h: String) -> Date { Fechas.lee("2026-12-24 " + h)! }
    static let el23 = Fechas.lee("2026-12-23 18:00")!

    static func todas() -> Int32 {
        persona(); sobres(); clasesHechas(); loDelDia25()
        queToca(); losPlazos(); loDelPanel(); loDeCadaDia(); laSemana(); losAvisos()
        laCharla(); elCamino(); elCuatri(); elRincon(); laSala(); losSonidos(); elTest(); huecos()
        laOficina(); lasNoticias(); ventanas(); deFuera()
        paraEnsenar(); laOsa(); pedirUnHueco(); elParte()
        MainActor.assumeIsolated {
            izquierda(); elCarrete(); laVersionNueva()
        }
        deLejos(); elGrupo(); lasDudas()
        print("\(bien) bien, \(mal) mal")
        return mal == 0 ? 0 : 1
    }

    static func persona() {
        Persona.yo = Persona(); igual(Saludo.de(Fechas.lee("2026-12-24 09:00")!), "Buenos días", "persona: sin nombre, el saludo solo")
        igual(
            [Accion.todas.map(\.nombre).contains("estudiar"), Modelo.Seccion.suyas.contains(.uni)], [false, true],
            "persona: sin estudios no hay atajos de estudiar; hasta saber quién es, se ve todo")
        Persona.yo = Persona(J(v: ["nombre": "Leo", "hay": true, "estudios": ""] as [String: Any]))
        igual(
            [
                Modelo.Seccion.suyas.contains(.uni), Modelo.Seccion.suyas.contains(.repaso),
                Modelo.Seccion.gruposSuyos.contains { $0.0 == "La uni" },
            ], [false, false, false], "persona: sin estudios, ni Uni ni Repaso")
        igual(
            [Persona.yo.organizador, Persona.yo.zona, Persona.yo.ciudad], ["organizador", "auto", ""],
            "persona: lo que falta, lo de siempre")
        igual([ParteDeHoy.estudio.deEstudiar, ParteDeHoy.orden.deEstudiar], [true, false], "persona: sin tarjetas de estudiar")
        let pasos = [["titulo": "Monta tu curso", "detalle": "Con una foto", "carpeta": "uni", "dile": "¡Hola!"]]
        let nueva = Persona(J(v: ["nombre": "Leo", "hay": true, "instalado": "2027-05-12 10:00", "empezar": pasos] as [String: Any]))
        let dia = Fechas.lee("2027-05-13 09:00")!, todos = Bienvenida.titulos(nueva).joined(separator: "\n")
        igual(
            [
                Bienvenida.toca(Persona.yo, ahora: dia), Bienvenida.toca(nueva, ahora: dia),
                Bienvenida.toca(nueva, hechos: "Monta tu curso\n", ahora: dia),
                Bienvenida.toca(nueva, hechos: todos, ahora: dia), Bienvenida.toca(nueva, ahora: Fechas.lee("2027-05-28 09:00")!),
            ], [false, true, true, false, false], "bienvenida: solo recién instalado, hasta que los hace todos o pasan 15 días")
        igual(nueva.empezar.first?.carpeta, "uni", "bienvenida: cada paso, en su carpeta")
        Persona.yo = ada
        igual(Saludo.de(Fechas.lee("2026-12-24 22:00")!), "Buenas noches, Ada", "persona: su nombre")
        igual(
            (Accion.atajos + Accion.masAtajos).map(\.texto),
            ["Organizar", "Apuntes", "Estudiar", "Cierre del día", "Moodle", "Estoy en clase", "Diario"],
            "persona: solo los botones que usa, y su campus")
        igual(Accion.claude.map(\.carpeta), ["universidad", "personal/coche"], "persona: sus accesos, cada uno en su carpeta");
        igual(Accion.claude[1].p, ["area": "coche"], "persona: y el panel sabe qué área es")
        igual([Persona.yo.esFuera("🚆 A Pirineos"), Persona.yo.esFuera("Comida familiar")], [true, false], "persona: cuándo está fuera")
        igual(Claude.dev, "/tmp/dev", "persona: su raíz")
    }
}

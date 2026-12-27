// pruebas-de-dudas.swift — «¿Qué no te sale?»: se lee bien lo que manda el panel, lo tapado sigue tapado y las palabras de la IA del Mac llegan limpias.
import SwiftUI

extension Pruebas {
    static func lasDudas() {
        let j = J(v: [
            "titulo": "Cada cuánto sale una franja", "nota": "min 21:30", "cuelga": ["La doble rendija"],
            "ruta": "universidad/optica/apuntes/topic-1-waves.md",
            "linea": 31, "asig": "optica", "nombre": "Óptica", "num": "1", "tema": "Ondas",
            "bloques": [
                ["t": "texto", "x": "Con ángulos pequeños"], ["t": "raro", "x": "?"], ["t": "texto", "x": "se juntan"],
                ["t": "tapado", "x": "El problema de clase", "dentro": [["t": "texto", "x": "4,5 mm"], ["t": "raro"]]],
            ],
            "aqui": 2, "antes": ["linea": 16, "titulo": "La doble rendija"], "despues": NSNull(),
        ])
        let h = Pasaje(j)
        igual(
            [h.sitio.donde, h.sitio.dondeEntero, h.camino], ["Óptica · 1", "Óptica · 1 · Ondas", "1 · Ondas › La doble rendija"],
            "dudas: dónde está")
        igual([h.trozos.count, h.aqui ?? -1], [3, 1], "dudas: si hay un trozo que no sabe pintar, la marca no se corre")
        igual(
            [h.trozos[2].t == .tapado, h.trozos[2].dentro.count == 1, h.trozos[2].tapas == 0], [true, true, true],
            "dudas: lo tapado llega tapado")
        igual([h.antes?.titulo, h.despues?.titulo], ["La doble rendija", nil], "dudas: los de al lado")
        igual(h.sitio.al(h.antes!).id, "universidad/optica/apuntes/topic-1-waves.md:16", "dudas: y se va a ellos en el mismo apunte")
        let sin = Encontrado(J(v: ["titulo": "x", "nombre": "Óptica", "tema": "Proyecto"]))
        igual([sin.donde, sin.dondeEntero], ["Óptica · Proyecto", "Óptica · Proyecto"], "dudas: sin número, el nombre del tema")
        igual(
            IALocal.sueltas(
                "Autovalores, eigenvalues; Eigenvalues, x,  polinomio característico.\nmatriz", sin: "cómo saco los autovalores"),
            ["eigenvalues", "polinomio característico", "matriz"], "dudas: lo de la IA, sin repetir ni devolverle lo suyo")
        igual(IALocal.sueltas("", sin: "x"), [], "dudas: si la IA no dice nada, nada")
        igual(IALocal.sueltas((1...20).map { "palabra \($0)" }.joined(separator: ","), sin: "").count, 8, "dudas: ocho como mucho")
        UserDefaults.standard.removeObject(forKey: "dudas")
        for x in ["uno dos", "tres", "Uno Dós", "a", " ", "4444", "5555", "6666", "7777", "8888"] { Duda.apunta(x) }
        igual(Duda.ultimas, ["8888", "7777", "6666", "5555", "4444", "Uno Dós"], "dudas: las seis últimas, sin repetir")
        UserDefaults.standard.removeObject(forKey: "dudas")
        #if os(macOS)
            igual(
                VistaDuda.pide("por qué se juntan las franjas", h),
                "No me sale esto: por qué se juntan las franjas. Está en universidad/optica/apuntes/topic-1-waves.md, en «Cada cuánto sale una franja». Explícamelo con un ejemplo y luego pregúntame tú.",
                "dudas: a Claude se le dice dónde está")
            igual(
                VistaDuda.pide("agujeros negros", nil),
                "No me sale esto: agujeros negros. No lo encuentro en mis apuntes. Explícamelo con un ejemplo y luego pregúntame tú.",
                "dudas: y si no está, también")
        #endif
        MainActor.assumeIsolated {
            let m = Modelo()
            m.duda = Duda(texto: "x"); m.asignatura = "optica"; igual(m.duda == nil, true, "dudas: al cambiar de asignatura, se cierra")
        }
    }
}

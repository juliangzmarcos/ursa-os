// pruebas-del-edificio.swift — la oficina: de quién es cada cosa, que todas las habitaciones quepan y que nadie atraviese paredes.
import SwiftUI

extension Pruebas {
    static func laOficina() {
        // La oficina
        let ms2 = [("universidad", "estud|exam"), ("coche", "coche|frena"), ("mente", "agobi")].map {
            Mesa(J(v: ["nombre": $0.0, "carpeta": $0.0, "palabras": $0.1, "estado": "libre"]))
        }
        igual(Mesa.para("el COCHE hace un ruido al frenar", ms2)?.id, "coche", "oficina: de quién es")
        igual(Mesa.para("comprar pan", ms2)?.id, nil, "oficina: si no está claro, de nadie")
        igual(Mesa.para("estudio en el coche", ms2)?.id, nil, "oficina: ni si empatan")
        // El edificio: todas caben, ninguna pisa a otra y nadie se sale de la suya, haya las carpetas que haya y sea como sea la ventana
        var fuera = 0, encima = 0, saltos = 0, estrechas = 0
        for n in [1, 2, 3, 5, 9, 10, 11, 14, 23] {
            for ancho in [340.0, 640, 950, 1400] {
                let (r, k) = TamanoDelEdificio.medidas(n, ancho: ancho, alto: 700),
                    todo = CGRect(origin: .zero, size: r.tamano).insetBy(dx: -1, dy: -1)
                if r.habitaciones.count < n || abs(r.tamano.width * k - ancho) > 1 { fuera += 1 }
                for (a, h) in r.habitaciones.enumerated() {
                    if !(r.hueco(a) + r.letrero(a)).allSatisfy(todo.contains) { fuera += 1 }
                    if h.ancho < 88 { estrechas += 1 }
                    let vecinas = r.habitaciones.enumerated().filter {
                        $0.offset != a && $0.element.planta == h.planta && $0.element.lado == h.lado
                    }
                    if vecinas.contains(where: { $0.element.desde < h.desde + h.ancho && h.desde < $0.element.desde + $0.element.ancho }) {
                        encima += 1
                    }
                    let sala = Sala.allCases[a % Sala.allCases.count], silla = CGPoint(x: h.ancho * sala.silla.x, y: sala.silla.d),
                        otra = CGPoint(x: h.ancho * sala.otra.x, y: sala.otra.d)
                    let u = Rutina(
                        desde: Quehacer.puerta(h.lado, ancho: h.ancho),
                        pasos: [Paso(p: silla, dura: 2, gesto: .teclea), Paso(p: otra, dura: 1, gesto: .lee)]
                    ) { r.ruta(a, sala, de: $0, a: $1) }
                    var antes = u.en(0).p
                    for f in 1...900 {
                        let q = u.en(Double(f) / 30).p
                        if hypot(q.x - antes.x, q.y - antes.y) > Rutina.paso / 30 + 0.01 { saltos += 1 }
                        if q.x < 0 || q.x > h.ancho || q.y < 0 || q.y > 100 { fuera += 1 }
                        antes = q
                    }
                }
            }
        }
        igual([fuera, encima, saltos, estrechas], [0, 0, 0, 0], "edificio: caben todas, sin pisarse, y nadie se sale ni da saltos")
        igual(
            [Torre.reparto(9, 4), Torre.reparto(7, 4), Torre.reparto(5, 3), Torre.reparto(9, 2)],
            [[4, 3, 2], [4, 3], [3, 2], [2, 2, 2, 2, 2]], "edificio: cuántas por planta")
        let vd = Vida(), casa = [Paso(p: CGPoint(x: 60, y: 50), dura: 9, gesto: .teclea)],
            asoma = [Paso(p: CGPoint(x: 90, y: 7), dura: 9, gesto: .saluda)], recto = { (a: CGPoint, b: CGPoint) in [a, b] }
        let e1 = vd.sitio("x", "trabaja", casa, entra: .zero, t: 100, ruta: recto),
            e2 = vd.sitio("x", "espera", asoma, entra: .zero, t: 100.01, ruta: recto),
            e3 = vd.sitio("x", "espera", asoma, entra: .zero, t: 130, ruta: recto)
        igual(
            [e1.p == casa[0].p, hypot(e2.p.x - e1.p.x, e2.p.y - e1.p.y) < 1, e2.gesto == nil, e3.p == asoma[0].p, e3.gesto == .saluda],
            Array(repeating: true, count: 5), "edificio: si cambia lo que hace, va andando")
        // Quien está libre sale un rato, y nunca viajan dos a la vez en el ascensor
        var juntos = 0
        for cuantos in 1...4 {
            for f in 0..<1100 {
                if (0..<cuantos).filter({ if case .viaja = Paseo(Double(f) / 10, turno: $0, de: cuantos).tramo { true } else { false } })
                    .count > 1
                {
                    juntos += 1
                }
            }
        }
        igual(juntos, 0, "edificio: de uno en uno en el ascensor")
        var piso = vd.ascensor(a: 0, t: 0), tirones = 0
        for f in 1...400 {
            let q = vd.ascensor(a: f < 200 ? 3 : 1, t: Double(f) / 20); if abs(q - piso) > 0.06 { tirones += 1 }; piso = q;
            if f == 199, q != 3 { tirones += 100 }
        }
        igual([Double(tirones), piso], [0, 1], "edificio: el ascensor llega y no da tirones")
        let pl = { (id: String, recibe: Bool) in
            Quehacer.plan(ms2.first { $0.id == id }!, ancho: 200, ahora: t("12:00"), recibe: recibe).clave
        }
        igual([pl("universidad", false), pl("coche", true)], ["duerme", "recibe"], "edificio: a quien le toca, te recibe")
        igual(
            Buscador.deClaude("el coche hace ruido", ms2, nil, t("12:00")).map(\.que), [.claude("coche", "el coche hace ruido")],
            "buscador: llevárselo al que toca")
        igual(
            Buscador.deClaude("", ms2, unCamino.siguiente(t("12:00")), t("12:00")).first?.nota, "hoy · 11:30 · 1 h 15",
            "buscador: vacío, lo siguiente que estudiar")
        igual(Modelo.Seccion.grupos.flatMap(\.1), Modelo.Seccion.allCases, "a la izquierda están todas las partes")
    }

    static func lasNoticias() {
        // Las noticias: son de fuera, y un enlace que no sea de una web no entra
        let nt = { (u: String, q: String) in
            Noticia(J(v: ["titulo": q, "url": u, "fuente": "Xataka", "fecha": "2026-12-24 09:00", "porque": "es tu carrera"]))
        }
        igual(
            [
                nt("https://www.xataka.com/a", "Hola") != nil, nt("file:///etc/passwd", "Hola") != nil,
                nt("javascript:alert(1)", "Hola") != nil, nt("https://x.com", "") != nil, nt("", "Hola") != nil,
            ], [true, false, false, false, false], "noticias: solo enlaces de webs")
        igual(
            [nt("https://a.b/c", "x")!.hace(t("12:00")), nt("https://a.b/c", "x")!.hace(t("09:20"))], ["hace 3 h", "ahora mismo"],
            "noticias: cuándo")
    }
}

// escena.swift — una habitación entera, de una vez y quieta, con quien haya dentro. Es la «foto» de la portada del Periódico.
import SwiftUI

extension Sala {
    /// Dónde pasa lo que toca ahora.
    static func de(_ tipo: String?, noche: Bool) -> Sala {
        switch tipo {
        case "clase", "uni": .despacho
        case "estudio", "examen": .biblioteca
        case "deporte": .gimnasio
        case "familia", "personal": .cafeteria
        default: noche ? .salon : .oficina
        }
    }
}

struct EscenaDeSala: View {
    let sala: Sala, quien: String, noche: Bool, ahora: Date
    var body: some View {
        Canvas { c, s in
            // Un poco desde la izquierda, para que se vea el fondo de la habitación
            let k = s.height / 150, w = s.width / k, h = 150.0
            var d = c; d.scaleBy(x: k, y: k)
            let o = Obra(c: d, v: Mirada(o: CGPoint(x: 0, y: h), ancho: CGVector(dx: 1, dy: 0), fondo: CGVector(dx: 0.16, dy: -0.40)))
            o.paredes(sala, w, h, noche: noche); o.amueblar(sala, w, h, noche: noche, ahora: ahora)
            let a = o.v.p(w * sala.silla.x, sala.silla.d, 0), b = o.v.p(w * sala.otra.x, sala.otra.d - 14, 0)
            var e = d; e.translateBy(x: a.x, y: a.y); e.scaleBy(x: 0.92, y: 0.92)
            OsoEntero.dibuja(e, quien, Rutina.Sitio(p: .zero, gesto: sala == .gimnasio ? .pesas : .teclea, hacia: 0, lleva: 1), t: 0.7)
            o.delante(sala, w, trabaja: true)
            var f = d; f.translateBy(x: b.x, y: b.y); f.scaleBy(x: 0.92, y: 0.92)
            OsoEntero.dibuja(f, "recepcion", Rutina.Sitio(p: .zero, gesto: sala.gesto, hacia: 0, lleva: 1), t: 1.4)
        }
    }
}

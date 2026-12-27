// asignatura.swift — una asignatura en grande (24 dic 2026): qué nota necesita, sus temas, lo siguiente y su baraja.
// La cuenta es la de su guía: los pesos y los mínimos que hay apuntados. Se prueba moviendo; no se guarda nada.
import SwiftUI

/// Qué saldría con las notas que se imagina en lo que queda.
struct Calculo: Equatable {
    let partes: [Parte]
    var puestas: [Int: Double] = [:]  // qué parte → la nota que se imagina
    init(_ p: [Parte], para meta: Double = 5) { partes = p; if !ajustar(a: meta) { for i in quedan { puestas[i] = 5 } } }

    var quedan: [Int] { partes.indices.filter { partes[$0].nota == nil } }
    func nota(_ i: Int) -> Double { partes[i].nota ?? puestas[i] ?? 0 }
    var total: Double { partes.indices.reduce(0) { $0 + nota($1) * partes[$1].peso / 100 } }
    /// Las que no llegan a su mínimo: aunque la media dé, así no se aprueba.
    var cortas: [Parte] { partes.indices.filter { nota($0) < (partes[$0].minimo ?? 0) - 1e-9 }.map { partes[$0] } }
    var aprueba: Bool { total >= 5 - 1e-9 && cortas.isEmpty }
    /// La misma nota en todo lo que queda, la menor que llega a la meta (de décima en décima y con sus mínimos). nil si no llega ni con un 10.
    func hace(falta meta: Double) -> Double? {
        guard !quedan.isEmpty else { return nil }
        let fijo = partes.reduce(0.0) { (s: Double, p: Parte) in s + (p.nota ?? 0) * p.peso / 100 }
        return (0...100).map { Double($0) / 10 }.first { (x: Double) in
            let resto = quedan.reduce(0.0) { (s: Double, i: Int) in s + max(x, partes[i].minimo ?? 0) * partes[i].peso / 100 }
            return fijo + resto >= meta - 1e-9
        }
    }
    @discardableResult mutating func ajustar(a meta: Double) -> Bool {
        guard let x = hace(falta: meta) else { return false }
        for i in quedan { puestas[i] = max(x, partes[i].minimo ?? 0) }
        return true
    }
    var frase: String {
        if let c = cortas.first { return "\(c.nombre): hace falta un \(Texto.peso(c.minimo ?? 0)) como mínimo" }
        if total >= 9 - 1e-9 { return "¡Sobresaliente!" }
        if total >= 7 - 1e-9 { return "Notable" }
        if total >= 5 - 1e-9 { return "Aprobada" }
        return "Con \(Texto.coma(((5 - total) * 10).rounded(.up) / 10)) más llegas al 5"
    }
}

struct VistaAsignatura: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let a: Asignatura
    @State private var ancho: CGFloat = 0
    var body: some View {
        let f = m.dia.finales.first { $0.asignatura == a.id }, color = Camino.color(a.id, m.dia.asignaturas)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button {
                    withAnimation(.snappy) { m.asignatura = nil }
                } label: {
                    Label("Uni", systemImage: "chevron.left").contentShape(.rect)
                }.buttonStyle(.plain).foregroundStyle(Tono.acento).keyboardShortcut(.cancelAction)
                HStack(alignment: .center, spacing: 14) {
                    RoundedRectangle(cornerRadius: Estilo.radio(4)).fill(color).frame(width: 7, height: 46)
                    Titulo(
                        a.nombre,
                        f.map {
                            $0.dias == 0
                                ? "El examen es hoy"
                                : "Examen \(Fechas.corta($0.fecha))\($0.hora.isEmpty ? "" : ", \($0.hora)") · \($0.dias == 1 ? "mañana" : "en \($0.dias) días")"
                        }
                            ?? (a.evaluado >= 100
                                ? "Terminada" : a.frase(sinExamen: true).hasPrefix("Falta la nota") ? "Examen hecho: falta la nota" : ""))
                    Spacer(minLength: 0)
                    #if os(macOS)
                        if a.apuntes > 0 {
                            Button(con: "🔎 Una duda") { withAnimation(.snappy) { m.duda = Duda() } }.buttonStyle(BotonMini()).help(
                                "Escríbela con tus palabras y te lleva al apunte donde está")
                        }
                    #endif
                    if !movil {
                        ForEach(a.ficha.acciones) {
                            if $0.nombre == "estudiar" {
                                BotonAccion(a: $0).buttonStyle(BotonMini(color: Tono.acento))
                            } else {
                                BotonAccion(a: $0).buttonStyle(BotonMini())
                            }
                        }
                    }
                }
                ApuntesDeClase(asig: a.id)
                if ancho >= 760 {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 16) {
                            nota(color); siguiente(color); simulacro
                        };
                        VStack(spacing: 16) {
                            saberse; temas; baraja(color); numeros
                        }
                    }
                } else {
                    nota(color); siguiente(color); simulacro; saberse; temas; baraja(color); numeros
                }
            }
            .padding(movil ? 16 : 24).frame(maxWidth: 1180).frame(maxWidth: .infinity)
        }
        .mide($ancho)
    }
    @ViewBuilder private func nota(_ color: Color) -> some View { if !a.partes.isEmpty { QueNota(a: a, color: color).id(a.id) } }
    @ViewBuilder private var simulacro: some View {
        if let s = m.dia.camino.simulacros.first(where: { $0.asig == a.id }) { TarjetaSimulacro(s: s) }
    }
    @ViewBuilder private func siguiente(_ color: Color) -> some View {
        let suyos = m.dia.camino.bloques.filter { $0.asig == a.id }
        if let b = suyos.first(where: { !$0.hecho && Fechas.dias(de: m.ahora, a: $0.fecha) >= 0 }) {
            Tarjeta(titulo: "Lo siguiente", nota: ElCamino.cuando(b, m.ahora)) {
                Text(b.que).font(.system(size: 15, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                #if os(macOS)
                    HStack(spacing: 8) {
                        Button("Estudiarlo con Claude ›") {
                            Claude.abrir(Persona.yo.estudios, "Vamos a estudiar \(a.nombre)" + (b.n > 0 ? ", \(b.n): " : ": ") + b.que)
                        }.buttonStyle(BotonMini(color: Tono.acento))
                        Button(con: "🕯️ En papel") { m.abrirRincon(b) }.buttonStyle(BotonMini())
                    }
                #endif
            }
        }
    }
    /// Las fórmulas y las recetas de sus resúmenes.
    @ViewBuilder private var saberse: some View {
        if a.hojas > 0 {
            Tarjeta(titulo: "Lo que hay que saberse", nota: a.hojas == 1 ? "un tema" : "\(a.hojas) temas") {
                Text("Las fórmulas, los pasos y tus fallos, de tus apuntes.").foregroundStyle(.secondary).fixedSize(
                    horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(con: "📐 Verlo tema a tema") { withAnimation(.snappy) { m.enHojas = true } }.buttonStyle(
                        BotonMini(color: Tono.acento))
                    Button(con: "🃏 En tarjetas") {
                        m.mazo = Mazo.deHojas(a.id); m.seccion = .repaso
                    }.buttonStyle(BotonMini())
                }
            }
        }
    }
    @ViewBuilder private var temas: some View {
        if !a.temas.isEmpty || a.total > 0 {
            Tarjeta(
                titulo: "Sus temas", nota: a.verde > 0 ? "\(a.verde) \(a.verde == 1 ? "cosa que ya te sale" : "cosas que ya te salen")" : ""
            ) {
                if a.total > 0 {
                    let t = Double(a.total)
                    Barrita(trozos: [
                        (Double(a.verde) / t, Tono.personal), (Double(a.amarillo) / t, Tono.plazo), (Double(a.rojo) / t, Tono.examen),
                    ])
                    HStack(spacing: 12) {
                        Semaforo(.green, "me sale"); Semaforo(.yellow, "lo entiendo"); Semaforo(.red, "aún no");
                        if a.temas.contains(where: { $0.estado == "cerrado" }) { Text("✓ visto en clase") }
                    }.font(.caption).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(a.temas.enumerated()), id: \.offset) { _, t in
                        HStack(alignment: .firstTextBaseline, spacing: 9) {
                            Image(systemName: t.estado == "cerrado" ? "checkmark" : t.estado == "abierto" ? "ellipsis" : "circle").font(
                                .system(size: 11, weight: .bold)
                            ).foregroundStyle(t.estado == "cerrado" ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tertiary)).frame(width: 14)
                            Text(t.nombre).lineLimit(2)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 5).contentShape(.rect).help(t.nota)
                    }
                }
            }
        }
    }
    @ViewBuilder private func baraja(_ color: Color) -> some View {
        if a.vocabulario > 0 {
            let c = Cajas.guardadas(a.id)
            Tarjeta(titulo: "Su baraja", nota: "\(a.vocabulario) tarjetas") {
                HStack(spacing: 10) {
                    Text(con: c.sabidas > 0 ? "🧠 Te sabes \(c.sabidas)" : "Doce cada vez: primero las que tocan y luego nuevas")
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Button("Practicar ›") {
                        m.mazo = a.id; m.seccion = .repaso
                    }.buttonStyle(BotonMini(color: Tono.acento))
                }
            }
        }
    }
    private var numeros: some View {
        Tarjeta(titulo: "En números") {
            HStack(alignment: .top) {
                dato("\(a.clases)", a.clases == 1 ? "clase" : "clases"); dato("\(a.conApuntes)", "con apuntes");
                dato("\(a.material)", "ficheros"); dato("\(a.practica)", a.practica == 1 ? "examen de otro año" : "exámenes de otros años")
            }
        }
    }
    private func dato(_ n: String, _ que: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(n).font(.system(size: 22, weight: .bold).monospacedDigit());
            Text(que).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// «¿Qué nota necesito?»: lo que ya tiene, fijo; lo que queda, moviéndolo.
struct QueNota: View {
    @Environment(\.movil) var movil
    let a: Asignatura, color: Color
    @State private var c: Calculo
    init(a: Asignatura, color: Color) { self.a = a; self.color = color; _c = State(initialValue: Calculo(a.partes)) }
    var body: some View {
        let queda = !c.quedan.isEmpty, tono = c.aprueba ? Tono.personal : Tono.plazo
        Tarjeta(titulo: queda ? "¿Qué nota necesito?" : "Tu nota", nota: queda ? "mueve lo que te queda" : "") {
            HStack(spacing: movil ? 14 : 18) {
                Anillo(valor: c.total / 10, color: tono, grosor: 9) {
                    Text(Texto.coma((c.total * 10 + 1e-6).rounded(.down) / 10)).font(
                        .system(size: movil ? 24 : 28, weight: .bold).monospacedDigit()
                    ).contentTransition(.numericText(value: c.total))
                }
                .frame(width: movil ? 80 : 92, height: movil ? 80 : 92)
                VStack(alignment: .leading, spacing: 8) {
                    Text(c.frase).font(.system(size: 16, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                    if queda {
                        HStack(spacing: 6) {
                            ForEach([5, 7, 9], id: \.self) { n in
                                let x = c.hace(falta: Double(n))
                                Button(movil ? "Un \(n)" : "Para un \(n)") { withAnimation(.snappy) { _ = c.ajustar(a: Double(n)) } }
                                    .buttonStyle(BotonMini()).disabled(x == nil).help(
                                        x.map { "Un \(Texto.coma($0)) en lo que queda" } ?? "No llega ni con un 10 en todo")
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            VStack(spacing: 12) {
                ForEach(a.partes.indices, id: \.self) { i in
                    let p = a.partes[i], fija = p.nota != nil, corta = c.nota(i) < (p.minimo ?? 0) - 1e-9
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(p.nombre).lineLimit(2)
                            Text("\(Texto.peso(p.peso)) %" + (p.minimo.map { " · mínimo \(Texto.peso($0))" } ?? "")).font(.caption)
                                .foregroundStyle(corta ? AnyShapeStyle(Tono.plazo) : AnyShapeStyle(.secondary)).fixedSize()
                            Spacer(minLength: 6)
                            Text(Texto.coma(c.nota(i))).font(.system(size: 15, weight: .semibold).monospacedDigit()).foregroundStyle(
                                fija ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
                            ).contentTransition(.numericText(value: c.nota(i)))
                        }
                        if fija {
                            Barrita(trozos: [((p.nota ?? 0) / 10, color.opacity(0.55))])
                        } else {
                            Slider(value: Binding(get: { c.nota(i) }, set: { c.puestas[i] = ($0 * 10).rounded() / 10 }), in: 0...10).tint(
                                color
                            ).controlSize(.small).accessibilityLabel("Nota en \(p.nombre)").accessibilityValue(Texto.coma(c.nota(i)))
                        }
                    }
                }
            }
            if queda {
                Text("Con los pesos y los mínimos que tienes apuntados. Si tu profe cambia algo, díselo a Claude.").font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

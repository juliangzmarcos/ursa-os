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
        if let c = cortas.first { return "\(c.nombre): you need at least \(Texto.peso(c.minimo ?? 0))" }
        if total >= 9 - 1e-9 { return "Outstanding!" }
        if total >= 7 - 1e-9 { return "Very good" }
        if total >= 5 - 1e-9 { return "Passed" }
        return "\(Texto.coma(((5 - total) * 10).rounded(.up) / 10)) more and you reach 5"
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
                                ? "The exam is today"
                                : "Exam \(Fechas.corta($0.fecha))\($0.hora.isEmpty ? "" : ", \($0.hora)") · \($0.dias == 1 ? "tomorrow" : "in \($0.dias) days")"
                        }
                            ?? (a.evaluado >= 100
                                ? "Finished" : a.frase(sinExamen: true).hasPrefix("No mark yet") ? "Exam done: no mark yet" : ""))
                    Spacer(minLength: 0)
                    #if os(macOS)
                        if a.apuntes > 0 {
                            Button(con: "🔎 A question") { withAnimation(.snappy) { m.duda = Duda() } }.buttonStyle(BotonMini()).help(
                                "Write it in your own words and it takes you to the note that explains it")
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
            Tarjeta(titulo: "Up next", nota: ElCamino.cuando(b, m.ahora)) {
                Text(b.que).font(.system(size: 15, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                #if os(macOS)
                    HStack(spacing: 8) {
                        Button("Study it with Claude ›") {
                            Claude.abrir(Persona.yo.estudios, "Let’s study \(a.nombre)" + (b.n > 0 ? ", \(b.n): " : ": ") + b.que)
                        }.buttonStyle(BotonMini(color: Tono.acento))
                        Button(con: "🕯️ On paper") { m.abrirRincon(b) }.buttonStyle(BotonMini())
                    }
                #endif
            }
        }
    }
    /// Las fórmulas y las recetas de sus resúmenes.
    @ViewBuilder private var saberse: some View {
        if a.hojas > 0 {
            Tarjeta(titulo: "What you need to know", nota: a.hojas == 1 ? "one topic" : "\(a.hojas) topics") {
                Text("The formulas, the steps and your mistakes, from your notes.").foregroundStyle(.secondary).fixedSize(
                    horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(con: "📐 See it topic by topic") { withAnimation(.snappy) { m.enHojas = true } }.buttonStyle(
                        BotonMini(color: Tono.acento))
                    Button(con: "🃏 As flashcards") {
                        m.mazo = Mazo.deHojas(a.id); m.seccion = .repaso
                    }.buttonStyle(BotonMini())
                }
            }
        }
    }
    @ViewBuilder private var temas: some View {
        if !a.temas.isEmpty || a.total > 0 {
            Tarjeta(
                titulo: "Its topics", nota: a.verde > 0 ? "\(a.verde) \(a.verde == 1 ? "thing you can already do" : "things you can already do")" : ""
            ) {
                if a.total > 0 {
                    let t = Double(a.total)
                    Barrita(trozos: [
                        (Double(a.verde) / t, Tono.personal), (Double(a.amarillo) / t, Tono.plazo), (Double(a.rojo) / t, Tono.examen),
                    ])
                    HStack(spacing: 12) {
                        Semaforo(.green, "I can do it"); Semaforo(.yellow, "I get it"); Semaforo(.red, "not yet");
                        if a.temas.contains(where: { $0.estado == "cerrado" }) { Text("✓ seen in class") }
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
            Tarjeta(titulo: "Its deck", nota: "\(a.vocabulario) flashcards") {
                HStack(spacing: 10) {
                    Text(con: c.sabidas > 0 ? "🧠 You know \(c.sabidas)" : "Twelve at a time: first the ones due, then new ones")
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Button("Practise ›") {
                        m.mazo = a.id; m.seccion = .repaso
                    }.buttonStyle(BotonMini(color: Tono.acento))
                }
            }
        }
    }
    private var numeros: some View {
        Tarjeta(titulo: "In numbers") {
            HStack(alignment: .top) {
                dato("\(a.clases)", a.clases == 1 ? "class" : "classes"); dato("\(a.conApuntes)", "with notes");
                dato("\(a.material)", "files"); dato("\(a.practica)", a.practica == 1 ? "past exam" : "past exams")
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
        Tarjeta(titulo: queda ? "What mark do I need?" : "Your mark", nota: queda ? "move what you have left" : "") {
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
                                Button(movil ? "A \(n)" : "For a \(n)") { withAnimation(.snappy) { _ = c.ajustar(a: Double(n)) } }
                                    .buttonStyle(BotonMini()).disabled(x == nil).help(
                                        x.map { "\(Texto.coma($0)) in what’s left" } ?? "Not even a 10 in everything gets there")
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
                            Text("\(Texto.peso(p.peso)) %" + (p.minimo.map { " · minimum \(Texto.peso($0))" } ?? "")).font(.caption)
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
                            ).controlSize(.small).accessibilityLabel("Mark in \(p.nombre)").accessibilityValue(Texto.coma(c.nota(i)))
                        }
                    }
                }
            }
            if queda {
                Text("With the weights and minimums you’ve noted down. If your teacher changes anything, tell Claude.").font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

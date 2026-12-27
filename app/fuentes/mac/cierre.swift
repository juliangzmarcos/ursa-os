// cierre.swift — el Cierre del día en dos minutos (25 dic 2026): lo hecho, el plan de mañana y a dormir. Lo calcula el panel (cierre.py), sin
// Claude y sin gastar nada; el largo, con Claude, sigue a un botón. Lo que no se ha hecho no se cuenta: aquí no hay reproches.
import SwiftUI

/// Lo que cuenta el panel al abrirlo.
struct LoDelCierre {
    struct Hecha: Identifiable { let id: Int, texto: String, icono: String }
    struct Cita: Identifiable { let id: Int, hora: String, titulo: String, tipo: String }
    /// Una cosa del plan, con todo lo que traía: al guardarla vuelve igual, con su botón de «Empezar».
    struct Cosa: Identifiable {
        let id = UUID(), titulo: String, por: String, etiqueta: String, tipo: String, crudo: [String: Any]
        init(_ j: J) {
            titulo = Texto.limpio(j["titulo"].s); por = Texto.limpio(j["por"].s); etiqueta = j["etiqueta"].s; tipo = j["tipo"].s
            crudo = j.v as? [String: Any] ?? [:]
        }
        init(nueva t: String) { titulo = t; por = ""; etiqueta = ""; tipo = "colocar"; crudo = ["titulo": t, "tipo": "colocar"] }
    }
    let manana: Date, dia: String, hecho: [Hecha], citas: [Cita], tuyo: Bool, diario: Bool, bien: String
    var lista: [Cosa], levantarse: String
    init?(_ j: J) {
        guard let d = Fechas.lee(j["manana"].s) else { return nil }
        manana = d; dia = j["manana"].s; tuyo = j["de"].s == "tuyo"; diario = j["diario"].b; bien = j["bien"].s
        hecho = j["hecho"].l.enumerated().map { i, x in Hecha(id: i, texto: Texto.limpio(x["texto"].s), icono: x["emoji"].s) }
        citas = j["eventos"].l.enumerated().map { i, x in
            Cita(id: i, hora: x["hora"].s, titulo: Texto.limpio(x["titulo"].s), tipo: x["tipo"].s)
        }
        lista = j["lista"].l.map(Cosa.init); levantarse = j["levantarse"].s
    }
    /// «09:45» y un cuarto de hora más o menos, sin salirse del día.
    static func corre(_ hm: String, _ minutos: Int) -> String {
        let p = hm.split(separator: ":").compactMap { Int($0) }
        guard p.count == 2 else { return "09:00" }
        let m = min(23 * 60 + 45, max(0, p[0] * 60 + p[1] + minutos))
        return String(format: "%02d:%02d", m / 60, m % 60)
    }
    /// Las primeras, sin contar las que ha quitado.
    mutating func sube(_ c: Cosa) { if let i = lista.firstIndex(where: { $0.id == c.id }), i > 0 { lista.swapAt(i, i - 1) } }
    func paraGuardar(_ bien: String) -> [String: Any] {
        ["manana": dia, "levantarse": levantarse, "lista": lista.map(\.crudo), "bien": bien]
    }
}

struct VistaCierre: View {
    @Environment(Modelo.self) var m
    @State private var c: LoDelCierre?
    @State private var fallo: String?
    @State private var bien = ""
    @State private var nueva = ""
    @State private var guardando = false
    @State private var listo = false
    @FocusState private var foco: Bool
    private let tope = 6
    /// `dado`: ya traído, para las fotos del paseo.
    init(dado: LoDelCierre? = nil) { _c = State(initialValue: dado) }

    var body: some View {
        GeometryReader { g in
            let ancho = g.size.width > 860
            ScrollView {
                VStack(spacing: 22) {
                    cabeza
                    if let c, !listo {
                        let trozos = ancho ? AnyLayout(HStackLayout(alignment: .top, spacing: 18)) : AnyLayout(VStackLayout(spacing: 18))
                        trozos {
                            hoy(c); manana(c)
                        }
                        pie
                    } else if listo, let c {
                        dormir(c)
                    } else if let fallo {
                        Text(fallo).foregroundStyle(.white.opacity(0.8)); Button("Try again") { cargar() }.buttonStyle(BotonNoche())
                    } else {
                        ProgressView().controlSize(.small).tint(.white)
                    }
                }
                .padding(.horizontal, 36).padding(.vertical, 40).frame(maxWidth: ancho ? 1000 : 600).frame(
                    maxWidth: .infinity, minHeight: g.size.height)
            }
            .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(.white).background { Noche(m.ahora).equatable().ignoresSafeArea() }
        .overlay(alignment: .topTrailing) { BotonCerrar { salir() }.padding(18) }
        .environment(\.colorScheme, .dark).onExitCommand { salir() }.onAppear { cargar() }
    }

    private var cabeza: some View {
        VStack(spacing: 6) {
            if Estilo.conOsos {
                EnMarcha(cuadros: 15) { ya in
                    Osito(
                        mesa: Self.oso, dias: listo ? 1 : 0,
                        t: ya.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000),
                        libro: true
                    ).environment(\.colorScheme, .light)
                }
                .frame(width: 200, height: 116).accessibilityHidden(true)
            }
            Titulo(
                listo ? "Good night\(Persona.yo.nombre.isEmpty ? "" : ", " + Persona.yo.nombre)" : "End of the day",
                listo ? "It’s all noted down. See you tomorrow." : "Two minutes, then rest.")
        }
    }
    private static let oso = Mesa(J(v: ["emoji": "🌙", "nombre": "cierre", "disfraz": "", "estado": "libre"]))

    // MARK: Hoy
    private func hoy(_ c: LoDelCierre) -> some View {
        Panelito(titulo: "Today") {
            if c.hecho.isEmpty {
                Text("A quiet day. Those count too.").foregroundStyle(.white.opacity(0.75))
            }
            ForEach(c.hecho) { h in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(0x6fd3a4, 0x6fd3a4)).accessibilityHidden(true)
                    Text(h.texto).lineLimit(2).fixedSize(
                        horizontal: false, vertical: true)
                }
            }
            if c.diario {
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Something good about today, if you feel like it", text: $bien, axis: .vertical).textFieldStyle(.plain).lineLimit(2...5)
                        .focused($foco)
                        .padding(12).background(.white.opacity(0.08), in: .rect(cornerRadius: Estilo.radio(12)))
                    Text(c.bien.isEmpty ? "It’s saved in your diary, only on this Mac." : "Already noted: “\(c.bien)”").font(.caption)
                        .foregroundStyle(.white.opacity(0.55)).lineLimit(2)
                }
                .padding(.top, 6)
            }
        }
    }

    // MARK: Mañana
    private func manana(_ c: LoDelCierre) -> some View {
        Panelito(titulo: "Tomorrow, \(Fechas.larga(c.manana))") {
            HStack(spacing: 10) {
                Text("I get up at").foregroundStyle(.white.opacity(0.75)); Spacer(minLength: 0)
                Redondo(icono: "minus", ayuda: "A quarter of an hour earlier") { self.c?.levantarse = LoDelCierre.corre(c.levantarse, -15) }
                Text(c.levantarse).font(.system(size: 20, weight: .semibold).monospacedDigit()).contentTransition(.numericText())
                Redondo(icono: "plus", ayuda: "A quarter of an hour later") { self.c?.levantarse = LoDelCierre.corre(c.levantarse, 15) }
            }
            if !c.citas.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(c.citas) { e in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(e.hora).monospacedDigit().foregroundStyle(.white.opacity(0.6)).frame(width: 44, alignment: .leading)
                            Circle().fill(Tono.de(e.tipo)).frame(width: 7, height: 7).accessibilityHidden(true)
                            Text(e.titulo).lineLimit(1)
                        }
                    }
                }
                .font(.callout)
            }
            Raya().overlay(.white.opacity(0.15))
            if c.lista.isEmpty { Text("Nothing planned: a day for yourself.").foregroundStyle(.white.opacity(0.75)) }
            ForEach(Array(c.lista.enumerated()), id: \.element.id) { i, x in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(i + 1)").font(.system(size: 13, weight: .bold)).frame(width: 24, height: 24).background(
                        .white.opacity(0.14), in: Pastilla())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(x.titulo).fontWeight(.medium).fixedSize(horizontal: false, vertical: true)
                        if !x.por.isEmpty { Text(x.por).font(.callout).foregroundStyle(.white.opacity(0.6)).lineLimit(2) }
                    }
                    .padding(.top, 2).frame(maxWidth: .infinity, alignment: .leading)
                    if i > 0 { Redondo(icono: "arrow.up", ayuda: "Move “\(x.titulo)” up") { withAnimation(.snappy) { self.c?.sube(x) } } }
                    Redondo(icono: "xmark", ayuda: "Not tomorrow: “\(x.titulo)”") {
                        withAnimation(.snappy) { self.c?.lista.removeAll { $0.id == x.id } }
                    }
                }
            }
            if c.lista.count < tope {
                TextField("Add something for tomorrow…", text: $nueva).textFieldStyle(.plain).padding(.horizontal, 12).padding(.vertical, 9)
                    .background(
                        .white.opacity(0.08), in: .rect(cornerRadius: Estilo.radio(12))
                    ).onSubmit { anade() }
            }
        }
    }
    private var pie: some View {
        VStack(spacing: 12) {
            Button {
                guardar()
            } label: {
                Text(guardando ? "Saving…" : "That’s fine")
            }.buttonStyle(BotonNoche(fuerte: true)).disabled(guardando).keyboardShortcut(.return, modifiers: .command).help("⌘ + Return")
            if let fallo { Text(fallo).font(.callout).foregroundStyle(Color(0xffb4a8, 0xffb4a8)) }
            Button("I’d rather talk it through with Claude ›") {
                salir(); m.hacer(.cierre, conClaude: true)
            }.buttonStyle(.plain).font(.callout)
                .foregroundStyle(.white.opacity(0.65))
        }
        .padding(.top, 4)
    }
    private func dormir(_ c: LoDelCierre) -> some View {
        VStack(spacing: 18) {
            Panelito(titulo: "Tomorrow, at \(c.levantarse)") {
                ForEach(Array(c.lista.prefix(3).enumerated()), id: \.element.id) { i, x in
                    Text("\(i + 1). \(x.titulo)").frame(maxWidth: .infinity, alignment: .leading)
                }
                if c.lista.isEmpty { Text("No plans. Enjoy it.") }
            }
            .frame(maxWidth: 480)
            Button("Close") { salir() }.buttonStyle(BotonNoche(fuerte: true)).keyboardShortcut(.defaultAction)
        }
    }

    // MARK: Hacer
    private func cargar() {
        guard c == nil else { return }
        fallo = nil
        Task {
            do {
                if let n = LoDelCierre(try await Panel.cierre()) {
                    withAnimation(.smooth) { c = n }
                } else {
                    fallo = "I couldn’t prepare the end of the day."
                }
            } catch { fallo = error.localizedDescription }
        }
    }
    private func anade() {
        let t = nueva.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, (c?.lista.count ?? tope) < tope else { return }
        withAnimation(.snappy) { c?.lista.append(.init(nueva: t)) }; nueva = ""
    }
    private func guardar() {
        anade()  // lo que estuviera a medio escribir también cuenta
        guard let c else { return }
        guardando = true; fallo = nil
        Task {
            do {
                try await Panel.cerrar(c.paraGuardar(bien)); m.dia.cerrado = true; withAnimation(.smooth) { listo = true }; m.leer()
            } catch {
                fallo = error.localizedDescription
            }
            guardando = false
        }
    }
    private func salir() { withAnimation(.smooth(duration: 0.25)) { m.cerrando = false } }
}

/// Una caja sobre la noche, con su título.
private struct Panelito<C: View>: View {
    let titulo: String
    @ViewBuilder var dentro: C
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(titulo).font(.headline); dentro
        }
        .frame(maxWidth: .infinity, alignment: .topLeading).enLaNoche()
    }
}

private struct Redondo: View {
    let icono: String, ayuda: String, hace: () -> Void
    var body: some View {
        Button(action: hace) {
            Image(systemName: icono).font(.system(size: 11, weight: .bold)).frame(width: 26, height: 26).background(
                .white.opacity(0.1), in: Pastilla()
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain).foregroundStyle(.white.opacity(0.8)).help(ayuda).accessibilityLabel(ayuda)
    }
}

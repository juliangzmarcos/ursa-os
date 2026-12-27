// test.swift — tres preguntas de examen, las mismas que el /test del bot (preguntas.py): lo que falla o se inventa, vuelve otro día.
// Con el teclado: 1–4 (o A–D) para contestar; después, Intro si lo sabía o la siguiente, y N si se lo inventó.
import SwiftUI

struct Examinable: Identifiable, Equatable {
    let id: String, nombre: String, dias: Int?, hay: Int, espera: Bool, sabidas: Int
    init(_ j: J) {
        id = j["asig"].s; nombre = j["nombre"].s; dias = j["dias"].hay ? j["dias"].n : nil; hay = j["hay"].n; espera = j["espera"].b;
        sabidas = j["sabidas"].n
    }
    var nota: String {
        if espera { return "opens with your first block" }
        return dias.map { $0 == 0 ? "it’s today" : $0 == 1 ? "it’s tomorrow" : "in \($0) days" } ?? ""
    }
}
struct Pregunta: Equatable {
    let id: String, asig: String, nombre: String, n: Int, de: Int, repaso: Bool, enunciado: String, codigo: String, opciones: [String]
    init?(_ j: J) {
        guard j.hay, !j["id"].s.isEmpty else { return nil }
        id = j["id"].s; asig = j["asig"].s; nombre = j["nombre"].s; n = j["n"].n; de = j["de"].n; repaso = j["repaso"].b
        enunciado = j["enunciado"].s; codigo = j["codigo"].s; opciones = j["opciones"].l.map(\.s)
    }
}
struct Correccion: Equatable {
    let elegida: Int, acierto: Bool, buena: Int, porque: String, donde: String
    init(_ j: J, elegida: Int) {
        self.elegida = elegida; acierto = j["acierto"].b; buena = j["buena"].n; porque = j["porque"].s; donde = j["donde"].s
    }
}

/// El test en el iPhone: las preguntas vienen adelantadas con su respuesta (preguntas.py, tandas) y se corrigen aquí; por carta serían quince segundos
/// por toque. Contesta lo mismo que contestaría el panel y dice qué hay que apuntar en el Mac.
struct TestEnMano {
    typealias Vuelta = (dice: J, apunta: [String: Any]?)
    private var puestas: [J] = [], i = 0, bien = 0
    private var elegida: Int?
    private var hoy = ""
    /// «Día id» de las contestadas hoy: que «Otras 3» no repita aunque el Mac aún no se haya enterado. Mañana ya pueden volver.
    private(set) var hechas: [String]
    init(hechas: [String] = []) { self.hechas = hechas }

    mutating func empezar(_ tandas: [J], espera: Bool, hoy: String = Fechas.iso(Date())) -> J {
        self.hoy = hoy; hechas.removeAll { !$0.hasPrefix(hoy) }
        puestas = tandas.map { $0.l.filter { !hechas.contains(hoy + " " + $0["id"].s) } }.first { !$0.isEmpty } ?? []
        i = 0; bien = 0; elegida = nil
        return J(v: ["pregunta": ficha, "espera": espera])
    }
    mutating func responder(_ id: String, _ n: Int) -> Vuelta? {
        guard let q = puesta(id), elegida == nil else { return nil }
        elegida = n; hechas.append(hoy + " " + id)
        let b = q["bien"].n, dice: [String: Any] = ["acierto": n == b, "buena": b, "porque": q["porque"].s, "donde": q["donde"].s]
        return (J(v: dice), n == b ? nil : ["id": id, "n": n, "como": 2])  // fallada: apuntada ya, por si lo deja aquí
    }
    /// 1 lo sabía · 0 me lo inventé · 2 siguiente (la ha fallado) · 3 está mal hecha
    mutating func seguir(_ id: String, _ como: Int) -> Vuelta? {
        guard puesta(id) != nil, let n = elegida else { return nil }
        elegida = nil; if como == 1 { bien += 1 }
        if como == 3 { puestas.remove(at: i) } else { i += 1 }
        let apunta: [String: Any]? = como == 2 ? nil : ["id": id, "n": n, "como": como]
        return (J(v: i < puestas.count ? ["pregunta": ficha] : ["pregunta": NSNull(), "fin": fin]), apunta)
    }
    private func puesta(_ id: String) -> J? { puestas.indices.contains(i) && puestas[i]["id"].s == id ? puestas[i] : nil }
    private var ficha: Any {
        guard puestas.indices.contains(i), var q = puestas[i].v as? [String: Any] else { return NSNull() }
        q["bien"] = nil; q["porque"] = nil; q["n"] = i + 1; q["de"] = puestas.count; return q
    }
    private var fin: String {
        let n = puestas.count
        if n == 0 { return "That one’s gone, thanks for telling me." }
        if bien == n { return "All of them, and knowing why! 🎉" }
        return "\(bien) of \(n) knowing why. " + (n - bien == 1 ? "The one you missed comes back" : "The others come back")
            + " another day, no rush 💛"
    }
}

/// Por dónde va el test. Vive fuera de la vista: se puede ir a otra parte y volver.
@Observable final class Examen {
    var lista: [Examinable] = []
    var pregunta: Pregunta?
    var correccion: Correccion?
    var fin: String?
    var aviso: String?
    @ObservationIgnored var asig = ""
    @ObservationIgnored private var pidiendo = false
    #if os(iOS)
        @ObservationIgnored private var enMano = TestEnMano(hechas: UserDefaults.standard.stringArray(forKey: "test-hechas") ?? [])
    #endif
    @ObservationIgnored var quieto = false  // en las fotos no se pregunta a nadie

    /// De una en una: dos pulsaciones seguidas no contestan dos veces.
    @MainActor private func pide(_ que: String, _ p: [String: Any] = [:], _ luego: (J) -> Void) async {
        guard !pidiendo, !quieto else { return }
        pidiendo = true; defer { pidiendo = false }
        do { let j = try await contesta(que, p); aviso = nil; luego(j) } catch is CancellationError {} catch {
            aviso = error.localizedDescription
        }
    }
    @MainActor private func contesta(_ que: String, _ p: [String: Any]) async throws -> J {
        #if os(iOS)
            if Panel.porCarta != nil {
                if que == "lista" { return try await Panel.tests() }
                if que == "empezar" {
                    let j = try await Panel.tandas(p["asig"] as? String ?? ""), r = enMano.empezar(j["tandas"].l, espera: j["espera"].b)
                    if r["pregunta"].hay || r["espera"].b { return r }
                    Task { try? await Panel.contestada(["que": "mas"].merging(p) { a, _ in a }) }
                    return J(v: ["encargadas": true])
                }
                let id = p["id"] as? String ?? "", n = p["n"] as? Int ?? -1
                guard let r = que == "responder" ? enMano.responder(id, n) : enMano.seguir(id, n) else { throw CancellationError() }
                UserDefaults.standard.set(enMano.hechas, forKey: "test-hechas")
                // Se le deja al Mac, que lo apunta en cuanto le llegue: aquí no se espera
                if let x = r.apunta { Task { try? await Panel.contestada(x.merging(["dia": Fechas.iso(Date())]) { a, _ in a }) } }
                return r.dice
            }
        #endif
        return try await Panel.test(que, p)
    }
    @MainActor func mirar() async { if pregunta == nil { await pide("lista") { j in lista = j["lista"].l.map(Examinable.init) } } }
    @MainActor func empezar(_ a: String) async {
        await pide("empezar", ["asig": a]) { j in
            asig = a; correccion = nil; fin = nil; pregunta = Pregunta(j["pregunta"])
            if pregunta == nil {
                aviso =
                    j["espera"].b
                    ? "On this one I ask about what you’ve already studied. As soon as you finish the first block with Claude, it opens."
                    : j["preparando"].b
                        ? "I’m writing them from your notes. Come back in a few minutes."
                        : j["encargadas"].b
                            ? "I’ve run out for this one. I’m asking your Mac to write more from your notes: come back in a while."
                            : "I have no more questions on this one for today."
            }
        }
    }
    @MainActor func responder(_ n: Int) async {
        guard let p = pregunta, correccion == nil, p.opciones.indices.contains(n) else { return }
        await pide("responder", ["id": p.id, "n": n]) { j in correccion = Correccion(j, elegida: n) }
    }
    /// 1 lo sabía · 0 me lo inventé · 2 siguiente (la ha fallado) · 3 está mal hecha
    @MainActor func seguir(_ como: Int) async {
        guard let p = pregunta, correccion != nil else { return }
        await pide("seguir", ["id": p.id, "n": como]) { j in
            correccion = nil; pregunta = Pregunta(j["pregunta"]); fin = j["fin"].s.isEmpty ? nil : j["fin"].s
        }
    }
    func dejar() { pregunta = nil; correccion = nil; fin = nil; aviso = nil }
}

struct TarjetaTest: View {
    @Environment(\.movil) var movil
    @Environment(Modelo.self) var m
    @FocusState private var foco: Bool
    var body: some View {
        let x = m.examen
        Group {
            if let p = x.pregunta { puesta(p, x.correccion) } else if let f = x.fin { terminado(f) } else { elegir(x) }
        }
        .task { await x.mirar() }
        .onChange(of: x.pregunta) { foco = true }
    }

    private func elegir(_ x: Examen) -> some View {
        Tarjeta(titulo: "🧠 Exam quiz", nota: movil ? "three questions" : "three questions, a couple of minutes", color: Tono.estudio) {
            if x.lista.isEmpty && x.aviso == nil {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small); Text("Checking which questions there are…").foregroundStyle(.secondary)
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 10)], spacing: 10) {
                ForEach(x.lista) { a in
                    Button {
                        Task { await x.empezar(a.id) }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.nombre).fontWeight(.semibold); Text(a.nota).font(.callout).foregroundStyle(.secondary)
                        }.padding(.vertical, 8)
                    }
                    .buttonStyle(BotonPanel()).opacity(a.espera ? 0.6 : 1)
                }
            }
            if let t = x.aviso { Text(t).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }
    private func terminado(_ f: String) -> some View {
        VStack(spacing: 14) {
            Dibujo("🏁").font(.system(size: 44))
            Text(f).font(.system(size: 17, weight: .semibold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button("Another 3") { Task { await m.examen.empezar(m.examen.asig) } }.buttonStyle(BotonMini(color: Tono.acento))
                Button("Enough for today") {
                    m.examen.dejar(); Task { await m.examen.mirar() }
                }.buttonStyle(BotonMini())
            }
        }
        .padding(24).frame(maxWidth: .infinity).carta(Tono.personal)
    }
    private func puesta(_ p: Pregunta, _ c: Correccion?) -> some View {
        Tarjeta(color: Tono.estudio) {
            HStack {
                Text(con: "🧠 \(p.nombre)").font(.callout.weight(.semibold))
                if p.repaso { Etiqueta(texto: "🔁 review", color: Tono.estudio) }
                Spacer()
                Text("\(p.n) of \(p.de)").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                Button {
                    m.examen.dejar(); Task { await m.examen.mirar() }
                } label: {
                    Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                }.buttonStyle(.plain).help("Stop").accessibilityLabel("Stop the quiz")
            }
            Text(p.enunciado).font(.system(size: 17, weight: .semibold)).textSelection(.enabled).fixedSize(
                horizontal: false, vertical: true)
            if !p.codigo.isEmpty {
                Text(p.codigo).font(.system(size: 13, design: .monospaced)).textSelection(.enabled).fixedSize(
                    horizontal: false, vertical: true
                )
                .padding(12).frame(maxWidth: .infinity, alignment: .leading).background(
                    Tono.suave, in: .rect(cornerRadius: Estilo.radio(10)))
            }
            if c == nil { Text("Before you choose, think about why.").font(.callout).foregroundStyle(.secondary) }
            VStack(spacing: 7) { ForEach(Array(p.opciones.enumerated()), id: \.offset) { i, o in opcion(i, o, c) } }
            if let c { correccion(c) }
            if let t = m.examen.aviso { Text(t).font(.callout).foregroundStyle(Tono.plazo) }
        }
        .focusable().focusEffectDisabled().focused($foco)
        .onAppear { foco = true }
        .onKeyPress(phases: .down) { k in
            let t = k.characters.lowercased()
            if let c {
                if k.key == .return || k.key == .rightArrow { Task { await m.examen.seguir(c.acierto ? 1 : 2) }; return .handled }
                if c.acierto, t == "n" || k.key == .leftArrow { Task { await m.examen.seguir(0) }; return .handled }
                return .ignored
            }
            guard t.count == 1,
                let n = "1234".firstIndex(of: Character(t)).map({ "1234".distance(from: "1234".startIndex, to: $0) })
                    ?? "abcd".firstIndex(of: Character(t)).map({ "abcd".distance(from: "abcd".startIndex, to: $0) }),
                p.opciones.indices.contains(n)
            else { return .ignored }
            Task { await m.examen.responder(n) }
            return .handled
        }
    }
    private func opcion(_ i: Int, _ texto: String, _ c: Correccion?) -> some View {
        let buena = c?.buena == i, mala = c != nil && c?.elegida == i && !buena,
            color = buena ? Tono.personal : mala ? Tono.examen : Color.primary
        return Button {
            Task { await m.examen.responder(i) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(["A", "B", "C", "D"][min(i, 3)]).font(.callout.weight(.bold)).foregroundStyle(
                    buena || mala ? AnyShapeStyle(color) : AnyShapeStyle(.secondary))
                Text(texto).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if buena {
                    Image(systemName: "checkmark").fontWeight(.bold).foregroundStyle(color)
                } else if mala {
                    Image(systemName: "xmark").fontWeight(.bold).foregroundStyle(color)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10).background(
                color.opacity(buena || mala ? 0.14 : 0.045), in: .rect(cornerRadius: Estilo.radio(11))
            ).contentShape(.rect)
        }
        .buttonStyle(.plain).allowsHitTesting(c == nil).opacity(c == nil || buena || mala ? 1 : 0.55)
    }
    private func correccion(_ c: Correccion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(Text(c.acierto ? "Right!" : "Not yet.").bold()) \(c.porque)").textSelection(.enabled).fixedSize(
                horizontal: false, vertical: true)
            Text(con: "📍 " + c.donde).font(.callout).foregroundStyle(.secondary)
            // En el iPhone la pregunta y sus botones no caben en una línea
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    sabias(c); botones(c)
                }
                VStack(alignment: .leading, spacing: 8) {
                    sabias(c); botones(c)
                }
            }
        }
        .padding(.top, 4)
    }
    @ViewBuilder private func sabias(_ c: Correccion) -> some View {
        if c.acierto { Text("Did you know why?").font(.callout.weight(.medium)) }
    }
    private func botones(_ c: Correccion) -> some View {
        HStack(spacing: 8) {
            if c.acierto {
                Button("I knew it") { Task { await m.examen.seguir(1) } }.buttonStyle(BotonMini(color: Tono.personal)).help("Return")
                Button("I guessed") { Task { await m.examen.seguir(0) } }.buttonStyle(BotonMini()).help("N")
            } else {
                Button("Next ›") { Task { await m.examen.seguir(2) } }.buttonStyle(BotonMini(color: Tono.acento)).help(
                    "Return. This one comes back tomorrow")
            }
            Spacer(minLength: 0)
            Button(con: "🚩 It’s wrong") { Task { await m.examen.seguir(3) } }.buttonStyle(BotonMini()).help(
                "The question is badly written: it won’t come up again")
        }
    }
}

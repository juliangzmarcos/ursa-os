// duda.swift — «¿Qué no te sale?» (26 dic 2026): escribe la duda como le salga y le lleva al apunte donde está. Solo busca (panel/duda.py): quien
// contesta es lo que ya tiene escrito, o Claude si se lo pide. La IA del Mac pone, además, cómo se llama eso en los apuntes: así encuentra
// también lo que él no sabe nombrar.
import SwiftUI

/// Lo que pregunta, y desde dónde.
struct Duda: Equatable {
    var texto = ""
    var sitio: Encontrado?  // ya elegido, desde ⌘K

    /// Las últimas, para volver a ellas. Se quedan en este Mac.
    static var ultimas: [String] { UserDefaults.standard.stringArray(forKey: "dudas") ?? [] }
    static func apunta(_ t: String) {
        let t = t.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > 2 else { return }
        let otras = ultimas.filter { Texto.normal($0) != Texto.normal(t) }
        UserDefaults.standard.set(Array(([t] + otras).prefix(6)), forKey: "dudas")
    }
}

/// Un apartado de sus apuntes que habla de eso.
struct Encontrado: Identifiable, Equatable {
    var titulo: String, trozo: String, linea: Int
    let ruta: String, asig: String, nombre: String, num: String, tema: String
    var id: String { "\(ruta):\(linea)" }
    /// «Álgebra Lineal · 5», o con el nombre del tema si no va numerado.
    var donde: String { [nombre, num.isEmpty ? tema : num].filter { !$0.isEmpty }.joined(separator: " · ") }
    /// Con el número y el nombre: hay un «Resumen» en cada tema.
    var dondeEntero: String { [nombre, num, tema].filter { !$0.isEmpty }.joined(separator: " · ") }
    /// El apartado de al lado, en el mismo apunte.
    func al(_ v: Pasaje.Vecino) -> Encontrado {
        var x = self
        x.titulo = v.titulo; x.linea = v.linea; x.trozo = ""
        return x
    }
    init(_ j: J) {
        titulo = j["titulo"].s; trozo = j["trozo"].s; ruta = j["ruta"].s; linea = j["linea"].n; asig = j["asig"].s; nombre = j["nombre"].s
        num = j["num"].s; tema = j["tema"].s
    }
}

struct Encontrados: Equatable {
    let lista: [Encontrado], cerca: Bool  // no sale tal cual: es lo más parecido
    init(_ j: J) { lista = j["lista"].l.map(Encontrado.init); cerca = j["cerca"].b }
}

/// El apartado, para leerlo aquí mismo.
struct Pasaje: Equatable {
    struct Vecino: Equatable { let linea: Int, titulo: String }
    let sitio: Encontrado, nota: String, cuelga: [String], trozos: [Trozo], aqui: Int?, antes: Vecino?, despues: Vecino?
    init(_ j: J) {
        let v = { (j: J) in j["linea"].n > 0 ? Vecino(linea: j["linea"].n, titulo: j["titulo"].s) : nil }
        sitio = Encontrado(j); nota = j["nota"].s; cuelga = j["cuelga"].l.map(\.s); antes = v(j["antes"]); despues = v(j["despues"])
        // Cuál contesta va contado sobre todos: si alguno no se supiera pintar, se correría
        let todos = j["bloques"].l.map(Trozo.init), a = j["aqui"].d.map { Int($0) }
        trozos = todos.compactMap { $0 }
        aqui = a.flatMap { a in todos.indices.contains(a) && todos[a] != nil ? todos[..<a].compactMap { $0 }.count : nil }
    }
    /// «5 · Ondas e interferencia › La doble rendija»
    var camino: String {
        ([[sitio.num, sitio.tema].filter { !$0.isEmpty }.joined(separator: " · ")] + cuelga).joined(separator: " › ")
    }
}

#if os(macOS)
    struct VistaDuda: View {
        @Environment(Modelo.self) var m
        @Environment(\.seVe) private var seVe
        let desde: Asignatura?
        @State private var texto: String
        @State private var hallado: Encontrados?
        @State private var tambien: [String] = []
        @State private var elegido: Encontrado?
        @State private var aMano: Bool  // ha elegido él: ya no se le cambia
        @State private var hoja: Pasaje?
        @State private var pensando = false
        @State private var fallo: String?
        @State private var vistos: Set<String> = []
        @State private var ancho: CGFloat = 0
        @FocusState private var foco: Bool
        private var foto = false
        init(_ d: Duda, desde: Asignatura?) {
            self.desde = desde
            _texto = State(initialValue: d.texto); _elegido = State(initialValue: d.sitio); _aMano = State(initialValue: d.sitio != nil)
        }
        /// Ya traído, para las fotos.
        init(texto: String, desde: Asignatura?, hallado: Encontrados, hoja: Pasaje?, tambien: [String]) {
            self.init(Duda(texto: texto, sitio: hoja?.sitio), desde: desde)
            foto = true; _hallado = State(initialValue: hallado); _hoja = State(initialValue: hoja); _tambien = State(initialValue: tambien)
        }
        private var limpio: String { texto.trimmingCharacters(in: .whitespacesAndNewlines) }

        var body: some View {
            ScrollViewReader { r in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Button {
                            withAnimation(.snappy) { m.duda = nil }
                        } label: {
                            Label(desde?.nombre ?? "Uni", systemImage: "chevron.left").contentShape(.rect)
                        }.buttonStyle(.plain).foregroundStyle(Tono.acento).keyboardShortcut(.cancelAction)
                        Titulo("¿Qué no te sale?", "Escríbelo como te salga y te llevo al apunte donde está.")
                        campo
                        if let fallo {
                            nada(fallo, "Prueba otra vez en un momento.", "exclamationmark.triangle")
                        } else if limpio.count < 3 {
                            ultimas
                        } else if let h = hallado, !h.lista.isEmpty || hoja != nil {
                            if ancho >= 860 {
                                HStack(alignment: .top, spacing: 18) {
                                    lista(h).frame(width: 290); pagina(r)
                                }
                            } else {
                                elegir(h); pagina(r)
                            }
                        } else if hoja != nil {
                            pagina(r)
                        } else if hallado != nil, !pensando {
                            nada(
                                "No está en tus apuntes", "O está con otro nombre. Pruébalo de otra manera, o pregúntaselo a Claude.",
                                "text.book.closed")
                        }
                    }
                    .padding(24).frame(maxWidth: 1180).frame(maxWidth: .infinity)
                }
            }
            .mide($ancho)
            .onAppear { foco = !aMano }
            .onChange(of: vistos) { if !vistos.isEmpty { aMano = true } }
            .task(id: texto) { await busca() }
            .task { if !foto, let x = elegido { await ve(x) } }
        }

        // ---------------------------------------------------------------- la pregunta
        private var campo: some View {
            VStack(alignment: .leading, spacing: 8) {
                Mundos.yo.escribir(
                    AnyView(
                        HStack(spacing: 10) {
                            TextField("Cómo se hace…, por qué pasa…, qué diferencia hay entre…", text: $texto).textFieldStyle(
                                .plain
                            )
                            .focused($foco).onSubmit { Duda.apunta(texto) }
                            .onKeyPress(.downArrow) { mueve(1) }.onKeyPress(.upArrow) { mueve(-1) }
                            if pensando { ProgressView().controlSize(.small) }
                            if !texto.isEmpty {
                                Button {
                                    texto = ""; foco = true
                                } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).contentShape(.rect)
                                }.buttonStyle(.plain).accessibilityLabel("Borrar lo escrito")
                            }
                        }), simbolo: "magnifyingglass", activo: foco, compacta: false)
                if !tambien.isEmpty, limpio.count > 2 {
                    Text("Tu Mac ha buscado también: \(tambien.joined(separator: ", "))").font(.caption).foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        @ViewBuilder private var ultimas: some View {
            let u = Duda.ultimas
            if !u.isEmpty {
                Tarjeta(titulo: "Lo último que has buscado") {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(u, id: \.self) { t in
                            Button {
                                texto = t
                            } label: {
                                HStack(spacing: 9) {
                                    Image(systemName: "arrow.counterclockwise").font(.system(size: 11, weight: .semibold)).foregroundStyle(
                                        .secondary)
                                    Text(t).lineLimit(1); Spacer(minLength: 0)
                                }.padding(.vertical, 5).contentShape(.rect)
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        private func nada(_ que: String, _ y: String, _ icono: String) -> some View {
            ContentUnavailableView {
                Label(que, systemImage: icono)
            } description: {
                Text(y)
            } actions: {
                Button(con: "🧠 Preguntárselo a Claude") { Claude.abrir(Persona.yo.estudios, Self.pide(limpio, nil)) }.buttonStyle(
                    BotonMini(color: Tono.acento))
            }.frame(minHeight: 260)
        }

        // ---------------------------------------------------------------- buscar
        /// Primero, con sus palabras. Y cuando deja de escribir, con las que le pone la IA del Mac.
        private func busca() async {
            let q = limpio
            guard !foto else { return }
            fallo = nil
            guard q.count > 2 else {
                hallado = nil; tambien = []; pensando = false
                if !aMano { elegido = nil; hoja = nil }
                return
            }
            if q != m.duda?.texto { aMano = false; m.duda?.texto = q }
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled else { return }
            pensando = true
            do {
                await pon(Encontrados(try await Panel.duda(q, asig: desde?.id)))
                guard !Task.isCancelled else { return }
                try? await Task.sleep(for: .milliseconds(300))
                let mas = Task.isCancelled ? [] : await IALocal.palabras(q, m.dia.asignaturas.map(\.nombre))
                guard !Task.isCancelled else { return }
                tambien = mas
                if !mas.isEmpty { await pon(Encontrados(try await Panel.duda(q, mas: mas, asig: desde?.id))) }
            } catch is CancellationError { return } catch { if !Task.isCancelled { fallo = error.localizedDescription } }
            if !Task.isCancelled { pensando = false }
        }
        private func pon(_ e: Encontrados) async {
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) { hallado = e }
            guard !aMano else { return }
            elegido = e.lista.first
            if let x = elegido { await ve(x) } else { hoja = nil }
        }
        /// Trae el apartado. Si mientras llega ha elegido otro, este ya no se pone.
        private func ve(_ x: Encontrado) async {
            do {
                let h = Pasaje(try await Panel.apunte(x.ruta, x.linea, limpio))
                guard !Task.isCancelled, elegido?.id == x.id else { return }
                withAnimation(.snappy) {
                    // la segunda vuelta suele traer el mismo: lo que haya destapado se queda como está
                    if h.sitio.id != hoja?.sitio.id { vistos = [] }
                    hoja = h
                }
            } catch is CancellationError {} catch { if !Task.isCancelled { await m.decir(error.localizedDescription) } }
        }
        private func elige(_ x: Encontrado) {
            aMano = true; elegido = x; Duda.apunta(texto); Task { await ve(x) }
        }
        private func mueve(_ n: Int) -> KeyPress.Result {
            guard let l = hallado?.lista, !l.isEmpty else { return .ignored }
            let i = l.firstIndex { $0.id == elegido?.id } ?? (n > 0 ? -1 : l.count)
            guard l.indices.contains(i + n) else { return .handled }
            elige(l[i + n]); return .handled
        }

        // ---------------------------------------------------------------- lo que ha encontrado
        private func lista(_ h: Encontrados) -> some View {
            VStack(alignment: .leading, spacing: 6) {
                if h.cerca {
                    Text("No sale tal cual en tus apuntes. Esto es lo más parecido:").font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 10).padding(.bottom, 4)
                }
                ForEach(h.lista) { fila($0) }
            }
        }
        private func fila(_ x: Encontrado) -> some View {
            let si = x.id == hoja?.sitio.id
            return Button {
                elige(x)
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Circle().fill(Camino.color(x.asig, m.dia.asignaturas)).frame(width: 7, height: 7)
                        Text(x.dondeEntero).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Text(x.titulo).fontWeight(.semibold).lineLimit(2)
                    if !x.trozo.isEmpty { Text(x.trozo).font(.caption).foregroundStyle(.secondary).lineLimit(3) }
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(Tono.acento.opacity(si ? 0.12 : 0), in: .rect(cornerRadius: Estilo.radio(9)))
                .background(Tono.fondo.opacity(0.6), in: .rect(cornerRadius: Estilo.radio(9)))  // por si detrás hay paisaje
                .contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityLabel("Apunte: \(x.titulo). \(x.dondeEntero)").accessibilityAddTraits(si ? .isSelected : [])
        }
        /// En una ventana estrecha, la lista es un desplegable.
        private func elegir(_ h: Encontrados) -> some View {
            HStack(spacing: 10) {
                if h.lista.count > 1 {
                    Menu {
                        ForEach(h.lista) { x in Button("\(x.titulo) — \(x.dondeEntero)") { elige(x) } }
                    } label: {
                        HStack {
                            Text("\(h.lista.count) sitios").fontWeight(.semibold)
                            Image(systemName: "chevron.down").font(.caption.weight(.bold))
                        }.contentShape(.rect)
                    }.menuStyle(.button).buttonStyle(BotonMini()).menuIndicator(.hidden).fixedSize()
                }
                if h.cerca { Text("No sale tal cual: es lo más parecido").font(.callout).foregroundStyle(.secondary) }
            }
        }
        @ViewBuilder private func pagina(_ r: ScrollViewProxy) -> some View {
            if let h = hoja {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(h.camino).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Text(h.sitio.titulo).font(.system(size: 20, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                        if !h.nota.isEmpty {
                            Text(h.nota).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { botones(h, r) }
                        VStack(alignment: .leading, spacing: 8) { botones(h, r) }
                    }
                    Apunte(trozos: h.trozos, parte: 0, vistos: $vistos, marca: h.aqui)
                    if h.antes != nil || h.despues != nil {
                        Raya()
                        HStack(alignment: .top, spacing: 16) {
                            if let v = h.antes { vecino(v, h, "chevron.left", "Antes") }
                            Spacer(minLength: 0)
                            if let v = h.despues { vecino(v, h, "chevron.right", "Después") }
                        }
                    }
                }
                .padding(22).frame(maxWidth: .infinity, alignment: .topLeading).carta().id(h.sitio.id).transition(.opacity)
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 240)
            }
        }
        @ViewBuilder private func botones(_ h: Pasaje, _ r: ScrollViewProxy) -> some View {
            let suelta = hallado?.cerca == true && !aMano  // no es de esto de lo que preguntaba
            Button(con: suelta ? "🧠 Preguntárselo a Claude" : "🧠 Que me lo explique Claude") {
                Claude.abrir(Persona.yo.estudios, Self.pide(limpio, suelta ? nil : h))
            }.buttonStyle(BotonMini(color: Tono.acento))
            Button("Abrir el apunte") {
                Task { do { try await Panel.abrirFichero(h.sitio.ruta) } catch { await m.decir(error.localizedDescription) } }
            }.buttonStyle(BotonMini())
            if let a = h.aqui, a > 4 {
                Button("Ir a donde lo dice ↓") { withAnimation(seVe ? .snappy : nil) { r.scrollTo(Apunte.aqui, anchor: .center) } }
                    .buttonStyle(
                        BotonMini())
            }
        }
        private func vecino(_ v: Pasaje.Vecino, _ h: Pasaje, _ icono: String, _ que: String) -> some View {
            Button {
                elige(h.sitio.al(v))
            } label: {
                VStack(alignment: icono.hasSuffix("left") ? .leading : .trailing, spacing: 2) {
                    Text(que).font(.caption).foregroundStyle(.secondary)
                    Text(v.titulo).fontWeight(.medium).foregroundStyle(Tono.acento).lineLimit(2)
                        .multilineTextAlignment(icono.hasSuffix("left") ? .leading : .trailing)
                }.contentShape(.rect)
            }.buttonStyle(.plain).accessibilityLabel("\(que): \(v.titulo)")
        }
        /// Lo que se le dice a Claude: la duda y dónde está escrita, para que no la busque otra vez; o que no está.
        static func pide(_ duda: String, _ h: Pasaje?) -> String {
            let y = " Explícamelo con un ejemplo y luego pregúntame tú."
            guard let h else { return "No me sale esto: \(duda). No lo encuentro en mis apuntes." + y }
            return (duda.isEmpty ? "No me sale «\(h.sitio.titulo)»." : "No me sale esto: \(duda).")
                + " Está en \(h.sitio.ruta), en «\(h.sitio.titulo)»." + y
        }
    }

    /// La puerta, en «Uni»: lleva a la ventana con el cursor ya puesto.
    struct BuscarEnApuntes: View {
        @Environment(Modelo.self) var m
        var body: some View {
            if m.dia.asignaturas.contains(where: { $0.apuntes > 0 }) {
                Button {
                    withAnimation(.snappy) { m.duda = Duda() }
                } label: {
                    Mundos.yo.escribir(
                        AnyView(
                            HStack {
                                Text("¿Qué no te sale? Te llevo al apunte donde está").foregroundStyle(.secondary).lineLimit(1);
                                Spacer(minLength: 0)
                            }), simbolo: "magnifyingglass", activo: false, compacta: false
                    ).contentShape(.rect)
                }.buttonStyle(.plain).accessibilityLabel("Buscar en tus apuntes")
            }
        }
    }
#endif

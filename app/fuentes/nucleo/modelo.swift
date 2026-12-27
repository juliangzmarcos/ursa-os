// modelo.swift — el estado de la app: relee los ficheros cuando cambian y avisa a las vistas.
#if os(macOS)
    import AppKit
#endif
import SwiftUI
import WidgetKit

@Observable final class Modelo {
    var ahora: Date
    var dia = Dia()
    var avisos: [Aviso] = []
    var tiempo: Tiempo?
    var hayDatos = false
    /// Cómo se ve (estilo.swift). Al cambiarlo en Ajustes se guarda, y los widgets y el iPhone lo cogen del panel.
    var estilo = Estilo() { didSet { Estilo.yo = estilo } }
    var seccion: Seccion = .hoy
    /// Lo último marcado, para poder deshacerlo durante unos segundos.
    var hecho: (titulo: String, fichero: String, id: String)?
    var mensaje: String?
    var discreto = Discreto.si  // para enseñar la pantalla (discreto.swift)
    var estrellas = [Bool](repeating: false, count: 7)  // de lunes a domingo, los días con algo hecho (osa.swift)
    var ocultas: Set<String> = []  // los id de lo que se acaba de marcar, hasta que el panel lo quite
    #if os(iOS)
        /// Lo marcado desde el iPhone, por su id. `mac`: cómo lo llama el Mac, cuando ya ha contestado. `no`: se ha arrepentido antes de saberlo.
        @ObservationIgnored private var enCamino: [String: (cuando: Date, carta: String, mac: String, no: Bool)] = [:]
        /// Un estado que salió del Mac antes de enterarse no lo vuelve a enseñar.
        private var aunEnCamino: Set<String> {
            Set(enCamino.filter { !$0.value.no && Date().timeIntervalSince($0.value.cuando) < 90 }.keys)
        }
    #else
        private var aunEnCamino: Set<String> { [] }
    #endif
    /// Lo de cada día que ya ha marcado hoy («2026-12-23 id»). Se queda en la app: mañana vuelve a salir.
    var deHoy = Set(UserDefaults.standard.stringArray(forKey: "deHoy") ?? [])
    var verLejos = false
    var buscando = false
    /// La conversación con Claude (charla.swift): lo guardado, lo que está pensando y lo que no se guarda (un fallo).
    var charla: [Mensaje] = []
    var cambios: [String: Cambio] = [:]
    var pensando: String?
    var suelto: Mensaje?
    var cupo: Cupo?  // cuánto queda de Claude (cupo.swift)
    var enHoy: String?  // la última respuesta, a la vista en «Hoy» hasta que la cierre
    var decidiendo: Set<String> = []
    var fiesta: Date?  // el confeti
    var recolocados: [String] = []  // lo que se le ha propuesto para lo que se quedó atrás (recolocar.swift)
    var dichoAlRecolocar = ""
    var buscandoSitio = false
    var reordenando = false  // Claude está rehaciendo el orden de hoy
    var propuesta: String?  // el cambio pedido con el ratón, a la espera de su «Sí» (mover.swift)
    var mudanza: (id: String, a: Date)?  // y el evento, ya dibujado en su sitio nuevo
    var cuatri: Cuatri?  // lo que lleva hecho desde septiembre
    var asignatura: String? {  // la que se está viendo en grande, en «Uni»
        didSet {
            if asignatura != oldValue { enHojas = false; duda = nil }
        }
    }
    var enHojas = false  // y, dentro, lo que hay que saberse de cada tema (hojas.swift)
    var duda: Duda?  // o lo que está buscando en sus apuntes (duda.swift)
    var mazo: String?  // qué baraja en «Repaso»; nil, las del día
    var ventanita: Ventanita?  // lo nuevo, los mundos, los atajos…
    enum Ventanita: String, Identifiable { case nuevo, mundos, atajos, buzon, revision; var id: String { rawValue } }
    var clases: [ClaseHecha] = []  // las de estos días, con lo que les falta para tener apuntes
    var avisoClases = ""
    var miraLaApp = false  // macOS no deja al panel mirar en Notas de Voz: tiene que hacerlo la app…
    var miraNotas = false  // …y ya le ha dicho que sí. Dura lo que la app abierta, como el permiso de macOS
    @ObservationIgnored var vigia: Task<Void, Never>?  // mientras se pasa una a texto, mira cómo va
    var verCuatri = false  // y verlo en grande
    #if os(macOS)
        var mesas: [Mesa] = []  // la oficina: qué hace ahora cada Claude
        var hechoHoy: [Hecho] = []  // y lo que se ha terminado hoy, para su tablón
        var rincon = false  // el rincón de estudio, encima de todo
        var mesa = false  // el modo mesa, encima también del rincón (modo-mesa.swift)…
        @ObservationIgnored weak var mesaEn: NSWindow?  // …y la ventana que puso a pantalla completa, para dejarla como estaba
        var cerrando = false  // el cierre del día, encima de todo (cierre.swift)
        var verCielo = false  // lo que Claude sabe de él (constelacion.swift)
        var paraEstudiar: Rato?  // con qué bloque se abre
        var hoja: Hoja?  // lo que toca recordar al acabar
        var sala: Simulacro?  // la sala de examen, encima de todo (sala.swift)
        var enExamen = Examinandose.guardado()  // el simulacro en marcha, o el que falta por corregir
        @ObservationIgnored var enVela: NSObjectProtocol?  // con el enunciado en pantalla, que no se apague
        var seguir: Reloj?  // los «solo 10 minutos» que acaban de terminar, por si quiere más
    #endif
    #if os(iOS)
        let movil = Movil()  // el cartero de este iPhone
        var enlazando = false  // la pantalla de enlazar
    #endif
    let examen = Examen()
    let grupo = MainActor.assumeIsolated { DelGrupo() }  // los recados del WhatsApp de clase
    var reloj = Reloj.guardado()
    var enPapel = Reloj.hoy(Date())  // minutos de estudio con el reloj de la app, que Claude no ve

    var ultimoPapel = Reloj.ultimo(Date())
    @ObservationIgnored var despierto: NSObjectProtocol?  // para que el Mac no se duerma con el reloj en marcha
    @ObservationIgnored private var marcas: [String: Date] = [:]
    @ObservationIgnored private var huella = ""
    @ObservationIgnored private var ultimosWidgets = Date.distantPast
    @ObservationIgnored private var tic: Timer?
    @ObservationIgnored private var abierto = Date.distantPast  // cuándo se abrió el Mac por última vez
    @ObservationIgnored private let fijo: Date?
    @ObservationIgnored var aLaVista: (() -> Void)?  // abrir la ventana, si estaba cerrada
    @ObservationIgnored var alCambiar: ((Modelo) -> Void)?
    @ObservationIgnored var alAcabar: ((String, String) -> Void)?  // el aviso del reloj de estudiar

    enum Seccion: String, CaseIterable, Identifiable {
        case hoy = "Hoy"
        case claude = "Claude"
        case oficina = "Oficina"
        case semana = "Semana"
        case plazos = "Plazos"
        case uni = "Uni"
        case repaso = "Repaso"
        case proyectos = "Proyectos"
        case avisos = "Avisos"
        var id: String { rawValue }
        /// Cómo se agrupan a la izquierda.
        static let grupos: [(String, [Seccion])] = [
            ("", [.hoy, .claude, .oficina]), ("Tu tiempo", [.semana, .plazos]), ("La uni", [.uni, .repaso]),
            ("Lo demás", [.proyectos, .avisos]),
        ]
        /// Las que le sirven: sin estudios, ni Uni ni Repaso.
        static var suyas: [Seccion] {
            Persona.yo.hay && Persona.yo.estudios.isEmpty ? allCases.filter { $0 != .uni && $0 != .repaso } : allCases
        }
        static var gruposSuyos: [(String, [Seccion])] { grupos.map { ($0.0, $0.1.filter(suyas.contains)) }.filter { !$0.1.isEmpty } }
        var color: Color {
            switch self {
            case .hoy: Tono.plazo
            case .claude: Tono.familia
            case .oficina: Color(0xa2845e, 0xb59469)
            case .semana: Tono.examen
            case .plazos: Tono.plazo
            case .uni: Tono.uni
            case .repaso: Tono.estudio
            case .proyectos: Tono.idea
            case .avisos: Tono.familia
            }
        }
        var icono: String {
            switch self {
            case .hoy: "sun.max"
            case .claude: "bubble.left.and.text.bubble.right"
            case .oficina: "person.2"
            case .semana: "calendar"
            case .plazos: "flag"
            case .uni: "graduationcap"
            case .repaso: "rectangle.on.rectangle.angled"
            case .proyectos: "hammer"
            case .avisos: "bell"
            }
        }
    }

    init(ahora fijo: Date? = nil) { self.fijo = fijo; ahora = fijo ?? Date() }

    func arrancar() {
        leer()
        #if os(iOS)
            MainActor.assumeIsolated { movil.arrancar() }
            tic = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in Task { @MainActor in await self?.traer() } }
            Task {
                await traer(); await mirarTiempo()
            }
        #else
            velar()
            tic = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in self?.leer() }
            for n in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
                NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in
                    self?.alDespertar()
                }
            }
            hastaQueLlegue(60)
            Task { await mirarTiempo() }
        #endif
    }

    /// Lo del Mac recién abierto.
    private func alDespertar() {
        guard Date().timeIntervalSince(abierto) > 10 else { return }  // llegan dos avisos seguidos
        abierto = Date()
        leer(); hastaQueLlegue(25)
    }
    /// Al abrir la app o el Mac, el panel saca lo de hoy en unos segundos: se mira cada segundo, en vez de cada 20, hasta que llega.
    private func hastaQueLlegue(_ segundos: Int) {
        Task { @MainActor in
            for _ in 0..<segundos where (dia.generado ?? .distantPast) < abierto.addingTimeInterval(-45) {
                try? await Task.sleep(for: .seconds(1)); leer()
            }
        }
    }

    /// ¿Ha cambiado el fichero desde la última vez?
    func nuevo(_ ruta: String) -> Bool {
        let m = (try? FileManager.default.attributesOfItem(atPath: ruta))?[.modificationDate] as? Date
        defer { marcas[ruta] = m }
        return m != nil && m != marcas[ruta]
    }

    /// Poner o quitar el modo discreto: se vuelve a leer todo, y los widgets también.
    @MainActor func ponerDiscreto(_ si: Bool) {
        Discreto.poner(si); discreto = si
        marcas = [:]; charla = []; suelto = nil; enHoy = nil
        #if os(macOS)
            mesas = []; hechoHoy = []; verCielo = false
        #endif
        leer()
        if tic != nil { WidgetCenter.shared.reloadAllTimelines() }
        Task { await decir(si ? "Modo discreto: lo personal, tapado" : "Vuelve a verse todo") }
    }

    func leer() {
        ahora = fijo ?? Date()
        if nuevo(Rutas.estilo) { let e = Estilo(J.fichero(Rutas.estilo)); if e != estilo { estilo = e } }
        if nuevo(Rutas.estado) {
            let j = J.fichero(Rutas.estado)
            if j["generado"].hay {
                let d = Dia.de(j, ahora)
                dia = discreto ? d.paraEnsenar : d; hayDatos = true; ocultas = aunEnCamino
                #if os(iOS)
                    let hoy = Fechas.iso(ahora) + " ✓"  // los bloques marcados que aún no le han llegado al Mac
                    for x in deHoy where x.hasPrefix(hoy) { dia.camino.pon(String(x.dropFirst(hoy.count)), true) }
                #endif
            }
        }
        if nuevo(Rutas.avisos) {
            avisos =
                discreto
                ? []
                : J.fichero(Rutas.avisos).l.compactMap { a in
                    Fechas.lee(a["cuando"].s).map {
                        Aviso(id: a["id"].n, cuando: $0, tipo: a["tipo"].s, titulo: a["titulo"].s, texto: a["texto"].s)
                    }
                }.sorted { $0.id > $1.id }
        }
        leerCharla()
        let e = dia.estrellas(ahora, papel: Reloj.porDia(), hoy: estudiadoHoy)
        if e != estrellas { estrellas = e }
        #if os(macOS)
            if tic != nil { mirarExamen() }
            MainActor.assumeIsolated { ponerFotoDeHoy() }
        #endif
        if tic != nil { mirarReloj() }  // en las fotos y las pruebas, no
        if let t = tiempo, ahora.timeIntervalSince(t.mirado) > 3600 { Task { await mirarTiempo() } }
        ponerWidgets()
        alCambiar?(self)
    }

    /// Los widgets se ponen al día cuando cambia algo de lo que enseñan, no cada 20 segundos: el sistema los raciona.
    private func ponerWidgets() {
        guard tic != nil else { return }
        let ya = Self.huella(dia, enPapel, ahora) + estilo.id
        guard ya != huella, ahora.timeIntervalSince(ultimosWidgets) > 120 else { return }
        huella = ya; ultimosWidgets = ahora
        WidgetCenter.shared.reloadAllTimelines()
    }
    static func huella(_ d: Dia, _ papel: Int, _ t: Date) -> String {
        ([Fechas.iso(t), "\(d.estudiado / 5) \(papel)"]
            + d.eventos.map { "\($0.titulo) \($0.inicio.timeIntervalSince1970) \($0.fin.timeIntervalSince1970)" }
            + d.plazos.map { "\($0.titulo) \(Fechas.iso($0.fecha)) \($0.hora)" } + d.cosas.map(\.titulo)).joined(separator: "|")
    }

    /// El panel escribe cada 3 minutos: si pasa de 15, lo que se ve es viejo y se dice.
    var viejo: String? {
        // recién abierto, está en ello
        guard let g = dia.generado, ahora.timeIntervalSince(g) > 900, ahora.timeIntervalSince(abierto) > 60 else { return nil }
        return Fechas.cal.isDate(g, inSameDayAs: ahora) ? "de las \(Fechas.hora(g))" : "del \(Fechas.corta(g))"
    }

    /// Fuera no se enseña: el tiempo que mira es el de su ciudad.
    var deViaje: Bool {
        dia.delDia(ahora).contains { $0.todoElDia && Persona.yo.esFuera($0.crudo) }
    }
    @MainActor func mirarTiempo() async { if fijo == nil, let t = await Tiempo.suyo() { tiempo = t } }

    func ponerEstilo(_ e: Estilo) {
        guard e != estilo else { return }
        estilo = e
        guard !Demo.si, let d = try? JSONSerialization.data(withJSONObject: e.json, options: [.prettyPrinted, .sortedKeys]) else { return }
        try? d.write(to: URL(fileURLWithPath: Rutas.estilo), options: .atomic); _ = nuevo(Rutas.estilo)
        ultimosWidgets = .distantPast; ponerWidgets()
    }

    func oculta(_ id: String) -> Bool { !id.isEmpty && (ocultas.contains(id) || deHoy.contains(Fechas.iso(ahora) + " " + id)) }
    private func porHoy(_ id: String, _ si: Bool) {
        let hoy = Fechas.iso(ahora)
        deHoy = deHoy.filter { $0.hasPrefix(hoy) }
        if si { deHoy.insert(hoy + " " + id) } else { deHoy.remove(hoy + " " + id) }
        if tic != nil { UserDefaults.standard.set(Array(deHoy), forKey: "deHoy") }
    }

    /// Lo de hoy, entero: confeti. Lo que ya ha pasado (una clase) no hace falta marcarlo.
    private func siEsTodo(_ id: String) {
        let suyas = dia.cosas.filter { !$0.pasada(ahora) || $0.idHecho == id }
        if suyas.count > 1, suyas.contains(where: { $0.idHecho == id }), suyas.allSatisfy({ oculta($0.idHecho) }) { fiesta = Date() }
    }
    /// «Hoy, por orden»: lo que queda y, al final, lo que ya ha pasado.
    var porOrden: [Cosa] {
        let c = dia.cosas.filter { !oculta($0.idHecho) }; return c.filter { !$0.pasada(ahora) } + c.filter { $0.pasada(ahora) }
    }

    /// Que Claude rehaga el orden con la hora que es. Lo marcado solo por hoy únicamente lo sabe la app: se lo dice ella.
    @MainActor func reordenar(quitar: Bool = false) async {
        guard !reordenando else { return }
        reordenando = true; defer { reordenando = false }
        let hechas = dia.cosas.filter { oculta($0.idHecho) }.map { $0.fichero == "hoy" ? String($0.idHecho.dropFirst(5)) : $0.titulo }
        do {
            _ = try await Panel.reordenar(hechas, quitar: quitar)
            withAnimation(.snappy) { leer() }
        } catch is CancellationError {} catch {
            let f = error.localizedDescription
            await decir(f.hasSuffix(".") ? f + " Tu lista sigue como estaba." : f)
        }
    }

    @MainActor func marcar(_ titulo: String, _ fichero: String, _ idFila: String) async {
        // Lo de cada día se marca por hoy: la tarea sigue abierta hasta su fecha
        if dia.deCadaDia.contains(idFila) || fichero == "hoy" {
            porHoy(idFila, true)
            hecho = (titulo + (fichero == "hoy" ? "" : " · mañana vuelve"), "hoy", idFila)
            siEsTodo(idFila)
            if tic != nil { try? await Task.sleep(for: .seconds(10)); if hecho?.id == idFila { hecho = nil } }
            return
        }
        ocultas.insert(idFila)
        #if os(iOS)
            await marcarPorCarta(titulo, fichero, idFila)
        #else
            do {
                let id = try await Panel.hecha(fichero, idFila)
                hecho = (titulo, fichero, id)
                siEsTodo(idFila)
                try? await Task.sleep(for: .seconds(10))
                if hecho?.id == id { hecho = nil }
            } catch {
                ocultas.remove(idFila)
                await decir(error.localizedDescription)
            }
        #endif
    }
    #if os(iOS)
        static let cerrado = "Tu Mac no contesta ahora: lo apunta en cuanto esté abierto"
        /// La respuesta tarda más de diez segundos: se da por hecho ya, y «Deshacer» vale desde el primer momento. Con el Mac cerrado, queda dejado.
        @MainActor private func marcarPorCarta(_ titulo: String, _ fichero: String, _ idFila: String) async {
            // Lo marcó, se arrepintió con la carta ya en el Mac y lo vuelve a marcar: vale esa
            let yaVa = enCamino[idFila].map { $0.no && $0.mac.isEmpty } ?? false,
                carta = yaVa ? enCamino[idFila]?.carta ?? "" : UUID().uuidString
            enCamino[idFila] = (Date(), carta, "", false); porHoy(idFila, true); hecho = (titulo, fichero, idFila); siEsTodo(idFila)
            Task {
                try? await Task.sleep(for: .seconds(10)); if hecho?.id == idFila { hecho = nil }
            }
            guard !yaVa else { return }
            do {
                let id = try await Panel.hecha(fichero, idFila, carta: carta)
                guard let x = enCamino[idFila], x.carta == carta else { return }  // la retiró a tiempo
                if x.no {
                    enCamino[idFila] = nil; if !id.isEmpty { try await Panel.deshacer(fichero, id) }
                } else if id.isEmpty {
                    enCamino[idFila] = nil; await decir(Self.cerrado)
                } else {
                    enCamino[idFila]?.mac = id; porHoy(idFila, false)
                }
            } catch {
                guard enCamino[idFila] == nil || enCamino[idFila]?.carta == carta else { return }
                enCamino[idFila] = nil; ocultas.remove(idFila); porHoy(idFila, false); if hecho?.id == idFila { hecho = nil }
                await decir(error.localizedDescription)
            }
        }
        @MainActor private func deshacerPorCarta(_ fichero: String, _ idFila: String) async {
            ocultas.remove(idFila); porHoy(idFila, false); Task { await decir("Vuelve a estar pendiente") }
            guard let x = enCamino[idFila] else { return }
            enCamino[idFila] = nil
            if x.mac.isEmpty {
                // Si el Mac no la ha cogido, se retira y como si nada; si la tiene, se deshace al llegar su respuesta
                if await !movil.retira(x.carta) { enCamino[idFila] = (x.cuando, x.carta, "", true) }
            } else {
                do { try await Panel.deshacer(fichero, x.mac) } catch { await decir(error.localizedDescription) }
            }
        }
    #endif
    /// El ✓ de un bloque de estudio. Se ve al momento, y si el panel dice que no, vuelve a estar como estaba.
    @MainActor func marcar(_ b: Rato, _ si: Bool) async {
        dia.camino.pon(b.id, si)
        if si { fiesta = Date() }
        #if os(iOS)
            porHoy("✓" + b.id, si)
        #endif
        do {
            let dice = try await Panel.bloque(b.asig, b.id, si)
            #if os(iOS)
                if dice == "por-carta" { await decir(Self.cerrado); return }
                Task {
                    try? await Task.sleep(for: .seconds(90)); porHoy("✓" + b.id, false)
                }  // para entonces ya viene en lo del Mac
            #endif
            await decir(dice)
        } catch {
            #if os(iOS)
                porHoy("✓" + b.id, false)
            #endif
            dia.camino.pon(b.id, !si); fiesta = nil; await decir(error.localizedDescription)
        }
    }
    @MainActor func deshacer() async {
        guard let h = hecho else { return }
        hecho = nil
        if h.fichero == "hoy" { porHoy(h.id, false); return }
        #if os(iOS)
            await deshacerPorCarta(h.fichero, h.id)
        #else
            do { try await Panel.deshacer(h.fichero, h.id); ocultas = []; await decir("Vuelve a estar pendiente") } catch {
                await decir(error.localizedDescription)
            }
        #endif
    }
    @MainActor func apuntar(_ texto: String) async -> Bool {
        do { try await Panel.apuntar(texto); Task { await decir("Apuntado. Claude lo coloca en su sitio") }; return true } catch {
            await decir(error.localizedDescription); return false
        }
    }
    /// Pulsar un botón del panel. Si está parado, al menos se abre Claude en su carpeta.
    @MainActor func hacer(_ a: Accion, conClaude: Bool = false) {
        #if os(macOS)
            if a.nombre == "cierre", !conClaude { aLaVista?(); NSApp.activate(); withAnimation(.smooth) { cerrando = true }; return }
            // si ya hay uno preparado, no se gasta en otro
            if a.nombre == "examen-simulacro", let s = simulacro(a.p["asig"] ?? "") { abrirSala(s); return }
        #endif
        #if os(iOS)
            mensaje = "Se lo digo a tu Mac…"
        #endif
        Task {
            do {
                try await Panel.hacer(a)
                #if os(iOS)
                    await decir("Abierto en tu Mac. Síguelo en la app de Claude, en Code")
                #endif
            } catch let e as Panel.Fallo where e.parado {
                #if os(iOS)
                    await decir("No llego a tu Mac: estará dormido")
                #else
                    if a.nombre == "organizador" || a.nombre == "organizar" { Claude.organizador() } else { Claude.abrir(a.carpeta) }
                #endif
            } catch { await decir(error.localizedDescription) }
        }
    }
    /// Los archivos que suelta en la carpetita.
    @MainActor func guardar(_ archivos: [URL]) async {
        var bien: [String] = []
        for u in archivos {
            var carpeta: ObjCBool = false
            if FileManager.default.fileExists(atPath: u.path, isDirectory: &carpeta), carpeta.boolValue {
                await decir("«\(u.lastPathComponent)» es una carpeta: suelta los archivos de dentro."); continue
            }
            mensaje = "Guardando \(u.lastPathComponent)…"
            do { bien.append(try await Panel.entrada(u)) } catch { await decir(error.localizedDescription) }
        }
        if bien.contains("por-carta") { await decir("Se lo he dejado a tu Mac: lo guarda en cuanto le llegue"); return }
        if !bien.isEmpty {
            await decir(
                bien.count == 1
                    ? "Guardado en la entrada: \(bien[0]). Organizar lo coloca"
                    : "\(bien.count) archivos en la entrada. Organizar los coloca")
        }
    }
    @MainActor func decir(_ s: String) async {
        mensaje = s
        try? await Task.sleep(for: .seconds(4))
        if mensaje == s { mensaje = nil }
    }
}

struct Tiempo: Equatable {
    let simbolo: String, texto: String, min: Int, max: Int, mirado: Date

    /// Open-Meteo, gratis y sin cuenta: el centro de su ciudad, igual que el resumen de la mañana (nada suyo en la dirección). Sin ciudad, nada.
    static func suyo() async -> Tiempo? {
        if Demo.si { return Tiempo(simbolo: "sun.max.fill", texto: "Despejado", min: 3, max: 14, mirado: Date()) }
        let yo = Persona.yo
        guard yo.lat != 0 || yo.lon != 0 else { return nil }
        let zona = yo.zona.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "auto"
        let u = URL(
            string:
                "https://api.open-meteo.com/v1/forecast?latitude=\(yo.lat)&longitude=\(yo.lon)&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=\(zona)&forecast_days=1"
        )!
        guard let (d, _) = try? await URLSession.shared.data(from: u) else { return nil }
        let j = J(v: try? JSONSerialization.jsonObject(with: d))["daily"]
        guard let c = j["weather_code"].l.first, let a = j["temperature_2m_min"].l.first, let b = j["temperature_2m_max"].l.first else {
            return nil
        }
        let (s, t) = de(c.n)
        return Tiempo(
            simbolo: s, texto: t, min: Int(((a.v as? NSNumber)?.doubleValue ?? 0).rounded()),
            max: Int(((b.v as? NSNumber)?.doubleValue ?? 0).rounded()), mirado: Date())
    }
    static func de(_ codigo: Int) -> (String, String) {
        switch codigo {
        case 0: ("sun.max.fill", "Despejado")
        case 1, 2: ("cloud.sun.fill", "Algo de nubes")
        case 3: ("cloud.fill", "Nublado")
        case 45, 48: ("cloud.fog.fill", "Niebla")
        case 51...57: ("cloud.drizzle.fill", "Llovizna")
        case 61...67: ("cloud.rain.fill", "Lluvia")
        case 71...77, 85, 86: ("cloud.snow.fill", "Nieve")
        case 80...82: ("cloud.sun.rain.fill", "Chubascos")
        case 95...99: ("cloud.bolt.rain.fill", "Tormenta")
        default: ("thermometer.medium", "")
        }
    }
}

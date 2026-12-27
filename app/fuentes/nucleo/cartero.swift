// cartero.swift — el Mac y el iPhone se escriben por el iCloud Drive de su dueño, en sobres cerrados (24 dic 2026). Sin VPN, sin servidores
// de nadie y sin abrir el panel a ninguna red: sigue escuchando solo dentro del Mac.
//
//   UrsaOS/ (en iCloud Drive)
//     estado.sobre             lo último del Mac: el iPhone lo enseña aunque el Mac esté cerrado
//     para-el-mac/ID.sobre     una carta del iPhone (y ID.adjunto, si lleva una foto o un audio)
//     para-el-iphone/ID.sobre  la respuesta
//
// Todo va cifrado (AES-256-GCM) con una clave que solo tienen los dos: el iPhone la lee una vez con la cámara, de un código en la pantalla del Mac.
// Apple guarda los sobres pero no puede abrirlos. Cada uno dice para qué es, así que cambiarle el nombre no sirve; y cada carta vale una vez.
// Solo se puede pedir lo de `Carta.vale`; de Mente y del diario no sale nada (servidor.py, /api/app?para=sobre).
import CryptoKit
import SwiftUI

enum Sobre {
    struct Roto: LocalizedError { var errorDescription: String? { "That envelope doesn’t open with this key." } }
    static func cerrar(_ d: Data, _ k: SymmetricKey, para que: String) throws -> Data {
        let c = d.count > 200 ? try? (d as NSData).compressed(using: .lzfse) as Data : nil, menos = (c?.count ?? .max) < d.count
        guard let s = try AES.GCM.seal([menos ? 1 : 0] + (menos ? c! : d), using: k, authenticating: Data(que.utf8)).combined else {
            throw Roto()
        }
        return s
    }
    static func abrir(_ d: Data, _ k: SymmetricKey, para que: String) throws -> Data {
        guard let caja = try? AES.GCM.SealedBox(combined: d), let x = try? AES.GCM.open(caja, using: k, authenticating: Data(que.utf8)),
            let f = x.first
        else { throw Roto() }
        let dentro = Data(x.dropFirst())
        if f == 0 { return dentro }
        guard let y = try? (dentro as NSData).decompressed(using: .lzfse) as Data else { throw Roto() }
        return y
    }
    static func texto(_ k: SymmetricKey) -> String {
        k.withUnsafeBytes { Data($0) }.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(
            of: "/", with: "_"
        ).replacingOccurrences(of: "=", with: "")
    }
    static func clave(_ s: String) -> SymmetricKey? {
        let b = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        guard let d = Data(base64Encoded: b + String(repeating: "=", count: (4 - b.count % 4) % 4)), d.count == 32 else { return nil }
        return SymmetricKey(data: d)
    }
}

struct Carta {
    let id: String, ruta: String, cuerpo: [String: Any]?, conAdjunto: Bool, cuando: Date
    /// Lo que se puede pedir desde fuera, y nada más. No está abrir ficheros del Mac ni buscar en ellos.
    static let vale: Set<String> = [
        "/api/hola",  // «estoy aquí», al enlazar: la contesta el cartero, sin molestar al panel
        "/api/cuatri", "/api/carrete", "/api/semana", "/api/mes", "/api/baraja", "/api/hojas", "/api/actividad", "/api/clases",
        "/api/preguntar",
        "/api/cambio",
        "/api/recolocar", "/api/reordenar",
        "/api/proponer", "/api/hecho", "/api/hecho-deshacer", "/api/captura", "/api/bloque", "/api/test", "/api/test-hecho", "/api/buzon",
        "/api/entrada",
        "/api/abrir",
    ]
    /// Con dejarlas en la carpeta ya está: no hay respuesta que mirar.
    static let dejadas: Set<String> = ["/api/captura", "/api/entrada", "/api/buzon", "/api/test-hecho"]
    /// Estas pueden esperar a que el Mac se encienda (un ✓ busca su fila exacta: si ya no está igual, no toca nada). El resto, si tarda, se retira: un
    /// «Sí» de ayer no tiene que mover nada hoy.
    static let espera: Set<String> = dejadas.union(["/api/hecho", "/api/bloque"])
    static func camino(_ ruta: String) -> String { ruta.components(separatedBy: "?")[0] }
    var vida: TimeInterval { Self.espera.contains(Self.camino(ruta)) ? 7 * 86400 : 600 }

    init(id: String = UUID().uuidString, ruta: String, cuerpo: [String: Any]?, conAdjunto: Bool = false, cuando: Date = Date()) {
        self.id = id; self.ruta = ruta; self.cuerpo = cuerpo; self.conAdjunto = conAdjunto; self.cuando = cuando
    }
    init?(_ d: Data) {
        let j = J(v: try? JSONSerialization.jsonObject(with: d))
        guard j["v"].n == 1, !j["id"].s.isEmpty, let c = j["cuando"].d else { return nil }
        self.init(
            id: j["id"].s, ruta: j["ruta"].s, cuerpo: j["cuerpo"].v as? [String: Any], conAdjunto: j["adjunto"].b,
            cuando: Date(timeIntervalSince1970: c))
    }
    var datos: Data {
        var d: [String: Any] = ["v": 1, "id": id, "ruta": ruta, "adjunto": conAdjunto, "cuando": cuando.timeIntervalSince1970];
        if let cuerpo { d["cuerpo"] = cuerpo }
        return (try? JSONSerialization.data(withJSONObject: d)) ?? Data()
    }
    enum Pega: Equatable { case vieja, repetida, noSePuede }
    /// ¿Se hace? `vistas`: las que ya se hicieron.
    func pega(_ ahora: Date, _ vistas: Set<String>) -> Pega? {
        if vistas.contains(id) { return .repetida }
        if ahora.timeIntervalSince(cuando) > vida || cuando.timeIntervalSince(ahora) > 600 { return .vieja }
        return Self.vale.contains(Self.camino(ruta)) && ruta.hasPrefix("/api/") ? nil : .noSePuede
    }
}

/// Lo que el iPhone va a mirar, ya contestado (panel/adelanto.py): otra semana, el mes, las tarjetas, las hojas. Pedirlo por carta son más de diez segundos,
/// y así se ve también con el Mac apagado.
struct Adelanto {
    let hecho: Date, rutas: [String: Any]
    /// Las que cambian algo de lo que hay aquí: tras una de estas, el Mac lo rehace.
    static let toca: Set<String> = ["/api/cambio", "/api/hecho", "/api/hecho-deshacer"]
    /// Y las que mueven el calendario: hasta que llega lo nuevo, lo de antes no vale. Un plazo ya hecho puede salir medio minuto más.
    static let mueve: Set<String> = ["/api/cambio"]
    init?(_ d: Data) {
        let j = J(v: try? JSONSerialization.jsonObject(with: d))
        guard let h = j["hecho"].d, let r = j["rutas"].v as? [String: Any] else { return nil }
        hecho = Date(timeIntervalSince1970: h); rutas = r
    }
    func para(_ ruta: String, tras tocado: Date?) -> J? {
        if let tocado, tocado >= hecho { return nil }
        return rutas[ruta.removingPercentEncoding ?? ruta].map { J(v: $0) }
    }
}

/// La carpeta, por debajo: leer, escribir y borrar con permiso de iCloud (NSFileCoordinator). Fuera del hilo de la pantalla: puede tener que bajar algo.
struct Apartado: Sendable {
    let raiz: URL
    static let tope = 200 * 1_048_576
    static func esMia(_ n: String) -> Bool {
        n.range(of: #"^[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}\.(sobre|adjunto)$"#, options: .regularExpression) != nil
    }
    func sitio(_ n: String) -> URL { raiz.appendingPathComponent(n) }
    func crear() throws {
        for s in ["para-el-mac", "para-el-iphone"] {
            try FileManager.default.createDirectory(at: sitio(s), withIntermediateDirectories: true)
        }
    }
    func lee(_ n: String) -> Data? {
        var d: Data?, e: NSError?
        try? FileManager.default.startDownloadingUbiquitousItem(at: sitio(n))  // si aún está solo en la nube
        guard FileManager.default.fileExists(atPath: sitio(n).path) else { return nil }
        NSFileCoordinator().coordinate(readingItemAt: sitio(n), error: &e) { d = try? Data(contentsOf: $0) }
        return d
    }
    func escribe(_ d: Data, _ n: String) throws {
        var e: NSError?, fallo: Error?
        NSFileCoordinator().coordinate(writingItemAt: sitio(n), options: .forReplacing, error: &e) {
            do { try d.write(to: $0, options: .atomic) } catch { fallo = error }
        }
        if let x = fallo ?? e { throw x }
    }
    /// Solo lo que ha escrito el cartero: por el nombre se sabe. ¿Estaba?
    @discardableResult func borra(_ n: String) -> Bool {
        guard Self.esMia((n as NSString).lastPathComponent), FileManager.default.fileExists(atPath: sitio(n).path) else { return false }
        var e: NSError?, bien = false
        NSFileCoordinator().coordinate(writingItemAt: sitio(n), options: .forDeleting, error: &e) {
            bien = (try? FileManager.default.removeItem(at: $0)) != nil
        }
        return bien
    }
    func cartas(_ s: String) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: sitio(s).path)) ?? []).map {
            $0.hasPrefix(".") && $0.hasSuffix(".icloud") ? String($0.dropFirst().dropLast(7)) : $0
        }.filter { Self.esMia($0) && $0.hasSuffix(".sobre") }.sorted()
    }
    /// Lo que se quedó sin recoger. Una carta puede esperar a su Mac una semana; una respuesta, a la hora ya no la espera nadie.
    func limpia(_ ahora: Date = Date()) {
        for (s, tope) in [("para-el-mac", 8.0 * 86400), ("para-el-iphone", 3600)] {
            for f in (try? FileManager.default.contentsOfDirectory(at: sitio(s), includingPropertiesForKeys: [.contentModificationDateKey]))
                ?? []
            {
                if let m = try? f.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                    ahora.timeIntervalSince(m) > tope
                {
                    borra(s + "/" + f.lastPathComponent)
                }
            }
        }
    }
}

#if os(macOS)
    /// El del Mac: abre las cartas, se las lee al panel y contesta. Apagado hasta que su dueño lo enciende en Ajustes.
    @MainActor @Observable final class Cartero {
        struct Guardado: Codable { var clave: String, desde: Date, vistas: [String: Date] = [:] }
        private(set) var activo = false
        private(set) var ultima: Date?
        private(set) var fallo = ""
        @ObservationIgnored private var g: Guardado?
        @ObservationIgnored private var tic: Timer?
        @ObservationIgnored private var enCurso: Set<String> = []
        @ObservationIgnored private var rotas: Set<String> = []
        @ObservationIgnored private var luego: [String: Date] = [:]  // las que esperan a que el panel vuelva
        @ObservationIgnored private var mandado = (huella: 0, cuando: Date.distantPast)
        @ObservationIgnored private var mirado = Date.distantPast  // cuándo se miró si hay algo nuevo, lo haya o no
        @ObservationIgnored private var adelantado = (huella: 0, cuando: Date.distantPast, calendario: 0)
        @ObservationIgnored private var adelantando = false
        @ObservationIgnored private var limpiado = Date.distantPast
        @ObservationIgnored private var ojo: DispatchSourceFileSystemObject?
        @ObservationIgnored private var escribiendo = false
        @ObservationIgnored private var grabado = Date.distantPast  // cuándo se miró Notas de Voz por última vez
        @ObservationIgnored private var fichero: String { Rutas.ursa + "/estado/cartero.json" }
        static var nube: URL {
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
        }
        @ObservationIgnored let carpeta: Apartado
        init() {
            carpeta = Apartado(
                raiz: ProcessInfo.processInfo.environment["URSA_CARTERO"].map { URL(fileURLWithPath: $0) }
                    ?? Self.nube.appendingPathComponent("UrsaOS"))
        }

        func arrancar() {
            guard !Demo.si, let d = FileManager.default.contents(atPath: fichero),
                let x = try? JSONDecoder().decode(Guardado.self, from: d), Sobre.clave(x.clave) != nil
            else { return }
            g = x; activo = true; trabajar()
        }
        /// Lo que lleva el código que lee el iPhone con la cámara.
        var enlace: String? { g.map { "ursaos://enlazar?k=" + $0.clave } }
        func encender() {
            fallo = ""
            guard ProcessInfo.processInfo.environment["URSA_CARTERO"] != nil || FileManager.default.fileExists(atPath: Self.nube.path)
            else { fallo = "This Mac doesn’t have iCloud Drive turned on (System Settings → your name → iCloud)."; return }
            do {
                try carpeta.crear()
                g = Guardado(clave: Sobre.texto(SymmetricKey(size: .bits256)), desde: Date()); try guardar(); activo = true;
                mandado = (0, .distantPast); mirado = .distantPast; adelantado = (0, .distantPast, 0); trabajar()
            } catch { g = nil; fallo = "I couldn’t create the folder in iCloud Drive: \(error.localizedDescription)" }
        }
        /// Se quita la clave y lo que ha escrito el cartero. El iPhone se queda sin poder pedir nada.
        func apagar() {
            tic?.invalidate(); tic = nil; ojo?.cancel(); ojo = nil; g = nil; activo = false; ultima = nil
            try? FileManager.default.removeItem(atPath: fichero)
            let c = carpeta
            Task.detached {
                for s in ["para-el-mac", "para-el-iphone"] {
                    for n in (try? FileManager.default.contentsOfDirectory(atPath: c.sitio(s).path)) ?? [] { c.borra(s + "/" + n) };
                    rmdir(c.sitio(s).path)
                }
                // rmdir: si ha metido algo suyo, la carpeta se queda
                for n in ["estado.sobre", "adelanto.sobre"] { try? FileManager.default.removeItem(at: c.sitio(n)) }; rmdir(c.raiz.path)
            }
        }
        private func guardar() throws {
            guard let g else { return }
            try FileManager.default.createDirectory(
                atPath: (fichero as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
            let t = fichero + ".tmp"; try? FileManager.default.removeItem(atPath: t)
            guard FileManager.default.createFile(atPath: t, contents: try JSONEncoder().encode(g), attributes: [.posixPermissions: 0o600])
            else { throw CocoaError(.fileWriteUnknown) }
            guard rename(t, fichero) == 0 else { throw CocoaError(.fileWriteUnknown) }
        }
        private func trabajar() {
            tic?.invalidate()
            tic = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in Task { @MainActor in await self?.ronda() } }
            vigilar(); Task { await ronda() }
        }
        /// En cuanto cae una carta, sin esperar al reloj. El reloj se queda por si la carpeta se rehace.
        private func vigilar() {
            ojo?.cancel(); ojo = nil
            let f = open(carpeta.sitio("para-el-mac").path, O_EVTONLY)
            guard f >= 0 else { return }
            let s = DispatchSource.makeFileSystemObjectSource(fileDescriptor: f, eventMask: .write, queue: .main)
            s.setEventHandler { [weak self] in Task { @MainActor in await self?.ronda() } }
            s.setCancelHandler { close(f) }; s.resume(); ojo = s
        }
        func ronda() async {
            guard let g, let k = Sobre.clave(g.clave) else { return }
            let c = carpeta, hay = await Task.detached { c.cartas("para-el-mac") }.value
            for n in hay where !enCurso.contains(n) && !rotas.contains(n) && (luego[n] ?? .distantPast) < Date() {
                enCurso.insert(n);
                Task {
                    await atender(n, k); enCurso.remove(n)
                }
            }
            if Date().timeIntervalSince(limpiado) > 3600 { limpiado = Date(); Task.detached { c.limpia() } }
            if Date().timeIntervalSince(mirado) > 25 { await mandarEstado(k) }
            if Date().timeIntervalSince(adelantado.cuando) > 600 { await mandarAdelanto(k) }
        }
        private func atender(_ n: String, _ k: SymmetricKey) async {
            let c = carpeta, id = String(n.dropLast(6))
            guard let d = await Task.detached(operation: { c.lee("para-el-mac/" + n) }).value else { return }  // aún bajando
            guard let x = try? Sobre.abrir(d, k, para: "carta " + id), let carta = Carta(x), carta.id == id else { rotas.insert(n); return }
            var respuesta: (Int, Data)
            if let p = carta.pega(Date(), Set((g?.vistas ?? [:]).keys)) {
                if p == .repetida {
                    await Task.detached {
                        c.borra("para-el-mac/" + n); c.borra("para-el-mac/" + id + ".adjunto")
                    }.value; return
                }
                respuesta = (
                    400,
                    Self.no(
                        p == .vieja
                            ? "You asked for this a while ago, so I didn’t do it. Ask me again." : "That can’t be done from the iPhone."
                    )
                )
            } else {
                var adjunto: URL?
                if carta.conAdjunto {
                    // la carta ha llegado antes que la foto
                    guard let a = await Task.detached(operation: { c.lee("para-el-mac/" + id + ".adjunto") }).value else { return }
                    guard let y = try? Sobre.abrir(a, k, para: "adjunto " + id) else { rotas.insert(n); return }
                    let t = FileManager.default.temporaryDirectory.appendingPathComponent("carta-" + id); try? y.write(to: t); adjunto = t
                }
                // Se apunta antes de hacerla: si algo se corta a medias, no se hace dos veces
                var vistas = (g?.vistas ?? [:]).filter { Date().timeIntervalSince($0.value) < 9 * 86400 }
                vistas[id] = Date(); g?.vistas = vistas; try? guardar()
                // El audio de una clase lo coge la app, si ya la dejan. Con el dueño fuera, macOS preguntaría a nadie
                var falta = false
                if Carta.camino(carta.ruta) == "/api/clases", let q = carta.cuerpo?["id"] as? String {
                    let m = UrsaOSApp.modelo; await m.mirarClases()
                    if m.miraLaApp, m.clases.contains(where: { $0.id == q && !$0.audios.isEmpty }) {
                        if m.miraNotas { try? await m.acercar(q) } else { falta = true }
                    }
                }
                respuesta =
                    carta.ruta == "/api/hola"
                    ? (200, Data(#"{"ok":true}"#.utf8))
                    : falta
                        ? (
                            200,
                            Data(
                                #"{"ok": false, "info": "For this one, open UrsaOS on your Mac and press “Prepare”: macOS will ask you whether I can get the audio."}"#
                                    .utf8)
                        )
                        : await Panel.crudo(carta.ruta, carta.cuerpo, fichero: adjunto)
                if let adjunto { try? FileManager.default.removeItem(at: adjunto) }
                // El panel está parado: lo que puede esperar, espera. Un apunte no se pierde por eso
                if respuesta.0 == 503, Carta.espera.contains(Carta.camino(carta.ruta)) {
                    g?.vistas[id] = nil; try? guardar(); luego[n] = Date().addingTimeInterval(60); return
                }
            }
            let j = J(v: try? JSONSerialization.jsonObject(with: respuesta.1)).v ?? NSNull()
            let hecho = Date()
            if let v = try? JSONSerialization.data(withJSONObject: [
                "codigo": respuesta.0, "cuerpo": j, "cuando": hecho.timeIntervalSince1970,
            ]),
                let s = try? Sobre.cerrar(v, k, para: "respuesta " + id)
            {
                await Task.detached { try? c.escribe(s, "para-el-iphone/" + n) }.value
            }
            await Task.detached {
                c.borra("para-el-mac/" + n); c.borra("para-el-mac/" + id + ".adjunto")
            }.value
            ultima = Date()
            if Adelanto.toca.contains(Carta.camino(carta.ruta)) {
                adelantado = (0, .distantPast, adelantado.calendario); await mandarAdelanto(k)
            }
            // Las de un test vienen seguidas: las preguntas nuevas, en medio minuto y con todas
            if Carta.camino(carta.ruta) == "/api/test-hecho" {
                adelantado.cuando = min(adelantado.cuando, Date(timeIntervalSinceNow: -570))
            }
            await mandarEstado(k)
        }
        private static func no(_ s: String) -> Data { (try? JSONSerialization.data(withJSONObject: ["ok": false, "info": s])) ?? Data() }
        private static func huella(_ x: Any) -> Int {
            ((try? JSONSerialization.data(withJSONObject: x, options: .sortedKeys)) ?? Data()).hashValue
        }
        /// Lo que va a mirar en el iPhone, ya contestado. Cada diez minutos y en cuanto cambia el calendario; si sale igual, no se vuelve a subir.
        private func mandarAdelanto(_ k: SymmetricKey) async {
            guard !adelantando else { return }
            adelantando = true; adelantado.cuando = Date(); defer { adelantando = false }
            let r = await Panel.crudo("/api/adelanto", nil)
            guard r.0 == 200, let a = Adelanto(r.1) else {
                // Otra vez en tres segundos, que al abrir la app el panel aún está arrancando; si es por otra cosa, en un minuto
                adelantado.cuando = Date(timeIntervalSinceNow: r.0 == 503 ? -597 : -540)
                return
            }
            let huella = Self.huella(a.rutas), c = carpeta
            guard huella != adelantado.huella, let x = try? Sobre.cerrar(r.1, k, para: "adelanto") else { return }
            do { try await Task.detached { try c.escribe(x, "adelanto.sobre") }.value; adelantado.huella = huella } catch {
                fallo = "I can’t write to iCloud Drive: \(error.localizedDescription)"
            }
        }
        /// Lo de ahora, para que el iPhone lo tenga aunque este Mac se cierre. Si no ha cambiado nada, cada diez minutos.
        private func mandarEstado(_ k: SymmetricKey) async {
            guard !escribiendo else { return }
            escribiendo = true; mirado = Date(); defer { escribiendo = false }
            if Date().timeIntervalSince(grabado) > 300 { grabado = Date(); await UrsaOSApp.modelo.mandarGrabaciones() }
            guard case (200, let d) = await Panel.crudo("/api/app?para=sobre", nil),
                var e = J(v: try? JSONSerialization.jsonObject(with: d)).v as? [String: Any]
            else { mirado = Date(timeIntervalSinceNow: -22); return }  // al abrir la app, el panel tarda un poco más que ella
            var s = e["estado"] as? [String: Any] ?? [:]; for x in ["generado", "tiempos"] { s[x] = nil }
            var limpio = e; limpio["estado"] = s
            // Si ha cambiado el calendario o un plazo, lo adelantado también es viejo
            let huella = Self.huella(limpio), calendario = Self.huella([limpio["cambios"] ?? 0, s["semana"] ?? 0, s["plazos"] ?? 0])
            if calendario != adelantado.calendario {
                adelantado.calendario = calendario
                if adelantado.huella != 0 { adelantado.cuando = .distantPast }
            }
            guard huella != mandado.huella || Date().timeIntervalSince(mandado.cuando) > 600 else { return }
            e["mandado"] = Date().timeIntervalSince1970
            let c = carpeta
            guard let v = try? JSONSerialization.data(withJSONObject: e), let x = try? Sobre.cerrar(v, k, para: "estado") else { return }
            do { try await Task.detached { try c.escribe(x, "estado.sobre") }.value; mandado = (huella, Date()); fallo = "" } catch {
                fallo = "I can’t write to iCloud Drive: \(error.localizedDescription)"
            }
        }
    }
#endif

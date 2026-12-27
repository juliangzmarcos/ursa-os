// movil.swift — el cartero del lado del iPhone (24 dic 2026): lee el último estado, deja las cartas y espera la respuesta. Ver cartero.swift.
// La clave se queda en el llavero de este iPhone, y la carpeta la elige su dueño una vez (así no hace falta cuenta de pago ni permiso de iCloud).
import CryptoKit
import SwiftUI
import UniformTypeIdentifiers

/// La clave, en el llavero: no sale en las copias de seguridad ni pasa a otro iPhone.
enum Llavero {
    private static let base: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "ursaos-cartero", kSecAttrAccount as String: "mac",
    ]
    static func lee() -> SymmetricKey? {
        var r: CFTypeRef?
        guard SecItemCopyMatching(base.merging([kSecReturnData as String: true]) { a, _ in a } as CFDictionary, &r) == errSecSuccess,
            let d = r as? Data, d.count == 32
        else { return nil }
        return SymmetricKey(data: d)
    }
    @discardableResult static func pon(_ k: SymmetricKey?) -> Bool {
        SecItemDelete(base as CFDictionary)
        guard let k else { return true }
        return SecItemAdd(
            base.merging([
                kSecValueData as String: k.withUnsafeBytes { Data($0) },
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            ]) { a, _ in a } as CFDictionary, nil) == errSecSuccess
    }
}

/// Que iCloud tenga la carpeta al día mientras la app está abierta.
private final class Vigilante: NSObject, NSFilePresenter {
    let presentedItemURL: URL?, presentedItemOperationQueue = OperationQueue()
    init(_ u: URL) { presentedItemURL = u }
}

@MainActor @Observable final class Movil {
    private(set) var enlazado = false
    private(set) var cuando: Date?  // de cuándo es lo que se ve
    private(set) var lentas: Set<String> = []  // las cartas por las que ya lleva esperando un rato
    var porEnlazar: SymmetricKey?  // ha llegado un código: falta que diga que sí y elija la carpeta
    @ObservationIgnored private var k: SymmetricKey?
    @ObservationIgnored private var carpeta: Apartado?
    @ObservationIgnored private var vigilante: Vigilante?
    @ObservationIgnored private var ultimo = 0
    @ObservationIgnored private var adelanto: Adelanto?
    @ObservationIgnored private var delAdelanto = 0
    @ObservationIgnored private var tocado: Date?  // lo último que ha cambiado desde aquí, según el reloj del Mac
    private static let marca = "carpetaDelMac"
    /// Lo adelantado, guardado aquí: al abrir la app ya está, sin preguntar a iCloud.
    nonisolated private static let copia = Rutas.ursa + "/adelanto.json"
    /// Las que no han pedido con el dedo, y las que ya dicen lo suyo mientras tanto.
    private static let calladas: Set<String> = [
        "/api/hola", "/api/clases", "/api/carrete", "/api/cuatri", "/api/hecho", "/api/hecho-deshacer", "/api/bloque", "/api/preguntar",
        "/api/abrir",
    ]
    nonisolated init() {}

    func arrancar() {
        guard let k = Llavero.lee(), let u = Self.guardada() else { return }
        poner(k, u)
    }
    /// En las pruebas del simulador, la carpeta va escrita en la app (construir.sh, CARPETA=…).
    static var fija: URL? { (Bundle.main.object(forInfoDictionaryKey: "UrsaCarpeta") as? String).map { URL(fileURLWithPath: $0) } }
    private static func guardada() -> URL? {
        if let fija { return fija }
        guard let d = UserDefaults.standard.data(forKey: marca) else { return nil }
        var vieja = false
        guard let u = try? URL(resolvingBookmarkData: d, bookmarkDataIsStale: &vieja), u.startAccessingSecurityScopedResource() else {
            return nil
        }
        if vieja, let n = try? u.bookmarkData() { UserDefaults.standard.set(n, forKey: marca) }
        return u
    }
    private func poner(_ k: SymmetricKey, _ u: URL) {
        self.k = k; carpeta = Apartado(raiz: u); enlazado = true
        if let v = vigilante { NSFileCoordinator.removeFilePresenter(v) }
        vigilante = Vigilante(u); NSFileCoordinator.addFilePresenter(vigilante!)
        Panel.porCarta = { [weak self] r, c, f, t in
            guard let self else { throw CancellationError() }; return try await self.pide(r, c, f, t)
        }
    }
    /// Con la app detrás no se vigila la carpeta: iOS cierra a quien se la queda sin estar delante.
    func delante(_ si: Bool) {
        guard let v = vigilante else { return }
        NSFileCoordinator.removeFilePresenter(v); if si { NSFileCoordinator.addFilePresenter(v) }
    }
    /// La carpeta que ha elegido. Se comprueba que es la buena abriendo lo que hay dentro.
    func enlazar(_ u: URL) async -> String? {
        guard let k = porEnlazar else { return "You still need to scan your Mac’s code with the camera." }
        let suyo = u.startAccessingSecurityScopedResource(), c = Apartado(raiz: u)
        var d: Data?
        for _ in 0..<15 {
            d = await Task.detached { c.lee("estado.sobre") }.value; if d != nil { break }; try? await Task.sleep(for: .seconds(1))
        }
        guard let d else {
            if suyo { u.stopAccessingSecurityScopedResource() };
            return
                "UrsaOS’s files aren’t in “\(u.lastPathComponent)”. It’s the UrsaOS folder, inside iCloud Drive. If you’ve just created it, wait a minute."
        }
        guard (try? Sobre.abrir(d, k, para: "estado")) != nil else {
            if suyo { u.stopAccessingSecurityScopedResource() };
            return "That folder belongs to another code. Scan the one your Mac shows now."
        }
        if Self.fija == nil {
            guard let m = try? u.bookmarkData() else { return "I couldn’t remember that folder. Try again." }
            UserDefaults.standard.set(m, forKey: Self.marca)
        }
        guard Llavero.pon(k) else { return "I couldn’t save the key on this iPhone." }
        poner(k, u); porEnlazar = nil
        // Así el Mac sabe que ya está, y la primera carta de verdad no paga el estreno
        Task { _ = try? await pide("/api/hola", nil, nil, 60) }
        return nil
    }
    func soltar() {
        if let v = vigilante { NSFileCoordinator.removeFilePresenter(v) }; vigilante = nil
        Llavero.pon(nil); UserDefaults.standard.removeObject(forKey: Self.marca); carpeta?.raiz.stopAccessingSecurityScopedResource()
        k = nil; carpeta = nil; enlazado = false; Panel.porCarta = nil; cuando = nil; ultimo = 0; adelanto = nil; delAdelanto = 0;
        tocado = nil; try? FileManager.default.removeItem(atPath: Self.copia)
    }

    /// Lo último que mandó el Mac. nil si no hay nada nuevo.
    func estado() async -> J? {
        guard let k, let c = carpeta else { return nil }
        Task { await leerAdelanto() }  // aparte: es más grande, y lo de hoy no lo espera
        guard let d = await Task.detached(operation: { c.lee("estado.sobre") }).value, d.hashValue != ultimo,
            let x = try? Sobre.abrir(d, k, para: "estado")
        else { return nil }
        ultimo = d.hashValue
        let j = J(v: try? JSONSerialization.jsonObject(with: x)); cuando = j["mandado"].d.map { Date(timeIntervalSince1970: $0) }
        return j
    }
    private func leerAdelanto() async {
        guard let k, let c = carpeta else { return }
        if adelanto == nil,
            let a = await Task.detached(operation: { FileManager.default.contents(atPath: Self.copia).flatMap(Adelanto.init) }).value,
            adelanto == nil
        {
            adelanto = a
        }
        let ya = delAdelanto
        let nuevo = await Task.detached { () -> (Adelanto, Int)? in
            guard let d = c.lee("adelanto.sobre"), d.hashValue != ya, let x = try? Sobre.abrir(d, k, para: "adelanto"), let a = Adelanto(x)
            else {
                return nil
            }
            try? FileManager.default.createDirectory(atPath: Rutas.ursa, withIntermediateDirectories: true)
            try? x.write(to: URL(fileURLWithPath: Self.copia), options: [.atomic, .completeFileProtection])
            return (a, d.hashValue)
        }.value
        if let nuevo, enlazado { adelanto = nuevo.0; delAdelanto = nuevo.1 }
    }
    /// Quita una carta. ¿Estaba? Si no, el Mac ya la ha cogido.
    func retira(_ id: String) async -> Bool {
        guard let c = carpeta else { return false }
        return await Task.detached { c.borra("para-el-mac/" + id + ".sobre") }.value
    }
    /// Deja la carta y espera. Si el Mac no contesta: lo que puede esperar se queda dejado; lo demás se retira.
    private func pide(_ ruta: String, _ cuerpo: [String: Any]?, _ fichero: URL?, _ tope: TimeInterval) async throws -> J {
        guard let k, let c = carpeta else {
            throw Panel.Fallo(errorDescription: "This iPhone isn’t linked to your Mac yet.", parado: true)
        }
        let mira = cuerpo == nil && fichero == nil
        if mira {
            if adelanto?.para(ruta, tras: tocado) == nil { await leerAdelanto() }  // puede haber llegado y no haberse mirado aún
            if let j = adelanto?.para(ruta, tras: tocado) { return j }
        }
        let carta = Carta(id: cuerpo?["carta"] as? String ?? UUID().uuidString, ruta: ruta, cuerpo: cuerpo, conAdjunto: fichero != nil),
            id = carta.id,
            espera = Carta.espera.contains(Carta.camino(ruta)), toca = Adelanto.mueve.contains(Carta.camino(ruta)),
            callada = Self.calladas.contains(Carta.camino(ruta))
        if toca { tocado = .distantFuture }  // hasta que conteste, lo adelantado puede ser de antes
        defer { if tocado == .distantFuture { tocado = Date() } }
        if let fichero {
            guard let d = try? Data(contentsOf: fichero), d.count <= Apartado.tope else {
                throw Panel.Fallo(errorDescription: "That file can’t be sent: it’s over 200 MB.")
            }
            let s = try Sobre.cerrar(d, k, para: "adjunto " + id)
            try await Task.detached { try c.escribe(s, "para-el-mac/" + id + ".adjunto") }.value
        }
        let s = try Sobre.cerrar(carta.datos, k, para: "carta " + id)
        do { try await Task.detached { try c.escribe(s, "para-el-mac/" + id + ".sobre") }.value } catch {
            throw Panel.Fallo(errorDescription: "I can’t write to iCloud Drive: \(error.localizedDescription)")
        }
        func respuesta() async throws -> J? {
            let n = "para-el-iphone/" + id + ".sobre"
            guard let d = await Task.detached(operation: { c.lee(n) }).value, let x = try? Sobre.abrir(d, k, para: "respuesta " + id) else {
                return nil
            }
            Task.detached { c.borra(n) }
            let j = J(v: try? JSONSerialization.jsonObject(with: x))
            if toca { tocado = j["cuando"].d.map { Date(timeIntervalSince1970: $0) } ?? Date() }
            if j["codigo"].n == 503 { throw Panel.Fallo(errorDescription: j["cuerpo"]["info"].s) }
            return j["cuerpo"]
        }
        // Lo que se apunta ya está a salvo en la carpeta: no se hace esperar a nadie
        let dejada = J(v: ["ok": true, "info": "por-carta"] as [String: Any])
        if Carta.dejadas.contains(Carta.camino(ruta)) { return dejada }
        let desde = Date(), fin = desde.addingTimeInterval(max(45, tope)); var vuelta = 0
        defer { lentas.remove(id) }
        while Date() < fin {
            if let j = try await respuesta() { return j }
            // Si lo adelantado llega mientras, la carta sobra
            vuelta += 1; if mira, vuelta % 4 == 0 { await leerAdelanto() }
            if mira, let j = adelanto?.para(ruta, tras: tocado) { c.borra("para-el-mac/" + id + ".sobre"); return j }
            if !callada, !lentas.contains(id), Date().timeIntervalSince(desde) > 2.5 { lentas.insert(id) }
            do { try await Task.sleep(for: .milliseconds(700)) } catch {
                c.borra("para-el-mac/" + id + ".sobre"); throw CancellationError()
            }
        }
        if espera { return try await respuesta() ?? dejada }  // el Mac está cerrado: ahí se queda, para cuando se abra
        let retirada = await Task.detached {
            c.borra("para-el-mac/" + id + ".adjunto"); return c.borra("para-el-mac/" + id + ".sobre")
        }.value
        if let j = try await respuesta() { return j }
        throw Panel.Fallo(
            errorDescription: retirada
                ? "Your Mac isn’t answering: it’s probably closed. I haven’t changed anything."
                : "Your Mac has got it, but hasn’t answered yet. Have a look in a moment.")
    }
}

/// Los dos pasos para enlazarlo, cuando llega el código o mientras no lo está.
struct Enlazar: View {
    @Environment(Modelo.self) var m
    let v: Movil
    @State private var eligiendo = false
    @State private var fallo = ""
    @State private var probando = false
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Link your Mac").font(.system(size: 28, weight: .bold))
            paso(1, "On your Mac: UrsaOS → Settings (⌘,) → iPhone → “Link my iPhone”.", hecho: v.porEnlazar != nil)
            paso(2, "Point your iPhone’s camera at the code and tap the notice that appears.", hecho: v.porEnlazar != nil)
            paso(3, "Choose the “UrsaOS” folder in iCloud Drive. You only do it once.", hecho: false)
            if v.porEnlazar != nil {
                Button {
                    if let f = Movil.fija { usar(f) } else { eligiendo = true }
                } label: {
                    HStack {
                        if probando { ProgressView().tint(.white) };
                        Text(probando ? "Checking…" : "Choose the folder").fontWeight(.semibold)
                    }.frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).disabled(probando)
            }
            if !fallo.isEmpty { Text(fallo).font(.callout).foregroundStyle(Tono.examen).fixedSize(horizontal: false, vertical: true) }
            Text(
                "It goes through your iCloud, in sealed envelopes: only your Mac and this iPhone can open them. Link only with a code you’ve created yourself."
            ).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(24).presentationDetents([.large])
        .fileImporter(isPresented: $eligiendo, allowedContentTypes: [.folder]) { r in if case .success(let u) = r { usar(u) } }
    }
    private func usar(_ u: URL) {
        probando = true;
        Task {
            fallo = await v.enlazar(u) ?? ""; probando = false;
            if fallo.isEmpty { m.enlazando = false; await m.traer(); await m.decir("Linked to your Mac 🎉") }
        }
    }
    private func paso(_ n: Int, _ t: String, hecho: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: hecho ? "checkmark.circle.fill" : "\(n).circle.fill").font(.title3).foregroundStyle(
                hecho ? Tono.estudio : Tono.acento)
            Text(t).fixedSize(horizontal: false, vertical: true)
        }
    }
}

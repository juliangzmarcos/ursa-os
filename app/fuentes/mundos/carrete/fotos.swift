// fotos.swift — las fotos del mundo Carrete. Las suyas están en estado/carrete/ (no salen de este Mac si él no las comparte): cada una en su .jpg,
// otra pequeña para los widgets y el iPhone, y los colores que ha dado en carrete.json. Meterlas y sacarles el color, en revelar.swift.
import ImageIO
import SwiftUI

/// Una foto suya. Solo datos: va dentro de estilo.json, así los widgets y el iPhone saben sus colores sin tenerla delante.
struct FotoSuya: Hashable, Identifiable {
    let id: String
    /// Su color, para leerse de día y de noche.
    let claro: UInt32, oscuro: UInt32
    /// Lo ancha que es respecto a lo alta.
    let forma: Double

    init(id: String, claro: UInt32, oscuro: UInt32, forma: Double) {
        self.id = id; self.claro = claro; self.oscuro = oscuro; self.forma = min(2.4, max(0.45, forma))
    }
    /// El nombre se usa para abrir un fichero: si no es uno de los nuestros, no hay foto.
    init?(_ j: J) {
        guard Self.esUnNombre(j["id"].s), let c = UInt32(j["claro"].s, radix: 16), let o = UInt32(j["oscuro"].s, radix: 16) else {
            return nil
        }
        self.init(id: j["id"].s, claro: c & 0xffffff, oscuro: o & 0xffffff, forma: j["forma"].d ?? 1.5)
    }
    static func esUnNombre(_ s: String) -> Bool { s.count == 16 && s.allSatisfy { "0123456789abcdef".contains($0) } }
    var json: [String: Any] {
        [
            "id": id, "claro": String(format: "%06x", claro), "oscuro": String(format: "%06x", oscuro),
            "forma": (forma * 1000).rounded() / 1000,
        ]
    }
}

enum Carrete {
    /// Las que caben en un carrete de verdad.
    static let caben = 36
    static let cadaDia = "A different one each day"
    /// Para las pruebas: otra carpeta. En el iPhone y en los widgets, la copia pequeña que les llega.
    nonisolated(unsafe) static var carpeta: String = {
        #if os(iOS)
            (Rutas.delWidget?.deletingLastPathComponent().path ?? Rutas.ursa) + "/carrete"  // donde la ven también los widgets
        #else
            Bundle.main.bundleIdentifier?.hasSuffix(".widgets") == true
                ? URL.cachesDirectory.path + "/carrete" : Rutas.ursa + "/estado/carrete"
        #endif
    }()
    static var lista: String { carpeta + "/carrete.json" }
    static func fichero(_ id: String, chica: Bool = false) -> String { carpeta + "/" + id + (chica ? "-chica" : "") + ".jpg" }

    static func fotos() -> [FotoSuya] {
        J.fichero(lista)["fotos"].l.compactMap(FotoSuya.init).filter { FileManager.default.fileExists(atPath: fichero($0.id)) }
    }
    /// La que toca ese día, si quiere una distinta cada uno.
    static func deHoy(_ l: [FotoSuya], _ t: Date) -> FotoSuya? {
        l.isEmpty ? nil : l[Fechas.dias(de: Date(timeIntervalSince1970: 0), a: t) % l.count]
    }

    /// La foto de ese estilo, de lado `lado` como mucho: la suya o, si no está, una de las de serie.
    static func imagen(_ e: Estilo, _ lado: Int) -> CGImage? {
        if let f = e.foto, let im = abre(fichero(f.id), lado) ?? abre(fichero(f.id, chica: true), lado) { return im }
        let s = FotoDeSerie(rawValue: e.variante.nombre) ?? .atardecer
        return s.pinta(lado, lado * 2 / 3)
    }
    /// Los widgets y el iPhone no ven la carpeta del Mac: la primera vez que toca una foto, se la piden al panel. Dice si ha llegado una nueva.
    /// Donde está la lista del carrete están las de verdad: no hay nada que pedir.
    @discardableResult static func trae(_ e: Estilo) async -> Bool {
        guard let f = e.foto, !FileManager.default.fileExists(atPath: carpeta + "/carrete.json"),
            !FileManager.default.fileExists(atPath: fichero(f.id, chica: true)), let d = await Panel.fotoDelCarrete(f.id),
            CGImageSourceCreateWithData(d as CFData, nil).map({ CGImageSourceGetCount($0) > 0 }) == true
        else { return false }
        let ya = (try? FileManager.default.contentsOfDirectory(atPath: carpeta)) ?? []
        if ya.count > caben { try? FileManager.default.removeItem(atPath: carpeta) }  // solo la copia: se vuelve a pedir
        try? FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
        return (try? d.write(to: URL(fileURLWithPath: fichero(f.id, chica: true)), options: .atomic)) != nil
    }
    static func abre(_ ruta: String, _ lado: Int) -> CGImage? {
        guard let f = CGImageSourceCreateWithURL(URL(fileURLWithPath: ruta) as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(
            f, 0,
            [
                kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: lado,
            ] as CFDictionary)
    }
}

/// La foto en pequeño, para la barra, los widgets, las muestras y la tira del menú: se saca una vez y se recuerda.
struct FotoChica: View {
    let estilo: Estilo
    /// En la tira, cada fotograma enseña un trozo distinto: parecen disparos seguidos.
    var trozo: Int?
    nonisolated(unsafe) private static var hechas: [String: CGImage] = [:]
    var body: some View {
        GeometryReader { g in
            if let im = Self.hecha(estilo) {
                let k = trozo.map { 1 + 0.16 * Double($0 % 4) } ?? 1, x = trozo.map { Double(($0 * 5) % 7) / 6 - 0.5 } ?? 0
                Image(decorative: im, scale: 1).resizable().interpolation(.high).scaledToFill().frame(
                    width: g.size.width * k, height: g.size.height * k
                )
                .offset(x: g.size.width * (k - 1) * -x).frame(width: g.size.width, height: g.size.height).clipped().allowsHitTesting(false)
            }
        }
    }
    static func olvida() { hechas = [:] }
    private static func hecha(_ e: Estilo) -> CGImage? {
        if let h = hechas[e.id] { return h }
        if hechas.count > 44 { hechas = [:] }
        let im = Carrete.imagen(e, 760); hechas[e.id] = im; return im
    }
}

// lienzo.swift — quién pinta el bosque y cuándo. Se dibuja aparte (medio segundo), del tamaño de la ventana, y se guarda en el disco: al
// abrir la app ya está. Del mismo dibujo sale el cristal de los paneles, que es él mismo desenfocado: así cuesta lo que una foto quieta.
import Accelerate
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// El dibujo y su versión desenfocada.
struct Pintado { let vista: Vista, nitido: CGImage, borroso: CGImage }

@MainActor @Observable final class Lienzo {
    static let yo = Lienzo()
    private(set) var puesto: Pintado?
    @ObservationIgnored private var pedida: Vista?
    @ObservationIgnored private var tarea: Task<Void, Never>?
    /// Para las fotos y las pruebas: se espera a tenerlo.
    nonisolated(unsafe) static var alMomento = false

    /// Pide el de esta ventana. Mientras se estira no se dibuja nada: solo al parar.
    func pide(_ v: Vista) {
        guard v != pedida else { return }
        pedida = v
        if Self.alMomento { puesto = Self.trae(v); return }
        tarea?.cancel()
        let nada = puesto == nil
        tarea = Task { [weak self] in
            if !nada { try? await Task.sleep(for: .milliseconds(260)) }
            if nada, let q = await Task.detached(priority: .userInitiated, operation: { Self.parecido(v) }).value, let self,
                self.puesto == nil
            {
                self.puesto = q
            }
            guard !Task.isCancelled else { return }
            let p = await Task.detached(priority: .userInitiated) { Self.trae(v) }.value
            guard !Task.isCancelled, let self, self.pedida == v, let p else { return }
            withAnimation(.easeInOut(duration: self.puesto == nil ? 0.15 : 0.6)) { self.puesto = p }
        }
    }

    nonisolated private static let carpeta = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent(
        (Bundle.main.bundleIdentifier ?? "ursaos") + "/bosque")
    nonisolated private static func guardado(_ u: URL, _ v: Vista) -> Pintado? {
        guard let f = CGImageSourceCreateWithURL(u as CFURL, nil),
            let im = CGImageSourceCreateImageAtIndex(f, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary),
            let b = desenfoca(im)
        else { return nil }
        return Pintado(vista: v, nitido: im, borroso: b)
    }
    /// Si el de esta hora aún no está hecho, el último de este tamaño: con otra luz, pero ya. nil si no hay o si no hace falta.
    nonisolated static func parecido(_ v: Vista) -> Pintado? {
        guard !FileManager.default.fileExists(atPath: carpeta.appendingPathComponent(v.nombre + ".jpg").path) else { return nil }
        guard let u = guardados().first(where: { $0.lastPathComponent.hasPrefix(v.medida) }) else { return nil }
        var q = v; q.luz = Paisaje.Luz.allCases.first { u.lastPathComponent.contains("-\($0)-") && $0 != v.luz } ?? v.luz
        return guardado(u, q)
    }
    nonisolated static func trae(_ v: Vista) -> Pintado? {
        let u = carpeta.appendingPathComponent(v.nombre + ".jpg")
        if let p = guardado(u, v) {
            try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: u.path); return p
        }
        guard let im = v.pinta(), let b = desenfoca(im) else { return nil }
        try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        if let d = CGImageDestinationCreateWithURL(u as CFURL, UTType.jpeg.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(d, im, [kCGImageDestinationLossyCompressionQuality: 0.93] as CFDictionary);
            CGImageDestinationFinalize(d)
        }
        limpia(); return Pintado(vista: v, nitido: im, borroso: b)
    }
    /// Del más reciente al más viejo.
    nonisolated private static func guardados() -> [URL] {
        let k: Set<URLResourceKey> = [.contentModificationDateKey]
        return ((try? FileManager.default.contentsOfDirectory(at: carpeta, includingPropertiesForKeys: Array(k))) ?? []).map {
            ($0, (try? $0.resourceValues(forKeys: k).contentModificationDate) ?? .distantPast)
        }.sorted { $0.1 > $1.1 }.map(\.0)
    }
    /// Se guardan los últimos: cambian con la hora, la estación y el tamaño, y no hacen falta más.
    nonisolated private static func limpia() { for u in guardados().dropFirst(24) { try? FileManager.default.removeItem(at: u) } }
    /// Desenfocado: se encoge ocho veces y se pasa tres veces por un filtro de los que reparten cada punto entre sus vecinos.
    nonisolated static func desenfoca(_ im: CGImage, radio: Int = 9) -> CGImage? {
        let w = max(2, im.width / 8), h = max(2, im.height / 8), fila = w * 4
        var a = [UInt8](repeating: 255, count: fila * h), b = a
        guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let hecho: CGImage? = a.withUnsafeMutableBytes { pa in
            b.withUnsafeMutableBytes { pb in
                guard
                    let c = CGContext(
                        data: pa.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: fila, space: sRGB,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
                else { return nil }
                c.interpolationQuality = .high; c.draw(im, in: CGRect(x: 0, y: 0, width: w, height: h))
                var x = vImage_Buffer(data: pa.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: fila)
                var y = vImage_Buffer(data: pb.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: fila)
                let k = UInt32(radio * 2 + 1)
                for _ in 0..<3 {
                    guard vImageBoxConvolve_ARGB8888(&x, &y, nil, 0, 0, k, k, nil, vImage_Flags(kvImageEdgeExtend)) == kvImageNoError else {
                        return nil
                    }
                    swap(&x, &y)
                }
                // Después de un número impar de pasadas, lo bueno está en el segundo
                return CGContext(
                    data: x.data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: fila, space: sRGB,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage()
            }
        }
        return hecho
    }
}

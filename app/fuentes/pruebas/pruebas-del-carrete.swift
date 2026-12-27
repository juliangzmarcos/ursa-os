// pruebas-del-carrete.swift — el mundo Carrete: que el color salga de la foto y se lea, que de la foto no quede dónde ni cuándo se hizo, y que
// un carrete ajeno solo traiga imágenes.
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

#if os(macOS)
    extension Pruebas {
        /// Una foto inventada: medio cielo, medio suelo. Con su sitio y su fecha escondidos, como las de un móvil.
        private static func foto(_ arriba: UInt32, _ abajo: UInt32, _ w: Int = 600, _ h: Int = 400, tipo: UTType = .jpeg) -> Data {
            let c = CGContext(
                data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            c.setFillColor(Pigmento(abajo).cg()); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
            c.setFillColor(Pigmento(arriba).cg()); c.fill(CGRect(x: 0, y: h / 2, width: w, height: h / 2))
            let d = NSMutableData(), x = CGImageDestinationCreateWithData(d, tipo.identifier as CFString, 1, nil)!
            CGImageDestinationAddImage(
                x, c.makeImage()!,
                [
                    kCGImagePropertyGPSDictionary: [
                        kCGImagePropertyGPSLatitude: 41.76, kCGImagePropertyGPSLatitudeRef: "N", kCGImagePropertyGPSLongitude: 2.46,
                        kCGImagePropertyGPSLongitudeRef: "W",
                    ],
                    kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:12:24 10:00:00"],
                    kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFModel: "El móvil de Ada"],
                ] as CFDictionary)
            CGImageDestinationFinalize(x); return d as Data
        }
        private static func dice(_ d: Data) -> Set<String> {
            guard let f = CGImageSourceCreateWithData(d as CFData, nil),
                let p = CGImageSourceCopyPropertiesAtIndex(f, 0, nil) as? [String: Any]
            else {
                return ["no es una foto"]
            }
            var s = Set<String>()
            if p[kCGImagePropertyGPSDictionary as String] != nil { s.insert("dónde") }
            if (p[kCGImagePropertyExifDictionary as String] as? [String: Any])?[kCGImagePropertyExifDateTimeOriginal as String] != nil {
                s.insert("cuándo")
            }
            if (p[kCGImagePropertyTIFFDictionary as String] as? [String: Any])?[kCGImagePropertyTIFFModel as String] != nil {
                s.insert("con qué")
            }
            return s
        }

        private static func bytes(_ f: FotoDeSerie, _ w: Int) -> Data { (f.pinta(w, w * 2 / 3)?.dataProvider?.data as Data?) ?? Data() }
        @MainActor static func elCarrete() {
            let deAntes = Carrete.carpeta, sitio = NSTemporaryDirectory() + "carrete-\(UUID().uuidString)"
            Carrete.carpeta = sitio
            defer { try? FileManager.default.removeItem(atPath: sitio); Carrete.carpeta = deAntes; CuartoOscuro.yo.otraVez() }

            // Las tres que trae: siempre iguales, también si se piden varias a la vez desde distintos sitios
            let buenas = FotoDeSerie.allCases.map { bytes($0, 2400) }, candado = NSLock(); var malas: [String] = []
            DispatchQueue.concurrentPerform(iterations: 9) { i in
                let f = FotoDeSerie.allCases[i % 3], d = bytes(f, 2400)
                if d != buenas[i % 3] { candado.lock(); malas.append(f.rawValue); candado.unlock() }
            }
            igual(malas, [], "carrete: las fotos que trae salen iguales dibujadas a la vez")
            let v = Vista(CGSize(width: 900, height: 500), Date(timeIntervalSince1970: 1_810_130_400), conLago: true),
                bosque = v.pinta()?.dataProvider?.data as Data?
            var torcidos = 0
            DispatchQueue.concurrentPerform(iterations: 6) { _ in
                let d = v.pinta()?.dataProvider?.data as Data?; candado.lock(); if d != bosque { torcidos += 1 }; candado.unlock()
            }
            igual([torcidos, bosque == nil ? 1 : 0], [0, 0], "bosque: sale igual dibujado varias veces a la vez")

            // El color
            let im = { (d: Data) in CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithData(d as CFData, nil)!, 0, nil)! }
            for (n, k, grados) in [("rojo", UInt32(0xd02020), 20.0...35.0), ("verde", 0x2fa84a, 140...155), ("azul", 0x2a6fd0, 250...266)] {
                igual(ColorDeFoto.tono(im(foto(k, 0x202020))).map { grados.contains($0.tono) }, true, "carrete: el \(n) de la foto")
            }
            igual(ColorDeFoto.tono(im(foto(0xffffff, 0x303030))) == nil, true, "carrete: una en blanco y negro no tiene color")
            for k in [UInt32(0xffff00), 0x00ffff, 0xff00ff, 0x0000ff, 0x808080, 0xffb0a0, 0x102030, 0x00ff00] {
                let c = ColorDeFoto.legibles(im(foto(k, k)))
                igual(
                    [
                        Pigmento(c.claro).contraste(Pigmento(0xffffff)) >= 4.5, Pigmento(c.oscuro).contraste(Pigmento(0x1b1a1e)) >= 4.5,
                    ], [true, true], "carrete: \(String(format: "%06x", k)) se lee de día y de noche")
            }
            let ida = Pigmento(0x3e9cef).oklch
            igual(Pigmento(l: ida.l, c: ida.c, h: ida.h).hex, 0x3e9cef, "carrete: las cuentas de color, de ida y vuelta")

            // Meter
            let suya = foto(0xd02020, 0x202020), dato = dice(suya)
            igual(dato, ["dónde", "cuándo", "con qué"], "carrete: la de prueba lleva dónde y cuándo se hizo")
            let a = try? Carrete.mete(suya), guardada = FileManager.default.contents(atPath: Carrete.fichero(a?.id ?? "")) ?? Data()
            igual(dice(guardada), [], "carrete: al guardarla, no queda ni dónde, ni cuándo, ni con qué")
            igual(
                dice(FileManager.default.contents(atPath: Carrete.fichero(a?.id ?? "", chica: true)) ?? Data()), [],
                "carrete: ni en la pequeña")
            igual([try? Carrete.mete(suya), a].compactMap { $0?.id }.count, 2, "carrete: dos veces la misma")
            igual(Carrete.fotos().count, 1, "carrete: se queda una")
            igual(a?.forma, 1.5, "carrete: su forma")
            let dePie = try? Carrete.mete(foto(0x2a6fd0, 0x101820, 400, 600, tipo: .png))
            igual((dePie?.forma ?? 0) < 0.7, true, "carrete: una de pie sigue de pie")
            igual(
                [Data("hola".utf8), Data(), Data(suya.prefix(200)), foto(0xffffff, 0, 60, 40)].map { (try? Carrete.mete($0)) == nil },
                [true, true, true, true], "carrete: lo que no es una foto, o es un icono, no entra")

            // El estilo
            let e = Estilo(.carrete, foto: a)
            igual(Estilo(J(v: e.json)), e, "carrete: el estilo se guarda y se lee, con su foto")
            let diaria = Estilo(.carrete, foto: a, cadaDia: true)
            igual([Estilo(J(v: diaria.json)).cadaDia, Estilo(J(v: e.json)).cadaDia], [true, false], "carrete: y si es una cada día")
            igual(Estilo(.papel, foto: a).foto == nil, true, "carrete: en otro mundo no hay foto")
            igual(
                ["../../etc/passwd", "ABCDEF0123456789", "abc", ""].map {
                    FotoSuya(J(v: ["id": $0, "claro": "102030", "oscuro": "ffffff"] as [String: Any])) == nil
                }, [true, true, true, true], "carrete: un nombre raro no abre ningún fichero")
            let l = Carrete.fotos(), hoy = Fechas.lee("2026-12-26 09:00")!
            igual(
                [Carrete.deHoy(l, hoy), Carrete.deHoy(l, Fechas.lee("2026-12-26 23:50")!)].map { $0?.id }.reduce(into: Set<String?>()) {
                    $0.insert($1)
                }.count,
                1, "carrete: todo el día la misma")
            igual(Carrete.deHoy(l, hoy) != Carrete.deHoy(l, Fechas.lee("2026-12-27 00:10")!), true, "carrete: y mañana, otra")

            // Compartir
            let paquete = (try? Carrete.paraCompartir(l)) ?? Data(), otra = NSTemporaryDirectory() + "carrete-\(UUID().uuidString)"
            Carrete.carpeta = otra
            igual((try? Carrete.abreUno(paquete))?.count, 2, "carrete: el de alguien se abre con todas sus fotos")
            igual(Carrete.fotos().map(\.forma).count, 2, "carrete: y se quedan")
            igual(
                [
                    #"{"fotos":["aG9sYQ=="]}"#, #"{"ursacarrete":1,"fotos":["aG9sYQ==", 3]}"#, #"{"ursacarrete":1,"fotos":["aG9sYQ=="]}"#,
                    "{", "[]",
                ].map {
                    (try? Carrete.abreUno(Data($0.utf8))) == nil
                }, [true, true, true, true, true], "carrete: uno que no trae fotos no hace nada")
            let trampa = try? JSONSerialization.data(withJSONObject: [
                "ursacarrete": 1, "fotos": [suya.base64EncodedString()], "id": "../x",
            ])
            let t = (try? Carrete.abreUno(trampa ?? Data()))?.first
            igual(
                dice(FileManager.default.contents(atPath: Carrete.fichero(t?.id ?? "")) ?? Data()), [],
                "carrete: lo ajeno también se limpia")
            Carrete.quita(t?.id ?? "")
            igual(FileManager.default.fileExists(atPath: Carrete.fichero(t?.id ?? "x")), false, "carrete: quitarla borra su copia")
            try? FileManager.default.removeItem(atPath: otra); Carrete.carpeta = sitio
            for i in 0..<Carrete.caben { _ = try? Carrete.mete(foto(UInt32(i * 5000 + 90), 0x101010, 240, 160)) }
            igual(Carrete.fotos().count, Carrete.caben, "carrete: caben \(Carrete.caben), como en uno de verdad")
            igual(FotoDeSerie.allCases.allSatisfy { $0.pinta(300, 200)?.width == 300 }, true, "carrete: sin fotos, las dibujadas")
            CuartoOscuro.yo.otraVez()
            igual(CuartoOscuro.yo.tira(9).count, 9, "carrete: una para cada parte del menú")
        }
    }
#endif

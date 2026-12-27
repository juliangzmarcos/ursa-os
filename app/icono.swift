// icono.swift — dibuja el icono de la app (la Osa Mayor del panel, en grande). Lo usa construir.sh: icono <salida.png> [entero]
// «entero», para el iPhone: hasta los bordes, que las esquinas las redondea él.
import AppKit
let n = 1024,
    r = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
let c = NSGraphicsContext.current!.cgContext
let entero = CommandLine.arguments.contains("entero")
if entero { c.scaleBy(x: 1024 / 824, y: 1024 / 824); c.translateBy(x: -100, y: -100) }
let caja = CGRect(x: 100, y: 100, width: 824, height: 824)
c.addPath(CGPath(roundedRect: caja, cornerWidth: entero ? 0 : 186, cornerHeight: entero ? 0 : 186, transform: nil)); c.clip()
let col = { (a: CGFloat, b: CGFloat, d: CGFloat, o: CGFloat) in CGColor(red: a, green: b, blue: d, alpha: o) }
let g = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [col(0.17, 0.25, 0.60, 1), col(0.04, 0.07, 0.22, 1)] as CFArray, locations: [0, 1])!
c.drawLinearGradient(g, start: CGPoint(x: 100, y: 924), end: CGPoint(x: 924, y: 100), options: [])
let p = [(30, 118), (55, 96), (76, 95), (101, 91), (117, 106), (149, 87), (141, 62)].map {
    CGPoint(x: 100 + CGFloat($0.0) / 180 * 824, y: 924 - CGFloat($0.1) / 180 * 824)
}
c.setStrokeColor(col(1, 1, 1, 0.5)); c.setLineWidth(13); c.setLineJoin(.round); c.setLineCap(.round)
c.addLines(between: p); c.addLine(to: p[3]); c.strokePath()
for (i, q) in p.enumerated() {
    let t: CGFloat = i == 3 ? 17 : 27
    let halo = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [col(0.8, 0.87, 1, 0.55), col(0.8, 0.87, 1, 0)] as CFArray, locations: [0, 1])!
    c.drawRadialGradient(halo, startCenter: q, startRadius: 0, endCenter: q, endRadius: t * 2.8, options: [])
    c.setFillColor(col(1, 1, 1, 1)); c.fillEllipse(in: CGRect(x: q.x - t, y: q.y - t, width: t * 2, height: t * 2))
}
try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

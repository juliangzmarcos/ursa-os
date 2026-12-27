// foto.swift — la tarjeta del día en imagen: para el aviso de buenos días y para Telegram.
//   UrsaOS --tarjeta salida.png                   → la tarjeta de hoy, sin abrir la app
//   UrsaOS --foto salida.png hoy|semana|plazos|uni|repaso|proyectos|avisos|ajustes|barra|buscar|rincon|sala|cuatri|lamina|ficha-bloque|ficha-mesa [--ahora "AAAA-MM-DD HH:MM"] [--test elegir|pregunta|bien|mal|fin] [--oscuro] [--ancho N] [--alto N]   (pruebas)
//   … edificio|mesa|sueltos … --escala N                    → para el vídeo: nítido a cualquier tamaño
import SwiftUI
import UniformTypeIdentifiers

struct TarjetaDelDia: View {
    let dia: Dia, ahora: Date, tiempo: Tiempo?
    var body: some View {
        let evs = dia.conHora(ahora), meta = dia.estudio(ahora).reduce(0) { $0 + $1.minutos }
        VStack(alignment: .leading, spacing: 16) {
            Cabecera(dia: dia, ahora: ahora, tiempo: tiempo)
            VStack(alignment: .leading, spacing: 12) {
                BarraDelDia(eventos: evs, ahora: ahora)
                if evs.isEmpty { Text("Nothing with a time. The day is yours.").foregroundStyle(.secondary) }
                ForEach(evs.prefix(6)) { FilaEvento(e: $0, ahora: ahora) }
            }
            // En Telegram, nunca nada de mente
            let cosas = dia.cosas.filter { !$0.privada }.prefix(4)
            if !cosas.isEmpty {
                Raya()
                ForEach(Array(cosas.enumerated()), id: \.offset) { i, c in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1)").font(.callout.weight(.bold).monospacedDigit()).foregroundStyle(.secondary).frame(width: 16)
                        Text(c.titulo).lineLimit(2)
                    }
                }
            }
            if meta > 0 || !dia.finales.isEmpty {
                Raya()
                HStack {
                    if meta > 0 {
                        Label("\(Fechas.duracion(meta)) of study", systemImage: "book.fill").foregroundStyle(.indigo).fontWeight(
                            .semibold)
                    }
                    Spacer()
                    if let f = dia.finales.min(by: { $0.fecha < $1.fecha }) {
                        Text("\(f.nombre), in \(f.dias) days").foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(18).frame(width: 540).background(Tono.fondo)
    }
}

/// Lo que dibuja cada mundo va en el hilo principal: metido en vistas, que ya van en él.
private struct LaVentana<C: View>: View {
    @ViewBuilder let dentro: () -> C
    var body: some View { Mundos.yo.ventana(AnyView(dentro())) }
}
private struct ElFondo: View {
    let de: Modelo.Seccion
    var body: some View { Mundos.yo.fondo(de) }
}

enum Foto {
    /// Pinta una vista en una ventana que no se ve.
    static func png(_ v: some View, ancho: CGFloat, alto: CGFloat? = nil, oscuro: Bool = false) -> Data? {
        Paletas.paradas = true
        let h = NSHostingView(rootView: v.environment(\.colorScheme, oscuro ? .dark : .light).environment(\.locale, Fechas.es))
        let t = alto.map { CGSize(width: ancho, height: $0) } ?? CGSize(width: ancho, height: h.fittingSize.height)
        let w = NSWindow(
            contentRect: CGRect(origin: CGPoint(x: -20000, y: -20000), size: t), styleMask: [.borderless], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        w.appearance = NSAppearance(named: oscuro ? .darkAqua : .aqua)
        w.contentView = h
        h.frame = CGRect(origin: .zero, size: t)
        h.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(alto == nil ? 0.05 : 0.6))
        let e = 2, (x, y) = (Int(t.width) * e, Int(t.height) * e)
        guard
            let r = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: x, pixelsHigh: y, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        r.size = t
        h.cacheDisplay(in: h.bounds, to: r)
        return r.representation(using: .png, properties: [:])
    }
    /// Una vista en marcha, cuadro a cuadro, en una carpeta: para el GIF de la portada (se juntan con ffmpeg).
    private static func reloj(_ van: Double?) { MainActor.assumeIsolated { RelojAMano.yo.van = van } }
    static func cuadros(
        _ v: some View, _ carpeta: String, ancho: CGFloat, alto: CGFloat, segundos: Double, porSegundo: Double, oscuro: Bool
    ) -> Bool {
        reloj(0)  // antes de que se dibuje nada: si no, el primer cuadro sale con todo ya escrito
        let w = NSWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: ancho, height: alto), styleMask: [.borderless], backing: .buffered,
            defer: false)
        w.isReleasedWhenClosed = false; w.alphaValue = 0; w.ignoresMouseEvents = true
        w.appearance = NSAppearance(named: oscuro ? .darkAqua : .aqua)
        let h = NSHostingView(rootView: v.environment(\.colorScheme, oscuro ? .dark : .light).environment(\.locale, Fechas.es))
        w.contentView = h; h.frame = CGRect(x: 0, y: 0, width: ancho, height: alto); w.orderBack(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        // Si es más alta que la pantalla, el Mac la recorta al enseñarla: se le devuelve su tamaño
        h.frame = CGRect(x: 0, y: 0, width: ancho, height: alto); h.layoutSubtreeIfNeeded()
        // Se guardan aparte y varios a la vez, para no esperar al disco
        let cuantos = Int(segundos * porSegundo), disco = DispatchQueue(label: "cuadros", attributes: .concurrent), grupo = DispatchGroup()
        let hueco = DispatchSemaphore(value: 12), empieza = Date(); defer { reloj(nil) }
        for i in 0..<cuantos {
            reloj(Double(i) / porSegundo); RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            guard let r = h.bitmapImageRepForCachingDisplay(in: h.bounds) else { return false }
            h.cacheDisplay(in: h.bounds, to: r)
            let ruta = URL(fileURLWithPath: carpeta + String(format: "/%03d.png", i))
            hueco.wait()
            disco.async(group: grupo) {
                try? r.representation(using: .png, properties: [:])?.write(to: ruta); hueco.signal()
            }
        }
        print(String(format: "%d cuadros en %.1f s", cuantos, Date().timeIntervalSince(empieza))); grupo.wait()
        return (try? FileManager.default.contentsOfDirectory(atPath: carpeta).count) ?? 0 >= cuantos
    }

    // ---------------------------------------------------------------- el vídeo de presentación
    /// Una vista a cualquier tamaño y nítida: se dibuja ya ampliada, sin ventana, en vez de estirar una foto. `trozo`, en puntos y desde arriba a la
    /// izquierda. Lo que no pinta nadie queda transparente.
    @MainActor static func nitida(_ v: some View, _ t: CGSize, trozo: CGRect, escala: Double, sobre: CGImage? = nil) -> CGImage? {
        let w = Int((trozo.width * escala).rounded()), h = Int((trozo.height * escala).rounded())
        guard let s = CGColorSpace(name: CGColorSpace.sRGB),
            let c = CGContext(
                data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: s,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        c.interpolationQuality = .high
        if let sobre { c.draw(sobre, in: CGRect(x: 0, y: 0, width: w, height: h)) }
        c.scaleBy(x: escala, y: escala); c.translateBy(x: -trozo.minX, y: trozo.maxY - t.height)
        let r = ImageRenderer(content: v.frame(width: t.width, height: t.height)); r.scale = escala
        r.render(rasterizationScale: escala) { _, pinta in pinta(c) }
        return c.makeImage()
    }
    static func reducida(_ i: CGImage?, _ w: Int, _ h: Int) -> CGImage? {
        i.flatMap { i in
            CGImage.pintada(CGSize(width: w, height: h), escala: 1) {
                $0.interpolationQuality = .high; $0.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
        }
    }
    /// En JPG o en PNG, según acabe.
    @discardableResult static func guarda(_ i: CGImage?, _ ruta: String) -> Bool {
        let u = URL(fileURLWithPath: ruta), q = [kCGImageDestinationLossyCompressionQuality: 0.93] as CFDictionary
        try? FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let i,
            let d = CGImageDestinationCreateWithURL(
                u as CFURL, (ruta.hasSuffix(".jpg") ? UTType.jpeg : .png).identifier as CFString, 1, nil)
        else { return false }
        CGImageDestinationAddImage(d, i, q); return CGImageDestinationFinalize(d)
    }
    /// Una toma: `--cuadros` segundos a `--por-segundo`, o una sola imagen. El reloj va a mano y empieza en `--empieza`: siempre sale igual. Lo de antes de
    /// `--desde` se dibuja en pequeño y no se guarda, para que quien iba andando llegue andando.
    @MainActor private static func toma(_ que: String, _ sale: String, _ m: Modelo, _ a: [String], _ vestida: (AnyView) -> AnyView) -> Bool
    {
        let op = { (k: String) -> String? in a.firstIndex(of: k).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil } },
            n = { (k: String, si: Double) in op(k).flatMap(Double.init) ?? si }
        let t = CGSize(width: n("--ancho", 1100), height: n("--alto", 900)), e = n("--escala", 2), fps = n("--por-segundo", 30),
            r = RelojAMano.yo
        let caja = { (s: String) -> CGRect? in
            let z = s.split(separator: ",").compactMap { Double($0) }
            return z.count == 4 ? CGRect(x: z[0], y: z[1], width: z[2], height: z[3]) : nil
        }
        let trozo = op("--trozo").flatMap(caja) ?? CGRect(origin: .zero, size: t)
        Paletas.paradas = true; r.van = 0; r.empieza = Date(timeIntervalSinceReferenceDate: n("--empieza", 0))
        r.pausa = n("--pausa", 1.2); r.tecleo = n("--tecleo", 0.075); defer { r.van = nil }
        let torre = que == "edificio" ? TorreDelVideo(m, t, guion: op("--escribe") ?? "", dormida: a.contains("--apagado")) : nil
        // Lo que no se mueve, una vez; y lo demás, encima en cada cuadro
        let barra = a.contains("--barra"),
            quieto =
                barra
                ? nil
                : torre.flatMap { nitida(vestida(AnyView($0.quieta(conCielo: !a.contains("--sin-cielo")))), t, trozo: trozo, escala: e) }
        let antes = Int((n("--desde", 0) * fps).rounded()), cuantos = op("--cuadros") == nil ? 1 : Int((n("--cuadros", 1) * fps).rounded())
        let sale1 = m.ahora, hasta = op("--hasta").flatMap(Fechas.lee), grupo = DispatchGroup(), hueco = DispatchSemaphore(value: 10)
        let disco = DispatchQueue(label: "toma", attributes: .concurrent), empieza = Date(); var bien = true
        for i in 0..<(antes + cuantos) {
            r.van = Double(i) / fps
            let j = i - antes, u = cuantos > 1 ? Double(max(0, j)) / Double(cuantos - 1) : 0
            if let hasta { m.ahora = sale1.addingTimeInterval((hasta.timeIntervalSince(sale1) * u / 60).rounded(.down) * 60) }
            r.cae = n("--atardece", 0) * u * u * (3 - 2 * u)
            autoreleasepool {
                let v = vestida(torre.map { barra ? AnyView($0.barra) : AnyView($0.viva) } ?? Mundos.yo.deLejos(m.deLejos(m.ahora)))
                if j < 0 { _ = nitida(v, t, trozo: trozo, escala: 0.05); return }
                guard let im = nitida(v, t, trozo: trozo, escala: e, sobre: quieto) else { bien = false; return }
                let ruta = cuantos == 1 ? sale : sale + String(format: "/%03d.", j) + (op("--en") ?? "png"), k = n("--reduce", 1)
                hueco.wait()
                disco.async(group: grupo) {
                    guarda(k == 1 ? im : reducida(im, Int(Double(im.width) / k), Int(Double(im.height) / k)), ruta); hueco.signal()
                }
            }
        }
        grupo.wait(); m.ahora = sale1
        if let f = op("--medidas"), let torre {
            let q = (op("--trozos") ?? "").split(separator: " ").map { $0.split(separator: "=").map(String.init) }.filter { $0.count == 2 }
            let j = torre.medidas(q.compactMap { p in caja(p[1]).map { (p[0], $0) } }, n("--escala-de", 2))
            bien = (try? j.write(to: URL(fileURLWithPath: f), atomically: true, encoding: .utf8)) != nil && bien
        }
        print(String(format: "%d en %.1f s", cuantos, Date().timeIntervalSince(empieza))); return bien
    }
    /// Lo que sale suelto, sin nada alrededor: los paisajes del Carrete, la foto del Periódico y dos osos.
    @MainActor private static func sueltos(_ sale: String, _ m: Modelo, _ vestida: (AnyView) -> AnyView) -> Bool {
        var l = zip(1..., [FotoDeSerie.atardecer, .cumbre, .luces]).map { ("carrete/\($0).jpg", $1.pinta(2160, 1620)) }
        // El Carrete solo trae tres: el cuarto es el lago del Bosque a última hora
        l.append(("carrete/4.jpg", Paisaje(ancho: 1440, alto: 1080, epoca: .verano, luz: .tarde, escala: 1.5).pinta()))
        m.estilo = Estilo(.periodico, "Red"); let t = CGSize(width: 640, height: 352)
        let foto = FotoDeTrama(clave: "suelta", paso: 3.7) {
            EscenaDeSala(sala: .biblioteca, quien: "biblioteca", noche: false, ahora: m.ahora)
        }
        l.append(
            (
                "periodico/foto.png",
                nitida(vestida(AnyView(foto.background(Tono.fondo))), t, trozo: CGRect(origin: .zero, size: t), escala: 3)
            ))
        m.estilo = Estilo(.ciudad, "Light bulb")
        for (n, quien) in [("organizador", "recepcion"), ("deporte", "gimnasio")] {
            for (que, g) in [("saluda", Gesto.saluda), ("duerme", .duerme)] {
                let o = Canvas { c, _ in
                    c.scaleBy(x: 2, y: 2)
                    OsoEntero.dibuja(c, quien, Rutina.Sitio(p: CGPoint(x: 37, y: 69), gesto: g, hacia: 0, lleva: 1), t: 1.1)
                }.environment(\.colorScheme, .dark)
                let t = CGSize(width: 150, height: 150)
                l.append(("osos/\(n)-\(que).png", nitida(vestida(AnyView(o)), t, trozo: CGRect(origin: .zero, size: t), escala: 8)))
            }
        }
        return l.map { guarda($1, sale + "/" + $0) }.allSatisfy { $0 }
    }

    /// Para las pruebas (URSA_APP_FOTO=carpeta): la ventana, el icono de la barra y lo que sale al pulsarlo, de la app de verdad.
    /// Apunta también cuánto tarda en salir, y cierra la ventana para ver que la app sigue.
    static func deLaVentana(_ carpeta: String) {
        let en = { (s: Double, f: @escaping () -> Void) in DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: f) }
        func foto(_ v: NSView?, _ n: String) {
            guard let v, let b = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { print("sin \(n)"); return }
            v.cacheDisplay(in: v.bounds, to: b)
            try? b.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: carpeta + "/\(n).png"))
        }
        func boton(_ v: NSView?) -> NSStatusBarButton? { v as? NSStatusBarButton ?? v?.subviews.lazy.compactMap(boton).first }
        // El paseo: lo que se pone encima de la ventana, y el buscador suelto. Luego se cierra sola
        if ProcessInfo.processInfo.environment["URSA_APP_PASEO"] != nil {
            let m = UrsaOSApp.modelo, v = { NSApp.windows.first { $0.isVisible && $0.title == "UrsaOS" }?.contentView?.superview }
            en(2.5) {
                foto(v(), "1-ventana"); m.abrirRincon()
            }
            en(4) {
                foto(v(), "2-rincon"); m.empezarReloj("Chemistry · 1", 50, objetivo: "lo que sea")
            }
            en(5.5) {
                foto(v(), "3-estudio"); m.pararReloj(); m.rincon = false; m.seccion = .uni; Task { await m.mirarCuatri() }
            }
            en(13) {
                m.verCuatri = true; print("cuatri: \(m.cuatri?.min ?? 0) min")
            }
            en(15.5) {
                foto(v(), "4-cuatri"); m.verCuatri = false; Paleta.suya?.alternar()
            }
            en(17) {
                let p = NSApp.windows.first { $0.isVisible && $0 is NSPanel && $0.frame.width == 760 };
                print("buscador suelto: \(p.map { "\($0.frame)" } ?? "no sale")"); foto(p?.contentView, "5-buscador");
                Paleta.suya?.alternar()
            }
            en(18) {
                print("cerrado: \(Paleta.suya?.aLaVista == false) · CPU de sobra"); fflush(stdout); NSApp.terminate(nil)
            }
            return
        }
        en(3) {
            let v = NSApp.windows.first { $0.isVisible && $0.title == "UrsaOS" }
            foto(v?.contentView?.superview, "ventana")
            let icono = NSApp.windows.lazy.compactMap { boton($0.contentView) }.first
            foto(icono, "icono")
            let t = Date()
            icono?.performClick(nil)
            print("al pulsar el icono: \(Int(Date().timeIntervalSince(t) * 1000)) ms")
            // Con la app detrás, la ventanita se abre y se cierra: se mira enseguida
            var vista = false
            for i in 1...12 {
                en(Double(i) * 0.05) {
                    guard !vista, let w = NSApp.windows.first(where: { $0 !== v && boton($0.contentView) == nil && $0.frame.height > 200 })
                    else { return }
                    vista = true
                    print(
                        "sale a los \(Int(Date().timeIntervalSince(t) * 1000)) ms: \(type(of: w)) \(Int(w.frame.width))×\(Int(w.frame.height)), a la vista: \(w.isVisible)"
                    )
                    foto(w.contentView, "mini")
                }
            }
            en(0.9) {
                if !vista { print("no ha salido la ventanita") }
                v?.close()
                en(0.6) {
                    let hay = { NSApp.windows.contains { $0.isVisible && $0.title == "UrsaOS" } }
                    print("ventana cerrada (\(!hay())); la app sigue")
                    UrsaOSApp.avisador.abrirVentana?()
                    en(0.6) {
                        print("y se vuelve a abrir: \(hay())"); fflush(stdout)
                    }
                }
            }
        }
    }
    static func delDia(_ d: Dia, _ t: Date, _ w: Tiempo?) -> Data? { png(TarjetaDelDia(dia: d, ahora: t, tiempo: w), ancho: 540) }

    /// Desde la Terminal o una tarea. Devuelve el código de salida.
    static func desdeLaTerminal(_ a: [String]) -> Int32 {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let op = { (k: String) -> String? in a.firstIndex(of: k).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil } }
        let m = Modelo(ahora: op("--ahora").flatMap(Fechas.lee) ?? Date())
        m.leer()
        MainActor.assumeIsolated { m.grupo.cargar() }
        guard m.hayDatos else { FileHandle.standardError.write(Data("sin datos del panel\n".utf8)); return 1 }
        m.cupo = Cupo(
            J(v: [
                "hay": true, "titulo": "You have 62 % of Claude left", "queda": 0.62,
                "cuando": Fechas.iso(m.ahora) + " " + Fechas.hora2(m.ahora),
                "detalle":
                    "It renews at \(Fechas.hora(m.ahora.addingTimeInterval(9600))). For the week, 71 %, until Sunday at 23:00.",
            ]))
        var datos: Data?, salida = ""
        if let r = op("--tarjeta") {
            // Los datos de otro día no se mandan como si fueran de hoy
            guard let g = m.dia.generado, Fechas.cal.isDate(g, inSameDayAs: m.ahora) || op("--ahora") != nil else {
                FileHandle.standardError.write(Data("los datos son de otro día\n".utf8)); return 1
            }
            var w: Tiempo?, listo = m.deViaje || op("--ahora") != nil
            if !listo {
                Task {
                    w = await Tiempo.suyo(); listo = true
                }
            }
            let tope = Date().addingTimeInterval(8)
            while !listo && Date() < tope { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
            salida = r; datos = delDia(m.dia, m.ahora, w)
        } else if let r = op("--foto"), let i = a.firstIndex(of: "--foto") {
            let que = a.indices.contains(i + 2) ? a[i + 2] : "hoy", av = Avisador()
            if let e = op("--estilo").flatMap(Estilo.Tema.init) ?? (op("--tinte") != nil ? .bosque : nil) {
                m.estilo = Estilo(e, op("--tinte") ?? "")
                // En Carrete, --tinte 0 es la primera de las fotos que haya en su carpeta
                MainActor.assumeIsolated {
                    if let f = op("--mete") {  // y con --mete, antes se meten esas
                        for x in f.split(separator: "|") { _ = try? Carrete.mete(Data(contentsOf: URL(fileURLWithPath: String(x)))) }
                        CuartoOscuro.yo.otraVez()
                    }
                    let l = CuartoOscuro.yo.fotos
                    if e == .carrete, let n = op("--tinte").flatMap(Int.init), l.indices.contains(n) { m.estilo = Estilo(e, foto: l[n]) }
                }
            }
            let oscuro = m.estilo.aOscuras(m.ahora) ?? a.contains("--oscuro")
            MainActor.assumeIsolated { Lienzo.alMomento = true }
            m.tiempo = Tiempo(simbolo: "cloud.sun.fill", texto: "Some clouds", min: 3, max: 12, mirado: m.ahora)
            m.verLejos = a.contains("--todo")
            MainActor.assumeIsolated { Panel.enFotos = op("--panel") }
            if a.contains("--discreto") { m.discreto = true; m.dia = m.dia.paraEnsenar; m.avisos = [] }
            UserDefaults.standard.register(defaults: ["caminoEntero": a.contains("--todo")])
            m.seccion = Modelo.Seccion.allCases.first { "\($0)" == que } ?? (que == "duda" ? .uni : .hoy)
            if que == "sin-dia" { m.hayDatos = false }  // los primeros segundos, antes de que el panel saque nada
            m.asignatura = op("--asignatura"); m.mazo = nil
            if a.contains("--pide") { av.permiso = .sinPedir }
            MainActor.assumeIsolated { VersionNueva.yo.hay = a.contains("--version-nueva") }
            // La conversación de verdad es suya: en las fotos, una de ejemplo
            m.charla = []; m.cambios = [:]
            if let q = op("--pregunta") {
                if let r = op("--respuesta") { m.suelto = Mensaje(cuando: m.ahora, el: q, yo: r) } else { m.pensando = q }
            }
            if a.contains("--charla") {
                let c = { (id: String, que: String, estado: String, texto: String, aviso: String) in
                    Cambio(J(v: ["id": id, "que": que, "estado": estado, "texto": texto, "aviso": aviso]))
                }
                // El sábado y el lunes que vienen, sea cuando sea
                let el = { (n: Int) in
                    let d = Fechas.cal.nextDate(after: m.ahora, matching: DateComponents(weekday: n), matchingPolicy: .nextTime)!
                    return "\(Fechas.diaSemana(d).prefix(3)) \(Fechas.cal.component(.day, from: d))"
                }
                m.cambios = [
                    "1": c("1", "mover", "hecho", "Optics, block 2: today, 16:00–17:15 → today, 17:00–18:15", ""),
                    "2": c("2", "crear", "propuesto", "Climbing wall: \(el(7)), 18:00–19:30", "You have Thermodynamics at that time (17:30)."),
                    "3": c("3", "recordar", "propuesto", "Grab my ID card: \(el(2)), 8:30", ""),
                ]
                let hace = { (h: Double) in m.ahora.addingTimeInterval(-h * 3600) }
                m.charla = [
                    Mensaje(
                        cuando: hace(26), el: "what do I have on Saturday?",
                        yo: "Two stretches of Thermodynamics:\n- 11:00–13:00 · cycles\n- 17:30–19:30 · problems\n\nThe rest is free 😊"),
                    Mensaje(
                        cuando: hace(0.3), el: "move this afternoon’s Optics to five",
                        yo: "I can move it to 17:00. You’d finish at 18:15, right before climbing ✨", cambios: ["1"]),
                    Mensaje(
                        cuando: hace(0.1), el: "put the climbing wall on Saturday and remind me to grab my ID card on Monday",
                        yo: "The climbing wall would go at 18:00, although it overlaps with Thermodynamics. And the ID card, before you leave home.",
                        cambios: ["2", "3"]),
                ]
            }
            if let j = op("--clases").flatMap({ FileManager.default.contents(atPath: $0) }).flatMap({
                try? JSONSerialization.jsonObject(with: $0)
            }).map({ J(v: $0) }) {
                m.clases = ClaseHecha.de(j); m.avisoClases = j["aviso"].s
            }
            if let j = op("--mesas").flatMap({ FileManager.default.contents(atPath: $0) }).flatMap({
                try? JSONSerialization.jsonObject(with: $0)
            }).map({ J(v: $0) }) {
                m.mesas = j["mesas"].l.map(Mesa.init); m.hechoHoy = j["hoy"].l.map(Hecho.init)
            }
            if let q = op("--test") {
                m.examen.quieto = true  // elegir · pregunta · bien · mal · fin
                m.examen.lista = [
                    Examinable(J(v: ["asig": "a", "nombre": "Optics", "dias": 9, "hay": 3] as [String: Any])),
                    Examinable(J(v: ["asig": "b", "nombre": "Thermodynamics", "dias": 14, "hay": 3] as [String: Any])),
                    Examinable(J(v: ["asig": "c", "nombre": "Lab", "dias": 20, "espera": true] as [String: Any])),
                ]
                if q == "fin" { m.examen.fin = "2 of 3 knowing why. The one you missed comes back another day, no rush 💛" }
                if ["pregunta", "bien", "mal"].contains(q) {
                    m.examen.pregunta = Pregunta(
                        J(
                            v: [
                                "id": "x", "nombre": "Lab", "n": 2, "de": 3, "repaso": q == "mal",
                                "enunciado": "What does this program print?",
                                "codigo": "light = 8\nwhile light > 1:\n    light = light // 2\n    print(light, end=\" \")",
                                "opciones": ["8 4 2 1", "Nothing: it never enters", "4 2", "4 2 1"],
                            ] as [String: Any]))
                    if q != "pregunta" {
                        m.examen.correccion = Correccion(
                            J(
                                v: [
                                    "acierto": q == "bien", "buena": 3,
                                    "porque":
                                        "It divides first and prints after, so the 8 never shows. With light = 2 it still enters, prints 1 and stops there.",
                                    "donde": "Lab 2 · § 3 Repeat while it’s true",
                                ] as [String: Any]), elegida: q == "bien" ? 3 : 0)
                    }
                }
            }
            if a.contains("--reloj") {
                m.reloj = Reloj(
                    fase: .estudio, inicio: m.ahora.addingTimeInterval(a.contains("--recien") ? -40 : -1080), minutos: 50,
                    que: "Chemistry, block 1", conClaude: 0)
            }
            m.cuatri = op("--cuatri").flatMap { FileManager.default.contents(atPath: $0) }.flatMap {
                try? JSONSerialization.jsonObject(with: $0)
            }.flatMap { Cuatri(J(v: $0)) }
            if que == "sala" || a.contains("--en-examen"),
                let s = m.dia.camino.simulacros.first(where: { $0.asig == op("--asig") ?? $0.asig }), let q = op("--fase"), q != "preparar"
            {  // examen · corregir
                m.enExamen = Examinandose(
                    id: s.id, asig: s.asig, nombre: s.nombre, inicio: m.ahora.addingTimeInterval(-60 * Double(op("--lleva") ?? "47")!),
                    minutos: s.minutos, fin: q == "corregir" ? m.ahora : nil)
                UserDefaults.standard.register(defaults: ["salaEnPapel": !a.contains("--en-pantalla")])
            }
            if que == "rincon" || que == "mesa", let q = op("--fase") {  // preparar · estudio · descanso · hoja
                let b = m.dia.camino.siguiente(m.ahora),
                    nombre = m.dia.camino.asignaturas.first { $0.id == b?.asig }?.nombre ?? "Chemistry"
                let r = Reloj(
                    fase: q == "descanso" ? .descanso : .estudio,
                    inicio: m.ahora.addingTimeInterval(q == "descanso" ? -200 : a.contains("--recien") ? -40 : -1080),
                    minutos: op("--minutos").flatMap(Int.init) ?? (q == "descanso" ? 10 : 50), que: "\(nombre) · \(b?.n ?? 1)",
                    conClaude: 0, asig: op("--asig") ?? b?.asig,
                    bloque: b?.id, objetivo: op("--objetivo") ?? "how a diffraction grating separates colours")
                m.reloj = q == "estudio" || q == "descanso" ? r : nil
                if q == "hoja" { m.hoja = Hoja(r) }
                UserDefaults.standard.register(defaults: ["sonido": op("--sonido") ?? ""])
            }
            if que == "nuevo" || que == "mundos" { m.ventanita = que == "nuevo" ? .nuevo : .mundos }
            let dado = op("--datos").flatMap { FileManager.default.contents(atPath: $0) }.flatMap {
                try? JSONSerialization.jsonObject(with: $0)
            }.map { J(v: $0) }
            if op("--escala") != nil || que == "sueltos" {
                return MainActor.assumeIsolated {
                    let v = { (v: AnyView) in
                        AnyView(
                            v.environment(m).environment(av).modifier(ConLetra(f: m.estilo.tema.ficha)).tint(Tono.acento)
                                .environment(\.colorScheme, oscuro ? .dark : .light).environment(\.locale, Fechas.es))
                    }
                    return (que == "sueltos" ? sueltos(r, m, v) : toma(que, r, m, a, v)) ? 0 : 1
                }
            }
            let v = Group {
                if que == "widgets" {
                    TodosLosWidgets()
                } else if que == "ajustes" {
                    Ajustes().environment(
                        MainActor.assumeIsolated {  // con --datos, lo que contaría motor.py --piezas
                            Motor(
                                hay: op("--datos").flatMap { FileManager.default.contents(atPath: $0) }.flatMap {
                                    try? JSONDecoder().decode(LoDeDentro.self, from: $0)
                                } ?? LoDeDentro())
                        })
                } else if que == "estilos" {
                    ScrollView { ElegirEstilo().padding(20) }  // como en Ajustes: suelto, la ventana crece y la foto sale movida
                } else if que == "barra" {
                    MiniVista()
                } else if que == "nuevo" || que == "mundos" {  // «mundos», como lo ve quien llega
                    LaVentana { Pantalla() }.overlay { QueHayDeNuevo(primera: que == "mundos") {} }
                } else if que == "revision" {
                    VistaRevision {}
                } else if que == "mesa" {
                    ModoMesa()
                } else if que == "rincon" {
                    Rincon()
                } else if que == "sala", let s = m.dia.camino.simulacros.first(where: { $0.asig == op("--asig") ?? $0.asig }) {
                    SalaDeExamen(s: s)
                } else if que == "cielo", let j = dado {
                    VistaCielo(dado: Cielo(j))
                } else if que == "cierre", let c = dado.flatMap(LoDelCierre.init) {
                    VistaCierre(dado: c)
                } else if que == "hojas", let j = dado, let a = m.dia.asignaturas.first(where: { $0.id == j["asig"].s }) {
                    VistaHojas(a: a, dado: j)
                } else if que == "duda", let j = dado {
                    LaVentana {
                        VistaDuda(
                            texto: j["q"].s, desde: nil, hallado: Encontrados(j),
                            hoja: j["hoja"]["ruta"].s.isEmpty ? nil : Pasaje(j["hoja"]), tambien: j["mas"].l.map(\.s))
                    }
                } else if que == "cuatri", let c = m.cuatri {
                    CuatriEnGrande(c: c)
                } else if que == "ficha-bloque", let b = m.dia.camino.siguiente(m.ahora) {
                    FichaRato(b: b, color: .blue) {}.background(Tono.carta)
                } else if que == "ficha-mesa", let x = m.mesas.first(where: { $0.nombre == op("--mesa") }) {
                    FichaMesa(mesa: x, cuando: "yesterday").background(Tono.carta)
                } else if que == "edificio" {
                    SoloElEdificio(guion: op("--escribe") ?? "", alto: Double(op("--alto") ?? "") ?? 640)
                } else if que == "oficina", let t = op("--escribe") {
                    VistaOficina(guion: t)
                } else if que == "buscar" {
                    Buscador(fuera: a.contains("--fuera"), texto: op("--escribe") ?? "")
                } else if a.contains("--movil") || a.contains("--sin-menu") {
                    Pantalla().background { ElFondo(de: m.seccion) }
                } else {  // la ventana entera, con su menú
                    LaVentana { PantallaConAviso() }
                }
            }.environment(m).environment(av).environment(\.movil, a.contains("--movil")).modifier(ConLetra(f: m.estilo.tema.ficha))
                .tint(Tono.acento).background(Tono.fondo)
            salida = r
            if let n = op("--cuadros").flatMap(Double.init) {
                if let p = op("--pausa").flatMap(Double.init) { MainActor.assumeIsolated { RelojAMano.yo.pausa = p } }
                return cuadros(
                    v, r, ancho: CGFloat(Double(op("--ancho") ?? "") ?? 980), alto: CGFloat(Double(op("--alto") ?? "") ?? 640), segundos: n,
                    porSegundo: op("--por-segundo").flatMap(Double.init) ?? 12, oscuro: oscuro) ? 0 : 1
            }
            if que == "lamina", let c = m.cuatri {
                datos = LaminaDelCuatri.png(c)
            }  // la que se guarda
            else {
                datos = png(
                    v, ancho: CGFloat(Double(op("--ancho") ?? "") ?? 820), alto: CGFloat(Double(op("--alto") ?? "") ?? 760),
                    oscuro: oscuro)
            }
        }
        guard let datos, (try? datos.write(to: URL(fileURLWithPath: salida))) != nil else {
            FileHandle.standardError.write(Data("no se ha podido guardar la imagen\n".utf8)); return 1
        }
        return 0
    }
}

/// Los widgets juntos y en rejilla, como en un escritorio, para verlos sin ponerlos. Mide 1304 × 576.
private struct TodosLosWidgets: View {
    @Environment(Modelo.self) var m
    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 18) {
                    dia(.grande); finales(.grande)
                    VStack(spacing: 18) {
                        dia(.medio); finales(.medio)
                    }
                }
                HStack(spacing: 18) {
                    dia(.chico); finales(.chico); estudio(.chico); estudio(.medio); estudio(.chico, papel: 50)
                }
            }
            // Los de la pantalla de bloqueo del iPhone
            VStack(spacing: 22) {
                ForEach([Talla.tira, .redondo, .linea], id: \.self) { t in
                    WidgetDia(dia: m.dia, ahora: m.ahora, papel: m.papelHoy, talla: t).frame(width: 146, height: t == .linea ? 20 : 66)
                    WidgetFinales(dia: m.dia, ahora: m.ahora, talla: t).frame(width: 146, height: t == .linea ? 20 : 66)
                }
            }
            .frame(width: 164, height: 528).background(Color(0x25303c, 0x25303c), in: .rect(cornerRadius: 24)).foregroundStyle(.white)
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(0x9fb4c8, 0x26303a))
    }
    private func dia(_ t: Talla) -> some View { WidgetDia(dia: m.dia, ahora: m.ahora, papel: m.papelHoy, talla: t).modifier(Hoja2(t)) }
    private func finales(_ t: Talla) -> some View { WidgetFinales(dia: m.dia, ahora: m.ahora, talla: t).modifier(Hoja2(t)) }
    private func estudio(_ t: Talla, papel: Int = 0) -> some View {
        let p = max(papel, m.enPapel)
        return WidgetEstudio(dia: m.dia, ahora: m.ahora, papel: p > 0 ? [Fechas.iso(m.ahora): p] : [:], talla: t).modifier(Hoja2(t))
    }
}
private struct Hoja2: ViewModifier {
    let t: Talla
    init(_ t: Talla) { self.t = t }
    func body(content: Content) -> some View {
        content.frame(width: t == .chico ? 164 : 346, height: t == .grande ? 346 : 164).background(Tono.carta).clipShape(
            .rect(cornerRadius: 24))
    }
}

/// La torre sola, sin la página que la rodea: para el vídeo de presentación.
private struct SoloElEdificio: View {
    @Environment(Modelo.self) var m
    let guion: String, alto: Double
    var body: some View {
        let t = RelojAMano.yo.van == nil ? guion : RelojAMano.yo.escrito(guion), toca = t.count < 3 ? nil : Mesa.para(t, m.mesas)
        Edificio(mesas: m.mesas, toca: toca, escribe: t.count >= 3, alto: alto) { _ in
            EmptyView()
        } deNoticias: {
            EmptyView()
        }
    }
}

/// El edificio para el vídeo: el de la app, sin esquinas ni borde y llevado por el reloj a mano. Nadie sale de paseo y el ascensor espera en la planta de
/// quien te lleva. `dormida`: el final, todo a oscuras y cada uno en su cama.
@MainActor private struct TorreDelVideo {
    private typealias Suyo = Edificio<EmptyView, EmptyView>
    let m: Modelo, torre: Torre, k: Double, ancho: Double, mesas: [Mesa], cuartos: [Cuarto], guion: String, dormida: Bool, vida = Vida()
    let noche: Bool, nieve: Bool, navidad: Bool

    init(_ m: Modelo, _ t: CGSize, guion: String, dormida: Bool) {
        let (torre, k) = TamanoDelEdificio.medidas(m.mesas.count, ancho: t.width, alto: t.height), q = Suyo.cuartos(torre, m.mesas, m.ahora)
        self.m = m; self.torre = torre; self.k = k; ancho = t.width; self.guion = guion; self.dormida = dormida
        noche = Estilo.noche(m.ahora) || Estilo.yo.tema == .ciudad; navidad = Fechas.navidad(m.ahora)
        nieve = [12, 1, 2].contains(Fechas.cal.component(.month, from: m.ahora))
        let nadie = { (x: Mesa) in x.estado == .vacia || x.estado == .privada }
        // Sin fecha, llevan mucho sin nada: duermen
        mesas =
            !dormida
            ? m.mesas
            : m.mesas.map {
                nadie($0) ? $0 : Mesa(J(v: ["nombre": $0.nombre, "sala": $0.sala.rawValue, "disfraz": $0.disfraz, "estado": "libre"]))
            }
        cuartos =
            !dormida
            ? q
            : q.map { x in
                let viva = x.luz == .trabaja || x.luz == .espera
                return Cuarto(
                    id: x.id, sala: x.sala, nombre: x.nombre, dice: viva ? "Today" : x.dice, luz: viva || x.luz == .libre ? .duerme : x.luz)
            }
    }
    func quieta(conCielo: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            if conCielo {
                Horizonte(
                    noche: noche ? 1 : 0, nieve: nieve, luna: (Luna.fase(m.ahora) * 30).rounded() / 30, lunaEn: Suyo.luna(ancho), alto: 0.66
                )
            }
            Fachada(
                torre: torre, cuartos: cuartos, noche: noche, nieve: nieve, navidad: navidad, noticias: m.dia.noticias.count,
                cuenta: Suyo.cuenta(m.dia), nombre: "URSA MAJOR BUILDING", ahora: m.ahora, k: k, cerrado: dormida)
        }
    }
    /// A quién le toca con lo que hay escrito, y desde qué segundo se sabe.
    private var toca: Mesa? { let t = RelojAMano.yo.escrito(guion); return t.count < 3 ? nil : Mesa.para(t, mesas) }
    private var sabe: Double? {
        (3...max(3, guion.count)).first { Mesa.para(String(guion.prefix($0)), mesas) != nil }.map {
            RelojAMano.yo.pausa + Double($0) * RelojAMano.yo.tecleo
        }
    }
    private var ya: Double { (RelojAMano.yo.hora ?? m.ahora).timeIntervalSinceReferenceDate }
    private var instante: Instante {
        Instante(
            torre: torre, cuartos: cuartos, mesas: cuartos.indices.map { $0 < mesas.count ? mesas[$0] : nil }, toca: toca,
            escribe: RelojAMano.yo.escrito(guion).count >= 3, noche: noche, nieve: nieve, navidad: navidad,
            noticias: !m.dia.noticias.isEmpty && !dormida,
            ahora: m.ahora, vida: vida, quieto: false, k: k, espera: Double(torre.habitaciones[dormida ? 2 : 0].planta), cerrado: dormida)
    }
    /// Lo que se mueve y, encima, lo que en la app ponen los botones: a oscuras quien no toca y con el borde encendido quien sí.
    var viva: some View {
        let i = instante, van = RelojAMano.yo.van ?? 0, ya = ya, toca = toca, desde = toca == nil ? nil : sabe
        let va = { (dura: Double) in desde.map { UnitCurve.easeOut.value(at: min(1, max(0, (van - $0) / dura))) } ?? 0 }
        return Canvas { c, _ in
            var d = c; d.scaleBy(x: k, y: k); i.dibuja(d, ya)
            let forma = { (q: [CGPoint]) in Poligono(q: q.map { CGPoint(x: $0.x * k, y: $0.y * k) }).path(in: .zero) }
            for (n, x) in mesas.enumerated() where x != toca { c.fill(forma(torre.hueco(n)), with: .color(.black.opacity(0.42 * va(0.2)))) }
            if let n = mesas.firstIndex(where: { $0 == toca }) {
                c.stroke(
                    forma(torre.hueco(n)), with: .color(Tono.acento.opacity(va(0.15))), style: StrokeStyle(lineWidth: 3.5, lineJoin: .round)
                )
            }
            if dormida { for n in cuartos.indices { c.fill(forma(torre.hueco(n)), with: .color(Materiales.c(0x0a1024, 0.55))) } }
        }
    }
    /// La barra de la oficina con lo que va escrito, aparte: sin ventana no hay campo de verdad.
    var barra: some View {
        let t = RelojAMano.yo.escrito(guion), van = RelojAMano.yo.van ?? 0, toca = toca
        return HStack(spacing: 10) {
            Mundos.yo.escribir(
                AnyView(
                    HStack(spacing: 1) {
                        if !t.isEmpty { Text(t) }
                        Rectangle().fill(Tono.acento).frame(width: 1.6, height: 17).opacity(
                            van.truncatingRemainder(dividingBy: 1) < 0.6 || !t.isEmpty && t != guion ? 1 : 0)
                        if t.isEmpty {
                            Text("What do you need? Write it and the organizer takes you to the right bear").foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }.lineLimit(1)), simbolo: toca == nil ? "bubble.left" : "arrow.turn.down.right", activo: true, compacta: false)
            if !t.isEmpty {
                Button("Take it to \(toca?.letrero ?? "Organizer") ›") {}.buttonStyle(BotonPanel(fuerte: true)).fixedSize()
            }
        }
    }
    /// Dónde cae cada cosa, en píxeles de la imagen entera (`e` por punto). Las esquinas: abajo a la izquierda, abajo a la derecha, arriba a la derecha y
    /// arriba a la izquierda.
    func medidas(_ trozos: [(String, CGRect)], _ e: Double) -> String {
        let f = k * e, n = { (x: Double) in String(format: "%.1f", x) }, q = { (p: CGPoint) in "[\(n(p.x * f)), \(n(p.y * f))]" }
        let esquinas = { (l: [CGPoint]) in "[" + l.map(q).joined(separator: ", ") + "]" }
        let caja = { (r: CGRect) in
            "{\"x\": \(n(r.minX * e)), \"y\": \(n(r.minY * e)), \"w\": \(n(r.width * e)), \"h\": \(n(r.height * e))}"
        }
        let nombre = { (i: Int) in "\"\(cuartos[i].nombre.lowercased())\"" }
        var l = [
            "\"unidad\": \"píxeles de ancha; las esquinas: abajo-izq, abajo-der, arriba-der, arriba-izq; la planta 0 es la calle\"",
            "\"ancha\": " + caja(CGRect(x: 0, y: 0, width: ancho, height: torre.tamano.height * k)),
            "\"habitaciones\": {\n"
                + cuartos.indices.map { i in
                    "    \(nombre(i)): {\"planta\": \(torre.habitaciones[i].planta), \"esquinas\": \(esquinas(torre.hueco(i))),\n"
                        + "      \"letrero\": \(esquinas(torre.letrero(i)))}"
                }.joined(separator: ",\n") + "\n  }",
            "\"noticias\": {\"esquinas\": \(esquinas(Suyo.puesto(torre)))}",
        ]
        if let i = mesas.firstIndex(where: { $0.sala == .enfermeria }) {
            // La que dibuja `vivo`, sin su marco: medio punto por cada lado
            let v = torre.mirada(i).pared(torre.alto(i)), x = torre.habitaciones[i].ancho * 0.44, a = 0.5 / v.alza,
                z = esquinas([
                    v.p(x + 0.5, 100, 52 + a), v.p(x + 33.5, 100, 52 + a), v.p(x + 33.5, 100, 72 - a), v.p(x + 0.5, 100, 72 - a),
                ])
            l.append("\"monitor\": {\"habitacion\": \(nombre(i)), \"esquinas\": \(z)}")
        }
        let p = torre.plantas, u = p[p.count - 1], techo = u.esquina.y - u.alto - torre.losa, suelos = p.map { n($0.esquina.y * f) }
        l.append(
            "\"ascensor\": {\"x\": \(n(p[0].esquina.x * f)), \"ancho\": \(n(25 * f)), \"arriba\": \(n((techo - 46) * f)), "
                + "\"abajo\": \(n((p[0].esquina.y + 4) * f)), \"suelos\": [\(suelos.joined(separator: ", "))], \"cabina\": [\(n(21 * f)), \(n(41 * f))]}"
        )
        if let i = mesas.firstIndex(where: { $0 == toca }), let sabe {
            let x = mesas[i], h = torre.habitaciones[i], plan = Quehacer.plan(x, ancho: h.ancho, ahora: m.ahora, recibe: true)
            let s = vida.sitio(x.id, plan.clave, plan.pasos, entra: .zero, t: ya, prisa: plan.prisa) {
                torre.ruta(i, x.sala, de: $0, a: $1)
            }
            let pie = torre.punto(i, s.p), z = OsoEntero.escala * Instante.tamano
            l.append(
                "\"oso\": {\"habitacion\": \(nombre(i)), \"cabeza\": \(q(CGPoint(x: pie.x, y: pie.y - 82 * z))), \"radio\": \(n(30 * z * f)), "
                    + "\"pies\": \(q(pie))}")
            l.append("\"reconoce\": " + String(format: "%.3f", sabe))
        }
        l += trozos.map { "\"\($0)\": " + caja($1) }
        return "{\n  " + l.joined(separator: ",\n  ") + "\n}\n"
    }
}

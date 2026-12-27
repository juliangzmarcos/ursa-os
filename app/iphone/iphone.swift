// iphone.swift — UrsaOS para el iPhone (24 dic 2026): las mismas pantallas que en el Mac, con las pestañas abajo.
// Enlazado con el Mac, se escriben por iCloud Drive (movil.swift); en el simulador también puede hablar con el panel de este Mac.
// Lo que llega se guarda, y sin conexión enseña lo último.
import SwiftUI
import WidgetKit

@main struct UrsaOSMovil: App {
    @State private var modelo = Modelo()
    @Environment(\.scenePhase) private var fase
    var body: some Scene {
        WindowGroup {
            Pestanas().modifier(ConEstilo()).environment(modelo).environment(\.locale, Fechas.es).environment(\.movil, true)
                .onAppear { modelo.arrancar() }.onOpenURL { modelo.abrir($0) }
                .sheet(isPresented: Binding(get: { modelo.enlazando }, set: { modelo.enlazando = $0 })) {
                    Enlazar(v: modelo.movil).environment(modelo).environment(\.locale, Fechas.es)
                }
                .onChange(of: fase) { _, f in
                    if f != .inactive { modelo.movil.delante(f == .active) }; if f == .active { Task { await modelo.traer() } }
                }
        }
    }
}

struct Pestanas: View {
    @Environment(Modelo.self) var m
    @Environment(\.dynamicTypeSize) private var letra
    static let partes: [Modelo.Seccion] = [.hoy, .claude, .semana, .uni, .repaso]
    var body: some View {
        TabView(selection: Binding(get: { m.seccion == .plazos ? .semana : m.seccion }, set: { m.seccion = $0 })) {
            ForEach(Self.partes) { s in
                Tab(s.rawValue, systemImage: s.icono, value: s) {
                    Pantalla(fija: s == .semana && m.seccion == .plazos ? .plazos : s).refreshable { await m.traer() }
                        .overlay {
                            // En Salidas las tarjetas son claras y la barra lleva letras blancas: antes de llegar a ella, se apagan
                            if m.estilo.tema == .salidas {
                                VStack {
                                    Spacer()
                                    LinearGradient(colors: [.clear, Tono.fondo, Tono.fondo], startPoint: .top, endPoint: .bottom).frame(
                                        height: 130)
                                }
                                .ignoresSafeArea().allowsHitTesting(false)
                            }
                        }
                }
            }
        }
        .tint(Tono.acento).environment(\.dynamicTypeSize, letra.menos(2))
        .fullScreenCover(isPresented: Binding(get: { m.verCuatri && m.cuatri != nil }, set: { m.verCuatri = $0 })) {
            if let c = m.cuatri { CuatriEnGrande(c: c).environment(\.movil, true) }
        }
    }
}

/// La hora y la pila, en blanco cuando detrás hay algo oscuro. SwiftUI solo las aclara con el modo oscuro entero, y al sistema le vale lo que diga la
/// ventana de más arriba: se pone una vacía, que no se toca, mientras haga falta.
@MainActor enum HoraDeArriba {
    private final class Vacia: UIViewController { override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent } }
    private static var encima: UIWindow?
    static func enBlanco(_ si: Bool) {
        if si, encima == nil, let s = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            let w = UIWindow(windowScene: s); w.windowLevel = .statusBar; w.isUserInteractionEnabled = false
            w.backgroundColor = .clear; w.accessibilityElementsHidden = true; w.rootViewController = Vacia(); encima = w
        }
        encima?.isHidden = !si
    }
}
struct ConHoraEnBlanco: ViewModifier {
    let si: Bool
    func body(content: Content) -> some View {
        content.onAppear { HoraDeArriba.enBlanco(si) }.onDisappear { HoraDeArriba.enBlanco(false) }.onChange(of: si) { _, x in
            HoraDeArriba.enBlanco(x)
        }
    }
}

/// Al final de «Hoy»: de cuándo es lo que se ve y, si hace falta, soltar el Mac.
struct Enlace: View {
    @Environment(Modelo.self) var m
    @State private var seguro = false
    var body: some View {
        if m.movil.enlazado {
            Button {
                seguro = true
            } label: {
                Label(
                    m.movil.cuando.map { "Enlazado con tu Mac · \($0.formatted(.relative(presentation: .named).locale(Fechas.es)))" }
                        ?? "Enlazado con tu Mac", systemImage: "lock.icloud"
                ).font(.footnote).foregroundStyle(.secondary)
            }
            .buttonStyle(.plain).frame(maxWidth: .infinity)
            .confirmationDialog("¿Desenlazar este iPhone?", isPresented: $seguro, titleVisibility: .visible) {
                Button("Desenlazar", role: .destructive) {
                    m.movil.soltar(); m.enlazando = true
                }
            } message: {
                Text("Dejará de ver lo de tu Mac hasta que leas otro código.")
            }
        } else {
            Button("Enlazar con tu Mac…") { m.enlazando = true }.font(.footnote).frame(maxWidth: .infinity)
        }
    }
}

extension DynamicTypeSize {
    /// Las pantallas nacieron con la letra del Mac, más pequeña: dos tallas menos que la suya, y así todo guarda proporción.
    func menos(_ n: Int) -> DynamicTypeSize { let t = Self.allCases; return t[max(0, (t.firstIndex(of: self) ?? 3) - n)] }
}

extension Modelo {
    /// Lo de ahora, del panel. Si no contesta, se queda lo último que trajo (y `viejo` dice de cuándo es).
    @MainActor func traer() async {
        let j = movil.enlazado ? await movil.estado() : try? await Panel.todo()
        if j == nil && !movil.enlazado && dia.generado == nil && !enlazando { enlazando = true }  // recién instalada: qué hay que hacer
        if let j {
            if let g = Rutas.delWidget,
                let d = try? JSONSerialization.data(withJSONObject: [
                    "estado": j["estado"].v ?? [:], "estudio": j["estudio"].v ?? [], "estilo": j["estilo"].v ?? [:],
                ])
            {
                try? d.write(to: g, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
            cupo = Cupo(j["cupo"])
            if j["clases"]["hay"].b { ponerClases(ClaseHecha.de(j["clases"]), aviso: j["clases"]["aviso"].s) }
            for (k, ruta) in [
                ("estado", Rutas.estado), ("charla", Rutas.charla), ("cambios", Rutas.cambios), ("avisos", Rutas.avisos),
                ("estudio", Rutas.estudio), ("estilo", Rutas.estilo),
            ] where j[k].hay {
                guard let v = j[k].v, let d = try? JSONSerialization.data(withJSONObject: v, options: .sortedKeys),
                    d != FileManager.default.contents(atPath: ruta)
                else { continue }
                let u = URL(fileURLWithPath: ruta)
                try? FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? d.write(to: u, options: [.atomic, .completeFileProtection])
            }
        }
        leer()
        if await Carrete.trae(estilo) { CuartoOscuro.yo.haLlegado(); WidgetCenter.shared.reloadAllTimelines() }
    }
}

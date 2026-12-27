// app.swift — la app del Mac (23 dic 2026): la ventana, que la viste cada mundo, y la Osa en la barra de arriba.
import SwiftUI

@main enum Principal {
    static func main() {
        let a = CommandLine.arguments
        if a.contains("--tarjeta") || a.contains("--foto") { exit(Foto.desdeLaTerminal(a)) }
        if a.contains("--pruebas") { exit(Pruebas.todas()) }
        if a.contains("--pruebas-panel") { exit(Pruebas.panel()) }
        if a.contains("--pruebas-clics") { exit(MainActor.assumeIsolated { Clics.todos() }) }
        if a.contains("--pruebas-sala") { exit(Pruebas.sala()) }
        if a.contains("--pruebas-rincon") { exit(Pruebas.rincon()) }
        if a.contains("--pruebas-motor") { exit(MainActor.assumeIsolated { PruebasDelMotor.todas() }) }
        if a.contains("--pruebas-cartero") { exit(MainActor.assumeIsolated { PruebasDelCartero.todas() }) }
        UrsaOSApp.main()
    }
}

/// Cerrar la ventana no la apaga: los avisos, el reloj y la Osa siguen.
final class Delegado: NSObject, NSApplicationDelegate {
    private var barra: EnLaBarra?, paleta: Paleta?
    func applicationDidFinishLaunching(_ n: Notification) {
        UrsaOSApp.avisador.arrancar(UrsaOSApp.modelo); UrsaOSApp.modelo.arrancar()
        Demo.enVezDeClaude = { c in Task { await UrsaOSApp.modelo.decir("Aquí se abriría Claude en «\(c)»") } }
        Aspecto.elegido.poner()
        barra = EnLaBarra(UrsaOSApp.modelo, UrsaOSApp.avisador)
        paleta = Paleta(UrsaOSApp.modelo, UrsaOSApp.avisador)
        UrsaOSApp.cartero.arrancar()
        UrsaOSApp.motor.encender(); VersionNueva.yo.velar()
        Task { await UrsaOSApp.motor.mirar() }
        if let r = ProcessInfo.processInfo.environment["URSA_APP_FOTO"] { Foto.deLaVentana(r) }  // para las pruebas
    }
    func application(_ a: NSApplication, open us: [URL]) {
        for u in us where UrsaOSApp.modelo.abrir(u) { UrsaOSApp.avisador.abrirVentana?() }
    }
    /// ⌘Q lo apaga todo, también lo de dentro. Las ventanas se van antes, para que no parezca que se ha quedado pensando.
    func applicationWillTerminate(_ n: Notification) {
        NSApp.windows.forEach { $0.orderOut(nil) }
        UrsaOSApp.motor.apagar()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { Demo.si }
}

struct UrsaOSApp: App {
    @NSApplicationDelegateAdaptor(Delegado.self) private var delegado
    static let modelo = Modelo(), avisador = Avisador()
    @MainActor static let cartero = Cartero()
    @MainActor static let motor = Motor()
    private var modelo: Modelo { Self.modelo }
    private var avisador: Avisador { Self.avisador }

    var body: some Scene {
        Window("UrsaOS", id: "principal") {
            Ventana().modifier(ConEstilo()).onOpenURL { modelo.abrir($0) }.environment(modelo).environment(avisador).environment(
                \.locale, Fechas.es
            )
            .frame(minWidth: 640, minHeight: 480)
        }
        .defaultSize(width: 1180, height: 860).windowStyle(.hiddenTitleBar)
        .commands {
            // ⌘Q lo apaga todo (25 dic). Para quitar solo la ventana están el botón rojo y ⌘W
            CommandGroup(replacing: .appTermination) {
                Button(Demo.si ? "Salir de la demostración" : "Apagar UrsaOS") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
            CommandGroup(replacing: .help) {
                Button("Qué hay de nuevo") {
                    modelo.ventanita = .nuevo; aLaVista()
                }
                Button("Mandar una idea o un fallo…") {
                    modelo.ventanita = .buzon; aLaVista()
                }.keyboardShortcut("i", modifiers: [.command, .option])
                Button("Atajos de teclado") {
                    modelo.ventanita = .atajos; aLaVista()
                }.keyboardShortcut("/")
                // Solo en la que viene de GitHub. Se hace en la Terminal, a la vista: trae lo nuevo y construye la app otra vez
                if !Demo.si, !Persona.yo.repositorio.isEmpty, FileManager.default.fileExists(atPath: Rutas.ursa + "/actualizar.command") {
                    Button("Poner UrsaOS al día…") { NSWorkspace.shared.open(URL(fileURLWithPath: Rutas.ursa + "/actualizar.command")) }
                }
            }
            CommandGroup(after: .toolbar) {
                Toggle("Modo discreto", isOn: Binding(get: { modelo.discreto }, set: { modelo.ponerDiscreto($0) })).keyboardShortcut(
                    "d", modifiers: [.command, .shift])
            }
            CommandMenu("Ir a") {
                Button("Buscar…") {
                    modelo.buscando.toggle(); aLaVista()
                }.keyboardShortcut("k")
                Button("Rincón de estudio") { modelo.abrirRincon() }.keyboardShortcut("e")
                Button("Modo mesa") { modelo.mesa ? modelo.cerrarMesa() : modelo.abrirMesa() }.keyboardShortcut(
                    "m", modifiers: [.command, .shift])
                Button("Buscar encima de cualquier programa") { Paleta.suya?.alternar() }.keyboardShortcut(
                    "u", modifiers: [.control, .option])
                Divider()
                ForEach(Array(Modelo.Seccion.suyas.enumerated()), id: \.offset) { i, s in
                    Button(s.rawValue) {
                        modelo.seccion = s; aLaVista()
                    }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")))
                }
            }
        }
        Settings {
            Ajustes().modifier(ConEstilo(rehacer: false)).environment(modelo).environment(avisador).environment(Self.motor).environment(
                \.locale, Fechas.es)
        }
    }
    /// Con la ventana cerrada, los atajos la abren: si no, parecía que no hacían nada.
    private func aLaVista() { avisador.abrirVentana?() }
}

struct Ventana: View {
    @Environment(Modelo.self) var m
    @Environment(Avisador.self) var a
    @Environment(\.openWindow) var abrir
    @Environment(\.seVe) private var seVe
    var body: some View {
        @Bindable var m = m
        Mundos.yo.ventana(AnyView(PantallaConAviso())).background { AgarraLaVentana() }
            .overlay { if m.buscando { Buscador().transition(.opacity) } }.animation(.easeOut(duration: 0.12), value: m.buscando)
            .overlay {
                if let s = m.sala {
                    SalaDeExamen(s: s).id(s.id).transition(.opacity.combined(with: .scale(scale: 1.02)))
                } else if m.rincon {
                    Rincon().transition(.opacity.combined(with: .scale(scale: 1.02)))
                } else if m.cerrando {
                    VistaCierre().transition(.opacity)
                } else if m.verCielo, !m.discreto {
                    VistaCielo().transition(.opacity)
                } else if m.verCuatri, let c = m.cuatri {
                    CuatriEnGrande(c: c).transition(.opacity.combined(with: .scale(scale: 1.02)))
                }
            }
            .environment(\.seVe, seVe && !m.mesa)  // con el modo mesa encima, lo de debajo no se mueve
            .overlay { if m.mesa { ModoMesa().transition(.opacity) } }
            .overlay {  // lo nuevo va dentro de la ventana y no en una hoja: al elegir un mundo se ve cambiar lo de detrás
                if m.ventanita == .nuevo || m.ventanita == .mundos {
                    QueHayDeNuevo {  // visto cuando la cierra la persona: si la app se reinicia sola, vuelve a salir
                        UserDefaults.standard.set(Novedad.version, forKey: "novedadesVistas"); m.ventanita = nil
                    }.transition(.opacity)
                }
            }
            .sheet(item: Binding(get: { m.ventanita.flatMap { $0 == .nuevo || $0 == .mundos ? nil : $0 } }, set: { m.ventanita = $0 })) {
                h in
                if h == .buzon {
                    Buzon { m.ventanita = nil }
                } else if h == .revision {
                    VistaRevision { m.ventanita = nil }.environment(m)
                } else {
                    TodosLosAtajos { m.ventanita = nil }
                }
            }
            .task {  // hasta que la cierre, y nunca encima del rincón
                let vista = UserDefaults.standard.string(forKey: "novedadesVistas")
                guard vista != Novedad.version, !Demo.si, m.hayDatos, !m.rincon,
                    m.sala == nil
                else { return }
                m.ventanita = Novedad.esPrimera(vista) ? .mundos : .nuevo
            }
            .onAppear {
                a.abrirVentana = { abrir(id: "principal") }; m.aLaVista = a.abrirVentana
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                a.mirarPermiso(); m.leer()
            }
    }
}

/// La ventana no lleva barra de título: se mueve cogiéndola de cualquier sitio donde no haya nada.
private struct AgarraLaVentana: View {
    var body: some View { Color.black.opacity(0.001).gesture(WindowDragGesture()).allowsWindowActivationEvents(true) }
}

// enlazado.swift — Ajustes → iPhone, en el Mac: encender el cartero (cartero.swift) y el código que lee la cámara.
import CoreImage.CIFilterBuiltins
import SwiftUI

/// La que hay puesta en el iPhone (la apunta app/iphone/instalar.command). Con la cuenta gratis de Apple hay que renovarla cada semana.
struct AppDelIPhone: Equatable {
    let aparato: String, caduca: Date
    static var ruta: String { Rutas.ursa + "/estado/iphone.json" }
    static func puesta() -> AppDelIPhone? { de(J.fichero(ruta)) }
    static func de(_ j: J) -> AppDelIPhone? { Fechas.lee(j["caduca"].s).map { AppDelIPhone(aparato: j["aparato"].s, caduca: $0) } }
    /// Se avisa una vez, el día de antes: si caduca, no se abre.
    func urge(_ t: Date) -> Bool { caduca.timeIntervalSince(t) < 30 * 3600 }
    static func instalar() { if !Demo.si { NSWorkspace.shared.open(URL(fileURLWithPath: Rutas.ursa + "/app/iphone/instalar.command")) } }
}

struct AjusteDelIPhone: View {
    @State private var puesta = AppDelIPhone.puesta()
    @State private var c = UrsaOSApp.cartero
    @State private var codigo = false
    @State private var seguro = false
    var body: some View {
        Section("iPhone") {
            if !c.activo {
                Button("Enlazar mi iPhone…") {
                    c.encender(); codigo = c.activo
                }
                Text(
                    "La app del iPhone y este Mac se escriben por tu iCloud Drive, en sobres cerrados que solo abren ellos dos. Apple los guarda, pero no puede leerlos. De lo privado no sale nada."
                )
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                HStack {
                    Label(
                        c.ultima.map { "Enlazado. Última petición, \($0.formatted(.relative(presentation: .named).locale(Fechas.es)))" }
                            ?? "Encendido. Esperando al iPhone", systemImage: "iphone")
                    Spacer()
                    Button(codigo ? "Ocultar el código" : "Ver el código") { withAnimation(.snappy) { codigo.toggle() } }
                }
                if codigo, let e = c.enlace, let q = Self.qr(e) {
                    HStack(spacing: 18) {
                        Image(nsImage: q).interpolation(.none).resizable().frame(width: 170, height: 170).padding(8).background(
                            .white, in: .rect(cornerRadius: Estilo.radio(10))
                        ).accessibilityLabel("Código para el iPhone")
                        VStack(alignment: .leading, spacing: 8) {
                            Text("1. Ten la app en el iPhone."); Text("2. Apunta aquí con su cámara y pulsa el aviso.");
                            Text("3. Elige la carpeta UrsaOS de iCloud Drive.")
                            Text("Es la llave de tus datos: no le hagas una foto.").font(.callout).foregroundStyle(.secondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button("Desenlazar…", role: .destructive) { seguro = true }
                    .confirmationDialog("¿Desenlazar el iPhone?", isPresented: $seguro) {
                        Button("Desenlazar", role: .destructive) {
                            codigo = false; c.apagar()
                        }
                    } message: {
                        Text("Se borra la clave y lo que hay en la carpeta UrsaOS de iCloud. Lo de tu Mac no se toca.")
                    }
            }
            HStack {
                Text(
                    puesta.map {
                        $0.caduca > Date()
                            ? "La app de \($0.aparato) vale hasta el \(Fechas.corta($0.caduca))" : "La app de \($0.aparato) ha caducado"
                    } ?? "¿Aún no tienes la app en el iPhone?"
                ).foregroundStyle(puesta?.urge(Date()) == true ? Tono.plazo : .secondary)
                Spacer()
                Button(puesta == nil ? "Ponerla…" : "Renovarla…") { AppDelIPhone.instalar() }.help(
                    "Conecta el iPhone. Se abre la Terminal y te va diciendo")
            }
            if !c.fallo.isEmpty { Text(c.fallo).font(.callout).foregroundStyle(Tono.plazo).fixedSize(horizontal: false, vertical: true) }
        }
        .onDisappear { codigo = false }
    }
    static func qr(_ s: String) -> NSImage? {
        let f = CIFilter.qrCodeGenerator(); f.message = Data(s.utf8); f.correctionLevel = "M"
        guard let o = f.outputImage?.transformed(by: .init(scaleX: 8, y: 8)), let g = CIContext().createCGImage(o, from: o.extent) else {
            return nil
        }
        return NSImage(cgImage: g, size: o.extent.size)
    }
}

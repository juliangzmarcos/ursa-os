// enlazado.swift — Ajustes → iPhone, en el Mac: encender el cartero (cartero.swift) y el código que lee la cámara.
import CoreImage.CIFilterBuiltins
import SwiftUI

/// La que hay puesta en el iPhone (la apunta app/iphone/install.command). Con la cuenta gratis de Apple hay que renovarla cada semana.
struct AppDelIPhone: Equatable {
    let aparato: String, caduca: Date
    static var ruta: String { Rutas.ursa + "/estado/iphone.json" }
    static func puesta() -> AppDelIPhone? { de(J.fichero(ruta)) }
    static func de(_ j: J) -> AppDelIPhone? { Fechas.lee(j["caduca"].s).map { AppDelIPhone(aparato: j["aparato"].s, caduca: $0) } }
    /// Se avisa una vez, el día de antes: si caduca, no se abre.
    func urge(_ t: Date) -> Bool { caduca.timeIntervalSince(t) < 30 * 3600 }
    static func instalar() { if !Demo.si { NSWorkspace.shared.open(URL(fileURLWithPath: Rutas.ursa + "/app/iphone/install.command")) } }
}

struct AjusteDelIPhone: View {
    @State private var puesta = AppDelIPhone.puesta()
    @State private var c = UrsaOSApp.cartero
    @State private var codigo = false
    @State private var seguro = false
    var body: some View {
        Section("iPhone") {
            if !c.activo {
                Button("Link my iPhone…") {
                    c.encender(); codigo = c.activo
                }
                Text(
                    "The iPhone app and this Mac write to each other through your iCloud Drive, in sealed envelopes only the two of them can open. Apple stores them but can’t read them. Nothing from private folders is sent."
                )
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                HStack {
                    Label(
                        c.ultima.map { "Linked. Last request, \($0.formatted(.relative(presentation: .named).locale(Fechas.es)))" }
                            ?? "On. Waiting for the iPhone", systemImage: "iphone")
                    Spacer()
                    Button(codigo ? "Hide the code" : "Show the code") { withAnimation(.snappy) { codigo.toggle() } }
                }
                if codigo, let e = c.enlace, let q = Self.qr(e) {
                    HStack(spacing: 18) {
                        Image(nsImage: q).interpolation(.none).resizable().frame(width: 170, height: 170).padding(8).background(
                            .white, in: .rect(cornerRadius: Estilo.radio(10))
                        ).accessibilityLabel("Code for the iPhone")
                        VStack(alignment: .leading, spacing: 8) {
                            Text("1. Have the app on your iPhone."); Text("2. Point its camera here and tap the notice.");
                            Text("3. Choose the UrsaOS folder in iCloud Drive.")
                            Text("It’s the key to your data: don’t take a photo of it.").font(.callout).foregroundStyle(.secondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button("Unlink…", role: .destructive) { seguro = true }
                    .confirmationDialog("Unlink the iPhone?", isPresented: $seguro) {
                        Button("Unlink", role: .destructive) {
                            codigo = false; c.apagar()
                        }
                    } message: {
                        Text("This deletes the key and whatever is in the UrsaOS folder in iCloud. Nothing on your Mac changes.")
                    }
            }
            HStack {
                Text(
                    puesta.map {
                        $0.caduca > Date()
                            ? "The app on your \($0.aparato) is good until \(Fechas.corta($0.caduca))" : "The app on your \($0.aparato) has expired"
                    } ?? "Don’t have the app on your iPhone yet?"
                ).foregroundStyle(puesta?.urge(Date()) == true ? Tono.plazo : .secondary)
                Spacer()
                Button(puesta == nil ? "Install it…" : "Renew it…") { AppDelIPhone.instalar() }.help(
                    "Connect the iPhone. Terminal opens and guides you")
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

// portapapeles.swift — copiar. Las pruebas usan otro, para no borrar lo que tuviera él copiado.
import AppKit

enum Portapapeles {
    static var suyo = NSPasteboard.general
    static func pon(_ s: String) { suyo.clearContents(); suyo.setString(s, forType: .string) }
}

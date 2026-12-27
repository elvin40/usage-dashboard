// Draws AppIcon.icns: swiftc -parse-as-library icon.swift -o /tmp/icon && /tmp/icon && iconutil -c icns /tmp/AppIcon.iconset -o AppIcon.icns
import SwiftUI
func c(_ h: UInt32) -> Color { Color(red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
struct Arc: View {
    let d: CGFloat, part: CGFloat, a: Color, b: Color
    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.08), lineWidth: 72)
            Circle().trim(from: 0, to: part).stroke(LinearGradient(colors: [a, b], startPoint: .top, endPoint: .bottom), style: .init(lineWidth: 72, lineCap: .round))
                .rotationEffect(.degrees(-90)).shadow(color: b.opacity(0.55), radius: 26)
        }.frame(width: d, height: d)
    }
}
struct Icon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 186, style: .continuous)
                .fill(LinearGradient(colors: [c(0x1D3B72), c(0x0A1222)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 186, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 4))
            Arc(d: 560, part: 0.78, a: c(0x93C5FD), b: c(0x2563EB))
            Arc(d: 376, part: 0.55, a: c(0xA5F3FC), b: c(0x06B6D4))
            Image(systemName: "bolt.fill").font(.system(size: 170, weight: .bold)).foregroundStyle(.white).shadow(color: c(0x60A5FA), radius: 30)
        }.frame(width: 824, height: 824).frame(width: 1024, height: 1024)
    }
}
@main struct M { @MainActor static func main() throws {
    let dir = URL(fileURLWithPath: "/tmp/AppIcon.iconset")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    for s in [16, 32, 128, 256, 512] { for k in [1, 2] {
        let r = ImageRenderer(content: Icon()); r.scale = CGFloat(s * k) / 1024
        try NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent("icon_\(s)x\(s)\(k == 2 ? "@2x" : "").png"))
    } }
} }

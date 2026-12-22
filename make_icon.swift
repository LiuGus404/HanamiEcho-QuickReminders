import AppKit

let outDir = CommandLine.arguments[1]
let sizes = [16, 32, 64, 128, 256, 512, 1024]

for size in sizes {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()
    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let inset = CGFloat(size) * 0.08
    let cardRect = rect.insetBy(dx: inset, dy: inset)
    let radius = cardRect.width * 0.225
    let path = NSBezierPath(roundedRect: cardRect, xRadius: radius, yRadius: radius)
    
    let grad = NSGradient(
        starting: NSColor(calibratedRed: 0.16, green: 0.56, blue: 1.0, alpha: 1.0),
        ending: NSColor(calibratedRed: 0.05, green: 0.38, blue: 0.92, alpha: 1.0)
    )
    grad?.draw(in: path, angle: -90)
    
    if let symbol = NSImage(systemSymbolName: "checklist", accessibilityDescription: nil) {
        let cfg = NSImage.SymbolConfiguration(pointSize: CGFloat(size) * 0.44, weight: .semibold)
        let configured = symbol.withSymbolConfiguration(cfg) ?? symbol
        let symSize = configured.size
        let symRect = NSRect(
            x: (CGFloat(size) - symSize.width) / 2,
            y: (CGFloat(size) - symSize.height) / 2,
            width: symSize.width,
            height: symSize.height
        )
        NSColor.white.set()
        let tinted = NSImage(size: symSize)
        tinted.lockFocus()
        configured.draw(in: NSRect(origin: .zero, size: symSize))
        NSColor.white.set()
        NSRect(origin: .zero, size: symSize).fill(using: .sourceAtop)
        tinted.unlockFocus()
        tinted.draw(in: symRect, from: .zero, operation: .sourceOver, fraction: 1.0)
    }
    img.unlockFocus()
    
    if let tiff = img.tiffRepresentation,
       let rep = NSBitmapImageRep(data: tiff),
       let png = rep.representation(using: .png, properties: [:]) {
        let url = URL(fileURLWithPath: "\(outDir)/icon_\(size).png")
        try? png.write(to: url)
    }
}

import AppKit
import WebKit
// Usage: render <in.html> <out.png> <width> <height>
let a = CommandLine.arguments
let w = Double(a[3])!, h = Double(a[4])!
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
final class D: NSObject, WKNavigationDelegate {
    func webView(_ v: WKWebView, didFinish n: WKNavigation!) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            let c = WKSnapshotConfiguration(); c.rect = CGRect(x: 0, y: 0, width: w, height: h)
            v.takeSnapshot(with: c) { img, _ in
                if let img, let t = img.tiffRepresentation, let r = NSBitmapImageRep(data: t), let p = r.representation(using: .png, properties: [:]) {
                    try? p.write(to: URL(fileURLWithPath: a[2]))
                }
                exit(0)
            }
        }
    }
}
let win = NSWindow(contentRect: NSRect(x: -10000, y: -10000, width: w, height: h), styleMask: [.borderless], backing: .buffered, defer: false)
let v = WKWebView(frame: NSRect(x: 0, y: 0, width: w, height: h))
let d = D(); v.navigationDelegate = d
win.contentView = v
let url = URL(fileURLWithPath: a[1])
v.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
DispatchQueue.main.asyncAfter(deadline: .now() + 15) { exit(1) }
app.run()

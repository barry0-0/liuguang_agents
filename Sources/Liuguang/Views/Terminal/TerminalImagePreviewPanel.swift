import AppKit
import SwiftUI

/// A floating, nonactivating preview for one image. It reuses its panel, so the next preview opens at once, and it
/// never takes the keyboard from the terminal.
@MainActor
final class TerminalImagePreviewPanel {
    static let shared = TerminalImagePreviewPanel()

    /// The kinds NSImage decodes reliably; a path of another kind opens as the file link settings choose.
    private static let previewableSuffixes = ["png", "jpg", "jpeg", "gif", "tif", "tiff", "bmp", "heic", "heif"]

    static func canPreview(fileAt url: URL) -> Bool {
        previewableSuffixes.contains(url.pathExtension.lowercased()) && (try? url.checkResourceIsReachable()) == true
    }

    private var panel: NSPanel?
    /// Closes the preview when a click lands anywhere outside it, without taking the keyboard from the terminal.
    private var clickOutsideMonitor: Any?

    func show(fileAt url: URL) {
        guard let image = NSImage(contentsOf: url) else { return }
        show(image, fileAt: url)
    }

    func show(_ image: NSImage, fileAt url: URL? = nil) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let view = TerminalImagePreviewView(
            image: image,
            fileURL: url,
            onMove: { panel.setFrameOrigin($0) },
            onClose: { [weak self] in self?.close() }
        )
        panel.contentView = NSHostingView(rootView: view)
        panel.setContentSize(Self.displaySize(of: image))
        panel.center()
        panel.level = .modalPanel
        panel.orderFrontRegardless()
        startClickOutsideMonitor()
    }

    func close() {
        if let clickOutsideMonitor { NSEvent.removeMonitor(clickOutsideMonitor) }
        clickOutsideMonitor = nil
        panel?.orderOut(nil)
        panel?.contentView = nil
    }

    private func startClickOutsideMonitor() {
        guard clickOutsideMonitor == nil else { return }
        clickOutsideMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) {
            [weak self] event in
            guard let self, let panel = self.panel, panel.isVisible else { return event }
            // Mouse location is already in screen coordinates, which is all the outside test needs.
            if !panel.frame.insetBy(dx: -2, dy: -2).contains(NSEvent.mouseLocation) { self.close() }
            return event
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .modalPanel
        panel.hasShadow = true
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        return panel
    }

    private static func displaySize(of image: NSImage) -> NSSize {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var size = image.size
        let scale = min(1, screen.width * 0.76 / max(size.width, 1), screen.height * 0.76 / max(size.height, 1))
        size.width *= scale
        size.height *= scale
        return NSSize(width: max(size.width, 320), height: max(size.height, 220))
    }
}

private struct TerminalImagePreviewView: View {
    let image: NSImage
    let fileURL: URL?
    let onMove: (NSPoint) -> Void
    let onClose: () -> Void

    @State private var zoom: CGFloat = 1
    @State private var moveOrigin: NSPoint?

    private var pixelZoom: CGFloat {
        let points = max(image.size.width, 1)
        let pixels = CGFloat(image.representations.first?.pixelsWide ?? 0)
        return pixels > 0 ? pixels / points : 2
    }

    var body: some View {
        VStack(spacing: 0) {
            imageArea
            controls
        }
        .background(VisualEffectBlur())
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .onExitCommand(perform: onClose)
    }

    private var imageArea: some View {
        Image(nsImage: image)
            .resizable()
            .interpolation(.medium)
            .scaledToFit()
            .scaleEffect(zoom)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .contentShape(Rectangle())
            .gesture(
                MagnificationGesture()
                    .onChanged { zoom = min(max($0, 0.4), 8) }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        let origin =
                            moveOrigin
                            ?? NSApp.windows.compactMap { $0 as? NSPanel }
                            .first { $0.isVisible && $0.level == .floating }?.frame.origin
                        guard let origin else { return }
                        if moveOrigin == nil { moveOrigin = origin }
                        onMove(NSPoint(x: origin.x + value.translation.width, y: origin.y - value.translation.height))
                    }
                    .onEnded { _ in moveOrigin = nil }
            )
    }

    private var controls: some View {
        HStack(spacing: 10) {
            Text(fileURL?.lastPathComponent ?? "")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(ThemePalette.tertiaryText)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 8)
            Button("适应") { withAnimation(.easeOut(duration: 0.15)) { zoom = 1 } }
            Button("100%") { withAnimation(.easeOut(duration: 0.15)) { zoom = pixelZoom } }
            Text("\(Int((zoom * 100).rounded()))%")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(ThemePalette.secondaryText)
                .frame(width: 42)
            if let fileURL {
                Button("在预览中打开") { NSWorkspace.shared.open(fileURL) }
            }
            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
            }
        }
        .font(.system(size: 10))
        .foregroundStyle(ThemePalette.secondaryText)
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

private struct VisualEffectBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

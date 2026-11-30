import SwiftUI

/// The images the prompt line refers to, as thumbnails over the terminal's top trailing corner. Clicking a thumbnail
/// previews the image at once.
struct TerminalImageAttachmentStrip: View {
    @ObservedObject var attachments: TerminalImageAttachments

    var body: some View {
        if !attachments.items.isEmpty {
            HStack(spacing: 8) {
                ForEach(attachments.items) { attachment in
                    thumbnail(attachment)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(ThemePalette.raisedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ThemePalette.hairline, lineWidth: 1))
            .padding(.trailing, 4)
        }
    }

    private func thumbnail(_ attachment: TerminalImageAttachments.Attachment) -> some View {
        Image(nsImage: attachment.image)
            .resizable()
            .scaledToFill()
            .frame(width: 46, height: 32)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .help("\(attachment.label)，点击预览")
            .onTapGesture {
                TerminalImagePreviewPanel.shared.show(attachment.image)
            }
    }
}

import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

struct InstagramQRView: View {
    static let defaultURL = "https://www.instagram.com/adamantium922/"

    @Environment(\.dismiss) private var dismiss
    @AppStorage("myInstagramQRURL") private var qrURLString: String = InstagramQRView.defaultURL

    @State private var isEditingURL = false
    @State private var draftURL = ""
    @State private var previousBrightness: CGFloat?

    private let context = CIContext()
    private let filter = CIFilter.qrCodeGenerator()

    private var sanitizedTargetURL: String {
        let trimmed = qrURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultURL : trimmed
    }

    private var displayHandle: String {
        if let username = SocialURLHelper.extractInstagramUsername(handle: "", link: sanitizedTargetURL) {
            return "@\(username)"
        }
        return "@adamantium922"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                VulpesTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        qrCard

                        if isEditingURL {
                            editURLSection
                        }

                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                if !isEditingURL {
                                    draftURL = qrURLString
                                }
                                isEditingURL.toggle()
                            }
                        } label: {
                            Label(
                                isEditingURL ? "Hide URL Editor" : "Edit URL",
                                systemImage: isEditingURL ? "chevron.up" : "pencil"
                            )
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(VulpesTheme.secondaryText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(VulpesTheme.cardBackground)
                            .clipShape(Capsule())
                        }
                    }
                    .padding(24)
                }
            }
            .navigationTitle("My Instagram QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .onAppear {
            boostBrightness()
        }
        .onDisappear {
            restoreBrightness()
        }
    }

    private var qrCard: some View {
        VStack(spacing: 16) {
            if let qrImage = generateQRCode(from: sanitizedTargetURL) {
                Image(uiImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 240, height: 240)
                    .padding(16)
                    .background(Color.white)
            } else {
                Image(systemName: "qrcode")
                    .font(.system(size: 120))
                    .foregroundStyle(.black)
                    .frame(width: 240, height: 240)
            }

            VStack(spacing: 4) {
                Text(displayHandle)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.black)

                Text("Scan to follow on Instagram")
                    .font(.subheadline)
                    .foregroundStyle(Color(white: 0.35))
            }
        }
        .padding(24)
        .frame(maxWidth: 320)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
    }

    private var editURLSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Target Instagram URL")
                .font(.caption.weight(.semibold))
                .foregroundStyle(VulpesTheme.secondaryText)

            TextField("https://www.instagram.com/adamantium922/", text: $draftURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .padding(12)
                .background(VulpesTheme.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: VulpesTheme.smallCornerRadius, style: .continuous))

            HStack(spacing: 12) {
                Button("Reset Default") {
                    draftURL = Self.defaultURL
                    qrURLString = Self.defaultURL
                }
                .font(.subheadline)
                .foregroundStyle(VulpesTheme.secondaryText)

                Spacer()

                Button("Save URL") {
                    if let valid = SocialURLHelper.sanitizeWebURL(draftURL) {
                        qrURLString = valid.absoluteString
                    } else {
                        qrURLString = Self.defaultURL
                    }
                    withAnimation {
                        isEditingURL = false
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(VulpesTheme.accent)
            }
        }
        .padding(16)
        .background(VulpesTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: VulpesTheme.cornerRadius, style: .continuous))
    }

    private func generateQRCode(from string: String) -> UIImage? {
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }
        let transformed = outputImage.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let cgImage = context.createCGImage(transformed, from: transformed.extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }

    @MainActor
    private func activeScreen() -> UIScreen? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?
            .screen
    }

    @MainActor
    private func boostBrightness() {
        guard let screen = activeScreen() else { return }
        if previousBrightness == nil {
            previousBrightness = screen.brightness
        }
        screen.brightness = 1.0
    }

    @MainActor
    private func restoreBrightness() {
        guard let previousBrightness, let screen = activeScreen() else { return }
        screen.brightness = previousBrightness
        self.previousBrightness = nil
    }
}

#Preview {
    InstagramQRView()
        .preferredColorScheme(.dark)
}

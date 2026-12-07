import SwiftUI
import UIKit

struct CosplayRowView: View {
    let entry: CosplayEntry
    var showConventionBadge: Bool = false

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            thumbnailView

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 8) {
                    Text(entry.displayTitle)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .lineLimit(2)

                    Spacer(minLength: 4)

                    if let imageNum = entry.formattedImageNumber {
                        Text(imageNum)
                            .font(.system(.caption, design: .monospaced))
                            .fontWeight(.bold)
                            .foregroundStyle(VulpesTheme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(VulpesTheme.accent.opacity(0.16))
                            .clipShape(Capsule())
                    }
                }

                if let subtitle = entry.displaySubtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(VulpesTheme.secondaryText)
                        .lineLimit(1)
                }

                if showConventionBadge, let convName = entry.convention?.name {
                    Text(convName)
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(VulpesTheme.secondaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(VulpesTheme.elevatedSurface)
                        .clipShape(Capsule())
                }

                if entry.hasInstagram || entry.hasFacebook {
                    HStack(spacing: 8) {
                        if entry.hasInstagram {
                            socialButton(
                                title: instagramButtonLabel,
                                systemImage: "camera.aperture",
                                tint: Color(hex: 0xE1306C)
                            ) {
                                SocialURLHelper.openInstagram(
                                    handle: entry.instagramName,
                                    link: entry.instagramLink
                                )
                            }
                        }

                        if entry.hasFacebook {
                            socialButton(
                                title: facebookButtonLabel,
                                systemImage: "person.2.fill",
                                tint: Color(hex: 0x1877F2)
                            ) {
                                SocialURLHelper.openFacebook(
                                    name: entry.facebookName,
                                    link: entry.facebookLink
                                )
                            }
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(12)
        .background(VulpesTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: VulpesTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: VulpesTheme.cornerRadius, style: .continuous)
                .stroke(VulpesTheme.subtleBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let data = entry.referenceImageData, let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 68, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: VulpesTheme.smallCornerRadius, style: .continuous))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: VulpesTheme.smallCornerRadius, style: .continuous)
                    .fill(VulpesTheme.elevatedSurface)
                Image(systemName: "person.crop.rectangle")
                    .font(.title2)
                    .foregroundStyle(VulpesTheme.accent.opacity(0.85))
            }
            .frame(width: 68, height: 68)
        }
    }

    private var instagramButtonLabel: String {
        let handle = SocialURLHelper.normalizeInstagramHandle(entry.instagramName)
        return handle.isEmpty ? "Instagram" : "@\(handle)"
    }

    private var facebookButtonLabel: String {
        let trimmed = entry.facebookName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Facebook" : trimmed
    }

    private func socialButton(
        title: String,
        systemImage: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.caption2)
                Text(title)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tint.opacity(0.24))
            .overlay(
                Capsule()
                    .stroke(tint.opacity(0.55), lineWidth: 1)
            )
            .clipShape(Capsule())
        }
        .buttonStyle(.borderless)
    }
}

import UIKit

enum ImageCompressor {
    static let defaultMaxDimension: CGFloat = 1024
    static let defaultJPEGQuality: CGFloat = 0.75

    /// Downsamples a `UIImage` so its longest edge is at most `maxDimension`
    /// and encodes it as JPEG data at `quality`.
    static func compress(
        _ image: UIImage,
        maxDimension: CGFloat = defaultMaxDimension,
        quality: CGFloat = defaultJPEGQuality
    ) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }

        let longestEdge = max(size.width, size.height)
        let scaleFactor = longestEdge > maxDimension ? (maxDimension / longestEdge) : 1.0
        let targetSize = CGSize(
            width: floor(size.width * scaleFactor),
            height: floor(size.height * scaleFactor)
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return rendered.jpegData(compressionQuality: quality)
    }

    /// Downsamples and compresses raw image data (e.g., from `PhotosPickerItem`).
    static func compressData(
        _ data: Data,
        maxDimension: CGFloat = defaultMaxDimension,
        quality: CGFloat = defaultJPEGQuality
    ) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        return compress(image, maxDimension: maxDimension, quality: quality)
    }
}

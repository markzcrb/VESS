import ImageIO
import OSLog
import SwiftUI
import UIKit

/// The optional profile photo: one small JPEG in Application Support, on
/// this iPhone only. Not part of the profile, so it never goes to iCloud
/// (ProfileMirror), the server or device backups. Delete all data removes it.
@Observable
final class ProfilePhoto {
    static let shared = ProfilePhoto()

    private(set) var image: UIImage?

    /// The longest side kept: enough for the 88 pt avatar at @3x.
    private static let side: CGFloat = 264

    private let url: URL?
    private let logger = Logger(subsystem: AppLog.subsystem, category: "ProfilePhoto")

    init(url: URL? = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        .appending(path: "profile-photo.jpg")) {
        self.url = url
        if let url, let data = try? Data(contentsOf: url) { image = UIImage(data: data) }
    }

    /// Scales the picked image down off the main thread (a 48 MP photo
    /// decodes slowly), saves it and shows it.
    func set(_ data: Data) async {
        guard var url else { return }
        let side = Self.side
        let jpeg: Data? = await Task.detached(priority: .userInitiated) {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                      kCGImageSourceCreateThumbnailFromImageAlways: true,
                      kCGImageSourceCreateThumbnailWithTransform: true,
                      kCGImageSourceThumbnailMaxPixelSize: side,
                  ] as CFDictionary) else { return nil }
            return UIImage(cgImage: thumbnail).jpegData(compressionQuality: 0.85)
        }.value
        guard let jpeg, let small = UIImage(data: jpeg) else { return }
        do {
            try jpeg.write(to: url, options: [.atomic, .completeFileProtection])
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
            image = small
        } catch {
            logger.error("Saving the profile photo failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func remove() {
        image = nil
        guard let url else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// The profile's avatar: the photo when there is one, else the name's first
/// letter, else a person symbol. Decorative.
struct ProfileAvatar: View {
    let name: String
    var size: CGFloat = 56

    @State private var photo = ProfilePhoto.shared

    var body: some View {
        Group {
            if let image = photo.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if let letter = name.first {
                Text(verbatim: String(letter).uppercased())
                    .vessTextStyle(size > 100 ? .displayL : size > 60 ? .displayM : .titleL)
                    .foregroundStyle(VESSColor.text)
            } else {
                Image(systemName: "person.fill")
                    .font(size > 60 ? .title : .title3)
                    .foregroundStyle(VESSColor.text)
            }
        }
        // Kept inside the circle at accessibility sizes.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(width: size, height: size)
        // A soft vertical sheen over the neutral fill (lighter at the top),
        // greyscale in both modes: colour stays for data.
        .background {
            VESSColor.fill
                .overlay(LinearGradient(colors: [.white.opacity(0.16), .black.opacity(0.12)], startPoint: .top, endPoint: .bottom))
        }
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(VESSColor.divider))
        .accessibilityHidden(true)
    }
}

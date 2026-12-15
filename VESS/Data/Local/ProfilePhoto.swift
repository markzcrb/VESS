import OSLog
import SwiftUI
import UIKit

/// The optional profile photo: one small JPEG in Application Support, on
/// this iPhone only. Not part of the profile, so it never goes to iCloud
/// (ProfileMirror) or the server. Delete all data removes it.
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

    /// Scales the picked image down, saves it and shows it.
    func set(_ data: Data) {
        guard let picked = UIImage(data: data), let url else { return }
        let scale = min(1, Self.side / max(picked.size.width, picked.size.height))
        let size = CGSize(width: picked.size.width * scale, height: picked.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in picked.draw(in: CGRect(origin: .zero, size: size)) }
        do {
            try small.jpegData(compressionQuality: 0.85)?.write(to: url, options: [.atomic, .completeFileProtection])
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
                    .vessTextStyle(size > 60 ? .displayM : .titleL)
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
        .background(VESSColor.fill)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(VESSColor.divider))
        .accessibilityHidden(true)
    }
}

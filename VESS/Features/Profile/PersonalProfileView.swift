import PhotosUI
import SwiftUI

/// You › Profile (the header card): the avatar with an optional photo kept
/// on this iPhone, the name, the personal details that estimate energy
/// needs, units, and the account. Every edit saves at once, as on Body.
/// No BMI here: Body & BMI opens from Weight.
struct PersonalProfileView: View {
    @Environment(LocalStore.self) private var store
    @Environment(AccountStore.self) private var account

    private enum Field: String, Identifiable {
        case height, year
        var id: String { rawValue }
    }

    @State private var name = ""
    @State private var editing: Field?
    @State private var pickerItem: PhotosPickerItem?
    @State private var photo = ProfilePhoto.shared
    @State private var showError = false
    @FocusState private var nameFocused: Bool

    private let calendar = Calendar.current

    var body: some View {
        if let profile = store.profile {
            ProfilePage(title: "Profile", rowStyle: .cards) {
                top(profile)
                personal(profile)
                accountSection
            }
            .onAppear { name = profile.name }
            .onDisappear(perform: saveName)
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) { await photo.set(data) }
                    pickerItem = nil
                }
            }
            .sheet(item: $editing) { field in
                switch field {
                case .height:
                    NumberEditSheet(title: "Height", unit: "cm", value: profile.heightCentimeters, range: 100...250, step: 1) { value in
                        update { $0.heightCentimeters = value }
                    }
                case .year:
                    let current = profile.dateOfBirth.map { calendar.component(.year, from: $0) } ?? 1990
                    let thisYear = calendar.component(.year, from: AppClock.now)
                    NumberEditSheet(title: "Year of birth", unit: "", value: Double(current), range: Double(thisYear - 100)...Double(thisYear - 16), step: 1, grouping: false) { value in
                        update { $0.dateOfBirth = Self.date(of: $0.dateOfBirth, inYear: Int(value), calendar: calendar) }
                    }
                }
            }
            .vessErrorAlert(isPresented: $showError)
        }
    }

    // MARK: Avatar and name

    private func top(_ profile: UserProfile) -> some View {
        VStack(spacing: VESSSpacing.md) {
            ProfileAvatar(name: name, size: VESSSize.profileHeaderAvatar)
            nameField
            HStack(spacing: VESSSpacing.lg) {
                PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                    Text(photo.image == nil ? "Add photo" : "Change photo")
                        .vessTextStyle(.bodyM)
                        .foregroundStyle(VESSColor.accent)
                        .frame(minHeight: VESSHitTarget.minimum)
                }
                .accessibilityIdentifier("profile.photo")
                if photo.image != nil {
                    Button { photo.remove() } label: {
                        Text("Remove photo")
                            .vessTextStyle(.bodyM)
                            .foregroundStyle(VESSColor.secondaryText)
                            .frame(minHeight: VESSHitTarget.minimum)
                    }
                    .accessibilityIdentifier("profile.removePhoto")
                }
            }
            Text("Your photo stays on this iPhone.")
                .vessTextStyle(.caption)
                .foregroundStyle(VESSColor.tertiaryText)
        }
        .frame(maxWidth: .infinity)
    }

    /// The name, large and bold under the avatar: tap it to edit in place.
    /// It replaces the separate Name row; VoiceOver reads it as the "Name"
    /// text field.
    private var nameField: some View {
        TextField("Name", text: Binding(get: { name }, set: { name = InputLimits.clamp($0, to: InputLimits.itemName) }), prompt: Text("Your name"), axis: .vertical)
            .vessTextStyle(.sheetTitle)
            .foregroundStyle(VESSColor.text)
            .multilineTextAlignment(.center)
            .lineLimit(1...3)
            .textContentType(.givenName)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused($nameFocused)
            .frame(minHeight: VESSHitTarget.minimum)
            .accessibilityLabel(Text("Name"))
            .accessibilityHint(Text("Edit your name"))
            .accessibilityIdentifier("profile.name")
            // A vertical field takes Return as a new line: treat it as Done.
            // Saved on Done and on leaving, not per keystroke: each save
            // also writes the iCloud mirror.
            .onChange(of: name) { _, new in
                guard new.contains("\n") else { return }
                name = new.replacingOccurrences(of: "\n", with: "")
                nameFocused = false
                saveName()
            }
            .onSubmit(saveName)
    }

    private func saveName() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let profile = store.profile, trimmed != profile.name else { return }
        update { $0.name = trimmed }
    }

    // MARK: Personal

    private func personal(_ profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: "Personal")
            VESSRowGroup {
                menuRow(systemImage: "person.crop.square", title: "Sex", subtitle: "Used only to estimate energy needs", subtitleLineLimit: 3, value: Text(profile.sex.title), id: "profile.sex") {
                    ForEach(Sex.allCases, id: \.self) { sex in
                        Button { update { $0.sex = sex } } label: { Text(sex.title) }
                    }
                }
                edit(.year, "birthday.cake", "Year of birth", profile.dateOfBirth.map { String(calendar.component(.year, from: $0)) } ?? "—")
                edit(.height, "ruler", "Height", "\(VESSFormat.quantity(profile.heightCentimeters))\u{00A0}cm")
                menuRow(systemImage: "bolt.heart", title: "Activity level", value: Text(profile.activityLevel.title), id: "profile.activity") {
                    ForEach(ActivityLevel.allCases, id: \.self) { level in
                        Button { update { $0.activityLevel = level } } label: { Text(level.title) }
                    }
                }
                menuRow(systemImage: "scalemass", title: "Strength units", value: Text(unitTitle(profile.strengthWeightUnit ?? .kilograms)), id: "profile.units") {
                    ForEach(WeightUnit.allCases, id: \.self) { unit in
                        Button { update { $0.strengthWeightUnit = unit } } label: { Text(unitTitle(unit)) }
                    }
                }
            }
            .vessHairlineBottom()
            ActivityFootnote(text: Text("These help estimate your energy needs. Changing them won't change your targets; Goals suggests new ones you can apply."))
        }
    }

    private func unitTitle(_ unit: WeightUnit) -> LocalizedStringResource {
        unit == .kilograms ? "Kilograms (kg)" : "Pounds (lb)"
    }

    // MARK: Account

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: VESSRowCard.headerBelow) {
            VESSSectionHeader(title: "Account")
            VESSRowGroup {
                if let session = account.session {
                    VESSListRow(
                        systemImage: session.provider == "apple" ? "apple.logo" : "envelope",
                        title: Text(session.provider == "apple" ? "Sign in with Apple" : "Email"),
                        subtitle: session.email.map { Text(verbatim: $0) },
                        showsChevron: false
                    )
                    .accessibilityIdentifier("profile.identity")
                    Button { Task { await account.signOut() } } label: {
                        VESSListRow(systemImage: "rectangle.portrait.and.arrow.right", title: Text("Sign out"), showsChevron: false).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile.signOut")
                    NavigationLink(value: ProfileRoute.account) {
                        VESSListRow(systemImage: "trash", title: Text("Delete account and data"))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile.deleteAccount")
                } else {
                    NavigationLink(value: ProfileRoute.account) {
                        VESSListRow(systemImage: "person.crop.circle", title: Text("Sign in"), subtitle: Text("Needed only for Coach, photo estimates and AI Chef"), subtitleLineLimit: 3)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile.signIn")
                    NavigationLink(value: ProfileRoute.privacy) {
                        VESSListRow(systemImage: "trash", title: Text("Delete all data"))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile.deleteData")
                }
            }
            .vessHairlineBottom()
        }
    }

    // MARK: Rows

    private func edit(_ field: Field, _ systemImage: String, _ title: LocalizedStringResource, _ value: String) -> some View {
        Button { editing = field } label: {
            VESSListRow(systemImage: systemImage, title: Text(title), value: Text(verbatim: value))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile.\(field.rawValue)")
    }

    private func menuRow<Items: View>(systemImage: String, title: LocalizedStringResource, subtitle: LocalizedStringResource? = nil, subtitleLineLimit: Int = 1, value: Text, id: String, @ViewBuilder items: () -> Items) -> some View {
        Menu {
            items()
        } label: {
            // A subtitle may wrap (Sex) instead of ending in "…".
            VESSListRow(systemImage: systemImage, title: Text(title), subtitle: subtitle.map { Text($0) }, value: value, subtitleLineLimit: subtitleLineLimit)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    /// Saved at once, as on Body; Today and Goals read the saved profile.
    private func update(_ change: (inout UserProfile) -> Void) {
        guard var profile = store.profile else { return }
        change(&profile)
        do { try store.saveProfile(profile) } catch { showError = true }
    }

    /// Keeps the day and month; only the year changes (as on Body).
    private static func date(of birthday: Date?, inYear year: Int, calendar: Calendar) -> Date? {
        var parts = birthday.map { calendar.dateComponents([.month, .day], from: $0) } ?? DateComponents(month: 7, day: 1)
        parts.year = year
        return calendar.date(from: parts)
    }
}

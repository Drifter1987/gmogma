//
//  VersionHistoryView.swift
//  gmogma
//
//  The file's saved versions, with a preview and a restore action each.
//

import SwiftUI
import UIKit

struct VersionHistoryView: View {
    let design: DesignFile
    var onRestore: (UUID) -> Void

    @Environment(DesignStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var versions: [VersionRecord] = []
    @State private var selectedID: UUID?
    @State private var isNamingVersion = false
    @State private var versionName = ""

    var body: some View {
        VStack(spacing: 0) {
            grabber
            header
            list
            footer
        }
        .background(Theme.surface)
        .onAppear(perform: load)
        .alert("Save version", isPresented: $isNamingVersion) {
            TextField("Name", text: $versionName)
            Button("Cancel", role: .cancel) { versionName = "" }
            Button("Save") { saveVersion() }
        } message: {
            Text("Records the file as it is now, under a name you can find again.")
        }
    }

    // MARK: - Header

    private var grabber: some View {
        Capsule()
            .fill(Theme.outline)
            .frame(width: 38, height: 5)
            .padding(.top, 8)
            .padding(.bottom, 2)
    }

    private var header: some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Version history")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)

                Button {
                    dismiss()
                } label: {
                    Text("Done")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    // MARK: - List

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(sections, id: \.title) { section in
                    Text(section.title)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.top, 4)

                    ForEach(section.versions) { version in
                        row(version)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .overlay {
            if versions.isEmpty {
                VStack(spacing: 6) {
                    Text("No saved versions yet")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Edit the file and come back — versions are saved as you work.")
                        .font(GmFont.body)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 40)
                .allowsHitTesting(false)
            }
        }
    }

    private func row(_ version: VersionRecord) -> some View {
        let isSelected = selectedID == version.id

        return Button {
            selectedID = version.id
        } label: {
            HStack(spacing: 14) {
                thumbnail(version)

                VStack(alignment: .leading, spacing: 4) {
                    Text(version.label)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)

                    Text(timeText(version.createdAt))
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.textSecondary)
                }

                Spacer(minLength: 0)

                Menu {
                    Button {
                        selectedID = version.id
                        onRestore(version.id)
                        dismiss()
                    } label: {
                        Label("Restore this version", systemImage: "arrow.uturn.backward")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 30, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Version options")
            }
            .padding(8)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.iris.opacity(0.18))
                }
            }
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.iris, lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func thumbnail(_ version: VersionRecord) -> some View {
        Group {
            if let data = version.preview, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Theme.previewBackdrop
                    .overlay(
                        Image(systemName: "rectangle.on.rectangle")
                            .font(.system(size: 18))
                            .foregroundStyle(Theme.textTertiary)
                    )
            }
        }
        .frame(width: 52, height: 52)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 10) {
            Button {
                versionName = ""
                isNamingVersion = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "bookmark")
                        .font(.system(size: 14, weight: .medium))
                    Text("Save version")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(Theme.iris)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Theme.outline, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Save the current state as a named version")

            Button {
                guard let selectedID else { return }
                onRestore(selectedID)
                dismiss()
            } label: {
                Text("Restore this version")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Theme.iris, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(selectedID == nil)
            .opacity(selectedID == nil ? 0.4 : 1)

            Text("Restoring saves the current state first.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 18)
    }

    // MARK: - Data

    private var sections: [(title: String, versions: [VersionRecord])] {
        var order: [String] = []
        var groups: [String: [VersionRecord]] = [:]

        for version in versions {
            let title = dayTitle(for: version.createdAt)
            if groups[title] == nil {
                order.append(title)
            }
            groups[title, default: []].append(version)
        }

        return order.map { ($0, groups[$0] ?? []) }
    }

    private func dayTitle(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }

        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM"
        return formatter.string(from: date)
    }

    private func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }

    private func load() {
        versions = store.versions(for: design.id)
        if selectedID == nil {
            selectedID = versions.first?.id
        }
    }

    /// Records the file as it is now under the name the alert asked for.
    private func saveVersion() {
        let trimmed = versionName.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = trimmed.isEmpty ? "Saved version" : trimmed

        guard let record = store.recordVersion(
            design,
            label: label,
            preview: DesignThumbnail.pngData(for: design)
        ) else { return }

        versions = store.versions(for: design.id)
        selectedID = record.id
        versionName = ""
    }
}

#Preview {
    VersionHistoryView(design: DesignStore.starterDesigns()[0], onRestore: { _ in })
        .environment(DesignStore(persistenceEnabled: false))
        .preferredColorScheme(.dark)
}

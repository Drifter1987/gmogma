//
//  SettingsView.swift
//  gmogma
//
//  App-wide settings, reached from the ⋯ menu on Recents.
//

import SwiftUI

struct SettingsView: View {
    @Environment(SettingsStore.self) private var settingsStore
    @Environment(DesignStore.self) private var designStore
    @Environment(\.dismiss) private var dismiss

    @State private var storageBytes = 0
    @State private var newPaletteColor = Color(hex: 0x7B61FF)
    @State private var renamingPaletteID: UUID?
    @State private var paletteName = ""

    private var settings: AppSettings {
        settingsStore.settings
    }

    var body: some View {
        VStack(spacing: 0) {
            grabber
            header

            ScrollView {
                VStack(spacing: 0) {
                    sectionLabel("New designs")
                    canvasSizeRow
                    backgroundRow

                    sectionLabel("Canvas")
                    toggleRow("Show pixel grid", isOn: pixelGridBinding)
                    toggleRow("Show rulers", isOn: rulersBinding)

                    sectionLabel("Snapping")
                    toggleRow("Snap to layers and frames", isOn: layersSnapBinding)
                    toggleRow("Snap to guides", isOn: guidesSnapBinding)
                    toggleRow("Snap to pixel grid", isOn: snapBinding)

                    sectionLabel("Home")
                    defaultViewRow
                    sortRow

                    sectionLabel("Palette")
                    paletteRows

                    sectionLabel("About")
                    valueRow("Version", value: appVersion)
                    valueRow("Storage used", value: storageText)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .background(Theme.surface)
        .onAppear {
            storageBytes = designStore.storageUsage()
        }
        .alert("Rename colour", isPresented: renameAlertBinding) {
            TextField("Name", text: $paletteName)
            Button("Cancel", role: .cancel) {
                renamingPaletteID = nil
            }
            Button("Save") {
                savePaletteName()
            }
        }
    }

    // MARK: - Header

    private var grabber: some View {
        Capsule()
            .fill(Theme.outline)
            .frame(width: 38, height: 5)
            .padding(.top, 8)
            .padding(.bottom, 10)
    }

    private var header: some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Settings")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)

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
        .padding(.bottom, 4)
    }

    // MARK: - Rows

    private func sectionLabel(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 20)
            .padding(.bottom, 6)
    }

    private func rowContainer<Content: View>(
        _ title: String,
        @ViewBuilder trailing: () -> Content
    ) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 16))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 0)

            trailing()
        }
        .frame(height: 50)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
        .contentShape(Rectangle())
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.textTertiary)
    }

    private var valueText: some View {
        Text(sizeText)
            .font(.system(size: 16))
            .foregroundStyle(Theme.textSecondary)
    }

    private var canvasSizeRow: some View {
        Menu {
            ForEach(DevicePreset.all) { preset in
                Button {
                    settingsStore.settings.canvasWidth = preset.width
                    settingsStore.settings.canvasHeight = preset.height
                } label: {
                    if Int(settings.canvasWidth) == Int(preset.width),
                       Int(settings.canvasHeight) == Int(preset.height) {
                        Label("\(preset.name) — \(preset.sizeLabel)", systemImage: "checkmark")
                    } else {
                        Text("\(preset.name) — \(preset.sizeLabel)")
                    }
                }
            }
        } label: {
            rowContainer("Canvas size") {
                HStack(spacing: 10) {
                    valueText
                    chevron
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var backgroundRow: some View {
        rowContainer("Background") {
            HStack(spacing: 10) {
                ColorPicker("Background colour", selection: backgroundBinding, supportsOpacity: false)
                    .labelsHidden()
                    .frame(width: 24, height: 24)

                Text(settings.backgroundColor.hexString)
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        rowContainer(title) {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(Theme.iris)
        }
    }

    private var defaultViewRow: some View {
        Menu {
            ForEach(HomeLayout.allCases) { option in
                Button {
                    settingsStore.settings.homeLayout = option
                } label: {
                    if settings.homeLayout == option {
                        Label(option.title, systemImage: "checkmark")
                    } else {
                        Text(option.title)
                    }
                }
            }
        } label: {
            rowContainer("Default view") {
                HStack(spacing: 10) {
                    Text(settings.homeLayout.title)
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.textSecondary)
                    chevron
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var sortRow: some View {
        Menu {
            ForEach(HomeSort.allCases) { option in
                Button {
                    settingsStore.settings.homeSort = option
                } label: {
                    if settings.homeSort == option {
                        Label(option.rawValue, systemImage: "checkmark")
                    } else {
                        Text(option.rawValue)
                    }
                }
            }
        } label: {
            rowContainer("Sort by") {
                HStack(spacing: 10) {
                    Text(settings.homeSort.rawValue)
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.textSecondary)
                    chevron
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func valueRow(_ title: String, value: String) -> some View {
        rowContainer(title) {
            Text(value)
                .font(.system(size: 16))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    // MARK: - Palette

    private var paletteRows: some View {
        VStack(spacing: 0) {
            ForEach(settings.palette) { entry in
                paletteRow(entry)
            }

            if settings.palette.isEmpty {
                Text("Saved colours show in the properties sheet of any file.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
            }

            addPaletteRow
        }
    }

    private func paletteRow(_ entry: PaletteColor) -> some View {
        rowContainer(entry.name) {
            HStack(spacing: 12) {
                Button {
                    paletteName = entry.name
                    renamingPaletteID = entry.id
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 26, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Rename \(entry.name)")

                Button {
                    settingsStore.settings.palette.removeAll { $0.id == entry.id }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.danger)
                        .frame(width: 26, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(entry.name)")

                Circle()
                    .fill(entry.color.color)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().stroke(Theme.outline, lineWidth: 1))
            }
        }
    }

    private var addPaletteRow: some View {
        HStack(spacing: 12) {
            ColorPicker("Add colour", selection: $newPaletteColor, supportsOpacity: false)
                .font(.system(size: 16))
                .foregroundStyle(Theme.textPrimary)

            Spacer(minLength: 0)

            Button {
                settingsStore.settings.palette.append(
                    PaletteColor(
                        name: "Colour \(settings.palette.count + 1)",
                        color: RGBAColor(newPaletteColor)
                    )
                )
            } label: {
                Text("Add")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.iris)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Theme.outline, lineWidth: 1)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .frame(height: 50)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
    }

    private var renameAlertBinding: Binding<Bool> {
        Binding(
            get: { renamingPaletteID != nil },
            set: { showing in
                if !showing { renamingPaletteID = nil }
            }
        )
    }

    private func savePaletteName() {
        guard let id = renamingPaletteID,
              let index = settingsStore.settings.palette.firstIndex(where: { $0.id == id })
        else {
            renamingPaletteID = nil
            return
        }
        let trimmed = paletteName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            settingsStore.settings.palette[index].name = trimmed
        }
        renamingPaletteID = nil
    }

    // MARK: - Values

    private var sizeText: String {
        "\(Int(settings.canvasWidth.rounded())) × \(Int(settings.canvasHeight.rounded()))"
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var storageText: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(max(storageBytes, 0)))
    }

    // MARK: - Bindings

    private var pixelGridBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.showPixelGrid },
            set: { settingsStore.settings.showPixelGrid = $0 }
        )
    }

    private var snapBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.snapToPixelGrid },
            set: { settingsStore.settings.snapToPixelGrid = $0 }
        )
    }

    private var layersSnapBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.snapToLayers },
            set: { settingsStore.settings.snapToLayers = $0 }
        )
    }

    private var guidesSnapBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.snapToGuides },
            set: { settingsStore.settings.snapToGuides = $0 }
        )
    }

    private var rulersBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.showRulers },
            set: { settingsStore.settings.showRulers = $0 }
        )
    }

    private var backgroundBinding: Binding<Color> {
        Binding(
            get: { settingsStore.settings.backgroundColor.color },
            set: { newColor in
                var updated = RGBAColor(newColor)
                updated.alpha = 1
                settingsStore.settings.backgroundColor = updated
            }
        )
    }
}

#Preview {
    SettingsView()
        .environment(SettingsStore())
        .environment(DesignStore(persistenceEnabled: false))
        .preferredColorScheme(.dark)
}

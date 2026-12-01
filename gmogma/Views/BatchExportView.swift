//
//  BatchExportView.swift
//  gmogma
//
//  Picking several layers and handing them all to the share sheet at once.
//

import SwiftUI

struct BatchExportView: View {
    let design: DesignFile

    @Environment(\.dismiss) private var dismiss
    @AppStorage private var storedScale: Double
    @AppStorage private var storedFormat: String

    @State private var selected: Set<UUID>
    @State private var scale: Double = 2
    @State private var format: ExportFormat = .png
    @State private var isExporting = false
    @State private var sharedItems: [Any] = []
    @State private var isSharing = false
    @State private var didLoadPicks = false

    init(design: DesignFile) {
        self.design = design
        _storedScale = AppStorage(wrappedValue: 2, "batch.scale.\(design.id.uuidString)")
        _storedFormat = AppStorage(wrappedValue: ExportFormat.png.rawValue, "batch.format.\(design.id.uuidString)")

        let frames = design.layers.filter { $0.kind == .frame && !$0.isHidden }
        _selected = State(initialValue: Set(frames.map { $0.id }))
    }

    /// Frames first, then the layers that are not inside anything, so nothing is listed twice.
    private var items: [DesignLayer] {
        let frames = design.layers.filter { $0.kind == .frame && !$0.isHidden }
        let loose = design.layers.filter {
            $0.kind != .frame && $0.parentID == nil && !$0.isHidden
        }
        return frames + loose
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(spacing: 12) {
                    scaleRow
                    formatRow
                    list
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)

            footer
        }
        .background(Theme.surface)
        .onAppear(perform: loadPicks)
        .sheet(isPresented: $isSharing) {
            ShareSheet(items: sharedItems)
                .preferredColorScheme(.dark)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Export layers")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)

                Spacer(minLength: 0)

                Button("Done") {
                    dismiss()
                }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .buttonStyle(.plain)
            }

            HStack {
                Button("Select all") {
                    selected = Set(items.map { $0.id })
                }
                Spacer(minLength: 0)
                Button("None") {
                    selected.removeAll()
                }
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.iris)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }

    // MARK: - Controls

    private var scaleRow: some View {
        HStack(spacing: 8) {
            Text("Scale")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 54, alignment: .leading)

            ForEach([1.0, 2.0, 3.0], id: \.self) { value in
                Button {
                    scale = value
                } label: {
                    chip("\(Int(value))×", isOn: scale == value)
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)
        }
    }

    private var formatRow: some View {
        HStack(spacing: 8) {
            Text("Format")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 54, alignment: .leading)

            ForEach(ExportFormat.allCases) { value in
                Button {
                    format = value
                } label: {
                    chip(value.rawValue, isOn: format == value)
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)
        }
    }

    private func chip(_ text: String, isOn: Bool) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(isOn ? Color.white : Theme.textSecondary)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(
                isOn ? Theme.iris : Theme.field,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isOn ? Theme.iris : Theme.hairline, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - List

    private var list: some View {
        VStack(spacing: 6) {
            ForEach(items) { layer in
                Button {
                    if selected.contains(layer.id) {
                        selected.remove(layer.id)
                    } else {
                        selected.insert(layer.id)
                    }
                } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Theme.outline, lineWidth: 1)
                                .frame(width: 20, height: 20)

                            if selected.contains(layer.id) {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Theme.iris)
                                    .frame(width: 20, height: 20)

                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            Text(layer.name)
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)

                            Text("\(Int(layer.width)) × \(Int(layer.height))")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.textTertiary)
                                .monospacedDigit()
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 52)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(
                                selected.contains(layer.id) ? Theme.iris : Theme.hairline,
                                lineWidth: 1
                            )
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(layer.name), \(selected.contains(layer.id) ? "selected" : "not selected")")
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 8) {
            Button(action: export) {
                Text(exportTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Theme.iris, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(selected.isEmpty || isExporting)
            .opacity(selected.isEmpty || isExporting ? 0.5 : 1)

            Text("\(format.rawValue) · \(Int(scale))×")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 24)
        .background(Theme.surface)
    }

    private var exportTitle: String {
        if isExporting { return "Exporting…" }
        return selected.count == 1 ? "Export 1 layer" : "Export \(selected.count) layers"
    }

    // MARK: - Actions

    private func loadPicks() {
        guard !didLoadPicks else { return }
        didLoadPicks = true
        scale = storedScale
        format = ExportFormat(rawValue: storedFormat) ?? .png
    }

    private func export() {
        let picked = items.filter { selected.contains($0.id) }
        guard !picked.isEmpty else { return }

        isExporting = true
        let snapshot = design
        let chosenScale = scale
        let chosenFormat = format

        Task { @MainActor in
            var files: [Any] = []
            for layer in picked {
                let exported: ExportedFile?
                if chosenFormat == .pdf {
                    exported = DesignExporter.exportPDF(design: snapshot, layers: [layer])
                } else {
                    exported = DesignExporter.export(
                        design: snapshot,
                        layers: [layer],
                        scale: chosenScale,
                        format: chosenFormat
                    )
                }
                if let exported {
                    files.append(exported.url)
                }
            }

            isExporting = false
            guard !files.isEmpty else { return }

            storedScale = chosenScale
            storedFormat = chosenFormat.rawValue
            sharedItems = files
            isSharing = true
        }
    }
}

#Preview {
    BatchExportView(design: DesignStore.starterDesigns()[0])
        .preferredColorScheme(.dark)
}

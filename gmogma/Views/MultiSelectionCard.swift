//
//  MultiSelectionCard.swift
//  gmogma
//
//  The properties sheet for a selection of more than one layer.
//

import SwiftUI

struct MultiSelectionCard: View {
    let count: Int
    var onGroup: () -> Void
    var onDelete: () -> Void
    var onAlign: (AlignEdge) -> Void = { _ in }
    var onDistribute: (DistributeAxis) -> Void = { _ in }
    var onComponent: () -> Void = {}
    var onAutoLayout: () -> Void = {}
    var tidyColumnCount: Int = 3
    var onTidyColumnsChange: (Int) -> Void = { _ in }
    var onTidyUp: () -> Void = {}
    var exportScale: Double = 1
    var exportFormat: ExportFormat = .png
    var onExportScale: (Double) -> Void = { _ in }
    var onExportFormat: (ExportFormat) -> Void = { _ in }
    var onExport: () -> Void = {}

    private var canDistribute: Bool {
        count > 2
    }

    var body: some View {
        VStack(spacing: 9) {
            header
            alignRow
            distributeRow
            if count >= 3 {
                tidyRow
            }
            exportRow
            groupButton
            autoLayoutButton
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background(Theme.surface)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "square.on.square")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 18)

            Text(count == 1 ? "1 layer" : "\(count) layers")
                .font(GmFont.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            Spacer(minLength: 0)

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.danger)
                    .frame(width: 32, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete layers")
        }
    }

    private var autoLayoutButton: some View {
        Button(action: onAutoLayout) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.to.line")
                    .font(.system(size: 11, weight: .semibold))
                Text("Auto layout")
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(Theme.iris)
            .frame(maxWidth: .infinity)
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

    // MARK: - Alignment

    private var alignRow: some View {
        HStack(spacing: 4) {
            ForEach(AlignEdge.allCases) { edge in
                Button {
                    onAlign(edge)
                } label: {
                    AlignGlyph(edge: edge)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(edge.title)
            }
        }
    }

    private var distributeRow: some View {
        HStack(spacing: 4) {
            ForEach(DistributeAxis.allCases) { axis in
                Button {
                    onDistribute(axis)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: axis.symbolName)
                            .font(.system(size: 11, weight: .semibold))
                        Text(axis.title)
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(canDistribute ? Theme.textPrimary : Theme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!canDistribute)
                .accessibilityLabel(axis.accessibilityTitle)
            }
        }
    }

    // MARK: - Tidy up

    private var tidyRow: some View {
        HStack(spacing: 8) {
            Text("Tidy up")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, alignment: .leading)

            HStack(spacing: 0) {
                Button {
                    onTidyColumnsChange(max(tidyColumnCount - 1, 1))
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fewer columns")

                Text("\(tidyColumnCount)")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 24)

                Button {
                    onTidyColumnsChange(min(tidyColumnCount + 1, 8))
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("More columns")
            }
            .frame(height: 28)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )

            Text(tidyColumnCount == 1 ? "column" : "columns")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textTertiary)

            Spacer(minLength: 0)

            Button(action: onTidyUp) {
                Text("Tidy")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.iris)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Theme.outline, lineWidth: 1)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tidy the selection into a grid")
        }
    }

    // MARK: - Export

    private var exportRow: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach([1.0, 2.0, 3.0], id: \.self) { value in
                    Button {
                        onExportScale(value)
                    } label: {
                        if exportScale == value {
                            Label("\(Int(value))x", systemImage: "checkmark")
                        } else {
                            Text("\(Int(value))x")
                        }
                    }
                }
            } label: {
                exportMenuLabel("\(Int(exportScale))x")
            }
            .disabled(exportFormat == .pdf)

            Menu {
                ForEach(ExportFormat.allCases) { format in
                    Button {
                        onExportFormat(format)
                    } label: {
                        if exportFormat == format {
                            Label(format.rawValue, systemImage: "checkmark")
                        } else {
                            Text(format.rawValue)
                        }
                    }
                }
            } label: {
                exportMenuLabel(exportFormat.rawValue)
            }

            Button(action: onExport) {
                Text("Export selection")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(Theme.iris, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Export the selection as an image")
        }
    }

    private func exportMenuLabel(_ text: String) -> some View {
        HStack(spacing: 5) {
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)

            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    // MARK: - Group

    private var groupButton: some View {
        HStack(spacing: 6) {
            Button(action: onGroup) {
                Text("Group")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(Theme.iris, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(action: onComponent) {
                HStack(spacing: 5) {
                    Image(systemName: "diamond.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Create component")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(Theme.iris)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Theme.outline, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}

struct AlignGlyph: View {
    let edge: AlignEdge

    var body: some View {
        content
            .frame(width: 22, height: 18)
    }

    @ViewBuilder
    private var content: some View {
        switch edge {
        case .leading, .centerX, .trailing:
            let stackAlignment: Alignment = edge == .leading ? .leading : (edge == .trailing ? .trailing : .center)
            let barAlignment: HorizontalAlignment = edge == .leading ? .leading : (edge == .trailing ? .trailing : .center)

            ZStack(alignment: stackAlignment) {
                Rectangle()
                    .fill(Theme.iris)
                    .frame(width: 1.5, height: 16)
                VStack(alignment: barAlignment, spacing: 3) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Theme.textPrimary.opacity(0.9))
                        .frame(width: 14, height: 5)
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Theme.textPrimary.opacity(0.5))
                        .frame(width: 9, height: 5)
                }
            }

        case .top, .centerY, .bottom:
            let stackAlignment: Alignment = edge == .top ? .top : (edge == .bottom ? .bottom : .center)
            let barAlignment: VerticalAlignment = edge == .top ? .top : (edge == .bottom ? .bottom : .center)

            ZStack(alignment: stackAlignment) {
                Rectangle()
                    .fill(Theme.iris)
                    .frame(width: 16, height: 1.5)
                HStack(alignment: barAlignment, spacing: 3) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Theme.textPrimary.opacity(0.9))
                        .frame(width: 5, height: 14)
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Theme.textPrimary.opacity(0.5))
                        .frame(width: 5, height: 9)
                }
            }
        }
    }
}

#Preview {
    MultiSelectionCard(count: 3, onGroup: {}, onDelete: {})
        .preferredColorScheme(.dark)
}

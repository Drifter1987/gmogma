//
//  ShortcutsView.swift
//  gmogma
//
//  Every hardware keyboard shortcut, in one sheet.
//

import SwiftUI

struct ShortcutsView: View {
    @Environment(\.dismiss) private var dismiss

    private struct KeyRow: Identifiable {
        let id = UUID()
        let title: String
        let keys: String
    }

    private struct KeyGroup: Identifiable {
        let id = UUID()
        let title: String
        let rows: [KeyRow]
    }

    private let groups: [KeyGroup] = [
        KeyGroup(title: "Editing", rows: [
            KeyRow(title: "Nudge selection", keys: "↑ ↓ ← →"),
            KeyRow(title: "Nudge by 10", keys: "⇧ ↑ ↓ ← →"),
            KeyRow(title: "Delete", keys: "⌫"),
            KeyRow(title: "Undo", keys: "⌘ Z"),
            KeyRow(title: "Redo", keys: "⇧ ⌘ Z"),
            KeyRow(title: "Duplicate", keys: "⌘ D"),
            KeyRow(title: "Copy", keys: "⌘ C"),
            KeyRow(title: "Cut", keys: "⌘ X"),
            KeyRow(title: "Paste", keys: "⌘ V")
        ]),
        KeyGroup(title: "Arrange", rows: [
            KeyRow(title: "Group", keys: "⌘ G"),
            KeyRow(title: "Ungroup", keys: "⇧ ⌘ G"),
            KeyRow(title: "Bring forward", keys: "⌘ ]"),
            KeyRow(title: "Send backward", keys: "⌘ ["),
            KeyRow(title: "Bring to front", keys: "⇧ ⌘ ]"),
            KeyRow(title: "Send to back", keys: "⇧ ⌘ [")
        ]),
        KeyGroup(title: "Canvas", rows: [
            KeyRow(title: "Pan while held", keys: "Space + drag"),
            KeyRow(title: "Zoom in", keys: "+"),
            KeyRow(title: "Zoom out", keys: "−")
        ])
    ]

    var body: some View {
        VStack(spacing: 0) {
            grabber
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(group.title)
                                .font(GmFont.label)
                                .foregroundStyle(Theme.textSecondary)

                            VStack(spacing: 0) {
                                ForEach(group.rows) { row in
                                    HStack(spacing: 12) {
                                        Text(row.title)
                                            .font(.system(size: 15))
                                            .foregroundStyle(Theme.textPrimary)

                                        Spacer(minLength: 0)

                                        Text(row.keys)
                                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                                            .foregroundStyle(Theme.textSecondary)
                                            .padding(.horizontal, 8)
                                            .frame(height: 26)
                                            .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                    .stroke(Theme.hairline, lineWidth: 1)
                                            )
                                    }
                                    .frame(height: 40)
                                }
                            }
                        }
                    }

                    Text("Shortcuts need a hardware keyboard connected to your iPad.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textTertiary)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .background(Theme.surface)
    }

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
                Text("Keyboard shortcuts")
                    .font(.system(size: 26, weight: .bold))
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
        .padding(.bottom, 16)
    }
}

#Preview {
    ShortcutsView()
        .preferredColorScheme(.dark)
}

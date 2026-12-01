//
//  Components.swift
//  gmogma
//
//  Small pieces shared by the browser and the editor.
//

import SwiftUI
import UIKit

struct ChipLabel: View {
    let title: String
    var showsChevron: Bool = true

    var body: some View {
        HStack(spacing: 5) {
            Text(title)
                .font(GmFont.body)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            if showsChevron {
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 32)
        .background(Theme.ink, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.outline, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct TabLabel: View {
    let title: String
    let isActive: Bool

    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: isActive ? .medium : .regular))
            .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
            .padding(.horizontal, 13)
            .frame(height: 30)
            .background {
                if isActive {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Theme.surface)
                }
            }
            .overlay {
                if isActive {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Theme.outline, lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct ToolButton: View {
    let tool: EditorTool
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: tool.symbolName)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isActive ? Color.white : Theme.textSecondary)
                .frame(width: 46, height: 40)
                .background {
                    if isActive {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Theme.iris)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool.title)
    }
}

/// A layer drawn small, for its row in the layers panel.
struct LayerThumbnail: View {
    let layer: DesignLayer

    var body: some View {
        Canvas { context, size in
            var canvas = context
            canvas.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.previewBackdrop))

            let rect = layer.rect
            guard rect.width > 0, rect.height > 0 else { return }

            let scale = min(size.width / rect.width, size.height / rect.height)
            canvas.translateBy(
                x: (size.width - rect.width * scale) / 2,
                y: (size.height - rect.height * scale) / 2
            )
            canvas.scaleBy(x: scale, y: scale)
            canvas.translateBy(x: -rect.minX, y: -rect.minY)

            var snapshot = DesignFile()
            snapshot.pages = [DesignPage(name: "Preview", layers: [layer])]
            snapshot.currentPageID = snapshot.pages[0].id

            DesignRenderer.draw(layer: layer, design: snapshot, in: &canvas)
        }
    }
}

struct NumberField: View {
    let title: String
    @Binding var value: Double

    @State private var text: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 5) {
            Text(title)
                .font(GmFont.tiny)
                .foregroundStyle(Theme.textTertiary)
            TextField("0", text: $text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .tint(Theme.iris)
                .keyboardType(.decimalPad)
                .focused($isFocused)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .onAppear { text = NumberField.format(value) }
        .onChange(of: text) { _, newValue in
            if let parsed = Double(newValue.replacingOccurrences(of: ",", with: ".")) {
                value = parsed
            }
        }
        .onChange(of: value) { _, newValue in
            if !isFocused {
                let formatted = NumberField.format(newValue)
                if formatted != text {
                    text = formatted
                }
            }
        }
    }

    static func format(_ value: Double) -> String {
        if value == value.rounded() {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }
}

enum KeyboardDismiss {
    static func hide() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

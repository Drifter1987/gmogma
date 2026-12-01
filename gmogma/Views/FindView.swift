//
//  FindView.swift
//  gmogma
//
//  Search every layer on every page and jump the canvas to a result.
//

import SwiftUI

struct FindView: View {
    @Binding var design: DesignFile
    var onFocusLayer: (DesignLayer) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var selectedID: UUID?
    @FocusState private var isSearchFocused: Bool

    private struct FindResult: Identifiable {
        let id: UUID
        let pageID: UUID
        let pageName: String
        let parentName: String?
        let layer: DesignLayer
        let name: String
    }

    var body: some View {
        VStack(spacing: 0) {
            grabber
            header
            searchField
            countLine
            resultsList
        }
        .background(Theme.surface)
        .onAppear {
            DispatchQueue.main.async {
                isSearchFocused = true
            }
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
        HStack(alignment: .firstTextBaseline) {
            Text("Find")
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
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.textSecondary)

            TextField("", text: $query)
                .font(.system(size: 17))
                .foregroundStyle(Theme.textPrimary)
                .tint(Theme.iris)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isSearchFocused)
                .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    query = ""
                    isSearchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(Theme.textTertiary)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 20)
    }

    private var countLine: some View {
        HStack {
            Text(countText)
                .font(.system(size: 13))
                .foregroundStyle(Theme.textTertiary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    // MARK: - Results

    private var resultsList: some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                ForEach(results) { result in
                    Button {
                        focus(result)
                    } label: {
                        row(result)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .overlay {
            if results.isEmpty, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(spacing: 6) {
                    Text("No layers match “\(query)”")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Try a layer name, some of its text, or a type like text or frame.")
                        .font(GmFont.body)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 40)
                .allowsHitTesting(false)
            }
        }
    }

    private func row(_ result: FindResult) -> some View {
        let isSelected = selectedID == result.id

        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.field)
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: result.layer.kind.symbolName)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                )

            VStack(alignment: .leading, spacing: 3) {
                highlightedName(result.name)
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(1)

                Text(meta(for: result))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.iris.opacity(0.18))
            }
        }
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.iris, lineWidth: 1)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func highlightedName(_ name: String) -> Text {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let range = name.range(of: trimmed, options: .caseInsensitive)
        else {
            return Text(name).foregroundColor(Theme.textPrimary)
        }

        let prefix = String(name[name.startIndex..<range.lowerBound])
        let match = String(name[range])
        let suffix = String(name[range.upperBound...])

        return Text(prefix).foregroundColor(Theme.textPrimary)
            + Text(match).foregroundColor(Theme.iris)
            + Text(suffix).foregroundColor(Theme.textPrimary)
    }

    // MARK: - Search

    private var results: [FindResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var output: [FindResult] = []

        for page in design.pages {
            let layers = page.layers
            for layer in layers.reversed() {
                let name = layer.name

                if !trimmed.isEmpty {
                    let matchesName = name.lowercased().contains(trimmed)
                    let matchesText = layer.text.lowercased().contains(trimmed)
                    let matchesKind = layer.kind.displayName.lowercased().contains(trimmed)
                    guard matchesName || matchesText || matchesKind else { continue }
                }

                let parentName = layers.first { $0.id == layer.parentID }?.name
                output.append(
                    FindResult(
                        id: layer.id,
                        pageID: page.id,
                        pageName: page.name,
                        parentName: parentName,
                        layer: layer,
                        name: name
                    )
                )
            }
        }

        return output
    }

    private var countText: String {
        let results = self.results
        let pageCount = Set(results.map { $0.pageID }).count
        let resultLabel = results.count == 1 ? "1 result" : "\(results.count) results"
        let pageLabel = pageCount == 1 ? "1 page" : "\(pageCount) pages"
        return "\(resultLabel) · \(pageLabel)"
    }

    private func meta(for result: FindResult) -> String {
        if !result.layer.text.isEmpty {
            let snippet = result.layer.text
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return String(snippet.prefix(52))
        }

        if let parentName = result.parentName {
            return "\(parentName) · \(result.pageName)"
        }

        return result.pageName
    }

    private func focus(_ result: FindResult) {
        design.selectPage(result.pageID)
        selectedID = result.id
        onFocusLayer(result.layer)
    }
}

#Preview {
    FindView(
        design: .constant(DesignStore.starterDesigns()[0]),
        onFocusLayer: { _ in }
    )
    .preferredColorScheme(.dark)
}

//
//  LayersPanel.swift
//  gmogma
//
//  Pages and layers of the active page: the file's tree, with reorder, lock and visibility.
//

import SwiftUI
import PhotosUI

struct LayersPanel: View {
    @Binding var design: DesignFile
    @Binding var selection: [UUID]
    var showsCloseButton: Bool = true
    var onSelect: (DesignLayer) -> Void
    var onClose: () -> Void = {}
    var onWillChange: () -> Void = {}
    var onOpenComment: (UUID) -> Void = { _ in }
    var onApplyStyle: (UUID) -> Void = { _ in }
    var onUpdateStyle: (UUID) -> Void = { _ in }
    var onDeleteStyle: (UUID) -> Void = { _ in }

    @State private var editMode: EditMode = .inactive
    private enum RenameSubject: Identifiable {
        case layer(DesignLayer)
        case style(LayerStyle)
        case page(DesignPage)

        var id: UUID {
            switch self {
            case .layer(let layer): return layer.id
            case .style(let style): return style.id
            case .page(let page): return page.id
            }
        }

        var currentName: String {
            switch self {
            case .layer(let layer): return layer.name
            case .style(let style): return style.name
            case .page(let page): return page.name
            }
        }
    }

    @State private var renameTarget: RenameSubject?
    @State private var renameText = ""
    @State private var pagePendingDeletion: DesignPage?
    @State private var collapsed: Set<UUID> = []
    @State private var pickingImageFor: UUID?
    @State private var pickerItem: PhotosPickerItem?

    private var allRows: [LayerRowModel] {
        design.layerRows()
    }

    private var rows: [LayerRowModel] {
        guard !collapsed.isEmpty else { return allRows }
        var result: [LayerRowModel] = []
        var hiddenDepth: Int?
        for row in allRows {
            if let depth = hiddenDepth {
                if row.depth > depth {
                    continue
                }
                hiddenDepth = nil
            }
            result.append(row)
            if collapsed.contains(row.layer.id) {
                hiddenDepth = row.depth
            }
        }
        return result
    }

    private var activePageID: UUID? {
        design.currentPageID ?? design.pages.first?.id
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            pagesSection
            stylesSection
            assetsSection
            commentsSection
            layersHeader
            layersList
        }
        .background(Theme.surface)
        .photosPicker(isPresented: imagePickerPresented, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue, let target = pickingImageFor else { return }
            applyPickedImage(newValue, to: target)
        }
        .alert("Rename", isPresented: renamePresented, presenting: renameTarget) { subject in
            TextField("Name", text: $renameText)
            Button("Cancel", role: .cancel) { renameTarget = nil }
            Button("Save") {
                rename(subject, to: renameText)
                renameTarget = nil
            }
        }
        .alert(
            "Delete page",
            isPresented: pageDeletionPresented,
            presenting: pagePendingDeletion
        ) { page in
            Button("Cancel", role: .cancel) { pagePendingDeletion = nil }
            Button("Delete", role: .destructive) {
                deletePage(page)
                pagePendingDeletion = nil
            }
        } message: { page in
            Text("“\(page.name)” and everything on it will be removed. You can undo this.")
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(design.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                Text(design.currentPageName)
                    .font(.system(size: 10.5))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if showsCloseButton {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close layers")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(height: 46)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
    }

    // MARK: - Pages

    private var pagesSection: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("Pages")
                    .font(GmFont.label)
                    .foregroundStyle(Theme.textSecondary)

                Spacer(minLength: 0)

                Button(action: addPage) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add page")
            }
            .padding(.leading, 14)
            .padding(.trailing, 10)
            .padding(.top, 12)
            .padding(.bottom, 6)

            VStack(spacing: 2) {
                ForEach(design.pages) { page in
                    pageRow(page)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
    }

    private func pageRow(_ page: DesignPage) -> some View {
        let isActive = page.id == activePageID
        return Button {
            selectPage(page)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "doc")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isActive ? Theme.iris : Theme.textSecondary)
                    .frame(width: 14)

                Text(page.name)
                    .font(.system(size: 12.5, weight: isActive ? .medium : .regular))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background {
                if isActive {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Theme.iris.opacity(0.18))
                }
            }
            .overlay {
                if isActive {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Theme.iris, lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .draggable(pagePayload(for: page))
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first, let id = pageID(from: raw) else { return false }
            return movePage(id, to: page.id)
        }
        .contextMenu {
            Button {
                renameTarget = .page(page)
                renameText = page.name
            } label: {
                Label("Rename page", systemImage: "pencil")
            }

            Button {
                duplicatePage(page)
            } label: {
                Label("Duplicate page", systemImage: "plus.square.on.square")
            }

            Button(role: .destructive) {
                pagePendingDeletion = page
            } label: {
                Label("Delete page", systemImage: "trash")
            }
            .disabled(design.pages.count <= 1)
        }
    }

    private func pagePayload(for page: DesignPage) -> String {
        "page:\(page.id.uuidString)"
    }

    private func pageID(from payload: String) -> UUID? {
        guard payload.hasPrefix("page:") else { return nil }
        return UUID(uuidString: String(payload.dropFirst(5)))
    }

    /// Drops one page onto another's row, taking its place in the order.
    private func movePage(_ id: UUID, to targetID: UUID) -> Bool {
        guard id != targetID,
              let source = design.pages.firstIndex(where: { $0.id == id }),
              let target = design.pages.firstIndex(where: { $0.id == targetID })
        else { return false }

        onWillChange()
        let page = design.pages.remove(at: source)
        let insertion = source < target ? target - 1 : target
        design.pages.insert(page, at: min(max(insertion, 0), design.pages.count))
        return true
    }

    // MARK: - Styles

    @ViewBuilder
    private var stylesSection: some View {
        if !design.styles.isEmpty {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Text("Styles")
                        .font(GmFont.label)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 14)
                .padding(.trailing, 10)
                .padding(.top, 12)
                .padding(.bottom, 6)

                VStack(spacing: 2) {
                    ForEach(design.styles) { style in
                        styleRow(style)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.hairline).frame(height: 1)
            }
        }
    }

    private func styleRow(_ style: LayerStyle) -> some View {
        Button {
            onApplyStyle(style.id)
        } label: {
            HStack(spacing: 8) {
                Group {
                    if style.kind == .color {
                        Circle()
                            .fill((style.color ?? RGBAColor(hex: 0x6E5BFF)).color)
                            .frame(width: 14, height: 14)
                            .overlay(Circle().stroke(Theme.outline, lineWidth: 1))
                    } else {
                        Image(systemName: "textformat")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(width: 14)

                Text(style.name)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                Text(style.kind.title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(Theme.field.opacity(0.6), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                onUpdateStyle(style.id)
            } label: {
                Label("Update from selection", systemImage: "arrow.triangle.2.circlepath")
            }

            Button {
                renameTarget = .style(style)
                renameText = style.name
            } label: {
                Label("Rename", systemImage: "pencil")
            }

            Button(role: .destructive) {
                onDeleteStyle(style.id)
            } label: {
                Label("Delete style", systemImage: "trash")
            }
        }
    }

    // MARK: - Assets

    private var components: [DesignLayer] {
        allRows.filter { $0.layer.kind == .component }.map { $0.layer }
    }

    @ViewBuilder
    private var assetsSection: some View {
        if !components.isEmpty {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Text("Assets")
                        .font(GmFont.label)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 14)
                .padding(.trailing, 10)
                .padding(.top, 12)
                .padding(.bottom, 6)

                VStack(spacing: 2) {
                    ForEach(components) { component in
                        HStack(spacing: 8) {
                            Image(systemName: "diamond.fill")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Theme.iris)
                                .frame(width: 14)

                            Text(component.name)
                                .font(.system(size: 12.5))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)

                            Spacer(minLength: 0)

                            Image(systemName: "hand.draw")
                                .font(.system(size: 10))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(Theme.field.opacity(0.6), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .draggable(component.id.uuidString) {
                            HStack(spacing: 6) {
                                Image(systemName: "diamond.fill")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(Theme.iris)
                                Text(component.name)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.textPrimary)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(Theme.ink, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.hairline).frame(height: 1)
            }
        }
    }

    // MARK: - Comments

    private var currentComments: [CanvasComment] {
        let pageID = design.currentPageID ?? design.pages.first?.id
        return design.comments.filter { comment in
            guard let commentPage = comment.pageID else { return true }
            return commentPage == pageID
        }
    }

    @ViewBuilder
    private var commentsSection: some View {
        if !currentComments.isEmpty {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Text("Comments")
                        .font(GmFont.label)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 14)
                .padding(.trailing, 10)
                .padding(.top, 12)
                .padding(.bottom, 6)

                VStack(spacing: 2) {
                    ForEach(currentComments) { comment in
                        Button {
                            onOpenComment(comment.id)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: comment.isResolved ? "checkmark.circle" : "bubble.left.fill")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(comment.isResolved ? Theme.textTertiary : Theme.iris)
                                    .frame(width: 14)

                                Text(previewText(comment))
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(comment.isResolved ? Theme.textTertiary : Theme.textPrimary)
                                    .lineLimit(1)

                                Spacer(minLength: 0)

                                Text("#\(comment.number)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Theme.textTertiary)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(Theme.field.opacity(0.6), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.hairline).frame(height: 1)
            }
        }
    }

    private func previewText(_ comment: CanvasComment) -> String {
        if let text = comment.messages.first?.text, !text.isEmpty {
            return text.replacingOccurrences(of: "\n", with: " ")
        }
        return "Comment #\(comment.number)"
    }

    // MARK: - Layers header

    private var layersHeader: some View {
        HStack(spacing: 6) {
            Text("Layers")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)

            Spacer(minLength: 0)

            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    editMode = editMode.isEditing ? .inactive : .active
                }
            } label: {
                Image(systemName: editMode.isEditing ? "checkmark" : "arrow.up.arrow.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(editMode.isEditing ? Theme.iris : Theme.textSecondary)
                    .frame(width: 26, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(editMode.isEditing ? "Done reordering" : "Reorder layers")
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    // MARK: - Layers list

    private var layersList: some View {
        List {
            ForEach(rows) { row in
                layerRow(row)
                    .listRowInsets(EdgeInsets(
                        top: 2,
                        leading: 8 + CGFloat(row.depth) * 16,
                        bottom: 2,
                        trailing: 8
                    ))
                    .listRowBackground(Theme.surface)
                    .listRowSeparator(.hidden)
                    .moveDisabled(row.depth > 0 && !canReorder(row))
                    .contextMenu {
                        instanceMenu(for: row.layer)
                        imageMenu(for: row.layer)

                        Divider()

                        Button {
                            arrangeSelection(toFront: true, including: row.layer)
                        } label: {
                            Label("Bring to front", systemImage: "arrow.up.to.line")
                        }

                        Button {
                            arrangeSelection(toFront: false, including: row.layer)
                        } label: {
                            Label("Send to back", systemImage: "arrow.down.to.line")
                        }

                        Button {
                            stepSelection(forward: true, including: row.layer)
                        } label: {
                            Label("Bring forward", systemImage: "chevron.up")
                        }

                        Button {
                            stepSelection(forward: false, including: row.layer)
                        } label: {
                            Label("Send backward", systemImage: "chevron.down")
                        }

                        Divider()

                        Button {
                            rotateSelection(by: 90, including: row.layer)
                        } label: {
                            Label("Rotate 90° clockwise", systemImage: "rotate.right")
                        }

                        Button {
                            rotateSelection(by: -90, including: row.layer)
                        } label: {
                            Label("Rotate 90° counter-clockwise", systemImage: "rotate.left")
                        }

                        Button {
                            flipSelection(horizontally: true, including: row.layer)
                        } label: {
                            Label("Flip horizontally", systemImage: "arrow.left.and.right")
                        }

                        Button {
                            flipSelection(horizontally: false, including: row.layer)
                        } label: {
                            Label("Flip vertically", systemImage: "arrow.up.and.down")
                        }

                        Divider()

                        Button {
                            copyLayers(including: row.layer)
                        } label: {
                            Label("Copy", systemImage: "doc.on.doc")
                        }

                        Button {
                            pasteLayers()
                        } label: {
                            Label("Paste", systemImage: "doc.on.clipboard")
                        }
                        .disabled(LayerClipboard.isEmpty)

                        Divider()

                        moveToPageMenu(including: row.layer)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            delete(row.layer)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }

                        Button {
                            toggleLock(row.layer)
                        } label: {
                            Label(row.layer.isLocked ? "Unlock" : "Lock",
                                  systemImage: row.layer.isLocked ? "lock.open" : "lock")
                        }
                        .tint(Theme.amber)

                        Button {
                            renameTarget = .layer(row.layer)
                            renameText = row.layer.name
                        } label: {
                            Label("Rename", systemImage: "pencil")
                        }
                        .tint(Theme.iris)
                    }
            }
            .onMove(perform: moveRows)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, $editMode)
        .overlay {
            if rows.isEmpty {
                Text("No layers yet")
                    .font(GmFont.body)
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
        }
    }

    /// The layer drawn small, or its type glyph when there is nothing to draw yet.
    @ViewBuilder
    private func layerThumbnail(_ layer: DesignLayer, isSelected: Bool) -> some View {
        if canPreview(layer) {
            LayerThumbnail(layer: layer)
                .frame(width: 18, height: 18)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(isSelected ? Theme.iris : Theme.outline, lineWidth: 1)
                )
                .opacity(layer.isHidden ? 0.55 : 1)
                .frame(width: 18, height: 26)
        } else {
            Image(systemName: layer.kind.symbolName)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(glyphColor(for: layer, isSelected: isSelected))
                .frame(width: 18, height: 26)
        }
    }

    private func canPreview(_ layer: DesignLayer) -> Bool {
        switch layer.kind {
        case .group, .instance:
            return false
        case .text:
            return !layer.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .stroke:
            return layer.points.count > 1
        case .frame, .rectangle, .ellipse, .line, .arrow, .star, .polygon, .sticky, .component:
            return layer.width > 0 && layer.height > 0
        }
    }

    private func layerRow(_ row: LayerRowModel) -> some View {
        let layer = row.layer
        let isSelected = selection.contains(layer.id)
        let hasChildren = allRows.contains { $0.layer.parentID == layer.id }

        return HStack(spacing: 7) {
            if hasChildren {
                Button {
                    withAnimation(.snappy(duration: 0.18)) {
                        if collapsed.contains(layer.id) {
                            collapsed.remove(layer.id)
                        } else {
                            collapsed.insert(layer.id)
                        }
                    }
                } label: {
                    Image(systemName: collapsed.contains(layer.id) ? "chevron.right" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(width: 14, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(collapsed.contains(layer.id) ? "Expand layer" : "Collapse layer")
            } else {
                Spacer()
                    .frame(width: 14)
            }

            layerThumbnail(layer, isSelected: isSelected)

            Text(design.displayName(for: layer))
                .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                .foregroundStyle(layer.isHidden ? Theme.textTertiary : Theme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if !editMode.isEditing {
                Button {
                    toggleLock(layer)
                } label: {
                    Image(systemName: layer.isLocked ? "lock.fill" : "lock")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(layer.isLocked ? Theme.iris : Theme.textTertiary)
                        .frame(width: 24, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(layer.isLocked ? "Unlock layer" : "Lock layer")

                Button {
                    toggleHidden(layer)
                } label: {
                    Image(systemName: layer.isHidden ? "eye.slash" : "eye")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(layer.isHidden ? Theme.iris : Theme.textTertiary)
                        .frame(width: 24, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(layer.isHidden ? "Show layer" : "Hide layer")
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Theme.iris.opacity(0.16))
            }
        }
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Theme.iris, lineWidth: 1)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .onTapGesture {
            onSelect(layer)
        }
    }

    private func canReorder(_ row: LayerRowModel) -> Bool {
        guard let parentID = row.layer.parentID,
              let parent = design.layers.first(where: { $0.id == parentID })
        else { return row.depth == 0 }
        return parent.kind == .frame && parent.autoLayout != nil
    }

    // MARK: - Actions

    private func glyphColor(for layer: DesignLayer, isSelected: Bool) -> Color {
        if layer.kind == .component || layer.kind == .instance {
            return Theme.iris
        }
        return isSelected ? Theme.iris : Theme.textSecondary
    }

    @ViewBuilder
    private func instanceMenu(for layer: DesignLayer) -> some View {
        if layer.kind == .instance {
            Button {
                detach(layer)
            } label: {
                Label("Detach instance", systemImage: "diamond")
            }
        }
    }

    @ViewBuilder
    private func imageMenu(for layer: DesignLayer) -> some View {
        if layer.imageData != nil {
            Button {
                pickingImageFor = layer.id
            } label: {
                Label("Replace image…", systemImage: "photo")
            }
            Button(role: .destructive) {
                removeImage(layer)
            } label: {
                Label("Remove image", systemImage: "photo.badge.minus")
            }
        }
    }

    private var imagePickerPresented: Binding<Bool> {
        Binding(
            get: { pickingImageFor != nil },
            set: { isPresented in
                if !isPresented { pickingImageFor = nil }
            }
        )
    }

    private func copyLayers(including layer: DesignLayer) {
        let ids = selection.contains(layer.id) ? Set(selection) : Set([layer.id])
        LayerClipboard.copy(ids: ids, from: design.layers)
    }

    private func rotateSelection(by degrees: Double, including layer: DesignLayer) {
        prepareSelection(including: layer)
        guard !selection.isEmpty else { return }

        onWillChange()
        let ids = Set(selection)
        for index in design.layers.indices where ids.contains(design.layers[index].id) {
            design.layers[index].turn(by: degrees)
        }
    }

    /// Jumps the selection to the top or the bottom of its page, or of its parent.
    private func arrangeSelection(toFront: Bool, including layer: DesignLayer) {
        prepareSelection(including: layer)
        guard !selection.isEmpty else { return }

        onWillChange()
        design.arrange(ids: Set(selection), toFront: toFront)
    }

    /// Moves the selection one place forward or back among its siblings.
    private func stepSelection(forward: Bool, including layer: DesignLayer) {
        prepareSelection(including: layer)
        guard let id = selection.last,
              let index = design.layers.firstIndex(where: { $0.id == id })
        else { return }

        let target = forward ? index + 1 : index - 1
        guard design.layers.indices.contains(target) else { return }

        onWillChange()
        design.layers.swapAt(index, target)
    }

    private func flipSelection(horizontally: Bool, including layer: DesignLayer) {
        prepareSelection(including: layer)
        guard !selection.isEmpty else { return }

        onWillChange()
        let ids = Set(selection)
        for index in design.layers.indices where ids.contains(design.layers[index].id) {
            if horizontally {
                design.layers[index].flipsHorizontally.toggle()
            } else {
                design.layers[index].flipsVertically.toggle()
            }
        }
    }

    /// A menu opened on a row outside the selection acts on that row alone.
    private func prepareSelection(including layer: DesignLayer) {
        if !selection.contains(layer.id) {
            selection = [layer.id]
        }
    }

    @ViewBuilder
    private func moveToPageMenu(including layer: DesignLayer) -> some View {
        let targets = design.pages.filter { $0.id != activePageID }

        if !targets.isEmpty {
            Menu {
                ForEach(targets) { page in
                    Button(page.name) {
                        moveSelection(to: page, including: layer)
                    }
                }
            } label: {
                Label("Move to page", systemImage: "arrow.right.circle")
            }
        }
    }

    /// Sends the selection, with everything nested inside it, to another page.
    private func moveSelection(to page: DesignPage, including layer: DesignLayer) {
        prepareSelection(including: layer)
        guard !selection.isEmpty,
              design.pages.indices.contains(design.activePageIndex),
              let target = design.pages.firstIndex(where: { $0.id == page.id }),
              target != design.activePageIndex
        else { return }

        var movingIDs: Set<UUID> = []
        for layer in design.layers where selection.contains(layer.id) {
            movingIDs.insert(layer.id)
            for child in DesignFile.descendants(of: layer.id, in: design.layers) {
                movingIDs.insert(child.id)
            }
        }
        guard !movingIDs.isEmpty else { return }

        onWillChange()

        let moving = design.layers.filter { movingIDs.contains($0.id) }
        let remaining = design.layers.filter { !movingIDs.contains($0.id) }

        design.pages[design.activePageIndex].layers = remaining
        design.pages[target].layers.append(contentsOf: moving)
        selection = []
    }

    private func pasteLayers() {
        guard !LayerClipboard.isEmpty else { return }
        onWillChange()

        var updated = design
        let pasted = LayerClipboard.paste(into: &updated)
        guard !pasted.isEmpty else { return }

        design = updated
        selection = pasted
    }

    private func removeImage(_ layer: DesignLayer) {
        guard let index = design.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        onWillChange()
        design.layers[index].imageData = nil
    }

    private func applyPickedImage(_ item: PhotosPickerItem, to id: UUID) {
        Task { @MainActor in
            if let raw = try? await item.loadTransferable(type: Data.self),
               let prepared = ImageFill.downsampledData(from: raw),
               let index = design.layers.firstIndex(where: { $0.id == id }) {
                onWillChange()
                design.layers[index].imageData = prepared
            }
            pickerItem = nil
            pickingImageFor = nil
        }
    }

    private func detach(_ instance: DesignLayer) {
        guard instance.kind == .instance,
              let componentID = instance.componentID,
              let main = design.layers.first(where: { $0.id == componentID }),
              let instanceIndex = design.layers.firstIndex(where: { $0.id == instance.id })
        else { return }

        onWillChange()

        let source = main.rect
        let target = instance.rect
        let scaleX = source.width > 0 ? target.width / source.width : 1
        let scaleY = source.height > 0 ? target.height / source.height : 1
        let children = DesignFile.descendants(of: main.id, in: design.layers)

        design.layers.remove(at: instanceIndex)

        var detached: [DesignLayer] = []
        for child in children {
            var copy = child
            copy.id = UUID()
            copy.parentID = nil
            copy.x = instance.x + (child.x - source.minX) * scaleX
            copy.y = instance.y + (child.y - source.minY) * scaleY
            copy.width = child.width * scaleX
            copy.height = child.height * scaleY
            copy.points = child.points.map { point in
                CGPoint(
                    x: instance.x + (point.x - source.minX) * scaleX,
                    y: instance.y + (point.y - source.minY) * scaleY
                )
            }
            copy.componentID = child.kind == .instance ? child.componentID : nil
            detached.append(copy)
        }

        design.layers.insert(contentsOf: detached, at: instanceIndex)
        selection = detached.map { $0.id }
    }

    private var renamePresented: Binding<Bool> {
        Binding(
            get: { renameTarget != nil },
            set: { isPresented in
                if !isPresented { renameTarget = nil }
            }
        )
    }

    private func moveRows(from source: IndexSet, to destination: Int) {
        onWillChange()
        let displayRows = rows
        let moving = source.sorted().compactMap { index in
            displayRows.indices.contains(index) ? displayRows[index] : nil
        }
        guard moving.count == 1, let moved = moving.first else { return }

        let parentID = moved.layer.parentID
        if let parentID {
            guard let parent = design.layers.first(where: { $0.id == parentID }),
                  parent.kind == .frame,
                  parent.autoLayout != nil
            else { return }
        }

        var remaining: [LayerRowModel] = []
        for (index, row) in displayRows.enumerated() where !source.contains(index) {
            remaining.append(row)
        }

        let removedBefore = source.filter { $0 < destination }.count
        let insertIndex = min(max(destination - removedBefore, 0), remaining.count)
        remaining.insert(moved, at: insertIndex)

        let siblings = remaining.filter { $0.layer.parentID == parentID }.map { $0.layer.id }

        if let parentID {
            applyChildOrder(parentID: parentID, frontToBack: siblings)
        } else {
            // The panel reads front to back; the model stores bottom to top.
            design.reorderRoots(Array(siblings.reversed()))
        }

        design.reflowAutoLayout()
    }

    private func applyChildOrder(parentID: UUID, frontToBack: [UUID]) {
        let childIndices = design.layers.indices.filter { design.layers[$0].parentID == parentID }
        let ordered = frontToBack.reversed().compactMap { id in
            design.layers.first(where: { $0.id == id })
        }
        guard childIndices.count == ordered.count else { return }
        for (position, index) in childIndices.enumerated() {
            design.layers[index] = ordered[position]
        }
    }

    private func rename(_ subject: RenameSubject, to name: String) {
        onWillChange()
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)

        switch subject {
        case .layer(let layer):
            guard let index = design.layers.firstIndex(where: { $0.id == layer.id }) else { return }
            design.layers[index].name = trimmed.isEmpty ? "Layer" : trimmed
        case .page(let page):
            guard let index = design.pages.firstIndex(where: { $0.id == page.id }) else { return }
            design.pages[index].name = trimmed.isEmpty ? "Page \(index + 1)" : trimmed
        case .style(let style):
            guard let index = design.styles.firstIndex(where: { $0.id == style.id }) else { return }
            design.styles[index].name = trimmed.isEmpty ? "Style" : trimmed
        }
    }

    private func toggleLock(_ layer: DesignLayer) {
        onWillChange()
        guard let index = design.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        design.layers[index].isLocked.toggle()
    }

    private func toggleHidden(_ layer: DesignLayer) {
        onWillChange()
        guard let index = design.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        design.layers[index].isHidden.toggle()
        if design.layers[index].isHidden {
            selection.removeAll { $0 == layer.id }
        }
    }

    private func delete(_ layer: DesignLayer) {
        onWillChange()
        let removed = Set([layer.id] + DesignFile.descendants(of: layer.id, in: design.layers).map { $0.id })
        design.removeLayer(id: layer.id)
        selection.removeAll { removed.contains($0) }
    }

    private func selectPage(_ page: DesignPage) {
        design.selectPage(page.id)
        selection = []
        editMode = .inactive
    }

    private func addPage() {
        onWillChange()
        design.addPage()
        selection = []
        editMode = .inactive
    }

    private var pageDeletionPresented: Binding<Bool> {
        Binding(
            get: { pagePendingDeletion != nil },
            set: { isPresented in
                if !isPresented { pagePendingDeletion = nil }
            }
        )
    }

    /// Removes a page with its layers, and switches to its neighbour when it was the active one.
    private func deletePage(_ page: DesignPage) {
        guard design.pages.count > 1,
              let index = design.pages.firstIndex(where: { $0.id == page.id })
        else { return }

        onWillChange()

        let removedIDs = Set(page.layers.map { $0.id })
        let wasActive = page.id == activePageID

        design.pages.remove(at: index)
        design.comments.removeAll { $0.pageID == page.id }
        design.connections.removeAll { removedIDs.contains($0.fromID) || removedIDs.contains($0.toID) }
        design.prototypeLinks.removeAll { removedIDs.contains($0.fromID) || removedIDs.contains($0.toID) }

        if wasActive, !design.pages.isEmpty {
            let neighbour = min(max(index, 0), design.pages.count - 1)
            design.selectPage(design.pages[neighbour].id)
            selection = []
        }

        editMode = .inactive
    }

    /// Copies a page and everything on it, right below it in the order, and switches to the copy.
    private func duplicatePage(_ page: DesignPage) {
        guard let index = design.pages.firstIndex(where: { $0.id == page.id }) else { return }

        onWillChange()

        var idMap: [UUID: UUID] = [:]
        for layer in page.layers {
            idMap[layer.id] = UUID()
        }

        var copy = page
        copy.id = UUID()
        copy.name = "\(page.name) copy"
        copy.layers = page.layers.map { layer in
            var duplicated = layer
            duplicated.id = idMap[layer.id] ?? UUID()
            if let parentID = layer.parentID {
                duplicated.parentID = idMap[parentID]
            }
            return duplicated
        }

        design.pages.insert(copy, at: index + 1)
        design.selectPage(copy.id)
        selection = []
        editMode = .inactive
    }
}

#Preview {
    LayersPanel(
        design: .constant(DesignStore.starterDesigns()[0]),
        selection: .constant([]),
        onSelect: { _ in }
    )
    .frame(width: 300, height: 600)
    .preferredColorScheme(.dark)
}

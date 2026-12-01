//
//  EditorView.swift
//  gmogma
//
//  The design editor: top bar, layers panel, canvas, tool pill and inspector.
//

import SwiftUI
import UIKit
import PhotosUI
import Combine

struct EditorView: View {
    @Environment(DesignStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(SettingsStore.self) private var settingsStore

    @State private var design: DesignFile
    @State private var selection: [UUID] = []
    @State private var tool: EditorTool = .move
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var focus: CanvasFocus?
    @State private var focusToken = 0
    @State private var isPanelOpen = false
    @State private var isRenaming = false
    @State private var renameText = ""
    @State private var undoStack: [DesignFile] = []
    @State private var redoStack: [DesignFile] = []
    @State private var lastUndoStamp = Date.distantPast
    @State private var exportedFile: ExportedFile?
    @State private var toastText: String?
    @State private var isPresenting = false
    @State private var isFinding = false
    @State private var isShowingHistory = false
    @State private var didEdit = false
    @State private var threadCommentID: UUID?
    @State private var isSpaceHeld = false
    @State private var isShowingShortcuts = false
    @State private var viewCentre = CGPoint(x: 195, y: 422)
    @State private var tidyColumns = 3
    @State private var isPickingColor = false
    @State private var pickingImage: UIImage?
    @State private var recentColors: [RGBAColor] = []
    @State private var isCropping = false
    @State private var isPickingPhoto = false
    @State private var photoItem: PhotosPickerItem?
    @State private var pendingPhoto: Data?
    @State private var isShowingBackground = false
    @State private var isBatchExporting = false

    init(initialDesign: DesignFile) {
        _design = State(initialValue: initialDesign)
    }

    private var isRegularWidth: Bool {
        horizontalSizeClass == .regular
    }

    var body: some View {
        Group {
            if isRegularWidth {
                HStack(spacing: 0) {
                    LayersPanel(
                        design: $design,
                        selection: $selection,
                        showsCloseButton: false,
                        onSelect: selectFromPanel,
                        onWillChange: { recordUndo(coalescing: true) },
                        onOpenComment: { threadCommentID = $0 },
                        onApplyStyle: applyStyle,
                        onUpdateStyle: updateStyleFromSelection,
                        onDeleteStyle: deleteStyle
                    )
                    .frame(width: 272)

                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(width: 1)

                    editorContent
                }
            } else {
                editorContent
            }
        }
        .background(Theme.backdrop.ignoresSafeArea())
        .overlay { drawer }
        .background(
            KeyCommandCatcher(
                onCommand: handleKeyCommand,
                onSpaceChanged: { isHeld in
                    isSpaceHeld = isHeld
                }
            )
            .allowsHitTesting(false)
        )
        .dropDestination(for: String.self) { items, _ in
            placeComponentNearCentre(items)
        }
        .animation(.snappy(duration: 0.24), value: selection)
        .onChange(of: selection) { _, newSelection in
            let count = newSelection.count
            if count > 0 {
                tidyColumns = max(1, Int(ceil(Double(count).squareRoot())))
            }
            isCropping = false
        }
        .onChange(of: design) { _, newValue in
            store.update(newValue)
            didEdit = true
            reflowIfNeeded()

            if isCropping,
               let id = selection.first,
               !newValue.layers.contains(where: { $0.id == id && $0.imageData != nil }) {
                isCropping = false
            }
        }
        .onAppear {
            if store.versions(for: design.id).isEmpty {
                recordVersion(label: "Original")
            }
        }
        .onDisappear {
            store.update(design)
            if didEdit {
                recordVersion(label: "Autosaved")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.gmShake)) { _ in
            performUndo()
        }
        .overlay(alignment: .top) {
            if let toastText {
                Text(toastText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(Theme.ink, in: Capsule())
                    .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sheet(item: $exportedFile) { file in
            ShareSheet(items: exportShareItems(file))
                .onDisappear {
                    showToast("Exported \(file.label)")
                }
        }
        .fullScreenCover(isPresented: $isPresenting) {
            PresentView(design: design, startLayerID: selection.last)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $isFinding) {
            FindView(
                design: $design,
                onFocusLayer: { layer in
                    selection = [layer.id]
                    focusToken += 1
                    focus = CanvasFocus(rect: layer.rect, token: focusToken)
                }
            )
            .presentationDetents([.fraction(0.8), .large])
            .presentationDragIndicator(.hidden)
            .presentationBackground(Theme.surface)
            .presentationCornerRadius(24)
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $isShowingHistory) {
            VersionHistoryView(design: design, onRestore: restoreVersion)
                .environment(store)
                .presentationDetents([.fraction(0.86), .large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(Theme.surface)
                .presentationCornerRadius(24)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: threadPresented) {
            if let id = threadCommentID {
                CommentThreadView(
                    design: $design,
                    commentID: id,
                    onWillChange: { recordUndo(coalescing: true) }
                )
                .presentationDetents([.fraction(0.62), .large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(Theme.surface)
                .presentationCornerRadius(24)
                .preferredColorScheme(.dark)
            }
        }
        .sheet(isPresented: $isShowingShortcuts) {
            ShortcutsView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(Theme.surface)
                .presentationCornerRadius(24)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $isShowingBackground) {
            backgroundSheet
                .presentationDetents([.height(232)])
                .presentationDragIndicator(.hidden)
                .presentationBackground(Theme.surface)
                .presentationCornerRadius(24)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $isBatchExporting) {
            BatchExportView(design: design)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(Theme.surface)
                .presentationCornerRadius(24)
                .preferredColorScheme(.dark)
        }
        .alert("Rename design", isPresented: $isRenaming) {
            TextField("Name", text: $renameText)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                design.name = trimmed.isEmpty ? "Untitled design" : trimmed
            }
        }
    }

    // MARK: - Editor

    private var editorContent: some View {
        VStack(spacing: 0) {
            topBar

            ZStack(alignment: .bottom) {
                EditorCanvas(
                    design: $design,
                    selection: $selection,
                    tool: $tool,
                    zoom: $zoom,
                    pan: $pan,
                    focus: focus,
                    onWillChange: { recordUndo() },
                    onOpenComment: { threadCommentID = $0 },
                    isSpaceHeld: isSpaceHeld,
                    onViewportCentreChange: { centre in
                        viewCentre = centre
                    },
                    showsPixelGrid: settingsStore.settings.showPixelGrid,
                    snapsToLayers: settingsStore.settings.snapToLayers,
                    snapsToGuides: settingsStore.settings.snapToGuides,
                    snapsToPixelGrid: settingsStore.settings.snapToPixelGrid,
                    showsRulers: settingsStore.settings.showRulers,
                    isPickingColor: isPickingColor,
                    pickingImage: pickingImage,
                    onColorPicked: finishEyedropper,
                    isCroppingImage: isCropping,
                    pendingPhoto: pendingPhoto,
                    onPhotoPlaced: { pendingPhoto = nil },
                    onRequestPhoto: { isPickingPhoto = true }
                )
                toolPill

                if isPickingColor {
                    Text("Drag on the canvas to sample a colour, release to apply")
                        .font(GmFont.caption)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(Theme.ink.opacity(0.95), in: Capsule())
                        .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 10)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }

                if tool == .photo {
                    Text(pendingPhoto == nil
                         ? "Pick a photo, then tap the canvas"
                         : "Tap the canvas to place the photo")
                        .font(GmFont.caption)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(Theme.ink.opacity(0.95), in: Capsule())
                        .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 10)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }

                if isCropping {
                    Text("Drag to reposition the photo, pinch to zoom")
                        .font(GmFont.caption)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(Theme.ink.opacity(0.95), in: Capsule())
                        .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 10)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }

            if selection.count > 1 {
                MultiSelectionCard(
                    count: selection.count,
                    onGroup: groupSelection,
                    onDelete: deleteSelection,
                    onAlign: alignSelection,
                    onDistribute: distributeSelection,
                    onComponent: createComponentSelection,
                    onAutoLayout: wrapInAutoLayout,
                    tidyColumnCount: tidyColumns,
                    onTidyColumnsChange: { columns in tidyColumns = columns },
                    onTidyUp: tidyUpSelection,
                    exportScale: exportChoiceLayer?.exportScale ?? 1,
                    exportFormat: exportChoiceLayer?.exportFormat ?? .png,
                    onExportScale: setSelectionExportScale,
                    onExportFormat: setSelectionExportFormat,
                    onExport: exportMultipleSelection
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if let layerBinding = selectedLayerBinding {
                InspectorCard(
                    layer: layerBinding,
                    onDelete: deleteSelection,
                    onBeginChange: { recordUndo(coalescing: true) },
                    onExport: exportSelection,
                    onUngroup: ungroupSelection,
                    onCreateComponent: { createComponent(from: selection) },
                    frames: prototypeTargets,
                    prototypeLinks: selectedInteractions,
                    onAddInteraction: addInteraction,
                    onChangeInteraction: setInteractionTarget,
                    onRemoveInteraction: removeInteraction,
                    onMoveInteraction: moveInteraction,
                    onUpdateInteraction: updateInteraction,
                    onWrapInAutoLayout: wrapInAutoLayout,
                    onCreateStyle: { kind in createStyle(kind: kind) },
                    onCreatePresetFrame: { preset in addPresetFrame(preset) },
                    onStartEyedropper: startEyedropper,
                    recentColors: recentColors,
                    onApplyRecentColor: applyColor,
                    palette: settingsStore.settings.palette,
                    onApplyPaletteColor: { entry in applyColor(entry.color) },
                    isCropping: isCropping,
                    onToggleCrop: toggleImageCrop,
                    onResetCrop: resetImageCrop
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .photosPicker(isPresented: $isPickingPhoto, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, newValue in
            guard let newValue else { return }
            Task { @MainActor in
                if let raw = try? await newValue.loadTransferable(type: Data.self),
                   let prepared = ImageFill.downsampledData(from: raw) {
                    pendingPhoto = prepared
                    showToast("Tap the canvas to place the photo")
                }
                photoItem = nil
            }
        }
    }

    @ViewBuilder
    private var drawer: some View {
        if !isRegularWidth, isPanelOpen {
            ZStack(alignment: .leading) {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture { closePanel() }

                LayersPanel(
                    design: $design,
                    selection: $selection,
                    onSelect: selectFromPanel,
                    onClose: closePanel,
                    onWillChange: { recordUndo(coalescing: true) },
                    onOpenComment: { threadCommentID = $0 },
                    onApplyStyle: applyStyle,
                    onUpdateStyle: updateStyleFromSelection,
                    onDeleteStyle: deleteStyle
                )
                .frame(width: 306)
                .transition(.move(edge: .leading))
            }
            .transition(.opacity)
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 6) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 32, height: 34)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to files")

            if !isRegularWidth {
                Button {
                    togglePanel()
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(isPanelOpen ? Theme.iris : Theme.textSecondary)
                        .frame(width: 32, height: 34)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Layers")
            }

            Menu {
                Button {
                    isShowingHistory = true
                } label: {
                    Label("Version history", systemImage: "clock.arrow.circlepath")
                }

                Button {
                    isShowingShortcuts = true
                } label: {
                    Label("Keyboard shortcuts", systemImage: "keyboard")
                }

                if design.kind == .design {
                    Button {
                        isShowingBackground = true
                    } label: {
                        Label("Canvas background…", systemImage: "paintpalette")
                    }
                }

                Button {
                    isBatchExporting = true
                } label: {
                    Label("Batch export…", systemImage: "square.and.arrow.up.on.square")
                }

                Divider()

                Button {
                    renameText = design.name
                    isRenaming = true
                } label: {
                    Label("Rename", systemImage: "pencil")
                }

                Button {
                    store.duplicate(design.id)
                } label: {
                    Label("Duplicate", systemImage: "plus.square.on.square")
                }

                Button {
                    design.isStarred.toggle()
                } label: {
                    Label(design.isStarred ? "Remove from Starred" : "Star",
                          systemImage: design.isStarred ? "star.slash" : "star")
                }

                Divider()

                Button(role: .destructive) {
                    store.moveToTrash(design.id)
                    dismiss()
                } label: {
                    Label("Move to Trash", systemImage: "trash")
                }
            } label: {
                HStack(spacing: 4) {
                    Text(design.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            Spacer(minLength: 0)

            Button {
                isPresenting = true
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(prototypeFrames.isEmpty ? Theme.textTertiary : Theme.textPrimary)
                    .frame(width: 30, height: 34)
            }
            .buttonStyle(.plain)
            .disabled(prototypeFrames.isEmpty)
            .accessibilityLabel("Present")

            Button(action: performUndo) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(undoStack.isEmpty ? Theme.textTertiary : Theme.textPrimary)
                    .frame(width: 32, height: 34)
            }
            .buttonStyle(.plain)
            .disabled(undoStack.isEmpty)
            .accessibilityLabel("Undo")

            Button(action: performRedo) {
                Image(systemName: "arrow.uturn.forward")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(redoStack.isEmpty ? Theme.textTertiary : Theme.textPrimary)
                    .frame(width: 32, height: 34)
            }
            .buttonStyle(.plain)
            .disabled(redoStack.isEmpty)
            .accessibilityLabel("Redo")

            Button {
                isFinding = true
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Theme.iris, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Find layers")
        }
        .padding(.horizontal, 8)
        .frame(height: 50)
        .background(Theme.ink)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
    }

    // MARK: - Canvas background

    private var backgroundSheet: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Text("Canvas background")
                    .font(GmFont.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)

                Spacer(minLength: 0)

                Button {
                    isShowingBackground = false
                } label: {
                    Text("Done")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.iris)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                ColorPicker("Canvas background", selection: backgroundColorBinding, supportsOpacity: false)
                    .labelsHidden()
                    .frame(width: 32, height: 30)

                Text(design.backgroundColor.hexString)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)

                Spacer(minLength: 0)
            }

            Text("Sets the colour behind this file's artboard, in the canvas and in exports.")
                .font(GmFont.caption)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var backgroundColorBinding: Binding<Color> {
        Binding(
            get: { design.backgroundColor.color },
            set: { newColor in
                recordUndo(coalescing: true)
                var updated = RGBAColor(newColor)
                updated.alpha = 1
                design.backgroundColor = updated
            }
        )
    }

    // MARK: - Tool pill

    private var toolPill: some View {
        HStack(spacing: 2) {
            ForEach(EditorTool.tools(for: design.kind)) { item in
                if item == .rectangle {
                    shapeMenu
                } else {
                    ToolButton(tool: item, isActive: tool == item) {
                        withAnimation(.snappy(duration: 0.16)) {
                            tool = item
                        }
                        if item != .move {
                            selection = []
                        }
                        if item == .photo {
                            isPickingPhoto = true
                        }
                    }
                }
            }
        }
        .padding(4)
        .background(Theme.ink, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
        .padding(.bottom, 14)
    }

    private var shapeMenu: some View {
        let activeShape = tool.isShapeTool ? tool : .rectangle

        return Menu {
            ForEach(EditorTool.shapes) { shape in
                Button {
                    withAnimation(.snappy(duration: 0.16)) {
                        tool = shape
                    }
                    selection = []
                } label: {
                    Label(shape.title, systemImage: shape.symbolName)
                }
            }
        } label: {
            Image(systemName: activeShape.symbolName)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(tool.isShapeTool ? Color.white : Theme.textSecondary)
                .frame(width: 46, height: 40)
                .background {
                    if tool.isShapeTool {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Theme.iris)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(tool.isShapeTool ? Color.white.opacity(0.85) : Theme.textSecondary)
                        .padding(.trailing, 7)
                        .padding(.bottom, 6)
                }
                .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .accessibilityLabel("Shape tool, \(activeShape.title)")
    }

    // MARK: - History

    private func recordUndo(coalescing: Bool = false) {
        if coalescing, Date().timeIntervalSince(lastUndoStamp) < 0.6 {
            return
        }
        lastUndoStamp = Date()
        undoStack.append(design)
        if undoStack.count > 80 {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
    }

    private func performUndo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(design)
        design = previous
        validateSelection()
    }

    private func performRedo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(design)
        design = next
        validateSelection()
    }

    private func validateSelection() {
        let ids = Set(design.layers.map { $0.id })
        selection = selection.filter { ids.contains($0) }
    }

    // MARK: - Auto layout

    private func reflowIfNeeded() {
        var copy = design
        copy.fitTextLayers()
        copy.reflowAutoLayout()
        copy.fitTextLayers()
        if copy != design {
            design = copy
        }
    }

    private func wrapInAutoLayout() {
        let ids = selection
        guard !ids.isEmpty else { return }
        let members = design.layers.filter { ids.contains($0.id) }
        guard !members.isEmpty else { return }

        recordUndo()

        let bounds = members.reduce(CGRect.null) { $0.union($1.rect) }
        let padding: Double = 16
        let frame = DesignLayer(
            kind: .frame,
            name: nextFrameName(),
            x: Double(bounds.minX) - padding,
            y: Double(bounds.minY) - padding,
            width: Double(max(bounds.width, 1)) + padding * 2,
            height: Double(max(bounds.height, 1)) + padding * 2,
            fill: RGBAColor(hex: 0xFFFFFF),
            autoLayout: AutoLayout(direction: .column, gap: padding, padding: padding, alignment: .start)
        )

        let insertIndex = design.layers.firstIndex(where: { ids.contains($0.id) }) ?? design.layers.count
        design.layers.insert(frame, at: insertIndex)

        for id in ids {
            design.reparent(id, to: frame.id)
        }

        design.reflowAutoLayout()
        selection = [frame.id]
    }

    private func nextFrameName() -> String {
        let count = design.layers.filter { $0.kind == .frame }.count + 1
        return "Frame \(count)"
    }

    // MARK: - Tidy up

    private func tidyUpSelection() {
        let ids = selection
        guard ids.count > 1 else { return }

        let members = design.layers.filter { ids.contains($0.id) }
        guard members.count > 1 else { return }

        let bounds = members.reduce(CGRect.null) { $0.union($1.rect) }
        guard !bounds.isNull else { return }

        recordUndo()

        let gap = mostCommonGap(between: members)
        let columns = max(1, min(tidyColumns, members.count))
        let cellWidth = members.reduce(0) { max($0, $1.width) }
        let cellHeight = members.reduce(0) { max($0, $1.height) }

        for (index, member) in members.enumerated() {
            let column = index % columns
            let row = index / columns
            let targetX = bounds.minX + Double(column) * (cellWidth + gap)
            let targetY = bounds.minY + Double(row) * (cellHeight + gap)

            moveLayer(
                member.id,
                by: CGPoint(x: targetX - member.x, y: targetY - member.y)
            )
        }
    }

    private func mostCommonGap(between members: [DesignLayer]) -> Double {
        var counts: [Int: Int] = [:]

        let sortedByX = members.sorted { $0.x < $1.x }
        if sortedByX.count > 1 {
            for index in 1..<sortedByX.count {
                let gap = sortedByX[index].x - (sortedByX[index - 1].x + sortedByX[index - 1].width)
                let rounded = Int(gap.rounded())
                if rounded > 0 {
                    counts[rounded, default: 0] += 1
                }
            }
        }

        let sortedByY = members.sorted { $0.y < $1.y }
        if sortedByY.count > 1 {
            for index in 1..<sortedByY.count {
                let gap = sortedByY[index].y - (sortedByY[index - 1].y + sortedByY[index - 1].height)
                let rounded = Int(gap.rounded())
                if rounded > 0 {
                    counts[rounded, default: 0] += 1
                }
            }
        }

        guard let best = counts.max(by: { $0.value < $1.value }) else { return 16 }
        return Double(best.key)
    }

    // MARK: - Device presets

    private func addPresetFrame(_ preset: DevicePreset) {
        recordUndo()

        let frame = DesignLayer(
            kind: .frame,
            name: preset.name,
            x: Double(viewCentre.x) - preset.width / 2,
            y: Double(viewCentre.y) - preset.height / 2,
            width: preset.width,
            height: preset.height,
            fill: RGBAColor(hex: 0xFFFFFF),
            presetName: preset.name
        )

        design.layers.append(frame)
        selection = [frame.id]
    }

    // MARK: - Styles

    private func createStyle(kind: StyleKind) {
        guard let id = selection.last,
              let layer = design.layers.first(where: { $0.id == id })
        else { return }

        guard kind == .color || layer.kind == .text else { return }

        recordUndo()

        var style = LayerStyle(kind: kind)
        style.name = nextStyleName(kind: kind)

        if kind == .color {
            style.color = layer.fill
        } else {
            style.fontFamily = layer.fontFamily
            style.textWeight = layer.textWeight
            style.fontSize = layer.fontSize
            style.lineHeight = layer.lineHeight
            style.letterSpacing = layer.letterSpacing
            style.textAlignment = layer.textAlignment
        }

        design.styles.append(style)

        if let index = design.layers.firstIndex(where: { $0.id == id }) {
            design.applyStylePayload(style, toLayerAt: index)
        }

        showToast("Saved “\(style.name)”")
    }

    private func nextStyleName(kind: StyleKind) -> String {
        let count = design.styles.filter { $0.kind == kind }.count + 1
        return "\(kind.title) \(count)"
    }

    private func applyStyle(_ styleID: UUID) {
        guard let style = design.style(id: styleID) else { return }
        guard !selection.isEmpty else {
            showToast("Select a layer first")
            return
        }

        recordUndo()

        var applied = 0
        for id in selection {
            guard let index = design.layers.firstIndex(where: { $0.id == id }) else { continue }
            if style.kind == .text, design.layers[index].kind != .text { continue }
            design.applyStylePayload(style, toLayerAt: index)
            applied += 1
        }

        if applied == 0 {
            showToast("Text styles apply to text layers")
        }
    }

    private func updateStyleFromSelection(_ styleID: UUID) {
        guard let styleIndex = design.styles.firstIndex(where: { $0.id == styleID }) else { return }
        guard let layerID = selection.last,
              let layer = design.layers.first(where: { $0.id == layerID })
        else {
            showToast("Select a layer to copy from")
            return
        }

        if design.styles[styleIndex].kind == .text, layer.kind != .text {
            showToast("Copy typography from a text layer")
            return
        }

        recordUndo()

        switch design.styles[styleIndex].kind {
        case .color:
            design.styles[styleIndex].color = layer.fill
        case .text:
            design.styles[styleIndex].fontFamily = layer.fontFamily
            design.styles[styleIndex].textWeight = layer.textWeight
            design.styles[styleIndex].fontSize = layer.fontSize
            design.styles[styleIndex].lineHeight = layer.lineHeight
            design.styles[styleIndex].letterSpacing = layer.letterSpacing
            design.styles[styleIndex].textAlignment = layer.textAlignment
        }

        design.reapplyStyle(id: styleID)
        showToast("Style updated")
    }

    private func deleteStyle(_ styleID: UUID) {
        recordUndo()
        design.styles.removeAll { $0.id == styleID }
        for index in design.layers.indices where design.layers[index].styleID == styleID {
            design.layers[index].styleID = nil
        }
    }

    // MARK: - Hardware keyboard

    private func handleKeyCommand(_ command: EditorKeyCommand) {
        switch command {
        case .nudge(let dx, let dy):
            nudgeSelection(dx: dx, dy: dy)
        case .delete:
            deleteSelection()
        case .undo:
            performUndo()
        case .redo:
            performRedo()
        case .duplicate:
            duplicateSelection()
        case .copy:
            copySelection()
        case .cut:
            cutSelection()
        case .paste:
            pasteLayers()
        case .group:
            groupSelection()
        case .ungroup:
            ungroupSelection()
        case .bringForward:
            reorderSelection(forward: true)
        case .sendBackward:
            reorderSelection(forward: false)
        case .bringToFront:
            arrangeSelection(toFront: true)
        case .sendToBack:
            arrangeSelection(toFront: false)
        case .zoomIn:
            zoomBy(1.25)
        case .zoomOut:
            zoomBy(1 / 1.25)
        }
    }

    private func nudgeSelection(dx: Double, dy: Double) {
        guard !selection.isEmpty else { return }
        recordUndo(coalescing: true)
        for id in selection {
            moveLayer(id, by: CGPoint(x: dx, y: dy))
        }
    }

    private func duplicateSelection() {
        guard !selection.isEmpty else { return }
        recordUndo()

        var newIDs: [UUID] = []

        for id in selection {
            guard let source = design.layers.first(where: { $0.id == id }) else { continue }
            let subtree = [source] + DesignFile.descendants(of: id, in: design.layers)

            var idMap: [UUID: UUID] = [:]
            for layer in subtree {
                idMap[layer.id] = UUID()
            }

            for layer in subtree {
                var copy = layer
                copy.id = idMap[layer.id] ?? UUID()
                if let parentID = layer.parentID {
                    copy.parentID = idMap[parentID]
                }
                copy.x += 12
                copy.y += 12
                design.layers.append(copy)
            }

            if let newID = idMap[id] {
                newIDs.append(newID)
            }
        }

        selection = newIDs
    }

    private func copySelection() {
        guard !selection.isEmpty else { return }
        LayerClipboard.copy(ids: Set(selection), from: design.layers)
    }

    private func cutSelection() {
        guard !selection.isEmpty else { return }
        LayerClipboard.copy(ids: Set(selection), from: design.layers)
        deleteSelection()
    }

    private func pasteLayers() {
        guard !LayerClipboard.isEmpty else { return }
        recordUndo()

        var updated = design
        let pasted = LayerClipboard.paste(into: &updated)
        guard !pasted.isEmpty else { return }

        design = updated
        selection = pasted
    }

    private func reorderSelection(forward: Bool) {
        guard let id = selection.last,
              let index = design.layers.firstIndex(where: { $0.id == id })
        else { return }

        let target = forward ? index + 1 : index - 1
        guard design.layers.indices.contains(target) else { return }

        recordUndo()
        design.layers.swapAt(index, target)
    }

    private func arrangeSelection(toFront: Bool) {
        guard !selection.isEmpty else { return }
        recordUndo()
        design.arrange(ids: Set(selection), toFront: toFront)
    }

    private func zoomBy(_ factor: CGFloat) {
        zoom = min(max(zoom * factor, 0.35), 6)
    }

    // MARK: - Comments

    private var threadPresented: Binding<Bool> {
        Binding(
            get: { threadCommentID != nil },
            set: { isPresented in
                if !isPresented { threadCommentID = nil }
            }
        )
    }

    // MARK: - Versions

    private func recordVersion(label: String) {
        let snapshot = design
        Task { @MainActor in
            let preview = DesignThumbnail.pngData(for: snapshot)
            store.recordVersion(snapshot, label: label, preview: preview)
        }
    }

    private func restoreVersion(_ versionID: UUID) {
        guard let snapshot = store.snapshot(for: design.id, versionID: versionID) else {
            showToast("That version could not be opened")
            return
        }

        recordVersion(label: "Before restore")

        design = snapshot
        selection = []
        undoStack.removeAll()
        redoStack.removeAll()
        showToast("Version restored")
    }

    // MARK: - Prototype

    private var prototypeFrames: [DesignLayer] {
        design.layers.filter { $0.kind == .frame && !$0.isHidden }
    }

    /// The interactions the selected frame or hotspot carries, in order.
    private var selectedInteractions: [PrototypeLink] {
        guard let id = selection.last else { return [] }
        return design.prototypeLinks.filter { $0.fromID == id }
    }

    private var prototypeTargets: [DesignLayer] {
        guard let id = selection.last else { return [] }
        return prototypeFrames.filter { $0.id != id }
    }

    private func addInteraction() {
        guard let fromID = selection.last,
              let frame = design.layers.first(where: { $0.id == fromID && $0.kind == .frame }),
              let target = prototypeTargets.first
        else { return }

        recordUndo()

        design.prototypeLinks.append(
            PrototypeLink(
                fromID: fromID,
                toID: target.id,
                triggerRect: CGRect(x: 0, y: 0, width: frame.width, height: frame.height)
            )
        )
    }

    private func setInteractionTarget(_ linkID: UUID, to targetID: UUID) {
        guard let index = design.prototypeLinks.firstIndex(where: { $0.id == linkID }) else { return }
        recordUndo()
        design.prototypeLinks[index].toID = targetID
    }

    private func updateInteraction(_ link: PrototypeLink) {
        guard let index = design.prototypeLinks.firstIndex(where: { $0.id == link.id }) else { return }
        recordUndo(coalescing: true)
        design.prototypeLinks[index] = link
    }

    private func removeInteraction(_ linkID: UUID) {
        guard design.prototypeLinks.contains(where: { $0.id == linkID }) else { return }
        recordUndo()
        design.prototypeLinks.removeAll { $0.id == linkID }
    }

    private func moveInteraction(_ linkID: UUID, before targetID: UUID) {
        guard linkID != targetID,
              let fromIndex = design.prototypeLinks.firstIndex(where: { $0.id == linkID }),
              let targetIndex = design.prototypeLinks.firstIndex(where: { $0.id == targetID })
        else { return }

        recordUndo()
        let link = design.prototypeLinks.remove(at: fromIndex)
        let insertAt = fromIndex < targetIndex ? targetIndex - 1 : targetIndex
        design.prototypeLinks.insert(link, at: min(insertAt, design.prototypeLinks.count))
    }

    // MARK: - Components

    private func createComponent(from ids: [UUID]) {
        guard !ids.isEmpty else { return }
        let members = design.layers.filter { ids.contains($0.id) }
        guard !members.isEmpty else { return }

        recordUndo()

        let bounds = members.reduce(CGRect.null) { $0.union($1.rect) }
        let component = DesignLayer(
            kind: .component,
            name: nextComponentName(),
            x: Double(bounds.minX),
            y: Double(bounds.minY),
            width: Double(max(bounds.width, 1)),
            height: Double(max(bounds.height, 1)),
            fill: RGBAColor(hex: 0xFFFFFF)
        )

        let insertIndex = design.layers.firstIndex(where: { ids.contains($0.id) }) ?? design.layers.count
        design.layers.insert(component, at: insertIndex)

        for id in ids {
            design.reparent(id, to: component.id)
        }

        selection = [component.id]
    }

    private func createComponentSelection() {
        createComponent(from: selection)
    }

    private func nextComponentName() -> String {
        let count = design.layers.filter { $0.kind == .component }.count + 1
        return "Component \(count)"
    }

    // MARK: - Align and distribute

    private var selectedLayersSnapshot: [DesignLayer] {
        design.layers.filter { selection.contains($0.id) }
    }

    private func alignSelection(_ edge: AlignEdge) {
        let members = selectedLayersSnapshot
        guard members.count > 1 else { return }

        let bounds = members.reduce(CGRect.null) { $0.union($1.rect) }
        guard !bounds.isNull else { return }

        recordUndo()

        for member in members {
            var delta = CGPoint.zero
            switch edge {
            case .leading:
                delta.x = bounds.minX - member.x
            case .centerX:
                delta.x = bounds.midX - (member.x + member.width / 2)
            case .trailing:
                delta.x = bounds.maxX - (member.x + member.width)
            case .top:
                delta.y = bounds.minY - member.y
            case .centerY:
                delta.y = bounds.midY - (member.y + member.height / 2)
            case .bottom:
                delta.y = bounds.maxY - (member.y + member.height)
            }

            if delta != .zero {
                moveLayer(member.id, by: delta)
            }
        }
    }

    private func distributeSelection(_ axis: DistributeAxis) {
        let members = selectedLayersSnapshot
        guard members.count > 2 else { return }

        recordUndo()

        switch axis {
        case .horizontal:
            let sorted = members.sorted { $0.x < $1.x }
            guard let first = sorted.first, let last = sorted.last else { return }

            let span = (last.x + last.width) - first.x
            let totalWidth = sorted.reduce(0) { $0 + $1.width }
            let gap = (span - totalWidth) / Double(sorted.count - 1)

            var cursor = first.x
            for (index, layer) in sorted.enumerated() {
                if index != 0 {
                    moveLayer(layer.id, by: CGPoint(x: cursor - layer.x, y: 0))
                }
                cursor += layer.width + gap
            }

        case .vertical:
            let sorted = members.sorted { $0.y < $1.y }
            guard let first = sorted.first, let last = sorted.last else { return }

            let span = (last.y + last.height) - first.y
            let totalHeight = sorted.reduce(0) { $0 + $1.height }
            let gap = (span - totalHeight) / Double(sorted.count - 1)

            var cursor = first.y
            for (index, layer) in sorted.enumerated() {
                if index != 0 {
                    moveLayer(layer.id, by: CGPoint(x: 0, y: cursor - layer.y))
                }
                cursor += layer.height + gap
            }
        }
    }

    private func moveLayer(_ id: UUID, by delta: CGPoint) {
        guard let index = design.layers.firstIndex(where: { $0.id == id }) else { return }
        design.layers[index].x += Double(delta.x)
        design.layers[index].y += Double(delta.y)

        let childIDs = Set(DesignFile.descendants(of: id, in: design.layers).map { $0.id })
        for childIndex in design.layers.indices where childIDs.contains(design.layers[childIndex].id) {
            design.layers[childIndex].x += Double(delta.x)
            design.layers[childIndex].y += Double(delta.y)
        }
    }

    private func placeComponentNearCentre(_ items: [String]) -> Bool {
        guard let raw = items.first else { return false }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let id = UUID(uuidString: trimmed),
              let main = design.layers.first(where: { $0.id == id && $0.kind == .component })
        else { return false }

        recordUndo()

        let instance = DesignLayer(
            kind: .instance,
            name: main.name,
            x: design.canvasWidth / 2 - main.width / 2,
            y: design.canvasHeight / 2 - main.height / 2,
            width: main.width,
            height: main.height,
            fill: main.fill,
            cornerRadius: main.cornerRadius,
            componentID: main.id
        )

        design.layers.append(instance)
        selection = [instance.id]
        closePanel()
        return true
    }

    // MARK: - Grouping

    private func groupSelection() {
        let ids = selection
        guard ids.count > 1 else { return }
        let members = design.layers.filter { ids.contains($0.id) }
        guard !members.isEmpty else { return }

        recordUndo()

        let bounds = members.reduce(CGRect.null) { $0.union($1.rect) }
        let group = DesignLayer(
            kind: .group,
            name: nextGroupName(),
            x: Double(bounds.minX),
            y: Double(bounds.minY),
            width: Double(max(bounds.width, 1)),
            height: Double(max(bounds.height, 1)),
            fill: RGBAColor(hex: 0xFFFFFF)
        )

        let insertIndex = design.layers.firstIndex(where: { ids.contains($0.id) }) ?? design.layers.count
        design.layers.insert(group, at: insertIndex)

        for id in ids {
            design.reparent(id, to: group.id)
        }

        selection = [group.id]
    }

    private func ungroupSelection() {
        guard let id = selection.last,
              let group = design.layers.first(where: { $0.id == id }),
              group.kind == .group
        else { return }

        recordUndo()

        let parentID = group.parentID
        let children = DesignFile.descendants(of: group.id, in: design.layers)
        design.layers.removeAll { $0.id == group.id }

        for child in children {
            guard let index = design.layers.firstIndex(where: { $0.id == child.id }) else { continue }
            design.layers[index].parentID = parentID
        }

        design.connections.removeAll { $0.fromID == group.id || $0.toID == group.id }
        selection = children.map { $0.id }
    }

    private func nextGroupName() -> String {
        let count = design.layers.filter { $0.kind == .group }.count + 1
        return "Group \(count)"
    }

    // MARK: - Export

    /// The layer whose export picks a multi-selection shows: the first selected
    /// one, so the choice is remembered inside the file itself.
    private var exportChoiceLayer: DesignLayer? {
        for id in selection {
            if let layer = design.layers.first(where: { $0.id == id }) { return layer }
        }
        return nil
    }

    private func setSelectionExportScale(_ value: Double) {
        recordUndo(coalescing: true)
        for id in selection {
            guard let index = design.layers.firstIndex(where: { $0.id == id }) else { continue }
            design.layers[index].exportScale = value
        }
    }

    private func setSelectionExportFormat(_ value: ExportFormat) {
        recordUndo(coalescing: true)
        for id in selection {
            guard let index = design.layers.firstIndex(where: { $0.id == id }) else { continue }
            design.layers[index].exportFormat = value
        }
    }

    private func exportMultipleSelection() {
        let snapshot = design
        let layers = selection.compactMap { id in snapshot.layers.first(where: { $0.id == id }) }
        guard !layers.isEmpty else { return }
        let scale = layers.first?.exportScale ?? 1
        let format = layers.first?.exportFormat ?? .png

        Task { @MainActor in
            let exported = format == .pdf
                ? DesignExporter.exportPDF(design: snapshot, layers: layers)
                : DesignExporter.export(design: snapshot, layers: layers, scale: scale, format: format)
            if let exported {
                exportedFile = exported
            } else {
                showToast("Couldn't export the selection")
            }
        }
    }

    private func exportSelection() {
        guard let id = selection.last, let layer = design.layers.first(where: { $0.id == id }) else { return }
        let snapshot = design

        if layer.exportFormat == .pdf {
            Task { @MainActor in
                if let exported = DesignExporter.exportPDF(design: snapshot) {
                    exportedFile = exported
                } else {
                    showToast("Add a frame to export a page")
                }
            }
            return
        }

        Task { @MainActor in
            if let exported = DesignExporter.export(design: snapshot, layer: layer) {
                exportedFile = exported
            } else {
                showToast("Couldn't export this layer")
            }
        }
    }

    private func exportShareItems(_ file: ExportedFile) -> [Any] {
        var items: [Any] = []
        if let image = file.image {
            items.append(image)
        }
        items.append(file.url)
        return items
    }

    private func showToast(_ text: String) {
        withAnimation(.snappy(duration: 0.2)) {
            toastText = text
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.snappy(duration: 0.2)) {
                if toastText == text {
                    toastText = nil
                }
            }
        }
    }

    // MARK: - Panel

    private func togglePanel() {
        withAnimation(.snappy(duration: 0.22)) {
            isPanelOpen.toggle()
        }
    }

    private func closePanel() {
        withAnimation(.snappy(duration: 0.22)) {
            isPanelOpen = false
        }
    }

    private func selectFromPanel(_ layer: DesignLayer) {
        if selection.count > 1 {
            if selection.contains(layer.id) {
                selection.removeAll { $0 == layer.id }
            } else {
                selection.append(layer.id)
            }
        } else {
            selection = [layer.id]
            focusToken += 1
            focus = CanvasFocus(rect: layer.rect, token: focusToken)
        }

        if !isRegularWidth {
            closePanel()
        }
    }

    // MARK: - Eyedropper

    private func startEyedropper() {
        if isPickingColor {
            isPickingColor = false
            pickingImage = nil
            return
        }

        guard !selection.isEmpty else {
            showToast("Select a layer first")
            return
        }

        let snapshot = design
        Task { @MainActor in
            if let image = DesignExporter.artboardImage(design: snapshot) {
                pickingImage = image
                withAnimation(.snappy(duration: 0.18)) {
                    isPickingColor = true
                }
            } else {
                showToast("Couldn't read the canvas")
            }
        }
    }

    private func finishEyedropper(_ color: RGBAColor?) {
        withAnimation(.snappy(duration: 0.18)) {
            isPickingColor = false
        }
        pickingImage = nil

        guard let color else { return }

        recentColors.removeAll { $0 == color }
        recentColors.insert(color, at: 0)
        if recentColors.count > 6 {
            recentColors.removeLast(recentColors.count - 6)
        }

        applyColor(color)
    }

    private func applyColor(_ color: RGBAColor) {
        guard !selection.isEmpty else { return }
        recordUndo()

        let ids = Set(selection)
        for index in design.layers.indices where ids.contains(design.layers[index].id) {
            design.layers[index].fill = color
        }
    }

    // MARK: - Image crop

    private func toggleImageCrop() {
        if isCropping {
            isCropping = false
            return
        }

        guard let id = selection.last,
              let layer = design.layers.first(where: { $0.id == id })
        else { return }

        guard layer.imageData != nil else {
            showToast("Pick an image fill first")
            return
        }

        isCropping = true
    }

    private func resetImageCrop() {
        guard let id = selection.last,
              let index = design.layers.firstIndex(where: { $0.id == id })
        else { return }

        recordUndo()
        design.layers[index].imageScale = 1
        design.layers[index].imageOffsetX = 0
        design.layers[index].imageOffsetY = 0
    }

    // MARK: - Selection

    private var selectedLayerBinding: Binding<DesignLayer>? {
        guard let id = selection.last else { return nil }
        guard let layer = design.layers.first(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { design.layers.first(where: { $0.id == id }) ?? layer },
            set: { newValue in
                guard let index = design.layers.firstIndex(where: { $0.id == id }) else { return }
                let previous = design.layers[index]
                design.layers[index] = newValue

                guard previous.kind == .group,
                      previous.width > 0, previous.height > 0
                else { return }

                let scaleX = newValue.width / previous.width
                let scaleY = newValue.height / previous.height
                let childIDs = Set(DesignFile.descendants(of: id, in: design.layers).map { $0.id })

                for childIndex in design.layers.indices where childIDs.contains(design.layers[childIndex].id) {
                    let child = design.layers[childIndex]
                    design.layers[childIndex].x = newValue.x + (child.x - previous.x) * scaleX
                    design.layers[childIndex].y = newValue.y + (child.y - previous.y) * scaleY
                    design.layers[childIndex].width = child.width * scaleX
                    design.layers[childIndex].height = child.height * scaleY
                }
            }
        )
    }

    private func deleteSelection() {
        guard !selection.isEmpty else { return }
        recordUndo()
        for id in selection {
            design.removeLayer(id: id)
        }
        selection = []
    }
}

#Preview {
    EditorView(initialDesign: DesignStore.starterDesigns()[0])
        .environment(DesignStore(persistenceEnabled: false))
        .preferredColorScheme(.dark)
}

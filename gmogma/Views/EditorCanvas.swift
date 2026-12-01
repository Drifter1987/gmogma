//
//  EditorCanvas.swift
//  gmogma
//
//  The zoomable, pannable artboard with its selection chrome and gestures.
//

import SwiftUI
import UIKit
import GameController
import UniformTypeIdentifiers

struct EditorCanvas: View {
    @Binding var design: DesignFile
    @Binding var selection: [UUID]
    @Binding var tool: EditorTool
    @Binding var zoom: CGFloat
    @Binding var pan: CGSize
    var focus: CanvasFocus?
    var onWillChange: () -> Void = {}
    var onOpenComment: (UUID) -> Void = { _ in }
    var isSpaceHeld: Bool = false
    var onViewportCentreChange: (CGPoint) -> Void = { _ in }
    var showsPixelGrid: Bool = false
    var snapsToLayers: Bool = true
    var snapsToGuides: Bool = true
    var snapsToPixelGrid: Bool = false
    var showsRulers: Bool = false
    var isPickingColor: Bool = false
    var pickingImage: UIImage? = nil
    var onColorPicked: (RGBAColor?) -> Void = { _ in }
    var isCroppingImage: Bool = false
    var pendingPhoto: Data? = nil
    var onPhotoPlaced: () -> Void = {}
    var onRequestPhoto: () -> Void = {}

    @State private var dragMode: DragMode = .none
    @State private var dragStart: CGPoint = .zero
    @State private var dragStartRect: CGRect = .zero
    @State private var dragStartOrigin: CGPoint = .zero
    @State private var panStart: CGSize = .zero
    @State private var draftLayerID: UUID?
    @State private var isDragging = false
    @State private var isPinching = false
    @State private var pinchStartZoom: CGFloat = 1
    @State private var editingTextID: UUID?
    @State private var lastTapID: UUID?
    @State private var lastTapTime = Date.distantPast
    @FocusState private var isTextFieldFocused: Bool
    @State private var snapGuides: [SnapGuide] = []
    @State private var activeSnapKey = ""
    @State private var hasRecordedChange = false
    @State private var lastDragPoint: CGPoint = .zero
    @State private var loupeSample: LoupeSample?
    @State private var hasRecordedCropChange = false
    @State private var cropStartScale: Double = 1
    @State private var cropStartOffset: CGSize = .zero
    @State private var cropImageSize: CGSize = .zero
    @State private var draftGuide: CanvasGuide?
    @State private var liveStrokePoints: [CGPoint] = []
    @State private var selectionBeforeDrag: [UUID] = []
    @State private var pinchStartedInDrag = false
    @State private var editingGuideID: UUID?
    @State private var guideStartPosition: Double = 0
    @State private var lastTappedGuide: UUID?
    @State private var lastGuideTapTime = Date.distantPast
    @State private var dragStartFrames: [UUID: CGRect] = [:]
    @State private var dragStartRotations: [UUID: Double] = [:]
    @State private var tappedID: UUID?
    @State private var marqueeRect: CGRect?
    @State private var pannedByPinch = false
    private let snapHaptic = UIImpactFeedbackGenerator(style: .light)
    private let rulerThickness: CGFloat = 18

    private enum DragMode: Equatable {
        case none
        case pan
        case move
        case resize(Corner)
        case rotate
        case marquee
        case commentPlace
        case draw
        case text
        case stickyPlace
        case pen
        case connector(UUID)
    }

    enum Corner: CaseIterable {
        case topLeft
        case topRight
        case bottomLeft
        case bottomRight
    }

    private struct SnapGuide: Equatable {
        let isVertical: Bool
        let position: CGFloat
    }

    private struct LoupeSample: Equatable {
        let designPoint: CGPoint
        let screenPoint: CGPoint
        let color: RGBAColor
    }

    var body: some View {
        GeometryReader { proxy in
            let fit = fitScale(in: proxy.size)
            let scale = fit * zoom
            let origin = artboardOrigin(in: proxy.size, scale: scale)

            ZStack(alignment: .topLeading) {
                Theme.backdrop
                    .contentShape(Rectangle())
                    .gesture(dragGesture(scale: scale, origin: origin))
                    .simultaneousGesture(magnification)
                    .onDrop(of: [UTType.image], isTargeted: nil) { providers, location in
                        dropPhoto(providers.first, at: location, scale: scale, origin: origin)
                    }

                Canvas { context, _ in
                    var canvas = context
                    canvas.translateBy(x: origin.x, y: origin.y)
                    canvas.scaleBy(x: scale, y: scale)
                    DesignRenderer.draw(design, in: &canvas)
                }
                .allowsHitTesting(false)

                if liveStrokePoints.count > 1 {
                    Canvas { context, _ in
                        var canvas = context
                        canvas.translateBy(x: origin.x, y: origin.y)
                        canvas.scaleBy(x: scale, y: scale)

                        let stroke = DesignLayer(
                            kind: .stroke,
                            name: "Stroke",
                            x: 0,
                            y: 0,
                            width: 1,
                            height: 1,
                            fill: RGBAColor(hex: 0x1A1A1A),
                            points: liveStrokePoints,
                            strokeWidth: 3
                        )
                        canvas.stroke(
                            DesignRenderer.strokePath(for: stroke),
                            with: .color(stroke.fill.color),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                        )
                    }
                    .allowsHitTesting(false)
                }

                Text(design.currentPageName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .position(
                        x: origin.x + CGFloat(design.canvasWidth) * scale / 2,
                        y: origin.y + CGFloat(design.canvasHeight) * scale + 15
                    )
                    .allowsHitTesting(false)

                if showsPixelGrid, scale >= 4 {
                    Canvas { context, _ in
                        var gridContext = context
                        drawPixelGrid(in: &gridContext, scale: scale, origin: origin)
                    }
                    .allowsHitTesting(false)
                }

                Canvas { context, _ in
                    var canvas = context
                    drawSelectionChrome(context: &canvas, scale: scale, origin: origin)
                }
                .allowsHitTesting(false)

                if let editingTextID,
                   let textLayer = design.layers.first(where: { $0.id == editingTextID }) {
                    textEditor(for: textLayer, scale: scale, origin: origin)
                }

                ForEach(pageComments) { comment in
                    CommentPinView(number: comment.number, isResolved: comment.isResolved)
                        .position(screenPosition(for: comment, scale: scale, origin: origin))
                        .gesture(commentDragGesture(comment, scale: scale))
                }

                if showsRulers {
                    Canvas { context, size in
                        var rulerContext = context
                        drawRulers(in: &rulerContext, size: size, scale: scale, origin: origin)
                    }
                    .allowsHitTesting(false)

                    rulerStrip(isVertical: false, scale: scale, origin: origin)
                    rulerStrip(isVertical: true, scale: scale, origin: origin)
                }

                if !design.guides.isEmpty || draftGuide != nil {
                    Canvas { context, _ in
                        var guideContext = context
                        drawGuides(in: &guideContext, scale: scale, origin: origin)
                    }
                    .allowsHitTesting(false)

                    ForEach(design.guides) { guide in
                        guideHandle(guide, scale: scale, origin: origin)
                    }
                }

                if isCroppingImage, let croppedLayer {
                    cropOverlay(for: croppedLayer, scale: scale, origin: origin)
                }

                if isPickingColor {
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(pickGesture(scale: scale, origin: origin))

                    if let sample = loupeSample, let pickingImage {
                        loupeView(sample: sample, image: pickingImage, size: proxy.size)
                    }
                }

                if design.layers.isEmpty, tool == .move {
                    VStack(spacing: 5) {
                        Text(design.kind == .board ? "Empty board" : "Empty canvas")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(design.kind == .board
                             ? "Drop a sticky note from the toolbar and start typing."
                             : "Pick a shape below and drag on the artboard.")
                            .font(GmFont.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Theme.ink.opacity(0.94), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .overlay(alignment: .topTrailing) {
                zoomMenu(fit: fit)
            }
            .onChange(of: focus) { _, newValue in
                guard let newValue else { return }
                applyFocus(newValue, size: proxy.size, fit: fit)
            }
            .onChange(of: isPickingColor) { _, isPicking in
                if !isPicking {
                    loupeSample = nil
                }
            }
            .onChange(of: isCroppingImage) { _, isCropping in
                if isCropping {
                    hasRecordedCropChange = false
                }
            }
            .onChange(of: isTextFieldFocused) { _, isFocused in
                if !isFocused {
                    endTextEditing()
                }
            }
            .onAppear {
                reportViewport(size: proxy.size, scale: scale, origin: origin)
            }
            .onChange(of: pan) { _, _ in
                reportViewport(size: proxy.size, scale: scale, origin: origin)
            }
            .onChange(of: zoom) { _, _ in
                reportViewport(size: proxy.size, scale: scale, origin: origin)
            }
            .onChange(of: proxy.size) { _, newSize in
                reportViewport(size: newSize, scale: scale, origin: origin)
            }
            .dropDestination(for: String.self) { items, location in
                handleComponentDrop(items: items, at: location, scale: scale, origin: origin)
            }
        }
        .clipped()
        .onDisappear {
            endTextEditing()
        }
    }

    // MARK: - Geometry

    private func fitScale(in size: CGSize) -> CGFloat {
        let availableWidth = max(size.width - 40, 80)
        let availableHeight = max(size.height - 40, 80)
        let width = CGFloat(design.canvasWidth)
        let height = CGFloat(design.canvasHeight)
        guard width > 0, height > 0 else { return 1 }
        let scale = min(availableWidth / width, availableHeight / height)
        return min(max(scale, 0.05), 3)
    }

    private func artboardOrigin(in size: CGSize, scale: CGFloat) -> CGPoint {
        let width = CGFloat(design.canvasWidth) * scale
        let height = CGFloat(design.canvasHeight) * scale
        return CGPoint(
            x: (size.width - width) / 2 + pan.width,
            y: (size.height - height) / 2 + pan.height
        )
    }

    private func screenRect(for layer: DesignLayer, scale: CGFloat, origin: CGPoint) -> CGRect {
        CGRect(
            x: origin.x + layer.x * scale,
            y: origin.y + layer.y * scale,
            width: layer.width * scale,
            height: layer.height * scale
        )
    }

    private func designPoint(_ point: CGPoint, scale: CGFloat, origin: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - origin.x) / scale, y: (point.y - origin.y) / scale)
    }

    private func cornerPoint(_ corner: Corner, in rect: CGRect) -> CGPoint {
        switch corner {
        case .topLeft: return CGPoint(x: rect.minX, y: rect.minY)
        case .topRight: return CGPoint(x: rect.maxX, y: rect.minY)
        case .bottomLeft: return CGPoint(x: rect.minX, y: rect.maxY)
        case .bottomRight: return CGPoint(x: rect.maxX, y: rect.maxY)
        }
    }

    private var selectedLayers: [DesignLayer] {
        guard !selection.isEmpty else { return [] }
        let ids = Set(selection)
        return design.layers.filter { ids.contains($0.id) }
    }

    private var selectionBounds: CGRect? {
        let layers = selectedLayers
        guard !layers.isEmpty else { return nil }
        return layers.reduce(CGRect.null) { $0.union($1.rect) }
    }

    private func screenRect(for rect: CGRect, scale: CGFloat, origin: CGPoint) -> CGRect {
        CGRect(
            x: origin.x + rect.minX * scale,
            y: origin.y + rect.minY * scale,
            width: rect.width * scale,
            height: rect.height * scale
        )
    }

    private func captureFrames(for ids: [UUID]) {
        var frames: [UUID: CGRect] = [:]
        for id in ids {
            guard let layer = design.layers.first(where: { $0.id == id }) else { continue }
            frames[id] = layer.rect
            for child in DesignFile.descendants(of: id, in: design.layers) {
                frames[child.id] = child.rect
            }
        }
        dragStartFrames = frames
    }

    private func beginRotation() {
        dragStartRotations = [:]
        for id in selection {
            guard let layer = design.layers.first(where: { $0.id == id }) else { continue }
            dragStartRotations[id] = layer.rotation
        }
    }

    /// Keeps an angle within a half turn either way, in whole tenths of a degree.
    private func normalizedRotation(_ degrees: Double) -> Double {
        var value = degrees.truncatingRemainder(dividingBy: 360)
        if value > 180 { value -= 360 }
        if value <= -180 { value += 360 }
        return (value * 10).rounded() / 10
    }

    private func hitTest(_ point: CGPoint, scale: CGFloat) -> DesignLayer? {
        let tolerance = 4 / scale
        let hidden = design.hiddenIDs
        let locked = design.lockedIDs
        let hit = design.layers.reversed().first { layer in
            guard !hidden.contains(layer.id),
                  !locked.contains(layer.id),
                  layer.kind != .group,
                  layer.width > 0
            else { return false }
            // A pen stroke is a thin line, so it is given a roomier target.
            let inset = layer.kind == .stroke ? max(tolerance, 6) : tolerance
            return layer.rect
                .insetBy(dx: -inset, dy: -inset)
                .contains(layer.localPoint(point))
        }

        guard let hit else { return nil }

        if let group = outermostGroup(for: hit), !selection.contains(group.id) {
            return group
        }
        return hit
    }

    private var isShiftPressed: Bool {
        guard let keyboard = GCKeyboard.coalesced?.keyboardInput else { return false }
        let left = keyboard.button(forKeyCode: .leftShift)?.isPressed ?? false
        let right = keyboard.button(forKeyCode: .rightShift)?.isPressed ?? false
        return left || right
    }

    private func outermostGroup(for layer: DesignLayer) -> DesignLayer? {
        var group: DesignLayer?
        var current = layer
        while let parentID = current.parentID,
              let parent = design.layers.first(where: { $0.id == parentID }) {
            if parent.kind == .group {
                group = parent
            }
            current = parent
        }
        return group
    }

    private func cornerHit(at point: CGPoint, scale: CGFloat, origin: CGPoint) -> Corner? {
        guard let bounds = selectionBounds else { return nil }
        let rect = screenRect(for: bounds, scale: scale, origin: origin)
        let rotation = chromeRotation
        let tolerance: CGFloat = 18
        for corner in Corner.allCases {
            let center = chromeCornerPoint(corner, in: rect, rotation: rotation)
            if abs(point.x - center.x) <= tolerance, abs(point.y - center.y) <= tolerance {
                return corner
            }
        }
        return nil
    }

    // MARK: - Rotation chrome

    /// The rotation the selection's chrome is drawn with: a single layer turns on
    /// its own, a mixed selection keeps an upright frame.
    private var chromeRotation: Double {
        guard selection.count == 1, let layer = selectedLayers.first else { return 0 }
        return layer.rotation
    }

    private func rotatedPoint(_ point: CGPoint, about centre: CGPoint, rotation: Double) -> CGPoint {
        guard abs(rotation) > 0.001 else { return point }

        let radians = CGFloat(rotation * .pi / 180)
        let dx = point.x - centre.x
        let dy = point.y - centre.y
        return CGPoint(
            x: centre.x + dx * cos(radians) - dy * sin(radians),
            y: centre.y + dx * sin(radians) + dy * cos(radians)
        )
    }

    private func rotatedRectPath(_ rect: CGRect, rotation: Double) -> Path {
        guard abs(rotation) > 0.001 else { return Path(rect) }

        let centre = CGPoint(x: rect.midX, y: rect.midY)
        var transform = CGAffineTransform(translationX: centre.x, y: centre.y)
        transform = transform.rotated(by: CGFloat(rotation * .pi / 180))
        transform = transform.translatedBy(x: -centre.x, y: -centre.y)
        return Path(rect).applying(transform)
    }

    private func chromeCornerPoint(_ corner: Corner, in rect: CGRect, rotation: Double) -> CGPoint {
        rotatedPoint(
            cornerPoint(corner, in: rect),
            about: CGPoint(x: rect.midX, y: rect.midY),
            rotation: rotation
        )
    }

    /// Where the round grab handle sits, `offset` points above the selection's top edge.
    private func rotationHandleCentre(for rect: CGRect, rotation: Double, offset: CGFloat = 26) -> CGPoint {
        rotatedPoint(
            CGPoint(x: rect.midX, y: rect.minY - offset),
            about: CGPoint(x: rect.midX, y: rect.midY),
            rotation: rotation
        )
    }

    private func rotationHandleHit(at point: CGPoint, scale: CGFloat, origin: CGPoint) -> Bool {
        guard let bounds = selectionBounds, !selection.isEmpty else { return false }
        let rect = screenRect(for: bounds, scale: scale, origin: origin)
        let centre = rotationHandleCentre(for: rect, rotation: chromeRotation)
        return hypot(point.x - centre.x, point.y - centre.y) <= 18
    }

    private func drawRotationHandle(in context: inout GraphicsContext, rect: CGRect, rotation: Double) {
        let edge = rotationHandleCentre(for: rect, rotation: rotation, offset: 0)
        let handle = rotationHandleCentre(for: rect, rotation: rotation)
        let radius: CGFloat = 9

        var stem = Path()
        stem.move(to: edge)
        stem.addLine(to: handle)
        context.stroke(stem, with: .color(Theme.iris), lineWidth: 1.5)

        let circle = Path(ellipseIn: CGRect(
            x: handle.x - radius,
            y: handle.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        context.fill(circle, with: .color(.white))
        context.stroke(circle, with: .color(Theme.iris), lineWidth: 1.5)

        var arc = Path()
        arc.addArc(
            center: handle,
            radius: 4.5,
            startAngle: .degrees(-40),
            endAngle: .degrees(220),
            clockwise: false
        )
        context.stroke(arc, with: .color(Theme.iris), lineWidth: 1.3)

        let endAngle = CGFloat(-40 * Double.pi / 180)
        let tip = CGPoint(x: handle.x + 4.5 * cos(endAngle), y: handle.y + 4.5 * sin(endAngle))
        var head = Path()
        head.move(to: tip)
        head.addLine(to: CGPoint(x: tip.x - 4.5, y: tip.y - 1.5))
        head.addLine(to: CGPoint(x: tip.x - 1, y: tip.y + 4))
        head.closeSubpath()
        context.fill(head, with: .color(Theme.iris))
    }

    // MARK: - Selection chrome

    private func drawSelectionChrome(context: inout GraphicsContext, scale: CGFloat, origin: CGPoint) {
        if isCroppingImage {
            return
        }

        for guide in snapGuides {
            var path = Path()
            if guide.isVertical {
                let x = origin.x + guide.position * scale
                path.move(to: CGPoint(x: x, y: -2000))
                path.addLine(to: CGPoint(x: x, y: 4000))
            } else {
                let y = origin.y + guide.position * scale
                path.move(to: CGPoint(x: -2000, y: y))
                path.addLine(to: CGPoint(x: 4000, y: y))
            }
            context.stroke(path, with: .color(Theme.coral), lineWidth: 1)
        }

        if let marqueeRect {
            let marqueeScreen = screenRect(for: marqueeRect, scale: scale, origin: origin)
            context.fill(Path(marqueeScreen), with: .color(Theme.iris.opacity(0.12)))
            context.stroke(Path(marqueeScreen), with: .color(Theme.iris), lineWidth: 1)
        }

        if let frameID = selection.last,
           let frame = design.layers.first(where: { $0.id == frameID && $0.kind == .frame }) {
            let frameScreen = screenRect(for: frame, scale: scale, origin: origin)

            for link in design.prototypeLinks where link.fromID == frameID {
                let triggerScreen = CGRect(
                    x: frameScreen.minX + link.triggerRect.minX * scale,
                    y: frameScreen.minY + link.triggerRect.minY * scale,
                    width: link.triggerRect.width * scale,
                    height: link.triggerRect.height * scale
                )
                context.fill(Path(triggerScreen), with: .color(Theme.iris.opacity(0.10)))
                context.stroke(
                    Path(triggerScreen),
                    with: .color(Theme.iris),
                    style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                )

                guard let target = design.layers.first(where: { $0.id == link.toID }) else { continue }
                let targetScreen = screenRect(for: target, scale: scale, origin: origin)

                let start = CGPoint(x: frameScreen.maxX, y: frameScreen.midY)
                let end = CGPoint(x: targetScreen.midX, y: targetScreen.minY)

                var path = Path()
                path.move(to: start)
                path.addCurve(
                    to: end,
                    control1: CGPoint(x: start.x + 40, y: start.y),
                    control2: CGPoint(x: end.x, y: end.y - 40)
                )
                context.stroke(
                    path,
                    with: .color(Theme.iris),
                    style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                )

                let angle = atan2(end.y - start.y, end.x - start.x)
                let headLength: CGFloat = 9
                var head = Path()
                head.move(to: end)
                head.addLine(to: CGPoint(
                    x: end.x - headLength * cos(angle - .pi / 7),
                    y: end.y - headLength * sin(angle - .pi / 7)
                ))
                head.addLine(to: CGPoint(
                    x: end.x - headLength * cos(angle + .pi / 7),
                    y: end.y - headLength * sin(angle + .pi / 7)
                ))
                head.closeSubpath()
                context.fill(head, with: .color(Theme.iris))
            }
        }

        let hidden = design.hiddenIDs
        let markerSize: CGFloat = 7
        for layer in design.layers where layer.kind == .component && !hidden.contains(layer.id) {
            let componentRect = screenRect(for: layer, scale: scale, origin: origin)
            for corner in Corner.allCases {
                let center = cornerPoint(corner, in: componentRect)
                let marker = CGRect(
                    x: center.x - markerSize / 2,
                    y: center.y - markerSize / 2,
                    width: markerSize,
                    height: markerSize
                )
                context.fill(Path(marker), with: .color(Theme.iris))
            }
        }

        let layers = selectedLayers
        guard let bounds = selectionBounds, !layers.isEmpty else { return }
        let rect = screenRect(for: bounds, scale: scale, origin: origin)
        let rotation = chromeRotation
        let outline = abs(rotation) > 0.001 ? rotatedRectPath(rect, rotation: rotation) : Path(rect)
        let chromeBounds = abs(rotation) > 0.001
            ? outline.boundingRect.insetBy(dx: -0.75, dy: -0.75)
            : rect

        context.stroke(outline, with: .color(Theme.iris), lineWidth: 1.5)

        let handleSize: CGFloat = 9
        for corner in Corner.allCases {
            let center = chromeCornerPoint(corner, in: rect, rotation: rotation)
            let handleRect = CGRect(
                x: center.x - handleSize / 2,
                y: center.y - handleSize / 2,
                width: handleSize,
                height: handleSize
            )
            context.fill(Path(handleRect), with: .color(.white))
            context.stroke(Path(handleRect), with: .color(.black.opacity(0.5)), lineWidth: 1)
        }

        drawRotationHandle(in: &context, rect: rect, rotation: rotation)

        let chipTitle = layers.count == 1 ? design.displayName(for: layers[0]) : "\(layers.count) layers"
        let nameText = context.resolve(
            Text(chipTitle)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color.white)
        )
        let nameSize = nameText.measure(in: CGSize(width: 240, height: 40))
        var chipY = chromeBounds.minY - nameSize.height - 12
        if chipY < 4 {
            chipY = chromeBounds.minY + 5
        }
        var chipRect = CGRect(
            x: chromeBounds.minX,
            y: chipY,
            width: nameSize.width + 14,
            height: nameSize.height + 7
        )

        // The name chip gives way to the rotation handle on a narrow selection.
        let handleCentre = rotationHandleCentre(for: rect, rotation: rotation)
        let handleRadius: CGFloat = 11
        if abs(handleCentre.x - chipRect.midX) < chipRect.width / 2 + handleRadius + 4,
           chipRect.maxY > handleCentre.y - handleRadius {
            chipRect.origin.y = handleCentre.y - handleRadius - chipRect.height - 4
        }
        context.fill(Path(roundedRect: chipRect, cornerRadius: 4), with: .color(Theme.iris))
        context.draw(
            nameText,
            at: CGPoint(x: chipRect.minX + 7 + nameSize.width / 2, y: chipRect.midY),
            anchor: .center
        )

        let sizeText = context.resolve(
            Text("\(Int(bounds.width.rounded())) × \(Int(bounds.height.rounded()))")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color.white)
        )
        let size = sizeText.measure(in: CGSize(width: 240, height: 40))
        let badgeRect = CGRect(
            x: chromeBounds.midX - (size.width + 14) / 2,
            y: chromeBounds.maxY + 8,
            width: size.width + 14,
            height: size.height + 7
        )
        context.fill(Path(roundedRect: badgeRect, cornerRadius: 4), with: .color(Theme.iris))
        context.draw(sizeText, at: CGPoint(x: badgeRect.midX, y: badgeRect.midY), anchor: .center)
    }

    // MARK: - Zoom control

    private func zoomMenu(fit: CGFloat) -> some View {
        Menu {
            Button("Zoom to fit") {
                zoom = 1
                pan = .zero
            }
            Button("Zoom to 100%") {
                zoom = 1 / fit
            }
            Button("Zoom to 200%") {
                zoom = 2 / fit
            }
            Divider()
            Button("Centre canvas") {
                pan = .zero
            }
        } label: {
            Text("\(Int((fit * zoom * 100).rounded()))%")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(Theme.ink.opacity(0.92), in: Capsule())
                .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
        }
        .padding(.top, showsRulers ? 26 : 10)
        .padding(.trailing, 14)
    }

    private func applyFocus(_ focus: CanvasFocus, size: CGSize, fit: CGFloat) {
        let rect = focus.rect
        guard rect.width > 1, rect.height > 1, fit > 0 else { return }

        let target = min(size.width * 0.62 / rect.width, size.height * 0.62 / rect.height)
        let newZoom = min(max(target / fit, 0.35), 6)
        let scale = fit * newZoom
        let canvasWidth = CGFloat(design.canvasWidth)
        let canvasHeight = CGFloat(design.canvasHeight)

        withAnimation(.snappy(duration: 0.3)) {
            zoom = newZoom
            pan = CGSize(
                width: scale * (canvasWidth / 2 - rect.midX),
                height: scale * (canvasHeight / 2 - rect.midY)
            )
        }
    }

    // MARK: - Gestures

    private func dragGesture(scale: CGFloat, origin: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !isDragging {
                    isDragging = true
                    beginDrag(at: value.startLocation, scale: scale, origin: origin)
                }
                updateDrag(value: value, scale: scale)
            }
            .onEnded { value in
                endDrag(translation: value.translation)
                isDragging = false
            }
    }

    private var magnification: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                if !isPinching {
                    isPinching = true
                    pinchStartedInDrag = true
                    pinchStartZoom = zoom
                }
                zoom = min(max(pinchStartZoom * value, 0.35), 6)
            }
            .onEnded { _ in
                isPinching = false
                if !isDragging {
                    pinchStartedInDrag = false
                }
            }
    }

    private func beginDrag(at location: CGPoint, scale: CGFloat, origin: CGPoint) {
        if editingTextID != nil {
            endTextEditing()
            dragMode = .none
            return
        }

        panStart = pan
        hasRecordedChange = false
        pannedByPinch = false
        selectionBeforeDrag = selection
        let point = designPoint(location, scale: scale, origin: origin)
        dragStart = point

        if isSpaceHeld {
            dragMode = .pan
            return
        }

        if tool == .text {
            dragMode = .text
            return
        }

        if tool == .comment {
            dragMode = .commentPlace
            return
        }

        if tool == .sticky {
            dragMode = .stickyPlace
            return
        }

        if tool == .photo {
            if let pendingPhoto {
                placePhoto(pendingPhoto, at: point)
            } else {
                onRequestPhoto()
            }
            dragMode = .none
            return
        }

        if tool == .pen {
            selection = []
            liveStrokePoints = [point]
            dragMode = .pen
            return
        }

        if tool == .connector {
            if let source = sticky(at: point) {
                selection = [source.id]
                dragMode = .connector(source.id)
            } else {
                dragMode = .pan
            }
            return
        }

        if let kind = tool.layerKind {
            onWillChange()
            hasRecordedChange = true
            let layer = DesignLayer(
                kind: kind,
                name: nextName(for: kind),
                x: Double(point.x),
                y: Double(point.y),
                width: 0,
                height: 0,
                fill: defaultFill(for: kind),
                strokeWidth: defaultStrokeWidth(for: kind)
            )
            design.layers.append(layer)
            draftLayerID = layer.id
            selection = [layer.id]
            dragMode = .draw
            return
        }

        if rotationHandleHit(at: location, scale: scale, origin: origin) {
            beginRotation()
            dragMode = .rotate
            return
        }

        if let corner = cornerHit(at: location, scale: scale, origin: origin) {
            captureFrames(for: selection)
            dragMode = .resize(corner)
            return
        }

        if let hit = hitTest(point, scale: scale) {
            if selection.contains(hit.id) {
                captureFrames(for: selection)
            } else if isShiftPressed {
                selection.append(hit.id)
                captureFrames(for: selection)
            } else {
                selection = [hit.id]
                captureFrames(for: [hit.id])
            }
            tappedID = hit.id
            dragMode = .move
            return
        }

        tappedID = nil
        marqueeRect = nil
        dragMode = .marquee
    }

    private func updateDrag(value: DragGesture.Value, scale: CGFloat) {
        let dx = value.translation.width / scale
        let dy = value.translation.height / scale

        if !hasRecordedChange, abs(dx) > 0.5 || abs(dy) > 0.5 {
            hasRecordedChange = true
            onWillChange()
        }

        lastDragPoint = CGPoint(x: dragStart.x + dx, y: dragStart.y + dy)

        if isPinching {
            pannedByPinch = true
            pan = CGSize(
                width: panStart.width + value.translation.width,
                height: panStart.height + value.translation.height
            )
            marqueeRect = nil
            return
        }

        switch dragMode {
        case .none, .text, .stickyPlace, .connector, .commentPlace:
            break

        case .pan:
            pan = CGSize(
                width: panStart.width + value.translation.width,
                height: panStart.height + value.translation.height
            )

        case .move:
            guard !dragStartFrames.isEmpty else { return }
            let keys = Set(dragStartFrames.keys)
            let union = dragStartFrames.values.reduce(CGRect.null) { $0.union($1) }
            let proposed = union.offsetBy(dx: dx, dy: dy)
            let snapped = snapOrigin(for: proposed, threshold: 6 / max(scale, 0.01), excluding: keys)
            let offset = CGPoint(x: snapped.origin.x - union.origin.x, y: snapped.origin.y - union.origin.y)

            for (id, frame) in dragStartFrames {
                guard let index = design.layers.firstIndex(where: { $0.id == id }),
                      !design.layers[index].isLocked
                else { continue }
                design.layers[index].x = pixelSnapped(Double(frame.minX + offset.x))
                design.layers[index].y = pixelSnapped(Double(frame.minY + offset.y))
            }

            snapGuides = snapped.guides
            updateSnapHaptic()

        case .marquee:
            let current = CGPoint(x: dragStart.x + dx, y: dragStart.y + dy)
            marqueeRect = CGRect(
                x: min(dragStart.x, current.x),
                y: min(dragStart.y, current.y),
                width: abs(current.x - dragStart.x),
                height: abs(current.y - dragStart.y)
            )

        case .resize(let corner):
            guard !dragStartFrames.isEmpty else { return }
            var resizeDX = dx
            var resizeDY = dy
            if selection.count == 1, let only = selectedLayers.first, abs(only.rotation) > 0.001 {
                let local = only.localVector(CGSize(width: dx, height: dy))
                resizeDX = local.width
                resizeDY = local.height
            }

            let union = dragStartFrames.values.reduce(CGRect.null) { $0.union($1) }
            var minX = union.minX
            var minY = union.minY
            var maxX = union.maxX
            var maxY = union.maxY

            switch corner {
            case .topLeft:
                minX += resizeDX
                minY += resizeDY
            case .topRight:
                maxX += resizeDX
                minY += resizeDY
            case .bottomLeft:
                minX += resizeDX
                maxY += resizeDY
            case .bottomRight:
                maxX += resizeDX
                maxY += resizeDY
            }

            let width = max(maxX - minX, 8)
            let height = max(maxY - minY, 8)
            let originX = (corner == .topLeft || corner == .bottomLeft) ? maxX - width : minX
            let originY = (corner == .topLeft || corner == .topRight) ? maxY - height : minY
            let scaleX = union.width > 0 ? width / union.width : 1
            let scaleY = union.height > 0 ? height / union.height : 1

            for (id, frame) in dragStartFrames {
                guard let index = design.layers.firstIndex(where: { $0.id == id }),
                      !design.layers[index].isLocked
                else { continue }
                design.layers[index].x = pixelSnapped(Double(originX + (frame.minX - union.minX) * scaleX))
                design.layers[index].y = pixelSnapped(Double(originY + (frame.minY - union.minY) * scaleY))
                design.layers[index].width = pixelSnapped(Double(max(frame.width * scaleX, 8)))
                design.layers[index].height = pixelSnapped(Double(max(frame.height * scaleY, 8)))
                if design.layers[index].kind == .text {
                    design.layers[index].height = TextLayout.fittedHeight(for: design.layers[index])
                }
            }

        case .rotate:
            let point = CGPoint(x: dragStart.x + dx, y: dragStart.y + dy)
            let pivot = selectionBounds.map { CGPoint(x: $0.midX, y: $0.midY) } ?? dragStart
            let from = atan2(dragStart.y - pivot.y, dragStart.x - pivot.x)
            let to = atan2(point.y - pivot.y, point.x - pivot.x)
            let delta = Double(to - from) * 180 / .pi

            for (id, startRotation) in dragStartRotations {
                guard let index = design.layers.firstIndex(where: { $0.id == id }),
                      !design.layers[index].isLocked
                else { continue }

                design.layers[index].rotation = normalizedRotation(startRotation + delta)
            }

        case .draw:
            guard let id = draftLayerID,
                  let index = design.layers.firstIndex(where: { $0.id == id })
            else { return }
            let current = CGPoint(x: dragStart.x + dx, y: dragStart.y + dy)
            let rect = CGRect(
                x: min(dragStart.x, current.x),
                y: min(dragStart.y, current.y),
                width: abs(current.x - dragStart.x),
                height: abs(current.y - dragStart.y)
            )
            design.layers[index].x = Double(rect.minX)
            design.layers[index].y = Double(rect.minY)

            if design.layers[index].kind == .line || design.layers[index].kind == .arrow {
                // A line keeps a drag-only footprint, and remembers which diagonal it runs along.
                design.layers[index].width = Double(max(rect.width, 1))
                design.layers[index].height = Double(max(rect.height, 1))
                design.layers[index].runsUpward = (current.x - dragStart.x) * (current.y - dragStart.y) < 0
            } else {
                design.layers[index].width = Double(rect.width)
                design.layers[index].height = Double(rect.height)
            }

        case .pen:
            let point = CGPoint(x: dragStart.x + dx, y: dragStart.y + dy)
            guard let last = liveStrokePoints.last else {
                liveStrokePoints = [point]
                return
            }
            guard hypot(point.x - last.x, point.y - last.y) >= 2 else { return }
            liveStrokePoints.append(point)
        }
    }

    private func endDrag(translation: CGSize) {
        let moved = abs(translation.width) > 3 || abs(translation.height) > 3

        guard !pinchStartedInDrag else {
            finishMultiTouchDrag()
            return
        }

        switch dragMode {
        case .draw:
            if let id = draftLayerID,
               let index = design.layers.firstIndex(where: { $0.id == id }) {
                let kind = design.layers[index].kind
                let isLine = kind == .line || kind == .arrow
                let tooSmall = isLine
                    ? !moved || (design.layers[index].width < 12 && design.layers[index].height < 12)
                    : !moved || design.layers[index].width < 12 || design.layers[index].height < 12

                if tooSmall {
                    let size = defaultSize(for: kind)
                    design.layers[index].x = Double(dragStart.x) - Double(size.width) / 2
                    design.layers[index].y = Double(dragStart.y) - Double(size.height) / 2
                    design.layers[index].width = Double(size.width)
                    design.layers[index].height = Double(size.height)
                    design.layers[index].runsUpward = false
                }
                selection = [id]

                let newRect = design.layers[index].rect
                if let parent = design.layers
                    .filter({ $0.kind == .frame && !$0.isHidden && $0.id != id && $0.rect.contains(newRect) })
                    .min(by: { $0.width * $0.height < $1.width * $1.height }) {
                    design.reparent(id, to: parent.id)
                }
            }
            tool = .move

        case .pan:
            if !moved {
                selection = []
                KeyboardDismiss.hide()
            }

        case .move:
            if !moved {
                KeyboardDismiss.hide()
                if let tappedID {
                    handleTap(on: tappedID)
                }
            }

        case .marquee:
            if pannedByPinch {
                pannedByPinch = false
                marqueeRect = nil
            } else if let rect = marqueeRect, rect.width > 4 || rect.height > 4 {
                let hidden = design.hiddenIDs
                let locked = design.lockedIDs
                let hits = design.layers.filter { layer in
                    !hidden.contains(layer.id) &&
                    !locked.contains(layer.id) &&
                    layer.kind != .group &&
                    layer.width > 0 &&
                    layer.rect.intersects(rect)
                }
                selection = hits.map { $0.id }
                marqueeRect = nil
            } else {
                selection = []
                marqueeRect = nil
            }

        case .text:
            onWillChange()
            placeText(at: dragStart)
            tool = .move

        case .stickyPlace:
            onWillChange()
            placeSticky(at: dragStart)
            tool = .move

        case .commentPlace:
            placeComment(at: dragStart)
            tool = .move

        case .pen:
            commitStroke()

        case .connector(let fromID):
            if let target = sticky(at: lastDragPoint), target.id != fromID {
                onWillChange()
                let exists = design.connections.contains { connection in
                    (connection.fromID == fromID && connection.toID == target.id) ||
                    (connection.fromID == target.id && connection.toID == fromID)
                }
                if !exists {
                    design.connections.append(BoardConnection(fromID: fromID, toID: target.id))
                }
                selection = [target.id]
            }
            lastDragPoint = .zero

        case .resize, .rotate, .none:
            break
        }

        draftLayerID = nil
        dragMode = .none
        snapGuides = []
        activeSnapKey = ""
        pinchStartedInDrag = false
    }

    /// A two-finger gesture pans or zooms the canvas, and leaves the selection and the items as they were.
    private func finishMultiTouchDrag() {
        if let id = draftLayerID,
           let index = design.layers.firstIndex(where: { $0.id == id }) {
            design.layers.remove(at: index)
        }

        draftLayerID = nil
        selection = selectionBeforeDrag
        marqueeRect = nil
        liveStrokePoints = []
        pannedByPinch = false
        pinchStartedInDrag = false
        dragMode = .none
        snapGuides = []
        activeSnapKey = ""
    }

    // MARK: - Text editing

    private func sticky(at point: CGPoint) -> DesignLayer? {
        design.layers.reversed().first { layer in
            layer.kind == .sticky && !layer.isHidden &&
            layer.rect.insetBy(dx: -8, dy: -8).contains(layer.localPoint(point))
        }
    }

    private func placeSticky(at point: CGPoint) {
        let layer = DesignLayer(
            kind: .sticky,
            name: nextName(for: .sticky),
            x: Double(point.x) - 80,
            y: Double(point.y) - 80,
            width: 160,
            height: 160,
            fill: RGBAColor(hex: 0xFFC857),
            cornerRadius: 6,
            text: "",
            fontSize: 14
        )
        design.layers.append(layer)
        beginEditingText(layer.id)
    }

    /// Turns the stroke drawn on the canvas into a layer, and keeps the pen in hand.
    private func commitStroke() {
        let points = liveStrokePoints
        liveStrokePoints = []
        guard points.count >= 2 else { return }

        let xs = points.map { $0.x }
        let ys = points.map { $0.y }
        guard let minX = xs.min(), let maxX = xs.max(),
              let minY = ys.min(), let maxY = ys.max()
        else { return }

        let layer = DesignLayer(
            kind: .stroke,
            name: nextName(for: .stroke),
            x: Double(minX),
            y: Double(minY),
            width: Double(max(maxX - minX, 1)),
            height: Double(max(maxY - minY, 1)),
            fill: RGBAColor(hex: 0x1A1A1A),
            points: points,
            strokeWidth: 3
        )
        design.layers.append(layer)
    }

    private func beginEditingText(_ id: UUID) {
        selection = [id]
        editingTextID = id
        DispatchQueue.main.async {
            isTextFieldFocused = true
        }
    }

    private func placeText(at point: CGPoint) {
        var layer = DesignLayer(
            kind: .text,
            name: nextName(for: .text),
            x: Double(point.x),
            y: Double(point.y),
            width: 220,
            height: 0,
            fill: RGBAColor(hex: 0x17171A)
        )
        layer.height = TextLayout.fittedHeight(for: layer)
        design.layers.append(layer)
        beginEditingText(layer.id)
    }

    private func endTextEditing() {
        guard let id = editingTextID else { return }
        editingTextID = nil
        isTextFieldFocused = false

        guard let index = design.layers.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = design.layers[index].text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty, design.layers[index].kind == .text {
            design.layers.remove(at: index)
            selection.removeAll { $0 == id }
        } else if design.layers[index].kind == .text {
            design.layers[index].height = TextLayout.fittedHeight(for: design.layers[index])
        }
    }

    private func handleTap(on id: UUID) {
        let now = Date()
        guard let layer = design.layers.first(where: { $0.id == id }) else { return }

        if lastTapID == id, now.timeIntervalSince(lastTapTime) < 0.45 {
            lastTapID = nil
            lastTapTime = .distantPast
            if layer.kind == .text {
                beginEditingText(id)
            } else {
                duplicateLayer(id)
            }
            return
        }

        if selection.count > 1 || isShiftPressed {
            if selection.contains(id) {
                selection.removeAll { $0 == id }
            } else {
                selection.append(id)
            }
        } else {
            selection = [id]
        }

        lastTapID = id
        lastTapTime = now
    }

    private func duplicateLayer(_ id: UUID) {
        guard let source = design.layers.first(where: { $0.id == id }) else { return }
        onWillChange()
        var copy = source
        copy.id = UUID()
        copy.x += 12
        copy.y += 12
        copy.isLocked = false
        design.layers.append(copy)
        selection = [copy.id]
    }

    private func textBinding(for id: UUID) -> Binding<String> {
        Binding(
            get: { design.layers.first(where: { $0.id == id })?.text ?? "" },
            set: { newValue in
                guard let index = design.layers.firstIndex(where: { $0.id == id }) else { return }
                design.layers[index].text = newValue
                if design.layers[index].kind == .text {
                    design.layers[index].height = TextLayout.fittedHeight(for: design.layers[index])
                }
            }
        )
    }

    private func textEditor(for layer: DesignLayer, scale: CGFloat, origin: CGPoint) -> some View {
        let rect = screenRect(for: layer, scale: scale, origin: origin)
        let inset: CGFloat = layer.kind == .sticky ? 12 * scale : 0

        return TextField("", text: textBinding(for: layer.id), axis: .vertical)
            .textFieldStyle(.plain)
            .font(TextLayout.font(for: layer, scale: scale))
            .multilineTextAlignment(layer.textAlignment.swiftUIAlignment)
            .foregroundStyle(layer.kind == .sticky ? Theme.stickyInk : layer.fill.color)
            .tint(Theme.iris)
            .focused($isTextFieldFocused)
            .frame(width: max(rect.width - inset * 2, 44), alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .background(Theme.iris.opacity(0.06))
            .overlay(
                Rectangle().stroke(Theme.iris.opacity(0.45), lineWidth: 1)
            )
            .offset(x: rect.minX + inset, y: rect.minY + inset)
            .id(layer.id)
            .onAppear {
                isTextFieldFocused = true
            }
    }

    // MARK: - Components

    private func handleComponentDrop(
        items: [String],
        at location: CGPoint,
        scale: CGFloat,
        origin: CGPoint
    ) -> Bool {
        guard let raw = items.first else { return false }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let componentID = UUID(uuidString: trimmed),
              let main = design.layers.first(where: { $0.id == componentID && $0.kind == .component })
        else { return false }

        placeInstance(of: main, at: designPoint(location, scale: scale, origin: origin))
        return true
    }

    private func placeInstance(of main: DesignLayer, at point: CGPoint) {
        onWillChange()
        let instance = DesignLayer(
            kind: .instance,
            name: main.name,
            x: Double(point.x) - main.width / 2,
            y: Double(point.y) - main.height / 2,
            width: main.width,
            height: main.height,
            fill: main.fill,
            cornerRadius: main.cornerRadius,
            componentID: main.id
        )
        design.layers.append(instance)
        selection = [instance.id]
    }

    private func reportViewport(size: CGSize, scale: CGFloat, origin: CGPoint) {
        let centre = designPoint(
            CGPoint(x: size.width / 2, y: size.height / 2),
            scale: max(scale, 0.0001),
            origin: origin
        )
        onViewportCentreChange(centre)
    }

    // MARK: - Comments

    private var pageComments: [CanvasComment] {
        let pageID = design.currentPageID ?? design.pages.first?.id
        return design.comments.filter { comment in
            guard let commentPage = comment.pageID else { return true }
            return commentPage == pageID
        }
    }

    private func screenPosition(for comment: CanvasComment, scale: CGFloat, origin: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + comment.x * scale, y: origin.y + comment.y * scale)
    }

    private func placeComment(at point: CGPoint) {
        onWillChange()

        let number = (design.comments.map { $0.number }.max() ?? 0) + 1
        let pinned = design.layers.reversed().first { layer in
            layer.kind != .group && !layer.isHidden && layer.width > 0 && layer.rect.contains(point)
        }

        let comment = CanvasComment(
            number: number,
            x: Double(point.x),
            y: Double(point.y),
            pageID: design.currentPageID ?? design.pages.first?.id,
            pinnedLayerID: pinned?.id
        )

        design.comments.append(comment)
        onOpenComment(comment.id)
    }

    private func commentDragGesture(_ comment: CanvasComment, scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard let index = design.comments.firstIndex(where: { $0.id == comment.id }) else { return }
                if !hasRecordedChange {
                    hasRecordedChange = true
                    onWillChange()
                }
                design.comments[index].x = comment.x + value.translation.width / scale
                design.comments[index].y = comment.y + value.translation.height / scale
            }
            .onEnded { value in
                hasRecordedChange = false
                if abs(value.translation.width) < 4, abs(value.translation.height) < 4 {
                    onOpenComment(comment.id)
                }
            }
    }

    // MARK: - Eyedropper

    private func pickGesture(scale: CGFloat, origin: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                updateLoupe(at: value.location, scale: scale, origin: origin)
            }
            .onEnded { value in
                updateLoupe(at: value.location, scale: scale, origin: origin)
                let color = loupeSample?.color
                loupeSample = nil
                onColorPicked(color)
            }
    }

    private func updateLoupe(at location: CGPoint, scale: CGFloat, origin: CGPoint) {
        guard let pickingImage, let cgImage = pickingImage.cgImage else { return }

        let point = designPoint(location, scale: max(scale, 0.0001), origin: origin)
        let pixelScale = CGFloat(cgImage.width) / max(CGFloat(design.canvasWidth), 1)
        let pixelPoint = CGPoint(x: point.x * pixelScale, y: point.y * pixelScale)

        guard let color = ImageFill.color(in: pickingImage, at: pixelPoint) else {
            loupeSample = nil
            return
        }

        loupeSample = LoupeSample(designPoint: point, screenPoint: location, color: color)
    }

    private func loupeView(sample: LoupeSample, image: UIImage, size: CGSize) -> some View {
        let diameter: CGFloat = 96
        let zoom: CGFloat = 10
        let imageSize = image.size

        let loupeX = min(max(sample.screenPoint.x, diameter / 2 + 8), max(size.width - diameter / 2 - 8, diameter / 2 + 8))
        let loupeY = max(sample.screenPoint.y - diameter / 2 - 26, diameter / 2 + 8)

        return ZStack {
            Image(uiImage: image)
                .resizable()
                .frame(width: imageSize.width * zoom, height: imageSize.height * zoom)
                .offset(
                    x: -(sample.designPoint.x - imageSize.width / 2) * zoom,
                    y: -(sample.designPoint.y - imageSize.height / 2) * zoom
                )
                .frame(width: diameter, height: diameter)
                .clipShape(Circle())

            Circle()
                .stroke(Theme.textPrimary, lineWidth: 2)
                .frame(width: diameter, height: diameter)

            Rectangle()
                .fill(Theme.textPrimary.opacity(0.7))
                .frame(width: 1, height: 14)

            Rectangle()
                .fill(Theme.textPrimary.opacity(0.7))
                .frame(width: 14, height: 1)

            Circle()
                .fill(sample.color.color)
                .frame(width: 22, height: 22)
                .overlay(Circle().stroke(Theme.ink.opacity(0.7), lineWidth: 1))
                .offset(y: diameter / 2 + 16)
        }
        .frame(width: diameter, height: diameter + 30)
        .position(x: loupeX, y: loupeY)
        .allowsHitTesting(false)
    }

    // MARK: - Image crop

    private var croppedLayer: DesignLayer? {
        guard selection.count == 1, let id = selection.first else { return nil }
        return design.layers.first { $0.id == id && $0.imageData != nil }
    }

    private func cropOverlay(for layer: DesignLayer, scale: CGFloat, origin: CGPoint) -> some View {
        let rect = screenRect(for: layer, scale: scale, origin: origin)

        return ZStack {
            Rectangle()
                .fill(Color.black.opacity(0.32))
                .allowsHitTesting(false)

            Rectangle()
                .fill(Theme.iris.opacity(0.05))
                .frame(width: max(rect.width, 1), height: max(rect.height, 1))
                .overlay(Rectangle().stroke(Theme.iris, lineWidth: 2))
                .rotationEffect(.degrees(layer.rotation))
                .contentShape(Rectangle())
                .gesture(cropDragGesture(for: layer, scale: scale))
                .simultaneousGesture(cropMagnification(for: layer))
                .position(x: rect.midX, y: rect.midY)
        }
    }

    private func cropDragGesture(for layer: DesignLayer, scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard let index = design.layers.firstIndex(where: { $0.id == layer.id }) else { return }
                beginCropChange(at: index)

                let translation = layer.localVector(CGSize(
                    width: value.translation.width,
                    height: value.translation.height
                ))
                let dx = cropStartOffset.width
                    + Double(translation.width) / Double(max(scale, 0.0001)) / max(layer.width, 1)
                let dy = cropStartOffset.height
                    + Double(translation.height) / Double(max(scale, 0.0001)) / max(layer.height, 1)

                setCropOffset(CGSize(width: dx, height: dy), at: index)
            }
            .onEnded { _ in
                hasRecordedCropChange = false
            }
    }

    private func cropMagnification(for layer: DesignLayer) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                guard let index = design.layers.firstIndex(where: { $0.id == layer.id }) else { return }
                beginCropChange(at: index)

                design.layers[index].imageScale = min(max(cropStartScale * Double(value), 1), 8)
                setCropOffset(cropStartOffset, at: index)
            }
            .onEnded { _ in
                hasRecordedCropChange = false
            }
    }

    private func beginCropChange(at index: Int) {
        guard !hasRecordedCropChange else { return }

        hasRecordedCropChange = true
        cropStartScale = design.layers[index].imageScale
        cropStartOffset = CGSize(
            width: design.layers[index].imageOffsetX,
            height: design.layers[index].imageOffsetY
        )
        if let data = design.layers[index].imageData, let image = ImageFill.image(for: data) {
            cropImageSize = image.size
        }
        onWillChange()
    }

    /// Keeps the photo covering the shape, so no blank edge can be dragged into view.
    private func setCropOffset(_ proposed: CGSize, at index: Int) {
        let limits = design.layers[index].imageCropLimits(forImageSize: cropImageSize)
        design.layers[index].imageOffsetX = min(max(Double(proposed.width), -limits.width), limits.width)
        design.layers[index].imageOffsetY = min(max(Double(proposed.height), -limits.height), limits.height)
    }

    // MARK: - Guides

    private func artboardScreenRect(scale: CGFloat, origin: CGPoint) -> CGRect {
        CGRect(
            x: origin.x,
            y: origin.y,
            width: CGFloat(design.canvasWidth) * scale,
            height: CGFloat(design.canvasHeight) * scale
        )
    }

    @ViewBuilder
    private func rulerStrip(isVertical: Bool, scale: CGFloat, origin: CGPoint) -> some View {
        if isVertical {
            Rectangle()
                .fill(Color.clear)
                .contentShape(Rectangle())
                .frame(width: rulerThickness)
                .frame(maxHeight: .infinity)
                .gesture(guideDropGesture(isVertical: true, scale: scale, origin: origin))
        } else {
            Rectangle()
                .fill(Color.clear)
                .contentShape(Rectangle())
                .frame(height: rulerThickness)
                .frame(maxWidth: .infinity)
                .gesture(guideDropGesture(isVertical: false, scale: scale, origin: origin))
        }
    }

    private func guideDropGesture(isVertical: Bool, scale: CGFloat, origin: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let point = designPoint(value.location, scale: max(scale, 0.0001), origin: origin)
                let raw = isVertical ? point.x : point.y
                draftGuide = CanvasGuide(
                    id: draftGuide?.id ?? UUID(),
                    isVertical: isVertical,
                    position: Double(raw.rounded())
                )
            }
            .onEnded { value in
                defer { draftGuide = nil }
                guard let draft = draftGuide else { return }

                let stillOnRuler = draft.isVertical
                    ? value.location.x <= rulerThickness
                    : value.location.y <= rulerThickness
                guard !stillOnRuler else { return }

                onWillChange()
                design.guides.append(draft)
            }
    }

    private func guideHandle(_ guide: CanvasGuide, scale: CGFloat, origin: CGPoint) -> some View {
        let artboard = artboardScreenRect(scale: scale, origin: origin)
        let thickness: CGFloat = 16

        return Rectangle()
            .fill(Color.clear)
            .contentShape(Rectangle())
            .frame(
                width: guide.isVertical ? thickness : max(artboard.width, 1),
                height: guide.isVertical ? max(artboard.height, 1) : thickness
            )
            .position(
                x: guide.isVertical ? origin.x + CGFloat(guide.position) * scale : artboard.midX,
                y: guide.isVertical ? artboard.midY : origin.y + CGFloat(guide.position) * scale
            )
            .gesture(guideGesture(guide, scale: scale))
    }

    private func guideGesture(_ guide: CanvasGuide, scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard let index = design.guides.firstIndex(where: { $0.id == guide.id }) else { return }

                let movedFarEnough = abs(value.translation.width) > 1 || abs(value.translation.height) > 1
                guard movedFarEnough else { return }

                if editingGuideID != guide.id {
                    editingGuideID = guide.id
                    guideStartPosition = design.guides[index].position
                    onWillChange()
                }

                let delta = (guide.isVertical ? value.translation.width : value.translation.height)
                    / max(scale, 0.0001)
                design.guides[index].position = guideStartPosition + Double(delta)
            }
            .onEnded { value in
                editingGuideID = nil
                guard let index = design.guides.firstIndex(where: { $0.id == guide.id }) else { return }

                let moved = abs(value.translation.width) > 3 || abs(value.translation.height) > 3
                if moved {
                    // Dragged back onto the ruler it came from: the guide is taken off.
                    let position = design.guides[index].position
                    let limit = guide.isVertical ? design.canvasWidth : design.canvasHeight
                    if position < 0 || position > limit {
                        design.guides.remove(at: index)
                    }
                    return
                }

                if lastTappedGuide == guide.id, Date().timeIntervalSince(lastGuideTapTime) < 0.45 {
                    lastTappedGuide = nil
                    onWillChange()
                    design.guides.remove(at: index)
                } else {
                    lastTappedGuide = guide.id
                    lastGuideTapTime = Date()
                }
            }
    }

    private func drawGuides(in context: inout GraphicsContext, scale: CGFloat, origin: CGPoint) {
        let artboard = artboardScreenRect(scale: scale, origin: origin)
        guard artboard.width > 0, artboard.height > 0 else { return }

        for guide in design.guides {
            drawGuide(guide, in: &context, artboard: artboard, scale: scale, origin: origin, lineWidth: 1)
        }

        if let draftGuide {
            drawGuide(draftGuide, in: &context, artboard: artboard, scale: scale, origin: origin, lineWidth: 1.5)
        }
    }

    private func drawGuide(
        _ guide: CanvasGuide,
        in context: inout GraphicsContext,
        artboard: CGRect,
        scale: CGFloat,
        origin: CGPoint,
        lineWidth: CGFloat
    ) {
        var path = Path()
        if guide.isVertical {
            let x = origin.x + CGFloat(guide.position) * scale
            path.move(to: CGPoint(x: x, y: artboard.minY))
            path.addLine(to: CGPoint(x: x, y: artboard.maxY))
        } else {
            let y = origin.y + CGFloat(guide.position) * scale
            path.move(to: CGPoint(x: artboard.minX, y: y))
            path.addLine(to: CGPoint(x: artboard.maxX, y: y))
        }
        context.stroke(path, with: .color(Theme.coral), lineWidth: lineWidth)
    }

    // MARK: - Pixel grid and rulers

    private func pixelSnapped(_ value: Double) -> Double {
        snapsToPixelGrid ? value.rounded() : value
    }

    private func drawPixelGrid(in context: inout GraphicsContext, scale: CGFloat, origin: CGPoint) {
        let width = CGFloat(design.canvasWidth)
        let height = CGFloat(design.canvasHeight)
        guard width > 0, height > 0, scale > 0 else { return }

        let artboard = screenRect(
            for: CGRect(x: 0, y: 0, width: width, height: height),
            scale: scale,
            origin: origin
        )
        context.clip(to: Path(artboard))

        var path = Path()

        var x: CGFloat = 0
        while x <= width {
            let screenX = origin.x + x * scale
            path.move(to: CGPoint(x: screenX, y: artboard.minY))
            path.addLine(to: CGPoint(x: screenX, y: artboard.maxY))
            x += 1
        }

        var y: CGFloat = 0
        while y <= height {
            let screenY = origin.y + y * scale
            path.move(to: CGPoint(x: artboard.minX, y: screenY))
            path.addLine(to: CGPoint(x: artboard.maxX, y: screenY))
            y += 1
        }

        context.stroke(path, with: .color(Color.gray.opacity(0.3)), lineWidth: 0.5)
    }

    private func drawRulers(
        in context: inout GraphicsContext,
        size: CGSize,
        scale: CGFloat,
        origin: CGPoint
    ) {
        let thickness: CGFloat = 18
        let barColor = Theme.ink.opacity(0.94)

        context.fill(
            Path(CGRect(x: 0, y: 0, width: size.width, height: thickness)),
            with: .color(barColor)
        )
        context.fill(
            Path(CGRect(x: 0, y: 0, width: thickness, height: size.height)),
            with: .color(barColor)
        )

        var hairlinePath = Path()
        hairlinePath.move(to: CGPoint(x: 0, y: thickness))
        hairlinePath.addLine(to: CGPoint(x: size.width, y: thickness))
        hairlinePath.move(to: CGPoint(x: thickness, y: 0))
        hairlinePath.addLine(to: CGPoint(x: thickness, y: size.height))
        context.stroke(hairlinePath, with: .color(Theme.hairline), lineWidth: 1)

        if let bounds = selectionBounds {
            let startX = max(origin.x + bounds.minX * scale, thickness)
            let endX = min(origin.x + bounds.maxX * scale, size.width)
            if endX > startX {
                context.fill(
                    Path(CGRect(x: startX, y: 0, width: endX - startX, height: thickness)),
                    with: .color(Theme.iris.opacity(0.32))
                )
            }

            let startY = max(origin.y + bounds.minY * scale, thickness)
            let endY = min(origin.y + bounds.maxY * scale, size.height)
            if endY > startY {
                context.fill(
                    Path(CGRect(x: 0, y: startY, width: thickness, height: endY - startY)),
                    with: .color(Theme.iris.opacity(0.32))
                )
            }
        }

        let step = rulerStep(for: scale)
        let minorStep = step / 5
        guard minorStep > 0, scale > 0 else { return }

        var tickPath = Path()
        var labels: [(x: CGFloat, y: CGFloat, text: String)] = []

        let startDesignX = (0 - origin.x) / scale
        let endDesignX = (size.width - origin.x) / scale
        var tickX = (startDesignX / minorStep).rounded(.down) * minorStep
        while tickX <= endDesignX {
            let screenX = origin.x + tickX * scale
            if screenX >= thickness - 0.5 {
                let isMajor = abs(tickX.truncatingRemainder(dividingBy: step)) < 0.001
                let height: CGFloat = isMajor ? 7 : 3
                tickPath.move(to: CGPoint(x: screenX, y: thickness - height))
                tickPath.addLine(to: CGPoint(x: screenX, y: thickness))
                if isMajor, labels.count < 60 {
                    labels.append((screenX + 2, 2, "\(Int(tickX.rounded()))"))
                }
            }
            tickX += minorStep
        }

        let startDesignY = (0 - origin.y) / scale
        let endDesignY = (size.height - origin.y) / scale
        var tickY = (startDesignY / minorStep).rounded(.down) * minorStep
        while tickY <= endDesignY {
            let screenY = origin.y + tickY * scale
            if screenY >= thickness - 0.5 {
                let isMajor = abs(tickY.truncatingRemainder(dividingBy: step)) < 0.001
                let width: CGFloat = isMajor ? 7 : 3
                tickPath.move(to: CGPoint(x: thickness - width, y: screenY))
                tickPath.addLine(to: CGPoint(x: thickness, y: screenY))
                if isMajor, labels.count < 120 {
                    labels.append((2, screenY + 1, "\(Int(tickY.rounded()))"))
                }
            }
            tickY += minorStep
        }

        context.stroke(tickPath, with: .color(Theme.outline), lineWidth: 1)

        for label in labels {
            let resolved = context.resolve(
                Text(label.text)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            )
            context.draw(resolved, at: CGPoint(x: label.x, y: label.y), anchor: .topLeading)
        }

        guard isDragging else { return }

        let pointerX = origin.x + lastDragPoint.x * scale
        if pointerX >= thickness, pointerX <= size.width {
            context.fill(
                Path(CGRect(x: pointerX - 0.5, y: 0, width: 1, height: thickness)),
                with: .color(Theme.iris)
            )
            drawRulerBadge(
                context: &context,
                text: "\(Int(lastDragPoint.x.rounded()))",
                at: CGPoint(x: pointerX + 2, y: 1)
            )
        }

        let pointerY = origin.y + lastDragPoint.y * scale
        if pointerY >= thickness, pointerY <= size.height {
            context.fill(
                Path(CGRect(x: 0, y: pointerY - 0.5, width: thickness, height: 1)),
                with: .color(Theme.iris)
            )
            drawRulerBadge(
                context: &context,
                text: "\(Int(lastDragPoint.y.rounded()))",
                at: CGPoint(x: 1, y: pointerY + 2)
            )
        }
    }

    private func rulerStep(for scale: CGFloat) -> CGFloat {
        let candidates: [CGFloat] = [1, 2, 5, 10, 25, 50, 100, 250, 500, 1000]
        for candidate in candidates where candidate * scale >= 56 {
            return candidate
        }
        return 2000
    }

    private func drawRulerBadge(
        context: inout GraphicsContext,
        text: String,
        at origin: CGPoint
    ) {
        let resolved = context.resolve(
            Text(text)
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(Color.white)
        )
        let textSize = resolved.measure(in: CGSize(width: 60, height: 14))
        let badgeRect = CGRect(
            x: origin.x,
            y: origin.y,
            width: textSize.width + 8,
            height: textSize.height + 4
        )
        context.fill(Path(roundedRect: badgeRect, cornerRadius: 3), with: .color(Theme.iris))
        context.draw(resolved, at: CGPoint(x: badgeRect.midX, y: badgeRect.midY), anchor: .center)
    }

    // MARK: - Snapping

    private func snapOrigin(
        for rect: CGRect,
        threshold: CGFloat,
        excluding ids: Set<UUID>
    ) -> (origin: CGPoint, guides: [SnapGuide]) {
        let canvasWidth = CGFloat(design.canvasWidth)
        let canvasHeight = CGFloat(design.canvasHeight)

        var xTargets: [CGFloat] = []
        var yTargets: [CGFloat] = []

        if snapsToLayers {
            xTargets.append(contentsOf: [0, canvasWidth / 2, canvasWidth])
            yTargets.append(contentsOf: [0, canvasHeight / 2, canvasHeight])

            for layer in design.layers where !ids.contains(layer.id) && !layer.isHidden && layer.width > 0 {
                let frame = layer.rect
                xTargets.append(contentsOf: [frame.minX, frame.midX, frame.maxX])
                yTargets.append(contentsOf: [frame.minY, frame.midY, frame.maxY])
            }
        }

        if snapsToGuides {
            for guide in design.guides {
                if guide.isVertical {
                    xTargets.append(CGFloat(guide.position))
                } else {
                    yTargets.append(CGFloat(guide.position))
                }
            }
        }

        var origin = rect.origin
        var guides: [SnapGuide] = []

        if let best = closestDelta(
            candidates: [rect.minX, rect.midX, rect.maxX],
            targets: xTargets,
            threshold: threshold
        ) {
            origin.x += best.delta
            guides.append(SnapGuide(isVertical: true, position: best.target))
        }

        if let best = closestDelta(
            candidates: [rect.minY, rect.midY, rect.maxY],
            targets: yTargets,
            threshold: threshold
        ) {
            origin.y += best.delta
            guides.append(SnapGuide(isVertical: false, position: best.target))
        }

        return (origin, guides)
    }

    private func closestDelta(
        candidates: [CGFloat],
        targets: [CGFloat],
        threshold: CGFloat
    ) -> (delta: CGFloat, target: CGFloat)? {
        var best: (delta: CGFloat, target: CGFloat)?
        for candidate in candidates {
            for target in targets {
                let delta = target - candidate
                guard abs(delta) <= threshold else { continue }
                if best == nil || abs(delta) < abs(best?.delta ?? .greatestFiniteMagnitude) {
                    best = (delta, target)
                }
            }
        }
        return best
    }

    private func updateSnapHaptic() {
        let key = snapGuides
            .map { "\($0.isVertical ? "v" : "h")\(Int($0.position.rounded()))" }
            .joined(separator: "|")
        guard key != activeSnapKey else { return }
        activeSnapKey = key
        guard !key.isEmpty else { return }
        snapHaptic.prepare()
        snapHaptic.impactOccurred()
    }

    // MARK: - Photos

    private func dropPhoto(
        _ provider: NSItemProvider?,
        at location: CGPoint,
        scale: CGFloat,
        origin: CGPoint
    ) -> Bool {
        guard let provider, provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else {
            return false
        }

        let point = designPoint(location, scale: max(scale, 0.0001), origin: origin)

        provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
            guard let data, let prepared = ImageFill.downsampledData(from: data) else { return }
            Task { @MainActor in
                placePhoto(prepared, at: point)
            }
        }
        return true
    }

    /// Drops a photo in as a frame that carries it as an image fill.
    private func placePhoto(_ data: Data, at point: CGPoint) {
        guard let image = ImageFill.image(for: data) else { return }
        let size = photoFrameSize(for: image.size)

        onWillChange()
        let layer = DesignLayer(
            kind: .frame,
            name: nextPhotoName(),
            x: Double(point.x) - Double(size.width) / 2,
            y: Double(point.y) - Double(size.height) / 2,
            width: Double(size.width),
            height: Double(size.height),
            fill: RGBAColor(hex: 0xFFFFFF),
            imageData: data,
            imageFillMode: .fill
        )
        design.layers.append(layer)
        selection = [layer.id]
        tool = .move
        onPhotoPlaced()
    }

    /// The frame a photo gets: its own shape, with the long side capped.
    private func photoFrameSize(for imageSize: CGSize) -> CGSize {
        let cap: CGFloat = 320
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGSize(width: 240, height: 240)
        }

        let scale = min(cap / imageSize.width, cap / imageSize.height)
        return CGSize(
            width: max(imageSize.width * scale, 24),
            height: max(imageSize.height * scale, 24)
        )
    }

    private func nextPhotoName() -> String {
        let count = design.layers.filter { $0.imageData != nil }.count + 1
        return "Photo \(count)"
    }

    // MARK: - New layer defaults

    private func nextName(for kind: LayerKind) -> String {
        let count = design.layers.filter { $0.kind == kind }.count + 1
        return "\(kind.displayName) \(count)"
    }

    private func defaultFill(for kind: LayerKind) -> RGBAColor {
        switch kind {
        case .frame: return RGBAColor(hex: 0xFFFFFF)
        case .rectangle: return .iris
        case .ellipse: return .amber
        case .line, .arrow: return RGBAColor(hex: 0x17171A)
        case .star: return RGBAColor(hex: 0xC9BDFF)
        case .polygon: return RGBAColor(hex: 0x9FE3C2)
        case .text: return RGBAColor(hex: 0x17171A)
        case .sticky: return RGBAColor(hex: 0xFFC857)
        case .stroke: return RGBAColor(hex: 0x1A1A1A)
        case .group: return RGBAColor(hex: 0xFFFFFF)
        case .component: return RGBAColor(hex: 0xFFFFFF)
        case .instance: return RGBAColor(hex: 0xFFFFFF)
        }
    }

    private func defaultStrokeWidth(for kind: LayerKind) -> Double {
        switch kind {
        case .line, .arrow: return 2
        default: return 1
        }
    }

    private func defaultSize(for kind: LayerKind) -> CGSize {
        switch kind {
        case .frame: return CGSize(width: 280, height: 360)
        case .rectangle: return CGSize(width: 160, height: 120)
        case .ellipse: return CGSize(width: 140, height: 140)
        case .line, .arrow: return CGSize(width: 180, height: 1)
        case .star: return CGSize(width: 140, height: 140)
        case .polygon: return CGSize(width: 140, height: 140)
        case .text: return CGSize(width: 220, height: 20)
        case .sticky: return CGSize(width: 160, height: 160)
        case .stroke: return CGSize(width: 1, height: 1)
        case .group: return CGSize(width: 200, height: 200)
        case .component: return CGSize(width: 200, height: 200)
        case .instance: return CGSize(width: 160, height: 160)
        }
    }
}

#Preview {
    EditorCanvas(
        design: .constant(DesignStore.starterDesigns()[0]),
        selection: .constant([]),
        tool: .constant(.move),
        zoom: .constant(1),
        pan: .constant(.zero),
        focus: nil
    )
    .preferredColorScheme(.dark)
}

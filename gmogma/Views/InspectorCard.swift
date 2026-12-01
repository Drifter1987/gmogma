//
//  InspectorCard.swift
//  gmogma
//
//  The properties sheet for the selected layer, with typography for text layers.
//

import SwiftUI
import PhotosUI

struct InspectorCard: View {
    @Binding var layer: DesignLayer
    @State private var pickerItem: PhotosPickerItem?
    @State private var draggingGradientStop: Int?
    var onDelete: () -> Void
    var onBeginChange: () -> Void = {}
    var onExport: () -> Void = {}
    var onUngroup: () -> Void = {}
    var onCreateComponent: () -> Void = {}
    var frames: [DesignLayer] = []
    var prototypeLinks: [PrototypeLink] = []
    var onAddInteraction: () -> Void = {}
    var onChangeInteraction: (UUID, UUID) -> Void = { _, _ in }
    var onRemoveInteraction: (UUID) -> Void = { _ in }
    var onMoveInteraction: (UUID, UUID) -> Void = { _, _ in }
    var onUpdateInteraction: (PrototypeLink) -> Void = { _ in }
    var onWrapInAutoLayout: () -> Void = {}
    var onCreateStyle: (StyleKind) -> Void = { _ in }
    var onCreatePresetFrame: (DevicePreset) -> Void = { _ in }
    var onStartEyedropper: () -> Void = {}
    var recentColors: [RGBAColor] = []
    var onApplyRecentColor: (RGBAColor) -> Void = { _ in }
    var palette: [PaletteColor] = []
    var onApplyPaletteColor: (PaletteColor) -> Void = { _ in }
    var isCropping: Bool = false
    var onToggleCrop: () -> Void = {}
    var onResetCrop: () -> Void = {}

    private var isText: Bool {
        layer.kind == .text
    }

    var body: some View {
        VStack(spacing: 10) {
            header
            fillRow
            if !recentColors.isEmpty {
                recentColorsRow
            }
            if !palette.isEmpty {
                paletteColorsRow
            }
            if layer.imageData != nil {
                imageFillModeRow
            }
            if layer.usesGradient {
                gradientEditor
            }
            styleRow
            if layer.kind == .sticky {
                tintRow
            }
            fieldsRow
            angleRow
            if layer.kind == .star || layer.kind == .polygon {
                shapeSection
            }
            if layer.kind == .line || layer.kind == .arrow {
                lineStrokeRow
            }
            presetRow
            if isText {
                typographySection
            }
            effectsRow
            if isStrokeable {
                strokeRow
            }
            if showsStrokeStyle {
                strokeStyleRow
                strokeCapRow
            }
            effectsSection
            autoLayoutSection
            if layer.kind == .frame {
                prototypeSection
            }
            exportSection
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
            Image(systemName: layer.kind.symbolName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 18)

            Text(layer.name)
                .font(GmFont.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 0)

            if layer.kind == .group {
                Button(action: onUngroup) {
                    Text("Ungroup")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.iris)
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if layer.kind != .component, layer.kind != .instance {
                Button(action: onCreateComponent) {
                    Image(systemName: "diamond")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.iris)
                        .frame(width: 30, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Create component")
            }

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.danger)
                    .frame(width: 32, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete layer")
        }
    }

    // MARK: - Fill

    private var fillRow: some View {
        HStack(spacing: 8) {
            Text("Fill")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 32, alignment: .leading)

            ColorPicker("Fill colour", selection: colorBinding, supportsOpacity: false)
                .labelsHidden()
                .frame(width: 30, height: 28)

            Text(layer.fill.hexString)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textPrimary)

            Spacer(minLength: 0)

            eyedropperButton
            gradientToggleButton
            imageFillButton
        }
    }

    private var eyedropperButton: some View {
        Button(action: onStartEyedropper) {
            Image(systemName: "eyedropper")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.iris)
                .frame(width: 32, height: 28)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Theme.outline, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Pick a colour from the canvas")
    }

    private var recentColorsRow: some View {
        HStack(spacing: 8) {
            Text("Recent")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, alignment: .leading)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(recentColors.enumerated()), id: \.offset) { _, color in
                        Button {
                            onApplyRecentColor(color)
                        } label: {
                            Circle()
                                .fill(color.color)
                                .frame(width: 22, height: 22)
                                .overlay(Circle().stroke(Theme.outline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Apply \(color.hexString)")
                    }
                }
                .padding(.vertical, 1)
            }
        }
    }

    /// The palette saved in Settings, one tap away from the fill colour.
    private var paletteColorsRow: some View {
        HStack(spacing: 8) {
            Text("Palette")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, alignment: .leading)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(palette) { entry in
                        Button {
                            onApplyPaletteColor(entry)
                        } label: {
                            Circle()
                                .fill(entry.color.color)
                                .frame(width: 22, height: 22)
                                .overlay(Circle().stroke(Theme.outline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Apply \(entry.name)")
                    }
                }
                .padding(.vertical, 1)
            }
        }
    }

    private var gradientToggleButton: some View {
        Button {
            onBeginChange()
            layer.usesGradient.toggle()
        } label: {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    LinearGradient(
                        gradient: gradientPreview,
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: 32, height: 28)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(
                            layer.usesGradient ? Theme.iris : Theme.outline,
                            lineWidth: layer.usesGradient ? 2 : 1
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(layer.usesGradient ? "Use a solid fill" : "Use a gradient fill")
    }

    private var imageFillButton: some View {
        PhotosPicker(selection: $pickerItem, matching: .images) {
            Image(systemName: layer.imageData == nil ? "photo" : "photo.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(layer.imageData == nil ? Theme.textSecondary : Theme.iris)
                .frame(width: 32, height: 28)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .accessibilityLabel("Choose an image fill")
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue else { return }
            Task { @MainActor in
                if let raw = try? await newValue.loadTransferable(type: Data.self),
                   let prepared = ImageFill.downsampledData(from: raw) {
                    onBeginChange()
                    layer.imageData = prepared
                }
                pickerItem = nil
            }
        }
    }

    private var imageFillModeRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(ImageFillMode.allCases) { option in
                    Button {
                        onBeginChange()
                        layer.imageFillMode = option
                    } label: {
                        Text(option.title)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(layer.imageFillMode == option ? Color.white : Theme.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background {
                                if layer.imageFillMode == option {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(Theme.iris)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(option.title) image fill")
                }
            }
            .padding(2)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))

            Spacer(minLength: 0)

            cropButton

            if isCropping || hasCustomCrop {
                resetCropButton
            }
        }
    }

    private var hasCustomCrop: Bool {
        layer.imageData != nil
            && (layer.imageScale != 1 || layer.imageOffsetX != 0 || layer.imageOffsetY != 0)
    }

    private var cropButton: some View {
        Button(action: onToggleCrop) {
            HStack(spacing: 5) {
                Image(systemName: "crop")
                    .font(.system(size: 12, weight: .medium))
                Text(isCropping ? "Done" : "Crop")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(isCropping ? Color.white : Theme.iris)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isCropping ? Theme.iris : Theme.field)
            }
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isCropping ? "Finish cropping the photo" : "Crop the photo inside the shape")
    }

    private var resetCropButton: some View {
        Button(action: onResetCrop) {
            Text("Reset")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 9)
                .frame(height: 28)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reset the crop")
    }

    private var angleRow: some View {
        HStack(spacing: 6) {
            NumberField(title: "Angle", value: doubleBinding(\.rotation))

            Button {
                onBeginChange()
                layer.rotation = 0
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(layer.rotation == 0 ? Theme.textTertiary : Theme.iris)
                    .frame(width: 34, height: 30)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(layer.rotation == 0)
            .accessibilityLabel("Reset rotation")
        }
    }

    // MARK: - Geometry

    private var fieldsRow: some View {
        HStack(spacing: 6) {
            NumberField(title: "X", value: doubleBinding(\.x))
            NumberField(title: "Y", value: doubleBinding(\.y))
            NumberField(title: "W", value: widthBinding)
            if !isText {
                NumberField(title: "H", value: doubleBinding(\.height))
            }
        }
    }

    // MARK: - Sticky tint

    private var stickyTints: [RGBAColor] {
        [
            RGBAColor(hex: 0xFFC857),
            RGBAColor(hex: 0x9FE3C2),
            RGBAColor(hex: 0xFF9C8A),
            RGBAColor(hex: 0xC9BDFF)
        ]
    }

    private var tintRow: some View {
        HStack(spacing: 10) {
            Text("Tint")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 32, alignment: .leading)

            ForEach(stickyTints, id: \.self) { tint in
                Button {
                    onBeginChange()
                    layer.fill = tint
                } label: {
                    Circle()
                        .fill(tint.color)
                        .frame(width: 24, height: 24)
                        .overlay {
                            if layer.fill == tint {
                                Circle()
                                    .stroke(Theme.iris, lineWidth: 2)
                                    .padding(-3)
                            }
                        }
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Typography

    private var typographySection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(TextFamily.allCases) { family in
                        Button {
                            onBeginChange()
                            layer.fontFamily = family
                            refitText()
                        } label: {
                            if layer.fontFamily == family {
                                Label(family.title, systemImage: "checkmark")
                            } else {
                                Text(family.title)
                            }
                        }
                    }
                } label: {
                    menuLabel(layer.fontFamily.title)
                }

                Menu {
                    ForEach(TextWeight.allCases) { weight in
                        Button {
                            onBeginChange()
                            layer.textWeight = weight
                            refitText()
                        } label: {
                            if layer.textWeight == weight {
                                Label(weight.title, systemImage: "checkmark")
                            } else {
                                Text(weight.title)
                            }
                        }
                    }
                } label: {
                    menuLabel(layer.textWeight.title)
                }
            }

            HStack(spacing: 6) {
                NumberField(title: "Size", value: fontSizeBinding)
                NumberField(title: "Line", value: lineHeightBinding)
                NumberField(title: "Letter", value: letterSpacingBinding)
            }

            HStack(spacing: 4) {
                ForEach(TextAlign.allCases) { option in
                    Button {
                        onBeginChange()
                        layer.textAlignment = option
                    } label: {
                        Image(systemName: option.symbolName)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(layer.textAlignment == option ? Color.white : Theme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background {
                                if layer.textAlignment == option {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(Theme.iris)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(option.title)
                }
            }
            .padding(2)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))

            HStack(spacing: 4) {
                ForEach(TextSizing.allCases) { option in
                    Button {
                        onBeginChange()
                        layer.textSizing = option
                        refitText()
                    } label: {
                        Text(option.shortTitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(layer.textSizing == option ? Color.white : Theme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background {
                                if layer.textSizing == option {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(Theme.iris)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(option.title)
                }
            }
            .padding(2)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
    }

    private func menuLabel(_ title: String) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    // MARK: - Effects

    private var effectsRow: some View {
        HStack(spacing: 10) {
            if !isText {
                NumberField(title: "R", value: doubleBinding(\.cornerRadius))
                    .frame(width: 66)
            }

            Slider(value: doubleBinding(\.opacity), in: 0...1)
                .tint(Theme.iris)

            Text("\(Int((layer.opacity * 100).rounded()))%")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 40, alignment: .trailing)
        }
    }

    // MARK: - Device presets

    private var presetRow: some View {
        HStack(spacing: 8) {
            Text("Preset")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, alignment: .leading)

            if let presetName = layer.presetName {
                VStack(alignment: .leading, spacing: 1) {
                    Text(presetName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)

                    Text("\(Int(layer.width.rounded())) × \(Int(layer.height.rounded()))")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            Spacer(minLength: 0)

            Menu {
                ForEach(DevicePreset.all) { preset in
                    Button {
                        onCreatePresetFrame(preset)
                    } label: {
                        Label("\(preset.name) — \(preset.sizeLabel)", systemImage: preset.symbolName)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                    Text("Frame")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(Theme.iris)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .accessibilityLabel("Add a device frame")
        }
    }

    // MARK: - Styles

    private var styleRow: some View {
        HStack(spacing: 8) {
            Text("Style")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, alignment: .leading)

            Menu {
                Button {
                    onCreateStyle(.color)
                } label: {
                    Label("Save colour as style", systemImage: "paintpalette")
                }

                if isText {
                    Button {
                        onCreateStyle(.text)
                    } label: {
                        Label("Save typography as style", systemImage: "textformat")
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                    Text(isText ? "Save style" : "Save colour")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(Theme.iris)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .accessibilityLabel("Save a style from this layer")

            Spacer(minLength: 0)
        }
    }

    // MARK: - Gradient

    private var gradientPreview: Gradient {
        let stops = [
            Gradient.Stop(
                color: layer.gradientStartColor.color,
                location: min(max(layer.gradientStartPosition, 0), 1)
            ),
            Gradient.Stop(
                color: layer.gradientEndColor.color,
                location: min(max(layer.gradientEndPosition, 0), 1)
            )
        ].sorted { $0.location < $1.location }

        return Gradient(stops: stops)
    }

    private var gradientEditor: some View {
        VStack(spacing: 10) {
            gradientBar

            HStack(spacing: 10) {
                ColorPicker("Start colour", selection: gradientStartBinding, supportsOpacity: true)
                    .labelsHidden()
                    .frame(width: 30, height: 28)

                ColorPicker("End colour", selection: gradientEndBinding, supportsOpacity: true)
                    .labelsHidden()
                    .frame(width: 30, height: 28)

                Spacer(minLength: 0)

                Text("\(Int(layer.gradientAngle.rounded()))°")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.textSecondary)

                angleDial
            }
        }
    }

    private var gradientBar: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            gradient: gradientPreview,
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Theme.outline, lineWidth: 1)
                    )

                stopKnob(
                    x: CGFloat(min(max(layer.gradientStartPosition, 0), 1)) * width,
                    color: layer.gradientStartColor
                )
                stopKnob(
                    x: CGFloat(min(max(layer.gradientEndPosition, 0), 1)) * width,
                    color: layer.gradientEndColor
                )
            }
            .frame(height: 28)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let position = Double(min(max(value.location.x / width, 0), 1))

                        if draggingGradientStop == nil {
                            let toStart = abs(position - layer.gradientStartPosition)
                            let toEnd = abs(position - layer.gradientEndPosition)
                            draggingGradientStop = toStart <= toEnd ? 0 : 1
                        }

                        onBeginChange()

                        if draggingGradientStop == 0 {
                            layer.gradientStartPosition = position
                        } else {
                            layer.gradientEndPosition = position
                        }
                    }
                    .onEnded { _ in
                        draggingGradientStop = nil
                    }
            )
        }
        .frame(height: 28)
    }

    private func stopKnob(x: CGFloat, color: RGBAColor) -> some View {
        Circle()
            .fill(color.color)
            .frame(width: 20, height: 20)
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .overlay(Circle().stroke(Theme.ink.opacity(0.35), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            .offset(x: x - 10)
    }

    private var angleDial: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let radius = size / 2 - 6
            let centre = CGPoint(x: size / 2, y: size / 2)
            let radians = layer.gradientAngle * Double.pi / 180
            let knobPoint = CGPoint(
                x: centre.x + CGFloat(cos(radians)) * radius,
                y: centre.y + CGFloat(sin(radians)) * radius
            )

            ZStack {
                ZStack {
                    Circle()
                        .fill(Theme.field)
                    Circle()
                        .stroke(Theme.outline, lineWidth: 1)
                    Rectangle()
                        .fill(Theme.iris)
                        .frame(width: radius, height: 2)
                        .offset(x: radius / 2)
                }
                .rotationEffect(.degrees(layer.gradientAngle))

                Circle()
                    .fill(Theme.iris)
                    .frame(width: 9, height: 9)
                    .position(knobPoint)
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = Double(value.location.x - centre.x)
                        let dy = Double(value.location.y - centre.y)
                        guard abs(dx) > 0.5 || abs(dy) > 0.5 else { return }

                        var degrees = atan2(dy, dx) * 180 / Double.pi
                        if degrees < 0 { degrees += 360 }

                        onBeginChange()
                        layer.gradientAngle = degrees.rounded()
                    }
            )
        }
        .frame(width: 54, height: 54)
    }

    private var gradientStartBinding: Binding<Color> {
        Binding(
            get: { layer.gradientStartColor.color },
            set: { newColor in
                onBeginChange()
                layer.gradientStartColor = RGBAColor(newColor)
            }
        )
    }

    private var gradientEndBinding: Binding<Color> {
        Binding(
            get: { layer.gradientEndColor.color },
            set: { newColor in
                onBeginChange()
                layer.gradientEndColor = RGBAColor(newColor)
            }
        )
    }

    // MARK: - Star, polygon and line

    private var shapeSection: some View {
        HStack(spacing: 8) {
            if layer.kind == .star {
                Text("Inner")
                    .font(GmFont.label)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 44, alignment: .leading)

                Slider(value: doubleBinding(\.innerRadius), in: 0.1...0.9)
                    .tint(Theme.iris)

                Text("\(Int((layer.innerRadius * 100).rounded()))%")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                    .frame(width: 40, alignment: .trailing)
            } else {
                Text("Sides")
                    .font(GmFont.label)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 44, alignment: .leading)

                Stepper(value: sidesBinding, in: 3...12) {
                    Text("\(layer.polygonSides)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .tint(Theme.iris)
            }
        }
        .frame(height: 30)
    }

    private var lineStrokeRow: some View {
        HStack(spacing: 8) {
            Text("Stroke")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, alignment: .leading)

            NumberField(title: "Width", value: doubleBinding(\.strokeWidth))
        }
    }

    private var sidesBinding: Binding<Int> {
        Binding(
            get: { layer.polygonSides },
            set: { newValue in
                onBeginChange()
                layer.polygonSides = min(max(newValue, 3), 12)
            }
        )
    }

    // MARK: - Stroke and effects

    private var isStrokeable: Bool {
        switch layer.kind {
        case .frame, .rectangle, .ellipse, .star, .polygon, .component: return true
        default: return false
        }
    }

    private var strokeRow: some View {
        HStack(spacing: 8) {
            Text("Stroke")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, alignment: .leading)

            Button {
                onBeginChange()
                layer.isStrokeEnabled.toggle()
            } label: {
                Image(systemName: layer.isStrokeEnabled ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundStyle(layer.isStrokeEnabled ? Theme.iris : Theme.textTertiary)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(layer.isStrokeEnabled ? "Turn stroke off" : "Turn stroke on")

            if layer.isStrokeEnabled {
                ColorPicker("Stroke colour", selection: strokeColorBinding, supportsOpacity: false)
                    .labelsHidden()
                    .frame(width: 28, height: 26)

                NumberField(title: "W", value: strokeWidthBinding)
            }

            Spacer(minLength: 0)
        }
    }

    private var showsStrokeStyle: Bool {
        if layer.kind == .line || layer.kind == .arrow {
            return true
        }
        return isStrokeable && layer.isStrokeEnabled
    }

    private var strokeStyleRow: some View {
        HStack(spacing: 6) {
            Text("Style")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, alignment: .leading)

            strokeChoice("Solid", isActive: !layer.isDashedStroke) {
                onBeginChange()
                layer.isDashedStroke = false
            }

            strokeChoice("Dashed", isActive: layer.isDashedStroke) {
                onBeginChange()
                layer.isDashedStroke = true
            }

            if layer.isDashedStroke {
                NumberField(title: "Dash", value: dashLengthBinding)
            }

            Spacer(minLength: 0)
        }
    }

    private var strokeCapRow: some View {
        HStack(spacing: 6) {
            Text("Cap")
                .font(GmFont.label)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, alignment: .leading)

            strokeChoice("Round", isActive: layer.strokeCap == .round) {
                onBeginChange()
                layer.strokeCap = .round
            }

            strokeChoice("Square", isActive: layer.strokeCap == .square) {
                onBeginChange()
                layer.strokeCap = .square
            }

            Spacer(minLength: 0)
        }
    }

    private func strokeChoice(_ title: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isActive ? Color.white : Theme.textSecondary)
                .padding(.horizontal, 9)
                .frame(height: 28)
                .background {
                    if isActive {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Theme.iris)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private var dashLengthBinding: Binding<Double> {
        Binding(
            get: { layer.strokeDashLength },
            set: { newValue in
                onBeginChange()
                layer.strokeDashLength = min(max(newValue, 1), 24)
            }
        )
    }

    private var strokeColorBinding: Binding<Color> {
        Binding(
            get: { layer.strokeColor.color },
            set: { newColor in
                onBeginChange()
                var updated = RGBAColor(newColor)
                updated.alpha = layer.strokeColor.alpha
                layer.strokeColor = updated
            }
        )
    }

    private var strokeWidthBinding: Binding<Double> {
        Binding(
            get: { layer.strokeWidth },
            set: { newValue in
                onBeginChange()
                layer.strokeWidth = min(max(newValue, 0), 40)
            }
        )
    }

    private var effectsSection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("Effects")
                    .font(GmFont.label)
                    .foregroundStyle(Theme.textSecondary)

                Spacer(minLength: 0)

                Menu {
                    Button {
                        addEffect(.shadow)
                    } label: {
                        Label("Drop shadow", systemImage: LayerEffectKind.shadow.symbolName)
                    }
                    Button {
                        addEffect(.blur)
                    } label: {
                        Label("Layer blur", systemImage: LayerEffectKind.blur.symbolName)
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 28, height: 26)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .accessibilityLabel("Add effect")
            }

            ForEach(layer.effects) { effect in
                if let binding = effectBinding(effect.id) {
                    EffectEditor(
                        effect: binding,
                        onBeginChange: onBeginChange,
                        onRemove: { removeEffect(effect.id) }
                    )
                }
            }
        }
    }

    private func effectBinding(_ id: UUID) -> Binding<LayerEffect>? {
        guard let fallback = layer.effects.first(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { layer.effects.first(where: { $0.id == id }) ?? fallback },
            set: { newValue in
                guard let index = layer.effects.firstIndex(where: { $0.id == id }) else { return }
                layer.effects[index] = newValue
            }
        )
    }

    private func addEffect(_ kind: LayerEffectKind) {
        onBeginChange()
        layer.effects.append(LayerEffect(kind: kind))
    }

    private func removeEffect(_ id: UUID) {
        onBeginChange()
        layer.effects.removeAll { $0.id == id }
    }

    // MARK: - Auto layout

    private var autoLayoutDirection: AutoLayoutDirection {
        layer.autoLayout?.direction ?? .column
    }

    private var autoLayoutAlignment: AutoLayoutAlignment {
        layer.autoLayout?.alignment ?? .start
    }

    private var autoLayoutSection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("Auto layout")
                    .font(GmFont.label)
                    .foregroundStyle(Theme.textSecondary)

                Spacer(minLength: 0)

                Button {
                    if layer.kind == .frame {
                        toggleAutoLayout()
                    } else {
                        onWrapInAutoLayout()
                    }
                } label: {
                    Text(layer.kind == .frame && layer.autoLayout != nil ? "Remove" : "Add")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(layer.kind == .frame && layer.autoLayout != nil ? Theme.danger : Theme.iris)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(layer.kind == .frame && layer.autoLayout != nil ? "Remove auto layout" : "Add auto layout")
            }

            if layer.autoLayout != nil {
                HStack(spacing: 6) {
                    directionButton(.column)
                    directionButton(.row)
                    NumberField(title: "Gap", value: autoLayoutGapBinding)
                    NumberField(title: "Pad", value: autoLayoutPaddingBinding)
                }

                HStack(spacing: 4) {
                    ForEach(AutoLayoutAlignment.allCases) { option in
                        Button {
                            onBeginChange()
                            var layout = layer.autoLayout ?? AutoLayout()
                            layout.alignment = option
                            layer.autoLayout = layout
                        } label: {
                            Text(option.title)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(autoLayoutAlignment == option ? Color.white : Theme.textSecondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 28)
                                .background {
                                    if autoLayoutAlignment == option {
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(Theme.iris)
                                    }
                                }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Align \(option.title)")
                    }
                }
                .padding(2)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
        }
    }

    private func directionButton(_ direction: AutoLayoutDirection) -> some View {
        Button {
            onBeginChange()
            var layout = layer.autoLayout ?? AutoLayout()
            layout.direction = direction
            layer.autoLayout = layout
        } label: {
            Image(systemName: direction.symbolName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(autoLayoutDirection == direction ? Color.white : Theme.textSecondary)
                .frame(width: 36, height: 28)
                .background {
                    if autoLayoutDirection == direction {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Theme.iris)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(direction.title)
    }

    private var autoLayoutGapBinding: Binding<Double> {
        Binding(
            get: { layer.autoLayout?.gap ?? 16 },
            set: { newValue in
                onBeginChange()
                var layout = layer.autoLayout ?? AutoLayout()
                layout.gap = min(max(newValue, 0), 200)
                layer.autoLayout = layout
            }
        )
    }

    private var autoLayoutPaddingBinding: Binding<Double> {
        Binding(
            get: { layer.autoLayout?.padding ?? 16 },
            set: { newValue in
                onBeginChange()
                var layout = layer.autoLayout ?? AutoLayout()
                layout.padding = min(max(newValue, 0), 200)
                layer.autoLayout = layout
            }
        )
    }

    private func toggleAutoLayout() {
        onBeginChange()
        if layer.autoLayout == nil {
            layer.autoLayout = AutoLayout()
        } else {
            layer.autoLayout = nil
        }
    }

    // MARK: - Prototype

    private var prototypeSection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text("Prototype")
                    .font(GmFont.label)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 62, alignment: .leading)

                if frames.isEmpty {
                    Text("Add another frame to interact")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.textTertiary)
                } else {
                    Text(prototypeLinks.isEmpty ? "None" : prototypeSummary)
                        .font(.system(size: 12))
                        .foregroundStyle(prototypeLinks.isEmpty ? Theme.textTertiary : Theme.textPrimary)
                }

                Spacer(minLength: 0)
            }

            ForEach(prototypeLinks) { link in
                interactionRow(link)
                    .draggable(link.id.uuidString)
                    .dropDestination(for: String.self) { items, _ in
                        guard let raw = items.first,
                              let dropped = UUID(uuidString: raw),
                              dropped != link.id
                        else { return false }
                        onMoveInteraction(dropped, link.id)
                        return true
                    }
            }

            Button(action: onAddInteraction) {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                    Text("Add interaction")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(Theme.iris)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(Theme.outline, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(frames.isEmpty)
            .opacity(frames.isEmpty ? 0.5 : 1)
            .accessibilityLabel("Add an interaction")

            Text("The first interaction whose trigger fires wins in Present.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var prototypeSummary: String {
        prototypeLinks.count == 1 ? "1 interaction" : "\(prototypeLinks.count) interactions"
    }

    private func interactionRow(_ link: PrototypeLink) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
                    .frame(width: 16)

                Menu {
                    ForEach(PrototypeTrigger.allCases) { trigger in
                        Button {
                            setInteraction(link) { $0.trigger = trigger }
                        } label: {
                            if trigger == link.trigger {
                                Label(trigger.title, systemImage: "checkmark")
                            } else {
                                Text(trigger.title)
                            }
                        }
                    }
                } label: {
                    menuLabel(link.trigger.title)
                }

                Menu {
                    ForEach(frames) { target in
                        Button {
                            onChangeInteraction(link.id, target.id)
                        } label: {
                            if target.id == link.toID {
                                Label(target.name, systemImage: "checkmark")
                            } else {
                                Text(target.name)
                            }
                        }
                    }
                } label: {
                    menuLabel(prototypeTargetName(link) ?? "Choose a frame")
                }

                Button {
                    onRemoveInteraction(link.id)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(width: 22, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove interaction")
            }

            HStack(spacing: 8) {
                Menu {
                    ForEach(PrototypeTransition.allCases) { transition in
                        Button {
                            setInteraction(link) { $0.transition = transition }
                        } label: {
                            if transition == link.transition {
                                Label(transition.title, systemImage: "checkmark")
                            } else {
                                Text(transition.title)
                            }
                        }
                    }
                } label: {
                    menuLabel(link.transition.title)
                }

                if link.transition != .instant {
                    NumberField(
                        title: "Sec",
                        value: numberBinding(for: link, keyPath: \.duration, range: 0.1...2)
                    )
                    .frame(width: 78)

                    Menu {
                        ForEach(PrototypeEasing.allCases) { easing in
                            Button {
                                setInteraction(link) { $0.easing = easing }
                            } label: {
                                if easing == link.easing {
                                    Label(easing.title, systemImage: "checkmark")
                                } else {
                                    Text(easing.title)
                                }
                            }
                        }
                    } label: {
                        menuLabel(link.easing.title)
                    }
                }

                Spacer(minLength: 0)
            }

            if link.trigger == .delay {
                HStack(spacing: 8) {
                    Text("Delay")
                        .font(GmFont.label)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 42, alignment: .leading)

                    NumberField(
                        title: "Sec",
                        value: numberBinding(for: link, keyPath: \.delay, range: 0.1...10)
                    )
                    .frame(width: 92)

                    Spacer(minLength: 0)
                }
            }

            HStack(spacing: 8) {
                Text("Opens")
                    .font(GmFont.label)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 42, alignment: .leading)

                Button {
                    setInteraction(link) { $0.overlay.toggle() }
                } label: {
                    menuLabel(link.overlay ? "As overlay" : "In place")
                }
                .buttonStyle(.plain)

                if link.overlay {
                    Menu {
                        ForEach(OverlayPosition.allCases) { position in
                            Button {
                                setInteraction(link) { $0.position = position }
                            } label: {
                                if position == link.position {
                                    Label(position.title, systemImage: "checkmark")
                                } else {
                                    Text(position.title)
                                }
                            }
                        }
                    } label: {
                        menuLabel(link.position.title)
                    }

                    Button {
                        setInteraction(link) { $0.dimBackground.toggle() }
                    } label: {
                        menuLabel(link.dimBackground ? "Dimmed" : "Clear")
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 0)
            }
        }
        .padding(8)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func setInteraction(_ link: PrototypeLink, _ mutate: (inout PrototypeLink) -> Void) {
        var updated = prototypeLinks.first { $0.id == link.id } ?? link
        mutate(&updated)
        onUpdateInteraction(updated)
    }

    private func numberBinding(
        for link: PrototypeLink,
        keyPath: WritableKeyPath<PrototypeLink, Double>,
        range: ClosedRange<Double>
    ) -> Binding<Double> {
        Binding(
            get: {
                let current = prototypeLinks.first { $0.id == link.id } ?? link
                return current[keyPath: keyPath]
            },
            set: { value in
                setInteraction(link) { updated in
                    updated[keyPath: keyPath] = min(max(value, range.lowerBound), range.upperBound)
                }
            }
        )
    }

    private func prototypeTargetName(_ link: PrototypeLink) -> String? {
        frames.first { $0.id == link.toID }?.name
    }

    // MARK: - Export

    private var exportSection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                if layer.exportFormat != .pdf {
                    Menu {
                        ForEach([1.0, 2.0, 3.0], id: \.self) { value in
                            Button {
                                onBeginChange()
                                layer.exportScale = value
                            } label: {
                                if layer.exportScale == value {
                                    Label("\(Int(value))x", systemImage: "checkmark")
                                } else {
                                    Text("\(Int(value))x")
                                }
                            }
                        }
                    } label: {
                        menuLabel("\(Int(layer.exportScale))x")
                    }
                }

                Menu {
                    ForEach(ExportFormat.allCases) { format in
                        Button {
                            onBeginChange()
                            layer.exportFormat = format
                        } label: {
                            if layer.exportFormat == format {
                                Label(format.rawValue, systemImage: "checkmark")
                            } else {
                                Text(format.rawValue)
                            }
                        }
                    }
                } label: {
                    menuLabel(layer.exportFormat.rawValue)
                }
            }

            Button(action: onExport) {
                Text(exportButtonTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(Theme.iris, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private var exportButtonTitle: String {
        if layer.exportFormat == .pdf {
            return "Export page as PDF"
        }
        return layer.kind == .frame ? "Export frame" : "Export \(layer.name)"
    }

    // MARK: - Bindings

    private var colorBinding: Binding<Color> {
        Binding(
            get: { layer.fill.color },
            set: { newColor in
                onBeginChange()
                var updated = RGBAColor(newColor)
                updated.alpha = layer.fill.alpha
                layer.fill = updated
            }
        )
    }

    private func doubleBinding(_ keyPath: WritableKeyPath<DesignLayer, Double>) -> Binding<Double> {
        Binding(
            get: { layer[keyPath: keyPath] },
            set: { newValue in
                onBeginChange()
                layer[keyPath: keyPath] = newValue
            }
        )
    }

    private var widthBinding: Binding<Double> {
        Binding(
            get: { layer.width },
            set: { newValue in
                onBeginChange()
                layer.width = max(newValue, 8)
                refitText()
            }
        )
    }

    private var fontSizeBinding: Binding<Double> {
        Binding(
            get: { layer.fontSize },
            set: { newValue in
                onBeginChange()
                layer.fontSize = min(max(newValue, 4), 400)
                refitText()
            }
        )
    }

    private var lineHeightBinding: Binding<Double> {
        Binding(
            get: { layer.lineHeight },
            set: { newValue in
                onBeginChange()
                layer.lineHeight = min(max(newValue, 40), 400)
                refitText()
            }
        )
    }

    private var letterSpacingBinding: Binding<Double> {
        Binding(
            get: { layer.letterSpacing },
            set: { newValue in
                onBeginChange()
                layer.letterSpacing = newValue
            }
        )
    }

    private func refitText() {
        guard isText else { return }
        let size = TextLayout.fittedSize(for: layer)
        layer.width = size.width
        layer.height = size.height
    }
}

private struct EffectEditor: View {
    @Binding var effect: LayerEffect
    var onBeginChange: () -> Void
    var onRemove: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: effect.kind.symbolName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 16)

                Text(effect.kind.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)

                Spacer(minLength: 0)

                Button(action: onRemove) {
                    Image(systemName: "minus.circle")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(width: 26, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove effect")
            }

            if effect.kind == .shadow {
                HStack(spacing: 6) {
                    numberField("X", value: $effect.x)
                    numberField("Y", value: $effect.y)
                    numberField("Blur", value: $effect.blur)

                    ColorPicker("Shadow colour", selection: colorBinding, supportsOpacity: true)
                        .labelsHidden()
                        .frame(width: 28, height: 30)
                }
            } else {
                HStack(spacing: 6) {
                    numberField("Radius", value: $effect.radius)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(8)
        .background(Theme.field.opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func numberField(_ title: String, value: Binding<Double>) -> some View {
        NumberField(
            title: title,
            value: Binding(
                get: { value.wrappedValue },
                set: { newValue in
                    onBeginChange()
                    value.wrappedValue = newValue
                }
            )
        )
    }

    private var colorBinding: Binding<Color> {
        Binding(
            get: { effect.color.color },
            set: { newColor in
                onBeginChange()
                var updated = RGBAColor(newColor)
                updated.alpha = effect.color.alpha
                effect.color = updated
            }
        )
    }
}

#Preview {
    InspectorCard(
        layer: .constant(
            DesignLayer(
                kind: .text,
                name: "Text 1",
                x: 24,
                y: 120,
                width: 240,
                height: 40,
                fill: .ink,
                text: "Fresh from the farm",
                fontSize: 18
            )
        ),
        onDelete: {}
    )
    .preferredColorScheme(.dark)
}

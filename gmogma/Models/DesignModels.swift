//
//  DesignModels.swift
//  gmogma
//
//  Core data types: pages, layers, colours, a design file and the editor tools.
//

import SwiftUI
import UIKit

enum LayerKind: String, Codable, Hashable, CaseIterable {
    case frame
    case rectangle
    case ellipse
    case line
    case arrow
    case star
    case polygon
    case text
    case sticky
    case stroke
    case group
    case component
    case instance

    var displayName: String {
        switch self {
        case .frame: return "Frame"
        case .rectangle: return "Rectangle"
        case .ellipse: return "Ellipse"
        case .line: return "Line"
        case .arrow: return "Arrow"
        case .star: return "Star"
        case .polygon: return "Polygon"
        case .text: return "Text"
        case .sticky: return "Sticky note"
        case .stroke: return "Stroke"
        case .group: return "Group"
        case .component: return "Component"
        case .instance: return "Instance"
        }
    }

    var symbolName: String {
        switch self {
        case .frame: return "square.dashed"
        case .rectangle: return "rectangle"
        case .ellipse: return "circle"
        case .line: return "line.diagonal"
        case .arrow: return "arrow.up.right"
        case .star: return "star"
        case .polygon: return "hexagon"
        case .text: return "textformat"
        case .sticky: return "note.text"
        case .stroke: return "scribble"
        case .group: return "square.on.square"
        case .component: return "diamond.fill"
        case .instance: return "diamond"
        }
    }
}

enum DocumentKind: String, Codable, Hashable, CaseIterable {
    case design
    case board

    var title: String {
        switch self {
        case .design: return "Design"
        case .board: return "Board"
        }
    }

    var newDocumentName: String {
        switch self {
        case .design: return "Untitled design"
        case .board: return "Untitled board"
        }
    }

    var symbolName: String {
        switch self {
        case .design: return "pencil"
        case .board: return "note.text"
        }
    }
}

struct BoardConnection: Identifiable, Codable, Hashable {
    var id = UUID()
    var fromID: UUID
    var toID: UUID
}

enum PrototypeTrigger: String, Codable, Hashable, CaseIterable, Identifiable {
    case click
    case drag
    case delay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .click: return "Click"
        case .drag: return "Drag"
        case .delay: return "After delay"
        }
    }
}

enum PrototypeTransition: String, Codable, Hashable, CaseIterable, Identifiable {
    case instant
    case dissolve
    case slideLeft
    case slideRight
    case slideUp
    case slideDown
    case push
    case moveIn

    var id: String { rawValue }

    var title: String {
        switch self {
        case .instant: return "Instant"
        case .dissolve: return "Dissolve"
        case .slideLeft: return "Slide left"
        case .slideRight: return "Slide right"
        case .slideUp: return "Slide up"
        case .slideDown: return "Slide down"
        case .push: return "Push"
        case .moveIn: return "Move in"
        }
    }
}

enum PrototypeEasing: String, Codable, Hashable, CaseIterable, Identifiable {
    case linear
    case easeIn
    case easeOut
    case easeInOut

    var id: String { rawValue }

    var title: String {
        switch self {
        case .linear: return "Linear"
        case .easeIn: return "Ease in"
        case .easeOut: return "Ease out"
        case .easeInOut: return "Ease both"
        }
    }
}

enum OverlayPosition: String, Codable, Hashable, CaseIterable, Identifiable {
    case topLeft
    case topCenter
    case center
    case bottomSheet

    var id: String { rawValue }

    var title: String {
        switch self {
        case .topLeft: return "Top left"
        case .topCenter: return "Top centre"
        case .center: return "Centre"
        case .bottomSheet: return "Bottom sheet"
        }
    }
}

struct PrototypeLink: Identifiable, Codable, Hashable {
    var id = UUID()
    var fromID: UUID
    var toID: UUID
    /// The tap hotspot, relative to the frame's top-left corner.
    var triggerRect: CGRect
    var trigger: PrototypeTrigger = .click
    /// Seconds a delayed trigger waits before it fires.
    var delay: Double = 0.6
    var transition: PrototypeTransition = .instant
    /// Seconds the transition takes.
    var duration: Double = 0.3
    var easing: PrototypeEasing = .easeOut
    /// Opens the target over this frame instead of replacing it.
    var overlay: Bool = false
    var position: OverlayPosition = .center
    var dimBackground: Bool = true

    init(
        id: UUID = UUID(),
        fromID: UUID,
        toID: UUID,
        triggerRect: CGRect,
        trigger: PrototypeTrigger = .click,
        delay: Double = 0.6,
        transition: PrototypeTransition = .instant,
        duration: Double = 0.3,
        easing: PrototypeEasing = .easeOut,
        overlay: Bool = false,
        position: OverlayPosition = .center,
        dimBackground: Bool = true
    ) {
        self.id = id
        self.fromID = fromID
        self.toID = toID
        self.triggerRect = triggerRect
        self.trigger = trigger
        self.delay = delay
        self.transition = transition
        self.duration = duration
        self.easing = easing
        self.overlay = overlay
        self.position = position
        self.dimBackground = dimBackground
    }

    /// Files saved before triggers and transitions existed keep their links.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        fromID = try container.decode(UUID.self, forKey: .fromID)
        toID = try container.decode(UUID.self, forKey: .toID)
        triggerRect = try container.decodeIfPresent(CGRect.self, forKey: .triggerRect) ?? .zero
        trigger = try container.decodeIfPresent(PrototypeTrigger.self, forKey: .trigger) ?? .click
        delay = try container.decodeIfPresent(Double.self, forKey: .delay) ?? 0.6
        transition = try container.decodeIfPresent(PrototypeTransition.self, forKey: .transition) ?? .instant
        duration = try container.decodeIfPresent(Double.self, forKey: .duration) ?? 0.3
        easing = try container.decodeIfPresent(PrototypeEasing.self, forKey: .easing) ?? .easeOut
        overlay = try container.decodeIfPresent(Bool.self, forKey: .overlay) ?? false
        position = try container.decodeIfPresent(OverlayPosition.self, forKey: .position) ?? .center
        dimBackground = try container.decodeIfPresent(Bool.self, forKey: .dimBackground) ?? true
    }

    private enum CodingKeys: String, CodingKey {
        case id, fromID, toID, triggerRect, trigger, delay, transition, duration, easing
        case overlay, position, dimBackground
    }
}

struct CommentMessage: Identifiable, Codable, Hashable {
    var id = UUID()
    var author = "You"
    var text = ""
    var createdAt = Date()
}

struct CanvasComment: Identifiable, Codable, Hashable {
    var id = UUID()
    var number = 1
    var x: Double = 0
    var y: Double = 0
    var isResolved = false
    var pageID: UUID?
    var pinnedLayerID: UUID?
    var messages: [CommentMessage] = []
}

enum StyleKind: String, Codable, Hashable, CaseIterable, Identifiable {
    case color
    case text

    var id: String { rawValue }

    var title: String {
        switch self {
        case .color: return "Colour"
        case .text: return "Text"
        }
    }

    var symbolName: String {
        switch self {
        case .color: return "paintpalette"
        case .text: return "textformat"
        }
    }
}

struct LayerStyle: Identifiable, Codable, Hashable {
    var id = UUID()
    var name = "Style"
    var kind: StyleKind = .color
    var color: RGBAColor?
    var fontFamily: TextFamily?
    var textWeight: TextWeight?
    var fontSize: Double?
    var lineHeight: Double?
    var letterSpacing: Double?
    var textAlignment: TextAlign?
}

struct DevicePreset: Identifiable, Hashable {
    let id: String
    let name: String
    let width: Double
    let height: Double
    let symbolName: String

    var sizeLabel: String {
        "\(Int(width)) × \(Int(height))"
    }

    static let all: [DevicePreset] = [
        DevicePreset(id: "iphone-16", name: "iPhone 16", width: 393, height: 852, symbolName: "iphone"),
        DevicePreset(id: "iphone-16-pro-max", name: "iPhone 16 Pro Max", width: 440, height: 956, symbolName: "iphone"),
        DevicePreset(id: "ipad-11", name: "iPad 11-inch", width: 834, height: 1194, symbolName: "ipad"),
        DevicePreset(id: "desktop-1440", name: "Desktop", width: 1440, height: 1024, symbolName: "display"),
        DevicePreset(id: "square-1080", name: "Square post", width: 1080, height: 1080, symbolName: "square")
    ]
}

enum AutoLayoutDirection: String, Codable, Hashable, CaseIterable, Identifiable {
    case row
    case column

    var id: String { rawValue }

    var title: String {
        switch self {
        case .row: return "Row"
        case .column: return "Column"
        }
    }

    var symbolName: String {
        switch self {
        case .row: return "arrow.right"
        case .column: return "arrow.down"
        }
    }
}

enum AutoLayoutAlignment: String, Codable, Hashable, CaseIterable, Identifiable {
    case start
    case center
    case end

    var id: String { rawValue }

    var title: String {
        switch self {
        case .start: return "Start"
        case .center: return "Center"
        case .end: return "End"
        }
    }
}

struct AutoLayout: Codable, Hashable {
    var direction: AutoLayoutDirection = .column
    var gap: Double = 16
    var padding: Double = 16
    var alignment: AutoLayoutAlignment = .start
}

enum LayerEffectKind: String, Codable, Hashable, CaseIterable, Identifiable {
    case shadow
    case blur

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shadow: return "Drop shadow"
        case .blur: return "Layer blur"
        }
    }

    var symbolName: String {
        switch self {
        case .shadow: return "square.on.square"
        case .blur: return "drop.halffull"
        }
    }
}

struct LayerEffect: Identifiable, Codable, Hashable {
    var id = UUID()
    var kind: LayerEffectKind = .shadow
    var x: Double = 0
    var y: Double = 4
    var blur: Double = 12
    var radius: Double = 8
    var color: RGBAColor = RGBAColor(hex: 0x000000, alpha: 0.25)
}

enum ImageFillMode: String, Codable, Hashable, CaseIterable, Identifiable {
    case fill = "Fill"
    case stretch = "Stretch"

    var id: String { rawValue }
    var title: String { rawValue }
}

enum StrokeCapStyle: String, Codable, Hashable, CaseIterable, Identifiable {
    case round = "Round"
    case square = "Square"

    var id: String { rawValue }
    var title: String { rawValue }
}

/// How a text layer's frame follows its content.
enum TextSizing: String, Codable, Hashable, CaseIterable, Identifiable {
    case autoWidth = "Auto width"
    case autoHeight = "Auto height"
    case fixed = "Fixed"

    var id: String { rawValue }
    var title: String { rawValue }

    var shortTitle: String {
        switch self {
        case .autoWidth: return "Auto W"
        case .autoHeight: return "Auto H"
        case .fixed: return "Fixed"
        }
    }
}

enum TextFamily: String, Codable, Hashable, CaseIterable, Identifiable {
    case system = "System"
    case rounded = "Rounded"
    case serif = "Serif"
    case mono = "Mono"

    var id: String { rawValue }
    var title: String { rawValue }
}

enum TextWeight: String, Codable, Hashable, CaseIterable, Identifiable {
    case light
    case regular
    case medium
    case semibold
    case bold

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Light"
        case .regular: return "Regular"
        case .medium: return "Medium"
        case .semibold: return "Semibold"
        case .bold: return "Bold"
        }
    }

    var fontWeight: Font.Weight {
        switch self {
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        }
    }

    var uiWeight: UIFont.Weight {
        switch self {
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        }
    }
}

enum ExportFormat: String, Codable, Hashable, CaseIterable, Identifiable {
    case png = "PNG"
    case jpeg = "JPEG"
    case pdf = "PDF"

    var id: String { rawValue }
}

enum AlignEdge: String, CaseIterable, Identifiable {
    case leading
    case centerX
    case trailing
    case top
    case centerY
    case bottom

    var id: String { rawValue }

    var isHorizontal: Bool {
        switch self {
        case .leading, .centerX, .trailing: return true
        case .top, .centerY, .bottom: return false
        }
    }

    var title: String {
        switch self {
        case .leading: return "Align left"
        case .centerX: return "Align horizontal centres"
        case .trailing: return "Align right"
        case .top: return "Align top"
        case .centerY: return "Align vertical centres"
        case .bottom: return "Align bottom"
        }
    }
}

enum DistributeAxis: String, CaseIterable, Identifiable {
    case horizontal
    case vertical

    var id: String { rawValue }

    var title: String {
        switch self {
        case .horizontal: return "Across"
        case .vertical: return "Down"
        }
    }

    var accessibilityTitle: String {
        switch self {
        case .horizontal: return "Distribute horizontally"
        case .vertical: return "Distribute vertically"
        }
    }

    var symbolName: String {
        switch self {
        case .horizontal: return "arrow.left.and.right"
        case .vertical: return "arrow.up.and.down"
        }
    }
}

enum TextAlign: String, Codable, Hashable, CaseIterable, Identifiable {
    case leading
    case center
    case trailing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .leading: return "Left"
        case .center: return "Center"
        case .trailing: return "Right"
        }
    }

    var symbolName: String {
        switch self {
        case .leading: return "text.alignleft"
        case .center: return "text.aligncenter"
        case .trailing: return "text.alignright"
        }
    }

    var swiftUIAlignment: TextAlignment {
        switch self {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }
}

struct RGBAColor: Codable, Hashable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    init(_ color: Color) {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 1
        if UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            self.init(red: Double(red), green: Double(green), blue: Double(blue), alpha: Double(alpha))
        } else {
            self.init(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)
        }
    }

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    var hexString: String {
        String(
            format: "%02X%02X%02X",
            Int((red * 255).rounded()),
            Int((green * 255).rounded()),
            Int((blue * 255).rounded())
        )
    }

    static let white = RGBAColor(hex: 0xFFFFFF)
    static let ink = RGBAColor(hex: 0x17171A)
    static let iris = RGBAColor(hex: 0x6E5BFF)
    static let amber = RGBAColor(hex: 0xFFC857)
}

struct DesignLayer: Identifiable, Codable, Hashable {
    var id: UUID
    var kind: LayerKind
    var name: String
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    var fill: RGBAColor
    var cornerRadius: Double
    var runsUpward: Bool
    var innerRadius: Double
    var polygonSides: Int
    var rotation: Double
    var flipsHorizontally: Bool
    var flipsVertically: Bool
    var opacity: Double
    var parentID: UUID?
    var isLocked: Bool
    var isHidden: Bool
    var text: String
    var fontFamily: TextFamily
    var textWeight: TextWeight
    var fontSize: Double
    var lineHeight: Double
    var letterSpacing: Double
    var textAlignment: TextAlign
    var textSizing: TextSizing
    var exportScale: Double
    var exportFormat: ExportFormat
    var points: [CGPoint]
    var strokeWidth: Double
    var componentID: UUID?
    var autoLayout: AutoLayout?
    var isStrokeEnabled: Bool
    var strokeColor: RGBAColor
    var isDashedStroke: Bool
    var strokeDashLength: Double
    var strokeCap: StrokeCapStyle
    var effects: [LayerEffect]
    var imageData: Data?
    var imageFillMode: ImageFillMode
    var imageScale: Double
    var imageOffsetX: Double
    var imageOffsetY: Double
    var usesGradient: Bool
    var gradientStartColor: RGBAColor
    var gradientEndColor: RGBAColor
    var gradientStartPosition: Double
    var gradientEndPosition: Double
    var gradientAngle: Double
    var styleID: UUID?
    var presetName: String?

    init(
        id: UUID = UUID(),
        kind: LayerKind,
        name: String,
        x: Double,
        y: Double,
        width: Double,
        height: Double,
        fill: RGBAColor,
        cornerRadius: Double = 0,
        runsUpward: Bool = false,
        innerRadius: Double = 0.5,
        polygonSides: Int = 6,
        rotation: Double = 0,
        flipsHorizontally: Bool = false,
        flipsVertically: Bool = false,
        opacity: Double = 1,
        parentID: UUID? = nil,
        isLocked: Bool = false,
        isHidden: Bool = false,
        text: String = "",
        fontFamily: TextFamily = .system,
        textWeight: TextWeight = .regular,
        fontSize: Double = 16,
        lineHeight: Double = 120,
        letterSpacing: Double = 0,
        textAlignment: TextAlign = .leading,
        textSizing: TextSizing = .fixed,
        exportScale: Double = 1,
        exportFormat: ExportFormat = .png,
        points: [CGPoint] = [],
        strokeWidth: Double = 1,
        componentID: UUID? = nil,
        autoLayout: AutoLayout? = nil,
        isStrokeEnabled: Bool = false,
        strokeColor: RGBAColor = RGBAColor(hex: 0x000000),
        isDashedStroke: Bool = false,
        strokeDashLength: Double = 2,
        strokeCap: StrokeCapStyle = .round,
        effects: [LayerEffect] = [],
        imageData: Data? = nil,
        imageFillMode: ImageFillMode = .fill,
        imageScale: Double = 1,
        imageOffsetX: Double = 0,
        imageOffsetY: Double = 0,
        usesGradient: Bool = false,
        gradientStartColor: RGBAColor = RGBAColor(hex: 0x6E5BFF),
        gradientEndColor: RGBAColor = RGBAColor(hex: 0xFF6B4A),
        gradientStartPosition: Double = 0,
        gradientEndPosition: Double = 1,
        gradientAngle: Double = 90,
        styleID: UUID? = nil,
        presetName: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.name = name
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.fill = fill
        self.cornerRadius = cornerRadius
        self.runsUpward = runsUpward
        self.innerRadius = innerRadius
        self.polygonSides = polygonSides
        self.rotation = rotation
        self.flipsHorizontally = flipsHorizontally
        self.flipsVertically = flipsVertically
        self.opacity = opacity
        self.parentID = parentID
        self.isLocked = isLocked
        self.isHidden = isHidden
        self.text = text
        self.fontFamily = fontFamily
        self.textWeight = textWeight
        self.fontSize = fontSize
        self.lineHeight = lineHeight
        self.letterSpacing = letterSpacing
        self.textAlignment = textAlignment
        self.textSizing = textSizing
        self.exportScale = exportScale
        self.exportFormat = exportFormat
        self.points = points
        self.strokeWidth = strokeWidth
        self.componentID = componentID
        self.autoLayout = autoLayout
        self.isStrokeEnabled = isStrokeEnabled
        self.strokeColor = strokeColor
        self.isDashedStroke = isDashedStroke
        self.strokeDashLength = strokeDashLength
        self.strokeCap = strokeCap
        self.effects = effects
        self.imageData = imageData
        self.imageFillMode = imageFillMode
        self.imageScale = imageScale
        self.imageOffsetX = imageOffsetX
        self.imageOffsetY = imageOffsetY
        self.usesGradient = usesGradient
        self.gradientStartColor = gradientStartColor
        self.gradientEndColor = gradientEndColor
        self.gradientStartPosition = gradientStartPosition
        self.gradientEndPosition = gradientEndPosition
        self.gradientAngle = gradientAngle
        self.styleID = styleID
        self.presetName = presetName
    }

    var rect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, name, x, y, width, height, fill, cornerRadius, opacity, parentID, isLocked, isHidden
        case runsUpward, innerRadius, polygonSides, rotation
        case flipsHorizontally, flipsVertically
        case text, fontFamily, textWeight, fontSize, lineHeight, letterSpacing, textAlignment
        case textSizing
        case exportScale, exportFormat
        case points, strokeWidth
        case componentID, autoLayout
        case isStrokeEnabled, strokeColor, effects
        case isDashedStroke, strokeDashLength, strokeCap
        case imageData, imageFillMode, imageScale, imageOffsetX, imageOffsetY
        case usesGradient, gradientStartColor, gradientEndColor
        case gradientStartPosition, gradientEndPosition, gradientAngle
        case styleID
        case presetName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        kind = try container.decodeIfPresent(LayerKind.self, forKey: .kind) ?? .rectangle
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Layer"
        x = try container.decodeIfPresent(Double.self, forKey: .x) ?? 0
        y = try container.decodeIfPresent(Double.self, forKey: .y) ?? 0
        width = try container.decodeIfPresent(Double.self, forKey: .width) ?? 100
        height = try container.decodeIfPresent(Double.self, forKey: .height) ?? 100
        fill = try container.decodeIfPresent(RGBAColor.self, forKey: .fill) ?? .iris
        cornerRadius = try container.decodeIfPresent(Double.self, forKey: .cornerRadius) ?? 0
        runsUpward = try container.decodeIfPresent(Bool.self, forKey: .runsUpward) ?? false
        innerRadius = try container.decodeIfPresent(Double.self, forKey: .innerRadius) ?? 0.5
        polygonSides = try container.decodeIfPresent(Int.self, forKey: .polygonSides) ?? 6
        rotation = try container.decodeIfPresent(Double.self, forKey: .rotation) ?? 0
        flipsHorizontally = try container.decodeIfPresent(Bool.self, forKey: .flipsHorizontally) ?? false
        flipsVertically = try container.decodeIfPresent(Bool.self, forKey: .flipsVertically) ?? false
        opacity = try container.decodeIfPresent(Double.self, forKey: .opacity) ?? 1
        parentID = try container.decodeIfPresent(UUID.self, forKey: .parentID)
        isLocked = try container.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
        isHidden = try container.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        fontFamily = try container.decodeIfPresent(TextFamily.self, forKey: .fontFamily) ?? .system
        textWeight = try container.decodeIfPresent(TextWeight.self, forKey: .textWeight) ?? .regular
        fontSize = try container.decodeIfPresent(Double.self, forKey: .fontSize) ?? 16
        lineHeight = try container.decodeIfPresent(Double.self, forKey: .lineHeight) ?? 120
        letterSpacing = try container.decodeIfPresent(Double.self, forKey: .letterSpacing) ?? 0
        textAlignment = try container.decodeIfPresent(TextAlign.self, forKey: .textAlignment) ?? .leading
        textSizing = try container.decodeIfPresent(TextSizing.self, forKey: .textSizing) ?? .fixed
        exportScale = try container.decodeIfPresent(Double.self, forKey: .exportScale) ?? 1
        exportFormat = try container.decodeIfPresent(ExportFormat.self, forKey: .exportFormat) ?? .png
        points = try container.decodeIfPresent([CGPoint].self, forKey: .points) ?? []
        strokeWidth = try container.decodeIfPresent(Double.self, forKey: .strokeWidth) ?? 1
        componentID = try container.decodeIfPresent(UUID.self, forKey: .componentID)
        autoLayout = try container.decodeIfPresent(AutoLayout.self, forKey: .autoLayout)
        isStrokeEnabled = try container.decodeIfPresent(Bool.self, forKey: .isStrokeEnabled) ?? false
        strokeColor = try container.decodeIfPresent(RGBAColor.self, forKey: .strokeColor) ?? RGBAColor(hex: 0x000000)
        isDashedStroke = try container.decodeIfPresent(Bool.self, forKey: .isDashedStroke) ?? false
        strokeDashLength = try container.decodeIfPresent(Double.self, forKey: .strokeDashLength) ?? 2
        strokeCap = try container.decodeIfPresent(StrokeCapStyle.self, forKey: .strokeCap) ?? .round
        effects = try container.decodeIfPresent([LayerEffect].self, forKey: .effects) ?? []
        imageData = try container.decodeIfPresent(Data.self, forKey: .imageData)
        imageFillMode = try container.decodeIfPresent(ImageFillMode.self, forKey: .imageFillMode) ?? .fill
        imageScale = try container.decodeIfPresent(Double.self, forKey: .imageScale) ?? 1
        imageOffsetX = try container.decodeIfPresent(Double.self, forKey: .imageOffsetX) ?? 0
        imageOffsetY = try container.decodeIfPresent(Double.self, forKey: .imageOffsetY) ?? 0
        usesGradient = try container.decodeIfPresent(Bool.self, forKey: .usesGradient) ?? false
        gradientStartColor = try container.decodeIfPresent(RGBAColor.self, forKey: .gradientStartColor) ?? RGBAColor(hex: 0x6E5BFF)
        gradientEndColor = try container.decodeIfPresent(RGBAColor.self, forKey: .gradientEndColor) ?? RGBAColor(hex: 0xFF6B4A)
        gradientStartPosition = try container.decodeIfPresent(Double.self, forKey: .gradientStartPosition) ?? 0
        gradientEndPosition = try container.decodeIfPresent(Double.self, forKey: .gradientEndPosition) ?? 1
        gradientAngle = try container.decodeIfPresent(Double.self, forKey: .gradientAngle) ?? 90
        styleID = try container.decodeIfPresent(UUID.self, forKey: .styleID)
        presetName = try container.decodeIfPresent(String.self, forKey: .presetName)
    }

    /// The point the layer turns about: the middle of its own bounds.
    var rotationCentre: CGPoint {
        CGPoint(x: rect.midX, y: rect.midY)
    }

    /// Turns the layer by the given degrees, keeping the angle within a half turn either way.
    mutating func turn(by degrees: Double) {
        var value = (rotation + degrees).truncatingRemainder(dividingBy: 360)
        if value > 180 { value -= 360 }
        if value <= -180 { value += 360 }
        rotation = (value * 10).rounded() / 10
    }

    /// Turns a point of the canvas into the layer's own, unrotated space.
    func localPoint(_ point: CGPoint) -> CGPoint {
        guard abs(rotation) > 0.001 else { return point }

        let centre = rotationCentre
        let radians = CGFloat(-rotation * .pi / 180)
        let dx = point.x - centre.x
        let dy = point.y - centre.y
        return CGPoint(
            x: centre.x + dx * cos(radians) - dy * sin(radians),
            y: centre.y + dx * sin(radians) + dy * cos(radians)
        )
    }

    /// Turns a canvas-space offset into the layer's own space, mirrored axes included.
    func localVector(_ vector: CGSize) -> CGSize {
        var result = vector

        if abs(rotation) > 0.001 {
            let radians = CGFloat(-rotation * .pi / 180)
            result = CGSize(
                width: vector.width * cos(radians) - vector.height * sin(radians),
                height: vector.width * sin(radians) + vector.height * cos(radians)
            )
        }

        if flipsHorizontally { result.width = -result.width }
        if flipsVertically { result.height = -result.height }
        return result
    }

    /// The size a photo fill is drawn at before cropping, in design points.
    func imageBaseSize(forImageSize imageSize: CGSize) -> CGSize {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGSize(width: width, height: height)
        }

        switch imageFillMode {
        case .stretch:
            return CGSize(width: width, height: height)
        case .fill:
            let cover = max(width / imageSize.width, height / imageSize.height)
            return CGSize(width: imageSize.width * cover, height: imageSize.height * cover)
        }
    }

    /// How far the photo can be panned before one of its edges would come inside
    /// the shape, as a fraction of the layer's width and height.
    func imageCropLimits(forImageSize imageSize: CGSize) -> CGSize {
        let base = imageBaseSize(forImageSize: imageSize)
        let zoom = max(imageScale, 1)
        return CGSize(
            width: max(0, (base.width * zoom - width) / 2) / max(width, 1),
            height: max(0, (base.height * zoom - height) / 2) / max(height, 1)
        )
    }
}

struct DesignPage: Identifiable, Codable, Hashable {
    var id = UUID()
    var name = "Page 1"
    var layers: [DesignLayer] = []
}

/// A guide line dropped from the rulers, in design coordinates.
struct CanvasGuide: Identifiable, Codable, Hashable {
    var id = UUID()
    var isVertical: Bool
    var position: Double
}

struct DesignFile: Identifiable, Codable, Hashable {
    var id = UUID()
    var name = "Untitled design"
    var canvasWidth: Double = 390
    var canvasHeight: Double = 844
    var pages: [DesignPage] = [DesignPage()]
    var currentPageID: UUID?
    var kind: DocumentKind = .design
    var backgroundColor: RGBAColor = RGBAColor(hex: 0xFFFFFF)
    var connections: [BoardConnection] = []
    var prototypeLinks: [PrototypeLink] = []
    var comments: [CanvasComment] = []
    var styles: [LayerStyle] = []
    var guides: [CanvasGuide] = []
    var createdAt = Date()
    var updatedAt = Date()
    var isStarred = false
    var isTrashed = false

    init(
        name: String = "Untitled design",
        canvasWidth: Double = 390,
        canvasHeight: Double = 844,
        pages: [DesignPage] = [DesignPage()],
        kind: DocumentKind = .design,
        backgroundColor: RGBAColor = RGBAColor(hex: 0xFFFFFF)
    ) {
        self.name = name
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.pages = pages.isEmpty ? [DesignPage()] : pages
        self.currentPageID = self.pages.first?.id
        self.kind = kind
        self.backgroundColor = backgroundColor
    }

    // MARK: - Pages

    var activePageIndex: Int {
        if let currentPageID, let index = pages.firstIndex(where: { $0.id == currentPageID }) {
            return index
        }
        return 0
    }

    var currentPageName: String {
        guard !pages.isEmpty, pages.indices.contains(activePageIndex) else { return "Page 1" }
        return pages[activePageIndex].name
    }

    /// Layers of the active page, ordered bottom to top: the last layer is drawn on top.
    var layers: [DesignLayer] {
        get {
            guard !pages.isEmpty, pages.indices.contains(activePageIndex) else { return [] }
            return pages[activePageIndex].layers
        }
        set {
            guard !pages.isEmpty, pages.indices.contains(activePageIndex) else { return }
            pages[activePageIndex].layers = newValue
        }
    }

    mutating func selectPage(_ id: UUID) {
        guard pages.contains(where: { $0.id == id }) else { return }
        currentPageID = id
    }

    @discardableResult
    mutating func addPage() -> DesignPage {
        var page = DesignPage()
        page.name = "Page \(pages.count + 1)"
        pages.append(page)
        currentPageID = page.id
        return page
    }

    // MARK: - Layer tree

    /// Rows for the layers panel: front-most layer first, each child indented under its parent.
    func layerRows() -> [LayerRowModel] {
        let all = layers
        var childrenByParent: [UUID: [DesignLayer]] = [:]
        for layer in all {
            if let parentID = layer.parentID {
                childrenByParent[parentID, default: []].append(layer)
            }
        }

        var rows: [LayerRowModel] = []
        func append(_ layer: DesignLayer, depth: Int) {
            rows.append(LayerRowModel(layer: layer, depth: depth))
            let children = (childrenByParent[layer.id] ?? []).reversed()
            for child in children {
                append(child, depth: depth + 1)
            }
        }

        let roots = all.filter { layer in
            guard let parentID = layer.parentID else { return true }
            return !all.contains { $0.id == parentID }
        }
        for root in roots.reversed() {
            append(root, depth: 0)
        }
        return rows
    }

    static func descendants(of id: UUID, in layers: [DesignLayer]) -> [DesignLayer] {
        var result: [DesignLayer] = []
        for child in layers where child.parentID == id {
            result.append(child)
            result.append(contentsOf: descendants(of: child.id, in: layers))
        }
        return result
    }

    /// Layers that are hidden themselves or sit inside a hidden parent.
    var hiddenIDs: Set<UUID> {
        var result = Set<UUID>()
        for layer in layers where layer.isHidden {
            result.insert(layer.id)
            for child in DesignFile.descendants(of: layer.id, in: layers) {
                result.insert(child.id)
            }
        }
        return result
    }

    /// Layers that are locked themselves or sit inside a locked parent.
    var lockedIDs: Set<UUID> {
        var result = Set<UUID>()
        for layer in layers where layer.isLocked {
            result.insert(layer.id)
            for child in DesignFile.descendants(of: layer.id, in: layers) {
                result.insert(child.id)
            }
        }
        return result
    }

    /// An instance is shown under the name of the main component it points at.
    func displayName(for layer: DesignLayer) -> String {
        if layer.kind == .instance,
           let componentID = layer.componentID,
           let main = layers.first(where: { $0.id == componentID }) {
            return main.name
        }
        return layer.name
    }

    // MARK: - Styles

    func style(id: UUID) -> LayerStyle? {
        styles.first { $0.id == id }
    }

    /// Applies a style to one layer, touching only the parts that layer can take.
    mutating func applyStylePayload(_ style: LayerStyle, toLayerAt index: Int) {
        guard layers.indices.contains(index) else { return }

        switch style.kind {
        case .color:
            guard let color = style.color else { return }
            layers[index].fill = color
            layers[index].styleID = style.id

        case .text:
            guard layers[index].kind == .text else { return }
            if let family = style.fontFamily { layers[index].fontFamily = family }
            if let weight = style.textWeight { layers[index].textWeight = weight }
            if let size = style.fontSize { layers[index].fontSize = size }
            if let spacing = style.letterSpacing { layers[index].letterSpacing = spacing }
            if let alignment = style.textAlignment { layers[index].textAlignment = alignment }
            if let lineHeight = style.lineHeight { layers[index].lineHeight = lineHeight }
            layers[index].height = TextLayout.fittedHeight(for: layers[index])
            layers[index].styleID = style.id
        }
    }

    /// Pushes a style's stored values into every layer using it.
    mutating func reapplyStyle(id: UUID) {
        guard let style = style(id: id) else { return }
        for index in layers.indices where layers[index].styleID == id {
            applyStylePayload(style, toLayerAt: index)
        }
    }

    /// Moves the given layers, with everything nested in them, to the top or the bottom
    /// of their page — or of their parent when they sit inside a frame or a group.
    mutating func arrange(ids: Set<UUID>, toFront: Bool) {
        guard !ids.isEmpty else { return }

        var blocks: [(parentID: UUID?, ids: Set<UUID>)] = []
        for id in ids {
            guard let layer = layers.first(where: { $0.id == id }) else { continue }
            // A layer nested inside another selected layer travels with it.
            if let parentID = layer.parentID, ids.contains(parentID) { continue }

            var blockIDs: Set<UUID> = [id]
            for child in DesignFile.descendants(of: id, in: layers) {
                blockIDs.insert(child.id)
            }
            blocks.append((layer.parentID, blockIDs))
        }
        guard !blocks.isEmpty else { return }

        for block in blocks {
            let moving = layers.filter { block.ids.contains($0.id) }
            guard !moving.isEmpty else { continue }
            layers.removeAll { block.ids.contains($0.id) }

            let insertion: Int
            if let parentID = block.parentID,
               let parentIndex = layers.firstIndex(where: { $0.id == parentID }) {
                if toFront {
                    let family = Set([parentID] + DesignFile.descendants(of: parentID, in: layers).map { $0.id })
                    let lastFamily = layers.indices.last { family.contains(layers[$0].id) } ?? parentIndex
                    insertion = lastFamily + 1
                } else {
                    insertion = parentIndex + 1
                }
            } else {
                insertion = toFront ? layers.count : 0
            }

            layers.insert(contentsOf: moving, at: min(max(insertion, 0), layers.count))
        }
    }

    /// Sizes every text layer whose frame follows its content.
    mutating func fitTextLayers() {
        for index in layers.indices where layers[index].kind == .text {
            guard layers[index].textSizing != .fixed else { continue }

            let size = TextLayout.fittedSize(for: layers[index])
            layers[index].width = max(size.width, 8)
            layers[index].height = max(size.height, 1)
        }
    }

    /// Lays out the children of every auto layout frame: in a row or column,
    /// with the gap, padding and cross-axis alignment, hugging the contents.
    mutating func reflowAutoLayout() {
        for _ in 0..<3 {
            var changed = false

            for frameIndex in layers.indices {
                guard layers[frameIndex].kind == .frame,
                      let layout = layers[frameIndex].autoLayout
                else { continue }

                let frameID = layers[frameIndex].id
                let children = Array(layers.filter { $0.parentID == frameID }.reversed())
                guard !children.isEmpty else { continue }

                let padding = CGFloat(max(layout.padding, 0))
                let gap = CGFloat(max(layout.gap, 0))
                let frameX = CGFloat(layers[frameIndex].x)
                let frameY = CGFloat(layers[frameIndex].y)
                let frameWidth = CGFloat(layers[frameIndex].width)
                let frameHeight = CGFloat(layers[frameIndex].height)

                var cursor: CGFloat = layout.direction == .column ? frameY + padding : frameX + padding
                var primaryTotal: CGFloat = padding * 2

                for child in children {
                    guard let index = layers.firstIndex(where: { $0.id == child.id }) else { continue }
                    let childWidth = CGFloat(layers[index].width)
                    let childHeight = CGFloat(layers[index].height)

                    var newX = frameX + padding
                    var newY = frameY + padding

                    switch layout.direction {
                    case .column:
                        newY = cursor
                        switch layout.alignment {
                        case .start:
                            newX = frameX + padding
                        case .center:
                            newX = frameX + (frameWidth - childWidth) / 2
                        case .end:
                            newX = frameX + frameWidth - padding - childWidth
                        }
                        cursor += childHeight + gap
                        primaryTotal += childHeight + (primaryTotal > padding * 2 ? gap : 0)
                    case .row:
                        newX = cursor
                        switch layout.alignment {
                        case .start:
                            newY = frameY + padding
                        case .center:
                            newY = frameY + (frameHeight - childHeight) / 2
                        case .end:
                            newY = frameY + frameHeight - padding - childHeight
                        }
                        cursor += childWidth + gap
                        primaryTotal += childWidth + (primaryTotal > padding * 2 ? gap : 0)
                    }

                    if layers[index].x != Double(newX) || layers[index].y != Double(newY) {
                        layers[index].x = Double(newX)
                        layers[index].y = Double(newY)
                        changed = true
                    }
                }

                switch layout.direction {
                case .column:
                    if abs(layers[frameIndex].height - Double(primaryTotal)) > 0.5 {
                        layers[frameIndex].height = Double(primaryTotal)
                        changed = true
                    }
                case .row:
                    if abs(layers[frameIndex].width - Double(primaryTotal)) > 0.5 {
                        layers[frameIndex].width = Double(primaryTotal)
                        changed = true
                    }
                }
            }

            if !changed { break }
        }
    }

    /// Rebuilds draw order from the root layers given bottom to top. Each root keeps its subtree.
    mutating func reorderRoots(_ rootIDsBottomToTop: [UUID]) {
        let all = layers
        var rebuilt: [DesignLayer] = []
        for rootID in rootIDsBottomToTop {
            guard let root = all.first(where: { $0.id == rootID }) else { continue }
            rebuilt.append(root)
            rebuilt.append(contentsOf: DesignFile.descendants(of: rootID, in: all))
        }
        let covered = Set(rebuilt.map { $0.id })
        rebuilt.append(contentsOf: all.filter { !covered.contains($0.id) })
        layers = rebuilt
    }

    mutating func reparent(_ id: UUID, to parentID: UUID?) {
        guard let index = layers.firstIndex(where: { $0.id == id }) else { return }
        var layer = layers[index]
        guard layer.parentID != parentID else { return }
        layer.parentID = parentID
        layers.remove(at: index)
        guard let parentID, let parentIndex = layers.firstIndex(where: { $0.id == parentID }) else {
            layers.append(layer)
            return
        }
        let subtree = Set(DesignFile.descendants(of: parentID, in: layers).map { $0.id })
        var insertIndex = parentIndex + 1
        for index in layers.indices where subtree.contains(layers[index].id) {
            insertIndex = max(insertIndex, index + 1)
        }
        layers.insert(layer, at: insertIndex)
    }

    mutating func removeLayer(id: UUID) {
        let ids = Set([id] + DesignFile.descendants(of: id, in: layers).map { $0.id })
        layers.removeAll { ids.contains($0.id) }
        connections.removeAll { ids.contains($0.fromID) || ids.contains($0.toID) }
        prototypeLinks.removeAll { ids.contains($0.fromID) || ids.contains($0.toID) }
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case id, name, canvasWidth, canvasHeight, pages, currentPageID, createdAt, updatedAt, isStarred, isTrashed, layers
        case kind, connections
        case backgroundColor
        case prototypeLinks
        case comments
        case styles
        case guides
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Untitled design"
        canvasWidth = try container.decodeIfPresent(Double.self, forKey: .canvasWidth) ?? 390
        canvasHeight = try container.decodeIfPresent(Double.self, forKey: .canvasHeight) ?? 844
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        isStarred = try container.decodeIfPresent(Bool.self, forKey: .isStarred) ?? false
        isTrashed = try container.decodeIfPresent(Bool.self, forKey: .isTrashed) ?? false
        kind = try container.decodeIfPresent(DocumentKind.self, forKey: .kind) ?? .design
        backgroundColor = try container.decodeIfPresent(RGBAColor.self, forKey: .backgroundColor) ?? RGBAColor(hex: 0xFFFFFF)
        connections = try container.decodeIfPresent([BoardConnection].self, forKey: .connections) ?? []
        prototypeLinks = try container.decodeIfPresent([PrototypeLink].self, forKey: .prototypeLinks) ?? []
        comments = try container.decodeIfPresent([CanvasComment].self, forKey: .comments) ?? []
        styles = try container.decodeIfPresent([LayerStyle].self, forKey: .styles) ?? []
        guides = try container.decodeIfPresent([CanvasGuide].self, forKey: .guides) ?? []

        if let decodedPages = try container.decodeIfPresent([DesignPage].self, forKey: .pages), !decodedPages.isEmpty {
            pages = decodedPages
            currentPageID = try container.decodeIfPresent(UUID.self, forKey: .currentPageID) ?? decodedPages[0].id
        } else {
            let legacyLayers = try container.decodeIfPresent([DesignLayer].self, forKey: .layers) ?? []
            let page = DesignPage(name: "Page 1", layers: legacyLayers)
            pages = [page]
            currentPageID = page.id
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(canvasWidth, forKey: .canvasWidth)
        try container.encode(canvasHeight, forKey: .canvasHeight)
        try container.encode(pages, forKey: .pages)
        try container.encodeIfPresent(currentPageID, forKey: .currentPageID)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(isStarred, forKey: .isStarred)
        try container.encode(isTrashed, forKey: .isTrashed)
        try container.encode(kind, forKey: .kind)
        try container.encode(backgroundColor, forKey: .backgroundColor)
        try container.encode(connections, forKey: .connections)
        try container.encode(prototypeLinks, forKey: .prototypeLinks)
        try container.encode(comments, forKey: .comments)
        try container.encode(styles, forKey: .styles)
        try container.encode(guides, forKey: .guides)
    }
}

struct LayerRowModel: Identifiable {
    let layer: DesignLayer
    let depth: Int

    var id: UUID { layer.id }
}

struct CanvasFocus: Equatable {
    let rect: CGRect
    let token: Int
}

struct EditingTarget: Identifiable, Hashable {
    let id: UUID
}

enum EditorTool: String, CaseIterable, Identifiable {
    case move
    case frame
    case rectangle
    case ellipse
    case line
    case arrow
    case star
    case polygon
    case text
    case photo
    case sticky
    case pen
    case connector
    case comment

    /// Every shape offered by the shape tool's menu.
    static let shapes: [EditorTool] = [.frame, .rectangle, .ellipse, .line, .arrow, .star, .polygon]

    var id: String { rawValue }

    var isShapeTool: Bool {
        EditorTool.shapes.contains(self)
    }

    var title: String {
        switch self {
        case .move: return "Move"
        case .frame: return "Frame"
        case .rectangle: return "Rectangle"
        case .ellipse: return "Ellipse"
        case .line: return "Line"
        case .arrow: return "Arrow"
        case .star: return "Star"
        case .polygon: return "Polygon"
        case .text: return "Text"
        case .photo: return "Photo"
        case .sticky: return "Sticky note"
        case .pen: return "Pen"
        case .connector: return "Connector"
        case .comment: return "Comment"
        }
    }

    var symbolName: String {
        switch self {
        case .move: return "cursorarrow"
        case .frame: return "square.dashed"
        case .rectangle: return "rectangle"
        case .ellipse: return "circle"
        case .line: return "line.diagonal"
        case .arrow: return "arrow.up.right"
        case .star: return "star"
        case .polygon: return "hexagon"
        case .text: return "textformat"
        case .photo: return "photo"
        case .sticky: return "note.text"
        case .pen: return "pencil.tip"
        case .connector: return "arrow.up.right"
        case .comment: return "bubble.left"
        }
    }

    var layerKind: LayerKind? {
        switch self {
        case .move: return nil
        case .frame: return .frame
        case .rectangle: return .rectangle
        case .ellipse: return .ellipse
        case .line: return .line
        case .arrow: return .arrow
        case .star: return .star
        case .polygon: return .polygon
        case .text: return .text
        case .photo: return nil
        case .sticky: return .sticky
        case .pen: return nil
        case .connector: return nil
        case .comment: return nil
        }
    }

    static func tools(for kind: DocumentKind) -> [EditorTool] {
        switch kind {
        case .design:
            return [.move, .rectangle, .text, .photo, .comment]
        case .board:
            return [.move, .sticky, .pen, .connector, .comment]
        }
    }
}

enum EditedStamp {
    static func text(for date: Date) -> String {
        if Date().timeIntervalSince(date) < 60 {
            return "Edited just now"
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "Edited " + formatter.localizedString(for: date, relativeTo: Date())
    }
}

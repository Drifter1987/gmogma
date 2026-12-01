//
//  TextLayout.swift
//  gmogma
//
//  Fonts, line wrapping and drawing for text layers.
//

import SwiftUI
import UIKit
import CoreText

enum TextLayout {
    /// Font for drawing inside a Canvas (design points), or scaled for an on-canvas field.
    static func font(for layer: DesignLayer, scale: CGFloat = 1) -> Font {
        let size = CGFloat(max(layer.fontSize, 1)) * scale
        let weight = layer.textWeight.fontWeight
        switch layer.fontFamily {
        case .system:
            return .system(size: size, weight: weight)
        case .rounded:
            return .system(size: size, weight: weight, design: .rounded)
        case .serif:
            return .system(size: size, weight: weight, design: .serif)
        case .mono:
            return .system(size: size, weight: weight, design: .monospaced)
        }
    }

    static func uiFont(for layer: DesignLayer) -> UIFont {
        let size = CGFloat(max(layer.fontSize, 1))
        let base = UIFont.systemFont(ofSize: size, weight: layer.textWeight.uiWeight)
        let design: UIFontDescriptor.SystemDesign?
        switch layer.fontFamily {
        case .system: design = nil
        case .rounded: design = .rounded
        case .serif: design = .serif
        case .mono: design = .monospaced
        }
        guard let design, let descriptor = base.fontDescriptor.withDesign(design) else {
            return base
        }
        return UIFont(descriptor: descriptor, size: size)
    }

    static func lineHeightPoints(for layer: DesignLayer) -> CGFloat {
        CGFloat(max(layer.fontSize, 1)) * CGFloat(max(layer.lineHeight, 20) / 100)
    }

    /// Lines of the layer's text wrapped to the layer's width.
    static func lines(for layer: DesignLayer, width: CGFloat) -> [String] {
        let raw = layer.text
        guard !raw.isEmpty else { return [] }

        var attributes: [NSAttributedString.Key: Any] = [.font: uiFont(for: layer)]
        if layer.letterSpacing != 0 {
            attributes[.kern] = CGFloat(layer.letterSpacing)
        }
        let attributed = NSAttributedString(string: raw, attributes: attributes)
        let typesetter = CTTypesetterCreateWithAttributedString(attributed as CFAttributedString)
        let source = raw as NSString

        var lines: [String] = []
        var start = 0
        let limit = Double(max(width, 8))

        while start < source.length {
            var count = CTTypesetterSuggestLineBreak(typesetter, start, limit)
            if count <= 0 {
                count = 1
            }
            var line = source.substring(with: NSRange(location: start, length: count))
            if line.hasSuffix("\n") {
                line = String(line.dropLast())
            }
            lines.append(line)
            start += count
        }
        return lines
    }

    /// Height the layer needs for its text at the current width.
    static func fittedHeight(for layer: DesignLayer) -> Double {
        guard layer.kind == .text else { return layer.height }
        let wrapped = lines(for: layer, width: CGFloat(max(layer.width, 8)))
        let count = max(wrapped.count, 1)
        return Double(count) * Double(lineHeightPoints(for: layer))
    }

    /// Width the layer needs for its text on a single line.
    static func fittedWidth(for layer: DesignLayer) -> Double {
        guard layer.kind == .text else { return layer.width }

        let raw = layer.text.isEmpty
            ? " "
            : layer.text.replacingOccurrences(of: "\n", with: " ")

        var attributes: [NSAttributedString.Key: Any] = [.font: uiFont(for: layer)]
        if layer.letterSpacing != 0 {
            attributes[.kern] = CGFloat(layer.letterSpacing)
        }

        let attributed = NSAttributedString(string: raw, attributes: attributes)
        let line = CTLineCreateWithAttributedString(attributed as CFAttributedString)
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        return ceil(width) + 2
    }

    /// The size a text layer takes, given how it is set to size itself.
    static func fittedSize(for layer: DesignLayer) -> CGSize {
        guard layer.kind == .text else {
            return CGSize(width: layer.width, height: layer.height)
        }

        switch layer.textSizing {
        case .fixed:
            return CGSize(width: layer.width, height: layer.height)
        case .autoHeight:
            return CGSize(width: layer.width, height: max(fittedHeight(for: layer), 1))
        case .autoWidth:
            let width = max(fittedWidth(for: layer), 8)
            var widened = layer
            widened.width = width
            return CGSize(width: width, height: max(fittedHeight(for: widened), 1))
        }
    }

    static func draw(_ layer: DesignLayer, textColor: Color? = nil, in context: inout GraphicsContext) {
        guard !layer.text.isEmpty else { return }

        let width = CGFloat(max(layer.width, 8))
        let lineHeight = lineHeightPoints(for: layer)
        let baseFont = font(for: layer)
        let wrapped = lines(for: layer, width: width)
        let color = textColor ?? layer.fill.color

        for (index, line) in wrapped.enumerated() {
            var text = Text(line)
                .font(baseFont)
                .foregroundStyle(color)
            if layer.letterSpacing != 0 {
                text = text.tracking(CGFloat(layer.letterSpacing))
            }

            let resolved = context.resolve(text)
            let measured = resolved.measure(in: CGSize(width: width + 200, height: lineHeight * 3))

            let y = CGFloat(layer.y) + CGFloat(index) * lineHeight
            let x: CGFloat
            switch layer.textAlignment {
            case .leading:
                x = CGFloat(layer.x)
            case .center:
                x = CGFloat(layer.x) + max((width - measured.width) / 2, 0)
            case .trailing:
                x = CGFloat(layer.x) + max(width - measured.width, 0)
            }

            context.draw(resolved, at: CGPoint(x: x, y: y), anchor: .topLeading)
        }
    }
}

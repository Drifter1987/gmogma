//
//  DesignRenderer.swift
//  gmogma
//
//  Draws a design or a board into a Canvas, shared by the editor and the thumbnails.
//

import SwiftUI

enum DesignRenderer {
    static func path(for layer: DesignLayer) -> Path {
        switch layer.kind {
        case .ellipse:
            return Path(ellipseIn: layer.rect)
        case .stroke:
            return strokePath(for: layer)
        case .line, .arrow:
            return linePath(for: layer)
        case .star:
            return roundedPath(
                vertices: shapeVertices(for: layer, sides: 5, innerRadius: layer.innerRadius),
                cornerRadius: CGFloat(layer.cornerRadius)
            )
        case .polygon:
            return roundedPath(
                vertices: shapeVertices(for: layer, sides: layer.polygonSides, innerRadius: 1),
                cornerRadius: CGFloat(layer.cornerRadius)
            )
        case .rectangle, .frame, .text, .sticky, .group, .component, .instance:
            return Path(roundedRect: layer.rect, cornerRadius: layer.cornerRadius)
        }
    }

    /// A line or arrow runs corner to corner through its own bounds: down-right,
    /// or up-right when the layer was drawn in that direction.
    static func lineEnds(for layer: DesignLayer) -> (start: CGPoint, end: CGPoint) {
        let rect = layer.rect
        let start = CGPoint(x: rect.minX, y: layer.runsUpward ? rect.maxY : rect.minY)
        let end = CGPoint(x: rect.maxX, y: layer.runsUpward ? rect.minY : rect.maxY)
        return (start, end)
    }

    static func linePath(for layer: DesignLayer) -> Path {
        let ends = lineEnds(for: layer)
        var path = Path()
        path.move(to: ends.start)
        path.addLine(to: ends.end)
        return path
    }

    /// The corners of a star or a regular polygon inscribed in the layer's bounds.
    static func shapeVertices(for layer: DesignLayer, sides: Int, innerRadius: Double) -> [CGPoint] {
        let rect = layer.rect
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radiusX = rect.width / 2
        let radiusY = rect.height / 2
        let count = max(sides, 3)
        let step = 2 * Double.pi / Double(count)
        let ratio = min(max(innerRadius, 0.05), 4)

        var vertices: [CGPoint] = []
        for index in 0..<count {
            let angle = -Double.pi / 2 + Double(index) * step
            vertices.append(CGPoint(
                x: center.x + radiusX * CGFloat(cos(angle)),
                y: center.y + radiusY * CGFloat(sin(angle))
            ))

            guard ratio < 1 else { continue }

            let innerAngle = angle + step / 2
            vertices.append(CGPoint(
                x: center.x + radiusX * CGFloat(ratio * cos(innerAngle)),
                y: center.y + radiusY * CGFloat(ratio * sin(innerAngle))
            ))
        }
        return vertices
    }

    /// Closes a polygon through its corners, rounding them when the layer has a corner radius.
    static func roundedPath(vertices: [CGPoint], cornerRadius: CGFloat) -> Path {
        var path = Path()
        guard vertices.count > 2 else { return path }

        let radius = max(cornerRadius, 0)
        let count = vertices.count

        if radius < 0.5 {
            path.move(to: vertices[0])
            for vertex in vertices.dropFirst() {
                path.addLine(to: vertex)
            }
            path.closeSubpath()
            return path
        }

        for index in 0..<count {
            let previous = vertices[(index + count - 1) % count]
            let current = vertices[index]
            let next = vertices[(index + 1) % count]
            let incoming = hypot(current.x - previous.x, current.y - previous.y)
            let outgoing = hypot(next.x - current.x, next.y - current.y)
            let corner = min(radius, incoming / 2, outgoing / 2)

            if index == 0 {
                path.move(to: point(from: current, toward: previous, distance: corner))
            }
            path.addArc(tangent1End: current, tangent2End: next, radius: corner)
        }
        path.closeSubpath()
        return path
    }

    private static func point(from start: CGPoint, toward end: CGPoint, distance: CGFloat) -> CGPoint {
        let length = hypot(end.x - start.x, end.y - start.y)
        guard length > 0 else { return start }

        let ratio = min(distance, length) / length
        return CGPoint(
            x: start.x + (end.x - start.x) * ratio,
            y: start.y + (end.y - start.y) * ratio
        )
    }

    static func strokePath(for layer: DesignLayer) -> Path {
        var path = Path()
        let points = layer.points
        guard let first = points.first else { return path }
        path.move(to: first)

        if points.count == 1 {
            path.addLine(to: CGPoint(x: first.x + 0.5, y: first.y))
            return path
        }

        for index in 1..<points.count {
            let previous = points[index - 1]
            let current = points[index]
            let mid = CGPoint(x: (previous.x + current.x) / 2, y: (previous.y + current.y) / 2)
            path.addQuadCurve(to: mid, control: previous)
            if index == points.count - 1 {
                path.addQuadCurve(to: current, control: current)
            }
        }
        return path
    }

    static func draw(_ design: DesignFile, in context: inout GraphicsContext, drawArtboard: Bool = true) {
        if drawArtboard {
            let artboard = CGRect(x: 0, y: 0, width: design.canvasWidth, height: design.canvasHeight)
            switch design.kind {
            case .design:
                context.fill(Path(artboard), with: .color(design.backgroundColor.color))
            case .board:
                context.fill(Path(artboard), with: .color(Theme.boardPaper))
                drawDots(in: &context, size: artboard.size)
            }
        }

        let hidden = design.hiddenIDs
        for layer in design.layers where !hidden.contains(layer.id) {
            draw(layer: layer, design: design, in: &context)
        }

        drawConnections(design, in: &context)
    }

    /// Draws one layer, turned about its own centre and mirrored on its own axes
    /// when it has been rotated or flipped.
    static func draw(
        layer: DesignLayer,
        design: DesignFile,
        in context: inout GraphicsContext,
        depth: Int = 0
    ) {
        guard layer.width > 0, layer.kind != .group else { return }

        let isTurned = abs(layer.rotation) > 0.001
        let isFlipped = layer.flipsHorizontally || layer.flipsVertically

        guard isTurned || isFlipped else {
            drawUnrotated(layer: layer, design: design, in: &context, depth: depth)
            return
        }

        let centre = layer.rotationCentre
        context.drawLayer { turnedContext in
            turnedContext.translateBy(x: centre.x, y: centre.y)
            if isTurned {
                turnedContext.rotate(by: .degrees(layer.rotation))
            }
            if isFlipped {
                turnedContext.scaleBy(
                    x: layer.flipsHorizontally ? -1 : 1,
                    y: layer.flipsVertically ? -1 : 1
                )
            }
            turnedContext.translateBy(x: -centre.x, y: -centre.y)
            drawUnrotated(layer: layer, design: design, in: &turnedContext, depth: depth)
        }
    }

    /// Draws one layer with its effects: each drop shadow, then the content (optionally blurred).
    private static func drawUnrotated(
        layer: DesignLayer,
        design: DesignFile,
        in context: inout GraphicsContext,
        depth: Int = 0
    ) {
        let shadows = layer.effects.filter { $0.kind == .shadow }
        let blurRadius = layer.effects.filter { $0.kind == .blur }.map { $0.radius }.max()

        if shadows.isEmpty, blurRadius == nil {
            drawContent(layer: layer, design: design, in: &context, depth: depth)
            return
        }

        for shadow in shadows {
            context.drawLayer { shadowContext in
                shadowContext.opacity = layer.opacity
                shadowContext.addFilter(
                    .shadow(
                        color: shadow.color.color,
                        radius: CGFloat(max(shadow.blur, 0)) / 2,
                        x: CGFloat(shadow.x),
                        y: CGFloat(shadow.y)
                    )
                )
                drawContent(layer: layer, design: design, in: &shadowContext, depth: depth)
            }
        }

        context.drawLayer { layerContext in
            layerContext.opacity = layer.opacity
            if let blurRadius, blurRadius > 0 {
                layerContext.addFilter(.blur(radius: CGFloat(blurRadius) / 2))
            }
            drawContent(layer: layer, design: design, in: &layerContext, depth: depth)
        }
    }

    static func drawContent(
        layer: DesignLayer,
        design: DesignFile,
        in context: inout GraphicsContext,
        depth: Int = 0
    ) {
        guard layer.width > 0 else { return }

        switch layer.kind {
        case .group:
            return

        case .text:
            TextLayout.draw(layer, in: &context)

        case .sticky:
            let rect = CGRect(x: layer.x, y: layer.y, width: layer.width, height: max(layer.height, 1))
            context.fill(
                Path(roundedRect: rect, cornerRadius: max(layer.cornerRadius, 6)),
                with: .color(layer.fill.color)
            )

            var textLayer = layer
            textLayer.x += 12
            textLayer.y += 12
            textLayer.width = max(layer.width - 24, 8)
            TextLayout.draw(textLayer, textColor: Theme.stickyInk, in: &context)

        case .stroke:
            context.stroke(
                strokePath(for: layer),
                with: .color(layer.fill.color),
                style: StrokeStyle(lineWidth: max(layer.strokeWidth, 1), lineCap: .round, lineJoin: .round)
            )

        case .instance:
            guard depth < 4,
                  let componentID = layer.componentID,
                  let main = design.layers.first(where: { $0.id == componentID })
            else { return }

            let source = main.rect
            let target = layer.rect
            guard source.width > 0, source.height > 0 else { return }

            let scaleX = target.width / source.width
            let scaleY = target.height / source.height

            context.drawLayer { layerContext in
                layerContext.translateBy(x: target.minX, y: target.minY)
                layerContext.scaleBy(x: scaleX, y: scaleY)
                layerContext.translateBy(x: -source.minX, y: -source.minY)

                layerContext.fill(
                    Path(roundedRect: source, cornerRadius: main.cornerRadius),
                    with: fillShading(for: main)
                )

                for child in DesignFile.descendants(of: main.id, in: design.layers) {
                    draw(layer: child, design: design, in: &layerContext, depth: depth + 1)
                }
            }

        case .line, .arrow:
            drawLineOrArrow(for: layer, in: &context)

        case .frame, .rectangle, .ellipse, .star, .polygon, .component:
            guard layer.height > 0 else { return }
            context.fill(path(for: layer), with: fillShading(for: layer))

            if let data = layer.imageData, let image = ImageFill.image(for: data) {
                drawImageFill(
                    image,
                    for: layer,
                    clipPath: path(for: layer),
                    in: &context
                )
            }

            if layer.isStrokeEnabled, layer.strokeWidth > 0 {
                context.stroke(
                    path(for: layer),
                    with: .color(layer.strokeColor.color),
                    style: strokeStyle(for: layer)
                )
            }
        }
    }

    /// The width, cap and dash pattern a layer's stroke is drawn with.
    static func strokeStyle(for layer: DesignLayer) -> StrokeStyle {
        let dash: [CGFloat] = layer.isDashedStroke
            ? [CGFloat(min(max(layer.strokeDashLength, 1), 24))]
            : []

        return StrokeStyle(
            lineWidth: CGFloat(min(max(layer.strokeWidth, 0), 40)),
            lineCap: layer.strokeCap == .round ? .round : .square,
            dash: dash
        )
    }

    /// The layer's fill: a solid colour, or its linear gradient when it has one.
    static func fillShading(for layer: DesignLayer) -> GraphicsContext.Shading {
        guard layer.usesGradient else {
            return .color(layer.fill.color)
        }

        let rect = layer.rect
        let angle = layer.gradientAngle * Double.pi / 180
        let directionX = CGFloat(cos(angle))
        let directionY = CGFloat(sin(angle))
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let halfLength = max(
            abs(directionX) * rect.width / 2 + abs(directionY) * rect.height / 2,
            0.5
        )

        let startPoint = CGPoint(
            x: centre.x - directionX * halfLength,
            y: centre.y - directionY * halfLength
        )
        let endPoint = CGPoint(
            x: centre.x + directionX * halfLength,
            y: centre.y + directionY * halfLength
        )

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

        return .linearGradient(
            Gradient(stops: stops),
            startPoint: startPoint,
            endPoint: endPoint
        )
    }

    /// A line or arrow carries its own stroke: the fill colour is the ink and the
    /// stroke width is the thickness, the same way a pen stroke is drawn.
    private static func drawLineOrArrow(for layer: DesignLayer, in context: inout GraphicsContext) {
        let ends = lineEnds(for: layer)
        let distance = hypot(ends.end.x - ends.start.x, ends.end.y - ends.start.y)
        guard distance > 0 else { return }

        let width = max(CGFloat(layer.strokeWidth), 1)
        let color = layer.fill.color
        let angle = atan2(ends.end.y - ends.start.y, ends.end.x - ends.start.x)
        let headLength = min(max(width * 4, 8), distance)

        var path = Path()
        path.move(to: ends.start)

        if layer.kind == .arrow {
            path.addLine(to: CGPoint(
                x: ends.end.x - headLength * 0.85 * cos(angle),
                y: ends.end.y - headLength * 0.85 * sin(angle)
            ))
        } else {
            path.addLine(to: ends.end)
        }

        context.stroke(
            path,
            with: .color(color),
            style: strokeStyle(for: layer)
        )

        guard layer.kind == .arrow else { return }

        var head = Path()
        head.move(to: ends.end)
        head.addLine(to: CGPoint(
            x: ends.end.x - headLength * cos(angle - .pi / 7),
            y: ends.end.y - headLength * sin(angle - .pi / 7)
        ))
        head.addLine(to: CGPoint(
            x: ends.end.x - headLength * cos(angle + .pi / 7),
            y: ends.end.y - headLength * sin(angle + .pi / 7)
        ))
        head.closeSubpath()
        context.fill(head, with: .color(color))
    }

    private static func drawImageFill(
        _ image: UIImage,
        for layer: DesignLayer,
        clipPath: Path,
        in context: inout GraphicsContext
    ) {
        let imageSize = image.size
        let rect = layer.rect
        guard rect.width > 0, rect.height > 0, imageSize.width > 0, imageSize.height > 0 else { return }

        let base = layer.imageBaseSize(forImageSize: imageSize)
        let zoom = max(layer.imageScale, 0.05)
        let drawnSize = CGSize(width: base.width * zoom, height: base.height * zoom)
        let drawRect = CGRect(
            x: rect.midX - drawnSize.width / 2 + layer.imageOffsetX * rect.width,
            y: rect.midY - drawnSize.height / 2 + layer.imageOffsetY * rect.height,
            width: drawnSize.width,
            height: drawnSize.height
        )

        var imageContext = context
        imageContext.clip(to: clipPath)
        imageContext.draw(Image(uiImage: image), in: drawRect)
    }

    private static func drawDots(in context: inout GraphicsContext, size: CGSize) {
        var path = Path()
        let spacing: CGFloat = 32
        let radius: CGFloat = 1
        var y: CGFloat = spacing / 2
        while y < size.height {
            var x: CGFloat = spacing / 2
            while x < size.width {
                path.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                x += spacing
            }
            y += spacing
        }
        context.fill(path, with: .color(Color(hex: 0xD6D2CA)))
    }

    private static func drawConnections(_ design: DesignFile, in context: inout GraphicsContext) {
        guard !design.connections.isEmpty else { return }

        for connection in design.connections {
            guard let from = design.layers.first(where: { $0.id == connection.fromID }),
                  let to = design.layers.first(where: { $0.id == connection.toID }),
                  !from.isHidden, !to.isHidden
            else { continue }

            let start = CGPoint(x: from.rect.midX, y: from.rect.midY)
            let end = CGPoint(x: to.rect.midX, y: to.rect.midY)

            var path = Path()
            path.move(to: start)
            path.addLine(to: end)
            context.stroke(path, with: .color(Theme.iris), style: StrokeStyle(lineWidth: 2, lineCap: .round))

            let angle = atan2(end.y - start.y, end.x - start.x)
            let headLength: CGFloat = 13
            let left = CGPoint(
                x: end.x - headLength * cos(angle - .pi / 7),
                y: end.y - headLength * sin(angle - .pi / 7)
            )
            let right = CGPoint(
                x: end.x - headLength * cos(angle + .pi / 7),
                y: end.y - headLength * sin(angle + .pi / 7)
            )
            var head = Path()
            head.move(to: end)
            head.addLine(to: left)
            head.addLine(to: right)
            head.closeSubpath()
            context.fill(head, with: .color(Theme.iris))
        }
    }
}

struct DesignPreview: View {
    let design: DesignFile

    var body: some View {
        GeometryReader { proxy in
            let scale = previewScale(in: proxy.size)
            ZStack {
                design.kind == .board ? Theme.boardPaper : Theme.previewBackdrop
                Canvas { context, size in
                    var canvas = context
                    let width = CGFloat(design.canvasWidth) * scale
                    let height = CGFloat(design.canvasHeight) * scale
                    canvas.translateBy(x: (size.width - width) / 2, y: (size.height - height) / 2)
                    canvas.scaleBy(x: scale, y: scale)
                    canvas.clip(to: Path(CGRect(x: 0, y: 0, width: design.canvasWidth, height: design.canvasHeight)))
                    DesignRenderer.draw(design, in: &canvas)
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func previewScale(in size: CGSize) -> CGFloat {
        let width = CGFloat(design.canvasWidth)
        let height = CGFloat(design.canvasHeight)
        guard width > 0, height > 0, size.width > 0, size.height > 0 else { return 0.1 }
        return min(size.width / width, size.height / height) * 0.92
    }
}

//
//  DesignExporter.swift
//  gmogma
//
//  Renders a layer to an image, or every frame of the page to a PDF, and shares it.
//

import SwiftUI
import UIKit

struct ExportedFile: Identifiable {
    let id = UUID()
    let image: UIImage?
    let url: URL
    let label: String
}

struct ExportCanvas: View {
    let design: DesignFile

    var body: some View {
        Canvas { context, _ in
            var canvas = context
            DesignRenderer.draw(design, in: &canvas, drawArtboard: false)
        }
    }
}

struct ArtboardCanvas: View {
    let design: DesignFile

    var body: some View {
        Canvas { context, _ in
            var canvas = context
            DesignRenderer.draw(design, in: &canvas, drawArtboard: true)
        }
    }
}

@MainActor
enum DesignExporter {
    /// A layer and its children, moved so the layer's corner sits at the origin.
    static func snapshot(design: DesignFile, layer: DesignLayer) -> DesignFile {
        let subtree = [layer] + DesignFile.descendants(of: layer.id, in: design.layers)
        let exportLayers = subtree.map { child -> DesignLayer in
            var copy = child
            copy.x -= layer.x
            copy.y -= layer.y
            copy.isLocked = false
            return copy
        }

        var snapshot = design
        let page = DesignPage(name: "Export", layers: exportLayers)
        snapshot.pages = [page]
        snapshot.currentPageID = page.id
        snapshot.canvasWidth = Double(max(layer.width, 1))
        snapshot.canvasHeight = Double(max(layer.height, 1))
        return snapshot
    }

    static func image(design: DesignFile, layer: DesignLayer, scale: CGFloat) -> UIImage? {
        let snapshot = snapshot(design: design, layer: layer)
        let width = max(CGFloat(layer.width), 1)
        let height = max(CGFloat(layer.height), 1)

        let content = ExportCanvas(design: snapshot)
            .frame(width: width, height: height)

        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        renderer.isOpaque = false
        return renderer.uiImage
    }

    static func export(design: DesignFile, layer: DesignLayer) -> ExportedFile? {
        let scale = min(max(layer.exportScale, 1), 3)
        guard let image = image(design: design, layer: layer, scale: scale) else { return nil }

        let data: Data?
        let fileExtension: String
        switch layer.exportFormat {
        case .png:
            data = image.pngData()
            fileExtension = "png"
        case .jpeg:
            data = image.jpegData(compressionQuality: 0.92)
            fileExtension = "jpg"
        case .pdf:
            return nil
        }
        guard let data else { return nil }

        let trimmed = layer.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty ? "Layer" : trimmed.replacingOccurrences(of: "/", with: "-")
        let name = "\(base)@\(Int(scale))x.\(fileExtension)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)

        do {
            try data.write(to: url, options: .atomic)
        } catch {
            return nil
        }

        let pixelWidth = Int((CGFloat(layer.width) * scale).rounded())
        let pixelHeight = Int((CGFloat(layer.height) * scale).rounded())
        let label = "\(pixelWidth) × \(pixelHeight) \(layer.exportFormat.rawValue)"

        return ExportedFile(image: image, url: url, label: label)
    }

    /// Any selection — shapes, groups, notes or a mix — moved so its own
    /// top-left corner sits at the origin. A nested layer of a selected parent is
    /// not repeated, so nothing is drawn twice.
    static func snapshot(design: DesignFile, layers selection: [DesignLayer]) -> DesignFile? {
        let all = design.layers
        let selectedIDs = Set(selection.map { $0.id })

        func sitsInsideSelection(_ layer: DesignLayer) -> Bool {
            var parentID = layer.parentID
            while let current = parentID {
                if selectedIDs.contains(current) { return true }
                parentID = all.first(where: { $0.id == current })?.parentID
            }
            return false
        }

        let roots = selection.filter { !$0.isHidden && !sitsInsideSelection($0) }
        guard !roots.isEmpty else { return nil }

        let bounds = roots.reduce(CGRect.null) { $0.union($1.rect) }
        guard !bounds.isNull else { return nil }

        let subtree = roots.flatMap { [$0] + DesignFile.descendants(of: $0.id, in: all) }
        let exportLayers = subtree.map { child -> DesignLayer in
            var copy = child
            copy.x -= Double(bounds.minX)
            copy.y -= Double(bounds.minY)
            copy.isLocked = false
            return copy
        }

        var snapshot = design
        let page = DesignPage(name: "Export", layers: exportLayers)
        snapshot.pages = [page]
        snapshot.currentPageID = page.id
        snapshot.canvasWidth = Double(max(bounds.width, 1))
        snapshot.canvasHeight = Double(max(bounds.height, 1))
        return snapshot
    }

    private static func image(snapshot: DesignFile, scale: CGFloat) -> UIImage? {
        let width = max(CGFloat(snapshot.canvasWidth), 1)
        let height = max(CGFloat(snapshot.canvasHeight), 1)

        let content = ExportCanvas(design: snapshot)
            .frame(width: width, height: height)

        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        renderer.isOpaque = false
        return renderer.uiImage
    }

    static func image(design: DesignFile, layers: [DesignLayer], scale: CGFloat) -> UIImage? {
        guard let snapshot = snapshot(design: design, layers: layers) else { return nil }
        return image(snapshot: snapshot, scale: scale)
    }

    /// Any selection as one PNG or JPEG, at 1× to 3×, cut to its own edges.
    static func export(
        design: DesignFile,
        layers selection: [DesignLayer],
        scale: Double,
        format: ExportFormat
    ) -> ExportedFile? {
        guard format != .pdf,
              let snapshot = snapshot(design: design, layers: selection),
              let image = image(snapshot: snapshot, scale: CGFloat(min(max(scale, 1), 3)))
        else { return nil }

        let factor = min(max(scale, 1), 3)
        let data: Data?
        let fileExtension: String
        switch format {
        case .png:
            data = image.pngData()
            fileExtension = "png"
        case .jpeg:
            data = image.jpegData(compressionQuality: 0.92)
            fileExtension = "jpg"
        case .pdf:
            return nil
        }
        guard let data else { return nil }

        let name = "\(baseName(design.name))-\(selectionName(selection))@\(Int(factor))x.\(fileExtension)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)

        do {
            try data.write(to: url, options: .atomic)
        } catch {
            return nil
        }

        let pixelWidth = Int((CGFloat(snapshot.canvasWidth) * CGFloat(factor)).rounded())
        let pixelHeight = Int((CGFloat(snapshot.canvasHeight) * CGFloat(factor)).rounded())
        return ExportedFile(image: image, url: url, label: "\(pixelWidth) × \(pixelHeight) \(format.rawValue)")
    }

    /// Any selection as one page of a PDF at its own size.
    static func exportPDF(design: DesignFile, layers selection: [DesignLayer]) -> ExportedFile? {
        guard let snapshot = snapshot(design: design, layers: selection) else { return nil }

        let bounds = CGRect(
            x: 0,
            y: 0,
            width: max(CGFloat(snapshot.canvasWidth), 1),
            height: max(CGFloat(snapshot.canvasHeight), 1)
        )

        let pdfFormat = UIGraphicsPDFRendererFormat()
        pdfFormat.documentInfo = [
            kCGPDFContextTitle as String: design.name,
            kCGPDFContextCreator as String: "gmogma"
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: bounds, format: pdfFormat)

        let data = renderer.pdfData { context in
            context.beginPage(withBounds: bounds, pageInfo: [:])
            if let pageImage = image(snapshot: snapshot, scale: 2) {
                pageImage.draw(in: bounds)
            }
        }
        guard !data.isEmpty else { return nil }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(baseName(design.name))-\(selectionName(selection)).pdf")

        do {
            try data.write(to: url, options: .atomic)
        } catch {
            return nil
        }

        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        let sizeLabel = formatter.string(fromByteCount: Int64(data.count))
        return ExportedFile(image: nil, url: url, label: "1 page · \(sizeLabel)")
    }

    private static func baseName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Layer" : trimmed.replacingOccurrences(of: "/", with: "-")
    }

    private static func selectionName(_ layers: [DesignLayer]) -> String {
        guard layers.count == 1, let first = layers.first else { return "\(layers.count)-layers" }
        return baseName(first.name)
    }

    /// The whole artboard as an image, used by the eyedropper and its loupe.
    static func artboardImage(design: DesignFile, maxDimension: CGFloat = 2048) -> UIImage? {
        let width = max(CGFloat(design.canvasWidth), 1)
        let height = max(CGFloat(design.canvasHeight), 1)
        let scale = max(min(maxDimension / max(width, height), 2), 0.5)

        let content = ArtboardCanvas(design: design)
            .frame(width: width, height: height)

        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        renderer.isOpaque = true
        return renderer.uiImage
    }

    /// Every frame on the page, each at its own size, as pages of one PDF.
    static func exportPDF(design: DesignFile) -> ExportedFile? {
        let frames = design.layers.filter { $0.kind == .frame && !$0.isHidden }
        guard !frames.isEmpty else { return nil }

        let pageBounds = frames.reduce(CGRect.null) { $0.union($1.rect) }
        guard !pageBounds.isNull else { return nil }

        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: design.name,
            kCGPDFContextCreator as String: "gmogma"
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: pageBounds, format: format)

        let data = renderer.pdfData { context in
            for frame in frames {
                let pageRect = CGRect(
                    x: 0,
                    y: 0,
                    width: max(CGFloat(frame.width), 1),
                    height: max(CGFloat(frame.height), 1)
                )

                context.beginPage(withBounds: pageRect, pageInfo: [:])

                if let pageImage = image(design: design, layer: frame, scale: 2) {
                    pageImage.draw(in: pageRect)
                }
            }
        }

        guard !data.isEmpty else { return nil }

        let trimmed = design.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty ? "Page" : trimmed.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(base).pdf")

        do {
            try data.write(to: url, options: .atomic)
        } catch {
            return nil
        }

        let pageLabel = frames.count == 1 ? "1 page" : "\(frames.count) pages"
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        let sizeLabel = formatter.string(fromByteCount: Int64(data.count))

        return ExportedFile(image: nil, url: url, label: "\(pageLabel) · \(sizeLabel)")
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

@MainActor
enum DesignThumbnail {
    /// A small PNG of the canvas, used by version history rows.
    static func pngData(for design: DesignFile, size: CGSize = CGSize(width: 160, height: 160)) -> Data? {
        let content = DesignPreview(design: design)
            .frame(width: size.width, height: size.height)

        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        return renderer.uiImage?.pngData()
    }
}

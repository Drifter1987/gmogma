//
//  LayerClipboard.swift
//  gmogma
//
//  Layers copied in one file, ready to be pasted into this one or another.
//

import Foundation

enum LayerClipboard {
    /// The copied layers, with everything nested inside them, in drawing order.
    private(set) static var layers: [DesignLayer] = []

    static var isEmpty: Bool { layers.isEmpty }

    /// The layers the selection stands for: its outermost members, each with its
    /// descendants, so a nesting is copied once and not twice.
    static func copy(ids: Set<UUID>, from allLayers: [DesignLayer]) {
        guard !ids.isEmpty else { return }

        let parents: [UUID: UUID] = allLayers.reduce(into: [:]) { result, layer in
            if let parentID = layer.parentID {
                result[layer.id] = parentID
            }
        }

        var payload: [DesignLayer] = []
        var seen: Set<UUID> = []

        for layer in allLayers where ids.contains(layer.id) {
            guard !hasSelectedAncestor(layer, ids: ids, parents: parents) else { continue }

            let subtree = [layer] + DesignFile.descendants(of: layer.id, in: allLayers)
            for member in subtree where !seen.contains(member.id) {
                seen.insert(member.id)
                payload.append(member)
            }
        }

        layers = payload
    }

    /// Adds fresh copies of the clipboard to the active page of the file, offset
    /// from the originals, and returns the copies' outermost ids.
    @discardableResult
    static func paste(into design: inout DesignFile, offset: CGSize = CGSize(width: 16, height: 16)) -> [UUID] {
        guard !layers.isEmpty else { return [] }

        let clipboardIDs = Set(layers.map { $0.id })
        var idMap: [UUID: UUID] = [:]
        for layer in layers {
            idMap[layer.id] = UUID()
        }

        var pasted: [UUID] = []

        for layer in layers {
            var copy = layer
            copy.id = idMap[layer.id] ?? UUID()
            if let parentID = layer.parentID {
                copy.parentID = idMap[parentID]
            }
            copy.x += Double(offset.width)
            copy.y += Double(offset.height)
            copy.isLocked = false
            design.layers.append(copy)

            let isNested = layer.parentID.map { clipboardIDs.contains($0) } ?? false
            if !isNested {
                pasted.append(copy.id)
            }
        }

        return pasted
    }

    private static func hasSelectedAncestor(
        _ layer: DesignLayer,
        ids: Set<UUID>,
        parents: [UUID: UUID]
    ) -> Bool {
        var current = layer.parentID
        while let parentID = current {
            if ids.contains(parentID) { return true }
            current = parents[parentID]
        }
        return false
    }
}

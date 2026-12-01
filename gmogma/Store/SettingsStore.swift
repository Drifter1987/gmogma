//
//  SettingsStore.swift
//  gmogma
//
//  App-wide preferences, remembered across launches.
//

import Foundation
import Observation

/// A named colour kept for the whole app, applied from any file.
struct PaletteColor: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var color: RGBAColor
}

struct AppSettings: Codable, Hashable {
    var canvasWidth: Double = 390
    var canvasHeight: Double = 844
    var backgroundColor: RGBAColor = RGBAColor(hex: 0xFFFFFF)
    var showPixelGrid: Bool = true
    var snapToLayers: Bool = true
    var snapToGuides: Bool = true
    var snapToPixelGrid: Bool = true
    var showRulers: Bool = false
    var homeLayout: HomeLayout = .grid
    var homeSort: HomeSort = .lastEdited
    var palette: [PaletteColor] = []

    init() {}

    /// Older saves predate some switches, so every key falls back to its default
    /// rather than throwing the whole of Settings away.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        canvasWidth = try container.decodeIfPresent(Double.self, forKey: .canvasWidth) ?? 390
        canvasHeight = try container.decodeIfPresent(Double.self, forKey: .canvasHeight) ?? 844
        backgroundColor = try container.decodeIfPresent(RGBAColor.self, forKey: .backgroundColor)
            ?? RGBAColor(hex: 0xFFFFFF)
        showPixelGrid = try container.decodeIfPresent(Bool.self, forKey: .showPixelGrid) ?? true
        snapToLayers = try container.decodeIfPresent(Bool.self, forKey: .snapToLayers) ?? true
        snapToGuides = try container.decodeIfPresent(Bool.self, forKey: .snapToGuides) ?? true
        snapToPixelGrid = try container.decodeIfPresent(Bool.self, forKey: .snapToPixelGrid) ?? true
        showRulers = try container.decodeIfPresent(Bool.self, forKey: .showRulers) ?? false
        homeLayout = try container.decodeIfPresent(HomeLayout.self, forKey: .homeLayout) ?? .grid
        homeSort = try container.decodeIfPresent(HomeSort.self, forKey: .homeSort) ?? .lastEdited
        palette = try container.decodeIfPresent([PaletteColor].self, forKey: .palette) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case canvasWidth, canvasHeight, backgroundColor
        case showPixelGrid, snapToLayers, snapToGuides, snapToPixelGrid, showRulers
        case homeLayout, homeSort, palette
    }
}

@Observable
final class SettingsStore {
    var settings: AppSettings {
        didSet { save() }
    }

    @ObservationIgnored private let defaultsKey = "gmogma.settings"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = decoded
        } else {
            settings = AppSettings()
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}

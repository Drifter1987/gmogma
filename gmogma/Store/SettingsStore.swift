//
//  SettingsStore.swift
//  gmogma
//
//  App-wide preferences, remembered across launches.
//

import Foundation
import Observation

struct AppSettings: Codable, Hashable {
    var canvasWidth: Double = 390
    var canvasHeight: Double = 844
    var backgroundColor: RGBAColor = RGBAColor(hex: 0xFFFFFF)
    var showPixelGrid: Bool = true
    var snapToPixelGrid: Bool = true
    var showRulers: Bool = false
    var homeLayout: HomeLayout = .grid
    var homeSort: HomeSort = .lastEdited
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

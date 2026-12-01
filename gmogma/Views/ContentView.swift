//
//  ContentView.swift
//  gmogma
//

import SwiftUI

struct ContentView: View {
    @State private var store = DesignStore()
    @State private var settingsStore = SettingsStore()
    @State private var editing: EditingTarget?

    var body: some View {
        HomeView(editing: $editing)
            .environment(store)
            .environment(settingsStore)
            .preferredColorScheme(.dark)
            .fullScreenCover(item: $editing) { target in
                if let design = store.file(id: target.id) {
                    EditorView(initialDesign: design)
                        .environment(store)
                        .environment(settingsStore)
                } else {
                    Color.clear
                        .onAppear { editing = nil }
                }
            }
    }
}

#Preview {
    ContentView()
}

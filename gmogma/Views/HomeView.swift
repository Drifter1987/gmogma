//
//  HomeView.swift
//  gmogma
//
//  Recents: every saved design, the way Figma's file browser works.
//

import SwiftUI

enum HomeTab: String, CaseIterable, Identifiable {
    case recent = "Recent"
    case starred = "Starred"
    case trash = "Trash"

    var id: String { rawValue }
}

enum HomeSort: String, Codable, CaseIterable, Identifiable {
    case lastEdited = "Last edited"
    case name = "Name"

    var id: String { rawValue }
}

enum HomeFilter: String, CaseIterable, Identifiable {
    case all = "All files"
    case designs = "Designs"

    var id: String { rawValue }
}

enum HomeLayout: String, Codable, CaseIterable, Identifiable {
    case grid = "Grid"
    case list = "List"

    var id: String { rawValue }
    var title: String { rawValue }
}

struct HomeView: View {
    @Environment(DesignStore.self) private var store
    @Environment(SettingsStore.self) private var settingsStore
    @Binding var editing: EditingTarget?

    @State private var tab: HomeTab = .recent
    @State private var filter: HomeFilter = .all
    @State private var isShowingSettings = false
    @State private var renameTarget: DesignFile?
    @State private var renameText = ""
    @State private var query = ""
    @State private var isEmptyingTrash = false
    @State private var toastText: String?

    private var sort: HomeSort { settingsStore.settings.homeSort }
    private var layout: HomeLayout { settingsStore.settings.homeLayout }

    private var visibleFiles: [DesignFile] {
        var result = store.files
        switch tab {
        case .recent:
            result = result.filter { !$0.isTrashed }
        case .starred:
            result = result.filter { !$0.isTrashed && $0.isStarred }
        case .trash:
            result = result.filter { $0.isTrashed }
        }
        switch sort {
        case .lastEdited:
            result.sort { $0.updatedAt > $1.updatedAt }
        case .name:
            result.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        return result
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool {
        !trimmedQuery.isEmpty
    }

    /// The files the list shows: the tab's own files, or the ones the search matched.
    private var listedFiles: [DesignFile] {
        guard isSearching else { return visibleFiles }
        let needle = trimmedQuery
        return visibleFiles.filter { file in
            if file.name.localizedCaseInsensitiveContains(needle) { return true }
            return file.pages.contains { page in
                page.layers.contains { $0.text.localizedCaseInsensitiveContains(needle) }
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            searchField
            filterRow
            tabsRow
                .alert("Empty the Trash?", isPresented: $isEmptyingTrash) {
                    Button("Cancel", role: .cancel) {}
                    Button("Empty Trash", role: .destructive) {
                        let removed = store.emptyTrash()
                        showToast(removed == 1 ? "Deleted 1 file for good" : "Deleted \(removed) files for good")
                    }
                } message: {
                    Text("Every file in the Trash is deleted for good. This can’t be undone.")
                }
            ScrollView {
                if isSearching {
                    resultsCountRow
                }

                if listedFiles.isEmpty {
                    if isSearching {
                        noResultsState
                    } else {
                        emptyState
                    }
                } else {
                    fileList
                }
            }
            .scrollIndicators(.hidden)
        }
        .background(Theme.ink.ignoresSafeArea())
        .overlay(alignment: .bottomTrailing) { newDesignButton }
        .overlay(alignment: .bottom) {
            if let toastText {
                Text(toastText)
                    .font(GmFont.caption)
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(Theme.ink.opacity(0.95), in: Capsule())
                    .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                    .padding(.bottom, 96)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
                .environment(settingsStore)
                .environment(store)
                .presentationDetents([.fraction(0.92), .large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(Theme.surface)
                .presentationCornerRadius(24)
                .preferredColorScheme(.dark)
        }
        .alert("Rename design", isPresented: renamePresented, presenting: renameTarget) { file in
            TextField("Name", text: $renameText)
            Button("Cancel", role: .cancel) { renameTarget = nil }
            Button("Save") {
                store.rename(file.id, to: renameText)
                renameTarget = nil
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 11) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Theme.iris)
                .frame(width: 30, height: 30)
                .overlay(
                    Text("g")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                )

            Text("Recents")
                .font(GmFont.screenTitle)
                .foregroundStyle(Theme.textPrimary)

            Spacer(minLength: 8)

            Text(designCountText)
                .font(GmFont.caption)
                .foregroundStyle(Theme.textTertiary)

            Menu {
                Button {
                    isShowingSettings = true
                } label: {
                    Label("Settings", systemImage: "gear")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More")
        }
        .padding(.horizontal, 20)
        .frame(height: 54)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
    }

    private var designCountText: String {
        let count = store.files.filter { !$0.isTrashed }.count
        return count == 1 ? "1 design" : "\(count) designs"
    }

    private var filterRow: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(HomeFilter.allCases) { option in
                    Button {
                        filter = option
                    } label: {
                        if filter == option {
                            Label(option.rawValue, systemImage: "checkmark")
                        } else {
                            Text(option.rawValue)
                        }
                    }
                }
            } label: {
                ChipLabel(title: filter.rawValue)
            }

            Menu {
                ForEach(HomeSort.allCases) { option in
                    Button {
                        settingsStore.settings.homeSort = option
                    } label: {
                        if sort == option {
                            Label(option.rawValue, systemImage: "checkmark")
                        } else {
                            Text(option.rawValue)
                        }
                    }
                }
            } label: {
                ChipLabel(title: sort.rawValue)
            }

            Spacer(minLength: 0)

            HStack(spacing: 2) {
                layoutButton(.grid, symbol: "square.grid.2x2")
                layoutButton(.list, symbol: "list.bullet")
            }
            .padding(2)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }

    private func layoutButton(_ value: HomeLayout, symbol: String) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) {
                settingsStore.settings.homeLayout = value
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(layout == value ? Theme.textPrimary : Theme.textTertiary)
                .frame(width: 32, height: 26)
                .background {
                    if layout == value {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Theme.field)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private var tabsRow: some View {
        HStack(spacing: 6) {
            ForEach(HomeTab.allCases) { item in
                Button {
                    withAnimation(.snappy(duration: 0.2)) { tab = item }
                } label: {
                    TabLabel(title: item.rawValue, isActive: tab == item)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)

            if tab == .trash, !visibleFiles.isEmpty {
                Button {
                    isEmptyingTrash = true
                } label: {
                    Text("Empty Trash")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.danger)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(Theme.field, in: Capsule())
                        .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Empty the Trash")
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
    }

    // MARK: - Files

    private var fileList: some View {
        LazyVStack(spacing: 14) {
            ForEach(listedFiles) { file in
                Button {
                    open(file)
                } label: {
                    fileCell(file)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    contextItems(for: file)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 110)
    }

    // MARK: - Search

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isSearching ? Theme.iris : Theme.textTertiary)

            TextField("Search names and text", text: $query)
                .font(GmFont.body)
                .foregroundStyle(Theme.textPrimary)
                .tint(Theme.iris)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if isSearching {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(isSearching ? Theme.outline : Theme.hairline, lineWidth: 1)
        )
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    private var resultsCountRow: some View {
        HStack(spacing: 6) {
            Text(listedFiles.count == 1 ? "1 result" : "\(listedFiles.count) results")
                .font(GmFont.caption)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    private var noResultsState: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Theme.textTertiary)
            Text("No matches")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text("Nothing in \(tab.rawValue.lowercased()) matches “\(trimmedQuery)”.")
                .font(GmFont.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 96)
        .padding(.horizontal, 44)
    }

    @ViewBuilder
    private func fileCell(_ file: DesignFile) -> some View {
        if layout == .grid {
            gridCard(file)
        } else {
            listRow(file)
        }
    }

    private func gridCard(_ file: DesignFile) -> some View {
        VStack(spacing: 0) {
            DesignPreview(design: file)
                .frame(height: 176)
                .frame(maxWidth: .infinity)
                .clipped()

            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(file.kind == .board ? Theme.amber : Theme.iris)
                    .frame(width: 24, height: 24)
                    .overlay(
                        Image(systemName: file.kind.symbolName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(file.kind == .board ? Theme.stickyInk : .white)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(file.name)
                        .font(GmFont.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Text(EditedStamp.text(for: file.updatedAt))
                        .font(GmFont.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                if file.isStarred {
                    Image(systemName: "star.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.iris)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(Theme.surface)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func listRow(_ file: DesignFile) -> some View {
        HStack(spacing: 12) {
            DesignPreview(design: file)
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Theme.hairline, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(file.name)
                    .font(GmFont.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(EditedStamp.text(for: file.updatedAt))
                    .font(GmFont.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if file.isStarred {
                Image(systemName: "star.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.iris)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func contextItems(for file: DesignFile) -> some View {
        Button {
            renameTarget = file
            renameText = file.name
        } label: {
            Label("Rename", systemImage: "pencil")
        }

        Button {
            store.duplicate(file.id)
        } label: {
            Label("Duplicate", systemImage: "plus.square.on.square")
        }

        Button {
            store.toggleStar(file.id)
        } label: {
            Label(file.isStarred ? "Remove from Starred" : "Star", systemImage: file.isStarred ? "star.slash" : "star")
        }

        if file.isTrashed {
            Button {
                store.restore(file.id)
            } label: {
                Label("Restore", systemImage: "arrow.uturn.backward")
            }
            Button(role: .destructive) {
                store.deleteForever(file.id)
            } label: {
                Label("Delete forever", systemImage: "trash.slash")
            }
        } else {
            Button(role: .destructive) {
                store.moveToTrash(file.id)
            } label: {
                Label("Move to Trash", systemImage: "trash")
            }
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: emptySymbol)
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Theme.textTertiary)
            Text(emptyTitle)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(emptyMessage)
                .font(GmFont.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 96)
        .padding(.horizontal, 44)
    }

    private var emptySymbol: String {
        switch tab {
        case .recent: return "rectangle.on.rectangle"
        case .starred: return "star"
        case .trash: return "trash"
        }
    }

    private var emptyTitle: String {
        switch tab {
        case .recent: return "No designs yet"
        case .starred: return "Nothing starred"
        case .trash: return "Trash is empty"
        }
    }

    private var emptyMessage: String {
        switch tab {
        case .recent: return "Tap the plus button to start a design or a board."
        case .starred: return "Star a design from its long-press menu to find it here."
        case .trash: return "Deleted designs wait here until you delete them for good."
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.snappy(duration: 0.2)) {
            toastText = text
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.snappy(duration: 0.2)) {
                if toastText == text {
                    toastText = nil
                }
            }
        }
    }

    // MARK: - Actions

    private var newDesignButton: some View {
        Menu {
            Button {
                createDocument(.design)
            } label: {
                Label("New design", systemImage: "pencil")
            }
            Button {
                createDocument(.board)
            } label: {
                Label("New board", systemImage: "note.text")
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(Theme.iris, in: Circle())
                .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
        }
        .padding(.trailing, 20)
        .padding(.bottom, 26)
        .accessibilityLabel("New design or board")
    }

    private func createDocument(_ kind: DocumentKind) {
        let design = store.createDesign(
            kind: kind,
            canvasWidth: settingsStore.settings.canvasWidth,
            canvasHeight: settingsStore.settings.canvasHeight,
            background: settingsStore.settings.backgroundColor
        )
        editing = EditingTarget(id: design.id)
    }

    private var renamePresented: Binding<Bool> {
        Binding(
            get: { renameTarget != nil },
            set: { isPresented in
                if !isPresented { renameTarget = nil }
            }
        )
    }

    private func open(_ file: DesignFile) {
        guard !file.isTrashed else { return }
        editing = EditingTarget(id: file.id)
    }
}

#Preview {
    HomeView(editing: .constant(nil))
        .environment(DesignStore(persistenceEnabled: false))
        .environment(SettingsStore())
        .preferredColorScheme(.dark)
}

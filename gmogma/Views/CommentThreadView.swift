//
//  CommentThreadView.swift
//  gmogma
//
//  A single comment thread: its messages, a reply field and resolve.
//

import SwiftUI

struct CommentThreadView: View {
    @Binding var design: DesignFile
    let commentID: UUID
    var onWillChange: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @State private var reply = ""
    @FocusState private var isReplyFocused: Bool

    private var comment: CanvasComment? {
        design.comments.first { $0.id == commentID }
    }

    private var messages: [CommentMessage] {
        comment?.messages ?? []
    }

    private var isResolved: Bool {
        comment?.isResolved ?? false
    }

    private var pinnedLayerName: String? {
        guard let id = comment?.pinnedLayerID else { return nil }
        return design.layers.first { $0.id == id }?.name
    }

    private var author: String {
        messages.first?.author ?? "You"
    }

    private var authorTime: Date {
        messages.first?.createdAt ?? Date()
    }

    var body: some View {
        VStack(spacing: 0) {
            grabber
            header
            divider
            messagesList
            divider
            replyBar
            Spacer(minLength: 0)
        }
        .background(Theme.surface)
    }

    // MARK: - Header

    private var grabber: some View {
        Capsule()
            .fill(Theme.outline)
            .frame(width: 38, height: 5)
            .padding(.top, 8)
            .padding(.bottom, 10)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            avatar(for: author, size: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(author)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)

                Text(relativeTime(authorTime))
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textSecondary)

                if let pinnedLayerName {
                    Text("Pinned to \(pinnedLayerName)")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            Button {
                toggleResolved()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                    Text(isResolved ? "Reopen" : "Resolve")
                        .font(.system(size: 16, weight: .medium))
                }
                .foregroundStyle(Theme.iris)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isResolved ? "Reopen comment" : "Resolve comment")
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    // MARK: - Messages

    private var messagesList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if messages.isEmpty {
                    Text("Write the first message below.")
                        .font(GmFont.body)
                        .foregroundStyle(Theme.textTertiary)
                }

                ForEach(messages) { message in
                    HStack(alignment: .top, spacing: 14) {
                        avatar(for: message.author, size: 32)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(message.author)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Theme.textPrimary)

                                Text(relativeTime(message.createdAt))
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.textSecondary)
                            }

                            Text(message.text)
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - Reply

    private var replyBar: some View {
        HStack(spacing: 12) {
            TextField("Reply…", text: $reply, axis: .vertical)
                .font(.system(size: 16))
                .foregroundStyle(Theme.textPrimary)
                .tint(Theme.iris)
                .lineLimit(1...4)
                .focused($isReplyFocused)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            Button {
                send()
            } label: {
                Text("Send")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .frame(height: 44)
                    .background(Theme.iris, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .opacity(canSend ? 1 : 0.5)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var canSend: Bool {
        !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Pieces

    private func avatar(for name: String, size: CGFloat) -> some View {
        let initial = String(name.prefix(1)).uppercased()
        let isMine = name == "You"

        return Circle()
            .fill(isMine ? Theme.iris : Theme.field)
            .frame(width: size, height: size)
            .overlay(
                Text(initial)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(isMine ? .white : Theme.textSecondary)
            )
    }

    private func relativeTime(_ date: Date) -> String {
        if Date().timeIntervalSince(date) < 60 {
            return "just now"
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    // MARK: - Actions

    private func send() {
        let trimmed = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = design.comments.firstIndex(where: { $0.id == commentID })
        else { return }

        onWillChange()
        design.comments[index].messages.append(
            CommentMessage(author: "You", text: trimmed, createdAt: Date())
        )
        reply = ""
    }

    private func toggleResolved() {
        guard let index = design.comments.firstIndex(where: { $0.id == commentID }) else { return }
        onWillChange()
        design.comments[index].isResolved.toggle()
    }
}

#Preview {
    CommentThreadView(
        design: .constant(DesignStore.starterDesigns()[0]),
        commentID: UUID()
    )
    .preferredColorScheme(.dark)
}

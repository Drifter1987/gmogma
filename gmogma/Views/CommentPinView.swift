//
//  CommentPinView.swift
//  gmogma
//
//  The numbered bubble drawn on the canvas for a comment.
//

import SwiftUI

struct CommentPinView: View {
    let number: Int
    let isResolved: Bool

    var body: some View {
        ZStack {
            if isResolved {
                Circle()
                    .fill(Theme.surface)
                    .frame(width: 26, height: 26)
                    .overlay(
                        Circle().stroke(Theme.outline, lineWidth: 1)
                    )
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.textSecondary)
                    )
                    .opacity(0.55)
            } else {
                CommentBubble()
                    .fill(Theme.iris)
                    .frame(width: 28, height: 28)
                    .shadow(color: .black.opacity(0.28), radius: 5, y: 2)
                    .overlay(
                        Text("\(number)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(y: -1)
                    )
            }
        }
        .frame(width: 34, height: 36)
        .contentShape(Circle())
    }
}

private struct CommentBubble: Shape {
    func path(in rect: CGRect) -> Path {
        let circle = CGRect(
            x: rect.minX,
            y: rect.minY,
            width: rect.width,
            height: rect.height
        )

        var path = Path(ellipseIn: circle)
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.22, y: rect.maxY - rect.height * 0.16))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.30, y: rect.maxY + rect.height * 0.34))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.52, y: rect.maxY - rect.height * 0.04))
        path.closeSubpath()
        return path
    }
}

#Preview {
    HStack(spacing: 16) {
        CommentPinView(number: 2, isResolved: false)
        CommentPinView(number: 3, isResolved: true)
    }
    .padding(30)
    .background(Theme.surface)
    .preferredColorScheme(.dark)
}

//
//  PresentView.swift
//  gmogma
//
//  Full-screen presentation of a file's frames, with tap to advance and back.
//

import SwiftUI
import UIKit

struct PresentView: View {
    let design: DesignFile
    let startLayerID: UUID?

    @Environment(\.dismiss) private var dismiss

    @State private var currentID: UUID?
    @State private var history: [UUID] = []

    private var frames: [DesignLayer] {
        design.layers.filter { $0.kind == .frame && !$0.isHidden }
    }

    private var currentFrame: DesignLayer? {
        guard let currentID else { return frames.first }
        return frames.first { $0.id == currentID } ?? frames.first
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black
                    .ignoresSafeArea()

                if let frame = currentFrame {
                    frameCanvas(frame, size: proxy.size)
                        .allowsHitTesting(false)

                    PresentInteractionView(
                        onSingleTap: { location in
                            advance(from: frame, at: location, size: proxy.size)
                        },
                        onTwoFingerTap: { _ in
                            goBack()
                        }
                    )
                } else {
                    emptyState
                }

                closeButton
            }
        }
        .statusBarHidden()
        .onAppear(perform: startIfNeeded)
    }

    // MARK: - Content

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "play.rectangle")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Theme.textTertiary)
            Text("Add a frame to present")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text("Draw a frame in the editor, then play it again.")
                .font(GmFont.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
    }

    private func frameCanvas(_ frame: DesignLayer, size: CGSize) -> some View {
        let snapshot = snapshot(for: frame)
        let width = CGFloat(max(frame.width, 1))
        let height = CGFloat(max(frame.height, 1))
        let scale = min(size.width / width, size.height / height)

        return Canvas { context, _ in
            var canvas = context
            canvas.translateBy(x: (size.width - width * scale) / 2, y: (size.height - height * scale) / 2)
            canvas.scaleBy(x: scale, y: scale)
            DesignRenderer.draw(snapshot, in: &canvas, drawArtboard: false)
        }
        .frame(width: size.width, height: size.height)
    }

    private func snapshot(for frame: DesignLayer) -> DesignFile {
        var layers: [DesignLayer] = []
        for child in [frame] + DesignFile.descendants(of: frame.id, in: design.layers) {
            var copy = child
            copy.x -= frame.x
            copy.y -= frame.y
            copy.isLocked = false
            layers.append(copy)
        }

        var snapshot = design
        let page = DesignPage(name: "Present", layers: layers)
        snapshot.pages = [page]
        snapshot.currentPageID = page.id
        snapshot.canvasWidth = Double(max(frame.width, 1))
        snapshot.canvasHeight = Double(max(frame.height, 1))
        return snapshot
    }

    private var closeButton: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 34, height: 34)
                        .background(Theme.ink.opacity(0.85), in: Circle())
                        .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop presenting")
                .padding(.trailing, 16)
                .padding(.top, 10)
            }
            Spacer()
        }
    }

    // MARK: - Navigation

    private func startIfNeeded() {
        guard currentID == nil else { return }
        let start = frames.first { $0.id == startLayerID } ?? frames.first
        currentID = start?.id
    }

    private func advance(from frame: DesignLayer, at location: CGPoint, size: CGSize) {
        let point = framePoint(for: location, frame: frame, size: size)
        let interactions = design.prototypeLinks.filter { $0.fromID == frame.id }

        // The first interaction whose trigger fires wins.
        for link in interactions where link.triggerRect.contains(point) {
            if let target = frames.first(where: { $0.id == link.toID }) {
                history.append(frame.id)
                currentID = target.id
                return
            }
        }

        guard let index = frames.firstIndex(where: { $0.id == frame.id }) else { return }
        let nextIndex = index + 1
        guard frames.indices.contains(nextIndex) else { return }
        history.append(frame.id)
        currentID = frames[nextIndex].id
    }

    private func goBack() {
        if let previous = history.popLast() {
            currentID = previous
            return
        }

        guard let frame = currentFrame,
              let index = frames.firstIndex(where: { $0.id == frame.id }),
              index > 0
        else { return }

        currentID = frames[index - 1].id
    }

    private func framePoint(for location: CGPoint, frame: DesignLayer, size: CGSize) -> CGPoint {
        let width = CGFloat(max(frame.width, 1))
        let height = CGFloat(max(frame.height, 1))
        let scale = min(size.width / width, size.height / height)
        let offsetX = (size.width - width * scale) / 2
        let offsetY = (size.height - height * scale) / 2

        return CGPoint(
            x: (location.x - offsetX) / scale,
            y: (location.y - offsetY) / scale
        )
    }
}

private struct PresentInteractionView: UIViewRepresentable {
    var onSingleTap: (CGPoint) -> Void
    var onTwoFingerTap: (CGPoint) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSingleTap: onSingleTap, onTwoFingerTap: onTwoFingerTap)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = true

        let single = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleSingle(_:))
        )
        single.numberOfTouchesRequired = 1
        view.addGestureRecognizer(single)

        let twoFinger = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTwoFinger(_:))
        )
        twoFinger.numberOfTouchesRequired = 2
        view.addGestureRecognizer(twoFinger)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onSingleTap = onSingleTap
        context.coordinator.onTwoFingerTap = onTwoFingerTap
    }

    final class Coordinator: NSObject {
        var onSingleTap: (CGPoint) -> Void
        var onTwoFingerTap: (CGPoint) -> Void

        init(
            onSingleTap: @escaping (CGPoint) -> Void,
            onTwoFingerTap: @escaping (CGPoint) -> Void
        ) {
            self.onSingleTap = onSingleTap
            self.onTwoFingerTap = onTwoFingerTap
        }

        @objc func handleSingle(_ gesture: UITapGestureRecognizer) {
            onSingleTap(gesture.location(in: gesture.view))
        }

        @objc func handleTwoFinger(_ gesture: UITapGestureRecognizer) {
            onTwoFingerTap(gesture.location(in: gesture.view))
        }
    }
}

#Preview {
    PresentView(
        design: DesignStore.starterDesigns()[0],
        startLayerID: nil
    )
    .preferredColorScheme(.dark)
}

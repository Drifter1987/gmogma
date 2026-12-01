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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var currentID: UUID?
    @State private var history: [UUID] = []
    @State private var activeLink: PrototypeLink?
    @State private var delayTask: Task<Void, Never>?
    @State private var overlays: [OverlayEntry] = []

    /// One open interaction, shown over the frame underneath it.
    private struct OverlayEntry: Identifiable {
        let id: UUID
        let frame: DesignLayer
        let link: PrototypeLink
    }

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
                    frameCanvas(frame, in: CGRect(origin: .zero, size: proxy.size))
                        .id(frame.id)
                        .transition(activeTransition)
                        .allowsHitTesting(false)

                    if overlays.contains(where: { $0.link.dimBackground }) {
                        Color.black.opacity(0.45)
                            .allowsHitTesting(false)
                    }

                    ForEach(overlays) { entry in
                        overlayCanvas(entry, size: proxy.size)
                    }

                    PresentInteractionView(
                        onSingleTap: { location in
                            handleTap(location, size: proxy.size)
                        },
                        onTwoFingerTap: { _ in
                            goBack()
                        }
                    )
                    .gesture(
                        DragGesture(minimumDistance: 12)
                            .onEnded { value in
                                handleDrag(value.translation)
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
        .onChange(of: currentID) { _, _ in
            scheduleDelay()
        }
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

    private func frameCanvas(_ frame: DesignLayer, in rect: CGRect) -> some View {
        let snapshot = snapshot(for: frame)
        let width = CGFloat(max(frame.width, 1))
        let height = CGFloat(max(frame.height, 1))
        let scale = min(rect.width / width, rect.height / height)

        return Canvas { context, _ in
            var canvas = context
            canvas.translateBy(
                x: rect.minX + (rect.width - width * scale) / 2,
                y: rect.minY + (rect.height - height * scale) / 2
            )
            canvas.scaleBy(x: scale, y: scale)
            DesignRenderer.draw(snapshot, in: &canvas, drawArtboard: false)
        }
        .frame(width: rect.width, height: rect.height)
    }

    private func overlayCanvas(_ entry: OverlayEntry, size: CGSize) -> some View {
        let rect = overlayRect(for: entry.frame, position: entry.link.position, size: size)
        return frameCanvas(entry.frame, in: CGRect(origin: .zero, size: rect.size))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 24, y: 14)
            .position(x: rect.midX, y: rect.midY)
            .allowsHitTesting(false)
    }

    /// Where an overlay sits: a fraction of the screen, at the chosen place.
    private func overlayRect(
        for frame: DesignLayer,
        position: OverlayPosition,
        size: CGSize
    ) -> CGRect {
        let margin: CGFloat = 24
        let width = CGFloat(max(frame.width, 1))
        let height = CGFloat(max(frame.height, 1))
        let scale = min((size.width * 0.82) / width, (size.height * 0.82) / height, 1)
        let box = CGSize(width: max(80, width * scale), height: max(80, height * scale))

        switch position {
        case .topLeft:
            return CGRect(x: margin, y: margin, width: box.width, height: box.height)
        case .topCenter:
            return CGRect(x: (size.width - box.width) / 2, y: margin, width: box.width, height: box.height)
        case .bottomSheet:
            return CGRect(x: 0, y: size.height - box.height, width: size.width, height: box.height)
        case .center:
            return CGRect(
                x: (size.width - box.width) / 2,
                y: (size.height - box.height) / 2,
                width: box.width,
                height: box.height
            )
        }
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
        scheduleDelay()
    }

    /// A tap outside an overlay closes it; inside it, its own interactions fire.
    private func handleTap(_ location: CGPoint, size: CGSize) {
        if let top = overlays.last {
            let rect = overlayRect(for: top.frame, position: top.link.position, size: size)
            if !rect.contains(location) {
                overlays.removeLast()
                return
            }

            let point = CGPoint(
                x: (location.x - rect.minX) / rect.width * CGFloat(max(top.frame.width, 1)),
                y: (location.y - rect.minY) / rect.height * CGFloat(max(top.frame.height, 1))
            )
            let interactions = design.prototypeLinks.filter { $0.fromID == top.frame.id }
            for link in interactions where link.trigger == .click && link.triggerRect.contains(point) {
                if let target = frames.first(where: { $0.id == link.toID }) {
                    navigate(to: target, via: link)
                    return
                }
            }
            return
        }

        guard let frame = currentFrame else { return }
        advance(from: frame, at: location, size: size)
    }

    /// The first interaction whose trigger fires wins.
    private func advance(from frame: DesignLayer, at location: CGPoint, size: CGSize) {
        let point = framePoint(for: location, frame: frame, size: size)
        let interactions = design.prototypeLinks.filter { $0.fromID == frame.id }

        for link in interactions where link.trigger == .click && link.triggerRect.contains(point) {
            if let target = frames.first(where: { $0.id == link.toID }) {
                navigate(to: target, via: link)
                return
            }
        }

        advanceToNextFrame(from: frame)
    }

    private func handleDrag(_ translation: CGSize) {
        let source = overlays.last?.frame ?? currentFrame
        guard hypot(translation.width, translation.height) > 40,
              let frame = source,
              let link = design.prototypeLinks.first(where: {
                  $0.fromID == frame.id && $0.trigger == .drag
              }),
              let target = frames.first(where: { $0.id == link.toID })
        else { return }
        navigate(to: target, via: link)
    }

    private func scheduleDelay() {
        delayTask?.cancel()
        let source = overlays.last?.frame ?? currentFrame
        guard let frame = source,
              let link = design.prototypeLinks.first(where: {
                  $0.fromID == frame.id && $0.trigger == .delay && $0.toID != frame.id
              }),
              let target = frames.first(where: { $0.id == link.toID })
        else { return }

        let seconds = min(max(link.delay, 0.1), 10)
        delayTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            navigate(to: target, via: link)
        }
    }

    private func advanceToNextFrame(from frame: DesignLayer) {
        guard let index = frames.firstIndex(where: { $0.id == frame.id }) else { return }
        let nextIndex = index + 1
        guard frames.indices.contains(nextIndex) else { return }
        navigate(to: frames[nextIndex], via: nil)
    }

    private func navigate(to frame: DesignLayer, via link: PrototypeLink?) {
        if let link, link.overlay {
            overlays.append(OverlayEntry(id: link.id, frame: frame, link: link))
            scheduleDelay()
            return
        }

        activeLink = link
        if let current = currentFrame?.id {
            history.append(current)
        }
        overlays.removeAll()
        withAnimation(animation(for: link)) {
            currentID = frame.id
        }
    }

    private func goBack() {
        delayTask?.cancel()

        if !overlays.isEmpty {
            overlays.removeLast()
            scheduleDelay()
            return
        }

        if let previous = history.popLast() {
            activeLink = nil
            withAnimation(.easeOut(duration: 0.2)) {
                currentID = previous
            }
            return
        }

        guard let frame = currentFrame,
              let index = frames.firstIndex(where: { $0.id == frame.id }),
              index > 0
        else { return }

        activeLink = nil
        withAnimation(.easeOut(duration: 0.2)) {
            currentID = frames[index - 1].id
        }
    }

    private func animation(for link: PrototypeLink?) -> Animation? {
        guard !reduceMotion, let link, link.transition != .instant else { return nil }
        let duration = min(max(link.duration, 0.1), 2)
        switch link.easing {
        case .linear: return .linear(duration: duration)
        case .easeIn: return .easeIn(duration: duration)
        case .easeOut: return .easeOut(duration: duration)
        case .easeInOut: return .easeInOut(duration: duration)
        }
    }

    private var activeTransition: AnyTransition {
        guard let link = activeLink else { return .identity }
        switch link.transition {
        case .instant:
            return .identity
        case .dissolve:
            return .opacity
        case .slideLeft:
            return .asymmetric(insertion: .move(edge: .leading), removal: .opacity)
        case .slideRight:
            return .asymmetric(insertion: .move(edge: .trailing), removal: .opacity)
        case .slideUp:
            return .asymmetric(insertion: .move(edge: .top), removal: .opacity)
        case .slideDown:
            return .asymmetric(insertion: .move(edge: .bottom), removal: .opacity)
        case .push:
            return .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading))
        case .moveIn:
            return .scale(scale: 0.94).combined(with: .opacity)
        }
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

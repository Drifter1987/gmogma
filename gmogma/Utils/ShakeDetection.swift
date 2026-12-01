//
//  ShakeDetection.swift
//  gmogma
//
//  Turns a device shake into a notification the editor listens for.
//

import UIKit

extension UIDevice {
    static let gmShake = Notification.Name("gmogma.deviceDidShake")
}

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake {
            NotificationCenter.default.post(name: UIDevice.gmShake, object: nil)
        }
    }
}

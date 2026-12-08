import AppKit
import SwiftUI

/// Geometry for the tab strip on one screen, in AppKit screen coordinates
/// (origin bottom-left). Used by both the real overlay and the previews.
struct StripLayout {
    /// Extra transparent room around the tabs for hover nudges and shadows.
    static let pad: CGFloat = 12
    /// Room around the expanded panel for its shadow.
    static let panelPad: CGFloat = 28
    static let panelGap: CGFloat = 10

    let appearance: AppearanceSettings
    let count: Int
    let visibleFrame: CGRect

    var edge: ScreenEdge { appearance.edge }
    var thickness: CGFloat { CGFloat(appearance.tabThickness) }
    var length: CGFloat { CGFloat(appearance.tabLength) }
    var spacing: CGFloat { CGFloat(appearance.tabSpacing) }
    var inset: CGFloat { CGFloat(appearance.edgeInset) }

    var total: CGFloat { CGFloat(count) * length + CGFloat(max(count - 1, 0)) * spacing }

    /// Rectangle covering just the tabs.
    var stripRect: CGRect {
        let vf = visibleFrame
        let a = CGFloat(min(max(appearance.alignment, 0), 1))
        switch edge {
        case .left, .right:
            let x = edge == .left ? vf.minX + inset : vf.maxX - inset - thickness
            let y = vf.minY + max(vf.height - total, 0) * (1 - a)
            return CGRect(x: x, y: y, width: thickness, height: total)
        case .top, .bottom:
            let y = edge == .bottom ? vf.minY + inset : vf.maxY - inset - thickness
            let x = vf.minX + max(vf.width - total, 0) * a
            return CGRect(x: x, y: y, width: total, height: thickness)
        }
    }

    func tabRect(_ index: Int) -> CGRect {
        let s = stripRect
        let step = CGFloat(index) * (length + spacing)
        if edge.isVertical {
            return CGRect(x: s.minX, y: s.maxY - step - length, width: thickness, height: length)
        }
        return CGRect(x: s.minX + step, y: s.minY, width: length, height: thickness)
    }

    /// Window frame for the overlay strip: the tabs plus padding on the inward side.
    var windowFrame: CGRect {
        let s = stripRect, p = Self.pad
        switch edge {
        case .left: return CGRect(x: s.minX - min(inset, p), y: s.minY - p, width: s.width + p + min(inset, p), height: s.height + 2 * p)
        case .right: return CGRect(x: s.minX - p, y: s.minY - p, width: s.width + p + min(inset, p), height: s.height + 2 * p)
        case .top: return CGRect(x: s.minX - p, y: s.minY - p, width: s.width + 2 * p, height: s.height + p + min(inset, p))
        case .bottom: return CGRect(x: s.minX - p, y: s.minY - min(inset, p), width: s.width + 2 * p, height: s.height + p + min(inset, p))
        }
    }

    /// Insets that place the tabs inside `windowFrame` (SwiftUI, top-left origin).
    var contentInsets: EdgeInsets {
        let p = Self.pad, e = min(inset, p)
        switch edge {
        case .left: return EdgeInsets(top: p, leading: e, bottom: p, trailing: p)
        case .right: return EdgeInsets(top: p, leading: p, bottom: p, trailing: e)
        case .top: return EdgeInsets(top: e, leading: p, bottom: p, trailing: p)
        case .bottom: return EdgeInsets(top: p, leading: p, bottom: e, trailing: p)
        }
    }

    /// Where the expanded drawer goes for a given tab, clamped to the screen.
    func panelRect(for index: Int) -> CGRect {
        let tab = tabRect(index), vf = visibleFrame
        let w = min(CGFloat(appearance.panelWidth), vf.width - 40)
        let h = min(CGFloat(appearance.panelHeight), vf.height - 20)
        var r = CGRect(x: 0, y: 0, width: w, height: h)
        switch edge {
        case .right: r.origin = CGPoint(x: tab.minX - Self.panelGap - w, y: tab.midY - h / 2)
        case .left: r.origin = CGPoint(x: tab.maxX + Self.panelGap, y: tab.midY - h / 2)
        case .top: r.origin = CGPoint(x: tab.midX - w / 2, y: tab.minY - Self.panelGap - h)
        case .bottom: r.origin = CGPoint(x: tab.midX - w / 2, y: tab.maxY + Self.panelGap)
        }
        r.origin.x = min(max(r.origin.x, vf.minX + 8), vf.maxX - w - 8)
        r.origin.y = min(max(r.origin.y, vf.minY + 8), vf.maxY - h - 8)
        return r
    }
}

extension ScreenEdge {
    /// Direction the drawer slides in from.
    var transitionEdge: Edge {
        switch self {
        case .left: return .leading
        case .right: return .trailing
        case .top: return .top
        case .bottom: return .bottom
        }
    }

    var anchor: UnitPoint {
        switch self {
        case .left: return .leading
        case .right: return .trailing
        case .top: return .top
        case .bottom: return .bottom
        }
    }

    /// Offset that moves something toward the middle of the screen.
    func inward(_ amount: CGFloat) -> CGSize {
        switch self {
        case .left: return CGSize(width: amount, height: 0)
        case .right: return CGSize(width: -amount, height: 0)
        case .top: return CGSize(width: 0, height: amount)
        case .bottom: return CGSize(width: 0, height: -amount)
        }
    }
}

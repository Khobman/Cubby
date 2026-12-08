import SwiftUI

/// The tabs for one screen. Lives in a transparent overlay window.
struct TabStripView: View {
    let screenID: CGDirectDisplayID
    @EnvironmentObject private var store: DrawerStore
    @EnvironmentObject private var overlay: OverlayController

    var body: some View {
        let a = store.library.appearance
        let drawers = store.visibleDrawers
        let layout = StripLayout(appearance: a, count: drawers.count, visibleFrame: .zero)
        let stack = a.edge.isVertical
            ? AnyLayout(VStackLayout(spacing: a.tabSpacing))
            : AnyLayout(HStackLayout(spacing: a.tabSpacing))

        stack {
            ForEach(drawers) { drawer in
                InteractiveTab(drawer: drawer, screenID: screenID)
            }
        }
        .padding(layout.contentInsets)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: a.edge.frameAlignment)
        .fontDesign(a.font.design)
    }
}

private struct InteractiveTab: View {
    let drawer: Drawer
    let screenID: CGDirectDisplayID
    @EnvironmentObject private var store: DrawerStore
    @EnvironmentObject private var overlay: OverlayController
    @State private var targeted = false

    var body: some View {
        DrawerTabView(
            drawer: drawer,
            appearance: store.library.appearance,
            isOpen: overlay.openDrawerID == drawer.id,
            isHovered: overlay.hoveredTab == drawer.id,
            isDropTarget: targeted,
            isIdle: overlay.isIdle
        )
        .contentShape(Rectangle())
        .onHover { overlay.tabHover(drawer.id, screenID: screenID, inside: $0) }
        .onTapGesture { overlay.toggle(drawer.id, screenID: screenID) }
        .onDrop(of: DropReader.types, isTargeted: $targeted) { providers in
            overlay.drop(providers, into: drawer.id)
            return true
        }
        .onChange(of: targeted) { _, inside in
            overlay.dragHover(drawer.id, screenID: screenID, inside: inside)
        }
        .contextMenu {
            Button(overlay.openDrawerID == drawer.id ? "Close \(drawer.name)" : "Open \(drawer.name)") {
                overlay.toggle(drawer.id, screenID: screenID)
            }
            Button("Hide This Drawer") { store.update(drawer.id) { $0.isVisible = false } }
            Divider()
            Button("Customize…") { AppDelegate.shared?.showDashboard(section: .drawer(drawer.id)) }
            Button("Open Dashboard") { AppDelegate.shared?.showDashboard() }
        }
        .help(drawer.name)
    }
}

/// Pure visual for one tab, shared by the overlay and every preview.
struct DrawerTabView: View {
    let drawer: Drawer
    let appearance: AppearanceSettings
    var isOpen = false
    var isHovered = false
    var isDropTarget = false
    var isIdle = false

    private var a: AppearanceSettings { appearance }
    private var tint: Color { drawer.tint.color }
    private var filled: Bool { isOpen || a.tabStyle == .solid }

    var body: some View {
        let vertical = a.edge.isVertical
        let width = vertical ? a.tabThickness : a.tabLength
        let height = vertical ? a.tabLength : a.tabThickness
        let shape = TabShape.make(edge: a.edge, radius: a.cornerRadius, flush: a.edgeInset < 1)
        let raised = (isHovered || isOpen || isDropTarget) && a.hover == .nudge

        label
            .frame(width: width, height: height)
            .background { background.clipShape(shape) }
            .overlay { border.clipShape(shape) }
            .overlay {
                if isDropTarget { shape.stroke(tint, lineWidth: 2) }
            }
            .shadow(color: glowColor, radius: shadowRadius, y: a.hover == .glow && isHovered ? 0 : 2)
            .offset(raised ? a.edge.inward(5) : (isIdle ? a.edge.inward(-CGFloat(a.tabThickness) * 0.55) : .zero))
            .opacity(isIdle ? 0.4 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.82), value: raised)
            .animation(.easeOut(duration: 0.18), value: isOpen)
    }

    @ViewBuilder private var label: some View {
        let iconColor: Color = filled ? .white : tint
        let countColor: Color = filled ? .white.opacity(0.85) : .secondary
        let iconSize = max(11, min(a.tabThickness, a.tabLength) * 0.44)
        switch a.label {
        case .icon:
            Image(systemName: drawer.symbol)
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(iconColor)
        case .iconAndCount:
            stackForEdge {
                Image(systemName: drawer.symbol)
                    .font(.system(size: iconSize, weight: .semibold))
                    .foregroundStyle(iconColor)
                if drawer.showsCount && !drawer.items.isEmpty {
                    Text("\(drawer.items.count)")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(countColor)
                }
            }
        case .name:
            let text = Text(drawer.name)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(filled ? .white : .primary)
                .lineLimit(1)
            if a.edge.isVertical {
                text
                    .frame(width: a.tabLength - 12)
                    .rotationEffect(.degrees(a.edge == .left ? -90 : 90))
                    .frame(width: a.tabThickness, height: a.tabLength)
            } else {
                text.padding(.horizontal, 6)
            }
        }
    }

    @ViewBuilder private func stackForEdge<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if a.edge.isVertical { VStack(spacing: 5, content: content) } else { HStack(spacing: 5, content: content) }
    }

    @ViewBuilder private var background: some View {
        if isOpen {
            tint
        } else {
            switch a.tabStyle {
            case .solid: tint.opacity(max(a.opacity, 0.6))
            case .tinted: ZStack { GlassFill(appearance: a, material: .hudWindow); tint.opacity(isDropTarget ? 0.3 : 0.16) }
            case .glass, .outline: ZStack { GlassFill(appearance: a, material: .hudWindow); tint.opacity(isDropTarget ? 0.22 : 0) }
            }
        }
    }

    @ViewBuilder private var border: some View {
        let shape = TabShape.make(edge: a.edge, radius: a.cornerRadius, flush: a.edgeInset < 1)
        if a.tabStyle == .outline && !isOpen {
            shape.stroke(tint.opacity(0.85), lineWidth: 3)
        } else {
            switch a.border {
            case .none: EmptyView()
            case .hairline: shape.stroke(Color.primary.opacity(0.16), lineWidth: 1)
            case .tinted: shape.stroke(tint.opacity(0.6), lineWidth: 2)
            }
        }
    }

    private var glowColor: Color {
        if a.hover == .glow && (isHovered || isOpen) { return tint.opacity(0.55) }
        return .black.opacity(0.28 * a.shadow)
    }

    private var shadowRadius: CGFloat {
        if a.hover == .glow && (isHovered || isOpen) { return 10 }
        return 12 * a.shadow
    }
}

enum TabShape {
    /// Tabs flush against the screen edge are only rounded on their inner side.
    static func make(edge: ScreenEdge, radius: Double, flush: Bool) -> UnevenRoundedRectangle {
        let r = CGFloat(radius)
        guard flush else {
            return UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: r, bottomTrailingRadius: r, topTrailingRadius: r, style: .continuous)
        }
        switch edge {
        case .right: return UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: r, bottomTrailingRadius: 0, topTrailingRadius: 0, style: .continuous)
        case .left: return UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: r, topTrailingRadius: r, style: .continuous)
        case .top: return UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: r, bottomTrailingRadius: r, topTrailingRadius: 0, style: .continuous)
        case .bottom: return UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: r, style: .continuous)
        }
    }
}

extension ScreenEdge {
    var frameAlignment: Alignment {
        switch self {
        case .left: return .leading
        case .right: return .trailing
        case .top: return .top
        case .bottom: return .bottom
        }
    }
}

import SwiftUI
import AppKit

/// True while views are being rendered to images for previews.
/// Blur can't be captured off-screen, so views fall back to solid fills.
private struct SnapshotKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var isSnapshot: Bool {
        get { self[SnapshotKey.self] }
        set { self[SnapshotKey.self] = newValue }
    }
}

struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blending: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blending
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blending
    }
}

/// Frosted background used by tabs and the drawer panel.
struct GlassFill: View {
    var appearance: AppearanceSettings
    var material: NSVisualEffectView.Material = .popover
    @Environment(\.isSnapshot) private var isSnapshot
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            if appearance.blur && !isSnapshot {
                VisualEffect(material: material)
            }
            base.opacity(appearance.blur && !isSnapshot ? 0.55 : 1)
            if let bg = appearance.background {
                bg.color.opacity(0.35)
            }
        }
        .opacity(appearance.opacity)
    }

    private var base: Color {
        scheme == .dark ? Color(red: 0.16, green: 0.16, blue: 0.18) : Color(red: 0.965, green: 0.965, blue: 0.975)
    }
}

/// Small segmented control matching the mockups' grid/list switch.
struct MiniSegment<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, symbol in
                Button { selection = value } label: {
                    Image(systemName: symbol)
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 26, height: 20)
                        .background {
                            if selection == value {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color(nsColor: .controlBackgroundColor))
                                    .shadow(color: .black.opacity(0.15), radius: 1, y: 0.5)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(selection == value ? .primary : .secondary)
            }
        }
        .padding(2)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

/// Plain icon button with a hover highlight.
struct IconButton: View {
    let symbol: String
    var help: String = ""
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 26, height: 24)
                .background(hovering ? Color.primary.opacity(0.07) : .clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .onHover { hovering = $0 }
        .help(help)
    }
}

extension Int64 {
    var fileSizeText: String { ByteCountFormatter.string(fromByteCount: self, countStyle: .file) }
}

extension Date {
    var shortAddedText: String {
        let cal = Calendar.current
        if cal.isDateInToday(self) { return "Today" }
        if cal.isDateInYesterday(self) { return "Yesterday" }
        return formatted(.dateTime.month(.abbreviated).day())
    }
}

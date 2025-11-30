import SwiftUI

struct NodeView: View {
    let node: Node
    let isSelected: Bool
    let inputBadge: Int? // используется как универсальный номер бейджа для INPUT и OUTPUT
    let onTap: () -> Void
    let onDoubleTap: () -> Void

    private var label: String {
        switch node.type {
        case .input:
            // Если номер уже 1-базовый, не добавляем +1
            let prefix: String = {
                if let n = inputBadge {
                    return "IN\(n) "
                } else {
                    return "IN "
                }
            }()
            return prefix + (node.isActive ? "ON" : "OFF")
        case .output:
            // Номер выхода показываем бейджем F#, в тексте только состояние
            return "OUT " + (node.value == nil ? "-" : ((node.value ?? false) ? "1" : "0"))
        default:
            return node.type.rawValue
        }
    }

    private var accent: Color {
        switch node.type {
        case .input:  return node.isActive ? Color.green : Color.red
        case .output: return Color.mint
        case .and:    return Color.blue
        case .or:     return Color.purple
        case .xor:    return Color.orange
        case .not:    return Color.indigo
        case .nand:   return Color.cyan
        case .nor:    return Color.pink
        }
    }

    private var outputIndicatorColor: Color {
        guard node.type == .output else { return .clear }
        guard let v = node.value else { return Color.gray.opacity(0.5) }
        return v ? Color.orange : Color.blue
    }

    var body: some View {
        ZStack {
            // Стеклянная подложка
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.22), accent.opacity(0.12)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                        )
                        .blendMode(.overlay)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(
                            isSelected ? accent.opacity(0.9) : Color.white.opacity(0.35),
                            lineWidth: isSelected ? 3 : 1.2
                        )
                )
                .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 8)
                .shadow(color: Color.black.opacity(0.06), radius: 2, x: 0, y: 1)

            // Текстовая метка
            Text(label)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .shadow(color: .black.opacity(0.08), radius: 1, x: 0, y: 1)

            // Порты
            PortsView(node: node, accent: accent)

            // Индикатор OUTPUT
            if node.type == .output {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().fill(outputIndicatorColor.opacity(0.85)))
                    .overlay(Circle().stroke(Color.white.opacity(0.4), lineWidth: 1))
                    .frame(width: 18, height: 18)
                    .position(x: node.size.width - 18, y: node.size.height - 14)
                    .shadow(color: outputIndicatorColor.opacity(0.5), radius: 8)
                    .animation(.easeInOut(duration: 0.18), value: outputIndicatorColor)
            }

            // Бейдж для OUTPUT: F# — правый верхний угол
            if node.type == .output, let num = inputBadge {
                BadgeView(text: "F\(num)", systemSymbol: "number.circle.fill")
                    .position(x: node.size.width - 26, y: 12)
            }

            // Бейдж для INPUT: IN# — левый верхний угол (поверх всего)
            Group {
                if node.type == .input {
                    if let num = inputBadge {
                        BadgeView(text: "IN\(num)", systemSymbol: "arrow.down.left.circle.fill")
                    } else {
                        // Fallback для отладки: покажем, если номер не передан
                        BadgeView(text: "IN?", systemSymbol: "arrow.down.left.circle.fill")
                    }
                }
            }
            .position(x: 30, y: 14)
        }
        .frame(width: node.size.width, height: node.size.height)
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: onDoubleTap)
        .onTapGesture(perform: onTap)
        .contextMenu {
            if node.type == .input {
                Button(node.isActive ? "Деактивировать INPUT" : "Активировать INPUT") { onTap() }
                Button("Переключить 0/1") { onDoubleTap() }
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.9), value: isSelected)
    }
}

private struct PortsView: View {
    let node: Node
    let accent: Color

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let w = geo.size.width
            let inputs = node.type.inputCount
            let ys: [CGFloat] = inputs > 0 ? (0..<inputs).map { i in h * CGFloat(i + 1) / CGFloat(inputs + 1) } : []

            // Input stubs
            ForEach(Array(ys.enumerated()), id: \.offset) { _, y in
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().stroke(Color.white.opacity(0.55), lineWidth: 0.7))
                    .frame(width: 16, height: 4)
                    .position(x: 8, y: y)
                    .shadow(color: accent.opacity(0.2), radius: 3)
            }

            // Output stub
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().stroke(Color.white.opacity(0.55), lineWidth: 0.7))
                .frame(width: 16, height: 4)
                .position(x: w - 8, y: h/2)
                .shadow(color: accent.opacity(0.2), radius: 3)
        }
    }
}

private struct BadgeView: View {
    let text: String
    let systemSymbol: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemSymbol)
                .foregroundStyle(.white.opacity(0.95))
            Text(text)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .monospacedDigit()
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            // Более контрастная подложка для лучшей видимости
            Color.black.opacity(0.25)
                .blendMode(.normal)
                .background(.ultraThinMaterial)
        )
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(Color.white.opacity(0.55), lineWidth: 0.8)
        )
        .shadow(color: .black.opacity(0.25), radius: 6, x: 0, y: 2)
    }
}

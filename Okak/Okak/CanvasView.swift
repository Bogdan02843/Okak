import SwiftUI

struct CanvasView: View {
    @ObservedObject var vm: CanvasViewModel

    @State private var draggingNodeID: UUID? = nil
    @State private var startPosition: CGPoint = .zero

    // Множественное выделение
    @State private var selectionStart: CGPoint = .zero
    @State private var selectionRect: CGRect? = nil
    @State private var multiSelection: Set<UUID> = []

    // Локальный масштаб холста (применяется только к холсту, не к панели)
    @State private var zoom: CGFloat = 1.0

    // Правый док для таблицы истинности
    @State private var showTruth: Bool = true
    private let truthPanelWidth: CGFloat = 340

    // Фокус для приёма клавиш (macOS)
    @FocusState private var isFocused: Bool

    // MARK: - Numbering

    private func inputNumber(for nodeID: UUID) -> Int? {
        let inputs = vm.circuit.nodes.values
            .filter { $0.type == .input }
            .sorted { a, b in
                if a.position.y == b.position.y {
                    return a.position.x < b.position.x
                }
                return a.position.y < b.position.y
            }
        guard let idx = inputs.firstIndex(where: { $0.id == nodeID }) else { return nil }
        return idx + 1
    }

    private func outputNumber(for nodeID: UUID) -> Int? {
        let outputs = vm.circuit.nodes.values
            .filter { $0.type == .output }
            .sorted { a, b in
                if a.position.y == b.position.y {
                    return a.position.x < b.position.x
                }
                return a.position.y < b.position.y
            }
        guard let idx = outputs.firstIndex(where: { $0.id == nodeID }) else { return nil }
        return idx + 1
    }

    // MARK: - Selection helpers

    private func frame(of node: Node) -> CGRect {
        CGRect(
            x: node.position.x - node.size.width / 2,
            y: node.position.y - node.size.height / 2,
            width: node.size.width,
            height: node.size.height
        )
    }

    private func updateSelection() {
        guard let rect = selectionRect else { return }
        let selected = vm.circuit.nodes.values
            .filter { frame(of: $0).intersects(rect) }
            .map { $0.id }
        multiSelection = Set(selected)
    }

    private func deleteSelectedNodes() {
        let ids = Array(multiSelection)
        for id in ids {
            vm.selectNode(id)
            vm.deleteSelected()
        }
        multiSelection.removeAll()
    }

    private func clearAllSelections() {
        vm.selectConnection(nil)
        vm.selectNode(nil)
        multiSelection.removeAll()
    }

    // MARK: - UI

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Слой 1: Холст (масштабируемый), имеет отступы от закреплённых панелей
            scaledCanvasContent
                .padding(.top, 80)   // высота верхней панели
                .padding(.leading, 72) // ширина левой панели
                .padding(.trailing, showTruth ? (truthPanelWidth + 16) : 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Color.clear)
                .zIndex(0)

            // Слой 2: Верхняя закреплённая панель (не масштабируется)
            topOverlayBar
                .overlay(alignment: .trailing) {
                    HStack(spacing: 8) {
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
                                showTruth.toggle()
                            }
                        } label: {
                            Label(showTruth ? "Скрыть таблицу" : "Показать таблицу", systemImage: showTruth ? "sidebar.right" : "sidebar.right")
                                .labelStyle(.iconOnly)
                                .font(.headline)
                                .padding(10)
                                .background(Color.secondary.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .help("Показать/скрыть таблицу истинности")
                    }
                    .padding(.trailing, 8)
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .frame(maxWidth: .infinity, alignment: .top)
                .ignoresSafeArea(edges: .top)
                .zIndex(3)

            // Слой 3: Левая закреплённая боковая панель (не масштабируется)
            VStack {
                HStack {
                    VStack(spacing: 10) {
                        SideButton(title: "Input — вход", system: "dot.circle", tint: .green) {
                            vm.addNode(.input)
                        }
                        SideButton(title: "Output — выход", system: "circlebadge", tint: .mint) {
                            vm.addNode(.output)
                        }
                        Divider().frame(width: 28).overlay(Color.primary.opacity(0.2))

                        SideButton(title: "AND — конъюнкция", system: "aqi.medium", tint: .blue) {
                            vm.addNode(.and)
                        }
                        SideButton(title: "OR — дизъюнкция", system: "switch.2", tint: .purple) {
                            vm.addNode(.or)
                        }
                        SideButton(title: "XOR — исключающее ИЛИ", system: "xmark.circle", tint: .orange) {
                            vm.addNode(.xor)
                        }
                        SideButton(title: "NOT — отрицание", system: "arrow.2.squarepath", tint: .pink) {
                            vm.addNode(.not)
                        }
                        SideButton(title: "NAND — НЕ-И", system: "n.circle", tint: .teal) {
                            vm.addNode(.nand)
                        }
                        SideButton(title: "NOR — НЕ-ИЛИ", system: "o.circle", tint: .indigo) {
                            vm.addNode(.nor)
                        }

                        Spacer()
                    }
                    .padding(10)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 6)

                    Spacer()
                }
                .padding(.leading, 8)
                .padding(.top, 80) // опустить под верхнюю панель
                Spacer()
            }
            .ignoresSafeArea(edges: [.leading, .top])
            .zIndex(2)

            // Слой 4: Правая закреплённая панель таблицы истинности
            if showTruth {
                TruthTablePanel(headers: vm.truthHeaders, rows: vm.truthRows)
                    .frame(width: truthPanelWidth)
                    .padding(.top, 80)
                    .padding(.trailing, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .ignoresSafeArea(edges: [.top, .trailing])
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .zIndex(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Делает вью фокусируемым и старается держать фокус для горячих клавиш
        #if os(macOS)
        .focusable(true)
        .focused($isFocused)
        .onAppear { isFocused = true }
        #endif
        // Горячие клавиши для удаления/сброса выделения (macOS)
        #if os(macOS)
        .onExitCommand {
            clearAllSelections()
            isFocused = true
        }
        .onDeleteCommand {
            if !multiSelection.isEmpty {
                deleteSelectedNodes()
            } else {
                vm.deleteSelected()
            }
            isFocused = true
        }
        #endif
        .onTapGesture {
            // При любом клике пытаемся держать фокус у холста
            #if os(macOS)
            isFocused = true
            #endif
        }
    }

    // MARK: - Top overlay bar (fixed)

    private var topOverlayBar: some View {
        HStack(spacing: 10) {
            Button {
                vm.toggleConnectMode()
            } label: {
                Label("Соединение", systemImage: vm.modeConnect ? "link.circle.fill" : "link.circle")
                    .font(.headline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background((vm.modeConnect ? Color.cyan.opacity(0.28) : Color.cyan.opacity(0.16)))
                    .foregroundStyle(Color.cyan)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .help("Режим соединения: источник → приёмник")

            // Масштаб
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        zoom = max(0.2, (zoom * 10 - 1) / 10)
                    }
                } label: {
                    Label("\(Int(zoom * 100))%", systemImage: "minus.magnifyingglass")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.orange.opacity(0.18))
                        .foregroundStyle(.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .help("Уменьшить масштаб")

                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) {
                        zoom = 1.0
                    }
                } label: {
                    Image(systemName: "arrow.up.left.and.down.right.magnifyingglass")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.blue.opacity(0.18))
                        .foregroundStyle(.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .help("Сбросить масштаб до 100%")

                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        zoom = min(3.0, (zoom * 10 + 1) / 10)
                    }
                } label: {
                    Image(systemName: "plus.magnifyingglass")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.green.opacity(0.18))
                        .foregroundStyle(.green)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .help("Увеличить масштаб")
            }

            Spacer()

            if !multiSelection.isEmpty {
                Button(role: .destructive) {
                    deleteSelectedNodes()
                } label: {
                    Label("Удалить (\(multiSelection.count))", systemImage: "trash")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.red.opacity(0.16))
                        .foregroundStyle(Color.red)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .help("Удалить все выделенные узлы")
            } else if let sel = vm.selectedNodeID {
                Button(role: .destructive) {
                    vm.selectNode(sel)
                    vm.deleteSelected()
                } label: {
                    Label("Удалить", systemImage: "trash")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.red.opacity(0.16))
                        .foregroundStyle(Color.red)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .help("Удалить выбранный узел")
            } else if let _ = vm.selectedConnectionID {
                Button(role: .destructive) {
                    vm.deleteSelected()
                } label: {
                    Label("Удалить соединение", systemImage: "scissors")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.red.opacity(0.16))
                        .foregroundStyle(Color.red)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .help("Удалить выбранное соединение")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 12, x: 0, y: 8)
    }

    // MARK: - Canvas layer (scaled)

    private var canvasLayer: some View {
        ZStack {
            // Фон для жеста выделения
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    // Клик по пустому месту — снять выделения
                    clearAllSelections()
                    #if os(macOS)
                    isFocused = true
                    #endif
                }
                // Дадим рамке высокий приоритет, чтобы она выигрывала у жестов дочерних вью
                .highPriorityGesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { value in
                            if selectionRect == nil {
                                selectionStart = value.startLocation
                            }
                            let current = value.location
                            let x = min(selectionStart.x, current.x)
                            let y = min(selectionStart.y, current.y)
                            let w = abs(current.x - selectionStart.x)
                            let h = abs(current.y - selectionStart.y)
                            selectionRect = CGRect(x: x, y: y, width: w, height: h)
                            updateSelection()
                        }
                        .onEnded { _ in
                            selectionRect = nil
                            // При завершении рамки — снять выбор связи и одиночного узла
                            vm.selectConnection(nil)
                            vm.selectNode(nil)
                            #if os(macOS)
                            isFocused = true
                            #endif
                        }
                )

            // Провода под узлами
            ForEach(Array(vm.circuit.connections.values), id: \.id) { conn in
                if let src = vm.circuit.nodes[conn.sourceNodeID],
                   let dst = vm.circuit.nodes[conn.targetNodeID] {

                    let isSelected = vm.selectedConnectionID == conn.id

                    // Базовый цвет логики
                    let baseColor: Color = {
                        if let v = src.value {
                            return v ? .orange : .blue
                        } else {
                            return .gray.opacity(0.65)
                        }
                    }()
                    let color = isSelected ? .red : baseColor

                    // Построим путь провода (тот же, что в GlassWireView)
                    let from = src.outputAnchor
                    let to = dst.inputAnchor(slot: conn.targetSlotIndex)
                    let dx = to.x - from.x
                    let dy = to.y - from.y
                    let adx = abs(dx)
                    let ady = abs(dy)
                    let pull = max(40, min(160, adx * 0.6))
                    let verticalAdjust: CGFloat = ady < 6 ? 0 : dy
                    let c1 = CGPoint(x: from.x + (dx >= 0 ? pull : -pull), y: from.y + verticalAdjust * 0.15)
                    let c2 = CGPoint(x: to.x - (dx >= 0 ? pull : -pull), y: to.y - verticalAdjust * 0.15)

                    let path: Path = {
                        var p = Path()
                        p.move(to: from)
                        p.addCurve(to: to, control1: c1, control2: c2)
                        return p
                    }()

                    // Визуальный провод (не участвует в хит-тесте)
                    GlassWireView(
                        from: from,
                        to: to,
                        color: color,
                        lineWidth: isSelected ? 4.0 : 2.0,     // чуть толще выбранный
                        glowRadius: isSelected ? 10.0 : 5.0,   // сильнее свечение выбранного
                        flowSpeed: 72
                    )
                    .allowsHitTesting(false)
                    .zIndex(isSelected ? 1 : 0)

                    // Хит-зона поверх провода: прозрачный толстый штрих по тому же пути (сделали шире)
                    path
                        .stroke(style: StrokeStyle(lineWidth: 32, lineCap: .round, lineJoin: .round))
                        .foregroundColor(.clear)
                        .contentShape(path) // хит-тест по кривой
                        .allowsHitTesting(selectionRect == nil) // во время рамки не мешаем
                        .onTapGesture {
                            if vm.selectedConnectionID == conn.id {
                                vm.selectConnection(nil) // повторный клик — снять выделение
                            } else {
                                vm.selectConnection(conn.id)
                            }
                            #if os(macOS)
                            isFocused = true
                            #endif
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                vm.deleteConnection(conn.id)
                            } label: {
                                Label("Удалить соединение", systemImage: "scissors")
                            }
                            .help("Удалить выбранное соединение")
                        }
                        .zIndex((isSelected ? 1 : 0) + 0.5) // хит-зона поверх отрисовки
                }
            }

            // Узлы
            ForEach(Array(vm.circuit.nodes.values), id: \.id) { node in
                let inNum = node.type == .input ? inputNumber(for: node.id) : nil
                let fNum  = node.type == .output ? outputNumber(for: node.id) : nil

                NodeView(
                    node: node,
                    isSelected: multiSelection.contains(node.id) || vm.selectedNodeID == node.id || vm.pendingSourceID == node.id,
                    inputBadge: inNum ?? fNum,
                    onTap: {
                        // При клике по узлу снимаем выделение связи
                        vm.selectConnection(nil)

                        if vm.modeConnect {
                            vm.startOrCompleteConnection(tapNode: node.id)
                        } else {
                            // Одиночный клик — одиночное выделение
                            multiSelection.removeAll()
                            vm.selectNode(node.id)
                        }

                        #if os(macOS)
                        isFocused = true
                        #endif
                    },
                    onDoubleTap: {
                        if node.type == .input {
                            vm.toggleInputValue(node.id)
                        } else if node.type == .output {
                            vm.evaluate()
                        }
                    }
                )
                .allowsHitTesting(selectionRect == nil) // во время рамки узлы не перехватывают события
                .position(node.position)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            if draggingNodeID == nil {
                                draggingNodeID = node.id
                                startPosition = node.position
                            }
                            guard draggingNodeID == node.id else { return }
                            let newPos = CGPoint(
                                x: max(10, startPosition.x + value.translation.width),
                                y: max(10, startPosition.y + value.translation.height)
                            )
                            vm.moveNode(node.id, to: newPos)
                        }
                        .onEnded { _ in
                            draggingNodeID = nil
                            vm.evaluate()
                        }
                )
                .contextMenu {
                    if node.type == .input {
                        Button(node.isActive ? "Деактивировать INPUT" : "Активировать INPUT") {
                            vm.toggleInputActive(node.id)
                        }
                        .help("Включить/выключить вход")
                        Button("Переключить 0/1") {
                            vm.toggleInputValue(node.id)
                        }
                        .help("Изменить значение входа")
                    }
                    Divider()
                    Button("Начать соединение") {
                        if vm.pendingSourceID == nil {
                            vm.toggleConnectMode()
                            vm.startOrCompleteConnection(tapNode: node.id)
                        }
                    }
                    .help("Начать соединение от этого узла")
                }
                .overlay(alignment: .topLeading) {
                    if vm.pendingSourceID == node.id {
                        Circle()
                            .fill(Color.yellow.opacity(0.85))
                            .frame(width: 8, height: 8)
                            .offset(x: -10, y: -10)
                            .shadow(color: .yellow.opacity(0.7), radius: 6)
                    }
                }
            }

            // Рамка выделения
            if let rect = selectionRect {
                Rectangle()
                    .fill(Color.accentColor.opacity(0.08))
                    .overlay(
                        Rectangle()
                            .stroke(style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                            .foregroundStyle(Color.accentColor.opacity(0.9))
                    )
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                    .allowsHitTesting(false)
            }

            if vm.modeConnect {
                VStack {
                    Text("Режим соединения: кликните источник, затем приёмник.")
                        .font(.callout)
                        .padding(6)
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .shadow(radius: 6)
                    Spacer()
                }
                .padding()
            }
        }
        .scaleEffect(1.0) // контейнер без масштаба
    }
}

// MARK: - Truth table panel

private struct TruthTablePanel: View {
    let headers: [String]
    let rows: [[String]]

    var body: some View {
        VStack(spacing: 0) {
            // Заголовок панели
            HStack {
                Label("Таблица истинности", systemImage: "tablecells")
                    .font(.headline)
                Spacer()
                Button {
                    copyCSV()
                } label: {
                    Label("Копировать CSV", systemImage: "doc.on.doc")
                        .labelStyle(.iconOnly)
                }
                .help("Скопировать таблицу в буфер обмена (CSV)")
            }
            .padding(12)
            .background(.ultraThinMaterial)
            .overlay(
                Rectangle().fill(Color.white.opacity(0.25)).frame(height: 1),
                alignment: .bottom
            )

            // Таблица
            ScrollView([.vertical, .horizontal]) {
                VStack(alignment: .leading, spacing: 0) {
                    // Header row
                    HStack(spacing: 0) {
                        ForEach(headers.indices, id: \.self) { idx in
                            Text(headers[idx])
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.primary)
                                .padding(.vertical, 6)
                                .padding(.horizontal, 10)
                                .frame(minWidth: 44, alignment: .center)
                                .background(
                                    LinearGradient(colors: [Color.white.opacity(0.22), Color.accentColor.opacity(0.12)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                                )
                                .overlay(
                                    Rectangle().fill(Color.white.opacity(0.35)).frame(width: 1),
                                    alignment: .trailing
                                )
                        }
                    }
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .padding(.vertical, 6)

                    // Data rows
                    VStack(spacing: 0) {
                        ForEach(rows.indices, id: \.self) { r in
                            HStack(spacing: 0) {
                                ForEach(rows[r].indices, id: \.self) { c in
                                    let text = rows[r][c]
                                    let isBit = text == "0" || text == "1"
                                    let color: Color = {
                                        if !isBit { return .secondary }
                                        return text == "1" ? .orange : .blue
                                    }()

                                    Text(text)
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundStyle(isBit ? .white : .primary)
                                        .padding(.vertical, 5)
                                        .padding(.horizontal, 10)
                                        .frame(minWidth: 44, alignment: .center)
                                        .background(
                                            Group {
                                                if isBit {
                                                    color.opacity(0.75)
                                                } else {
                                                    Color.clear
                                                }
                                            }
                                        )
                                        .overlay(
                                            Rectangle().fill(Color.white.opacity(0.12)).frame(width: 1),
                                            alignment: .trailing
                                        )
                                }
                            }
                            .background(r.isMultiple(of: 2) ? Color.primary.opacity(0.04) : Color.clear)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.white.opacity(0.25), lineWidth: 1)
                    )
                }
                .padding(12)
            }

            Spacer(minLength: 0)
        }
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 12, x: 0, y: 8)
    }

    private func copyCSV() {
        let header = headers.joined(separator: ",")
        let body = rows.map { $0.joined(separator: ",") }.joined(separator: "\n")
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(header + "\n" + body, forType: .string)
        #else
        UIPasteboard.general.string = header + "\n" + body
        #endif
    }
}

// MARK: - Small UI helpers

private struct SideButton: View {
    let title: String
    let system: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 32, height: 32)
                .foregroundStyle(.white)
                .background(tint.gradient)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .shadow(color: tint.opacity(0.35), radius: 6, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .help(title)
    }
}

private extension CanvasView {
    // Применяем масштаб только к содержимому холста
    var scaledCanvasContent: some View {
        canvasLayer.scaleEffect(zoom, anchor: .topLeading)
    }
}

import Foundation
import CoreGraphics
import SwiftUI
import Combine

@MainActor
final class CanvasViewModel: ObservableObject {
    @Published var circuit = Circuit()
    @Published var modeConnect: Bool = false
    @Published var selectedNodeID: UUID? = nil
    @Published var pendingSourceID: UUID? = nil

    // Выделенная связь (для удаления по Delete/Backspace)
    @Published var selectedConnectionID: UUID? = nil

    // Кэш таблицы истинности, чтобы не считать её в body
    @Published private(set) var truthHeaders: [String] = ["INFO"]
    @Published private(set) var truthRows: [[String]] = [["Добавьте INPUT и OUTPUT."]]

    let nodeSize = CGSize(width: 120, height: 60)

    init() {
        recomputeTruthTable()
    }

    private func recomputeTruthTable() {
        let res = (try? circuit.truthTable(maxInputs: 10)) ?? (["INFO"], [["Ошибка при вычислении таблицы."]])
        truthHeaders = res.0
        truthRows = res.1
    }

    func addNode(_ type: GateType, at position: CGPoint? = nil) {
        let pos: CGPoint
        switch type {
        case .input:
            pos = position ?? CGPoint(x: 80, y: 80 + CGFloat(circuit.nodes.values.filter { $0.type == .input }.count) * 80)
        case .output:
            pos = position ?? CGPoint(x: 560, y: 80 + CGFloat(circuit.nodes.values.filter { $0.type == .output }.count) * 80)
        default:
            pos = position ?? CGPoint(x: 320, y: 80 + CGFloat(circuit.nodes.values.filter { $0.type != .input && $0.type != .output }.count) * 80)
        }

        var c = circuit
        var node = Node(type: type, position: pos, size: nodeSize)

        // Назначаем стабильный индекс для OUTPUT по порядку добавления
        if type == .output {
            let maxIndex = c.nodes.values
                .filter { $0.type == .output }
                .compactMap { $0.outputIndex }
                .max() ?? 0
            node.outputIndex = maxIndex + 1
        }

        c.addNode(node)
        circuit = c
        evaluate()
    }

    func toggleConnectMode() {
        modeConnect.toggle()
        if !modeConnect {
            pendingSourceID = nil
        }
    }

    func selectNode(_ id: UUID?) {
        selectedNodeID = id
        // Снятие выделения связи при выборе узла
        if id != nil {
            selectedConnectionID = nil
        }
    }

    func selectConnection(_ id: UUID?) {
        selectedConnectionID = id
        // Снять выделение узла при выборе связи
        if id != nil {
            selectedNodeID = nil
        }
    }

    func startOrCompleteConnection(tapNode id: UUID) {
        if pendingSourceID == nil {
            pendingSourceID = id
        } else {
            guard let source = pendingSourceID else { return }
            if source == id {
                pendingSourceID = nil
                modeConnect = false
                return
            }
            var c = circuit
            if c.addConnection(source: source, target: id) != nil {
                circuit = c
                evaluate()
            }
            pendingSourceID = nil
            modeConnect = false
        }
    }

    func moveNode(_ id: UUID, to position: CGPoint) {
        var c = circuit
        c.setNodePosition(id, to: position)
        circuit = c // триггер публикации без objectWillChange.send()
    }

    func toggleInputActive(_ id: UUID) {
        var c = circuit
        c.toggleInputActive(id)
        circuit = c
        evaluate()
    }

    func toggleInputValue(_ id: UUID) {
        var c = circuit
        c.toggleInputValue(id)
        circuit = c
        evaluate()
    }

    func deleteSelected() {
        if let conn = selectedConnectionID {
            deleteConnection(conn)
            selectedConnectionID = nil
            return
        }
        guard let id = selectedNodeID else { return }
        var c = circuit
        c.removeNode(id)
        circuit = c
        selectedNodeID = nil
        evaluate()
    }

    func reset() {
        circuit = Circuit()
        selectedNodeID = nil
        selectedConnectionID = nil
        pendingSourceID = nil
        modeConnect = false
        recomputeTruthTable()
    }

    func evaluate() {
        var c = circuit
        do {
            try c.evaluate()
        } catch {
            print("Ошибка схемы: \(error.localizedDescription)")
        }
        circuit = c
        recomputeTruthTable()
    }

    // MARK: - Helpers used by CanvasView

    // Возвращает стабильный номер F# из узла
    func outputNumber(for nodeID: UUID) -> Int? {
        circuit.nodes[nodeID]?.outputIndex
    }

    func deleteConnection(_ id: UUID) {
        var c = circuit
        c.removeConnection(id)
        circuit = c
        evaluate()
    }
}


import Foundation
import CoreGraphics

struct Node: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var type: GateType
    var position: CGPoint
    var size: CGSize = CGSize(width: 120, height: 60)

    // Для INPUT
    var isActive: Bool = false
    var inputValue: Bool = false

    // Вычисленное значение (Optional)
    var value: Bool? = nil

    // Стабильный порядковый номер для OUTPUT (F1, F2, ...). Nil для не-OUTPUT.
    var outputIndex: Int? = nil

    // Назначение входных слотов: slotIndex -> connectionID
    var inputSlots: [Int: UUID] = [:]

    // Центрированная геометрия (NodeView размещается по центру через .position)
    var leftX: CGFloat { position.x - size.width / 2 }
    var rightX: CGFloat { position.x + size.width / 2 }
    var topY: CGFloat { position.y - size.height / 2 }

    // Y-координаты входных слотов, равномерно по высоте
    var inputAnchorsY: [CGFloat] {
        guard type.inputCount > 0 else { return [] }
        let count = type.inputCount
        return (0..<count).map { idx in
            topY + size.height * CGFloat(idx + 1) / CGFloat(count + 1)
        }
    }

    // Привязка к центру порта: на 8pt внутрь от левого края
    func inputAnchor(slot: Int) -> CGPoint {
        let y = inputAnchorsY.indices.contains(slot) ? inputAnchorsY[slot] : position.y
        return CGPoint(x: leftX + 8, y: y)
    }

    // Привязка к центру выходного порта: на 8pt внутрь от правого края
    var outputAnchor: CGPoint {
        CGPoint(x: rightX - 8, y: position.y)
    }

    func canOutput() -> Bool { true }
    func hasInputCapacity() -> Bool { inputSlots.count < type.inputCount }
}

struct Connection: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var sourceNodeID: UUID
    var targetNodeID: UUID
    var targetSlotIndex: Int
}

struct Circuit: Codable {
    var nodes: [UUID: Node] = [:]
    var connections: [UUID: Connection] = [:]

    mutating func addNode(_ node: Node) {
        nodes[node.id] = node
    }

    mutating func removeNode(_ id: UUID) {
        // удалить все соединения, где участвует узел
        let related = connections.values
            .filter { $0.sourceNodeID == id || $0.targetNodeID == id }
            .map { $0.id }
        for cid in related {
            removeConnection(cid)
        }
        nodes.removeValue(forKey: id)
    }

    mutating func addConnection(source: UUID, target: UUID) -> UUID? {
        guard var targetNode = nodes[target], let _ = nodes[source] else { return nil }
        // Нельзя соединять узел сам с собой
        guard source != target else { return nil }
        // Запрет: один и тот же source не может быть подключён к нескольким входам одного и того же target
        if connections.values.contains(where: { $0.sourceNodeID == source && $0.targetNodeID == target }) {
            return nil
        }
        // найти свободный слот
        let slots = targetNode.type.inputCount
        guard slots > 0 else { return nil }
        var free: Int?
        for idx in 0..<slots {
            if targetNode.inputSlots[idx] == nil {
                free = idx
                break
            }
        }
        guard let slot = free else { return nil }
        let connection = Connection(sourceNodeID: source, targetNodeID: target, targetSlotIndex: slot)
        connections[connection.id] = connection
        targetNode.inputSlots[slot] = connection.id
        nodes[target] = targetNode
        return connection.id
    }

    mutating func removeConnection(_ id: UUID) {
        guard let conn = connections[id] else { return }
        if var target = nodes[conn.targetNodeID] {
            if target.inputSlots[conn.targetSlotIndex] == id {
                target.inputSlots.removeValue(forKey: conn.targetSlotIndex)
            }
            nodes[target.id] = target
        }
        connections.removeValue(forKey: id)
    }

    mutating func setNodePosition(_ id: UUID, to p: CGPoint) {
        guard var n = nodes[id] else { return }
        n.position = p
        nodes[id] = n
    }

    mutating func toggleInputActive(_ id: UUID) {
        guard var n = nodes[id], n.type == .input else { return }
        n.isActive.toggle()
        nodes[id] = n
    }

    mutating func toggleInputValue(_ id: UUID) {
        guard var n = nodes[id], n.type == .input else { return }
        n.isActive = true
        n.inputValue.toggle()
        nodes[id] = n
    }

    // Вычисление значений, поддержка overrides для активных INPUT
    mutating func evaluate(inputOverride: [UUID: Bool] = [:]) throws {
        var cache: [UUID: Bool?] = [:]
        var visiting = Set<UUID>()

        func compute(nodeID: UUID) throws -> Bool? {
            if let v = cache[nodeID] { return v }
            guard let node = nodes[nodeID] else { return nil }

            if node.type == .input {
                if !node.isActive {
                    cache[nodeID] = nil
                    return nil
                }
                let val = inputOverride[nodeID] ?? node.inputValue
                cache[nodeID] = val
                return val
            }

            if visiting.contains(nodeID) {
                throw NSError(domain: "Circuit", code: 1, userInfo: [NSLocalizedDescriptionKey: "Обнаружен цикл соединений."])
            }
            visiting.insert(nodeID)

            var inputs: [Bool] = []
            // собрать входы согласно слотам по порядку
            let required = node.type.inputCount
            for slot in 0..<required {
                guard let connID = node.inputSlots[slot], let conn = connections[connID] else {
                    visiting.remove(nodeID)
                    cache[nodeID] = nil
                    return nil
                }
                let src = conn.sourceNodeID
                let srcVal = try compute(nodeID: src)
                guard let s = srcVal else {
                    visiting.remove(nodeID)
                    cache[nodeID] = nil
                    return nil
                }
                inputs.append(s)
            }

            let result = node.type.evaluate(inputs)
            cache[nodeID] = result
            visiting.remove(nodeID)
            return result
        }

        // compute for all
        for id in nodes.keys {
            _ = try compute(nodeID: id)
        }

        // записать значения обратно в nodes
        for (id, var node) in nodes {
            node.value = cache[id] ?? nil
            nodes[id] = node
        }
    }

    // Генерация таблицы истинности. Возвращает заголовки и строки.
    mutating func truthTable(maxInputs: Int = 10) throws -> (headers: [String], rows: [[String]]) {
        let inputNodes = nodes.values.filter { $0.type == .input }
        // ВЫХОДЫ упорядочиваем по стабильному outputIndex
        let outputNodes = nodes.values
            .filter { $0.type == .output }
            .sorted { (a, b) in
                (a.outputIndex ?? Int.min) < (b.outputIndex ?? Int.min)
            }
        let activeInputs = inputNodes.filter { $0.isActive }

        guard !inputNodes.isEmpty, !outputNodes.isEmpty else {
            return (["INFO"], [["Добавьте INPUT и OUTPUT."]])
        }
        guard !activeInputs.isEmpty else {
            return (["INFO"], [["Активируйте хотя бы один INPUT."]])
        }
        guard inputNodes.count <= maxInputs else {
            return (["INFO"], [["Ограничение: максимум \(maxInputs) входов."]])
        }

        let inputHeaders = (0..<activeInputs.count).map { "IN\($0+1)" }
        let outputHeaders = outputNodes.compactMap { n in
            n.outputIndex.map { "F\($0)" }
        }
        let headers = inputHeaders + outputHeaders

        let total = 1 << activeInputs.count
        var rows: [[String]] = []
        for mask in 0..<total {
            var override: [UUID: Bool] = [:]
            for (idx, n) in activeInputs.enumerated() {
                let bit = (mask >> idx) & 1
                override[n.id] = (bit == 1)
            }
            try evaluate(inputOverride: override)
            var row: [String] = []
            for n in activeInputs {
                row.append(override[n.id]! ? "1" : "0")
            }
            for out in outputNodes {
                let v = nodes[out.id]?.value
                row.append(v == nil ? "-" : (v! ? "1" : "0"))
            }
            rows.append(row)
        }
        return (headers, rows)
    }
}


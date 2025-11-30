import Foundation

enum GateType: String, CaseIterable, Identifiable, Codable {
    case input = "INPUT"
    case output = "OUTPUT"
    case and = "AND"
    case or = "OR"
    case xor = "XOR"
    case not = "NOT"
    case nand = "NAND"
    case nor = "NOR"

    var id: String { rawValue }

    var inputCount: Int {
        switch self {
        case .input: return 0
        case .output: return 1
        case .not: return 1
        case .and, .or, .xor, .nand, .nor: return 2
        }
    }

    func evaluate(_ inputs: [Bool]) -> Bool? {
        // Вернём nil, если входов недостаточно
        guard inputs.count >= inputCount else { return nil }
        switch self {
        case .input:
            return nil
        case .output:
            return inputs.first
        case .and:
            return inputs.allSatisfy { $0 }
        case .or:
            return inputs.contains(true)
        case .xor:
            return inputs.reduce(false) { $0 != $1 }
        case .not:
            return !inputs[0]
        case .nand:
            return !(inputs.allSatisfy { $0 })
        case .nor:
            return !(inputs.contains(true))
        }
    }
}

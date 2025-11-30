import SwiftUI

struct TruthTableView: View {
    let headers: [String]
    let rows: [[String]]

    var body: some View {
        if headers == ["INFO"] {
            List(rows, id: \.self) { row in
                Text(row.first ?? "")
            }
        } else {
            // Используем Grid для компактности
            ScrollView([.vertical, .horizontal]) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        ForEach(headers, id: \.self) { h in
                            Text(h)
                                .font(.headline)
                                .frame(width: 60, alignment: .center)
                                .padding(6)
                                .background(Color.gray.opacity(0.15))
                                .border(Color.gray.opacity(0.3))
                        }
                    }
                    ForEach(rows.indices, id: \.self) { r in
                        HStack(spacing: 0) {
                            ForEach(rows[r].indices, id: \.self) { c in
                                Text(rows[r][c])
                                    .frame(width: 60, alignment: .center)
                                    .padding(6)
                                    .border(Color.gray.opacity(0.2))
                            }
                        }
                    }
                }
            }
        }
    }
}

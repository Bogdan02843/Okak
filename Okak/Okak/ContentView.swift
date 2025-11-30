//
//  ContentView.swift
//  Okak
//
//  Created by Богдан Шевченко on 30.11.2025.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var vm = CanvasViewModel()
    @State private var zoom: CGFloat = 0.9

    var body: some View {
        NavigationSplitView {
            // Sidebar
            sidebar
                .navigationTitle("Инструменты")
        } detail: {
            VStack(spacing: 0) {

                Divider()

                // Холст с красивым фоном и зумом
                ZStack {
                    canvasBackground
                    ScrollView([.horizontal, .vertical]) {
                        CanvasView(vm: vm)
                            .scaleEffect(zoom, anchor: .topLeading)
                            .frame(minWidth: 1600, minHeight: 1200, alignment: .topLeading)
                            .padding(40)
                    }
                }
                .background(.regularMaterial)

                Divider()
                // Удалено: нижняя таблица истинности (truthTableSection)
            }
            .toolbar {
                mainToolbar
            }
        }
    }

    private var sidebar: some View {
        List {
            Section("Добавить блок") {
                ForEach([GateType.input, .and, .or, .xor, .not, .nand, .nor, .output], id: \.self) { type in
                    Button {
                        vm.addNode(type)
                    } label: {
                        Label(type.rawValue, systemImage: icon(for: type))
                    }
                }
            }

            Section("Режимы") {
                Toggle(isOn: Binding(get: { vm.modeConnect }, set: { _ in vm.toggleConnectMode() })) {
                    Label("Соединить блоки", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                }
            }

            Section("Управление") {
                Button(role: .destructive) {
                    vm.deleteSelected()
                } label: {
                    Label("Удалить выбранные", systemImage: "trash")
                }
                Button {
                    vm.reset()
                } label: {
                    Label("Сбросить схему", systemImage: "arrow.counterclockwise")
                }
            }

            Section("Подсказки") {
                Text("• Перетаскивайте блоки мышью.")
                Text("• Двойной клик по INPUT — переключить 0/1 и активировать.")
                Text("• Режим «Соединить»: кликните источник, затем приёмник.")
            }
            .font(.footnote)
            .foregroundColor(.secondary)
        }
        .listStyle(.sidebar)
    }

    private var canvasBackground: some View {
        ZStack {
            LinearGradient(colors: [Color(nsColor: .underPageBackgroundColor), Color.black.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing)
            GridPattern()
                .stroke(Color.secondary.opacity(0.15), lineWidth: 0.5)
                .ignoresSafeArea()
        }
    }

    @ToolbarContentBuilder
    private var mainToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .automatic) {
            Menu {
                ForEach([GateType.input, .and, .or, .xor, .not, .nand, .nor, .output], id: \.self) { type in
                    Button {
                        vm.addNode(type)
                    } label: {
                        Label(type.rawValue, systemImage: icon(for: type))
                    }
                }
            } label: {
                Label("Добавить блок", systemImage: "plus.circle")
            }

            Button {
                vm.toggleConnectMode()
            } label: {
                Image(systemName: vm.modeConnect ? "bolt.badge.a" : "bolt")
            }

            Button {
                vm.deleteSelected()
            } label: {
                Image(systemName: "trash")
            }

            Button {
                vm.reset()
            } label: {
                Image(systemName: "arrow.counterclockwise")
            }
        }
    }

    private func icon(for type: GateType) -> String {
        switch type {
        case .input: return "power"
        case .output: return "dot.radiowaves.left.and.right"
        case .and: return "aqi.medium"
        case .or: return "switch.2"
        case .xor: return "square.stack.3d.down.right"
        case .not: return "arrow.2.squarepath"
        case .nand: return "aqi.low"
        case .nor: return "aqi.high"
        }
    }
}

#Preview {
    ContentView()
}

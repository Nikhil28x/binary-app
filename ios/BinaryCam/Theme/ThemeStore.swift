import SwiftUI

@MainActor
final class ThemeStore: ObservableObject {
    @AppStorage("binarycam.theme") private var storedID: String = Theme.matrix.id
    @Published var current: Theme = .matrix

    init() {
        if let match = Theme.all.first(where: { $0.id == storedID }) {
            current = match
        }
    }

    func select(_ theme: Theme) {
        current = theme
        storedID = theme.id
    }

    func cycle() {
        let idx = Theme.all.firstIndex(where: { $0.id == current.id }) ?? 0
        let next = Theme.all[(idx + 1) % Theme.all.count]
        select(next)
    }
}

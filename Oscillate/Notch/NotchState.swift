import SwiftUI

/// What the island is currently showing.
@MainActor
final class NotchState: ObservableObject {
    enum Mode: Equatable {
        case collapsed
        case expanded
    }

    @Published var mode: Mode = .collapsed
    @Published private(set) var geometry: NotchGeometry

    init(geometry: NotchGeometry) {
        self.geometry = geometry
    }

    func update(geometry: NotchGeometry) {
        self.geometry = geometry
    }

    var isExpanded: Bool { mode == .expanded }
}

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Drop files here to park them, drag them out again, or send the lot by AirDrop.
struct ShelfPane: View {
    @ObservedObject var shelf = FileShelf.shared
    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 8) {
            if shelf.items.isEmpty { empty } else { files }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    isTargeted ? Color.accentColor : Color.white.opacity(0.12),
                    style: StrokeStyle(lineWidth: isTargeted ? 2 : 1,
                                       dash: shelf.items.isEmpty ? [5, 4] : [])
                )
        )
        .dropDestination(for: URL.self) { urls, _ in
            shelf.add(urls: urls) > 0
        } isTargeted: { isTargeted = $0 }
    }

    private var empty: some View {
        VStack(spacing: 5) {
            Image(systemName: "tray.and.arrow.down")
                .font(.system(size: 18))
                .foregroundStyle(.white.opacity(0.4))
            Text("Drop files here")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.45))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var files: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(shelf.items) { item in fileTile(item) }
                }
                .padding(.horizontal, 10)
                .padding(.top, 8)
            }

            HStack(spacing: 8) {
                Text("\(shelf.items.count) file\(shelf.items.count == 1 ? "" : "s")")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.45))
                Spacer()
                smallButton("AirDrop", symbol: "shareplay") {
                    if let view = NSApp.windows.compactMap({ $0.contentView }).first {
                        shelf.airDrop(relativeTo: view)
                    }
                }
                smallButton("Clear", symbol: "xmark") { shelf.clear() }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 7)
        }
    }

    private func fileTile(_ item: FileShelf.Item) -> some View {
        VStack(spacing: 3) {
            Image(nsImage: item.icon)
                .resizable()
                .frame(width: 30, height: 30)
            Text(item.name)
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
                .frame(width: 58)
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 7).fill(.white.opacity(0.06)))
        // Dragging off the shelf hands over the original file, not a copy.
        .draggable(item.url)
        .contextMenu {
            Button("Reveal in Finder") { shelf.revealInFinder(item) }
            Button("Remove") { shelf.remove(item) }
        }
    }

    private func smallButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 9))
                Text(title).font(.system(size: 10))
            }
            .foregroundStyle(.white.opacity(0.75))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(.white.opacity(0.1)))
        }
        .buttonStyle(.plain)
    }
}

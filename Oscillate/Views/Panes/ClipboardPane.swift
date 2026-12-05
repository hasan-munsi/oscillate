import SwiftUI

/// Recent clipboard entries. Click one to put it back on the pasteboard.
struct ClipboardPane: View {
    @ObservedObject var history = ClipboardHistory.shared
    @State private var copiedID: UUID?

    var body: some View {
        if history.entries.isEmpty {
            VStack(spacing: 5) {
                Image(systemName: "doc.on.clipboard")
                    .font(.system(size: 18))
                    .foregroundStyle(.white.opacity(0.35))
                Text("Nothing copied yet")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.45))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 3) {
                        ForEach(history.entries) { entry in row(entry) }
                    }
                }
                HStack {
                    Text("Held in memory only — cleared when Oscillate quits")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.3))
                    Spacer()
                    Button("Clear") { history.clear() }
                        .buttonStyle(.plain)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.top, 5)
            }
        }
    }

    private func row(_ entry: ClipboardHistory.Entry) -> some View {
        Button {
            history.copy(entry)
            copiedID = entry.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                if copiedID == entry.id { copiedID = nil }
            }
        } label: {
            HStack(spacing: 7) {
                Text(entry.preview)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                Spacer(minLength: 4)
                if copiedID == entry.id {
                    Text("Copied")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.green)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.05)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { Button("Remove") { history.remove(entry) } }
    }
}

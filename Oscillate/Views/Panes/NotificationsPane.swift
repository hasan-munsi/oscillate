import SwiftUI

/// Recent notifications, read from the Notification Center store.
///
/// The pane is explicit about the cost: this is the only feature that needs Full Disk
/// Access, and it reads an undocumented database that an OS update may change.
struct NotificationsPane: View {
    @ObservedObject var feed = NotificationFeed.shared

    var body: some View {
        switch feed.availability {
        case .notEnabled:
            prompt(
                title: "Show notifications in the island",
                detail: "macOS has no API for reading other apps' notifications, so this reads "
                      + "the Notification Center database directly. That needs Full Disk Access.",
                action: "Turn On"
            ) { feed.setEnabled(true); feed.start() }

        case .needsFullDiskAccess:
            prompt(
                title: "Full Disk Access required",
                detail: "Add Oscillate under Privacy & Security › Full Disk Access, then quit "
                      + "and reopen it.",
                action: "Open Settings"
            ) { feed.openFullDiskAccessSettings() }

        case .unsupportedStore(let reason):
            VStack(spacing: 5) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 16))
                    .foregroundStyle(.orange.opacity(0.8))
                Text("Notifications unavailable")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                Text(reason)
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.45))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 16)

        case .ready:
            list
        }
    }

    private var list: some View {
        Group {
            if feed.items.isEmpty {
                VStack(spacing: 5) {
                    Image(systemName: "bell.slash")
                        .font(.system(size: 18))
                        .foregroundStyle(.white.opacity(0.35))
                    Text("No recent notifications")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 3) {
                        ForEach(feed.items) { item in
                            HStack(spacing: 8) {
                                if let icon = item.icon {
                                    Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                                }
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.9))
                                        .lineLimit(1)
                                    if let body = item.body, !body.isEmpty {
                                        Text(body)
                                            .font(.system(size: 9))
                                            .foregroundStyle(.white.opacity(0.5))
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.05)))
                        }
                    }
                }
            }
        }
    }

    private func prompt(title: String, detail: String, action: String,
                        perform: @escaping () -> Void) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
            Text(detail)
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action, action: perform).controlSize(.small).padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 18)
    }
}

import SwiftUI

/// What's coming up. Calendar access is asked for here, not at launch.
struct CalendarPane: View {
    @ObservedObject var feed = CalendarFeed.shared

    var body: some View {
        content
            // The user may have granted access in System Settings since we last looked.
            .onAppear { feed.refreshAccess() }
    }

    @ViewBuilder
    private var content: some View {
        switch feed.access {
        case .notRequested:
            prompt(
                message: "Show your next few events here",
                detail: "Your calendar is read on this Mac and never leaves it.",
                action: "Allow Calendar Access"
            ) { feed.requestAccess() }
        case .denied:
            prompt(
                message: "Calendar access was declined.",
                detail: "Enable it in System Settings › Privacy & Security › Calendars.",
                action: "Open Settings"
            ) {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                    NSWorkspace.shared.open(url)
                }
            }
        case .granted:
            events
        }
    }

    private var events: some View {
        Group {
            if feed.items.isEmpty {
                VStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .font(.system(size: 18))
                        .foregroundStyle(.white.opacity(0.35))
                    Text("Nothing in the next 18 hours")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 3) {
                        ForEach(feed.items) { item in
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(item.isNow ? Color.green : Color.white.opacity(0.3))
                                    .frame(width: 3, height: 22)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.system(size: 11, weight: item.isNow ? .semibold : .regular))
                                        .foregroundStyle(.white.opacity(0.9))
                                        .lineLimit(1)
                                    Text(item.isNow ? "Now" : item.timeDescription)
                                        .font(.system(size: 9))
                                        .foregroundStyle(.white.opacity(0.5))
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

    private func prompt(message: String, detail: String, action: String,
                        perform: @escaping () -> Void) -> some View {
        VStack(spacing: 7) {
            Text(message)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
            Text(detail)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.5))
                .multilineTextAlignment(.center)
            Button(action, action: perform)
                .controlSize(.small)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 20)
    }
}

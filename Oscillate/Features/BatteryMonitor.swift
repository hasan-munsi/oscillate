import Combine
import Foundation
import IOKit.ps

/// Charge level and power state, read from IOKit's power sources.
@MainActor
final class BatteryMonitor: ObservableObject {
    static let shared = BatteryMonitor()

    struct State: Equatable {
        var percentage: Int
        var isCharging: Bool
        var isPluggedIn: Bool
        /// Minutes remaining, when the system is confident enough to report it.
        var minutesRemaining: Int?

        var symbolName: String {
            if isCharging { return "battery.100percent.bolt" }
            switch percentage {
            case ..<15: return "battery.0percent"
            case ..<40: return "battery.25percent"
            case ..<65: return "battery.50percent"
            case ..<90: return "battery.75percent"
            default: return "battery.100percent"
            }
        }

        var timeDescription: String? {
            guard let minutesRemaining, minutesRemaining > 0 else { return nil }
            let hours = minutesRemaining / 60
            let minutes = minutesRemaining % 60
            let suffix = isCharging ? "until full" : "left"
            return hours > 0 ? "\(hours)h \(minutes)m \(suffix)" : "\(minutes)m \(suffix)"
        }
    }

    @Published private(set) var state: State?

    private var timer: Timer?

    private init() {}

    func start() {
        refresh()
        // Charge moves slowly; a 30s poll is plenty and costs nothing measurable.
        let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func refresh() {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef]
        else {
            state = nil
            return
        }

        for source in sources {
            guard let info = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue()
                    as? [String: Any] else { continue }
            guard let current = info[kIOPSCurrentCapacityKey] as? Int,
                  let max = info[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }

            let isCharging = info[kIOPSIsChargingKey] as? Bool ?? false
            let powerSource = info[kIOPSPowerSourceStateKey] as? String
            let plugged = powerSource == (kIOPSACPowerValue as String)

            // IOKit reports -1 while it is still working the estimate out.
            let rawMinutes = isCharging
                ? info[kIOPSTimeToFullChargeKey] as? Int
                : info[kIOPSTimeToEmptyKey] as? Int
            let minutes = (rawMinutes ?? -1) > 0 ? rawMinutes : nil

            state = State(
                percentage: Int((Double(current) / Double(max) * 100).rounded()),
                isCharging: isCharging,
                isPluggedIn: plugged,
                minutesRemaining: minutes
            )
            return
        }
        state = nil
    }
}

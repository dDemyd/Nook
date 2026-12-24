import IOKit.ps
import NookCore

/// Чтение встроенной батареи через IOKit.
enum PowerSource {
    /// `nil`, если встроенной батареи нет.
    static func read() -> BatteryReading? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }

        return sources.lazy
            .compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
            .first { $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType }
            .flatMap(BatteryReading.init(description:))
    }
}

private extension BatteryReading {
    init?(description: [String: Any]) {
        guard let current = description[kIOPSCurrentCapacityKey] as? Int,
              let max = description[kIOPSMaxCapacityKey] as? Int, max > 0
        else { return nil }

        let isCharging = description[kIOPSIsChargingKey] as? Bool ?? false
        let minutes = description[isCharging ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey] as? Int
        self.init(
            level: Int((Double(current) / Double(max) * 100).rounded()),
            isPluggedIn: description[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue,
            isCharging: isCharging,
            // Пока система считает время, она отдаёт -1.
            minutesRemaining: minutes.flatMap { $0 > 0 ? $0 : nil }
        )
    }
}

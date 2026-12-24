import Testing
@testable import NookCore

struct BatteryAlertsTests {
    private func alerts(_ readings: (level: Int, isPluggedIn: Bool)...) -> [BatteryAlert?] {
        var alerts = BatteryAlerts()
        return readings.map {
            alerts.update(with: BatteryReading(
                level: $0.level, isPluggedIn: $0.isPluggedIn, isCharging: $0.isPluggedIn
            ))
        }
    }

    @Test func eachThresholdWarnsOnce() {
        #expect(alerts((21, false), (20, false), (19, false), (11, false), (10, false), (9, false))
            == [nil, .low, nil, nil, .low, nil])
    }

    @Test func chargingResetsWarnings() {
        #expect(alerts((20, false), (20, true), (21, true), (20, false)) == [.low, .pluggedIn, nil, .low])
    }

    @Test func jumpBelowBothThresholdsWarnsOnce() {
        #expect(alerts((30, false), (8, false), (7, false)) == [nil, .low, nil])
    }

    @Test func pluggingInIsReportedOnce() {
        #expect(alerts((50, false), (50, true), (51, true), (51, false), (51, true))
            == [nil, .pluggedIn, nil, nil, .pluggedIn])
    }

    @Test func launchWhilePluggedInIsSilent() {
        #expect(alerts((50, true)) == [nil])
    }

    @Test func launchWithLowBatteryWarns() {
        #expect(alerts((15, false)) == [.low])
    }
}

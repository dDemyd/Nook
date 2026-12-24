import Testing
@testable import NookCore

@Test func storedModuleIDsStayStable() {
    #expect(ModuleID.allCases.map(\.rawValue) == [
        "nowPlaying", "timer", "battery", "shelf", "calendar", "systemIndicators",
    ])
}

/// Модули островка. `rawValue` хранится в настройках, поэтому менять его нельзя.
public enum ModuleID: String, CaseIterable, Sendable {
    case nowPlaying
    case timer
    case battery
    case shelf
    case calendar
    case systemIndicators
}

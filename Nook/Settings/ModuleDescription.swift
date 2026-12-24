import NookCore

extension ModuleID {
    var title: String {
        switch self {
        case .nowPlaying: "Сейчас играет"
        case .timer: "Таймер и секундомер"
        case .battery: "Батарея"
        case .shelf: "Файловая полка"
        case .calendar: "Календарь"
        case .systemIndicators: "Системные индикаторы"
        }
    }

    var summary: String {
        switch self {
        case .nowPlaying: "Обложка, название и управление музыкой"
        case .timer: "Обратный отсчёт и замер времени"
        case .battery: "Зарядка и предупреждение о низком заряде"
        case .shelf: "Временное место для файлов"
        case .calendar: "Ближайшие события на сегодня"
        case .systemIndicators: "Громкость, яркость, наушники, микрофон и камера"
        }
    }

    var symbol: String {
        switch self {
        case .nowPlaying: "music.note"
        case .timer: "timer"
        case .battery: "battery.75percent"
        case .shelf: "tray"
        case .calendar: "calendar"
        case .systemIndicators: "speaker.wave.2"
        }
    }
}

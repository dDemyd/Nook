import SwiftUI

/// Обновляется раз в секунду ровно тогда, когда сменяется цифра.
struct SecondsTimeline<Content: View>: View {
    private let start: Date
    private let content: (Date) -> Content

    init(alignedTo date: Date, @ViewBuilder content: @escaping (Date) -> Content) {
        let offset = date.timeIntervalSinceNow
        start = date.addingTimeInterval(-offset.rounded(.up))
        self.content = content
    }

    var body: some View {
        TimelineView(.periodic(from: start, by: 1)) { context in
            content(context.date)
        }
    }
}

struct RoundButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 22
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .bold))
                .frame(width: size, height: size)
                .background(.white.opacity(0.15), in: .circle)
                .contentShape(.circle)
        }
        .accessibilityLabel(label)
    }
}

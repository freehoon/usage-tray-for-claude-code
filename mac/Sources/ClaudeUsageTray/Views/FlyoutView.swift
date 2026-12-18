import SwiftUI

/// The panel that drops down from the menu bar icon: card + divider + footer (design §10.5).
struct FlyoutView: View {
    @ObservedObject var viewModel: MainViewModel
    var onOpenMain: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            UsageCardView(model: viewModel.card)

            Rectangle().fill(Theme.panelBorder).frame(height: 1)

            HStack(spacing: 2) {
                Text(viewModel.card.lastUpdatedText)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.subtle)
                Spacer()
                IconButton(symbol: "arrow.clockwise", help: "지금 새로고침", action: viewModel.refresh)
                    .disabled(viewModel.isRefreshing)
                    .opacity(viewModel.isRefreshing ? 0.4 : 1)
                IconButton(symbol: "macwindow", help: "사용량 창 열기", action: onOpenMain)
            }
            .padding(EdgeInsets(top: 4, leading: 16, bottom: 5, trailing: 8))
        }
        .frame(width: Theme.cardWidth)
        .background(Theme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.panelBorder, lineWidth: 1))
    }
}

struct IconButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    // An observable object instead of @State: the @State macro plug-in ships only with Xcode,
    // and this package must build with the Command Line Tools alone (ADR-009).
    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.text)
                .frame(width: 26, height: 24)
                .background(RoundedRectangle(cornerRadius: 4).fill(hover.isOver ? Theme.hover : Color.clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.isOver = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

final class HoverState: ObservableObject {
    @Published var isOver = false
}

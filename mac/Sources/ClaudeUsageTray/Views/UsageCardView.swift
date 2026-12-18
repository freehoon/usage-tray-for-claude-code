import SwiftUI

/// The USAGE card. Layout kept equal to harness/reference/panel-golden.png
/// (docs/02-design.md §5.1): heights are pinned so the bars land on the same rows as the reference.
struct UsageCardView: View {
    let model: UsageCardModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("USAGE")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.title)
                .frame(height: 20)

            if !model.rows.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(model.rows) { row in
                        LimitRowView(row: row)
                    }
                }
                .padding(.top, 11)
                .padding(.bottom, 15)
            } else {
                Color.clear.frame(height: 9)
            }

            if let message = model.statusMessage {
                Text(message)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.warning)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 13)
            }
        }
        .padding(EdgeInsets(top: 13, leading: 16, bottom: 0, trailing: 16))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct LimitRowView: View {
    let row: LimitRow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(row.label)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 8)
                Text(row.percentText)
                    .lineLimit(1)
                    .fixedSize()
            }
            .font(.system(size: 14))
            .foregroundColor(Theme.text)
            .frame(height: 20)

            UsageBar(value: row.barValue, isCritical: row.isCritical)
                .padding(.top, 7)
                .padding(.bottom, 5)

            if !row.resetText.isEmpty {
                Text(row.resetText)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.subtle)
                    .frame(height: 17)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.label) \(row.percentText). \(row.resetText)")
    }
}

/// 7 pt track with a rounded fill; red when critical or at 100%.
private struct UsageBar: View {
    let value: Double
    let isCritical: Bool

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                if value > 0 {
                    Capsule()
                        .fill(isCritical ? Theme.danger : Theme.accent)
                        .frame(width: max(7, geometry.size.width * value / 100))
                }
            }
        }
        .frame(height: 7)
    }
}

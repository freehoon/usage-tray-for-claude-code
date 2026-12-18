import SwiftUI

/// The main window ("확인창", FR-08): account, usage and settings.
struct MainView: View {
    @ObservedObject var viewModel: MainViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            section { account }
                .padding(.top, 16)

            UsageCardView(model: viewModel.card)
                .background(Theme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.panelBorder, lineWidth: 1))
                .padding(.top, 12)

            section { settings }
                .padding(.top, 12)

            footer
        }
        .padding(EdgeInsets(top: 16, leading: 20, bottom: 16, trailing: 20))
        .frame(width: Theme.mainWindowWidth)
        .background(Theme.window)
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Claude Usage")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(Color(hex: 0xEDEDED))
                Text("Claude Code 사용량 모니터")
                    .font(.system(size: 12))
                    .foregroundColor(Color(hex: 0x8A8A8A))
            }
            Spacer()
            Button(action: viewModel.refresh) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .medium))
                    Text("새로고침").font(.system(size: 12.5))
                }
                .foregroundColor(Theme.text)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: 0x222222)))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.controlBorder, lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isRefreshing)
            .opacity(viewModel.isRefreshing ? 0.5 : 1)
            .help("지금 새로고침 (⌘R)")
        }
    }

    private var account: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionTitle("ACCOUNT")
                Spacer()
                Text(viewModel.loginStatusText)
                    .font(.system(size: 11.5))
                    .foregroundColor(viewModel.isLoggedIn ? Theme.ok : Theme.warning)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(viewModel.isLoggedIn ? Color(hex: 0x16301E) : Color(hex: 0x3A2A1A)))
            }
            VStack(alignment: .leading, spacing: 6) {
                field("이름", viewModel.accountName)
                field("이메일", viewModel.accountEmail)
                field("조직", viewModel.accountOrg)
                field("플랜", viewModel.accountPlan)
            }
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("SETTINGS")

            toggleRow(title: "로그인 시 자동 실행",
                      detail: "Mac에 로그인하면 메뉴 막대에서 조용히 시작합니다",
                      isOn: viewModel.autoStartEnabled) { viewModel.setAutoStart(!viewModel.autoStartEnabled) }
                .padding(.top, 12)

            toggleRow(title: "메뉴 막대에 퍼센트 표시",
                      detail: "아이콘 옆에 5시간 사용률을 숫자로 보여 줍니다",
                      isOn: viewModel.showPercentInMenuBar) { viewModel.setShowPercentInMenuBar(!viewModel.showPercentInMenuBar) }
                .padding(.top, 12)

            Text("새로고침 간격")
                .font(.system(size: 13))
                .foregroundColor(Theme.text)
                .padding(.top, 14)
                .padding(.bottom, 8)

            HStack(spacing: 6) {
                ForEach(AppSettings.allowedIntervals, id: \.self) { minutes in
                    SegmentButton(title: "\(minutes)분", isSelected: viewModel.refreshIntervalMinutes == minutes) {
                        viewModel.setRefreshInterval(minutes)
                    }
                }
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(viewModel.lastCheckedText) · \(viewModel.versionText)")
                    .font(.system(size: 12))
                    .foregroundColor(Color(hex: 0x7A7A7A))
                Spacer()
                Button(action: viewModel.openWeb) {
                    Text("웹에서 사용량 보기")
                        .font(.system(size: 12))
                        .foregroundColor(Color(hex: 0x4DA3EE))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Text("창을 닫아도 메뉴 막대에서 계속 실행됩니다. 메뉴 막대 아이콘을 클릭하면 사용량 패널이 열립니다.")
                .font(.system(size: 11.5))
                .foregroundColor(Color(hex: 0x666666))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 2)
        .padding(.top, 12)
    }

    private func section<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.panelBorder, lineWidth: 1))
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(Theme.title)
    }

    private func field(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(label)
                .font(.system(size: 12.5))
                .foregroundColor(Theme.subtle)
                .frame(width: 64, alignment: .leading)
            Text(value)
                .font(.system(size: 13))
                .foregroundColor(Theme.text)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
    }

    private func toggleRow(title: String, detail: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.text)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundColor(Color(hex: 0x8A8A8A))
            }
            Spacer()
            SwitchToggle(isOn: isOn, label: title, action: action)
        }
    }
}

/// Drawn switch (no AppKit control), so it also renders in --snapshot.
private struct SwitchToggle: View {
    let isOn: Bool
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? Theme.accent : Color.clear)
                Capsule().strokeBorder(isOn ? Theme.accent : Color(hex: 0x9A9A9A), lineWidth: 1)
                Circle()
                    .fill(isOn ? Color.white : Theme.text)
                    .frame(width: 12, height: 12)
                    .padding(.horizontal, 4)
            }
            .frame(width: 40, height: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "켬" : "끔")
    }
}

private struct SegmentButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundColor(isSelected ? .white : Theme.text)
                .frame(minWidth: 44)
                .padding(.horizontal, 4)
                .frame(height: 26)
                .background(RoundedRectangle(cornerRadius: 5).fill(isSelected ? Theme.accent : Color(hex: 0x222222)))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(isSelected ? Theme.accent : Theme.controlBorder, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("새로고침 간격 \(title)")
        .accessibilityValue(isSelected ? "선택됨" : "")
    }
}

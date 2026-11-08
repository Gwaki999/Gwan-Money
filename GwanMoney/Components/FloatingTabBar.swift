import SwiftUI

struct FloatingTabBar: View {
    @Binding var selection: AppTab
    var onAdd: () -> Void

    private struct Item { let tab: AppTab; let title: String; let icon: String }
    private let left = [Item(tab: .home, title: "Home", icon: "house"), Item(tab: .stats, title: "Stats", icon: "chart.bar")]
    private let right = [Item(tab: .goals, title: "Goals", icon: "target"), Item(tab: .habits, title: "Habits", icon: "flame")]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(left, id: \.tab) { tabButton($0) }
            Button(action: { Haptics.light(); onAdd() }) {
                Image(systemName: "plus")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(GM.onAccent)
                    .frame(width: 54, height: 54)
                    .background(Circle().fill(LinearGradient(colors: [GM.incomeLight, GM.incomeButtonEnd], startPoint: .top, endPoint: .bottom)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: GM.income.opacity(0.55), radius: 16, y: 4)
            }
            .buttonStyle(.plain)
            .frame(width: 76)
            .accessibilityLabel("Add sale or expense")
            ForEach(right, id: \.tab) { tabButton($0) }
        }
        .padding(.horizontal, 6)
        .frame(height: 68)
        .background {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(.thinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(LinearGradient(colors: [.white.opacity(0.12), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom)))
        }
        .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 24, y: 10)
        .padding(.horizontal, 20)
        .padding(.bottom, 22)
    }

    private func tabButton(_ item: Item) -> some View {
        let on = selection == item.tab
        return Button {
            guard !on else { return }
            Haptics.light()
            selection = item.tab
        } label: {
            VStack(spacing: 4) {
                Image(systemName: item.icon).font(.system(size: 21, weight: .semibold))
                Text(item.title).font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(on ? GM.income : GM.textTertiary)
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
            .animation(.easeInOut(duration: 0.2), value: on)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

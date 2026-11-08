import SwiftUI
import SwiftData

@MainActor
struct PreviewHost<Content: View>: View {
    private let env: AppEnvironment
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        let e = AppEnvironment(demo: true)
        self.env = e
        self.content = content()
    }

    var body: some View {
        content
            .environment(env.settings)
            .environment(env.transactions)
            .environment(env.goals)
            .environment(env.habits)
            .environment(env.router)
            .environment(env.lock)
            .environment(env)
            .modelContainer(env.container)
            .preferredColorScheme(.dark)
    }
}

#Preview("1 · Home") {
    PreviewHost { RootView() }
}

#Preview("2 · Add sale or expense") {
    PreviewHost { AddEntryView(editing: nil) }
}

#Preview("3 · Stats") {
    PreviewHost { StatsView() }
}

#Preview("4 · Income goal") {
    PreviewHost { GoalsView() }
}

#Preview("5 · Habits") {
    PreviewHost { HabitsView() }
}

#Preview("6 · All transactions") {
    PreviewHost { NavigationStack { TransactionsView() } }
}

#Preview("7 · Profile and settings") {
    PreviewHost { NavigationStack { ProfileView() } }
}

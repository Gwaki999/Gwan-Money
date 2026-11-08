import SwiftUI

struct TransactionsView: View {
    @Environment(TransactionStore.self) private var txs
    @Environment(Router.self) private var router

    enum Filter: String, CaseIterable { case all = "All", sales = "Suit sales", expenses = "Expenses", ads = "Ads" }
    enum Span: String, CaseIterable { case all = "All time", month = "This month" }

    @State private var query = ""
    @State private var filter: Filter = .all
    @State private var span: Span = .all
    @State private var pendingDelete: Transaction?

    private enum Row: Identifiable {
        case header(id: Date, label: String, net: Int)
        case item(Transaction)
        var id: String {
            switch self {
            case .header(let d, _, _): return "h\(d.timeIntervalSince1970)"
            case .item(let t): return t.id.uuidString
            }
        }
    }

    private var filtered: [Transaction] {
        let cal = Calendar.current
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return txs.items.filter { t in
            switch filter {
            case .all: break
            case .sales: if t.kind != .sale { return false }
            case .expenses: if t.kind != .expense { return false }
            case .ads: if !(t.kind == .expense && t.category == ExpenseCategory.businessAds.rawValue) { return false }
            }
            if span == .month, !cal.monthRange(of: Date()).contains(t.date) { return false }
            if q.isEmpty { return true }
            return t.note.lowercased().contains(q) || t.category.lowercased().contains(q)
                || (t.kind == .sale && "suit sale".contains(q))
        }
    }

    private var rows: [Row] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: filtered) { cal.startOfDay(for: $0.date) }
        var out: [Row] = []
        for day in groups.keys.sorted(by: >) {
            let items = (groups[day] ?? []).sorted { $0.date > $1.date }
            let net = items.reduce(0) { $0 + ($1.kind == .sale ? $1.amount : -$1.amount) }
            out.append(.header(id: day, label: DateFmt.dayLabel(day).uppercased(), net: net))
            out.append(contentsOf: items.map { .item($0) })
        }
        return out
    }

    var body: some View {
        ZStack {
            OrbBackground(orbs: [
                Orb(color: GM.income, alignment: .topTrailing, offset: CGSize(width: 90, height: -70), duration: 11),
                Orb(color: GM.violet, alignment: .leading, offset: CGSize(width: -100, height: 120), duration: 13),
                Orb(color: GM.gold, size: 320, alignment: .bottomTrailing, offset: CGSize(width: 90, height: 60), duration: 9.5),
            ])
            VStack(spacing: 12) {
                PushedHeader(title: "All transactions", back: { router.path.removeAll() }) {
                    Menu {
                        Picker("Period", selection: $span) {
                            ForEach(Span.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(.ultraThinMaterial))
                            .overlay(Circle().strokeBorder(span == .all ? Color.white.opacity(0.15) : GM.income, lineWidth: 1))
                    }
                    .accessibilityLabel("Filter")
                    .accessibilityValue(span.rawValue)
                }
                .padding(.horizontal, 20)
                searchField.padding(.horizontal, 20)
                chips
                list
            }
            .padding(.top, 8)
        }
        .confirmationDialog("Delete this entry?", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let t = pendingDelete { txs.delete(t); Haptics.success() }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            if let t = pendingDelete { Text("\(formatTSh(t.amount)) \(t.kind == .sale ? "sale" : "expense") will be removed.") }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .semibold)).foregroundStyle(GM.textSecondary)
            TextField("", text: $query, prompt: Text("Search sales and expenses").foregroundStyle(GM.textTertiary))
                .gm(16).foregroundStyle(.white)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(GM.textSecondary).frame(width: 44, height: 44)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, query.isEmpty ? 16 : 0)
        .frame(minHeight: 48)
        .glassChip(radius: 18, fill: Color.white.opacity(0.07))
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(Filter.allCases, id: \.self) { f in
                    let on = f == filter
                    Button { Haptics.light(); withAnimation(.easeInOut(duration: 0.2)) { filter = f } } label: {
                        Text(f.rawValue).gm(15, .semibold)
                            .foregroundStyle(on ? GM.onAccent : .white)
                            .padding(.horizontal, 18).frame(minHeight: 44)
                            .background(Capsule().fill(on ? AnyShapeStyle(GM.income) : AnyShapeStyle(Color.white.opacity(0.07))))
                            .overlay(Capsule().strokeBorder(on ? Color.clear : Color.white.opacity(0.12), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
    }

    private var list: some View {
        List {
            ForEach(rows) { row in
                switch row {
                case .header(_, let label, let net):
                    HStack {
                        Text(label).gm(13.5, .semibold, tracking: 0.6).foregroundStyle(GM.textSecondary)
                        Spacer()
                        Text(formatNet(net)).gm(14, .semibold).foregroundStyle(net >= 0 ? GM.income : GM.expense)
                    }
                    .padding(.top, 6)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 2, trailing: 20))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .accessibilityAddTraits(.isHeader)
                case .item(let t):
                    Button { router.openAdd(editing: t) } label: {
                        TransactionRow(tx: t, subtitle: "\(t.category) · \(DateFmt.clock(t.date))")
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { pendingDelete = t } label: { Label("Delete", systemImage: "trash") }
                        Button { router.openAdd(editing: t) } label: { Label("Edit", systemImage: "pencil") }.tint(GM.violet)
                    }
                }
            }
            if rows.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray").font(.system(size: 28)).foregroundStyle(GM.textTertiary)
                    Text(txs.items.isEmpty ? "Add your first suit sale" : "Nothing matches")
                        .gm(16, .semibold).foregroundStyle(.white)
                    Text(txs.items.isEmpty ? "Tap + to record a sale or an expense." : "Try a different search or filter.")
                        .gm(13.5).foregroundStyle(GM.textSecondary)
                }
                .frame(maxWidth: .infinity).padding(.top, 40)
                .listRowBackground(Color.clear).listRowSeparator(.hidden)
            }
            Color.clear.frame(height: 24).listRowBackground(Color.clear).listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
    }
}

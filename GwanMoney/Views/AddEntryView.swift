import SwiftUI

struct AddEntryView: View {
    let editing: Transaction?

    @Environment(\.dismiss) private var dismiss
    @Environment(TransactionStore.self) private var txs
    @State private var kind: Transaction.Kind
    @State private var digits: String
    @State private var category: String
    @State private var note: String
    @State private var day: Date
    @State private var showDate = false
    @FocusState private var noteFocused: Bool

    init(editing: Transaction?) {
        self.editing = editing
        _kind = State(initialValue: editing?.kind ?? .sale)
        _digits = State(initialValue: editing.map { String($0.amount) } ?? "")
        _category = State(initialValue: editing?.category ?? SuitType.allCases[0].rawValue)
        _note = State(initialValue: editing?.note ?? "")
        _day = State(initialValue: editing?.date ?? Date())
    }

    private var amount: Int { Int(digits) ?? 0 }
    private var accent: Color { kind == .sale ? GM.income : GM.expense }
    private var accentGradient: LinearGradient { kind == .sale ? GM.incomeGradient : GM.expenseGradient }
    private var onAccent: Color { kind == .sale ? GM.onAccent : Color(hex: 0x3A0A15) }
    private var categories: [String] {
        kind == .sale ? SuitType.allCases.map(\.rawValue) : ExpenseCategory.allCases.map(\.rawValue)
    }

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 720
            ZStack {
                OrbBackground(orbs: [
                    Orb(color: accent, alignment: .topLeading, offset: CGSize(width: -70, height: -90), duration: 11),
                    Orb(color: GM.violet, alignment: .trailing, offset: CGSize(width: 90, height: 60), duration: 13),
                    Orb(color: GM.gold, size: 320, alignment: .bottomLeading, offset: CGSize(width: -90, height: 80), duration: 9.5),
                ])
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: compact ? 8 : 12) {
                            header
                            GlassSegmented(items: [Transaction.Kind.sale, .expense], selection: $kind,
                                           title: { $0 == .sale ? "Suit sale" : "Expense" },
                                           selectedFill: { AnyShapeStyle($0 == .sale ? GM.income : GM.expense) },
                                           selectedText: { $0 == .sale ? GM.onAccent : Color(hex: 0x3A0A15) },
                                           height: compact ? 40 : 46)
                            amountCard(compact)
                            categoryGrid(compact)
                            noteRow
                            KeypadView(digits: $digits, keyHeight: compact ? 42 : 48, spacing: compact ? 6 : 8)
                                .simultaneousGesture(TapGesture().onEnded { noteFocused = false })
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 6)
                        .padding(.bottom, 8)
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    saveButton(compact)
                }
            }
        }
        .onChange(of: kind) { _, new in
            category = (new == .sale ? SuitType.allCases[0].rawValue : ExpenseCategory.allCases[0].rawValue)
        }
    }

    private var header: some View {
        ZStack {
            Text(editing == nil ? "New entry" : "Edit entry").gm(18, .bold).foregroundStyle(.white)
            HStack {
                GlassIconButton(systemName: "chevron.left", label: "Back") { dismiss() }
                Spacer()
            }
        }
    }

    private func amountCard(_ compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(kind == .sale ? "Sale amount" : "Amount spent").eyebrow()
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("TSh").gm(compact ? 18 : 22, .bold).foregroundStyle(GM.textSecondary)
                Text(amount == 0 ? "0" : formatGrouped(amount))
                    .gm(compact ? 40 : 48, .heavy, tracking: -1)
                    .foregroundStyle(accent.opacity(amount == 0 ? 0.45 : 1))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: amount)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(compact ? 14 : 18)
        .glassCard(radius: 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind == .sale ? "Sale amount" : "Amount spent"), \(spokenTSh(amount))")
    }

    private func categoryGrid(_ compact: Bool) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(categories, id: \.self) { name in
                let style = Catalog.style(kind: kind, category: name)
                let on = name == category
                Button {
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.15)) { category = name }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: style.icon).font(.system(size: 21, weight: .semibold))
                        Text(name).gm(13, .semibold).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? accent : .white)
                    .frame(maxWidth: .infinity, minHeight: compact ? 56 : 66)
                    .glassChip(radius: 20,
                               fill: on ? accent.opacity(0.18) : Color.white.opacity(0.065),
                               border: on ? accent : Color.white.opacity(0.11))
                    .overlay {
                        if on { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(accent, lineWidth: 1.5) }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(name)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private var noteRow: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "pencil").font(.system(size: 16, weight: .semibold)).foregroundStyle(GM.textSecondary)
                TextField("", text: $note,
                          prompt: Text(kind == .sale ? "Customer, fabric, fitting…" : "What was it for?").foregroundStyle(GM.textTertiary))
                    .gm(15.5)
                    .foregroundStyle(.white)
                    .focused($noteFocused)
                    .submitLabel(.done)
                    .accessibilityLabel("Note")
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .glassChip(radius: 18)

            Button { noteFocused = false; showDate = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "calendar").font(.system(size: 15, weight: .semibold))
                    Text(DateFmt.dayLabel(day)).gm(15, .semibold)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .glassChip(radius: 18)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Date, \(DateFmt.dayLabel(day))")
            .popover(isPresented: $showDate) {
                DatePicker("Date", selection: $day, in: ...Date.distantFuture, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .padding()
                    .frame(minWidth: 320)
                    .presentationCompactAdaptation(.popover)
                    .preferredColorScheme(.dark)
            }
        }
    }

    private func saveButton(_ compact: Bool) -> some View {
        Button(action: save) {
            Text(kind == .sale ? "Save sale" : "Save expense")
                .gm(17, .bold)
                .foregroundStyle(onAccent)
                .frame(maxWidth: .infinity, minHeight: compact ? 50 : 54)
                .background(Capsule().fill(accentGradient))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
                .shadow(color: accent.opacity(0.4), radius: 18, y: 6)
        }
        .buttonStyle(.plain)
        .disabled(amount == 0)
        .opacity(amount == 0 ? 0.4 : 1)
        .animation(.easeInOut(duration: 0.2), value: amount == 0)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private func save() {
        guard amount > 0 else { return }
        let cal = Calendar.current
        // Keep the time of day of the original entry (or now), apply the chosen calendar day.
        let timeSource = editing?.date ?? Date()
        var comps = cal.dateComponents([.year, .month, .day], from: day)
        let t = cal.dateComponents([.hour, .minute, .second], from: timeSource)
        comps.hour = t.hour; comps.minute = t.minute; comps.second = t.second
        let date = cal.date(from: comps) ?? day
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let editing {
            txs.update(editing, kind: kind, amount: amount, category: category, note: trimmed, date: date)
        } else {
            txs.add(kind: kind, amount: amount, category: category, note: trimmed, date: date)
        }
        Haptics.success()
        dismiss()
    }
}

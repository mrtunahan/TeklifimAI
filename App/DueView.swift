import SwiftUI

extension DueState {
    var color: Color {
        switch self {
        case .late: .red
        case .today: .orange
        case .soon: .teal
        case .later: .secondary
        }
    }
}

struct DueSummaryView: View {
    let quotes: [Quote]
    let now: Date
    @Binding var selection: DueState?
    @Binding var filter: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Vade takibi").font(.headline)
                Spacer()
                Text("Yaklaşan · 7 gün").font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                ForEach([DueState.late, .today, .soon], id: \.self) { state in
                    let records = quotes.filter { $0.openDue?.state(at: now) == state }
                    let amount = records.reduce(Decimal.zero) { $0 + ($1.remaining ?? 0) }
                    Button {
                        selection = selection == state ? nil : state
                        filter = 0
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(state.title).font(.caption.bold()).foregroundStyle(state.color)
                            Text("\(records.count)").font(.title2.bold())
                            Text(TL.money(amount)).font(.caption2).monospacedDigit().minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(9)
                        .background(state.color.opacity(0.09), in: RoundedRectangle(cornerRadius: 13))
                        .overlay(RoundedRectangle(cornerRadius: 13).stroke(selection == state ? state.color : Color.clear))
                    }.buttonStyle(.plain).accessibilityAddTraits(selection == state ? .isSelected : [])
                }
            }
        }
    }
}

struct DueLabel: View {
    let due: PaymentDue
    let now: Date

    var body: some View {
        if let date = due.day.date(in: PaymentDue.calendar) {
            HStack(spacing: 5) {
                Image(systemName: due.minute == nil ? "calendar" : "bell.fill")
                Text(due.label(at: now))
                Text("·")
                Text(date, format: .dateTime.day().month(.abbreviated).year())
            }
            .font(.caption.bold()).foregroundStyle(due.state(at: now).color)
        }
    }
}

struct DueRow: View {
    let quote: Quote
    @EnvironmentObject private var reminders: ReminderCenter
    @Environment(\.openURL) private var openURL
    @State private var showing = false

    var body: some View {
        Section {
            Button { showing = true } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        if let due = quote.openDue {
                            DueLabel(due: due, now: reminders.now)
                            if let minute = due.minute {
                                Text(reminders.authorized ? "Bildirim saati · " + String(format: "%02d:%02d", minute / 60, minute % 60)
                                     : "Bildirim izni kapalı").font(.footnote).foregroundStyle(.secondary)
                            } else {
                                Text("Bildirim kapalı").font(.footnote).foregroundStyle(.secondary)
                            }
                        } else {
                            Label("Vade belirle", systemImage: "calendar.badge.plus")
                        }
                    }
                    Spacer()
                    Image(systemName: quote.openDue == nil ? "chevron.right" : "pencil")
                }.contentShape(Rectangle())
            }
            if quote.openDue?.minute != nil && !reminders.authorized {
                Button("Bildirim ayarlarını aç") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            }
        } header: { Text("Vade ve hatırlatma") } footer: {
            if let issue = reminders.issue, quote.openDue?.minute != nil { Text(issue) }
        }
        .sheet(isPresented: $showing) { DueEditor(quote: quote) }
    }
}

private struct DueEditor: View {
    @EnvironmentObject private var archive: Archive
    @EnvironmentObject private var reminders: ReminderCenter
    @Environment(\.dismiss) private var dismiss
    let quote: Quote
    @State private var date: Date
    @State private var time: Date
    @State private var enabled: Bool
    @State private var working = false
    @State private var confirmRemoval = false
    @State private var message: String?
    private let calendar = PaymentDue.calendar

    init(quote: Quote) {
        self.quote = quote
        let now = Date()
        let day = quote.openDue?.day.date(in: calendar) ?? calendar.date(byAdding: .day, value: 7, to: now) ?? now
        let minutes = quote.openDue?.minute ?? 540
        _date = State(initialValue: day)
        _time = State(initialValue: calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: now) ?? now)
        _enabled = State(initialValue: quote.openDue?.minute != nil)
    }

    private var choice: PaymentDue {
        let minutes = calendar.component(.hour, from: time) * 60 + calendar.component(.minute, from: time)
        let selected = PaymentDue(date: date, minute: enabled ? minutes : nil)
        if let old = quote.openDue, old.day == selected.day, old.minute == selected.minute { return old }
        return selected
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Kalan tutar", value: TL.money(quote.remaining ?? 0))
                    DatePicker("Vade tarihi", selection: $date, displayedComponents: .date)
                    HStack {
                        ForEach([0,1,7], id: \.self) { n in
                            Button(n == 0 ? "Bugün" : n == 1 ? "Yarın" : "7 gün sonra") {
                                date = calendar.date(byAdding: .day, value: n, to: Date()) ?? Date()
                            }.frame(maxWidth: .infinity)
                        }
                    }.buttonStyle(.borderless).font(.subheadline)
                    DueLabel(due: choice, now: Date())
                } header: { Text(quote.title + " · " + quote.reference) }
                Section {
                    Toggle("Bildirim al", isOn: $enabled)
                    if enabled {
                        DatePicker("Bildirim saati", selection: $time, displayedComponents: .hourAndMinute)
                        if let next = choice.alerts(for: quote.id, after: Date()).first {
                            LabeledContent("İlk hatırlatma") {
                                Text(next.fire, format: .dateTime.day().month().hour().minute())
                            }
                        } else {
                            Text("Planlanan hatırlatma saatleri geçti.").foregroundStyle(.secondary)
                        }
                        Button("Bildirimi dene") {
                            Task {
                                working = true
                                message = await reminders.test()
                                working = false
                            }
                        }
                    }
                } footer: {
                    Text("Vade öncesi son gün, vade günü ve bakiye kalırsa ertesi gün bildirim alırsın. Gecikmiş bir vade girersen bir sonraki uygun saatte bir kez hatırlatılır. İzin vermezsen vade yine kaydedilir.")
                }
                if let message { Text(message).font(.footnote) }
                if quote.openDue != nil {
                    Button("Vadeyi kaldır", role: .destructive) { confirmRemoval = true }
                }
            }
            .navigationTitle("Vade ve hatırlatma").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        working = true
                        Task {
                            if enabled { _ = await reminders.requestAccess() }
                            save(choice)
                        }
                    }
                }
            }
            .disabled(working).interactiveDismissDisabled(working)
            .confirmationDialog("Vade ve bildirimler kaldırılsın mı?", isPresented: $confirmRemoval, titleVisibility: .visible) {
                Button("Vadeyi kaldır", role: .destructive) { save(nil) }
                Button("Vazgeç", role: .cancel) {}
            }
        }
    }

    private func save(_ value: PaymentDue?) {
        defer { working = false }
        do {
            try archive.changePayment(on: quote.id) { current in
                guard current.status == .approved, let balance = current.remaining, balance > 0 else {
                    throw PaymentError.missingRecord
                }
                current.paymentDue = value
            }
            dismiss()
        } catch {
            message = "Vade kaydedilemedi. Teklifi ve kalan tutarı kontrol et."
        }
    }
}

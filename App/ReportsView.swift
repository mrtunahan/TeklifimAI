import SwiftUI

private extension ReportMonth {
    static let names = ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
                        "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"]
    var title: String { "\(Self.names[month - 1]) \(year)" }
    var shortName: String { String(Self.names[month - 1].prefix(3)) }
}

struct ReportsView: View {
    @EnvironmentObject private var archive: Archive
    @State private var month = ReportMonth(Date())
    private var today: ReportMonth { ReportMonth(Date()) }

    var body: some View {
        let book = QuoteReports(archive.quotes)
        let report = book[month]
        ScrollView {
            VStack(spacing: 16) {
                monthControl(book)
                headline(report)
                if report.total.count == 0 {
                    Label("Bu ay için kayıtlı teklif yok.", systemImage: "calendar")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                distribution(report)
                trend(book)
                Text("Teklifler düzenleme tarihine ve güncel durumuna göre gösterilir. Tutarlar indirim ve KDV seçimi uygulandıktan sonraki teklif toplamıdır.")
                    .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.horizontal, 18).padding(.bottom, 22)
        }
        .background(Brand.background)
        .navigationTitle("Raporlar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            if month != today {
                Button("Bu ay") { month = today }
            }
        }
    }

    private func monthControl(_ book: QuoteReports) -> some View {
        let months = Set(book.months + (0..<12).map { today.adding(-$0) } + [month]).sorted(by: >)
        let latest = max(today, book.months.first ?? today)
        return HStack {
            Button { month = month.adding(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }.accessibilityLabel("Önceki ay").disabled(month.year <= 1 && month.month == 1)
            Spacer()
            Menu {
                Picker("Ay seç", selection: $month) {
                    ForEach(months, id: \.self) { value in Text(value.title).tag(value) }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(month.title).font(.headline)
                    Image(systemName: "chevron.down").font(.caption.bold())
                }.frame(minHeight: 44)
            }
            Spacer()
            Button { month = month.adding(1) } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }.accessibilityLabel("Sonraki ay").disabled(month >= latest)
        }
    }

    private func headline(_ report: MonthlyReport) -> some View {
        let count = report.total.count
        let won = report[.approved].count
        let progress = count > 0 ? CGFloat(won) / CGFloat(count) : 0
        let rate = report.approvalPercent.map {
            "%" + $0.formatted(.number.locale(Locale(identifier: "tr_TR")).precision(.fractionLength(0...1)))
        } ?? "—"
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Toplam teklif tutarı").font(.subheadline)
                Spacer()
                Text("\(count) teklif").font(.caption.weight(.semibold)).foregroundStyle(Brand.mint)
                    .padding(.horizontal, 10).padding(.vertical, 6).background(.white.opacity(0.1), in: Capsule())
            }
            Text(TL.money(report.total.amount))
                .font(.system(.largeTitle, design: .rounded).bold()).monospacedDigit()
                .minimumScaleFactor(0.5).lineLimit(1)
            Divider().overlay(.white.opacity(0.24))
            HStack(spacing: 12) {
                ZStack {
                    Circle().stroke(.white.opacity(0.2), lineWidth: 5)
                    if progress > 0 {
                        Circle().trim(from: 0, to: progress)
                            .stroke(Brand.mint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    Image(systemName: "checkmark").font(.subheadline.bold()).foregroundStyle(Brand.mint)
                }.frame(width: 38, height: 38).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Onay oranı").font(.subheadline.bold())
                    Text(count == 0 ? "Henüz teklif yok" : "\(won) onay / \(count) teklif")
                        .font(.caption).foregroundStyle(.white.opacity(0.84))
                }
                Spacer()
                Text(rate).font(.title2.bold()).foregroundStyle(Brand.mint).monospacedDigit()
            }.accessibilityElement(children: .combine)
        }
        .foregroundStyle(.white).padding(20)
        .background(LinearGradient(colors: [Brand.pine, Color(red: 0.02, green: 0.34, blue: 0.29)],
                                   startPoint: .bottomLeading, endPoint: .topTrailing),
                    in: RoundedRectangle(cornerRadius: 24))
    }

    private func distribution(_ report: MonthlyReport) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Teklif durumları").font(.headline)
                Spacer()
                NavigationLink("Tümü") { ReportDetails(month: month, status: nil) }
                    .font(.subheadline.bold()).disabled(report.total.count == 0)
            }.padding(.bottom, 8)
            ForEach([QuoteStatus.approved, .pending, .rejected]) { state in
                let totals = report[state]
                if state != .approved { Divider() }
                NavigationLink {
                    ReportDetails(month: month, status: state)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: state.symbol).foregroundStyle(state.color)
                            .frame(width: 34, height: 34).background(state.color.opacity(0.12), in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state.title).font(.subheadline.weight(.semibold))
                            Text("\(totals.count) teklif").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 3)
                        Text(TL.money(totals.amount)).font(.subheadline.bold())
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }.frame(minHeight: 59).contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(totals.count == 0)
            }
            if report.total.missing > 0 {
                Text("Tutarı hesaplanamayan \(report.total.missing) teklif yalnızca adetlere dahil edildi.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 8)
        .background(Brand.surface, in: RoundedRectangle(cornerRadius: 18))
    }

    private func trend(_ book: QuoteReports) -> some View {
        let months = book.sixMonths(including: month, current: today)
        let amounts = months.map { NSDecimalNumber(decimal: book[$0].total.amount).doubleValue }
        let peak = amounts.max() ?? 0
        return VStack(alignment: .leading, spacing: 14) {
            Text("6 aylık teklif tutarı").font(.headline)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(months.indices, id: \.self) { i in
                    let value = months[i]
                    let active = month == value
                    let ratio = peak > 0 ? amounts[i] / peak : 0
                    Button {
                        month = value
                    } label: {
                        VStack(spacing: 7) {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Color.accentColor.opacity(active ? 1 : 0.24))
                                .frame(width: 24, height: max(2, 62 * CGFloat(ratio)))
                                .frame(height: 62, alignment: .bottom)
                            Text(value.shortName).font(.caption.weight(active ? .bold : .regular))
                                .foregroundStyle(active ? Color.accentColor : .secondary)
                        }.frame(maxWidth: .infinity).contentShape(Rectangle())
                    }
                    .accessibilityLabel(value.title)
                    .accessibilityValue(TL.money(book[value].total.amount))
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
        .padding(16).background(Brand.surface, in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct ReportDetails: View {
    @EnvironmentObject private var archive: Archive
    @State private var draft: Draft?
    let month: ReportMonth
    let status: QuoteStatus?

    var body: some View {
        let quotes = archive.quotes.filter { quote in
            ReportMonth(quote.date) == month && (status == nil || status == quote.status)
        }.sorted { $0.date > $1.date }
        List {
            Section {
                ForEach(quotes) { quote in
                    QuoteRow(quote: quote) { draft = Draft(quote: quote) }
                }
                if quotes.isEmpty { Text("Bu grupta teklif yok.").foregroundStyle(.secondary) }
            } header: {
                Text("\(month.title) · \(quotes.count) teklif")
            }
        }
        .navigationTitle(status?.title ?? "Tüm teklifler")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $draft) { QuoteEditor(draft: $0) }
    }
}

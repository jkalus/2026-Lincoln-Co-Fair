import SwiftUI

/// Reference material from the book — season tickets, carnival hours, camping,
/// prohibited items, contacts. Presented as a sheet rather than a third tab so
/// the two-tab structure stays intact.
struct FairInfoSheet: View {
    @Environment(ScheduleStore.self) private var schedule
    @Environment(\.dismiss) private var dismiss

    @State private var expanded: Set<String> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let book = schedule.book {
                        header(book)

                        ForEach(book.notes) { note in
                            noteCard(note)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
            .background(FairTheme.paper)
            .navigationTitle("Fair Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FairTheme.pine)
                }
            }
        }
    }

    private func header(_ book: FairBook) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(book.fairName)
                .font(FairTheme.display(22, weight: .bold))
                .foregroundStyle(FairTheme.ink)
            if let first = book.firstDay, let last = book.lastDay {
                Text("\(FairFormat.longDate(first, in: book.timeZone)) – \(FairFormat.longDate(last, in: book.timeZone))")
                    .font(FairTheme.data(14))
                    .foregroundStyle(FairTheme.inkSoft)
            }
            if let address = book.location.address {
                Text(address)
                    .font(.system(size: 13))
                    .foregroundStyle(FairTheme.inkSoft)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    private func noteCard(_ note: InfoNote) -> some View {
        let isOpen = expanded.contains(note.id)

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    if isOpen { expanded.remove(note.id) } else { expanded.insert(note.id) }
                }
            } label: {
                HStack {
                    Text(note.title)
                        .font(FairTheme.display(16))
                        .foregroundStyle(FairTheme.ink)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(FairTheme.inkSoft)
                        .rotationEffect(.degrees(isOpen ? 0 : -90))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isOpen {
                Text(note.body)
                    .font(.system(size: 14))
                    .foregroundStyle(FairTheme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
            }
        }
        .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(FairTheme.rule, lineWidth: 1))
    }
}

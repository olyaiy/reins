import PiKit
import SwiftUI
@testable import ReinsCore

/// Every chat, newest first, grouped by when it was last used. The sidebar
/// shows nine; this is the whole history, with its own search.
struct AllChatsPage: View {
    @Environment(AppModel.self) private var model
    @ViewState private var query = ""
    @FocusState private var searchFocused: Bool

    private struct Item: Identifiable {
        let id: String
        let title: String
        let date: Date
        let folder: String?
        let isRunning: Bool
        let open: () -> Void
    }

    private var items: [Item] {
        let archived = Set(model.preferences.archivedChats)
        var seen = Set<String>()
        var result: [Item] = []
        for chat in model.chats where !chat.isUntouched {
            if let file = chat.sessionFile {
                if archived.contains(file) { continue }
                seen.insert(file)
            }
            result.append(Item(id: chat.sessionFile ?? chat.id.uuidString, title: chat.title, date: chat.lastActivity,
                               folder: nil, isRunning: chat.isRunning) { [model] in model.route = .chat(chat.id) })
        }
        for saved in model.savedSessions where !seen.contains(saved.path) && !archived.contains(saved.path) {
            result.append(Item(id: saved.path, title: model.title(of: saved), date: saved.active,
                               folder: saved.workingDirectory.map { ($0 as NSString).lastPathComponent },
                               isRunning: false) { [model] in model.open(saved) })
        }
        let needle = query.trimmingCharacters(in: .whitespaces)
        if !needle.isEmpty {
            result = result.filter { $0.title.localizedCaseInsensitiveContains(needle) || ($0.folder?.localizedCaseInsensitiveContains(needle) ?? false) }
        }
        return result.sorted { $0.date > $1.date }
    }

    /// Today, Yesterday, Previous 7 days, then by month.
    private func groups(_ items: [Item]) -> [(title: String, items: [Item])] {
        let calendar = Calendar.current
        let now = Date()
        var order: [String] = []
        var buckets: [String: [Item]] = [:]
        for item in items {
            let key: String
            if calendar.isDateInToday(item.date) { key = "Today" }
            else if calendar.isDateInYesterday(item.date) { key = "Yesterday" }
            else if let days = calendar.dateComponents([.day], from: item.date, to: now).day, days < 7 { key = "Previous 7 days" }
            else if calendar.isDate(item.date, equalTo: now, toGranularity: .year) { key = item.date.formatted(.dateTime.month(.wide)) }
            else { key = item.date.formatted(.dateTime.month(.wide).year()) }
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(item)
        }
        return order.map { ($0, buckets[$0] ?? []) }
    }

    var body: some View {
        let all = items
        VStack(spacing: 0) {
            WellHeader(title: "All chats") {
                Text("\(all.count)")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.tertiary)
                    .monospacedDigit()
            } trailing: { EmptyView() }

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.tertiary)
                        TextField("Search chats", text: $query)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                            .focused($searchFocused)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(Theme.raised, in: .rect(cornerRadius: Radius.control, style: .continuous))
                    .padding(.bottom, 8)

                    if all.isEmpty {
                        Text(query.isEmpty ? "No chats yet." : "No chats match “\(query)”.")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.tertiary)
                            .padding(.top, 24)
                            .frame(maxWidth: .infinity)
                    }

                    LazyVStack(alignment: .leading, spacing: 1) {
                        ForEach(groups(all), id: \.title) { group in
                            Text(group.title)
                                .font(.system(size: 11.5))
                                .foregroundStyle(Theme.tertiary)
                                .padding(.leading, 12)
                                .padding(.top, 18)
                                .padding(.bottom, 6)
                            ForEach(group.items) { item in
                                AllChatsRow(title: item.title, date: item.date, folder: item.folder,
                                            isRunning: item.isRunning, open: item.open)
                            }
                        }
                    }
                }
                .frame(maxWidth: 720)
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.automatic)
        }
        .onAppear { searchFocused = true }
    }
}

private struct AllChatsRow: View {
    let title: String
    let date: Date
    let folder: String?
    let isRunning: Bool
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                Group {
                    if isRunning {
                        LiveSpinner()
                    } else {
                        Image(systemName: "bubble.left")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.tertiary)
                    }
                }
                .frame(width: 18)
                Text(title)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                if let folder, !folder.isEmpty {
                    Label(folder, systemImage: "folder")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.tertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 12)
                Text(date, format: Calendar.current.isDateInToday(date)
                     ? .dateTime.hour().minute() : .dateTime.month(.abbreviated).day())
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .contentShape(.rect)
            .hoverHighlight(radius: Radius.row)
        }
        .buttonStyle(.plain)
    }
}

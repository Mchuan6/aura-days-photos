import SwiftUI

private enum EventFilter: String, CaseIterable {
    case all = "全部类型", countdown = "倒数日", elapsed = "正数日", anniversary = "每年纪念"
    func includes(_ event: CountdownEvent) -> Bool {
        switch self {
        case .all: return true
        case .countdown: return event.kind == .countdown
        case .elapsed: return event.kind == .elapsed
        case .anniversary: return event.kind == .anniversary
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: AuraStore
    @Binding var selectedEvent: CountdownEvent?
    @State private var showAdd = false
    @State private var showAPI = false
    @State private var filter: EventFilter = .all
    @State private var ascending = true
    @State private var showSearch = false
    @FocusState private var searchFocused: Bool
    @State private var confirmSamples = false
    @State private var editing: CountdownEvent?

    private var query: String { store.searchText.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var browsing: Bool { filter == .all && !showSearch }
    private var visibleEvents: [CountdownEvent] {
        let pinnedID = browsing ? store.pinned?.id : nil
        return store.events.filter { event in
            event.id != pinnedID && filter.includes(event) &&
            (query.isEmpty || "\(event.title) \(event.subtitle) \(event.emoji)".localizedCaseInsensitiveContains(query))
        }.sorted { ascending ? $0.headlineDays < $1.headlineDays : $0.headlineDays > $1.headlineDays }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 22) {
                    header.auraEntrance()
                    if showSearch {
                        HStack {
                            Image(systemName: "magnifyingglass").foregroundStyle(Aura.sea)
                            TextField("名称、备注或图标", text: $store.searchText)
                                .focused($searchFocused).submitLabel(.search)
                            Button("取消") { showSearch = false; store.searchText = "" }
                        }.padding(.horizontal, 16).frame(minHeight: 48).background(Aura.mist, in: Capsule())
                    }
                    if browsing, let event = store.pinned {
                        EventHeroCard(event: event) {
                            Haptics.tap()
                            selectedEvent = event
                        }.auraEntrance(1)
                    }
                    if store.events.isEmpty {
                        AuraEmptyState(icon: "calendar.badge.plus", title: "还没有日子", message: "选一个日期，记下你的第一份期待。")
                        PrimaryButton(title: "新建日子", icon: "plus") { showAdd = true }
                    } else {
                        agenda
                    }
                }.auraPage().padding(.top, 12).padding(.bottom, 18)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Aura.background)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAdd) { AddEventView() }
            .sheet(item: $editing) { AddEventView(event: $0) }
            .sheet(isPresented: $showAPI) { APISettingsView() }
            .confirmationDialog("移除示例日子？自己创建的日子和照片会保留。", isPresented: $confirmSamples, titleVisibility: .visible) {
                Button("移除示例", role: .destructive) { Task { await store.removeSamples() } }
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(Date().formatted(.dateTime.month().day().weekday(.wide).locale(Locale(identifier: "zh_CN"))))
                    .font(.subheadline).foregroundStyle(Aura.secondary)
                Text("倒数日").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            }
            Spacer()
            GlassIconButton(systemImage: "plus", label: "新建日子") { showAdd = true }
        }
    }

    private var agenda: some View {
        let events = visibleEvents
        return LazyVStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(showSearch ? "搜索结果" : filter != .all ? filter.rawValue : "我的日程")
                    .font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Menu {
                    Button { showSearch = true; searchFocused = true } label: { Label("搜索日子", systemImage: "magnifyingglass") }
                    Picker("日子类型", selection: $filter) {
                        ForEach(EventFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Button { ascending.toggle() } label: { Label(ascending ? "按天数降序" : "按天数升序", systemImage: "arrow.up.arrow.down") }
                    Button { showAPI = true } label: { Label("AI 设置", systemImage: "sparkles") }
                    if store.events.contains(where: { $0.isSample == true }) {
                        Button(role: .destructive) { confirmSamples = true } label: { Label("移除示例日子", systemImage: "trash") }
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44)
                        .foregroundStyle(filter == .all ? Aura.secondary : Aura.sea)
                }.accessibilityLabel("搜索、筛选和更多操作")
            }
            if events.isEmpty {
                Text(browsing ? "新建的其他日子会出现在这里。" : "没有匹配的日子。")
                    .font(.subheadline).foregroundStyle(Aura.secondary).padding(.vertical, 18)
            }
            ForEach(events) { event in
                Button { Haptics.tap(); selectedEvent = event } label: { EventRow(event: event) }
                    .buttonStyle(BounceButtonStyle())
                    .contextMenu {
                        Button { store.pin(event) } label: { Label("置顶", systemImage: "pin") }
                        Button { editing = event } label: { Label("编辑", systemImage: "pencil") }
                    }
            }
        }
    }
}

struct EventHeroCard: View {
    var event: CountdownEvent
    var action: (() -> Void)? = nil
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 80
    var body: some View {
        Group {
            if let action { Button(action: action) { card }.buttonStyle(BounceButtonStyle()) }
            else { card }
        }.accessibilityElement(children: .combine)
    }
    private var card: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(event.title).font(.title2.bold()).lineLimit(2)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(event.headlineDays)")
                    .font(.system(size: min(numberSize, 108), weight: .regular, design: .serif))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.55).contentTransition(.numericText())
                Text("天").font(.title3.weight(.medium))
            }
            Text("\(event.statusLabel) · \(event.targetText)").font(.subheadline.weight(.medium))
        }
        .multilineTextAlignment(.leading).foregroundStyle(.white)
        .padding(24).frame(maxWidth: .infinity, minHeight: 250, alignment: .leading)
        .background { HeroBackground(imageName: event.backgroundImageName) }
        .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
    }
}

struct EventRow: View {
    var event: CountdownEvent
    private var date: Date { event.kind == .elapsed ? event.startDate : event.effectiveTarget }
    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 1) {
                Text("\(Calendar.current.component(.month, from: date))月").font(.caption2.weight(.medium))
                Text(String(format: "%02d", Calendar.current.component(.day, from: date)))
                    .font(.system(size: 24, weight: .regular, design: .serif)).monospacedDigit()
            }
            .frame(width: 53, height: 55).background(event.kind == .countdown ? Aura.mist : Color(hex: "F6EAE0"),
                                                   in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title).font(.body.weight(.medium)).lineLimit(2)
                if event.kind == .elapsed || event.daysRemaining < 0 {
                    Text(event.statusLabel).font(.caption2).foregroundStyle(Aura.secondary)
                }
            }
            if event.reminderEnabled == true { Image(systemName: "bell").font(.caption).foregroundStyle(Aura.secondary) }
            Spacer(minLength: 3)
            if event.headlineDays == 0 { Text("今天").font(.headline).foregroundStyle(Aura.sea) }
            else {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(event.headlineDays)").font(.title2.monospacedDigit())
                    Text("天").font(.caption)
                }.fixedSize()
            }
        }
        .foregroundStyle(Aura.ink).padding(.vertical, 8)
        .contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}

import SwiftUI

private enum EventFilter: String, CaseIterable {
    case all = "全部", countdown = "倒数", elapsed = "已过", anniversary = "每年"
}

struct HomeView: View {
    @EnvironmentObject private var store: AuraStore
    @Binding var selectedEvent: CountdownEvent?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAdd = false
    @State private var showAPI = false
    @State private var filter: EventFilter = .all
    @State private var ascending = true
    @State private var confirmSamples = false
    @State private var editing: CountdownEvent?

    private var isSearching: Bool { !store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var visibleEvents: [CountdownEvent] {
        let query = store.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.events.filter { event in
            let matches = query.isEmpty || "\(event.title) \(event.subtitle) \(event.emoji)".localizedCaseInsensitiveContains(query)
            let matchesKind = filter == .all || (filter == .countdown && event.kind == .countdown)
                || (filter == .elapsed && event.kind == .elapsed) || (filter == .anniversary && event.kind == .anniversary)
            return matches && matchesKind && (isSearching || filter != .all || event.id != store.pinned?.id)
        }.sorted { ascending ? $0.headlineDays < $1.headlineDays : $0.headlineDays > $1.headlineDays }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 25) {
                    heading.auraEntrance()
                    searchBar.auraEntrance(1)
                    if !isSearching && filter == .all, let event = store.pinned {
                        EventHeroCard(event: event, photoCount: store.photoCount(for: event.id)) {
                            Haptics.tap(); selectedEvent = event
                        }.auraEntrance(2)
                    }
                    filterBar.auraEntrance(3)
                    eventsSection
                    if store.events.isEmpty {
                        AuraEmptyState(icon: "calendar.badge.plus", title: "好日子，从这里开始", message: "生日、旅行、纪念日……\n把下一份期待交给时光。")
                        PrimaryButton(title: "记录第一个日子", icon: "plus") { showAdd = true }
                    }
                    footer
                }.auraPage().padding(.top, 12).padding(.bottom, 28)
            }
            .background(Aura.background)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAdd) { AddEventView() }
            .sheet(item: $editing) { AddEventView(event: $0) }
            .sheet(isPresented: $showAPI) { APISettingsView() }
            .confirmationDialog("移除示例日子？你自己创建的日子和已导入照片会保留。", isPresented: $confirmSamples, titleVisibility: .visible) {
                Button("移除示例", role: .destructive) { Task { await store.removeSamples() } }
            }
        }
    }

    private var heading: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 7) {
                Text("AURA / DAYS").font(.system(size: 11, weight: .bold, design: .rounded)).tracking(3).foregroundStyle(Aura.violet)
                Text("把期待，交给时光").font(.system(size: 27, weight: .bold, design: .rounded)).minimumScaleFactor(0.75).lineLimit(1)
                Text(Date().formatted(.dateTime.month(.wide).day().weekday(.wide).locale(Locale(identifier: "zh_CN"))))
                    .font(.caption).foregroundStyle(Aura.secondary)
            }
            Spacer(minLength: 8)
            Button { Haptics.tap(); showAdd = true } label: {
                Image(systemName: "plus").font(.title3.weight(.medium)).foregroundStyle(.white)
                    .frame(width: 46, height: 46).background(Aura.violet, in: Circle())
                    .shadow(color: Aura.violet.opacity(0.25), radius: 12, y: 6)
            }.buttonStyle(BounceButtonStyle()).accessibilityLabel("新建日子")
            Menu {
                Button { showAPI = true } label: { Label("AI 设置", systemImage: "sparkles") }
                Button { ascending.toggle() } label: { Label(ascending ? "按天数降序" : "按天数升序", systemImage: "arrow.up.arrow.down") }
                if store.events.contains(where: { $0.isSample == true }) {
                    Button(role: .destructive) { confirmSamples = true } label: { Label("移除示例日子", systemImage: "trash") }
                }
            } label: {
                Image(systemName: "ellipsis").font(.headline).foregroundStyle(Aura.secondary).frame(width: 36, height: 44)
            }.accessibilityLabel("更多操作")
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Aura.violet.opacity(0.7))
            TextField("寻找一个值得记住的日子", text: $store.searchText).font(.subheadline).submitLabel(.search)
            if isSearching {
                Button { store.searchText = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Aura.secondary) }
                    .accessibilityLabel("清除搜索")
            }
        }.padding(15).hyperGlass(radius: 19)
    }

    private var filterBar: some View {
        HStack(spacing: 7) {
            ForEach(EventFilter.allCases, id: \.self) { item in
                Button {
                    Haptics.tap()
                    withAnimation(reduceMotion ? nil : Aura.spring) { filter = item }
                } label: {
                    Text(item.rawValue).font(.subheadline.weight(filter == item ? .semibold : .regular))
                        .padding(.horizontal, 15).padding(.vertical, 10)
                        .foregroundStyle(filter == item ? .white : Aura.secondary)
                        .background(filter == item ? Aura.ink : Color.clear, in: Capsule())
                }.buttonStyle(BounceButtonStyle()).accessibilityAddTraits(filter == item ? .isSelected : [])
            }
            Spacer(minLength: 0)
            Text("\(store.events.count)").font(.caption.monospacedDigit()).foregroundStyle(Aura.secondary)
        }
    }

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 13) {
            if !store.events.isEmpty {
                HStack {
                    Text(isSearching ? "搜索结果" : "日子慢慢，期待满满").font(.headline)
                    Spacer()
                    Text("\(visibleEvents.count) 个日子").font(.caption).foregroundStyle(Aura.secondary)
                }
            }
            if visibleEvents.isEmpty && !store.events.isEmpty {
                AuraEmptyState(icon: isSearching ? "magnifyingglass" : "leaf", title: isSearching ? "还没找到这个日子" : "这里暂时没有日子", message: isSearching ? "试试名称、备注或图标。" : "点击右上角 +，添加一份新的期待。")
            }
            ForEach(Array(visibleEvents.enumerated()), id: \.element.id) { index, event in
                Button { Haptics.tap(); selectedEvent = event } label: { EventRow(event: event, photoCount: store.photoCount(for: event.id)) }
                    .buttonStyle(BounceButtonStyle()).auraEntrance(index)
                    .contextMenu {
                        Button { store.pin(event) } label: { Label("置顶", systemImage: "pin") }
                        Button { editing = event } label: { Label("编辑", systemImage: "pencil") }
                    }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Aura.violet.opacity(0.15)).frame(height: 1)
            Text("让每一天，都有回响").font(.system(size: 10)).tracking(2).foregroundStyle(Aura.secondary).fixedSize()
            Rectangle().fill(Aura.violet.opacity(0.15)).frame(height: 1)
        }.padding(.top, 8).accessibilityHidden(true)
    }
}

struct EventHeroCard: View {
    var event: CountdownEvent
    var photoCount: Int
    var action: (() -> Void)? = nil
    var body: some View {
        Group {
            if let action { Button(action: action) { card }.buttonStyle(BounceButtonStyle()) }
            else { card }
        }.accessibilityElement(children: .combine)
    }
    private var card: some View {
            ZStack(alignment: .leading) {
                HeroBackground(imageName: event.backgroundImageName)
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Label("特别期待", systemImage: "pin.fill").font(.caption2.weight(.semibold)).tracking(1)
                        Spacer()
                        Text(event.emoji).font(.title3)
                    }.foregroundStyle(.white.opacity(0.85))
                    Spacer(minLength: 6)
                    Text(event.title).font(.title2.bold()).lineLimit(2)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(event.headlineDays)").font(.system(size: 82, weight: .light, design: .rounded)).tracking(-4).minimumScaleFactor(0.5).lineLimit(1)
                            .contentTransition(.numericText())
                        VStack(alignment: .leading, spacing: 3) {
                            Text("天").font(.title3.weight(.medium))
                            Text(event.statusLabel).font(.caption2).foregroundStyle(.white.opacity(0.75))
                        }
                    }
                    HStack {
                        Text(event.targetText).font(.caption)
                        Spacer()
                        Label("\(photoCount) 份回忆", systemImage: "photo.on.rectangle").font(.caption)
                    }.foregroundStyle(.white.opacity(0.8))
                    GlassProgressBar(progress: event.progress)
                }.padding(25).foregroundStyle(.white)
            }.frame(height: 332).clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 32).stroke(.white.opacity(0.4), lineWidth: 1))
                .shadow(color: Color(hex: "82749D").opacity(0.2), radius: 20, y: 10)
    }
}

struct EventRow: View {
    var event: CountdownEvent
    var photoCount: Int
    var body: some View {
        HStack(spacing: 15) {
            Text(event.emoji).font(.system(size: 27)).frame(width: 57, height: 62)
                .background(Aura.violet.opacity(0.07), in: RoundedRectangle(cornerRadius: 20))
            VStack(alignment: .leading, spacing: 7) {
                Text(event.title).font(.subheadline.weight(.semibold)).foregroundStyle(Aura.ink).lineLimit(2)
                HStack(spacing: 6) {
                    Text(event.kind == .elapsed ? "始于 \(event.startDate.formatted(.dateTime.year().month().day()))" : event.targetText)
                    if event.reminderEnabled == true { Image(systemName: "bell.badge") }
                }.font(.system(size: 10)).foregroundStyle(Aura.secondary)
                if photoCount > 0 { Text("\(photoCount) 份回忆").font(.caption2).foregroundStyle(Aura.violet) }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(event.headlineDays)").font(.system(size: 31, weight: .medium, design: .rounded)).foregroundStyle(Aura.violet).contentTransition(.numericText())
                Text(event.daysRemaining == 0 && event.kind != .elapsed ? "今天" : "\(event.statusLabel) · 天").font(.system(size: 9)).foregroundStyle(Aura.secondary)
            }
        }.padding(15).hyperGlass(radius: 24).accessibilityElement(children: .combine)
    }
}

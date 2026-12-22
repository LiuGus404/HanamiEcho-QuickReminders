import Foundation
import EventKit
import Combine
import AppKit

enum ReminderAssignee: String, CaseIterable {
    case none = ""
    case me = "@我"
    case friend = "@朋友"
    
    var shortLabel: String {
        switch self {
        case .none: return "未指派"
        case .me: return "我"
        case .friend: return "朋友"
        }
    }
    
    static func parse(from notes: String?) -> (assignee: ReminderAssignee, body: String) {
        let raw = notes ?? ""
        let lines = raw.components(separatedBy: "\n")
        if let first = lines.first?.trimmingCharacters(in: .whitespaces) {
            if first == ReminderAssignee.me.rawValue {
                let rest = lines.dropFirst().joined(separator: "\n").trimmingCharacters(in: .newlines)
                return (.me, rest)
            } else if first == ReminderAssignee.friend.rawValue {
                let rest = lines.dropFirst().joined(separator: "\n").trimmingCharacters(in: .newlines)
                return (.friend, rest)
            }
        }
        return (.none, raw)
    }
    
    static func compose(assignee: ReminderAssignee, body: String) -> String? {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        switch (assignee, trimmed.isEmpty) {
        case (.none, true): return nil
        case (.none, false): return trimmed
        case (_, true): return assignee.rawValue
        case (_, false): return "\(assignee.rawValue)\n\(trimmed)"
        }
    }
}

enum ReminderPriority: Int, CaseIterable {
    case none = 0
    case high = 1
    case medium = 5
    case low = 9
    
    init(ekPriority: Int) {
        switch ekPriority {
        case 1...4: self = .high
        case 5: self = .medium
        case 6...9: self = .low
        default: self = .none
        }
    }
    
    var sortRank: Int {
        switch self {
        case .high: return 0
        case .medium: return 1
        case .low: return 2
        case .none: return 3
        }
    }
    
    var symbol: String {
        switch self {
        case .high: return "!!!"
        case .medium: return "!!"
        case .low: return "!"
        case .none: return ""
        }
    }
    
    var label: String {
        switch self {
        case .high: return "高"
        case .medium: return "中"
        case .low: return "低"
        case .none: return "無"
        }
    }
    
    var next: ReminderPriority {
        switch self {
        case .none: return .high
        case .high: return .medium
        case .medium: return .low
        case .low: return .none
        }
    }
}

@MainActor
final class RemindersManager: ObservableObject {
    private let eventStore = EKEventStore()
    private let topThreeKey = "QuickReminders.topThreeOnly"
    private let customOrderKey = "QuickReminders.customOrder"
    private let myCompletedKey = "QuickReminders.myCompletedIds"
    private let myCompletedDateKey = "QuickReminders.myCompletedDate"
    private let sharedCalendarsKey = "QuickReminders.sharedCalendarIds"
    private let knownBaselineKey = "QuickReminders.baselineCompletedIds"
    
    @Published var authorizationStatus: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .reminder)
    @Published var calendars: [EKCalendar] = []
    @Published var selectedCalendarId: String = ""
    @Published var reminders: [EKReminder] = []
    @Published var filterTodayOnly: Bool = false
    @Published var topThreeOnly: Bool = {
        if UserDefaults.standard.object(forKey: "QuickReminders.topThreeOnly") == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: "QuickReminders.topThreeOnly")
    }() {
        didSet {
            UserDefaults.standard.set(topThreeOnly, forKey: topThreeKey)
        }
    }
    @Published var isLoading: Bool = false
    @Published var statusMessage: String? = nil
    @Published var completedTodayCount: Int = 0
    @Published var myCompletedTodayCount: Int = 0
    @Published var friendCompletedTodayCount: Int = 0
    @Published var isCurrentListShared: Bool = false
    @Published var justCompletedPulse: Bool = false
    
    private var storeChangedObserver: NSObjectProtocol?
    
    init() {
        refreshAuthorizationStatus()
        storeChangedObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: eventStore,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.loadData()
            }
        }
    }
    
    deinit {
        if let observer = storeChangedObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    var hasAccess: Bool {
        authorizationStatus == .fullAccess
    }
    
    var selectedCalendar: EKCalendar? {
        calendars.first(where: { $0.calendarIdentifier == selectedCalendarId })
            ?? eventStore.defaultCalendarForNewReminders()
            ?? calendars.first
    }
    
    func refreshAuthorizationStatus() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .reminder)
        if hasAccess {
            loadData()
        }
    }
    
    func requestAccess() {
        Task {
            do {
                let granted = try await eventStore.requestFullAccessToReminders()
                authorizationStatus = EKEventStore.authorizationStatus(for: .reminder)
                if granted {
                    loadData()
                } else {
                    showToast("未獲得提醒事項權限，請到系統設定開啟")
                }
            } catch {
                authorizationStatus = EKEventStore.authorizationStatus(for: .reminder)
                showToast("權限請求失敗：\(error.localizedDescription)")
            }
        }
    }
    
    func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders") {
            NSWorkspace.shared.open(url)
        }
    }
    
    func openAppleRemindersApp() {
        let appURL = URL(fileURLWithPath: "/System/Applications/Reminders.app")
        NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
    }
    
    func loadData() {
        guard hasAccess else { return }
        isLoading = true
        
        let allCalendars = eventStore.calendars(for: .reminder)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        self.calendars = allCalendars
        
        if selectedCalendarId.isEmpty || !allCalendars.contains(where: { $0.calendarIdentifier == selectedCalendarId }) {
            if let defCal = eventStore.defaultCalendarForNewReminders() {
                selectedCalendarId = defCal.calendarIdentifier
            } else if let first = allCalendars.first {
                selectedCalendarId = first.calendarIdentifier
            }
        }
        
        let targetCalendars: [EKCalendar]? = selectedCalendar.map { [$0] }
        let predicate = eventStore.predicateForIncompleteReminders(
            withDueDateStarting: nil,
            ending: nil,
            calendars: targetCalendars
        )
        
        eventStore.fetchReminders(matching: predicate) { [weak self] fetched in
            Task { @MainActor in
                guard let self else { return }
                let calId = self.selectedCalendarId
                let savedOrder = self.loadCustomOrder(for: calId)
                let orderIndex = Dictionary(uniqueKeysWithValues: savedOrder.enumerated().map { ($1, $0) })
                
                let items = (fetched ?? []).sorted { a, b in
                    let ia = orderIndex[a.calendarItemIdentifier]
                    let ib = orderIndex[b.calendarItemIdentifier]
                    if let ia, let ib { return ia < ib }
                    if ia != nil && ib == nil { return false } // New items appear at top
                    if ia == nil && ib != nil { return true }
                    
                    let pa = ReminderPriority(ekPriority: a.priority).sortRank
                    let pb = ReminderPriority(ekPriority: b.priority).sortRank
                    if pa != pb { return pa < pb }
                    let da = a.dueDateComponents?.date ?? .distantFuture
                    let db = b.dueDateComponents?.date ?? .distantFuture
                    if da != db { return da < db }
                    let ca = a.creationDate ?? .distantPast
                    let cb = b.creationDate ?? .distantPast
                    return ca > cb
                }
                self.reminders = items
                self.isLoading = false
            }
        }
        
        let sharedIds = Set(UserDefaults.standard.stringArray(forKey: sharedCalendarsKey) ?? [])
        self.isCurrentListShared = sharedIds.contains(selectedCalendarId)
        
        // Also fetch reminders completed today in this list for real team & individual ratios
        let startOfToday = Calendar.current.startOfDay(for: Date())
        let completedPred = eventStore.predicateForCompletedReminders(
            withCompletionDateStarting: startOfToday,
            ending: nil,
            calendars: targetCalendars
        )
        eventStore.fetchReminders(matching: completedPred) { [weak self] completed in
            Task { @MainActor in
                guard let self else { return }
                let doneItems = completed ?? []
                self.completedTodayCount = doneItems.count
                if !self.isCurrentListShared {
                    // Solo list: all completed items belong to you
                    self.myCompletedTodayCount = doneItems.count
                    self.friendCompletedTodayCount = 0
                } else {
                    let myIds = self.loadMyCompletedIdsToday()
                    let baselineIds = Set(UserDefaults.standard.stringArray(forKey: self.knownBaselineKey) ?? [])
                    let myCount = doneItems.filter { myIds.contains($0.calendarItemIdentifier) || baselineIds.contains($0.calendarItemIdentifier) }.count
                    let friendCount = max(0, doneItems.count - myCount)
                    self.myCompletedTodayCount = myCount
                    self.friendCompletedTodayCount = friendCount
                }
            }
        }
    }
    
    func toggleCurrentListShared() {
        guard !selectedCalendarId.isEmpty else { return }
        var sharedIds = Set(UserDefaults.standard.stringArray(forKey: sharedCalendarsKey) ?? [])
        if sharedIds.contains(selectedCalendarId) {
            sharedIds.remove(selectedCalendarId)
            isCurrentListShared = false
            showToast("已切換為個人清單模式")
        } else {
            sharedIds.insert(selectedCalendarId)
            isCurrentListShared = true
            // Snapshot any already-completed items today as baseline so old completions aren't wrongly credited to friend
            let targetCalendars: [EKCalendar]? = selectedCalendar.map { [$0] }
            let startOfToday = Calendar.current.startOfDay(for: Date())
            let pred = eventStore.predicateForCompletedReminders(withCompletionDateStarting: startOfToday, ending: nil, calendars: targetCalendars)
            eventStore.fetchReminders(matching: pred) { [weak self] done in
                Task { @MainActor in
                    guard let self else { return }
                    var baseline = Set(UserDefaults.standard.stringArray(forKey: self.knownBaselineKey) ?? [])
                    for r in (done ?? []) { baseline.insert(r.calendarItemIdentifier) }
                    UserDefaults.standard.set(Array(baseline), forKey: self.knownBaselineKey)
                    self.loadData()
                }
            }
            showToast("已開啟雙人共用模式")
        }
        UserDefaults.standard.set(Array(sharedIds), forKey: sharedCalendarsKey)
        loadData()
    }
    
    private func todayStamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }
    
    private func loadMyCompletedIdsToday() -> Set<String> {
        let today = todayStamp()
        if UserDefaults.standard.string(forKey: myCompletedDateKey) != today {
            UserDefaults.standard.set(today, forKey: myCompletedDateKey)
            UserDefaults.standard.set([String](), forKey: myCompletedKey)
            return []
        }
        let arr = UserDefaults.standard.stringArray(forKey: myCompletedKey) ?? []
        return Set(arr)
    }
    
    private func recordMyCompletedId(_ id: String) {
        var ids = loadMyCompletedIdsToday()
        ids.insert(id)
        UserDefaults.standard.set(Array(ids), forKey: myCompletedKey)
    }
    
    var filteredReminders: [EKReminder] {
        guard filterTodayOnly else { return reminders }
        let cal = Calendar.current
        let endOfToday = cal.date(bySettingHour: 23, minute: 59, second: 59, of: Date()) ?? Date()
        return reminders.filter { rem in
            guard let due = rem.dueDateComponents?.date else { return false }
            return due <= endOfToday
        }
    }
    
    var displayedReminders: [EKReminder] {
        let base = filteredReminders
        return topThreeOnly ? Array(base.prefix(3)) : base
    }
    
    var hiddenCount: Int {
        max(0, filteredReminders.count - displayedReminders.count)
    }
    
    @discardableResult
    func createList(title: String, color: NSColor = .systemBlue) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        guard hasAccess else {
            requestAccess()
            return false
        }
        
        let newCal = EKCalendar(for: .reminder, eventStore: eventStore)
        newCal.title = trimmed
        newCal.cgColor = color.cgColor
        
        if let source = selectedCalendar?.source
            ?? eventStore.defaultCalendarForNewReminders()?.source
            ?? eventStore.sources.first(where: { $0.sourceType == .calDAV })
            ?? eventStore.sources.first(where: { $0.sourceType == .local })
            ?? eventStore.sources.first {
            newCal.source = source
        } else {
            showToast("找不到可用的 iCloud／本機帳戶來源")
            return false
        }
        
        do {
            try eventStore.saveCalendar(newCal, commit: true)
            selectedCalendarId = newCal.calendarIdentifier
            loadData()
            showToast("已建立清單「\(trimmed)」")
            return true
        } catch {
            showToast("建立清單失敗：\(error.localizedDescription)")
            return false
        }
    }
    
    @discardableResult
    func addReminder(title: String, dueToday: Bool, priority: ReminderPriority = .none) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        guard hasAccess else {
            requestAccess()
            return false
        }
        guard let calendar = selectedCalendar else {
            showToast("找不到可用的提醒事項清單")
            return false
        }
        
        let reminder = EKReminder(eventStore: eventStore)
        reminder.title = trimmed
        reminder.calendar = calendar
        reminder.priority = priority.rawValue
        
        if dueToday {
            let comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
            reminder.dueDateComponents = comps
        }
        
        do {
            try eventStore.save(reminder, commit: true)
            showToast("已加入「\(calendar.title)」")
            loadData()
            return true
        } catch {
            showToast("儲存失敗：\(error.localizedDescription)")
            return false
        }
    }
    
    func loadCustomOrder(for calendarId: String) -> [String] {
        guard !calendarId.isEmpty,
              let dict = UserDefaults.standard.dictionary(forKey: customOrderKey) as? [String: [String]] else {
            return []
        }
        return dict[calendarId] ?? []
    }
    
    private func saveCurrentOrder() {
        guard !selectedCalendarId.isEmpty else { return }
        var dict = (UserDefaults.standard.dictionary(forKey: customOrderKey) as? [String: [String]]) ?? [:]
        dict[selectedCalendarId] = reminders.map { $0.calendarItemIdentifier }
        UserDefaults.standard.set(dict, forKey: customOrderKey)
    }
    
    func moveReminder(_ reminder: EKReminder, direction: Int) {
        guard let idx = reminders.firstIndex(where: { $0.calendarItemIdentifier == reminder.calendarItemIdentifier }) else { return }
        let target = idx + direction
        guard target >= 0, target < reminders.count else { return }
        reminders.swapAt(idx, target)
        saveCurrentOrder()
    }
    
    func moveReminder(fromId: String, toId: String) {
        guard fromId != toId,
              let fromIdx = reminders.firstIndex(where: { $0.calendarItemIdentifier == fromId }),
              let toIdx = reminders.firstIndex(where: { $0.calendarItemIdentifier == toId }) else { return }
        let item = reminders.remove(at: fromIdx)
        reminders.insert(item, at: toIdx)
        saveCurrentOrder()
    }
    
    func resetToPriorityOrder() {
        guard !selectedCalendarId.isEmpty else { return }
        var dict = (UserDefaults.standard.dictionary(forKey: customOrderKey) as? [String: [String]]) ?? [:]
        dict.removeValue(forKey: selectedCalendarId)
        UserDefaults.standard.set(dict, forKey: customOrderKey)
        loadData()
        showToast("已按優先級重排")
    }
    
    func cyclePriority(_ reminder: EKReminder) {
        let current = ReminderPriority(ekPriority: reminder.priority)
        let next = current.next
        reminder.priority = next.rawValue
        do {
            try eventStore.save(reminder, commit: true)
            // Clear custom manual order for this list so priority change immediately re-ranks the item
            if !selectedCalendarId.isEmpty {
                var dict = (UserDefaults.standard.dictionary(forKey: customOrderKey) as? [String: [String]]) ?? [:]
                dict.removeValue(forKey: selectedCalendarId)
                UserDefaults.standard.set(dict, forKey: customOrderKey)
            }
            showToast(next == .none ? "已取消優先級" : "優先級：\(next.label) \(next.symbol)")
            loadData()
        } catch {
            showToast("更新優先級失敗：\(error.localizedDescription)")
        }
    }
    
    func toggleComplete(_ reminder: EKReminder) {
        reminder.isCompleted = true
        reminder.completionDate = Date()
        do {
            try eventStore.save(reminder, commit: true)
            recordMyCompletedId(reminder.calendarItemIdentifier)
            reminders.removeAll { $0.calendarItemIdentifier == reminder.calendarItemIdentifier }
            completedTodayCount += 1
            myCompletedTodayCount += 1
            justCompletedPulse = true
            showToast("已完成 ✓")
            Task {
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                self.justCompletedPulse = false
            }
        } catch {
            showToast("更新失敗：\(error.localizedDescription)")
        }
    }
    
    func updateDetails(_ reminder: EKReminder, title: String, assignee: ReminderAssignee, notesBody: String) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty {
            reminder.title = trimmedTitle
        }
        reminder.notes = ReminderAssignee.compose(assignee: assignee, body: notesBody)
        do {
            try eventStore.save(reminder, commit: true)
            showToast("已儲存 ✓")
            loadData()
        } catch {
            showToast("儲存失敗：\(error.localizedDescription)")
        }
    }
    
    func deleteReminder(_ reminder: EKReminder) {
        do {
            try eventStore.remove(reminder, commit: true)
            reminders.removeAll { $0.calendarItemIdentifier == reminder.calendarItemIdentifier }
            showToast("已刪除")
        } catch {
            showToast("刪除失敗：\(error.localizedDescription)")
        }
    }
    
    private func showToast(_ msg: String) {
        statusMessage = msg
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if self.statusMessage == msg {
                self.statusMessage = nil
            }
        }
    }
}

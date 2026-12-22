import SwiftUI
import EventKit
import AppKit
import UniformTypeIdentifiers

// MARK: - Nook / Hanami Warm Cream Palette
private enum WarmPalette {
    static let bgTop       = Color(red: 1.00, green: 0.980, blue: 0.957) // #fffaf4
    static let bgMid       = Color(red: 1.00, green: 0.992, blue: 0.976) // #fffdf9
    static let bgBottom    = Color(red: 0.976, green: 0.953, blue: 0.910) // #f9f3e8
    static let surface     = Color(red: 1.00, green: 0.992, blue: 0.976) // #fffdf9
    static let soft        = Color(red: 1.00, green: 0.973, blue: 0.937) // #fff8ef
    static let border      = Color(red: 0.918, green: 0.835, blue: 0.725) // #ead5b9
    static let divider     = Color(red: 0.941, green: 0.894, blue: 0.831) // #f0e4d4
    static let ink         = Color(red: 0.294, green: 0.251, blue: 0.212) // #4b4036
    static let head        = Color(red: 0.349, green: 0.294, blue: 0.243) // #594b3e
    static let sub         = Color(red: 0.596, green: 0.541, blue: 0.490) // #988a7d
    static let eyebrow     = Color(red: 0.643, green: 0.553, blue: 0.447) // #a48d72
    static let accent      = Color(red: 0.843, green: 0.553, blue: 0.192) // #d78d31
    static let accentLight = Color(red: 0.902, green: 0.643, blue: 0.243) // #e6a43e
    static let tile        = Color(red: 1.00, green: 0.941, blue: 0.831) // #fff0d4
    static let seg         = Color(red: 1.00, green: 0.835, blue: 0.604) // #ffd59a
    static let segText     = Color(red: 0.420, green: 0.290, blue: 0.133) // #6b4a22
    static let okBg        = Color(red: 0.863, green: 0.925, blue: 0.875) // #dcecdf
    static let ok          = Color(red: 0.188, green: 0.357, blue: 0.235) // #305b3c
    static let okSolid     = Color(red: 0.337, green: 0.490, blue: 0.396) // #567d65
    static let errBg       = Color(red: 1.00, green: 0.922, blue: 0.910) // #ffebe8
    static let err         = Color(red: 0.584, green: 0.220, blue: 0.173) // #95382c
    static let pendBg      = Color(red: 1.00, green: 0.941, blue: 0.816) // #fff0d0
    static let pend        = Color(red: 0.541, green: 0.353, blue: 0.071) // #8a5a12
}

// MARK: - Avatar Loader & Persistence
private enum AvatarStorage {
    static let myKey = "QuickReminders.myAvatar"
    static let friendKey = "QuickReminders.friendAvatar"
    static let presets = ["duckling", "panda", "polarbear", "frog", "koala", "pig", "alpaca", "hibi"]
    
    static func get(for key: String, fallback: String) -> String {
        UserDefaults.standard.string(forKey: key) ?? fallback
    }
    
    static func set(_ value: String, for key: String) {
        UserDefaults.standard.set(value, forKey: key)
    }
    
    static func loadImage(_ identifier: String) -> (image: NSImage?, isCustomPhoto: Bool) {
        if identifier.hasPrefix("file:") {
            let path = String(identifier.dropFirst(5))
            return (NSImage(contentsOfFile: path), true)
        }
        if let url = Bundle.main.url(forResource: identifier, withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return (img, false)
        }
        let fallbackPath = "/Users/kikiusausa/Downloads/QuickReminders/Resources/\(identifier).png"
        return (NSImage(contentsOfFile: fallbackPath), false)
    }
    
    @MainActor
    static func pickCustomPhoto(slot: String) -> String? {
        let panel = NSOpenPanel()
        panel.title = "揀選頭像圖片"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let srcURL = panel.url else { return nil }
        
        let supportDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("QuickReminders", isDirectory: true)
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        let ext = srcURL.pathExtension.isEmpty ? "png" : srcURL.pathExtension
        let dstURL = supportDir.appendingPathComponent("avatar_\(slot)_\(Int(Date().timeIntervalSince1970)).\(ext)")
        try? FileManager.default.copyItem(at: srcURL, to: dstURL)
        return "file:\(dstURL.path)"
    }
}

// MARK: - Editorial Mountain Ridge Hero (Design 10 + Independent Share Ratios)
private struct EditorialRidgeHeroView: View {
    let hasAccess: Bool
    let isSharedMode: Bool
    let isNudging: Bool
    let teamRatio: Double
    let myRatio: Double
    let friendRatio: Double
    let doneCount: Int
    let totalCount: Int
    let myDone: Int
    let friendDone: Int
    let remainingCount: Int
    let myAvatarId: String
    let friendAvatarId: String
    let onTapMyAvatar: () -> Void
    let onTapFriendAvatar: () -> Void
    let onToggleSharedMode: () -> Void
    
    /// Evaluates a smooth cubic-like S-curve mountain ridge from (0, h*0.88) to (w, h*0.24)
    private func ridgePoint(t: Double, size: CGSize) -> CGPoint {
        let clamped = min(1.0, max(0.0, t))
        let x = 22 + clamped * (size.width - 46)
        let ease = clamped * clamped * (3.0 - 2.0 * clamped)
        let y = size.height * 0.86 - ease * (size.height * 0.62)
        return CGPoint(x: x, y: y)
    }
    
    @ViewBuilder
    private func avatarSprite(id: String, size: CGFloat, borderColor: Color) -> some View {
        let loaded = AvatarStorage.loadImage(id)
        if let nsImg = loaded.image {
            if loaded.isCustomPhoto {
                Image(nsImage: nsImg)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(borderColor, lineWidth: 2))
                    .shadow(color: WarmPalette.ink.opacity(0.18), radius: 2, y: 1)
            } else {
                Image(nsImage: nsImg)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .shadow(color: WarmPalette.ink.opacity(0.16), radius: 2, y: 1)
            }
        }
    }
    
    var body: some View {
        let pct = Int(round(teamRatio * 100))
        let rawMeT = hasAccess ? myRatio : 0.08
        let rawFrT = hasAccess ? friendRatio : 0.02
        let meT: Double = rawMeT
        let frT: Double = abs(rawMeT - rawFrT) < 0.16
            ? (rawFrT >= 0.16 ? rawFrT - 0.16 : min(1.0, rawFrT + 0.16))
            : rawFrT
        
        ZStack {
            WarmPalette.surface
            
            GeometryReader { geo in
                let size = geo.size
                
                Path { p in
                    p.move(to: CGPoint(x: 0, y: size.height))
                    p.addLine(to: CGPoint(x: 0, y: size.height * 0.88))
                    let steps = 48
                    for i in 0...steps {
                        let t = Double(i) / Double(steps)
                        p.addLine(to: ridgePoint(t: t, size: size))
                    }
                    p.addLine(to: CGPoint(x: size.width, y: size.height * 0.24))
                    p.addLine(to: CGPoint(x: size.width, y: size.height))
                    p.closeSubpath()
                }
                .fill(WarmPalette.soft)
                
                Path { p in
                    let steps = 48
                    for i in 0...steps {
                        let t = Double(i) / Double(steps)
                        let pt = ridgePoint(t: t, size: size)
                        if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                    }
                }
                .stroke(WarmPalette.head.opacity(0.65), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                
                if teamRatio > 0.01 {
                    Path { p in
                        let steps = 40
                        for i in 0...steps {
                            let t = (Double(i) / Double(steps)) * teamRatio
                            let pt = ridgePoint(t: t, size: size)
                            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                        }
                    }
                    .stroke(WarmPalette.accent, style: StrokeStyle(lineWidth: 3.0, lineCap: .round))
                }
                
                let summit = ridgePoint(t: 1.0, size: size)
                Circle()
                    .fill(WarmPalette.okSolid)
                    .frame(width: 7, height: 7)
                    .position(summit)
                
                // Friend avatar (only shown when this list is in Shared Co-op mode)
                if isSharedMode {
                    let frPt = ridgePoint(t: frT, size: size)
                    Button(action: onTapFriendAvatar) {
                        avatarSprite(id: friendAvatarId, size: 30, borderColor: WarmPalette.okSolid)
                    }
                    .buttonStyle(.plain)
                    .help("點按更換朋友頭像")
                    .position(x: frPt.x, y: frPt.y - 14)
                    .animation(.spring(response: 0.45, dampingFraction: 0.78), value: frT)
                }
                
                // My avatar (hops up with speech bubble when nudging!)
                let mePt = ridgePoint(t: isSharedMode ? meT : (hasAccess ? teamRatio : 0.08), size: size)
                ZStack {
                    if isNudging {
                        Text(remainingCount > 0 ? "仲有 \(remainingCount) 件事，返嚟啦！" : "全部搞掂啦！")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(WarmPalette.segText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(WarmPalette.seg))
                            .overlay(Capsule().strokeBorder(WarmPalette.accent.opacity(0.6), lineWidth: 1))
                            .shadow(color: WarmPalette.ink.opacity(0.12), radius: 4, y: 2)
                            .offset(y: -30)
                            .transition(.scale.combined(with: .opacity))
                    }
                    Button(action: onTapMyAvatar) {
                        avatarSprite(id: myAvatarId, size: isNudging ? 36 : 32, borderColor: WarmPalette.accent)
                    }
                    .buttonStyle(.plain)
                    .help("點按更換我的頭像")
                }
                .position(x: min(max(mePt.x, 56), size.width - 56), y: mePt.y - (isNudging ? 23 : 15))
                .animation(.spring(response: 0.35, dampingFraction: 0.55), value: isNudging)
                .animation(.spring(response: 0.45, dampingFraction: 0.78), value: isSharedMode ? meT : teamRatio)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            
            VStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(hasAccess ? "\(pct)%" : "--%")
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .foregroundStyle(WarmPalette.head)
                            .tracking(-0.5)
                        
                        if hasAccess {
                            Text(isSharedMode ? "已完成 \(doneCount)/\(totalCount) · 我 \(myDone) · 友 \(friendDone)" : "已完成 \(doneCount)/\(totalCount) 項")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(WarmPalette.sub)
                        } else {
                            Text("授權後顯示即時比率")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(WarmPalette.sub)
                        }
                    }
                    
                    Spacer()
                    
                    Button(action: onToggleSharedMode) {
                        HStack(spacing: 4) {
                            if isSharedMode {
                                Circle()
                                    .fill(Color(red: 0.416, green: 0.655, blue: 0.490))
                                    .frame(width: 6, height: 6)
                            }
                            Image(systemName: isSharedMode ? "person.2.fill" : "person.fill")
                                .font(.system(size: 8.5, weight: .semibold))
                            Text(isSharedMode ? "雙人共用" : "個人模式")
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .foregroundStyle(isSharedMode ? WarmPalette.ok : WarmPalette.sub)
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(isSharedMode ? WarmPalette.okBg : WarmPalette.soft))
                        .overlay(Capsule().strokeBorder(isSharedMode ? Color.clear : WarmPalette.border, lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .help(isSharedMode ? "目前為雙人共用模式（點按切換回個人模式）" : "目前為個人清單模式（點按開啟雙人共用顯示）")
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                
                Spacer()
            }
        }
        .frame(height: 126)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(WarmPalette.border, lineWidth: 1)
        )
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Main View
struct QuickRemindersView: View {
    @ObservedObject var manager: RemindersManager
    @Binding var isPinned: Bool
    @Binding var nudgeMinutes: Int
    let isNudging: Bool
    let focusTrigger: UUID
    let onTestNudge: () -> Void
    let onClose: () -> Void
    let onQuit: () -> Void
    
    @State private var newTaskTitle: String = ""
    @State private var dueToday: Bool = true
    @State private var newTaskPriority: ReminderPriority = .none
    @State private var completingIds: Set<String> = []
    @State private var expandedReminderId: String? = nil
    @State private var isCreatingList: Bool = false
    @State private var newListName: String = ""
    @State private var selectedColorIndex: Int = 0
    @State private var showAvatarPicker: Bool = false
    @State private var editingFriendAvatar: Bool = false
    @State private var myAvatarId: String = AvatarStorage.get(for: AvatarStorage.myKey, fallback: "duckling")
    @State private var friendAvatarId: String = AvatarStorage.get(for: AvatarStorage.friendKey, fallback: "panda")
    @FocusState private var isInputFocused: Bool
    @FocusState private var isNewListFocused: Bool
    
    private let listColors: [(name: String, color: NSColor)] = [
        ("琥珀", NSColor(calibratedRed: 0.84, green: 0.55, blue: 0.19, alpha: 1)),
        ("藍", .systemBlue),
        ("綠", .systemGreen),
        ("紫", .systemPurple),
        ("粉紅", .systemPink),
        ("紅", .systemRed)
    ]
    
    private var totalTasksToday: Int {
        manager.completedTodayCount + manager.filteredReminders.count
    }
    
    private var teamRatio: Double {
        guard manager.hasAccess else { return 0.0 }
        let total = totalTasksToday
        if total == 0 { return 1.0 }
        return min(1.0, Double(manager.completedTodayCount) / Double(total))
    }
    
    private var myShareRatio: Double {
        guard manager.hasAccess else { return 0.08 }
        let total = totalTasksToday
        if total == 0 { return 1.0 }
        return min(1.0, Double(manager.myCompletedTodayCount) / Double(total))
    }
    
    private var friendShareRatio: Double {
        guard manager.hasAccess else { return 0.02 }
        let total = totalTasksToday
        if total == 0 { return 1.0 }
        return min(1.0, Double(manager.friendCompletedTodayCount) / Double(total))
    }
    
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [WarmPalette.bgTop, WarmPalette.bgMid, WarmPalette.bgBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 0) {
                headerBar
                    .fixedSize(horizontal: false, vertical: true)
                if isCreatingList {
                    Rectangle().fill(WarmPalette.divider).frame(height: 1)
                    newListBar
                        .fixedSize(horizontal: false, vertical: true)
                }
                EditorialRidgeHeroView(
                    hasAccess: manager.hasAccess,
                    isSharedMode: manager.isCurrentListShared,
                    isNudging: isNudging,
                    teamRatio: teamRatio,
                    myRatio: myShareRatio,
                    friendRatio: friendShareRatio,
                    doneCount: manager.completedTodayCount,
                    totalCount: totalTasksToday,
                    myDone: manager.myCompletedTodayCount,
                    friendDone: manager.friendCompletedTodayCount,
                    remainingCount: manager.filteredReminders.count,
                    myAvatarId: myAvatarId,
                    friendAvatarId: friendAvatarId,
                    onTapMyAvatar: {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            editingFriendAvatar = false
                            showAvatarPicker.toggle()
                        }
                    },
                    onTapFriendAvatar: {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            editingFriendAvatar = true
                            showAvatarPicker.toggle()
                        }
                    },
                    onToggleSharedMode: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            manager.toggleCurrentListShared()
                        }
                    }
                )
                quickAddBar
                    .fixedSize(horizontal: false, vertical: true)
                contentBody
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                Rectangle().fill(WarmPalette.divider).frame(height: 1)
                footerBar
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            if showAvatarPicker {
                VStack(spacing: 0) {
                    Spacer().frame(height: 46)
                    avatarPickerBar
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(WarmPalette.border, lineWidth: 1.2)
                        )
                        .shadow(color: WarmPalette.ink.opacity(0.16), radius: 14, y: 6)
                        .padding(.horizontal, 12)
                    Spacer()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(WarmPalette.border, lineWidth: 1.2)
        )
        .onChange(of: focusTrigger) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isInputFocused = true
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                isInputFocused = true
            }
        }
        .onExitCommand {
            if !isPinned {
                onClose()
            } else {
                isInputFocused = false
            }
        }
    }
    
    // MARK: Header
    private var headerBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "checklist")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(WarmPalette.accent)
            
            if manager.calendars.isEmpty {
                Text("提醒事項")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(WarmPalette.head)
            } else {
                Menu {
                    ForEach(manager.calendars, id: \.calendarIdentifier) { cal in
                        Button {
                            manager.selectedCalendarId = cal.calendarIdentifier
                            manager.loadData()
                        } label: {
                            HStack {
                                Text(cal.title)
                                if cal.calendarIdentifier == manager.selectedCalendarId {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                    Divider()
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            isCreatingList = true
                            newListName = ""
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            isNewListFocused = true
                        }
                    } label: {
                        Label("新增清單…", systemImage: "folder.badge.plus")
                    }
                    Button {
                        manager.resetToPriorityOrder()
                    } label: {
                        Label("按優先級自動重排", systemImage: "arrow.up.arrow.down")
                    }
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            editingFriendAvatar = false
                            showAvatarPicker = true
                        }
                    } label: {
                        Label("自訂我／朋友頭像…", systemImage: "person.crop.circle")
                    }
                    Divider()
                    Menu("防走神定時彈出：\(nudgeMinutes == 0 ? "關閉" : "每 \(nudgeMinutes) 分鐘")") {
                        ForEach([1, 5, 15, 30, 0], id: \.self) { mins in
                            Button {
                                nudgeMinutes = mins
                            } label: {
                                HStack {
                                    Text(mins == 0 ? "關閉" : "每 \(mins) 分鐘彈出提醒")
                                    if nudgeMinutes == mins { Image(systemName: "checkmark") }
                                }
                            }
                        }
                        Divider()
                        Button("立即試彈一次") {
                            onTestNudge()
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color(cgColor: manager.selectedCalendar?.cgColor ?? NSColor.systemOrange.cgColor))
                            .frame(width: 7, height: 7)
                        Text(manager.selectedCalendar?.title ?? "預設清單")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(WarmPalette.head)
                            .lineLimit(1)
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            
            Spacer()
            
            // Top 3 focus toggle
            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    manager.topThreeOnly.toggle()
                }
            } label: {
                Text(manager.topThreeOnly ? "Top 3" : "全部")
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(
                        Capsule()
                            .fill(manager.topThreeOnly ? WarmPalette.seg : WarmPalette.surface)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(manager.topThreeOnly ? WarmPalette.accent.opacity(0.45) : WarmPalette.border, lineWidth: 1)
                    )
                    .foregroundStyle(manager.topThreeOnly ? WarmPalette.segText : WarmPalette.sub)
            }
            .buttonStyle(.plain)
            .help(manager.topThreeOnly ? "只顯示最優先 3 項（點按展開全部）" : "顯示全部待辦（點按切回 Top 3）")
            
            // Pin / Always-on-top button
            Button {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    isPinned.toggle()
                }
            } label: {
                Image(systemName: isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(isPinned ? WarmPalette.accent : WarmPalette.sub)
                    .frame(width: 24, height: 24)
                    .background(
                        Circle()
                            .fill(isPinned ? WarmPalette.tile : Color.clear)
                    )
            }
            .buttonStyle(.plain)
            .help(isPinned ? "已釘選置頂（點按取消）" : "釘選置頂於所有視窗最面")
            
            // Refresh
            Button {
                manager.loadData()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WarmPalette.sub)
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .help("重新整理")
        }
        .padding(.horizontal, 16)
        .padding(.top, 13)
        .padding(.bottom, 10)
    }
    
    // MARK: Avatar Picker Bar
    private var avatarPickerBar: some View {
        let activeId = editingFriendAvatar ? friendAvatarId : myAvatarId
        return VStack(spacing: 8) {
            HStack(spacing: 6) {
                Button {
                    editingFriendAvatar = false
                } label: {
                    Text("我的頭像")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(!editingFriendAvatar ? WarmPalette.seg : WarmPalette.surface))
                        .foregroundStyle(!editingFriendAvatar ? WarmPalette.segText : WarmPalette.sub)
                }
                .buttonStyle(.plain)
                
                Button {
                    editingFriendAvatar = true
                } label: {
                    Text("朋友頭像")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(editingFriendAvatar ? WarmPalette.okBg : WarmPalette.surface))
                        .foregroundStyle(editingFriendAvatar ? WarmPalette.ok : WarmPalette.sub)
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Button {
                    let slot = editingFriendAvatar ? "friend" : "me"
                    if let saved = AvatarStorage.pickCustomPhoto(slot: slot) {
                        if editingFriendAvatar {
                            friendAvatarId = saved
                            AvatarStorage.set(saved, for: AvatarStorage.friendKey)
                        } else {
                            myAvatarId = saved
                            AvatarStorage.set(saved, for: AvatarStorage.myKey)
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "photo")
                            .font(.system(size: 10, weight: .semibold))
                        Text("揀相片")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(WarmPalette.head)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(WarmPalette.surface))
                    .overlay(Capsule().strokeBorder(WarmPalette.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        showAvatarPicker = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(WarmPalette.sub)
                }
                .buttonStyle(.plain)
            }
            
            HStack(spacing: 6) {
                ForEach(AvatarStorage.presets, id: \.self) { name in
                    let isSelected = activeId == name
                    Button {
                        if editingFriendAvatar {
                            friendAvatarId = name
                            AvatarStorage.set(name, for: AvatarStorage.friendKey)
                        } else {
                            myAvatarId = name
                            AvatarStorage.set(name, for: AvatarStorage.myKey)
                        }
                    } label: {
                        let loaded = AvatarStorage.loadImage(name)
                        ZStack {
                            Circle()
                                .fill(isSelected ? WarmPalette.tile : WarmPalette.surface)
                                .overlay(
                                    Circle().strokeBorder(isSelected ? WarmPalette.accent : WarmPalette.border, lineWidth: isSelected ? 1.8 : 1)
                                )
                            if let img = loaded.image {
                                Image(nsImage: img)
                                    .resizable()
                                    .interpolation(.high)
                                    .scaledToFit()
                                    .frame(width: 26, height: 26)
                            }
                        }
                        .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(WarmPalette.surface)
    }
    
    // MARK: New List Bar
    private var newListBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "folder.badge.plus")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WarmPalette.accent)
                TextField("新清單名稱", text: $newListName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(WarmPalette.ink)
                    .focused($isNewListFocused)
                    .onSubmit {
                        submitNewList()
                    }
                Button("建立") {
                    submitNewList()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(WarmPalette.segText)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(WarmPalette.seg))
                .disabled(newListName.trimmingCharacters(in: .whitespaces).isEmpty)
                
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        isCreatingList = false
                        newListName = ""
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(WarmPalette.sub)
                }
                .buttonStyle(.plain)
            }
            
            HStack(spacing: 8) {
                Text("顏色")
                    .font(.system(size: 11))
                    .foregroundStyle(WarmPalette.sub)
                ForEach(listColors.indices, id: \.self) { idx in
                    Button {
                        selectedColorIndex = idx
                    } label: {
                        Circle()
                            .fill(Color(nsColor: listColors[idx].color))
                            .frame(width: 14, height: 14)
                            .overlay(
                                Circle()
                                    .strokeBorder(WarmPalette.head.opacity(selectedColorIndex == idx ? 0.85 : 0), lineWidth: 1.5)
                                    .padding(-2)
                            )
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(WarmPalette.tile.opacity(0.6))
    }
    
    private func submitNewList() {
        let color = listColors[selectedColorIndex].color
        if manager.createList(title: newListName, color: color) {
            withAnimation(.easeInOut(duration: 0.15)) {
                isCreatingList = false
                newListName = ""
            }
            isInputFocused = true
        }
    }
    
    // MARK: Quick Add Bar
    private var quickAddBar: some View {
        HStack(spacing: 6) {
            TextField("新增提醒", text: $newTaskTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(WarmPalette.ink)
                .focused($isInputFocused)
                .onSubmit {
                    submitNewTask()
                }
            
            Button {
                newTaskPriority = newTaskPriority.next
            } label: {
                Text(newTaskPriority == .none ? "優先" : newTaskPriority.symbol)
                    .font(.system(size: 10.5, weight: newTaskPriority == .none ? .medium : .heavy))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(priorityBg(newTaskPriority)))
                    .foregroundStyle(priorityFg(newTaskPriority))
            }
            .buttonStyle(.plain)
            .help("點按設定優先級：無 → 高 !!! → 中 !! → 低 !")
            
            Button {
                dueToday.toggle()
            } label: {
                Text("今日")
                    .font(.system(size: 10.5, weight: .semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(dueToday ? WarmPalette.tile : WarmPalette.soft))
                    .foregroundStyle(dueToday ? WarmPalette.pend : WarmPalette.sub)
            }
            .buttonStyle(.plain)
            .help(dueToday ? "新增時自動設為今日" : "不設到期日")
            
            Button {
                submitNewTask()
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(newTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty ? WarmPalette.border : WarmPalette.accent)
            }
            .buttonStyle(.plain)
            .disabled(newTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(WarmPalette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(WarmPalette.border, lineWidth: 1)
        )
        .padding(.horizontal, 14)
        .padding(.top, 11)
        .padding(.bottom, 8)
    }
    
    private func priorityBg(_ p: ReminderPriority) -> Color {
        switch p {
        case .high: return WarmPalette.errBg
        case .medium: return WarmPalette.pendBg
        case .low: return WarmPalette.okBg
        case .none: return WarmPalette.soft
        }
    }
    
    private func priorityFg(_ p: ReminderPriority) -> Color {
        switch p {
        case .high: return WarmPalette.err
        case .medium: return WarmPalette.pend
        case .low: return WarmPalette.ok
        case .none: return WarmPalette.sub
        }
    }
    
    // MARK: Content Body
    @ViewBuilder
    private var contentBody: some View {
        if !manager.hasAccess {
            VStack(spacing: 10) {
                Spacer()
                HStack(spacing: 8) {
                    Button {
                        manager.requestAccess()
                    } label: {
                        Text("連接 Apple 提醒事項")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(WarmPalette.segText)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                            .background(
                                Capsule().fill(
                                    LinearGradient(colors: [Color(red: 0.976, green: 0.839, blue: 0.639), Color(red: 0.918, green: 0.733, blue: 0.502)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                )
                            )
                            .overlay(Capsule().strokeBorder(WarmPalette.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    
                    if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
                        Button("系統設定") {
                            manager.openSystemSettings()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WarmPalette.sub)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(WarmPalette.surface))
                        .overlay(Capsule().strokeBorder(WarmPalette.border, lineWidth: 1))
                    }
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if manager.displayedReminders.isEmpty {
            VStack(spacing: 6) {
                Spacer()
                Text("暫無待辦")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(WarmPalette.sub)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(manager.displayedReminders.enumerated()), id: \.element.calendarItemIdentifier) { index, reminder in
                        ReminderRow(
                            reminder: reminder,
                            canMoveUp: index > 0,
                            canMoveDown: index < manager.displayedReminders.count - 1,
                            isCompleting: completingIds.contains(reminder.calendarItemIdentifier),
                            isExpanded: expandedReminderId == reminder.calendarItemIdentifier,
                            onToggleExpand: {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    if expandedReminderId == reminder.calendarItemIdentifier {
                                        expandedReminderId = nil
                                    } else {
                                        expandedReminderId = reminder.calendarItemIdentifier
                                    }
                                }
                            },
                            onSaveDetails: { title, assignee, body in
                                manager.updateDetails(reminder, title: title, assignee: assignee, notesBody: body)
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    expandedReminderId = nil
                                }
                            },
                            onComplete: {
                                let id = reminder.calendarItemIdentifier
                                completingIds.insert(id)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                                    manager.toggleComplete(reminder)
                                    completingIds.remove(id)
                                }
                            },
                            onCyclePriority: {
                                manager.cyclePriority(reminder)
                            },
                            onMoveUp: {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    manager.moveReminder(reminder, direction: -1)
                                }
                            },
                            onMoveDown: {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    manager.moveReminder(reminder, direction: 1)
                                }
                            },
                            onDelete: {
                                manager.deleteReminder(reminder)
                            }
                        )
                        .draggable(reminder.calendarItemIdentifier)
                        .dropDestination(for: String.self) { items, _ in
                            guard let draggedId = items.first else { return false }
                            withAnimation(.easeInOut(duration: 0.16)) {
                                manager.moveReminder(fromId: draggedId, toId: reminder.calendarItemIdentifier)
                            }
                            return true
                        }
                    }
                    
                    if manager.topThreeOnly && manager.hiddenCount > 0 {
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                manager.topThreeOnly = false
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text("仲有 \(manager.hiddenCount) 項待辦（展開全部）")
                                    .font(.system(size: 11.5, weight: .semibold))
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                            }
                            .foregroundStyle(WarmPalette.sub)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                    } else if !manager.topThreeOnly && manager.filteredReminders.count > 3 {
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                manager.topThreeOnly = true
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text("收合回 Top 3")
                                    .font(.system(size: 11.5, weight: .semibold))
                                Image(systemName: "chevron.up")
                                    .font(.system(size: 9, weight: .bold))
                            }
                            .foregroundStyle(WarmPalette.sub)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
        }
    }
    
    // MARK: Footer
    private var footerBar: some View {
        HStack(spacing: 8) {
            if let toast = manager.statusMessage {
                Text(toast)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WarmPalette.ok)
                    .transition(.opacity)
            } else {
                Text("⌘⇧T · \(manager.displayedReminders.count)/\(manager.filteredReminders.count)")
                    .font(.system(size: 11))
                    .foregroundStyle(WarmPalette.sub)
            }
            
            Spacer()
            
            Button {
                if let url = URL(string: "https://hanamiecho.com") {
                    NSWorkspace.shared.open(url)
                }
            } label: {
                HStack(spacing: 0) {
                    Text("Hanami")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(WarmPalette.head.opacity(0.8))
                    Text("Echo")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(WarmPalette.accent)
                }
            }
            .buttonStyle(.plain)
            .help("前往 HanamiEcho")
            
            Button {
                manager.openAppleRemindersApp()
            } label: {
                Image(systemName: "arrow.up.forward.app")
                    .font(.system(size: 11.5))
                    .foregroundStyle(WarmPalette.sub)
            }
            .buttonStyle(.plain)
            .help("開啟原生 Apple 提醒事項")
            
            Button {
                onQuit()
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 11.5))
                    .foregroundStyle(WarmPalette.sub)
            }
            .buttonStyle(.plain)
            .help("結束 QuickReminders")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(WarmPalette.surface.opacity(0.75))
    }
    
    private func submitNewTask() {
        let title = newTaskTitle
        if manager.addReminder(title: title, dueToday: dueToday, priority: newTaskPriority) {
            newTaskTitle = ""
            newTaskPriority = .none
            isInputFocused = true
        }
    }
}

// MARK: - Warm Cream Task Card Row (with Inline Details & Assignee)
private struct ReminderRow: View {
    let reminder: EKReminder
    let canMoveUp: Bool
    let canMoveDown: Bool
    let isCompleting: Bool
    let isExpanded: Bool
    let onToggleExpand: () -> Void
    let onSaveDetails: (String, ReminderAssignee, String) -> Void
    let onComplete: () -> Void
    let onCyclePriority: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onDelete: () -> Void
    
    @State private var isHovered: Bool = false
    @State private var draftTitle: String = ""
    @State private var draftAssignee: ReminderAssignee = .none
    @State private var draftNotes: String = ""
    
    private var parsed: (assignee: ReminderAssignee, body: String) {
        ReminderAssignee.parse(from: reminder.notes)
    }
    
    private var priority: ReminderPriority {
        ReminderPriority(ekPriority: reminder.priority)
    }
    
    private var priorityBg: Color {
        switch priority {
        case .high: return WarmPalette.errBg
        case .medium: return WarmPalette.pendBg
        case .low: return WarmPalette.okBg
        case .none: return WarmPalette.soft
        }
    }
    
    private var priorityFg: Color {
        switch priority {
        case .high: return WarmPalette.err
        case .medium: return WarmPalette.pend
        case .low: return WarmPalette.ok
        case .none: return WarmPalette.sub
        }
    }
    
    private var dueLabel: (text: String, isOverdue: Bool)? {
        guard let date = reminder.dueDateComponents?.date else { return nil }
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            return ("今日", false)
        } else if cal.isDateInTomorrow(date) {
            return ("明日", false)
        } else if date < cal.startOfDay(for: Date()) {
            let f = DateFormatter()
            f.dateFormat = "M/d"
            return (f.string(from: date), true)
        } else {
            let f = DateFormatter()
            f.dateFormat = "M/d"
            return (f.string(from: date), false)
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button(action: onComplete) {
                    ZStack {
                        Circle()
                            .fill(isCompleting ? WarmPalette.okSolid : WarmPalette.surface)
                            .frame(width: 19, height: 19)
                        Circle()
                            .strokeBorder(isCompleting ? WarmPalette.okSolid : WarmPalette.accent, lineWidth: 1.7)
                            .frame(width: 19, height: 19)
                        if isCompleting {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .buttonStyle(.plain)
                
                Button(action: onToggleExpand) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(reminder.title ?? "(無標題)")
                                .font(.system(size: 13, weight: .semibold))
                                .strikethrough(isCompleting)
                                .foregroundStyle(isCompleting ? WarmPalette.sub : WarmPalette.ink)
                                .lineLimit(2)
                            
                            if parsed.assignee != .none {
                                Text(parsed.assignee.shortLabel)
                                    .font(.system(size: 9.5, weight: .bold))
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(parsed.assignee == .me ? WarmPalette.tile : WarmPalette.okBg))
                                    .foregroundStyle(parsed.assignee == .me ? WarmPalette.pend : WarmPalette.ok)
                            }
                        }
                        if !isExpanded && !parsed.body.isEmpty {
                            Text(parsed.body)
                                .font(.system(size: 11))
                                .foregroundStyle(WarmPalette.sub)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("點按展開詳情備註與指派")
                
                // Always-visible 1-click Priority capsule
                Button(action: onCyclePriority) {
                    Text(priority == .none ? "!" : priority.symbol)
                        .font(.system(size: 10.5, weight: priority == .none ? .medium : .heavy))
                        .foregroundStyle(priorityFg)
                        .frame(minWidth: 22)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(priorityBg))
                }
                .buttonStyle(.plain)
                .help("點按快速切換優先級（高 !!! / 中 !! / 低 ! / 無）")
                
                if let due = dueLabel {
                    Text(due.text)
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule()
                                .fill(due.isOverdue ? WarmPalette.errBg : WarmPalette.tile)
                        )
                        .foregroundStyle(due.isOverdue ? WarmPalette.err : WarmPalette.pend)
                }
                
                if isHovered {
                    HStack(spacing: 2) {
                        if canMoveUp {
                            Button(action: onMoveUp) {
                                Image(systemName: "chevron.up")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(WarmPalette.sub)
                                    .frame(width: 16, height: 16)
                            }
                            .buttonStyle(.plain)
                            .help("上移一格")
                        }
                        if canMoveDown {
                            Button(action: onMoveDown) {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(WarmPalette.sub)
                                    .frame(width: 16, height: 16)
                            }
                            .buttonStyle(.plain)
                            .help("下移一格")
                        }
                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.system(size: 10.5))
                                .foregroundStyle(WarmPalette.err.opacity(0.8))
                                .frame(width: 16, height: 16)
                        }
                        .buttonStyle(.plain)
                        .help("刪除")
                    }
                }
            }
            
            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    Rectangle().fill(WarmPalette.divider).frame(height: 1)
                    
                    TextField("待辦標題", text: $draftTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WarmPalette.ink)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6.5)
                        .background(WarmPalette.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(WarmPalette.border, lineWidth: 0.9)
                        )
                    
                    HStack(spacing: 6) {
                        Text("指派")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(WarmPalette.sub)
                        ForEach(ReminderAssignee.allCases, id: \.self) { opt in
                            let sel = draftAssignee == opt
                            Button {
                                draftAssignee = opt
                            } label: {
                                Text(opt.shortLabel)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(
                                        Capsule().fill(
                                            sel
                                                ? (opt == .friend ? WarmPalette.okBg : (opt == .me ? WarmPalette.seg : WarmPalette.tile))
                                                : WarmPalette.soft
                                        )
                                    )
                                    .foregroundStyle(
                                        sel
                                            ? (opt == .friend ? WarmPalette.ok : WarmPalette.segText)
                                            : WarmPalette.sub
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                    
                    ZStack(alignment: .topLeading) {
                        if draftNotes.isEmpty {
                            Text("加入詳情備註（Enter 分行）")
                                .font(.system(size: 12))
                                .foregroundStyle(WarmPalette.sub.opacity(0.75))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .allowsHitTesting(false)
                        }
                        TextEditor(text: $draftNotes)
                            .font(.system(size: 12))
                            .foregroundStyle(WarmPalette.ink)
                            .scrollContentBackground(.hidden)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 4)
                    }
                    .frame(height: 76)
                    .background(WarmPalette.soft)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(WarmPalette.border, lineWidth: 0.9)
                    )
                    
                    HStack {
                        Spacer()
                        Button("取消") {
                            onToggleExpand()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(WarmPalette.sub)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        
                        Button("儲存") {
                            onSaveDetails(draftTitle, draftAssignee, draftNotes)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(WarmPalette.segText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(WarmPalette.seg))
                    }
                }
                .onAppear {
                    let p = parsed
                    draftTitle = reminder.title ?? ""
                    draftAssignee = p.assignee
                    draftNotes = p.body
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(isHovered || isExpanded ? WarmPalette.soft : WarmPalette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isExpanded ? WarmPalette.accent.opacity(0.6) : WarmPalette.border, lineWidth: 1)
        )
        .shadow(color: Color(red: 0.37, green: 0.26, blue: 0.14).opacity(0.05), radius: 6, y: 2)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

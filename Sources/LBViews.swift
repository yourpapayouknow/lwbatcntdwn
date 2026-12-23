// 使用 SwiftUI 构建状态、设置和关于页。
import SwiftUI
import UIKit
import UniformTypeIdentifiers

@objc(LBRootCtl)
final class LBRootCtl: NSObject {
    // 提供给应用代理的根控制器。
    @MainActor @objc static func mkroot() -> UIViewController {
        LBColor.apply()
        LBDiag.add(.launch)
        return UIHostingController(rootView: LBRoot())
    }
}

// 将 iwmeiUI 的色卡映射到 iOS 深浅模式。
private enum LBColor {
    static let canvas = rgb(0x141313, 0xF1EBE5)
    static let card = rgb(0x2E2925, 0xFBF8F5)
    static let line = rgb(0x3B332E, 0xD8CDC4)
    static let ink = rgb(0xF5F7FA, 0x141313)
    static let quiet = rgb(0xA8A29E, 0x3B332E)
    static let text = Color(uiColor: ink)
    static let muted = Color(uiColor: quiet)
    static let accent = Color(uiColor: lb_accentcolor())
    static let primary = Color(uiColor: rgb(0xFB923C, 0xFF925B))
    static let tint = Color(uiColor: rgb(0x431D0D, 0xFFE2D2))
    static let systemTint = lb_accentcolor()

    // 依据系统外观解析标准色。
    private static func rgb(_ dark: Int, _ light: Int) -> UIColor {
        UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: Double(value >> 16) / 255,
                green: Double((value >> 8) & 255) / 255,
                blue: Double(value & 255) / 255,
                alpha: 1
            )
        }
    }

    // 为系统导航栏、列表和全局控件应用色卡。
    @MainActor static func apply() {
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = canvas
        nav.shadowColor = .clear
        nav.titleTextAttributes = [.foregroundColor: ink, .font: UIFont.systemFont(ofSize: 22, weight: .semibold)]
        nav.largeTitleTextAttributes = [.foregroundColor: ink]
        let button = UIBarButtonItemAppearance()
        button.normal.titleTextAttributes = [.foregroundColor: systemTint]
        button.highlighted.titleTextAttributes = [.foregroundColor: systemTint]
        nav.buttonAppearance = button
        nav.backButtonAppearance = button
        nav.doneButtonAppearance = button
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = systemTint
        UIBarButtonItem.appearance().tintColor = systemTint

        if #unavailable(iOS 16) {
            UITableView.appearance().backgroundColor = canvas
            UITableView.appearance().separatorColor = line
        }
        UIView.appearance().tintColor = systemTint
    }
}

// 定义底栏高度环境值与测量键。
private struct LBTabInsetKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

private extension EnvironmentValues {
    var lbTabInset: CGFloat {
        get { self[LBTabInsetKey.self] }
        set { self[LBTabInsetKey.self] = newValue }
    }
}

private struct LBTabHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

// 为页面滚动容器预留底栏高度。
private struct LBTabInsetModifier: ViewModifier {
    @Environment(\.lbTabInset) private var inset

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: inset)
        }
    }
}

private extension View {
    // 为滚到底部的页面内容预留底栏空间。
    func lbtabinset() -> some View { modifier(LBTabInsetModifier()) }

    // 为原生分组列表应用画布与卡片色。
    @ViewBuilder func lbpanel() -> some View {
        if #available(iOS 16, *) {
            scrollContentBackground(.hidden)
                .background(Color(uiColor: LBColor.canvas))
                .lbtabinset()
        } else {
            background(Color(uiColor: LBColor.canvas))
                .lbtabinset()
        }
    }

    // 为分组列表的一段着色。
    func lbrows() -> some View {
        listRowBackground(Color(uiColor: LBColor.card))
            .listRowSeparatorTint(Color(uiColor: LBColor.line))
    }

    // 为底栏页面应用切换过渡与可访问状态。
    func lbpage(_ active: Bool, _ reduce: Bool) -> some View {
        self
            .opacity(active ? 1 : 0)
            .scaleEffect(active || reduce ? 1 : 0.985)
            .allowsHitTesting(active)
            .accessibilityHidden(!active)
            .zIndex(active ? 1 : 0)
    }
}

// 渲染 MingCute 模板图标。
private struct MCIcon: View {
    let name: String
    let size: CGFloat

    var body: some View {
        Image(uiImage: UIImage(named: name) ?? UIImage())
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

// 定义三个底栏入口。
private enum LBTab: CaseIterable, Hashable {
    case status, settings, about

    // 返回底栏标题。
    var title: String {
        switch self {
        case .status: return "状态"
        case .settings: return "设置"
        case .about: return "关于"
        }
    }

    // 返回未选中图标。
    var icon: String {
        switch self {
        case .status: return "mc-battery-3"
        case .settings: return "mc-settings-3"
        case .about: return "mc-information"
        }
    }

    // 返回选中图标。
    var activeIcon: String {
        switch self {
        case .status: return "mc-battery-3-fill"
        case .settings: return "mc-settings-3-fill"
        case .about: return "mc-information-fill"
        }
    }
}

// 为底栏按钮提供按下反馈。
private struct LBTabStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.55 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

@MainActor
private struct LBRoot: View {
    private enum Notice: String, Identifiable {
        case test, saveFailed, spawnFailed, sameTime
        var id: Self { self }
    }

    @State private var tab: LBTab = .status
    @State private var config = lb_ldcfg() as? [String: NSNumber] ?? [:]
    @State private var battery = UIDevice.current.batteryLevel
    @State private var charge = UIDevice.current.batteryState
    @State private var notice: Notice?
    @State private var draftStart: Int32?
    @State private var draftEnd: Int32?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tabHeight: CGFloat = 0
    @State private var bottomSafe: CGFloat = 0
    private static let clockZone = TimeZone(secondsFromGMT: 0)!

    private var sleepStart: Int32 { config["sleepStart"]?.int32Value ?? Int32(LBSlpStart) }
    private var sleepEnd: Int32 { config["sleepEnd"]?.int32Value ?? Int32(LBSlpEnd) }

    // 放置三个可平滑切换的底栏入口。
    var body: some View {
        ZStack {
            status.lbpage(tab == .status, reduceMotion)
            settings.lbpage(tab == .settings, reduceMotion)
            LBAbout().lbpage(tab == .about, reduceMotion)
        }
        .background(Color(uiColor: LBColor.canvas).ignoresSafeArea())
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { bottomSafe = geo.safeAreaInsets.bottom }
                    .onChange(of: geo.safeAreaInsets.bottom) { value in bottomSafe = value }
            }
        )
        .safeAreaInset(edge: .bottom, spacing: 0) {
            tabbar
        }
        .environment(\.lbTabInset, tabHeight + bottomSafe)
        .onPreferenceChange(LBTabHeightKey.self) { tabHeight = $0 }
        .tint(LBColor.accent)
        .animation(reduceMotion ? .easeInOut(duration: 0.18)
                                : .spring(response: 0.35, dampingFraction: 1.0), value: tab)
    }

    // 绘制三项底栏并响应切换。
    private var tabbar: some View {
        HStack(spacing: 0) {
            ForEach(LBTab.allCases, id: \.self) { item in
                Button {
                    tab = item
                } label: {
                    VStack(spacing: 4) {
                        MCIcon(name: tab == item ? item.activeIcon : item.icon, size: 26)
                        Text(item.title)
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundColor(tab == item ? LBColor.accent : LBColor.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(LBTabStyle())
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: LBTabHeightKey.self, value: geo.size.height)
            }
        )
        .background(Color(uiColor: LBColor.canvas).ignoresSafeArea(edges: .bottom))
    }

    // 显示设备电量和生效配置。
    private var status: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 4) {
                    VStack(spacing: 4) {
                        batmeter
                        monbadge
                    }
                    .frame(minHeight: 304)

                    HStack(spacing: 4) {
                        metric("触发电量", "\(config["threshold"]?.intValue ?? 5)%", "mc-lightning")
                        metric("倒计时", "\(config["duration"]?.intValue ?? 60)秒", "mc-stopwatch")
                    }

                    Section {
                        HStack(spacing: 4) {
                            metric("触发时间", tmtext(sleepStart), "mc-moon")
                            metric("持续时间", slptext, "mc-clock")
                        }
                    } header: {
                        Text("睡眠监控")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(LBColor.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(4)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                .frame(maxWidth: 420)
                .padding(4)
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: LBColor.canvas))
            .lbtabinset()
            .navigationTitle("状态")
            .navigationBarTitleDisplayMode(.inline)
        }
        .navigationViewStyle(.stack)
        .onAppear {
            UIDevice.current.isBatteryMonitoringEnabled = true
            battery = UIDevice.current.batteryLevel
            charge = UIDevice.current.batteryState
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in
            battery = UIDevice.current.batteryLevel
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in
            charge = UIDevice.current.batteryState
        }
    }

    // 格式化睡眠时段开始时间。
    private func tmtext(_ minute: Int32) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }

    // 显示睡眠时段持续的小时和分钟。
    private var slptext: String {
        let length = lb_slplen(sleepStart, sleepEnd)
        let hours = length / 60
        let minutes = length % 60
        if hours == 0 { return "\(minutes)分" }
        if minutes == 0 { return "\(hours)小时" }
        return "\(hours)小时\(minutes)分"
    }

    // 用可访问的环形表盘显示实时电量。
    private var batmeter: some View {
        let level = min(max(Double(battery), 0), 1)
        let value = battery < 0 ? "—" : "\(Int((level * 100).rounded()))%"

        return ZStack {
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(LBColor.tint, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(135))
            Circle()
                .trim(from: 0, to: level * 0.75)
                .stroke(LBColor.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(135))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: level)

            VStack(spacing: 4) {
                MCIcon(name: charge == .charging ? "mc-lightning-fill" : "mc-battery", size: 30)
                    .foregroundColor(LBColor.accent)
                Text(value)
                    .font(.system(size: 56, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(LBColor.text)
                Text(battery < 0 ? "电量不可用" : "当前电量")
                    .font(.subheadline)
                    .foregroundColor(LBColor.muted)
                if charge != .unknown {
                    Text(pwrlabel)
                        .font(.footnote)
                        .foregroundColor(LBColor.muted)
                }
            }
            .padding(4)
        }
        .frame(width: 224, height: 224)
        .padding(4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("当前电量")
        .accessibilityValue(battery < 0 ? "不可用" : "\(value)，\(pwrlabel)")
    }

    // 展示监控开关的当前设置。
    private var monbadge: some View {
        let enabled = config["enabled"]?.boolValue == true
        return HStack(spacing: 4) {
            MCIcon(name: enabled ? "mc-check-circle-fill" : "mc-pause-circle", size: 20)
            Text(enabled ? "监控已开启" : "监控已关闭")
        }
        .font(.subheadline.weight(.semibold))
        .foregroundColor(enabled ? LBColor.accent : LBColor.muted)
        .padding(4)
        .background(enabled ? LBColor.tint : Color(uiColor: LBColor.card), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(enabled ? "监控开关已开启" : "监控开关已关闭")
    }

    // 使用统一样式显示一项监控参数。
    private func metric(_ title: String, _ value: String, _ icon: String) -> some View {
        VStack(spacing: 4) {
            MCIcon(name: icon, size: 20)
                .foregroundColor(LBColor.accent)
                .accessibilityHidden(true)
            Text(value)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .foregroundColor(LBColor.text)
            Text(title)
                .font(.subheadline)
                .foregroundColor(LBColor.muted)
        }
        .multilineTextAlignment(.center)
        .padding(4)
        .frame(maxWidth: .infinity, minHeight: 108)
        .background(Color(uiColor: LBColor.card), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

    // 显示设备报告的电源状态。
    private var pwrlabel: String {
        switch charge {
        case .charging: return "充电中"
        case .full: return "已充满"
        case .unplugged: return "未接电"
        default: return "电源未知"
        }
    }

    // 保留现有监控设置与测试入口。
    private var settings: some View {
        NavigationView {
            Form {
                Section {
                    Toggle("监控服务", isOn: tglbind("enabled"))
                        .tint(LBColor.primary)
                }.lbrows()
                Section {
                    sldrow("触发电量", "threshold", 1...20, 1, "%")
                    sldrow("倒计时", "duration", 10...300, 10, "秒")
                }.lbrows()
                Section("睡眠监控") {
                    DatePicker("触发时间", selection: tmbind($draftStart, fallback: sleepStart),
                               displayedComponents: .hourAndMinute)
                    DatePicker("结束时间", selection: tmbind($draftEnd, fallback: sleepEnd),
                               displayedComponents: .hourAndMinute)
                    if (draftStart ?? sleepStart) != sleepStart || (draftEnd ?? sleepEnd) != sleepEnd {
                        Button("保存时段", action: svslp)
                            .foregroundColor(LBColor.accent)
                    }
                }
                .environment(\.timeZone, Self.clockZone)
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .lbrows()
                Section("提示反馈") {
                    Toggle("弹窗强震动", isOn: tglbind("vibrate"))
                        .disabled(UIDevice.current.userInterfaceIdiom == .pad)
                    Toggle("弹窗提示音", isOn: tglbind("sound"))
                }
                .tint(LBColor.primary)
                .lbrows()
                Section {
                    Button("测试不可关闭弹窗") { notice = .test }
                        .foregroundColor(LBColor.accent)
                        .disabled(config["enabled"]?.boolValue != true)
                }.lbrows()
            }
            .foregroundColor(LBColor.text)
            .lbpanel()
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
        }
        .navigationViewStyle(.stack)
        .alert(item: $notice, content: mkalert)
    }

    // 按设置操作提供确认或错误提示。
    private func mkalert(_ notice: Notice) -> Alert {
        switch notice {
        case .test:
#if targetEnvironment(simulator)
            return Alert(title: Text("请在真机测试"))
#else
            return Alert(
                title: Text("测试后只能接电解除"),
                primaryButton: .cancel(Text("取消")),
                secondaryButton: .destructive(Text("开始测试")) { lb_test() }
            )
#endif
        case .saveFailed:
            return Alert(title: Text("配置保存失败"))
        case .spawnFailed:
            return Alert(title: Text("监控启动失败"))
        case .sameTime:
            return Alert(title: Text("起止时间不能相同"))
        }
    }

    // 在当天分钟数与系统时间选择器之间转换。
    private func tmbind(_ draft: Binding<Int32?>, fallback: Int32) -> Binding<Date> {
        Binding(
            get: { Date(timeIntervalSinceReferenceDate: Double(draft.wrappedValue ?? fallback) * 60) },
            set: { date in
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = Self.clockZone
                let time = calendar.dateComponents([.hour, .minute], from: date)
                guard let hour = time.hour, let minute = time.minute else { return }
                draft.wrappedValue = Int32(hour * 60 + minute)
            }
        )
    }

    // 一次性写入睡眠监控的起止时间。
    private func svslp() {
        let start = draftStart ?? sleepStart
        let end = draftEnd ?? sleepEnd
        guard lb_slplen(start, end) > 0 else {
            notice = .sameTime
            return
        }
        var next = config
        next["sleepStart"] = NSNumber(value: start)
        next["sleepEnd"] = NSNumber(value: end)
        if svcfg(next) {
            draftStart = nil
            draftEnd = nil
        }
    }

    // 为开关写入共享配置。
    private func tglbind(_ key: String) -> Binding<Bool> {
        Binding(
            get: {
                if key == "vibrate", UIDevice.current.userInterfaceIdiom == .pad { return false }
                return config[key]?.boolValue ?? false
            },
            set: { value in
                guard svval(key, NSNumber(value: value)), key == "enabled" else { return }
#if !targetEnvironment(simulator)
                if value {
                    if !lb_spawn() {
                        LBDiag.add(.spawnFailed)
                        notice = .spawnFailed
                    }
                } else {
                    lb_stop()
                }
#endif
            }
        )
    }

    // 显示带步长和数值的滑杆。
    private func sldrow(
        _ title: String, _ key: String, _ range: ClosedRange<Double>, _ step: Double, _ unit: String
    ) -> some View {
        let value = Binding(
            get: { config[key]?.doubleValue ?? range.lowerBound },
            set: { _ = svval(key, NSNumber(value: Int($0))) }
        )
        return VStack(spacing: 4) {
            lblrow(title, "\(Int(value.wrappedValue))\(unit)")
                .accessibilityHidden(true)
            Slider(value: value, in: range, step: step) { Text(title) }
                .tint(LBColor.primary)
                .accessibilityValue("\(Int(value.wrappedValue))\(unit)")
        }
    }

    // 保存设置后更新界面。
    private func svval(_ key: String, _ value: NSNumber) -> Bool {
        var next = config
        next[key] = value
        return svcfg(next)
    }

    // 写入共享配置并同步界面。
    private func svcfg(_ next: [String: NSNumber]) -> Bool {
        guard lb_svcfg(next) else {
            LBDiag.add(.saveFailed)
            notice = .saveFailed
            return false
        }
        config = next
        return true
    }
}

// 显示左侧标签和右侧数值。
private func lblrow(_ label: String, _ value: String) -> some View {
    HStack(spacing: 4) {
        Text(label).foregroundColor(LBColor.text)
        Spacer()
        Text(value).foregroundColor(LBColor.muted).monospacedDigit()
    }
    .accessibilityElement(children: .combine)
}

// 从安装包读取带前缀的展示版本。
private func vrsnlabel(_ info: [String: Any]) -> String {
    guard let version = info["CFBundleShortVersionString"] as? String else { return "不可用" }
    return "v\(version)"
}

private struct LBAbout: View {
    private let info = Bundle.main.infoDictionary ?? [:]
    private let author = URL(string: "https://github.com/yourpapayouknow")!
    private let repo = URL(string: "https://github.com/yourpapayouknow/lwbatcntdwn")!

    // 显示应用、作者和项目资料。
    var body: some View {
        NavigationView {
            List {
                Section {
                    VStack(spacing: 4) {
                        if let icon {
                            thumb(icon, size: 64)
                                .accessibilityHidden(true)
                        }
                        Text("低电量倒计时")
                            .font(.title3.weight(.semibold))
                            .foregroundColor(LBColor.text)
                        Text(vrsnlabel(info))
                            .font(.subheadline)
                            .foregroundColor(LBColor.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }.lbrows()
                Section("项目") {
                    lnkrow("iwmei", "GitHub主页", author) {
                        if let image = UIImage(named: "iwmei-avatar.jpg") {
                            thumb(image, size: 40).clipShape(Circle())
                        } else {
                            MCIcon(name: "mc-circle-user", size: 24)
                        }
                    }
                    lnkrow("项目仓库", "lwbatcntdwn", repo) {
                        if let icon {
                            thumb(icon, size: 40)
                        } else {
                            MCIcon(name: "mc-code", size: 24)
                        }
                    }
                }.lbrows()
                Section {
                    NavigationLink {
                        LBLegal(.terms)
                    } label: {
                        navlbl("用户协议", "mc-document-2")
                    }
                    NavigationLink {
                        LBLegal(.privacy)
                    } label: {
                        navlbl("隐私政策", "mc-safe-shield")
                    }
                    NavigationLink {
                        LBFeedback()
                    } label: {
                        navlbl("问题反馈", "mc-message-circle-question-mark")
                    }
                }.lbrows()
                Section {
                    NavigationLink {
                        LBDiag(info: info)
                    } label: {
                        navlbl("诊断与日志", "mc-stethoscope")
                    }
                } footer: {
                    Text("© 2026 iwmei. All rights reserved.")
                        .foregroundColor(LBColor.muted)
                }
                .lbrows()
            }
            .listStyle(.insetGrouped)
            .lbpanel()
            .navigationTitle("关于")
            .navigationBarTitleDisplayMode(.inline)
        }
        .navigationViewStyle(.stack)
    }

    // 读取与应用一致的图标。
    private var icon: UIImage? {
        guard let path = Bundle.main.path(forResource: "icon", ofType: "png") else { return nil }
        return UIImage(contentsOfFile: path)
    }

    // 使用统一的关于页缩略图样式。
    private func thumb(_ image: UIImage, size: CGFloat) -> some View {
        Image(uiImage: image).resizable().scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// 展示问题反馈渠道。
private struct LBFeedback: View {
    private let email = URL(string: "mailto:realyourpapa@gmail.com")!
    private let issues = URL(string: "https://github.com/yourpapayouknow/lwbatcntdwn/issues")!

    // 显示邮箱与仓库问题入口。
    var body: some View {
        List {
            Section {
                lnkrow("联系邮箱", "realyourpapa@gmail.com", email) {
                    MCIcon(name: "mc-mail", size: 24)
                }
                lnkrow("GitHub Issues", "提交问题或建议", issues) {
                    MCIcon(name: "mc-bug", size: 24)
                }
            } footer: {
                Text("反馈时请勿发送敏感信息")
                    .foregroundColor(LBColor.muted)
            }
            .lbrows()
        }
        .listStyle(.insetGrouped)
        .lbpanel()
        .navigationTitle("问题反馈")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// 对齐内部入口与操作图标。
private func navlbl(_ title: String, _ icon: String) -> some View {
    HStack(spacing: 4) {
        MCIcon(name: icon, size: 24)
            .frame(width: 44)
            .foregroundColor(LBColor.accent)
            .accessibilityHidden(true)
        Text(title).foregroundColor(LBColor.text)
        Spacer(minLength: 0)
    }
    .frame(minHeight: 44)
    .contentShape(Rectangle())
}

// 对齐项目信息与外链图标。
private func lnkrow<Icon: View>(
    _ title: String, _ detail: String?, _ url: URL, @ViewBuilder icon: () -> Icon
) -> some View {
    Link(destination: url) {
        HStack(spacing: 4) {
            icon()
                .frame(width: 44)
                .foregroundColor(LBColor.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body.weight(.semibold)).foregroundColor(LBColor.text)
                if let detail {
                    Text(detail).font(.subheadline).foregroundColor(LBColor.muted)
                }
            }
            Spacer()
            MCIcon(name: "mc-external-link", size: 18)
                .foregroundColor(LBColor.muted)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

// 按设备地区打开对应文书。
private struct LBLegal: View {
    enum Kind: String {
        case terms = "Terms"
        case privacy = "Privacy"

        var title: String {
            switch self {
            case .terms: return "用户协议"
            case .privacy: return "隐私政策"
            }
        }
    }

    @Environment(\.locale) private var locale
    private let kind: Kind

    init(_ kind: Kind) { self.kind = kind }

    // 显示设备地区对应的正式文书或预览。
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                if let document = lddoc("\(kind.rawValue)-\(isMainland ? "CN" : "INTL")") {
                    doctext(document)
                } else {
                    Text("正文待确认").foregroundColor(LBColor.text)
                }
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(4)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: LBColor.canvas))
        .lbtabinset()
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    // 读取设备地区代码。
    private var isMainland: Bool {
        if #available(iOS 16, *) {
            return locale.region?.identifier == "CN"
        }
        return locale.regionCode == "CN"
    }

    // 从安装包中读取离线文书。
    private func lddoc(_ name: String) -> String? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    // 显示可选取的原文。
    private func doctext(_ document: String) -> some View {
        Text(verbatim: document)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundColor(LBColor.text)
            .textSelection(.enabled)
    }
}

// 展示和导出本机诊断记录。
@MainActor
private struct LBDiag: View {
    private enum Notice: String, Identifiable {
        case export, exportFailed
        var id: Self { self }
    }

    struct Record: Codable {
        let time: Date
        let event: Event

        // 只格式化预定义事件，避免记录用户内容。
        var line: String {
            let stamp = time.formatted(Date.ISO8601FormatStyle(timeZoneSeparator: .colon, timeZone: .current))
            return "\(stamp) \(event.rawValue)"
        }
    }

    enum Event: String, Codable {
        case launch = "INFO App START 应用启动"
        case saveFailed = "ERROR Config SAVE 配置保存失败"
        case spawnFailed = "WARN Monitor START 监控启动失败"

        // 提取日志级别。
        var level: String {
            String(rawValue.split(separator: " ").first ?? "INFO")
        }

        // 返回事件码。
        var code: String {
            switch self {
            case .launch: return "App START"
            case .saveFailed: return "Config SAVE"
            case .spawnFailed: return "Monitor START"
            }
        }

        // 返回事件摘要。
        var title: String {
            switch self {
            case .launch: return "应用启动"
            case .saveFailed: return "配置保存失败"
            case .spawnFailed: return "监控启动失败"
            }
        }

        // 返回级别对应的强调色。
        var tint: Color {
            switch level {
            case "ERROR": return Color(uiColor: .systemRed)
            case "WARN": return LBColor.accent
            default: return LBColor.muted
            }
        }
    }

    let info: [String: Any]
    @State private var records: [Record] = []
    @State private var showExport = false
    @State private var notice: Notice?

    // 分组展示诊断字段和日志操作。
    var body: some View {
        List {
            Section("应用信息") {
                ForEach(appFields, id: \.0) { label, value in lblrow(label, value) }
            }.lbrows()
            Section("运行环境") {
                ForEach(envFields, id: \.0) { label, value in lblrow(label, value) }
            }.lbrows()
            Section("诊断日志") {
                lblrow("日志数量", "\(records.count) 条")
                lblrow("最近记录", latestText)
                lblrow("占用空间", sizeText)
                lblrow("保留期限", "7 天")
            }.lbrows()
            Section {
                NavigationLink {
                    LBLogList(records: records)
                } label: {
                    navlbl("查看日志", "mc-file-search")
                }
                Button {
                    notice = .export
                } label: {
                    navlbl("导出日志", "mc-square-arrow-up")
                }
            }.lbrows()
        }
        .listStyle(.insetGrouped)
        .lbpanel()
        .navigationTitle("诊断与日志")
        .onAppear { records = Self.load() }
        .fileExporter(isPresented: $showExport, document: LBLogFile(data: exportData),
                      contentType: .plainText, defaultFilename: "LowBat-logs.txt") { result in
            if case .failure = result { notice = .exportFailed }
        }
        .alert(item: $notice) { notice in
            if notice == .exportFailed { return Alert(title: Text("日志导出失败")) }
            return Alert(
                title: Text("导出诊断与日志"),
                message: Text(exportRange),
                primaryButton: .cancel(Text("取消")),
                secondaryButton: .default(Text("继续导出")) { showExport = true }
            )
        }
    }

    // 收集应用信息字段。
    private var appFields: [(String, String)] {
        Array(fields.prefix(3))
    }

    // 收集运行环境字段。
    private var envFields: [(String, String)] {
        Array(fields.dropFirst(3))
    }

    // 收集运行环境字段。
    private var fields: [(String, String)] {
#if targetEnvironment(simulator)
        let platform = "iOS模拟器"
#else
        let platform = UIDevice.current.systemName
#endif
        return [
            ("应用名称", "低电量倒计时"),
            ("应用版本", vrsnlabel(info)),
            ("构建号", info["CFBundleVersion"] as? String ?? "不可用"),
            ("运行平台", platform),
            ("系统版本", UIDevice.current.systemVersion),
            ("CPU架构", "arm64"),
            ("应用语言", Bundle.main.preferredLocalizations.first ?? "不可用"),
        ]
    }

    // 显示最近一条日志时间。
    private var latestText: String {
        guard let latest = records.map(\.time).max() else { return "暂无" }
        return diagtime(latest)
    }

    // 显示日志文件占用空间。
    private var sizeText: String {
        guard let url = Self.logURL,
              let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size > 0 else { return "0 KB" }
        return ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }

    // 显示将导出的字段和日志时间范围。
    private var exportRange: String {
        let names = fields.map { $0.0 }.joined(separator: "、")
        let times = records.map(\.time)
        guard let first = times.min(), let last = times.max() else {
            return "诊断字段：\(names)\n日志：暂无"
        }
        return "诊断字段：\(names)\n日志时间：\(diagtime(first)) 至 \(diagtime(last))"
    }

    // 编码用户选定的导出文件。
    private var exportData: Data {
        let lines = fields.map { "\($0.0) \($0.1)" } + [""] + records.reversed().map(\.line)
        return Data(lines.joined(separator: "\n").utf8)
    }

    // 将本机日志保存在应用缓存。
    private static var logURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("lowbat-log.json")
    }

    // 读取过去七天的有效日志。
    private static func load() -> [Record] {
        guard let url = logURL, let data = try? Data(contentsOf: url),
              let records = try? JSONDecoder().decode([Record].self, from: data)
        else { return [] }
        let cutoff = Date().addingTimeInterval(-7 * 86400)
        return records.filter { $0.time >= cutoff }
    }

    // 追加事件并限制记录容量。
    static func add(_ event: Event) {
        guard let url = logURL else { return }
        let records = (load() + [Record(time: Date(), event: event)]).suffix(4096)
        guard let data = try? JSONEncoder().encode(Array(records)), data.count <= 10 * 1024 * 1024
        else { return }
        try? data.write(to: url, options: .atomic)
    }
}

// 按最新在前展示本机日志。
@MainActor
private struct LBLogList: View {
    let records: [LBDiag.Record]

    // 显示日志列表或空状态。
    var body: some View {
        List {
            Section {
                if records.isEmpty {
                    VStack(spacing: 4) {
                        MCIcon(name: "mc-check-circle", size: 28)
                            .foregroundColor(LBColor.accent)
                            .accessibilityHidden(true)
                        Text("暂无日志")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(LBColor.text)
                        Text("运行后将在此显示")
                            .font(.footnote)
                            .foregroundColor(LBColor.muted)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .accessibilityElement(children: .combine)
                } else {
                    ForEach(records.indices.reversed(), id: \.self) { index in
                        LBLogRow(record: records[index])
                    }
                }
            } footer: {
                Text("仅存本机，7 天后清理")
                    .foregroundColor(LBColor.muted)
            }.lbrows()
        }
        .listStyle(.insetGrouped)
        .lbpanel()
        .navigationTitle("查看日志")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// 展示单条日志的级别、事件和时间。
@MainActor
private struct LBLogRow: View {
    let record: LBDiag.Record

    // 组合级别胶囊与事件信息。
    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            Text(record.event.level)
                .font(.caption2.weight(.bold))
                .foregroundColor(record.event.tint)
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
                .background(record.event.tint.opacity(0.14), in: Capsule())
            VStack(alignment: .leading, spacing: 4) {
                Text(record.event.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(LBColor.text)
                Text("\(record.event.code) · \(diagtime(record.time))")
                    .font(.caption)
                    .foregroundColor(LBColor.muted)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

// 格式化界面日志时间。
private func diagtime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return formatter.string(from: date)
}

// 提供系统文件导出器使用的 UTF-8 文档。
private struct LBLogFile: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    let data: Data

    // 从诊断内容创建文档。
    init(data: Data) { self.data = data }

    // 读取文本文件内容。
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    // 提供导出的文件内容。
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

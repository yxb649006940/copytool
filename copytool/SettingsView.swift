import SwiftUI
import Cocoa

/// 设置界面视图
/// 提供用户配置应用程序行为和外观的界面
struct SettingsView: View {
    var onClose: (() -> Void)?                          // 关闭回调
    @State private var selectedStorageDuration: StorageDuration  // 选中的存储持续时间
    @State private var selectedHotkey: HotkeyConfiguration        // 选中的快捷键配置
    @State private var isRecordingHotkey = false         // 是否正在录制快捷键
    @State private var hotkeyMonitor: Any?               // 快捷键监听器
    @State private var launchAtLogin: Bool               // 是否开机启动
    @State private var windowAlwaysOnTop: Bool            // 窗口是否置顶
    @State private var monitoringEnabled: Bool            // 是否记录剪贴板

    /// 初始化方法
    /// - Parameter onClose: 关闭回调
    init(onClose: (() -> Void)? = nil) {
        self.onClose = onClose
        let settings = SettingsManager.shared
        self._selectedStorageDuration = State(initialValue: settings.storageDuration)
        self._selectedHotkey = State(initialValue: settings.hotkey)
        self._launchAtLogin = State(initialValue: settings.launchAtLogin)
        self._windowAlwaysOnTop = State(initialValue: settings.windowAlwaysOnTop)
        self._monitoringEnabled = State(initialValue: settings.monitoringEnabled)
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("剪贴板历史") {
                    Toggle(isOn: $monitoringEnabled) {
                        Label("记录剪贴板", systemImage: "doc.on.clipboard")
                        Text("暂停后仍可查看已有记录").padding(.leading, 26)
                    }

                    Picker(selection: $selectedStorageDuration) {
                        ForEach(StorageDuration.allCases, id: \.self) { duration in
                            Text(duration.rawValue).tag(duration)
                        }
                    } label: {
                        Label("保留时间", systemImage: "clock")
                    }
                    .pickerStyle(.menu)
                }

                Section("通用") {
                    Toggle(isOn: $launchAtLogin) {
                        Label("登录时自动启动", systemImage: "power")
                    }
                    Toggle(isOn: $windowAlwaysOnTop) {
                        Label("剪贴板窗口置顶", systemImage: "pin")
                    }
                }

                hotkeySection
            }
            .formStyle(.grouped)
            .toggleStyle(.switch)
            .labelStyle(SettingsLabelStyle())

            Divider()
            footerView
        }
        .frame(minWidth: 420, idealWidth: 460, minHeight: 460, idealHeight: 500)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            setupHotkeyMonitor()
        }
        .onChange(of: isRecordingHotkey) { _, recording in
            AppDelegate.shared?.isRecordingHotkey = recording
        }
        .onDisappear {
            AppDelegate.shared?.isRecordingHotkey = false
            removeHotkeyMonitor()
        }
    }

    private struct SettingsLabelStyle: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 8) {
                configuration.icon
                    .foregroundStyle(.tint)
                    .frame(width: 18)
                configuration.title
            }
        }
    }

    private var hotkeySection: some View {
        Section("快捷键") {
            LabeledContent {
                if isRecordingHotkey {
                    Text("请按组合键…")
                        .foregroundStyle(.tint)
                } else {
                    Text(selectedHotkey.keySymbols)
                        .font(.system(.body, design: .rounded, weight: .semibold))
                        .foregroundStyle(.primary)
                        .help(selectedHotkey.displayString)
                        .accessibilityLabel(selectedHotkey.displayString)
                }
                Button(isRecordingHotkey ? "取消录制" : "录制…") {
                    isRecordingHotkey.toggle()
                }
            } label: {
                Label("显示或隐藏窗口", systemImage: "keyboard")
            }

            if isRecordingHotkey {
                Text("按住 ⌘、⌥、⌃ 或 ⇧ 再按一个键，按 Esc 取消。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                LabeledContent {
                    HStack(spacing: 6) {
                        preset(9, [.command, .option])
                        preset(8, [.command, .option])
                        preset(9, [.command, .shift])
                    }
                } label: {
                    Label("常用组合", systemImage: "square.grid.2x2")
                }
            }
        }
    }

    private func preset(_ keyCode: UInt16, _ modifiers: NSEvent.ModifierFlags) -> some View {
        let config = HotkeyConfiguration(keyCode: keyCode, modifiers: modifiers)
        let selected = selectedHotkey.keyCode == keyCode && selectedHotkey.modifierFlags == modifiers
        return Button {
            selectedHotkey = config
        } label: {
            Text(config.keySymbols)
                .frame(minWidth: 56, minHeight: 22)
                .background(selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 5))
                .overlay {
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.1))
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(config.displayString)
        .accessibilityLabel(config.displayString)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var footerView: some View {
        HStack(spacing: 10) {
            Button("恢复默认") {
                selectedStorageDuration = .oneMonth
                selectedHotkey = HotkeyConfiguration(keyCode: 9, modifiers: [.command, .option])
                launchAtLogin = false
                windowAlwaysOnTop = false
                monitoringEnabled = true
            }
            .disabled(isRecordingHotkey)

            Spacer()

            Button("取消") { onClose?() }
                .keyboardShortcut(.cancelAction)
            Button("保存", action: saveSettings)
                .keyboardShortcut(.defaultAction)
                .disabled(isRecordingHotkey)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func saveSettings() {
        let settings = SettingsManager.shared
        settings.storageDuration = selectedStorageDuration
        settings.hotkey = selectedHotkey
        settings.launchAtLogin = launchAtLogin
        settings.windowAlwaysOnTop = windowAlwaysOnTop
        settings.monitoringEnabled = monitoringEnabled
        NotificationCenter.default.post(name: NSNotification.Name("MonitoringChanged"), object: nil)
        // 保存设置后立即清理过期记录
        ClipboardManager.shared.cleanExpiredItems()
        NotificationCenter.default.post(name: NSNotification.Name("SettingsChanged"), object: nil)
        onClose?()
    }

    private func setupHotkeyMonitor() {
        if let existingMonitor = hotkeyMonitor {
            NSEvent.removeMonitor(existingMonitor)
        }

        hotkeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            guard isRecordingHotkey else { return event }

            if event.type == .keyDown {
                let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])

                if event.keyCode == 53 {
                    isRecordingHotkey = false
                    return nil
                }

                // keyDown 事件本身不会是单独的修饰键，因此只需要求至少一个修饰键。
                if !modifiers.isEmpty && !event.isARepeat {
                    let newHotkey = HotkeyConfiguration(keyCode: event.keyCode, modifiers: modifiers)
                    selectedHotkey = newHotkey
                    isRecordingHotkey = false
                }
                return nil
            }

            return event
        }
    }

    private func removeHotkeyMonitor() {
        if let monitor = hotkeyMonitor {
            NSEvent.removeMonitor(monitor)
            hotkeyMonitor = nil
        }
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
}

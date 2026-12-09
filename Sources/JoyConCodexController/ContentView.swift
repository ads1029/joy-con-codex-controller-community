import JoyConCodexCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirmingReset = false
    @State private var selectedMappingInput: ControllerInput? = .dpadRight

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                targetCard
                desktopLayoutCard
                outputSafetyCard
                controllerCard
                diagnosticsCard
                mappingsCard
            }
            .padding(24)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .alert("Restore imported baseline?", isPresented: $confirmingReset) {
            Button("Cancel", role: .cancel) {}
            Button("Restore", role: .destructive) {
                model.resetProfile()
            }
        } message: {
            Text("This replaces the selected unified profile only. The original controller configuration is read only.")
        }
        .onAppear {
            model.refreshAccessibilityPermission()
        }
        .onChange(of: model.recentEvent) { _, event in
            guard event?.phase == .pressed else { return }
            selectedMappingInput = event?.input
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("JoyRelay")
                    .font(.largeTitle.bold())
                Text("A tactile shortcut companion for macOS")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            statusPill
        }
    }

    private var targetCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Picker("控制目标", selection: Binding(get: { model.selectedTarget }, set: { model.selectTarget($0) })) {
                    ForEach(DesktopTarget.allCases) { target in Text(target.displayName).tag(target) }
                }.pickerStyle(.segmented)
                HStack {
                    Text("ZL 连按三次切换（1秒内） · Capture 单击／双击保留 · SL / SR 停用")
                    Spacer()
                    Button("聚焦 \(model.selectedTarget.displayName)") { model.focusTarget() }
                        .disabled(model.activationInProgress)
                }
                Text(model.profileLocation).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                if model.selectedTarget == .claudeCode {
                    Text("Claude Code：ZL＋摇杆左／右选择左右输入框，松开后 L 录音跟随该框；Capture 单／双击调节该框思考强度。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.padding(6)
        } label: { Label("Codex / Claude Code", systemImage: "arrow.left.arrow.right") }
    }

    private var statusPill: some View {
        Label(
            model.supportedControllers.isEmpty ? "Waiting for Joy-Con" : "Joy-Con ready",
            systemImage: model.supportedControllers.isEmpty
                ? "gamecontroller"
                : "gamecontroller.fill"
        )
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            model.supportedControllers.isEmpty
                ? Color.secondary.opacity(0.14)
                : Color.green.opacity(0.18),
            in: Capsule()
        )
    }

    private var desktopLayoutCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text(model.desktopLayoutMessage).font(.callout).textSelection(.enabled)
                Text("记录当前 Codex / Claude 的桌面、窗口大小和位置；Joy-Con 重连后自动恢复。测试模式暂停自动恢复。")
                    .font(.caption).foregroundStyle(.secondary)
                if !model.desktopLayoutCandidates.isEmpty {
                    ForEach(DesktopTarget.allCases) { target in
                        Picker("\(target.displayName) 窗口", selection: Binding<DesktopWindowIdentity?>(
                            get: { model.desktopWindowSelections[target] },
                            set: { model.desktopWindowSelections[target] = $0 }
                        )) {
                            Text("请选择要恢复的窗口").tag(Optional<DesktopWindowIdentity>.none)
                            ForEach(model.desktopLayoutCandidates.filter { $0.target == target }) { candidate in
                                Text(candidate.label).tag(Optional(candidate.identity))
                            }
                        }
                    }
                }
                HStack {
                    Button("记录当前桌面布局") { model.captureDesktopLayout() }
                    Button("恢复已记录布局") { model.restoreDesktopLayout() }.disabled(model.testMode)
                    Button("预览连接 HUD") { model.previewCodingHUD() }
                }.disabled(model.restoringDesktopLayout)
            }.padding(6)
        } label: { Label("Coding Mode · 桌面布局", systemImage: "rectangle.3.group") }
    }

    private var outputSafetyCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $model.testMode) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.testMode ? "Test mode" : "Live shortcut output")
                            .font(.headline)
                        Text(
                            model.testMode
                                ? "Inputs resolve visibly; keyboard output is blocked."
                                : "Output is limited to the selected desktop target. Claude must be on its Code page."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }

                Toggle(isOn: $model.focusTargetOnStickMove) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Focus selected target on stick movement")
                            .font(.headline)
                        Text(
                            model.testMode
                                ? "Saved, but paused while Test Mode is active."
                                : "When another app is frontmost, the first stick direction focuses the selected target and is consumed."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }

                Divider()

                keyboardPermissionStatus
            }
            .padding(6)
        } label: {
            Label("Output safety", systemImage: "lock.shield")
        }
    }

    private var keyboardPermissionStatus: some View {
        HStack {
            Label(
                model.accessibilityTrusted
                    ? "Accessibility permission granted"
                    : "Accessibility permission required for keyboard output",
                systemImage: model.accessibilityTrusted
                    ? "checkmark.shield.fill"
                    : "exclamationmark.shield"
            )
            .foregroundStyle(model.accessibilityTrusted ? Color.green : Color.orange)
            Spacer()
            Button("Request / Refresh") {
                model.requestAccessibilityPermission()
            }
        }
    }

    private var controllerCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                if model.controllers.isEmpty {
                    Text(
                        "Pair the Joy-Con in System Settings → Bluetooth, then rescan. "
                            + "This app discovers controllers already exposed by macOS."
                    )
                    .foregroundStyle(.secondary)
                } else {
                    ForEach(model.controllers) { controller in
                        HStack {
                            Image(
                                systemName: controller.isSupported
                                    ? "gamecontroller.fill"
                                    : "questionmark.app"
                            )
                            VStack(alignment: .leading) {
                                Text(controller.name)
                                    .font(.headline)
                                Text(
                                    controller.isSupported
                                        ? "\(controller.side.rawValue) · \(controller.profile)"
                                        : "\(controller.productCategory) · Unsupported"
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(controller.isSupported ? "Active" : "Ignored")
                                    .foregroundStyle(
                                        controller.isSupported ? Color.green : Color.secondary
                                    )

                                if controller.isSupported {
                                    if let battery = controller.battery {
                                        Label(battery.summary, systemImage: battery.systemImage)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    } else {
                                        Label("Battery unavailable", systemImage: "battery.0")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Left Joy-Con grip")
                            .font(.headline)
                        Text("Portrait corrects the D-pad labels and rotates the stick for Minus-at-top use.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("Left Joy-Con grip", selection: $model.leftJoyConOrientation) {
                        ForEach(SingleJoyConOrientation.allCases) { orientation in
                            Text(orientation.displayName).tag(orientation)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }

                HStack {
                    Button {
                        model.rescan()
                    } label: {
                        Label("Rescan", systemImage: "arrow.clockwise")
                    }
                    Spacer()
                    Text(model.statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(6)
        } label: {
            Label("Controller", systemImage: "dot.radiowaves.left.and.right")
        }
    }

    private var diagnosticsCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 24) {
                    diagnostic(
                        title: "Recent input",
                        value: recentInputText,
                        symbol: "button.programmable"
                    )
                    Divider()
                    diagnostic(
                        title: "Resolved action",
                        value: recentActionText,
                        symbol: "keyboard"
                    )
                    Divider()
                    diagnostic(
                        title: "Feedback",
                        value: model.feedbackMessage,
                        symbol: "waveform"
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("L/ZL 输入诊断：\(model.rawControlsDiagnostic)")
                    .font(.caption)
                    .textSelection(.enabled)
                Text("最近一次语音诊断：\(model.lastVoiceDiagnostic)")
                    .font(.caption)
                    .textSelection(.enabled)
            }
            .padding(6)
        } label: {
            Label("Test and diagnostics", systemImage: "stethoscope")
        }
    }

    private var mappingsCard: some View {
        GroupBox {
            VStack(spacing: 12) {
                HStack {
                    Text(model.profile.name)
                        .font(.headline)
                    Text("Schema \(model.profile.schemaVersion)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Import…") {
                        model.importProfile()
                    }
                    Button("Export…") {
                        model.exportProfile()
                    }
                    Button("Restore Defaults") {
                        confirmingReset = true
                    }
                }

                if model.supportedControllers.first?.side == .switchPro {
                    Text("Switch Pro 右手：R / ZR 上一条 / 下一条会话，右摇杆上下滚动、按下到底；Claude 双栏中左右切输入框。下方仍显示共用的基础映射。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Divider()

                HStack(alignment: .top, spacing: 18) {
                    mappingPicker

                    Divider()

                    if
                        let selectedInput = selectedMappingInput,
                        let mapping = model.profile.mapping(for: selectedInput)
                    {
                        VStack(spacing: 14) {
                            JoyConDiagramView(
                                selectedInput: selectedInput,
                                activeInput: activeDiagramInput
                            ) { input in
                                selectedMappingInput = input
                            }
                            .frame(height: 410)

                            Divider()

                            MappingRow(mapping: mapping) {
                                model.update($0)
                            }
                            .disabled(mapping.input == .buttonSL || mapping.input == .buttonSR || mapping.input == .leftTrigger)
                        }
                        .frame(maxWidth: .infinity, alignment: .top)
                    } else {
                        ContentUnavailableView(
                            "Select a Joy-Con control",
                            systemImage: "gamecontroller",
                            description: Text("Choose a mapping from the list or click it on the diagram.")
                        )
                        .frame(maxWidth: .infinity, minHeight: 540)
                    }
                }
            }
            .padding(6)
        } label: {
            Label("Shortcut mappings", systemImage: "switch.2")
        }
    }

    private var mappingPicker: some View {
        List(selection: $selectedMappingInput) {
            Section("Right Joy-Con") {
                mappingChoices(for: [
                    .buttonA, .buttonB, .buttonX, .buttonY, .buttonPlus, .buttonHome,
                ])
            }

            Section("Left Joy-Con") {
                mappingChoices(for: [
                    .dpadUp, .dpadDown, .dpadLeft, .dpadRight, .buttonMinus, .buttonCapture,
                ])
            }

            Section("Side rail") {
                mappingChoices(for: [.buttonSL, .buttonSR])
            }

            Section("Shoulders") {
                mappingChoices(for: [
                    .leftShoulder, .leftTrigger, .rightShoulder, .rightTrigger,
                ])
            }

            Section("Left stick") {
                mappingChoices(for: [
                    .leftStickPress,
                    .leftStickUp,
                    .leftStickDown,
                    .leftStickLeft,
                    .leftStickRight,
                ])
            }

            Section("Right stick") {
                mappingChoices(for: [
                    .rightStickPress,
                    .rightStickUp,
                    .rightStickDown,
                    .rightStickLeft,
                    .rightStickRight,
                ])
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .frame(width: 238, height: 640)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func mappingChoices(for inputs: [ControllerInput]) -> some View {
        ForEach(inputs) { input in
            if let mapping = model.profile.mapping(for: input) {
                MappingListItem(mapping: mapping)
                    .tag(input)
            }
        }
    }

    private var activeDiagramInput: ControllerInput? {
        guard let event = model.recentEvent, event.phase == .pressed else { return nil }
        return event.input
    }

    private var recentInputText: String {
        guard let event = model.recentEvent else { return "Move or press a Joy-Con input." }
        return "\(event.input.displayName) · \(event.phase.rawValue)"
    }

    private var recentActionText: String {
        guard let result = model.recentResult else { return "No mapping resolved yet." }
        let action = result.action?.formatted ?? "Disabled"
        let meaning = result.functionDescription.map { " · \($0)" } ?? ""
        return "\(result.layer.rawValue): \(action)\(meaning) · \(dispositionText(result.disposition))"
    }

    private func dispositionText(_ disposition: MappingDisposition) -> String {
        switch disposition {
        case .released: "released"
        case .repeated: "held (ignored)"
        case .unmapped: "unmapped"
        case .disabled: "disabled"
        case .layerActivated: "Fn active"
        case .layerReleased: "Fn released"
        case .coalesced: "shared hold"
        case .deferred: "waiting for second tap"
        case .suppressedByTestMode: "tested only"
        case .emitted: "sent"
        case let .failed(message): "blocked: \(message)"
        }
    }

    private func diagnostic(title: String, value: String, symbol: String) -> some View {
        HStack(alignment: .top) {
            Image(systemName: symbol)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Text(value)
                    .lineLimit(3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MappingListItem: View {
    let mapping: InputMapping

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(mapping.input.displayName)
                .font(.body.weight(.medium))
            Text(summary)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, 3)
    }

    private var summary: String {
        let primary = mapping.primaryAction?.formatted ?? "Disabled"
        let function = mapping.functionAction?.formatted ?? "Disabled"
        let doubleTap = mapping.doubleTapAction.map {
            " · Double: \($0.formatted) (\(mapping.resolvedDoubleTapIntervalMilliseconds) ms)"
        } ?? ""
        let longPress = mapping.longPressAction.map {
            " · Long: \($0.formatted) (\(mapping.resolvedLongPressDurationMilliseconds) ms)"
        } ?? ""
        return "Default: \(primary) · Fn: \(function)\(doubleTap)\(longPress)"
    }
}

private struct MappingRow: View {
    let mapping: InputMapping
    let onChange: (InputMapping) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(mapping.input.displayName)
                .font(.headline)

            ActionSlotEditor(
                title: "Default",
                action: mapping.primaryAction,
                fallbackAction: starterMapping?.primaryAction
            ) { action in
                update(action, layer: .primary)
            }

            if mapping.input == .buttonCapture {
                Label("Fn · ZL 连按三次切换 Codex / Claude Code", systemImage: "arrow.left.arrow.right")
            } else {
                ActionSlotEditor(
                    title: "Fn",
                    action: mapping.functionAction,
                    fallbackAction: starterMapping?.functionAction
                ) { action in update(action, layer: .function) }
            }

            ActionSlotEditor(
                title: "Double",
                action: mapping.doubleTapAction,
                fallbackAction: mapping.primaryAction
            ) { action in
                var copy = mapping
                copy.doubleTapAction = action
                copy.doubleTapIntervalMilliseconds = action == nil
                    ? nil
                    : copy.resolvedDoubleTapIntervalMilliseconds
                onChange(copy)
            }

            if mapping.doubleTapAction != nil {
                Stepper(
                    "Double-tap window: \(mapping.resolvedDoubleTapIntervalMilliseconds) ms",
                    value: doubleTapIntervalBinding,
                    in: 120...800,
                    step: 10
                )
                .font(.caption)
            }

            ActionSlotEditor(
                title: "Long",
                action: mapping.longPressAction,
                fallbackAction: mapping.primaryAction
            ) { action in
                var copy = mapping
                copy.longPressAction = action
                copy.longPressDurationMilliseconds = action == nil
                    ? nil
                    : copy.resolvedLongPressDurationMilliseconds
                onChange(copy)
            }

            if mapping.longPressAction != nil {
                Stepper(
                    "Long-press after: \(mapping.resolvedLongPressDurationMilliseconds) ms",
                    value: longPressDurationBinding,
                    in: 500...5_000,
                    step: 100
                )
                .font(.caption)
            }
        }
        .padding(.vertical, 10)
    }

    private var starterMapping: InputMapping? {
        MappingProfile.starter.mapping(for: mapping.input)
    }

    private var longPressDurationBinding: Binding<Int> {
        Binding(
            get: { mapping.resolvedLongPressDurationMilliseconds },
            set: { milliseconds in
                var copy = mapping
                copy.longPressDurationMilliseconds = milliseconds
                onChange(copy)
            }
        )
    }

    private var doubleTapIntervalBinding: Binding<Int> {
        Binding(
            get: { mapping.resolvedDoubleTapIntervalMilliseconds },
            set: { milliseconds in
                var copy = mapping
                copy.doubleTapIntervalMilliseconds = milliseconds
                onChange(copy)
            }
        )
    }

    private func update(_ action: MappingAction?, layer: MappingLayer) {
        var copy = mapping
        switch layer {
        case .primary:
            copy.primaryAction = action
        case .function:
            copy.functionAction = action
        }
        onChange(copy)
    }
}

private struct ActionSlotEditor: View {
    let title: String
    let action: MappingAction?
    let fallbackAction: MappingAction?
    let onChange: (MappingAction?) -> Void

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: enabledBinding)
                .labelsHidden()

            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .leading)

            if let action {
                if action.kind == .functionLayer {
                    Label("Function layer", systemImage: "square.stack.3d.up")
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if action.kind.isScroll {
                    Label(action.formatted, systemImage: "scroll")
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if let shortcut = action.shortcut {
                    Picker("Behavior", selection: kindBinding) {
                        Text("Tap").tag(MappingActionKind.tap)
                        Text("Hold").tag(MappingActionKind.hold)
                    }
                    .labelsHidden()
                    .frame(width: 72)

                    Picker("Key", selection: keyCodeBinding) {
                        ForEach(KeyCatalog.options) { key in
                            Text(key.label).tag(key.keyCode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 130)

                    ForEach(KeyModifier.allCases) { modifier in
                        Toggle(modifier.symbol, isOn: modifierBinding(modifier))
                            .toggleStyle(.button)
                            .help(modifier.rawValue.capitalized)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(action.formatted)
                            .font(.system(.body, design: .monospaced))
                        if let description = CodexShortcutCatalog.description(for: shortcut) {
                            Text(description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(minWidth: 150, alignment: .trailing)
                }
            } else {
                Text("Disabled")
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { action != nil },
            set: { enabled in
                if enabled {
                    onChange(
                        fallbackAction
                            ?? .tap(Shortcut(keyCode: 53, displayLabel: "Escape"))
                    )
                } else {
                    onChange(nil)
                }
            }
        )
    }

    private var kindBinding: Binding<MappingActionKind> {
        Binding(
            get: { action?.kind ?? .tap },
            set: { kind in
                guard let shortcut = action?.shortcut else { return }
                onChange(MappingAction(kind: kind, shortcut: shortcut))
            }
        )
    }

    private var keyCodeBinding: Binding<UInt16> {
        Binding(
            get: { action?.shortcut?.keyCode ?? 53 },
            set: { keyCode in
                guard
                    let option = KeyCatalog.option(for: keyCode),
                    var action,
                    var shortcut = action.shortcut
                else { return }
                shortcut.keyCode = option.keyCode
                shortcut.displayLabel = option.label
                action.shortcut = shortcut
                onChange(action)
            }
        )
    }

    private func modifierBinding(_ modifier: KeyModifier) -> Binding<Bool> {
        Binding(
            get: { action?.shortcut?.modifiers.contains(modifier) == true },
            set: { enabled in
                guard var action, var shortcut = action.shortcut else { return }
                if enabled {
                    shortcut.modifiers.insert(modifier)
                } else {
                    shortcut.modifiers.remove(modifier)
                }
                action.shortcut = shortcut
                onChange(action)
            }
        )
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Toggle("Launch in test mode", isOn: $model.testMode)
            Toggle("Focus selected target on stick movement", isOn: $model.focusTargetOnStickMove)
            Picker("Left Joy-Con grip", selection: $model.leftJoyConOrientation) {
                ForEach(SingleJoyConOrientation.allCases) { orientation in
                    Text(orientation.displayName).tag(orientation)
                }
            }
            Section("ZL 连按三次可切换的客户端") {
                ForEach(DesktopTarget.allCases) { target in
                    let installed = model.installedTargets.contains(target)
                    Toggle(installed ? target.displayName : "\(target.displayName)（未安装）", isOn: Binding(
                        get: { installed && model.isSwitchable(target) },
                        set: { model.setSwitchable(target, $0) }))
                    .disabled(!installed)
                }
            }
            .onAppear { model.refreshInstalledTargets() }
            LabeledContent("Profile", value: model.profile.name)
            LabeledContent(
                "Accessibility",
                value: model.accessibilityTrusted ? "Granted" : "Required"
            )
        }
    }
}

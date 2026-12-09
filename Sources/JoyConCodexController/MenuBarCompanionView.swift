import AppKit
import JoyConCodexCore
import SwiftUI

struct MenuBarCompanionView: View {
    @Environment(\.openWindow) private var openWindow
    @EnvironmentObject private var model: AppModel

    private var status: MenuBarStatus {
        model.menuBarStatus
    }

    var body: some View {
        Group {
            Text("控制目标：\(model.selectedTarget.displayName)")
            ForEach(DesktopTarget.allCases) { target in
                Button(target.displayName) { model.selectTarget(target) }
            }
            Button("ZL 连按三次 · 切换目标") { model.toggleTarget() }
                .disabled(DesktopTargetRotation.next(after: model.selectedTarget,
                    among: model.switchableTargets) == nil)
            Menu("ZL 三连切换范围") {
                ForEach(DesktopTarget.allCases) { target in
                    if model.installedTargets.contains(target) {
                        Toggle(switchLabel(for: target), isOn: Binding(
                            get: { model.isSwitchable(target) },
                            set: { model.setSwitchable(target, $0) }))
                    } else {
                        Text("\(target.displayName)（未安装）")
                    }
                }
            }
            Button("聚焦当前目标") { model.focusTarget() }.disabled(model.activationInProgress)
            Divider()
            Label(
                status.controllerSummary,
                systemImage: status.isControllerConnected
                    ? "gamecontroller.fill"
                    : "gamecontroller"
            )
            .disabled(true)

            Label(status.outputSummary, systemImage: outputSystemImage)
                .disabled(true)

            if status.isControllerConnected {
                if let battery = model.activeControllerBattery {
                    Label(battery.summary, systemImage: battery.systemImage)
                        .disabled(true)
                } else {
                    Label("Battery unavailable", systemImage: "battery.0")
                        .disabled(true)
                }
            }

            Divider()

            Toggle("Test Mode", isOn: $model.testMode)
            Toggle("Focus Selected Target on Stick Move", isOn: $model.focusTargetOnStickMove)

            Divider()
            Text(model.desktopLayoutMessage)
            Button("记录当前桌面布局") {
                NSApplication.shared.activate(ignoringOtherApps: true)
                openWindow(id: AppSceneID.mainWindow)
                model.captureDesktopLayout()
            }.disabled(model.restoringDesktopLayout)
            Button("恢复已记录布局") { model.restoreDesktopLayout() }
                .disabled(model.testMode || model.restoringDesktopLayout)
            Button("预览连接 HUD") { model.previewCodingHUD() }

            Divider()

            Button {
                NSApplication.shared.activate(ignoringOtherApps: true)
                openWindow(id: AppSceneID.mainWindow)
            } label: {
                Label("Open Controller Window", systemImage: "macwindow")
            }

            SettingsLink {
                Label("Settings…", systemImage: "gearshape")
            }

            Divider()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("Quit JoyRelay", systemImage: "power")
            }
            .keyboardShortcut("q")
        }
        .onAppear {
            model.refreshAccessibilityPermission()
            model.refreshInstalledTargets()
        }
    }

    private func switchLabel(for target: DesktopTarget) -> String {
        guard let name = model.installedAppName(for: target), name != target.displayName else {
            return target.displayName
        }
        return "\(target.displayName)（\(name).app）"
    }

    private var outputSystemImage: String {
        switch status.outputState {
        case .testMode:
            "checkmark.shield"
        case .live:
            "keyboard.fill"
        case .blockedByAccessibility:
            "exclamationmark.shield"
        }
    }
}

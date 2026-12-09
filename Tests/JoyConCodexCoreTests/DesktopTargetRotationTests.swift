import Foundation
import Testing
@testable import JoyConCodexCore

@Suite("ZL triple-tap target rotation")
struct DesktopTargetRotationTests {
    private let origin = Date(timeIntervalSince1970: 20_000)

    private func zlTriple(_ session: inout UnifiedControllerSession, emitter: UnifiedRecorder) -> UnifiedSessionResult {
        var result = UnifiedSessionResult.suppressed
        for i in 0..<3 {
            for (phase, dt) in [(InputPhase.pressed, 0.0), (.released, 0.05)] {
                result = session.process(ControllerEvent(input: .leftTrigger, phase: phase,
                    timestamp: origin.addingTimeInterval(Double(i) * 0.15 + dt)),
                    profile: .starter, testMode: true, emitter: emitter)
            }
        }
        return result
    }

    @Test("Only installed and checked clients are switchable")
    func switchableFilter() {
        let all = Set(DesktopTarget.allCases)
        #expect(DesktopTargetRotation.switchable(installed: all, excluded: []) == DesktopTarget.allCases)
        #expect(DesktopTargetRotation.switchable(installed: all, excluded: [.codex]) == [.claudeCode])
        #expect(DesktopTargetRotation.switchable(installed: [.claudeCode], excluded: []) == [.claudeCode])
        #expect(DesktopTargetRotation.switchable(installed: [], excluded: []).isEmpty)
    }

    @Test("Next wraps over switchable targets and is nil without another one")
    func nextTarget() {
        #expect(DesktopTargetRotation.next(after: .codex, among: DesktopTarget.allCases) == .claudeCode)
        #expect(DesktopTargetRotation.next(after: .claudeCode, among: DesktopTarget.allCases) == .codex)
        #expect(DesktopTargetRotation.next(after: .codex, among: [.claudeCode]) == .claudeCode)
        #expect(DesktopTargetRotation.next(after: .claudeCode, among: [.claudeCode]) == nil)
        #expect(DesktopTargetRotation.next(after: .claudeCode, among: []) == nil)
    }

    @Test("Exclusions round-trip and ignore unknown raw values")
    func persistence() {
        #expect(DesktopTargetRotation.decode(DesktopTargetRotation.encode([.codex])) == [.codex])
        #expect(DesktopTargetRotation.decode(["codex", "gone"]) == [.codex])
        #expect(DesktopTargetRotation.decode(nil).isEmpty)
    }

    @Test("Triple tap never switches to an excluded client")
    func sessionHonorsExclusion() {
        var session = UnifiedControllerSession(target: .claudeCode)
        session.switchableTargets = [.claudeCode]
        let emitter = UnifiedRecorder()
        let result = zlTriple(&session, emitter: emitter)
        #expect(session.target == .claudeCode)
        #expect(result == .noSwitchTarget)
    }

    @Test("Triple tap leaves an excluded current client for a checked one")
    func sessionLeavesExcluded() {
        var session = UnifiedControllerSession(target: .codex)
        session.switchableTargets = [.claudeCode]
        let emitter = UnifiedRecorder()
        _ = zlTriple(&session, emitter: emitter)
        #expect(session.target == .claudeCode)
    }
}

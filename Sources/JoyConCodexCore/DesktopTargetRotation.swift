import Foundation

/// Which desktop clients the ZL triple tap may cycle through. A client must be
/// both installed and checked by the user. The exclusion list (rather than an
/// inclusion list) is persisted so future targets default to switchable.
public enum DesktopTargetRotation {
    public static func switchable(installed: Set<DesktopTarget>,
        excluded: Set<DesktopTarget>) -> [DesktopTarget] {
        DesktopTarget.allCases.filter { installed.contains($0) && !excluded.contains($0) }
    }

    /// The next switchable target after `current`, in declaration order and
    /// wrapping. Returns nil when there is no *other* target to switch to.
    public static func next(after current: DesktopTarget,
        among switchable: [DesktopTarget]) -> DesktopTarget? {
        let all = DesktopTarget.allCases
        let start = all.firstIndex(of: current) ?? all.startIndex
        for offset in 1..<all.count {
            let target = all[(start + offset) % all.count]
            if switchable.contains(target) { return target }
        }
        return nil
    }

    public static func encode(_ excluded: Set<DesktopTarget>) -> [String] {
        DesktopTarget.allCases.filter(excluded.contains).map(\.rawValue)
    }

    public static func decode(_ raw: [String]?) -> Set<DesktopTarget> {
        Set((raw ?? []).compactMap(DesktopTarget.init(rawValue:)))
    }
}

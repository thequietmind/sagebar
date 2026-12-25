extension Provider {
    /// The limit that stands for this provider in the menu bar: the first in dropdown order, or for Antigravity,
    /// whose separate pools have no primary one, the first of the most used.
    public func menuBarLimit(in limits: [UsageLimit]) -> UsageLimit? {
        guard self == .antigravity, let highest = limits.map(\.usedPercent).max() else { return limits.first }
        return limits.first { $0.usedPercent == highest }
    }
}

/// Which enabled providers take menu bar space. Holds at least one while any provider is enabled.
public struct MenuBarSelection: Equatable, Sendable {
    private var selected: Set<Provider>

    /// A nil `saved` value means no choice was ever made, which includes every enabled provider.
    public init(saved: [String]?, enabled: Set<Provider>) {
        guard let saved else {
            selected = enabled
            return
        }
        selected = enabled.intersection(saved.compactMap(Provider.init(rawValue:)))
        selectFirstIfEmpty(from: enabled)
    }

    public var providers: [Provider] { Provider.allCases.filter(selected.contains) }
    public var savedValue: [String] { providers.map(\.rawValue) }

    public func contains(_ provider: Provider) -> Bool { selected.contains(provider) }
    public func isLast(_ provider: Provider) -> Bool { selected == [provider] }

    public mutating func include(_ provider: Provider) { selected.insert(provider) }

    /// Leaves the last selected provider in place.
    public mutating func exclude(_ provider: Provider) {
        guard !isLast(provider) else { return }
        selected.remove(provider)
    }

    public mutating func providerDisabled(_ provider: Provider, remaining: Set<Provider>) {
        selected.remove(provider)
        selectFirstIfEmpty(from: remaining)
    }

    private mutating func selectFirstIfEmpty(from enabled: Set<Provider>) {
        guard selected.isEmpty, let first = Provider.allCases.first(where: enabled.contains) else { return }
        selected = [first]
    }
}

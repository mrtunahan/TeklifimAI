/// The audio route is selected before opening the microphone. A nil route
/// means that the user's device-only preference cannot be honored.
enum AppleSpeechPolicy {
    static let localeIdentifier = "tr-TR"

    enum Route: Equatable {
        case device
        case appleService
    }

    static func route(supportsOnDevice: Bool, deviceOnly: Bool) -> Route? {
        if supportsOnDevice { return .device }
        return deviceOnly ? nil : .appleService
    }

    static func hints(for trade: Trade) -> [String] {
        let common = ["KDV", "KDV dahil", "lira", "kuruş", "işçilik", "adedi", "tanesi",
                      "birim fiyat", "metresi", "metrekare", "metrekaresi", "gün geçerli"]
        return common + trade.services.map(\.name)
    }
}

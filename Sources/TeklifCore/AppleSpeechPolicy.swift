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
        let phrases = ["kalem toplamı", "liradan", "geçerli olsun", "indirim yap", "malzeme dahil"]
        let technical: [String]
        switch trade {
        case .electrical: technical = ["amper", "volt", "milimetrekare", "NYM"]
        case .plumbing: technical = ["PPRC", "PVC", "inç", "milimetre"]
        case .climate: technical = ["BTU", "R32", "R410A", "kilogram"]
        case .painting: technical = ["metrekare", "kat boya"]
        case .tiling: technical = ["kalebodur", "altmışa altmış"]
        case .carpentry: technical = ["MDF", "milimetre", "metretül"]
        case .cleaning: technical = ["saatlik", "günlük", "metrekare"]
        }
        let terms = trade.services.flatMap { [$0.name] + $0.aliases }
        var seen = Set<String>()
        return (common + phrases + terms + technical).filter { seen.insert(Trade.normalized($0)).inserted }
    }
}

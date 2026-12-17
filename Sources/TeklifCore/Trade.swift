import Foundation

enum Trade: String, Codable, CaseIterable, Identifiable {
    case electrical, plumbing, climate, painting, tiling, carpentry, cleaning
    var id: String { rawValue }

    struct Service: Identifiable {
        let name: String
        let unit: String
        var id: String { name }

        init(_ name: String, _ unit: String = "adet") {
            self.name = name
            self.unit = unit
        }
    }

    var title: String {
        switch self {
        case .electrical: "Elektrik"
        case .plumbing: "Su tesisatı"
        case .climate: "Klima"
        case .painting: "Boya ve badana"
        case .tiling: "Seramik ve fayans"
        case .carpentry: "Marangozluk"
        case .cleaning: "Temizlik"
        }
    }

    var icon: String {
        switch self {
        case .electrical: "bolt.fill"
        case .plumbing: "drop.fill"
        case .climate: "snowflake"
        case .painting: "paintbrush.fill"
        case .tiling: "square.grid.2x2.fill"
        case .carpentry: "hammer.fill"
        case .cleaning: "sparkles"
        }
    }

    var services: [Service] {
        switch self {
        case .electrical:
            [.init("Priz değişimi"), .init("Kablo", "m"), .init("Aydınlatma montajı"), .init("Pano kurulumu")]
        case .plumbing:
            [.init("Musluk değişimi"), .init("Boru döşeme", "m"), .init("Lavabo montajı"), .init("Kaçak tespiti", "iş")]
        case .climate:
            [.init("Klima montajı"), .init("Klima bakımı"), .init("Ek bakır boru", "m"), .init("Klima sökümü")]
        case .painting:
            [.init("İç cephe boyası", "m²"), .init("Astar", "m²"), .init("Alçı tamiri", "m²"), .init("Tavan boyası", "m²")]
        case .tiling:
            [.init("Fayans döşeme", "m²"), .init("Seramik sökümü", "m²"), .init("Derz dolgu", "m²"), .init("Süpürgelik", "m")]
        case .carpentry:
            [.init("Dolap montajı"), .init("Mutfak tezgâhı", "m"), .init("Kapak değişimi"), .init("Raf montajı")]
        case .cleaning:
            [.init("Ev temizliği", "saat"), .init("Cam temizliği", "m²"), .init("Ofis temizliği", "gün"), .init("Koltuk yıkama")]
        }
    }

    var example: String {
        switch self {
        case .electrical: "3 adet priz değişimi tanesi 350 lira, 20 metre kablo metresi 80 lira, işçilik 2.000 lira."
        case .plumbing: "2 adet musluk değişimi tanesi 750 lira, 8 metre boru döşeme metresi 150 lira."
        case .climate: "Klima montajı 3.500 lira, 2 metre ek bakır boru metresi 650 lira."
        case .painting: "80 metrekare iç cephe boyası metrekaresi 120 lira."
        case .tiling: "25 metrekare fayans döşeme metrekaresi 500 lira."
        case .carpentry: "4 adet raf montajı tanesi 450 lira."
        case .cleaning: "5 saat ev temizliği saati 400 lira."
        }
    }
}

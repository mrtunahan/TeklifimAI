import Foundation

enum Trade: String, Codable, CaseIterable, Identifiable {
    case electrical, plumbing, climate, painting, tiling, carpentry, cleaning
    var id: String { rawValue }

    struct Service: Identifiable {
        let name: String
        let unit: String
        let aliases: [String]
        var id: String { name }

        init(_ name: String, _ unit: String = "adet", aliases: [String] = []) {
            self.name = name
            self.unit = unit
            self.aliases = aliases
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

    var services: [Service] { Self.catalog[self] ?? [] }

    // Aliases are scoped to one trade. Only whole names can share saved prices.
    private static let catalog: [Trade: [Service]] = [
        .electrical: [
            .init("Priz değişimi", aliases: ["priz değiştirme"]),
            .init("Kablo", "m"), .init("Aydınlatma montajı"), .init("Pano kurulumu"),
            .init("Sigorta değişimi", aliases: ["sigorta değiştirme"]),
            .init("V otomat", aliases: ["otomatik sigorta", "ve otomat", "v otomat sigorta"]),
            .init("Kaçak akım rölesi", aliases: ["kaçak akım rolesi", "kaçak akım koruma rölesi"]),
            .init("Anahtar değişimi", aliases: ["ışık anahtarı değişimi"]),
            .init("NYM kablo", "m", aliases: ["n y m kablo", "ne ye me kablo"]),
            .init("Kablo kanalı", "m"), .init("Buat"), .init("Topraklama", "iş"),
            .init("LED şerit", "m", aliases: ["şerit led"]), .init("Avize montajı"),
            .init("Kablo çekimi", "m", aliases: ["kablo çekme"]), .init("Kontaktör")
        ],
        .plumbing: [
            .init("Musluk değişimi", aliases: ["musluk değiştirme"]), .init("Boru döşeme", "m"),
            .init("Lavabo montajı"), .init("Kaçak tespiti", "iş", aliases: ["su kaçağı tespiti"]),
            .init("PPRC boru", "m", aliases: ["p p r c boru", "pe pe re ce boru", "pprc tesisat borusu"]),
            .init("PVC boru", "m", aliases: ["p v c boru", "pe ve ce boru"]),
            .init("Dirsek"), .init("Manşon", aliases: ["manşon bağlantı"]),
            .init("Küresel vana", aliases: ["küre vana"]), .init("Vana değişimi"),
            .init("Fleks hortum", aliases: ["flex hortum"]), .init("Batarya montajı"),
            .init("Sifon değişimi"), .init("Rezervuar tamiri", aliases: ["rezervuar onarımı"]),
            .init("Gider açma", "iş", aliases: ["gider tıkanıklığı açma"]), .init("Petek temizliği")
        ],
        .climate: [
            .init("Klima montajı", aliases: ["klima takma", "klima kurulumu"]),
            .init("Klima bakımı", aliases: ["klima bakım", "klima bakım hizmeti"]),
            .init("Ek bakır boru", "m", aliases: ["ilave bakır boru"]), .init("Klima sökümü", aliases: ["klima demontajı"]),
            .init("Bakır boru", "m"), .init("Drenaj hortumu", "m", aliases: ["tahliye hortumu"]),
            .init("R32 gaz dolumu", "kg", aliases: ["r 32 gaz dolumu", "re otuz iki gaz dolumu", "r32 gazı dolumu"]),
            .init("R410A gaz dolumu", "kg", aliases: ["r 410 a gaz dolumu", "r410a gazı dolumu"]),
            .init("Vakumlama", "iş", aliases: ["vakum işlemi"]), .init("Dış ünite montajı"),
            .init("İç ünite temizliği"), .init("Filtre temizliği"), .init("Konsol montajı"),
            .init("Gaz kaçağı tespiti", "iş"), .init("Kompresör değişimi"), .init("Klima yer değişimi")
        ],
        .painting: [
            .init("İç cephe boyası", "m²", aliases: ["iç cephe boya", "iç cephe boyama"]),
            .init("Astar", "m²", aliases: ["astar uygulaması"]), .init("Alçı tamiri", "m²"),
            .init("Tavan boyası", "m²", aliases: ["tavan boyama"]),
            .init("Saten alçı", "m²", aliases: ["saten alçı uygulaması"]),
            .init("Silikonlu boya", "m²", aliases: ["silikonlu boya uygulaması"]),
            .init("Dış cephe boyası", "m²", aliases: ["dış cephe boyama"]),
            .init("Plastik boya", "m²"), .init("Yağlı boya", "m²"), .init("Zımpara", "m²", aliases: ["zımparalama"]),
            .init("Alçı sıva", "m²"), .init("Duvar kâğıdı", "m²", aliases: ["duvar kağıdı"]),
            .init("Kapı boyama"), .init("Çatlak tamiri", "m"), .init("Kartonpiyer", "m"), .init("Küf temizliği", "m²")
        ],
        .tiling: [
            .init("Fayans döşeme", "m²", aliases: ["fayans döşemesi", "fayans kaplama"]),
            .init("Seramik sökümü", "m²", aliases: ["seramik sökme"]), .init("Derz dolgu", "m²", aliases: ["derz dolgusu"]),
            .init("Süpürgelik", "m"), .init("Kalebodur döşeme", "m²", aliases: ["kalebodur döşemesi", "kalebodur kaplama"]),
            .init("Seramik döşeme", "m²", aliases: ["seramik kaplama"]), .init("Fayans sökümü", "m²"),
            .init("Derz yenileme", "m²"), .init("Epoksi derz", "m²"), .init("Şap", "m²", aliases: ["şap atma"]),
            .init("Su yalıtımı", "m²", aliases: ["su izolasyonu"]), .init("Köşe profili", "m"),
            .init("Mozaik kaplama", "m²"), .init("Granit döşeme", "m²"),
            .init("Silikon çekimi", "m", aliases: ["silikon çekme"]), .init("Bordür", "m")
        ],
        .carpentry: [
            .init("Dolap montajı", aliases: ["dolap kurulumu"]), .init("Mutfak tezgâhı", "m", aliases: ["mutfak tezgahı"]),
            .init("Kapak değişimi"), .init("Raf montajı"),
            .init("MDF levha", "adet", aliases: ["m d f levha", "me de fe levha", "em di ef levha"]),
            .init("Suntalam", "m²", aliases: ["sunta lam"]), .init("MDF lam", "m²", aliases: ["mdflam", "m d f lam"]),
            .init("Menteşe"), .init("Frenli menteşe", aliases: ["yavaş kapanan menteşe"]),
            .init("Çekmece rayı", "takım"), .init("Kenar bandı", "m", aliases: ["kenar bant"]),
            .init("Kapı montajı"), .init("Dolap kapağı"), .init("Ahşap kesimi", "m"),
            .init("Kulp", aliases: ["dolap kulpu"]), .init("Vernik uygulaması", "m²", aliases: ["vernikleme"])
        ],
        .cleaning: [
            .init("Ev temizliği", "saat", aliases: ["ev temizleme"]), .init("Cam temizliği", "m²", aliases: ["cam silme"]),
            .init("Ofis temizliği", "gün", aliases: ["ofis temizleme"]), .init("Koltuk yıkama", aliases: ["koltuk yıkaması"]),
            .init("İnşaat sonrası temizlik", "m²", aliases: ["inşaat sonu temizliği", "inşaat sonrası temizliği"]),
            .init("Halı yıkama", "m²", aliases: ["halı yıkaması"]), .init("Yatak yıkama"),
            .init("Merdiven temizliği", "iş"), .init("Boş ev temizliği", "iş"),
            .init("Dış cephe cam temizliği", "m²"), .init("Zemin cilalama", "m²", aliases: ["zemin cilası"]),
            .init("Stor perde yıkama", "m²"), .init("Buharlı temizlik", "saat"),
            .init("Dezenfeksiyon", "m²"), .init("Mutfak temizliği", "iş"), .init("Banyo temizliği", "iş")
        ]
    ]

    static func normalized(_ name: String) -> String {
        name.lowercased(with: Locale(identifier: "tr_TR"))
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static let index: [Trade: [String: Service]] = catalog.mapValues { services in
        var result: [String: Service] = [:]
        for service in services {
            for phrase in [service.name] + service.aliases { result[normalized(phrase)] = service }
        }
        return result
    }

    func service(named name: String) -> Service? { Self.index[self]?[Self.normalized(name)] }

    var spokenExample: String {
        switch self {
        case .electrical: "Ayşe Hanım için iki kaçak akım rölesi takacağız, tanesi bin beş yüz lira. Teklif bir hafta geçerli olsun."
        case .plumbing: "Sekiz metre PPRC boru döşeyeceğiz, metresi yüz elli lira. Bir de iki dirsek, tanesi elli lira."
        case .climate: "On iki bin BTU klima montajı üç bin beş yüz lira. Bir de iki metre ek bakır boru, metresi altı yüz elli lira."
        case .painting: "Seksen metrekare saten alçı yapacağız, metrekaresi yüz lira. Yüzde on indirim yap."
        case .tiling: "Yirmi metrekare altmışa altmış kalebodur döşeyeceğiz, metrekaresi beş yüz lira."
        case .carpentry: "Dört frenli menteşe takacağız, tanesi iki yüz lira. İşçilik de bin lira olsun."
        case .cleaning: "Beş değil altı saat ev temizliği, saati dört yüz lira. Bir de iki koltuk yıkama, tanesi beş yüz lira."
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

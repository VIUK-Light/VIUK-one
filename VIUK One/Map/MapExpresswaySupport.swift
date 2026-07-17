/*
仕様:
- 役割: 高速道路施設データと進行表示に使う補助モデル群。IC、JCT、PA、SA の基礎データを持つ。
- 主な型: `ExpresswayFacilityRecord`, `ExpresswayProgressEntry`.
- 編集ポイント: 施設シード、種別、表示順、サービス情報を増やすときに触る。
*/

import Foundation
import MapKit

enum ExpresswayFacilityType: String {
    case ic = "IC"
    case jct = "JCT"
    case pa = "PA"
    case sa = "SA"

    var symbolName: String {
        switch self {
        case .ic:
            return "signpost.right.fill"
        case .jct:
            return "arrow.triangle.branch"
        case .pa, .sa:
            return "cup.and.saucer.fill"
        }
    }

    var priorityWeight: Int {
        switch self {
        case .jct:
            return 0
        case .ic:
            return 1
        case .sa:
            return 2
        case .pa:
            return 3
        }
    }
}

enum ExpresswayProgressSource {
    case bundled
    case derived
}

struct ExpresswayFacilityRecord: Identifiable {
    let id: String
    let name: String
    let type: ExpresswayFacilityType
    let coordinate: CLLocationCoordinate2D
    let roadName: String
    let direction: String?
    let services: [String]
    let aliases: [String]
}

struct ExpresswayProgressEntry: Identifiable {
    let id: String
    let name: String
    let type: ExpresswayFacilityType
    let roadName: String
    let distanceFromCurrent: CLLocationDistance
    let services: [String]
    let source: ExpresswayProgressSource
}

enum ExpresswayFacilitySeedDatabase {
    static let facilities: [ExpresswayFacilityRecord] = [
        ExpresswayFacilityRecord(
            id: "e1-okazaki-ic",
            name: "岡崎IC",
            type: .ic,
            coordinate: CLLocationCoordinate2D(latitude: 34.9556, longitude: 137.1706),
            roadName: "東名高速道路",
            direction: nil,
            services: [],
            aliases: ["岡崎インター"]
        ),
        ExpresswayFacilityRecord(
            id: "e1-otowa-gamagori-ic",
            name: "音羽蒲郡IC",
            type: .ic,
            coordinate: CLLocationCoordinate2D(latitude: 34.8840, longitude: 137.3260),
            roadName: "東名高速道路",
            direction: nil,
            services: [],
            aliases: ["音羽蒲郡インター"]
        ),
        ExpresswayFacilityRecord(
            id: "e1-kamigo-sa",
            name: "上郷SA",
            type: .sa,
            coordinate: CLLocationCoordinate2D(latitude: 35.0804, longitude: 137.1324),
            roadName: "東名高速道路",
            direction: nil,
            services: ["休憩", "給油", "食事"],
            aliases: ["上郷サービスエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e1-hamanako-sa",
            name: "浜名湖SA",
            type: .sa,
            coordinate: CLLocationCoordinate2D(latitude: 34.8046, longitude: 137.6070),
            roadName: "東名高速道路",
            direction: nil,
            services: ["休憩", "給油", "食事"],
            aliases: ["浜名湖サービスエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e1-ebina-sa",
            name: "海老名SA",
            type: .sa,
            coordinate: CLLocationCoordinate2D(latitude: 35.4379, longitude: 139.3908),
            roadName: "東名高速道路",
            direction: nil,
            services: ["休憩", "給油", "食事"],
            aliases: ["海老名サービスエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e1-ashigara-sa",
            name: "足柄SA",
            type: .sa,
            coordinate: CLLocationCoordinate2D(latitude: 35.2952, longitude: 138.9393),
            roadName: "東名高速道路",
            direction: nil,
            services: ["休憩", "給油", "食事"],
            aliases: ["足柄サービスエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e1a-okazaki-sa",
            name: "岡崎SA",
            type: .sa,
            coordinate: CLLocationCoordinate2D(latitude: 35.0399, longitude: 137.2468),
            roadName: "新東名高速道路",
            direction: nil,
            services: ["休憩", "給油", "食事"],
            aliases: ["岡崎サービスエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e1a-surugawanumazu-sa",
            name: "駿河湾沼津SA",
            type: .sa,
            coordinate: CLLocationCoordinate2D(latitude: 35.1777, longitude: 138.8340),
            roadName: "新東名高速道路",
            direction: nil,
            services: ["休憩", "給油", "食事"],
            aliases: ["駿河湾沼津サービスエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e1a-shinshiro-ic",
            name: "新城IC",
            type: .ic,
            coordinate: CLLocationCoordinate2D(latitude: 34.9792, longitude: 137.4705),
            roadName: "新東名高速道路",
            direction: nil,
            services: [],
            aliases: ["新城インター"]
        ),
        ExpresswayFacilityRecord(
            id: "e1a-nagashino-shitaragahara-pa",
            name: "長篠設楽原PA",
            type: .pa,
            coordinate: CLLocationCoordinate2D(latitude: 34.9600, longitude: 137.5738),
            roadName: "新東名高速道路",
            direction: nil,
            services: ["休憩"],
            aliases: ["長篠設楽原パーキングエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e23-kariya-pa",
            name: "刈谷PA",
            type: .pa,
            coordinate: CLLocationCoordinate2D(latitude: 35.0102, longitude: 137.0201),
            roadName: "伊勢湾岸自動車道",
            direction: nil,
            services: ["休憩", "食事"],
            aliases: ["刈谷パーキングエリア", "刈谷ハイウェイオアシス"]
        ),
        ExpresswayFacilityRecord(
            id: "e23-toyotaminami-ic",
            name: "豊田南IC",
            type: .ic,
            coordinate: CLLocationCoordinate2D(latitude: 35.0128, longitude: 137.1008),
            roadName: "伊勢湾岸自動車道",
            direction: nil,
            services: [],
            aliases: ["豊田南インター"]
        ),
        ExpresswayFacilityRecord(
            id: "e23-toyotahigashi-ic",
            name: "豊田東IC",
            type: .ic,
            coordinate: CLLocationCoordinate2D(latitude: 35.0557, longitude: 137.1790),
            roadName: "伊勢湾岸自動車道",
            direction: nil,
            services: [],
            aliases: ["豊田東インター"]
        ),
        ExpresswayFacilityRecord(
            id: "jct-toyota",
            name: "豊田JCT",
            type: .jct,
            coordinate: CLLocationCoordinate2D(latitude: 35.0914, longitude: 137.1611),
            roadName: "東名高速道路",
            direction: nil,
            services: [],
            aliases: ["豊田ジャンクション"]
        ),
        ExpresswayFacilityRecord(
            id: "jct-toyotahigashi",
            name: "豊田東JCT",
            type: .jct,
            coordinate: CLLocationCoordinate2D(latitude: 35.0530, longitude: 137.1868),
            roadName: "伊勢湾岸自動車道",
            direction: nil,
            services: [],
            aliases: ["豊田東ジャンクション"]
        ),
        ExpresswayFacilityRecord(
            id: "jct-komaki",
            name: "小牧JCT",
            type: .jct,
            coordinate: CLLocationCoordinate2D(latitude: 35.3037, longitude: 136.9431),
            roadName: "東名高速道路",
            direction: nil,
            services: [],
            aliases: ["小牧ジャンクション"]
        ),
        ExpresswayFacilityRecord(
            id: "jct-gotemba",
            name: "御殿場JCT",
            type: .jct,
            coordinate: CLLocationCoordinate2D(latitude: 35.2695, longitude: 138.9464),
            roadName: "新東名高速道路",
            direction: nil,
            services: [],
            aliases: ["御殿場ジャンクション"]
        ),
        ExpresswayFacilityRecord(
            id: "jct-ebina",
            name: "海老名JCT",
            type: .jct,
            coordinate: CLLocationCoordinate2D(latitude: 35.4428, longitude: 139.4072),
            roadName: "圏央道",
            direction: nil,
            services: [],
            aliases: ["海老名ジャンクション"]
        ),
        ExpresswayFacilityRecord(
            id: "e1a-tsuchiyama-sa",
            name: "土山SA",
            type: .sa,
            coordinate: CLLocationCoordinate2D(latitude: 34.9294, longitude: 136.3535),
            roadName: "新名神高速道路",
            direction: nil,
            services: ["休憩", "給油", "食事"],
            aliases: ["土山サービスエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e1a-suzuka-pa",
            name: "鈴鹿PA",
            type: .pa,
            coordinate: CLLocationCoordinate2D(latitude: 34.9073, longitude: 136.5401),
            roadName: "新名神高速道路",
            direction: nil,
            services: ["休憩", "食事"],
            aliases: ["鈴鹿パーキングエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e1a-taga-sa",
            name: "多賀SA",
            type: .sa,
            coordinate: CLLocationCoordinate2D(latitude: 35.2015, longitude: 136.2658),
            roadName: "名神高速道路",
            direction: nil,
            services: ["休憩", "給油", "食事"],
            aliases: ["多賀サービスエリア"]
        ),
        ExpresswayFacilityRecord(
            id: "e19-uchitsutoge-pa",
            name: "内津峠PA",
            type: .pa,
            coordinate: CLLocationCoordinate2D(latitude: 35.3065, longitude: 137.0452),
            roadName: "中央自動車道",
            direction: nil,
            services: ["休憩"],
            aliases: ["内津峠パーキングエリア"]
        )
    ]
}

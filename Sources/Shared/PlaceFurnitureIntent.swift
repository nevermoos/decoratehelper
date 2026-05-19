import AppIntents

extension FurnitureType: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "家具" }
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] {
        [
            .table: "餐桌",
            .chair: "椅子",
            .sofa: "沙发",
            .bed: "床",
            .wardrobe: "衣柜",
            .cabinet: "边柜",
            .tvStand: "电视柜",
            .coffeeTable: "茶几",
            .nightstand: "床头柜",
            .floorLamp: "落地灯",
            .plant: "绿植",
            .rug: "地毯",
            .unknown: "未知",
        ]
    }
}

struct PlaceFurnitureIntent: AppIntent {
    static var title: LocalizedStringResource { "选择家具" }
    static var description: IntentDescription { "打开装修助手并选择一件家具。扫描地面后轻点放置。" }
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "家具")
    var furniture: FurnitureType

    @MainActor
    func perform() async throws -> some IntentResult {
        if furniture != .unknown { IntentHandling.shared.pending = .select(furniture) }
        return .result()
    }
}

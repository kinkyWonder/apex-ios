import AppIntents
import Foundation

enum KrispyWidgetAppearance: String, AppEnum {
    case followApp, glass, classic, minimal

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Appearance")
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .followApp: DisplayRepresentation(title: "Use app setting"),
        .glass: DisplayRepresentation(title: "Glass"),
        .classic: DisplayRepresentation(title: "Classic"),
        .minimal: DisplayRepresentation(title: "Minimal")
    ]

    var themeOverride: WingTheme? {
        switch self {
        case .followApp: nil
        case .glass: .glass
        case .classic: .classic
        case .minimal: .minimal
        }
    }
}

enum KrispyWidgetMapMode: String, AppEnum {
    case followApp, ranked, pubs, wildcard

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Map mode")
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .followApp: DisplayRepresentation(title: "Use app setting"),
        .ranked: DisplayRepresentation(title: "Ranked"),
        .pubs: DisplayRepresentation(title: "Pubs"),
        .wildcard: DisplayRepresentation(title: "Joker")
    ]

    var wingMode: WingMode? {
        switch self {
        case .followApp: nil
        case .ranked: .ranked
        case .pubs: .pubs
        case .wildcard: .wildcard
        }
    }
}

protocol KrispyWidgetPresentationIntent: WidgetConfigurationIntent {
    var appearance: KrispyWidgetAppearance { get }
    var modeOverride: WingMode? { get }
}

struct KrispyCardIntent: KrispyWidgetPresentationIntent {
    static let title: LocalizedStringResource = "Widget appearance"
    static let description = IntentDescription("Set the style of this widget only.")

    @Parameter(title: "Appearance", default: .followApp)
    var appearance: KrispyWidgetAppearance

    var modeOverride: WingMode? { nil }
}

struct KrispyMapIntent: KrispyWidgetPresentationIntent {
    static let title: LocalizedStringResource = "Map widget settings"
    static let description = IntentDescription("Set the style and map mode of this widget only.")

    @Parameter(title: "Appearance", default: .followApp)
    var appearance: KrispyWidgetAppearance

    @Parameter(title: "Map mode", default: .followApp)
    var rotationMode: KrispyWidgetMapMode

    var modeOverride: WingMode? { rotationMode.wingMode }
}

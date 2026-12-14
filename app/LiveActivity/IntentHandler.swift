import Foundation
import Intents

// INExtension handler for the SelectWidgetStation widget
// configuration intent (2026-12-02, legacy INIntent route).
// Runs in its own appex (WidgetIntents.appex,
// com.apple.intents-service): the widget appex's principal
// class is the @main WidgetBundle, so the long-press
// 「编辑小组件」panel's options cannot be served from there.
// Options come from timetable/index.json (WidgetIntentData);
// the city parameter carries the display NAME (NSString
// options render verbatim in the panel) and the widget
// provider maps it back to the city key.
//
// Both the async and completion-handler forms of the provide
// methods are implemented: which one the generated
// SelectWidgetStationIntentHandling protocol declares depends
// on the intentscompiler version, and an undeclared extra
// method is harmless while a missing one silently yields an
// empty option list. There is deliberately no handle():
// widget configuration never executes the intent.

class IntentHandler: INExtension, SelectWidgetStationIntentHandling {

    /// Defaults mirror StaticWidgetStationStore (widget
    /// appex): this appex cannot import that file, so the
    /// fallback city/station and the App Group keys are
    /// repeated here as literals. Keep in sync.
    private static let defaultCityKey = "bj"
    private static let defaultStationName = "安贞门"
    private static let groupSuiteName = "group.com.SubwayLite.Au"
    private static let groupCityKey = "staticWidget.city"
    private static let groupStationKey = "staticWidget.stationName"

    override func handler(for intent: INIntent) -> Any {
        return self
    }

    // MARK: - City options

    func provideCityOptionsCollection(for intent: SelectWidgetStationIntent) async throws -> INObjectCollection<NSString> {
        cityOptions()
    }

    func provideCityOptionsCollection(for intent: SelectWidgetStationIntent,
                                      with completion: @escaping (INObjectCollection<NSString>?, Error?) -> Void) {
        completion(cityOptions(), nil)
    }

    private func cityOptions() -> INObjectCollection<NSString> {
        INObjectCollection(items: WidgetIntentData.cityKeys().map { WidgetIntentData.cityName($0) as NSString })
    }

    func defaultCity(for intent: SelectWidgetStationIntent) -> String? {
        // Prefer the station the app / static widget last
        // picked (App Group suite, when it survived signing),
        // else the default city.
        if let g = UserDefaults(suiteName: Self.groupSuiteName),
           let key = g.string(forKey: Self.groupCityKey) {
            return WidgetIntentData.cityName(key)
        }
        return WidgetIntentData.cityName(Self.defaultCityKey)
    }

    // MARK: - Station options

    func provideStationOptionsCollection(for intent: SelectWidgetStationIntent) async throws -> INObjectCollection<NSString> {
        stationOptions(for: intent)
    }

    func provideStationOptionsCollection(for intent: SelectWidgetStationIntent,
                                         with completion: @escaping (INObjectCollection<NSString>?, Error?) -> Void) {
        completion(stationOptions(for: intent), nil)
    }

    private func stationOptions(for intent: SelectWidgetStationIntent) -> INObjectCollection<NSString> {
        // Stations of the picked city; the default city's
        // when the city parameter is still empty/unknown (the
        // panel asks for station options before a city is
        // chosen on a fresh instance).
        let key = WidgetIntentData.cityKey(forName: intent.city) ?? Self.defaultCityKey
        return INObjectCollection(items: WidgetIntentData.stationNames(city: key).map { $0 as NSString })
    }

    func defaultStation(for intent: SelectWidgetStationIntent) -> String? {
        if let g = UserDefaults(suiteName: Self.groupSuiteName),
           let name = g.string(forKey: Self.groupStationKey) {
            return name
        }
        return Self.defaultStationName
    }
}

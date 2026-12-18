import Intents
import SwiftUI
import WidgetKit

// Legacy INIntent-configurable first/last-train widget
// (2026-12-02, user "你试试"): long-press「编辑小组件」station
// picking via IntentConfiguration + the custom INIntent
// SelectWidgetStation (WidgetConfig.intentdefinition; options
// served by the separate WidgetIntents.appex INExtension
// handler — IntentHandler.swift). The AppIntentConfiguration
// form stalled grey on device in #234/#240 (the system never
// delivered its timeline; probe-proved configuration-intent
// reconstruction stall). The INIntent route is the pre-iOS-17
// mechanism and does not share that reconstruction path.
//
// This widget coexists with the pure static
// FirstLastStaticWidget under its own kind
// ("FirstLastConfigurableWidget") so the two never fight over
// stored state; the static widget is untouched. Rendering is
// the shared FirstLastTrainView with the station-stepper row
// OFF (stationSwitcher false — on this widget the station is
// chosen in the edit panel, not by stepping).
//
// City handling: the intent's city parameter carries the
// display NAME (NSString options render their value verbatim
// in the panel), mapped back to the city key here via the
// bundled index. When the intent carries no (valid) station —
// fresh instance, stale pick after a data change — the entry
// falls back to the static widget's stored station
// (StaticWidgetStationStore, App Group suite first), then to
// the 安贞门/北京 defaults, exactly like the static provider.

/// City display name -> city key, via the bundled index.
enum WidgetIntentCity {
    static func key(forName name: String?) -> String? {
        guard let name = name, !name.isEmpty else { return nil }
        return WidgetData.cityOrder.first { WidgetData.cityName($0) == name }
    }
}

struct FirstLastConfigurableProvider: IntentTimelineProvider {
    typealias Intent = SelectWidgetStationIntent
    /// Always the retained pre-redesign widget
    /// (entry.legacyLayout). The redesigned next-train
    /// widget is NOT configurable (user 2026-12-18
    /// 「后发你的这种小组件不要动态」/「去可编辑」): it is a
    /// plain StaticConfiguration (NextTrainWidget in
    /// FirstLastTrainWidget.swift) whose station follows
    /// the in-app「设为小组件车站」pick. Only this old
    /// widget keeps the long-press edit panel.
    var legacyLayout: Bool = true

    func placeholder(in context: Context) -> FirstLastEntry {
        firstLastLog.notice("intent placeholder")
        return FirstLastEntry(date: Date(), configured: true,
                              stationName: StaticWidgetStationStore.defaultStationName,
                              cityName: WidgetData.cityName(StaticWidgetStationStore.defaultCityKey),
                              lines: [],
                              columnLayout: true,
                              legacyLayout: legacyLayout)
    }

    func getSnapshot(for configuration: SelectWidgetStationIntent, in context: Context,
                     completion: @escaping (FirstLastEntry) -> Void) {
        firstLastLog.notice("intent snapshot preview=\(context.isPreview)")
        completion(entry(for: configuration, at: Date()))
    }

    func getTimeline(for configuration: SelectWidgetStationIntent, in context: Context,
                     completion: @escaping (Timeline<FirstLastEntry>) -> Void) {
        firstLastLog.notice("intent timeline")
        let now = Date()
        completion(Timeline(entries: firstLastTimelineEntries(base: entry(for: configuration, at: now), now: now),
                            policy: .atEnd))
    }

    private func entry(for configuration: SelectWidgetStationIntent, at date: Date) -> FirstLastEntry {
        // The intent's station wins when it still exists in the
        // bundled data; otherwise fall back to the static
        // widget's stored station (and finally the defaults) —
        // the widget must never sit empty because a pick went
        // stale.
        let stored = StaticWidgetStationStore.currentSelection()
        var city = stored?.city ?? StaticWidgetStationStore.defaultCityKey
        var name = stored?.station ?? StaticWidgetStationStore.defaultStationName
        if let picked = configuration.station, !picked.isEmpty {
            let pickedCity = WidgetIntentCity.key(forName: configuration.city) ?? city
            if WidgetData.stationExists(city: pickedCity, station: picked) {
                city = pickedCity
                name = picked
            }
        }
        return FirstLastEntry(date: date,
                              configured: true,
                              stationName: name,
                              cityName: WidgetData.cityName(city),
                              cityKey: city,
                              lines: WidgetData.lines(city: city, station: name),
                              stationSwitcher: false,
                              columnLayout: true,
                              legacyLayout: legacyLayout)
    }
}

/// The OLD first/last-train widget, retained (2026-12-18,
/// user "旧小组件保留" with a screenshot of the column
/// layout): it keeps the original kind, name and
/// small/medium families, so instances already on the home
/// screen keep showing exactly this — station + city,
/// 首班/末班 columns per direction, plain system
/// background; a single line's block is centred.
struct FirstLastConfigurableWidget: Widget {
    var body: some WidgetConfiguration {
        IntentConfiguration(kind: "FirstLastConfigurableWidget",
                            intent: SelectWidgetStationIntent.self,
                            provider: FirstLastConfigurableProvider(legacyLayout: true)) { entry in
            FirstLastTrainView(entry: entry)
        }
        .configurationDisplayName("首末班车·可编辑")
        .description("长按「编辑小组件」选择城市和车站，查看各线路、各方向的首班车和末班车时间")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

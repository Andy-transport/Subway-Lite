// AmapFormalMap.swift — FORMAL VERSION ONLY (branch formal-amap).
// Compiled only when build.sh passes -D FORMAL_AMAP and links
// MAMapKit + AMapFoundationKit. Test build never includes this.
//
// Scope (user 2026-12-22): mainland-China cities' ORDINARY map =
// Amap transit view (MAMapTypeBus, SDK's own coloured rail lines),
// no self-drawn operating overlay, station pins kept + tappable
// into the existing station card. HK/Macau stay MapKit + OSM.
// 建设地图 removed in formal; 建设图/12月线网图 unchanged.
// Amap authorization: user reported 「高德同意了 不能超过100人」
// — cap scope unconfirmed, small-scale trial only.
//
// Key: read from Info.plist AMapAPIKey, injected at CI packaging
// time from CircleCI env AMAP_IOS_KEY. Never committed. Missing
// key or no privacy consent => caller falls back to MapKit map.

import UIKit
import SwiftUI
import CoreLocation

#if FORMAL_AMAP
import AMapFoundationKit
import MAMapKit
#endif

enum AmapFormalConfig {
    static let placeholder = "REPLACE_WITH_AMAP_IOS_KEY_VIA_CI_SECRET"

    static var apiKey: String? {
        guard let raw = Bundle.main.object(
            forInfoDictionaryKey: "AMapAPIKey") as? String,
              !raw.isEmpty, raw != placeholder else { return nil }
        return raw
    }

    /// Privacy consent for the formal policy version (which
    /// contains the Amap SDK clause). Browse-only or not yet
    /// agreed => Amap stays off, MapKit fallback shows.
    static var privacyConsented: Bool {
        UserDefaults.standard.string(
            forKey: "metro-privacyPolicyVersion")
            == PrivacyGate.policyVersion
    }

    static let mapKitCities: Set<String> = ["hk", "mo"]

    static func useAmapOrdinaryMap(city: String,
                                   planOverlay: Bool,
                                   dec2026Overlay: Bool) -> Bool {
        #if FORMAL_AMAP
        guard apiKey != nil, privacyConsented else { return false }
        guard !planOverlay, !dec2026Overlay else { return false }
        return !mapKitCities.contains(city)
        #else
        return false
        #endif
    }

    private static var configured = false

    /// Must run only after privacy consent; Amap requires
    /// updatePrivacyShow/Agree before any MAMapView exists.
    static func configureAfterPrivacyConsent() {
        #if FORMAL_AMAP
        guard !configured, privacyConsented,
              let key = apiKey else { return }
        configured = true
        MAMapView.updatePrivacyShow(.didShow,
                                    privacyInfo: .didContain)
        MAMapView.updatePrivacyAgree(.didAgree)
        AMapServices.shared().apiKey = key
        #endif
    }
}

#if FORMAL_AMAP
/// Amap transit map for the ordinary-map surface. Station pins
/// are small dots (zoom-gated like the MapKit face); tapping a
/// pin selects the station (existing card overlay in
/// RealMapHomeView), tapping empty map clears selection.
struct AmapTransitMapView: UIViewRepresentable {
    @EnvironmentObject var store: RealMapStore

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MAMapView {
        AmapFormalConfig.configureAfterPrivacyConsent()
        let map = MAMapView(frame: .zero)
        map.delegate = context.coordinator
        map.mapType = .bus
        map.showsUserLocation = true
        map.showsCompass = false
        map.showsScale = false
        // Amap logo/copyright stay visible per SDK terms.
        if let region = store.initialCameraRegion() {
            map.setCenter(region.center, animated: false)
            let span = max(region.span.latitudeDelta, 0.02)
            map.setZoomLevel(
                CGFloat(max(3, min(19,
                    log2(360.0 / span) - 1))), animated: false)
        }
        context.coordinator.map = map
        context.coordinator.reloadPins()
        return map
    }

    func updateUIView(_ map: MAMapView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.reloadPins()
        if let focus = store.consumePendingCameraFocus() {
            map.setCenter(focus, animated: true)
            map.setZoomLevel(15, animated: true)
        }
    }

    final class Coordinator: NSObject, MAMapViewDelegate {
        var parent: AmapTransitMapView
        weak var map: MAMapView?
        private var pinSignature = ""
        private var annotationsByName: [String: MAPointAnnotation] = [:]

        init(_ parent: AmapTransitMapView) { self.parent = parent }

        func reloadPins() {
            guard let map else { return }
            let store = parent.store
            let pins = store.stationPins().filter { !$0.construction }
            let sig = "\(store.city)|\(pins.count)|\(store.selected ?? "")"
            guard sig != pinSignature else { return }
            pinSignature = sig
            if let old = map.annotations, !old.isEmpty {
                map.removeAnnotations(old)
            }
            annotationsByName = [:]
            let anns: [MAPointAnnotation] = pins.map { pin in
                let a = MAPointAnnotation()
                a.coordinate = pin.coord
                a.title = pin.name
                annotationsByName[pin.name] = a
                return a
            }
            map.addAnnotations(anns)
        }

        func mapView(_ mapView: MAMapView,
                     viewFor annotation: MAAnnotation!)
            -> MAAnnotationView! {
            if annotation is MAUserLocation { return nil }
            let id = "stationPin"
            var view = mapView.dequeueReusableAnnotationView(
                withIdentifier: id)
            if view == nil {
                view = MAAnnotationView(annotation: annotation,
                                        reuseIdentifier: id)
                view?.canShowCallout = false
            }
            let selected = annotation.title == parent.store.selected
            let size: CGFloat = selected ? 16 : 10
            view?.image = Self.dotImage(size: size,
                                        selected: selected)
            view?.centerOffset = .zero
            return view
        }

        func mapView(_ mapView: MAMapView,
                     didSelect view: MAAnnotationView) {
            if let name = view.annotation?.title ?? nil {
                parent.store.selected = name
            }
        }

        func mapView(_ mapView: MAMapView,
                     didSingleTappedAt coordinate:
                        CLLocationCoordinate2D) {
            parent.store.selected = nil
        }

        private static func dotImage(size: CGFloat,
                                     selected: Bool) -> UIImage {
            let r = UIGraphicsImageRenderer(
                size: CGSize(width: size, height: size))
            return r.image { ctx in
                let rect = CGRect(x: 1, y: 1,
                                  width: size - 2,
                                  height: size - 2)
                ctx.cgContext.setFillColor(
                    (selected ? UIColor.systemBlue
                              : UIColor.white).cgColor)
                ctx.cgContext.fillEllipse(in: rect)
                ctx.cgContext.setStrokeColor(
                    UIColor.systemBlue.cgColor)
                ctx.cgContext.setLineWidth(2)
                ctx.cgContext.strokeEllipse(in: rect)
            }
        }
    }
}
#endif

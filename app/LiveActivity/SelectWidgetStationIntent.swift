// SelectWidgetStationIntent.swift
//
// Hand-written equivalent of the Swift code intentscompiler
// generates from WidgetConfig.intentdefinition.
//
// Why hand-written: build #243 failed on the CI runner with
// "xcrun: error: unable to find utility intentscompiler" —
// that runner's Xcode does not ship the tool, so build.sh
// cannot generate this code at build time. This file is the
// checked-in replacement (the fallback planned when the
// INIntent widget route was built); build.sh compiles it
// directly into the widget appex, the 2c const-values
// harvest, and WidgetIntents.appex.
//
// Keep in sync with WidgetConfig.intentdefinition:
//   intent SelectWidgetStation (category information,
//   configurable, eligible for widgets)
//   parameters: city (String, dynamic enumeration, tag 1),
//               station (String, dynamic enumeration,
//               parent city HasAnyValue, tag 2)
//   response codes: success, failure; no output parameters.
//
// The shape mirrors intentscompiler's standard Swift output:
// an INIntent subclass with @NSManaged properties, a
// response-code enum, an INIntentResponse subclass, and the
// handling protocol. The protocol declares the
// completion-handler forms with the canonical ObjC selectors
// SiriKit dispatches on; IntentHandler.swift implements those
// (and, harmlessly, the async forms too).

import Foundation
import Intents

@available(iOS 10.0, *)
@objc(SelectWidgetStationIntent)
public class SelectWidgetStationIntent: INIntent {
    @NSManaged public var city: String?
    @NSManaged public var station: String?

    // No convenience init: nothing in the app constructs this
    // intent (the system instantiates it for widget
    // configuration), and `self.init(identifier:)` resolves
    // to this class's own initializer rather than INIntent's,
    // which fails to compile (build #244).
}

@available(iOS 10.0, *)
@objc(SelectWidgetStationIntentResponseCode)
public enum SelectWidgetStationIntentResponseCode: Int {
    case unspecified = 0
    case ready = 1
    case continueInApp = 2
    case inProgress = 3
    case success = 4
    case failure = 5
}

@available(iOS 10.0, *)
@objc(SelectWidgetStationIntentResponse)
public class SelectWidgetStationIntentResponse: INIntentResponse {
    @available(iOS 10.0, *)
    public convenience init(code: SelectWidgetStationIntentResponseCode, userActivity: NSUserActivity?) {
        self.init()
        self.code = code
        self.userActivity = userActivity
    }

    @available(iOS 10.0, *)
    public static func success() -> SelectWidgetStationIntentResponse {
        return SelectWidgetStationIntentResponse(code: .success, userActivity: nil)
    }

    @available(iOS 10.0, *)
    public static func failure() -> SelectWidgetStationIntentResponse {
        return SelectWidgetStationIntentResponse(code: .failure, userActivity: nil)
    }

    @NSManaged public var code: SelectWidgetStationIntentResponseCode
}

@available(iOS 10.0, *)
@objc(SelectWidgetStationIntentHandling)
public protocol SelectWidgetStationIntentHandling: INIntentHandlerProviding {

    @available(iOS 10.0, *)
    @objc(handleSelectWidgetStation:completion:)
    optional func handle(intent: SelectWidgetStationIntent, completion: @escaping (SelectWidgetStationIntentResponse) -> Void)

    @available(iOS 10.0, *)
    @objc(confirmSelectWidgetStation:completion:)
    optional func confirm(intent: SelectWidgetStationIntent, completion: @escaping (SelectWidgetStationIntentResponse) -> Void)

    @available(iOS 10.0, *)
    @objc(resolveCityForSelectWidgetStation:withCompletion:)
    optional func resolveCity(for intent: SelectWidgetStationIntent, with completion: @escaping (INStringResolutionResult) -> Void)

    @available(iOS 10.0, *)
    @objc(provideCityOptionsCollectionForSelectWidgetStation:withCompletion:)
    optional func provideCityOptionsCollection(for intent: SelectWidgetStationIntent, with completion: @escaping (INObjectCollection<NSString>?, Error?) -> Void)

    @available(iOS 10.0, *)
    @objc(defaultCityForSelectWidgetStation:)
    optional func defaultCity(for intent: SelectWidgetStationIntent) -> String?

    @available(iOS 10.0, *)
    @objc(resolveStationForSelectWidgetStation:withCompletion:)
    optional func resolveStation(for intent: SelectWidgetStationIntent, with completion: @escaping (INStringResolutionResult) -> Void)

    @available(iOS 10.0, *)
    @objc(provideStationOptionsCollectionForSelectWidgetStation:withCompletion:)
    optional func provideStationOptionsCollection(for intent: SelectWidgetStationIntent, with completion: @escaping (INObjectCollection<NSString>?, Error?) -> Void)

    @available(iOS 10.0, *)
    @objc(defaultStationForSelectWidgetStation:)
    optional func defaultStation(for intent: SelectWidgetStationIntent) -> String?
}

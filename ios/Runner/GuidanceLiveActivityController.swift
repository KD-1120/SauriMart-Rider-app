import ActivityKit
import Flutter
import Foundation

/// Starts, updates and ends the turn-by-turn Live Activity for the Dart side
/// (lib/features/notifications/guidance_live_activity.dart) over the
/// "saurimart/live_activity" channel.
final class GuidanceLiveActivityController {
  private var activity: Activity<GuidanceActivityAttributes>?

  init(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "saurimart/live_activity", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "show":
        Task { result(await self.show(args)) }
      case "end":
        Task {
          await self.endAll()
          result(nil)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    // An activity left behind by a killed app would show a stale turn.
    Task { await endAll() }
  }

  /// Starts the activity, or updates it when one is running. Returns false
  /// when the rider has turned Live Activities off.
  private func show(_ args: [String: Any]) async -> Bool {
    guard let state = Self.state(args) else { return false }
    let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(120))
    if let activity, activity.activityState == .active {
      await activity.update(content)
      return true
    }
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return false }
    let destination = args["destination"] as? String ?? ""
    do {
      activity = try Activity.request(
        attributes: GuidanceActivityAttributes(destination: destination),
        content: content,
        pushType: nil
      )
      return true
    } catch {
      return false
    }
  }

  private func endAll() async {
    activity = nil
    for running in Activity<GuidanceActivityAttributes>.activities {
      await running.end(nil, dismissalPolicy: .immediate)
    }
  }

  private static func state(_ args: [String: Any]) -> GuidanceActivityAttributes.ContentState? {
    guard let distance = args["distance"] as? String,
          let instruction = args["instruction"] as? String else { return nil }
    let arrival = (args["arrivalEpochMs"] as? NSNumber).map {
      Date(timeIntervalSince1970: $0.doubleValue / 1000)
    }
    return GuidanceActivityAttributes.ContentState(
      distance: distance,
      instruction: instruction,
      detail: args["detail"] as? String ?? "",
      maneuver: args["maneuver"] as? String ?? "arrow.up",
      arrival: arrival,
      rerouting: args["rerouting"] as? Bool ?? false
    )
  }
}

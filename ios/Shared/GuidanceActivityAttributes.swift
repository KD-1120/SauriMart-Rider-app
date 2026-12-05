import ActivityKit
import Foundation

/// Turn-by-turn Live Activity shown on the Lock Screen and in the Dynamic
/// Island while SauriMart Navigation guides. Compiled into both the app
/// (which starts and updates it) and the widget extension (which draws it),
/// so both sides agree on the encoded state.
struct GuidanceActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    /// Distance to the next maneuver, already formatted ("200 m").
    var distance: String
    /// What to do there ("Turn left onto Oxford Street").
    var instruction: String
    /// Street and time left ("Oxford Street · 3 min to House 12").
    var detail: String
    /// SF Symbol for the maneuver arrow.
    var maneuver: String
    /// Expected arrival, when known.
    var arrival: Date?
    /// A new route is being fetched.
    var rerouting: Bool
  }

  /// The stop being guided to.
  var destination: String
}

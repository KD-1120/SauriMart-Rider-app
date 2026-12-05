import ActivityKit
import SwiftUI
import WidgetKit

private let brandBlue = Color(red: 15 / 255, green: 92 / 255, blue: 153 / 255)

/// Next turn on the Lock Screen and in the Dynamic Island, like the Live
/// Activity Google Maps and Apple Maps show while navigating.
struct GuidanceLiveActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: GuidanceActivityAttributes.self) { context in
      LockScreenGuidanceView(state: context.state, destination: context.attributes.destination)
        .activityBackgroundTint(brandBlue)
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      let state = context.state
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Image(systemName: state.maneuver)
            .font(.system(size: 38, weight: .bold))
            .foregroundStyle(.white)
            .padding(.leading, 4)
            .accessibilityHidden(true)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(state.distance)
            .font(.system(size: 26, weight: .heavy))
            .foregroundStyle(.white)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
        }
        DynamicIslandExpandedRegion(.center) {
          Text(state.instruction)
            .font(.headline)
            .foregroundStyle(.white)
            .lineLimit(2)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack {
            Text(state.detail).lineLimit(1)
            Spacer()
            if let arrival = state.arrival {
              Text(arrival, style: .time)
            }
          }
          .font(.subheadline)
          .foregroundStyle(.white.opacity(0.8))
        }
      } compactLeading: {
        Image(systemName: state.maneuver)
          .foregroundStyle(.white)
          .accessibilityHidden(true)
      } compactTrailing: {
        Text(state.distance)
          .font(.system(.body, design: .rounded).weight(.bold))
          .foregroundStyle(.white)
      } minimal: {
        Image(systemName: state.maneuver)
          .foregroundStyle(.white)
          .accessibilityLabel(state.instruction)
      }
      .keylineTint(brandBlue)
    }
  }
}

struct LockScreenGuidanceView: View {
  let state: GuidanceActivityAttributes.ContentState
  let destination: String

  var body: some View {
    HStack(alignment: .center, spacing: 16) {
      Image(systemName: state.maneuver)
        .font(.system(size: 44, weight: .bold))
        .frame(width: 56)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(state.rerouting ? "Rerouting…" : state.distance)
          .font(.system(size: 30, weight: .heavy))
          .lineLimit(1)
          .minimumScaleFactor(0.7)
        Text(state.instruction)
          .font(.headline)
          .lineLimit(2)
        HStack {
          Text(state.detail).lineLimit(1)
          Spacer(minLength: 8)
          if let arrival = state.arrival {
            Text(arrival, style: .time)
          }
        }
        .font(.subheadline)
        .opacity(0.85)
      }
    }
    .foregroundStyle(.white)
    .padding(16)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(state.distance), \(state.instruction). \(state.detail). Going to \(destination)")
  }
}

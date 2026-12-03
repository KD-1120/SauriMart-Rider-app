# Guidance core compared with Ferrostar

Source read: Ferrostar 0.59.0 (commit a499f243, 22 October 2026), BSD-3-Clause, © Stadia Maps. Files: `common/ferrostar/src/deviation_detection.rs`, `algorithms.rs`, `models.rs`, `navigation_controller/mod.rs`, `navigation_controller/step_advance/conditions.rs`, `android/core/.../FerrostarCore.kt` and the demo app configurations. 0.60.0 (1 December 2026) was skipped because it was under two weeks old.

## Differences found

| Area | Ferrostar 0.59.0 | SauriMart before | SauriMart now |
|---|---|---|---|
| Progress model | Tracks the current step. The rider is snapped only to the current step's line. | Snapped to a window of the whole route, 30 m back to 400 m ahead. | Ported: snapped to the current step. |
| Off-route check | Current step first. If beyond the limit, future steps only (never earlier ones). Result is on route, off the step but on the route, or completely off. | Distance to the windowed match. | Ported, with the same three outcomes. |
| Step advance | Demo default: latch within 30 m of the step's end, then advance once 5 m off the step polyline while not completely off route. Accuracy must be 32 m or better. | Implicit, by position along the route. | Ported with the same values. |
| One fix passing several steps | Re-evaluates the same fix against each new step. | Not applicable. | Ported. |
| Overlapping out-and-back / U-turn | Documented weakness: the rider never leaves the current step's line. | Direction-of-travel penalty. | Extension: after the latch, advance when movement since the latch runs against the current step's last segment and along the next one. |
| Off the step but on a future step | Default handler fetches new routes. | Not applicable. | Extension: jump to the first future step within the limit. This keeps the earlier GPS-gap behaviour without a network request. |
| Off-route limit | 50 m. Fixes worse than 15 m accuracy are ignored. | max(60 m, 2 × accuracy). Fixes worse than 50 m ignored. | max(50 m, 2 × accuracy). Fixes worse than 50 m ignored. |
| Reroute trigger | First deviating fix, 5 s cooldown, 50 m moved since the last recalculation, one request in flight. | 3 consecutive off-route fixes. | 3 consecutive completely-off-route fixes, plus the 5 s cooldown and 50 m movement guard. Three fixes is kept for noisy motorcycle GPS. |
| Deviation timing | Computed from the previous trip state, so it lags one fix. | Current fix. | Current fix (not ported). |
| Instructions while lost | Visual and spoken instructions suppressed when completely off route. | Progress hidden past the limit. | Same as Ferrostar. |
| Cue timing | A step's cues announce the maneuver at its end. The latest cue passed is chosen, with a 5 m tolerance. | Same rule, no tolerance. | 5 m tolerance added. |
| Banner text | A step's visual instruction describes the maneuver at its end. | Parser attached a step's banner to the maneuver at its start. | Fixed: step N's banner labels maneuver N+1. |
| Time remaining | Current step's share of its duration plus the remaining steps' durations. | Route duration × distance fraction. | Ported when step durations are present; otherwise the old estimate. |
| Arrival | Last two steps advance within 10 m of the end. | Remaining ≤ 50 m and within 25 m of the destination at 25 m accuracy. | Kept, because delivery pins are often off the road network. |

## Test evidence

- **Self-intersecting route:** `test/fixtures/valhalla_self_intersecting_osrm_response.json` is copied unchanged from Ferrostar. The test first checks that the route really crosses itself, then rides it at 5 m spacing. It asserts no reroute, progress on every fix, steps that only move forward, remaining distance that never rises, and arrival.
- **Out-and-back:** covered by the direction extension.
- **GPS gap:** recovers on the next fix with no reroute.

## Second round: course, waypoints, annotations

| Area | Ferrostar 0.59.0 | SauriMart now |
|---|---|---|
| Snapped course | `CourseFiltering::SnapToRoute`: the location is snapped to the current step, and its course becomes the bearing from the closest segment's start to the next point. | Progress carries `snappedPoint` and `routeBearing`. On route, the view draws the rider marker at the snapped point and turns the camera to the route bearing. Off route, it uses the raw fix and GPS heading. Zero-length segments look ahead to the next distinct point. |
| Waypoint advance | `WaypointWithinRange(100 m)` (demo): only the next waypoint is checked, the final one is never removed, and recalculation requests the remaining waypoints. | Same 100 m rule. Passed stops are reported once as `reachedWaypoint` and spoken ("Approaching Drop-off 1 of 2"). `MultiStopRoutingProvider.routeRemaining` sends their keys, and the service re-resolves the rest from the database. |
| Multi-stop routes | The client sends waypoints to Valhalla. | The service resolves stops: `POST /rider/nav/v1/batch-route` covers the shared pickup while any order awaits collection, then open drop-offs in `batch_sequence` order. Each stop is a Valhalla break location, so it ends a leg. Alternates are off, as Valhalla only computes them between two locations. |
| Annotations | The Valhalla request asks for `shape_attributes.speed`, `speed_limit`, `time` and `length`. Each leg's OSRM `annotation` is sliced per step (point count − 1 entries each); the zero-length final step gets none. | Same request filter and slicing in `NavService`. Only `maxspeed` is passed on, as runs of equal value per step (`speedLimits`). The app expands them per geometry segment and reads the limit under the snapped point. |
| Unknown and unlimited | `MaxSpeed` has `noLimit` and `unknown` variants. | Unknown entries are omitted. "No limit" runs are sent but show no badge. |

Checked against Valhalla 3.5.1 source (tag 3.5.1, commit d377c8ac, the version `infra/valhalla` pins as `ghcr.io/valhalla/valhalla:3.5.1`). No Valhalla source is vendored in delivery-service, so the upstream repository was read:

- **Attribute name:** `src/baldr/attributes_controller.cc` defines `shape_attributes.speed_limit` and leaves it off by default.
- **Filter semantics:** `/route` builds its controller non-strictly (`src/thor/route_action.cc`), so `"action": "include"` only adds the listed attributes. Street names and other defaults are untouched. Only `trace_attributes` is strict.
- **Alignment:** `src/thor/triplegbuilder.cc` (`SetShapeAttributes`) adds one speed limit per shape segment from the edge's `speed_limit`. Traffic cuts are inserted into the shape itself, so values stay aligned with segments.
- **Output:** `src/tyr/route_serializer_osrm.cc` writes `leg.annotation.maxspeed` entries as `{none: true}` (unlimited), `{unit: "km/h", speed}` or `{unknown: true}`. Units are always km/h.
- **Display fields:** the serializer also adds per-step `speedLimitSign` and `speedLimitUnit`. Ghana is not in its exception table, so it gets the defaults: Vienna sign and km/h. That matches the round red-ring badge.

Coverage depends on the city. Ferrostar's own Valhalla fixture has 1 annotated segment in 139. OpenStreetMap maxspeed counts by drivable way, from the Overpass API on 2 December 2026:

| City | All drivable roads | Major roads |
|---|---|---|
| Accra | 18% | 59% |
| Lagos | 0.2% | 4% |

## Waypoint mode along advancing step

`SauriMartNavigator(waypointMode: WaypointAlongAdvancingStep(meters))` ports Ferrostar's `WaypointAdvanceMode::WaypointAlongAdvancingStep` (`waypoint_advance.rs`). `WaypointWithinRange(100)` remains the default.

| Detail | Ferrostar 0.59.0 | SauriMart |
|---|---|---|
| Trigger | Only on a step-advance event, never on a plain location update. | Only when the tracker enters a step. |
| Which step | The step being entered: `advance_step` returns `remaining_steps[1]`, and that is what the check receives. | Same. |
| Which stops | Every remaining stop within range of that step's line, not only the next one. | Same. |
| Destination | Never removed. | Same. |
| Skipping forward | A speed run fires one event per step passed. | A jump over several steps records every step it passes, so stops along all of them are checked. |
| Events | Remaining waypoints change silently. | `reachedWaypoints` lists every stop passed on that update; the view announces them all. |

What this means in practice, pinned by tests in `test/navigation_multistop_test.dart`:

- **Passed early:** the step leading into a stop ends at that stop, so the stop counts as passed when the rider enters its final approach step, not on arrival. On the test route, drop-off 1 is passed 450 m before it is reached.
- **Reroutes skip it:** if the rider strays on that final approach, the reroute leaves that stop out.
- **Later stops dropped early:** a later stop beside an earlier step's line is dropped before it is visited.
- **Gaps are survived:** it recovers from GPS gaps and shortcuts, where the within-range mode would keep a stop the rider never came near.

Neither mode changes which deliveries get completed; passed stops only affect reroute requests. Within range stays the default for delivery batches.

## Not ported

- **Recording format:** Ferrostar's.
- **Route caching.**
- **Other annotations:** typical speed, per-segment time.

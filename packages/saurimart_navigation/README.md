# SauriMart Navigation foundation

This package currently provides a provider-independent, single-leg session
state machine. A host supplies a `NavigationRoutingProvider` and location fixes;
route requests reject estimates marked non-navigable, and late responses cannot
restart a stopped session. Three accurate off-route samples request a reroute.
Arrival is an event only and never changes delivery status.

This is an experimental foundation, not a rider-ready navigation SDK. Its
distance and arrival thresholds have not been validated on the road. It does
not yet provide a Valhalla provider, maps, maneuver progression, voice,
background operation, offline routing, or Rider app integration. Do not enable
it for production guidance until those components and device validation exist.

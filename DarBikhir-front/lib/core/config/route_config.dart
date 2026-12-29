/// Which server computes the routes. Any OSRM server works, including one of our own:
/// `--dart-define=ROUTE_URL=https://routes.example.org/{mode}/route/v1/driving`
class RouteConfig {
  RouteConfig._();

  /// `{mode}` becomes `car` or `foot`.
  static const url = String.fromEnvironment(
    'ROUTE_URL',
    defaultValue:
        'https://routing.openstreetmap.de/routed-{mode}/route/v1/driving',
  );

  /// Shown with each route: it is a condition of the provider.
  static const attribution = String.fromEnvironment(
    'ROUTE_ATTRIBUTION',
    defaultValue: 'OSRM · FOSSGIS',
  );
}

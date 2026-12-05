import 'package:flutter/material.dart';

/// Shared with [MaterialApp.navigatorObservers] and [ThemeSelectScreen] ([RouteAware]).
final RouteObserver<PageRoute<dynamic>> appRouteObserver =
    RouteObserver<PageRoute<dynamic>>();

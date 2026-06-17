import 'package:flutter/material.dart';

/// Shared [RouteObserver] for [RouteAware] screens (e.g. wallet refetch on pop).
final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();

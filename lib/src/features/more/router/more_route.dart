import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:meta/meta.dart';
import 'package:yx_navigation/yx_navigation.dart';

enum ProjectPage {
  support('Поддержать проект'),
  apps('Другие приложения'),
  rules('Правила общения');

  final String title;
  const ProjectPage(this.title);
}

/// {@template more_route}
/// Route configuration for more screens.
///
/// Provides route definitions and utilities for navigating to more screens.
/// {@endtemplate}
@immutable
class MoreRoute {
  /// More tab screen ID
  final YxRoute moreTab;

  /// More screen ID
  YxRoute get more => const YxRoute(id: 'more');

  YxRoute project(ProjectPage page) => YxRoute(id: 'project-${page.name}');
  YxRoute get together => const YxRoute(id: 'together');
  YxRoute get queue => const YxRoute(id: 'queue');
  YxRoute get accountSettings => const YxRoute(id: 'account-settings');
  YxRoute get history => const YxRoute(id: 'history');
  YxRoute get profile => const YxRoute(id: 'profile');
  YxRoute library(LibrarySection section) =>
      YxRoute(id: 'library-${section.name}');

  /// {@macro more_route}
  const MoreRoute({required this.moreTab});
}

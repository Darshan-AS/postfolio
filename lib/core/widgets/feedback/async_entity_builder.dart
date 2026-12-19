import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/core/widgets/feedback/error_state_view.dart';
import 'package:postfolio/core/widgets/layout/app_bar_title.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:skeletonizer/skeletonizer.dart';

class AsyncEntityBuilder<T> extends StatelessWidget {
  final AsyncValue<List<T>> state;
  final String? entityId;
  final String Function(T) idSelector;
  final Widget Function(T? entity) builder;
  final String notFoundMessage;
  final VoidCallback onRetry;
  final T? dummyEntity;
  final bool wrapWithScaffold;

  const AsyncEntityBuilder({
    super.key,
    required this.state,
    required this.entityId,
    required this.idSelector,
    required this.builder,
    required this.notFoundMessage,
    required this.onRetry,
    this.dummyEntity,
    this.wrapWithScaffold = true,
  });

  @override
  Widget build(BuildContext context) {
    if (entityId == null) {
      return builder(null);
    }

    return switch (state) {
      AsyncData(:final value) => _buildDataState(context, value),
      AsyncLoading(:final value?) => _buildDataState(context, value),
      AsyncError(:final error) => _buildErrorState(context, error.toString()),
      AsyncLoading() => _buildLoadingState(context),
    };
  }

  Widget _buildDataState(BuildContext context, List<T> entities) {
    final entity = entities.where((e) => idSelector(e) == entityId).firstOrNull;
    if (entity == null) {
      final errorView = ErrorStateView(message: notFoundMessage);
      return wrapWithScaffold
          ? Scaffold(
              appBar: AppBar(title: AppBarTitle(t.common.error)),
              body: errorView,
            )
          : errorView;
    }
    return builder(entity);
  }

  Widget _buildLoadingState(BuildContext context) {
    if (dummyEntity != null) {
      return Skeletonizer(enabled: true, child: builder(dummyEntity));
    }
    const loadingView = Center(child: AppLoadingIndicator());
    return wrapWithScaffold
        ? Scaffold(
            appBar: AppBar(title: AppBarTitle(t.common.loading)),
            body: loadingView,
          )
        : loadingView;
  }

  Widget _buildErrorState(BuildContext context, String error) {
    final errorView = ErrorStateView(message: error, onRetry: onRetry);
    return wrapWithScaffold
        ? Scaffold(
            appBar: AppBar(title: AppBarTitle(t.common.error)),
            body: errorView,
          )
        : errorView;
  }
}

class AsyncSingleEntityBuilder<T> extends StatelessWidget {
  final AsyncValue<T> state;
  final Widget Function(T entity) builder;
  final String notFoundMessage;
  final VoidCallback onRetry;
  final T? dummyEntity;
  final bool wrapWithScaffold;

  /// What is already known of the entity while [state] loads: the record its row in a
  /// list was built from.
  ///
  /// The screen is built from it straight away, with nothing drawn over it. [builder]
  /// marks what the seed cannot vouch for as loading (`EntityDetailScaffold.bodyLoading`).
  /// When the full record arrives the screen is rebuilt in place, so what is on its way to
  /// the head of the screen lands on the widget it set out for.
  final T? seed;

  const AsyncSingleEntityBuilder({
    super.key,
    required this.state,
    required this.builder,
    required this.notFoundMessage,
    required this.onRetry,
    this.dummyEntity,
    this.wrapWithScaffold = true,
    this.seed,
  });

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      AsyncData(:final value) => builder(value),
      AsyncLoading(:final value?) => builder(value),
      AsyncError(:final error) => _buildErrorState(context, error.toString()),
      AsyncLoading() => _buildLoadingState(context),
    };
  }

  Widget _buildLoadingState(BuildContext context) {
    final seed = this.seed;
    if (seed != null) return builder(seed);
    if (dummyEntity != null) {
      return Skeletonizer(enabled: true, child: builder(dummyEntity as T));
    }
    const loadingView = Center(child: AppLoadingIndicator());
    return wrapWithScaffold
        ? Scaffold(
            appBar: AppBar(title: AppBarTitle(t.common.loading)),
            body: loadingView,
          )
        : loadingView;
  }

  Widget _buildErrorState(BuildContext context, String error) {
    final errorView = ErrorStateView(message: error, onRetry: onRetry);
    return wrapWithScaffold
        ? Scaffold(
            appBar: AppBar(title: AppBarTitle(t.common.error)),
            body: errorView,
          )
        : errorView;
  }
}

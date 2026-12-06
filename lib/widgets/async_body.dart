import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/exceptions.dart';
import '../core/failure.dart';
import 'error_view.dart';
import 'loading_view.dart';

/// A friendly message for anything an [AsyncValue] can hold as an error.
String describeError(Object error) {
  if (error is Failure) return error.message;
  if (error is ApiException) return error.message;
  return 'Something went wrong. Please try again.';
}

/// Centred empty state used when a request succeeded but found nothing.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
  });

  final String title;
  final String? message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One place for the loading / error / empty / data states every Phase 2
/// screen needs, so none of them re-implements (or forgets) a state.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.value,
    required this.builder,
    this.onRetry,
    this.loadingMessage,
    this.isEmpty,
    this.emptyTitle = 'Nothing found',
    this.emptyMessage,
    this.emptyIcon = Icons.inbox_outlined,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;
  final String? loadingMessage;

  /// When set and true for the loaded data, the empty state is shown.
  final bool Function(T data)? isEmpty;
  final String emptyTitle;
  final String? emptyMessage;
  final IconData emptyIcon;

  @override
  Widget build(BuildContext context) {
    return value.when(
      loading: () => LoadingView(message: loadingMessage),
      error: (error, _) => ErrorView(
        message: describeError(error),
        onRetry: onRetry,
      ),
      data: (data) {
        final empty = isEmpty;
        if (empty != null && empty(data)) {
          return EmptyView(
            title: emptyTitle,
            message: emptyMessage,
            icon: emptyIcon,
          );
        }
        return builder(data);
      },
    );
  }
}

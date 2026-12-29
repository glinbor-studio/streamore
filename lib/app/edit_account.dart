import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/presentation/login_screen.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';

/// Opens the form that changes the details of [session], for when the
/// provider moves to another address or gives a new password.
///
/// Nothing local is deleted: progress, watched marks, library, favorites
/// and downloads do not depend on the address. What is stored under a key
/// made from it moves to the new one.
Future<void> openEditAccount(BuildContext context, AuthSession session) {
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final oldKey = container.read(hiddenLiveCategoriesAccountKeyProvider);
  return navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => LoginScreen(
        editing: session,
        onEdited: () async {
          await _moveAccountData(container, oldKey);
          navigator.pop();
          messenger.showSnackBar(
            const SnackBar(content: Text('Cuenta actualizada.')),
          );
        },
      ),
    ),
  );
}

Future<void> _moveAccountData(ProviderContainer container, String from) async {
  final to = container.read(hiddenLiveCategoriesAccountKeyProvider);
  if (to == from) return;
  try {
    final hidden = container.read(hiddenLiveCategoriesRepositoryProvider);
    final ids = await hidden.load(from);
    if (!ids.isEmpty) {
      await hidden.save(to, ids);
      await hidden.save(from, const HiddenLiveCategories());
      container.invalidate(hiddenLiveCategoriesProvider);
    }
  } on Object {
    // Best effort: the account already works with its new details.
  }
  try {
    await container.read(programmeRemindersProvider.notifier).adopt(from);
  } on Object {
    // Best effort, as above.
  }
  unawaited(
    container
        .read(catalogSnapshotsProvider)
        .remove(from)
        .onError<Object>((_, _) {}),
  );
}

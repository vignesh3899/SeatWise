import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/live_journey.dart';
import 'feature_providers.dart';
import 'providers.dart';

/// Trusted contacts for journey sharing (device-local).
class TrustedContactsController extends Notifier<List<TrustedContact>> {
  @override
  List<TrustedContact> build() {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const [];
    return ref.read(trustedContactsRepositoryProvider).load(user.uid);
  }

  /// Adds a contact. Returns an error message, or null on success.
  Future<String?> add(String name, String phone) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return 'Not signed in.';

    final cleanName = name.trim();
    if (cleanName.isEmpty) return 'Enter a name.';
    final phoneError = TrustedContact.validatePhone(phone);
    if (phoneError != null) return phoneError;
    if (state.length >= AppConstants.maxTrustedContacts) {
      return 'You can add up to ${AppConstants.maxTrustedContacts} contacts.';
    }

    final contact = TrustedContact(
      name: cleanName,
      phone: TrustedContact.normalizePhone(phone),
    );
    if (state.contains(contact)) return 'That contact is already saved.';

    state = [...state, contact];
    await ref.read(trustedContactsRepositoryProvider).save(user.uid, state);
    return null;
  }

  Future<void> remove(TrustedContact contact) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    state = [
      for (final c in state)
        if (c != contact) c,
    ];
    await ref.read(trustedContactsRepositoryProvider).save(user.uid, state);
  }
}

final trustedContactsControllerProvider =
    NotifierProvider<TrustedContactsController, List<TrustedContact>>(
  TrustedContactsController.new,
);

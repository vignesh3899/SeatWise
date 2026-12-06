import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../providers/trusted_contacts_controller.dart';
import '../../widgets/async_body.dart';
import '../../widgets/info_banner.dart';

/// People who can receive a journey progress message. Stored only on this
/// phone; SeatWise never uploads contact details.
class TrustedContactsScreen extends ConsumerStatefulWidget {
  const TrustedContactsScreen({super.key});

  @override
  ConsumerState<TrustedContactsScreen> createState() =>
      _TrustedContactsScreenState();
}

class _TrustedContactsScreenState extends ConsumerState<TrustedContactsScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final error = await ref
        .read(trustedContactsControllerProvider.notifier)
        .add(_name.text, _phone.text);
    if (!mounted) return;
    setState(() => _error = error);
    if (error == null) {
      _name.clear();
      _phone.clear();
      FocusScope.of(context).unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(trustedContactsControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Trusted contacts')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const InfoBanner(
            icon: Icons.lock_outline,
            message:
                'Saved only on this phone. When you choose to share, your SMS app opens '
                'with a progress message; you press send. SeatWise does not upload '
                'your contacts or run a live-tracking link.',
          ),
          const SizedBox(height: 16),
          if (contacts.isEmpty)
            const EmptyView(
              title: 'No trusted contacts yet',
              message: 'Add someone below to share journey updates with.',
              icon: Icons.group_add_outlined,
            )
          else
            for (final c in contacts)
              Card(
                child: ListTile(
                  leading:
                      const CircleAvatar(child: Icon(Icons.person_outline)),
                  title: Text(c.name),
                  subtitle: Text(c.phone),
                  trailing: IconButton(
                    tooltip: 'Remove ${c.name}',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => ref
                        .read(trustedContactsControllerProvider.notifier)
                        .remove(c),
                  ),
                ),
              ),
          const SizedBox(height: 16),
          if (contacts.length < AppConstants.maxTrustedContacts) ...[
            Text('Add a contact', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Phone number',
                border: const OutlineInputBorder(),
                errorText: _error,
              ),
              onSubmitted: (_) => _add(),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('Add contact'),
            ),
          ] else
            Text(
              'You have reached the limit of ${AppConstants.maxTrustedContacts} contacts.',
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

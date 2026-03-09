import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../main.dart';
import 'backup_screen.dart';
import 'security_screen.dart';
import 'settings_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('More'),
        actions: [
          IconButton(
            icon: Icon(
              ref.watch(themeModeProvider) == ThemeMode.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            onPressed: () {
              ref.read(themeModeProvider.notifier).toggleTheme();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSection(
            context,
            title: 'Finance',
            children: [
              _buildListTile(
                context,
                icon: Icons.account_balance_wallet,
                title: 'Accounts',
                subtitle: 'Manage your accounts',
              ),
              _buildListTile(
                context,
                icon: Icons.request_quote,
                title: 'Loans',
                subtitle: 'Track loans and EMI',
              ),
              _buildListTile(
                context,
                icon: Icons.trending_up,
                title: 'Investments',
                subtitle: 'Track investments',
              ),
              _buildListTile(
                context,
                icon: Icons.health_and_safety,
                title: 'Insurance',
                subtitle: 'Manage insurance policies',
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSection(
            context,
            title: 'Tools',
            children: [
              _buildListTile(
                context,
                icon: Icons.notifications,
                title: 'Reminders',
                subtitle: 'Set payment reminders',
              ),
              _buildListTile(
                context,
                icon: Icons.calculate,
                title: 'Calculators',
                subtitle: 'Financial calculators',
              ),
              _buildListTile(
                context,
                icon: Icons.currency_exchange,
                title: 'Currency',
                subtitle: 'Currency converter',
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSection(
            context,
            title: 'Data',
            children: [
              _buildListTile(
                context,
                icon: Icons.backup,
                title: 'Backup & Export',
                subtitle: 'Backup and export data',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const BackupScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSection(
            context,
            title: 'Security',
            children: [
              _buildListTile(
                context,
                icon: Icons.security,
                title: 'Security',
                subtitle: 'App lock and security',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const SecurityScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSection(
            context,
            title: 'About',
            children: [
              _buildListTile(
                context,
                icon: Icons.settings,
                title: 'Settings',
                subtitle: 'App preferences',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const SettingsScreen(),
                    ),
                  );
                },
              ),
              _buildListTile(
                context,
                icon: Icons.info,
                title: 'About',
                subtitle: 'App information',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        Card(
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }

  Widget _buildListTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: Icon(
          icon,
          color: Theme.of(context).colorScheme.primary,
          size: 20,
        ),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap ?? () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$title - Coming soon'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
    );
  }
}

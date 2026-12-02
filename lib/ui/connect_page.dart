import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import 'widgets.dart';
import 'package:stollmly_base/stollmly_base.dart';

/// Connection and host management page.
class ConnectPage extends StatelessWidget {
  const ConnectPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final state = AppScope.of(context);

    return SoulBackdrop(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Connect'),
          backgroundColor: Colors.transparent,
          foregroundColor: soulColor(p.text),
          elevation: 0,
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildConnectionStatus(context, state),
              const SizedBox(height: 24),
              _buildScanButton(context, state),
              const SizedBox(height: 24),
              Expanded(
                child: _buildHostsList(context, state),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnectionStatus(BuildContext context, AppState state) {
    final p = soulPalette(context);
    final host = state.activeConnection?.host;
    final connected = host != null;

    return GlassPanel(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: soulColor(p.card),
          borderRadius: BorderRadius.circular(p.radiusMd),
          border: Border.all(
            color: connected
                ? soulColor(p.primary).withValues(alpha: 0.4)
                : soulColor(p.text).withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          children: [
            Icon(
              connected ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
              color: connected ? soulColor(p.secondary) : soulColor(p.text).withValues(alpha: 0.5),
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    connected ? '接続中' : '未接続',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: soulColor(p.text),
                    ),
                  ),
                  if (connected)
                    Text(
                      host.name.isNotEmpty ? host.name : host.address,
                      style: TextStyle(
                        fontSize: 12,
                        color: soulColor(p.text).withValues(alpha: 0.7),
                      ),
                    ),
                ],
              ),
            ),
            if (connected)
              FilledButton(
                onPressed: () => state.disconnect(),
                style: FilledButton.styleFrom(
                  backgroundColor: soulColor(p.secondary),
                ),
                child: const Text('切断'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildScanButton(BuildContext context, AppState state) {
    final p = soulPalette(context);

    return FilledButton.icon(
      onPressed: () async {
        await state.discoverHosts();
      },
      icon: const Icon(Icons.radar),
      label: const Text('スキャン'),
      style: FilledButton.styleFrom(
        backgroundColor: soulColor(p.primary),
      ),
    );
  }

  Widget _buildHostsList(BuildContext context, AppState state) {
    final p = soulPalette(context);
    final hosts = state.availableHosts;

    if (hosts.isEmpty) {
      return SoulEmptyState(
        icon: Icons.dns_outlined,
        title: 'ホストが見つかりません',
        message: '「スキャン」を押してネットワーク上のホストを検索してください。',
      );
    }

    return ListView.builder(
      itemCount: hosts.length,
      itemBuilder: (ctx, idx) {
        final host = hosts[idx];
        final connected = state.activeConnection?.host?.address == host.address;

        return GlassPanel(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: soulColor(p.card),
              borderRadius: BorderRadius.circular(p.radiusMd),
              border: Border.all(
                color: connected
                    ? soulColor(p.primary).withValues(alpha: 0.5)
                    : soulColor(p.text).withValues(alpha: 0.1),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.computer,
                  color: connected ? soulColor(p.primary) : soulColor(p.text).withValues(alpha: 0.6),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        host.name.isNotEmpty ? host.name : host.address,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: soulColor(p.text),
                        ),
                      ),
                      Text(
                        host.address,
                        style: TextStyle(
                          fontSize: 12,
                          color: soulColor(p.text).withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                if (connected)
                  FilledButton(
                    onPressed: () => state.disconnect(),
                    child: const Text('切断'),
                  )
                else
                  FilledButton(
                    onPressed: () async {
                      try {
                        await state.connect(host);
                      } catch (e) {
                        showError(context, e);
                      }
                    },
                    child: const Text('接続'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

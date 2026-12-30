import 'muster_models.dart';

enum AppNotificationType {
  lowStock,
  feedIssued,
  payment,
  settlement,
  restock,
}

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    this.amountText = '',
    this.badgeText = '',
    this.isUnread = false,
    this.settlementRecord,
  });

  final String id;
  final AppNotificationType type;
  final String title;
  final String subtitle;
  final DateTime timestamp;
  final String amountText;
  final String badgeText;
  final bool isUnread;
  final MusterSettlementRecord? settlementRecord;
}

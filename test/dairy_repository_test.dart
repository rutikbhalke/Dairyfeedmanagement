import 'package:dairy_feed_saas/localization/app_strings.dart';
import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/pdf_report_service.dart';
import 'package:dairy_feed_saas/services/share_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'test_seed_data.dart';

void main() {
  late InMemoryDairyRepository repository;

  setUp(() {
    repository = InMemoryDairyRepository(
      initialSnapshot: MockSeedData.createInitialSnapshot(),
      clockProvider: () => MockSeedData.referenceToday,
    );
  });

  test('default InMemoryDairyRepository starts completely empty', () {
    final emptyRepo = InMemoryDairyRepository();
    expect(emptyRepo.snapshot.tenants, isEmpty);
    expect(emptyRepo.snapshot.managers, isEmpty);
    expect(emptyRepo.snapshot.feedItems, isEmpty);
    expect(emptyRepo.snapshot.farmers, isEmpty);
    expect(emptyRepo.snapshot.musterCycles, isEmpty);
    expect(emptyRepo.snapshot.feedIssues, isEmpty);
    expect(emptyRepo.snapshot.payments, isEmpty);
  });

  test('multi-tenant isolation keeps feed stocks and rates independent', () {
    final snap = repository.snapshot;
    final sahyadriFeeds = snap.feedItems
        .where((f) => f.tenantId == MockSeedData.sahyadriId)
        .toList();
    final godavariFeeds = snap.feedItems
        .where((f) => f.tenantId == MockSeedData.godavariId)
        .toList();

    expect(sahyadriFeeds, isNotEmpty);
    expect(godavariFeeds, isNotEmpty);
    expect(
      sahyadriFeeds.any((f) => f.tenantId == MockSeedData.godavariId),
      isFalse,
    );
    expect(sahyadriFeeds.first.unitPrice, isNot(godavariFeeds.first.unitPrice));
  });

  test('issuing feed deducts stock and updates 15-day muster balance', () {
    final initialStock = repository.snapshot.feedItems
        .firstWhere((f) => f.id == 'feed_s_1')
        .stockQty;
    final beforeSummary = repository
        .computeFarmerMusterSummaries(MockSeedData.sahyadriId, 'mus_s_dec1')
        .firstWhere((s) => s.farmer.id == 'frm_s_1');

    repository.issueFeed(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: 'mus_s_dec1',
      farmerId: 'frm_s_1',
      feedItemId: 'feed_s_1',
      quantity: 2,
      issuedDate: MockSeedData.referenceToday,
      notes: 'Evening delivery',
    );

    final afterStock = repository.snapshot.feedItems
        .firstWhere((f) => f.id == 'feed_s_1')
        .stockQty;
    expect(afterStock, closeTo(initialStock - 2, 0.001));

    final afterSummary = repository
        .computeFarmerMusterSummaries(MockSeedData.sahyadriId, 'mus_s_dec1')
        .firstWhere((s) => s.farmer.id == 'frm_s_1');

    const addedCost = 2 * 1480.0;
    expect(
      afterSummary.feedTakenAmount,
      closeTo(beforeSummary.feedTakenAmount + addedCost, 0.01),
    );
    expect(
      afterSummary.netPendingBalance,
      closeTo(beforeSummary.netPendingBalance + addedCost, 0.01),
    );
  });

  test('issuing more than available stock throws StateError', () {
    expect(
      () => repository.issueFeed(
        tenantId: MockSeedData.sahyadriId,
        musterCycleId: 'mus_s_dec1',
        farmerId: 'frm_s_1',
        feedItemId: 'feed_s_3', // 18 kg available
        quantity: 50,
        issuedDate: MockSeedData.referenceToday,
      ),
      throwsStateError,
    );
  });

  test('15-day muster carry-forward flows accurately across cycles', () {
    final nov1 = repository
        .computeFarmerMusterSummaries(MockSeedData.sahyadriId, 'mus_s_nov1')
        .firstWhere((s) => s.farmer.id == 'frm_s_1');
    expect(nov1.openingCarryForward, closeTo(0, 0.01));
    expect(nov1.netPendingBalance, closeTo(920, 0.01));

    final nov2 = repository
        .computeFarmerMusterSummaries(MockSeedData.sahyadriId, 'mus_s_nov2')
        .firstWhere((s) => s.farmer.id == 'frm_s_1');
    expect(nov2.openingCarryForward, closeTo(920, 0.01));
    expect(nov2.netPendingBalance, closeTo(1970, 0.01));

    final dec1 = repository
        .computeFarmerMusterSummaries(MockSeedData.sahyadriId, 'mus_s_dec1')
        .firstWhere((s) => s.farmer.id == 'frm_s_1');
    expect(dec1.openingCarryForward, closeTo(1970, 0.01));
    expect(dec1.netPendingBalance, closeTo(3910, 0.01));
  });

  test('settling 15-day cycle creates next half-month cycle and carries forward',
      () {
    final nextCycle = repository.settleAndStartNextMusterCycle(
      tenantId: MockSeedData.sahyadriId,
      currentCycleId: 'mus_s_dec1',
    );
    expect(nextCycle.startDate, DateTime(2026, 12, 16));
    expect(nextCycle.endDate, DateTime(2026, 12, 31));
    expect(nextCycle.half, MusterHalf.secondHalf);
    expect(nextCycle.status, MusterStatus.active);

    final prevCycle = repository.snapshot.musterCycles
        .firstWhere((c) => c.id == 'mus_s_dec1');
    expect(prevCycle.status, MusterStatus.settled);

    final dec2 = repository
        .computeFarmerMusterSummaries(MockSeedData.sahyadriId, nextCycle.id)
        .firstWhere((s) => s.farmer.id == 'frm_s_1');
    expect(dec2.openingCarryForward, closeTo(3910, 0.01));
  });

  test('recording payment reduces net pending balance', () {
    repository.recordPayment(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: 'mus_s_dec1',
      farmerId: 'frm_s_1',
      amount: 1000,
      paymentDate: MockSeedData.referenceToday,
      mode: PaymentMode.cash,
    );
    final dec1 = repository
        .computeFarmerMusterSummaries(MockSeedData.sahyadriId, 'mus_s_dec1')
        .firstWhere((s) => s.farmer.id == 'frm_s_1');
    expect(dec1.netPendingBalance, closeTo(2910, 0.01));
  });

  test('license expiry simulation and valid key activation extends by 1 year',
      () {
    repository.setLicenseExpiredSimulation(
      MockSeedData.sahyadriId,
      expired: true,
    );
    final expired = repository.snapshot.tenants
        .firstWhere((t) => t.id == MockSeedData.sahyadriId);
    expect(expired.license.status, LicenseStatus.expired);
    expect(expired.license.isExpired, isTrue);

    final emptyResult =
        repository.activateLicense(MockSeedData.sahyadriId, '');
    expect(emptyResult, isA<LicenseActivationFailure>());
    expect(
      (emptyResult as LicenseActivationFailure).error,
      LicenseKeyError.empty,
    );

    final badResult =
        repository.activateLicense(MockSeedData.sahyadriId, 'bad');
    expect(badResult, isA<LicenseActivationFailure>());
    expect(
      (badResult as LicenseActivationFailure).error,
      LicenseKeyError.invalidFormat,
    );

    final okResult = repository.activateLicense(
      MockSeedData.sahyadriId,
      'DAIRY-2027-PRO',
    );
    expect(okResult, isA<LicenseActivationSuccess>());

    final renewed = repository.snapshot.tenants
        .firstWhere((t) => t.id == MockSeedData.sahyadriId);
    expect(renewed.license.status, LicenseStatus.active);
    expect(renewed.license.issueDate, MockSeedData.referenceToday);
    expect(
      renewed.license.expiryDate,
      DateTime(
        MockSeedData.referenceToday.year + 1,
        MockSeedData.referenceToday.month,
        MockSeedData.referenceToday.day,
      ),
    );
  });

  test('super admin can create clean dairy tenant with empty stock and 1 cycle',
      () {
    final created = repository.createTenant(
      name: 'Koyna Valley Dairy',
      marathiName: 'कोयना व्हॅली डेअरी',
      location: 'Karad, Satara',
      phone: '+91 98111 22334',
      initialManagerName: 'Amol Kadam',
      initialManagerPhone: '+91 98111 22335',
    );
    final snap = repository.snapshot;
    expect(snap.tenants.any((t) => t.id == created.id), isTrue);
    expect(
      snap.managers
          .any((m) => m.tenantId == created.id && m.fullName == 'Amol Kadam'),
      isTrue,
    );
    expect(snap.feedItems.where((f) => f.tenantId == created.id).length, 0);
    expect(snap.musterCycles.where((c) => c.tenantId == created.id).length, 1);
  });

  test('manager settings switch to 10-day mode (3 musters/month) & handle 28/29/30/31 ends',
      () {
    repository.updateTenantSettings(
      tenantId: MockSeedData.sahyadriId,
      dairyNameEn: 'Sahyadri Krishi Dairy',
      dairyNameMr: 'सह्याद्री कृषी डेअरी',
      location: 'Indapur, Pune',
      ownerOrManagerName: 'Sanjay Patil',
      contactNo: '9876543210',
      musterFrequency: MusterFrequency.days10,
      activeManagerId: 'mgr_1',
    );

    final updatedTenant = repository.snapshot.tenants
        .firstWhere((t) => t.id == MockSeedData.sahyadriId);
    expect(updatedTenant.name, 'Sahyadri Krishi Dairy');
    expect(updatedTenant.marathiName, 'सह्याद्री कृषी डेअरी');
    expect(updatedTenant.location, 'Indapur, Pune');
    expect(updatedTenant.ownerName, 'Sanjay Patil');
    expect(updatedTenant.phone, '9876543210');
    expect(updatedTenant.musterFrequency, MusterFrequency.days10);

    final dec1 = repository.snapshot.musterCycles
        .firstWhere((c) => c.id == 'mus_s_dec1');
    expect(dec1.startDate, DateTime(2026, 12, 1));
    expect(dec1.endDate, DateTime(2026, 12, 10));
    expect(dec1.half, MusterHalf.firstTen);

    final dec2 = repository.settleAndStartNextMusterCycle(
      tenantId: MockSeedData.sahyadriId,
      currentCycleId: dec1.id,
    );
    expect(dec2.startDate, DateTime(2026, 12, 11));
    expect(dec2.endDate, DateTime(2026, 12, 20));
    expect(dec2.half, MusterHalf.secondTen);

    final dec3 = repository.settleAndStartNextMusterCycle(
      tenantId: MockSeedData.sahyadriId,
      currentCycleId: dec2.id,
    );
    expect(dec3.startDate, DateTime(2026, 12, 21));
    expect(dec3.endDate, DateTime(2026, 12, 31));
    expect(dec3.half, MusterHalf.thirdTen);

    // Advance through Jan & Feb 2027 (28 days) to verify month-end handling
    var current = dec3;
    for (var i = 0; i < 6; i++) {
      current = repository.settleAndStartNextMusterCycle(
        tenantId: MockSeedData.sahyadriId,
        currentCycleId: current.id,
      );
    }
    expect(current.startDate, DateTime(2027, 2, 21));
    expect(current.endDate, DateTime(2027, 2, 28));
    expect(current.half, MusterHalf.thirdTen);
  });

  test('all models round-trip cleanly through toMap/fromMap for Firestore', () {
    final snap = repository.snapshot;

    for (final tenant in snap.tenants) {
      final restored = DairyTenant.fromMap(tenant.toMap());
      expect(restored.id, tenant.id);
      expect(restored.name, tenant.name);
      expect(restored.marathiName, tenant.marathiName);
      expect(restored.musterFrequency, tenant.musterFrequency);
      expect(restored.license.licenseKey, tenant.license.licenseKey);
      expect(restored.license.status, tenant.license.status);
    }
    for (final manager in snap.managers) {
      final restored = ManagerProfile.fromMap(manager.toMap());
      expect(restored.id, manager.id);
      expect(restored.fullName, manager.fullName);
      expect(restored.isActive, manager.isActive);
    }
    for (final feed in snap.feedItems) {
      final restored = FeedItem.fromMap(feed.toMap());
      expect(restored.id, feed.id);
      expect(restored.type, feed.type);
      expect(restored.unit, feed.unit);
      expect(restored.stockQty, feed.stockQty);
    }
    for (final farmer in snap.farmers) {
      final restored = FarmerAccount.fromMap(farmer.toMap());
      expect(restored.id, farmer.id);
      expect(restored.cattleGroupCode, farmer.cattleGroupCode);
      expect(farmer.toMap().containsKey('cattleCount'), isFalse);
    }
    for (final cycle in snap.musterCycles) {
      final restored = MusterCycle.fromMap(cycle.toMap());
      expect(restored.id, cycle.id);
      expect(restored.half, cycle.half);
      expect(restored.status, cycle.status);
    }
    for (final issue in snap.feedIssues) {
      final restored = FeedIssueEntry.fromMap(issue.toMap());
      expect(restored.id, issue.id);
      expect(restored.totalCost, issue.totalCost);
    }
    for (final restock in snap.restockEntries) {
      final restored = StockRestockEntry.fromMap(restock.toMap());
      expect(restored.id, restock.id);
      expect(restored.quantityAdded, restock.quantityAdded);
    }
    for (final payment in snap.payments) {
      final restored = PaymentRecord.fromMap(payment.toMap());
      expect(restored.id, payment.id);
      expect(restored.amount, payment.amount);
      expect(restored.mode, payment.mode);
    }
  });

  test('MusterCalendarHelper handles 28, 29 (leap year), 30, and 31 day months', () {
    // 30-day month: Nov 2026
    final nov15 =
        MusterCalendarHelper.buildMonthSchedule(2026, 11, MusterFrequency.days15);
    expect(nov15.map((s) => (s.start.day, s.end.day)).toList(), [(1, 15), (16, 30)]);
    final nov10 =
        MusterCalendarHelper.buildMonthSchedule(2026, 11, MusterFrequency.days10);
    expect(
      nov10.map((s) => (s.start.day, s.end.day)).toList(),
      [(1, 10), (11, 20), (21, 30)],
    );

    // 31-day month: Dec 2026
    final dec15 =
        MusterCalendarHelper.buildMonthSchedule(2026, 12, MusterFrequency.days15);
    expect(dec15.map((s) => (s.start.day, s.end.day)).toList(), [(1, 15), (16, 31)]);
    final dec10 =
        MusterCalendarHelper.buildMonthSchedule(2026, 12, MusterFrequency.days10);
    expect(
      dec10.map((s) => (s.start.day, s.end.day)).toList(),
      [(1, 10), (11, 20), (21, 31)],
    );

    // Non-leap Feb 2027 (28 days)
    final feb27_15 =
        MusterCalendarHelper.buildMonthSchedule(2027, 2, MusterFrequency.days15);
    expect(feb27_15.map((s) => (s.start.day, s.end.day)).toList(), [(1, 15), (16, 28)]);
    final feb27_10 =
        MusterCalendarHelper.buildMonthSchedule(2027, 2, MusterFrequency.days10);
    expect(
      feb27_10.map((s) => (s.start.day, s.end.day)).toList(),
      [(1, 10), (11, 20), (21, 28)],
    );

    // Leap-year Feb 2028 (29 days)
    expect(MusterCalendarHelper.isLeapYear(2028), isTrue);
    expect(MusterCalendarHelper.isLeapYear(2027), isFalse);
    final feb28_15 =
        MusterCalendarHelper.buildMonthSchedule(2028, 2, MusterFrequency.days15);
    expect(feb28_15.map((s) => (s.start.day, s.end.day)).toList(), [(1, 15), (16, 29)]);
    final feb28_10 =
        MusterCalendarHelper.buildMonthSchedule(2028, 2, MusterFrequency.days10);
    expect(
      feb28_10.map((s) => (s.start.day, s.end.day)).toList(),
      [(1, 10), (11, 20), (21, 29)],
    );
  });

  test('ShareService formats WhatsApp phones, member hishob, and period reports',
      () async {
    await initializeDateFormatting('en');
    expect(ShareService.normalizeWhatsAppPhone('9823011223'), '919823011223');
    expect(ShareService.normalizeWhatsAppPhone('+91 98220-44110'), '919822044110');
    expect(ShareService.normalizeWhatsAppPhone('09823011223'), '919823011223');

    final snap = repository.snapshot;
    final tenant = snap.tenants.first;
    final member = snap.farmers.first;
    final cycle = snap.musterCycles.firstWhere((c) => c.id == 'mus_s_dec1');
    final summary = repository
        .computeFarmerMusterSummaries(tenant.id, cycle.id)
        .firstWhere((s) => s.farmer.id == member.id);
    final memberIssues =
        snap.feedIssues.where((i) => i.farmerId == member.id).toList();
    final memberPayments =
        snap.payments.where((p) => p.farmerId == member.id).toList();

    final hishobText = ShareService.buildMemberHishobText(
      tenant: tenant,
      member: member,
      activeCycle: cycle,
      activeSummary: summary,
      allIssues: memberIssues,
      allPayments: memberPayments,
      language: AppLanguage.english,
      strings: StringsProvider.of(AppLanguage.english),
    );
    expect(hishobText, contains(member.name));
    expect(hishobText, contains(member.cattleGroupCode));
    expect(hishobText, contains(member.phone));

    final reportText = ShareService.buildPeriodReportText(
      tenant: tenant,
      report: PeriodReportData(
        periodType: ReportPeriodType.month,
        periodLabel: 'Dec 2026',
        totalOpeningBalance: 1970,
        totalFeedAmount: 2940,
        totalPaymentsAmount: 1000,
        totalPendingBalance: 3910,
        memberRows: [
          MemberReportRow(
            farmer: member,
            openingBalance: 1970,
            feedAmount: 2940,
            paymentsAmount: 1000,
            pendingBalance: 3910,
            issueEntries: memberIssues,
            paymentRecords: memberPayments,
          ),
        ],
      ),
      language: AppLanguage.english,
      strings: StringsProvider.of(AppLanguage.english),
    );
    expect(reportText, contains('Dec 2026'));
    expect(reportText, contains(member.name));
  });

  test('DairyLicense.isExpiringSoon detects active licenses within 30 days', () {
    final now = DateTime(2026, 12, 4);
    final expiringSoon = DairyLicense(
      tenantId: 't1',
      licenseKey: 'KEY-1',
      issueDate: DateTime(2025, 12, 20),
      expiryDate: DateTime(2026, 12, 20),
      status: LicenseStatus.active,
    );
    final farOut = expiringSoon.copyWith(expiryDate: DateTime(2027, 3, 15));
    final expired = expiringSoon.copyWith(status: LicenseStatus.expired);

    expect(expiringSoon.daysRemaining(now), 16);
    expect(expiringSoon.isExpiringSoon(now), isTrue);
    expect(farOut.isExpiringSoon(now), isFalse);
    expect(expired.isExpiringSoon(now), isFalse);
  });

  test('InMemoryAuthService password change invalidates old password', () async {
    final auth = InMemoryAuthService();

    final wrongOld = await auth.changeSuperAdminPassword(
      oldPassword: 'WrongPassword',
      newPassword: 'NewAdmin@123',
    );
    expect(wrongOld.error, LoginError.wrongOldPassword);

    final updated = await auth.changeSuperAdminPassword(
      oldPassword: AppAuthCredentials.adminPassword,
      newPassword: 'NewAdmin@123',
    );
    expect(updated.error, isNull);

    final oldLogin = await auth.signInSuperAdmin(
      email: AppAuthCredentials.adminEmail,
      password: AppAuthCredentials.adminPassword,
    );
    expect(oldLogin.error, LoginError.invalidCredentials);

    final newLogin = await auth.signInSuperAdmin(
      email: AppAuthCredentials.adminEmail,
      password: 'NewAdmin@123',
    );
    expect(newLogin.error, isNull);

    // Second admin account signs in independently with its own credentials
    final secondLogin = await auth.signInSuperAdmin(
      email: 'vaibhavpawase143@gmail.com',
      password: 'Vaibhav@2004',
    );
    expect(secondLogin.error, isNull);

    final wrongSecond = await auth.signInSuperAdmin(
      email: 'vaibhavpawase143@gmail.com',
      password: 'WrongPassword',
    );
    expect(wrongSecond.error, LoginError.invalidCredentials);

    // Third admin account signs in independently with its own credentials
    final thirdLogin = await auth.signInSuperAdmin(
      email: 'rutikbhalke20@gmail.com',
      password: 'Rutik@47',
    );
    expect(thirdLogin.error, isNull);

    final wrongThird = await auth.signInSuperAdmin(
      email: 'rutikbhalke20@gmail.com',
      password: 'WrongPassword',
    );
    expect(wrongThird.error, LoginError.invalidCredentials);
  });

  test('manager email/password creation, update, and round-trip work', () {
    final created = repository.createTenant(
      name: 'Narmada Dairy',
      marathiName: 'नर्मदा डेअरी',
      location: 'Satara',
      phone: '9876543210',
      initialManagerName: 'Ramesh Mane',
      initialManagerPhone: '9876543210',
      initialManagerEmail: 'ramesh@narmada.com',
      initialManagerPassword: 'Pass@123',
    );
    final mgr2 = repository.addManager(
      tenantId: created.id,
      fullName: 'Pooja Jadhav',
      phone: '9123456789',
      email: 'pooja@narmada.com',
      password: 'Pass@456',
    );

    expect(
      repository.snapshot.managers
          .any((m) => m.email == 'ramesh@narmada.com' && m.password == 'Pass@123'),
      isTrue,
    );

    repository.updateManager(
      managerId: mgr2.id,
      fullName: 'Pooja Patil',
      phone: '9123456780',
      email: 'pooja.patil@narmada.com',
      password: 'Pass@789',
    );
    final updated =
        repository.snapshot.managers.firstWhere((m) => m.id == mgr2.id);
    expect(updated.fullName, 'Pooja Patil');
    expect(updated.email, 'pooja.patil@narmada.com');
    expect(updated.password, 'Pass@789');

    final roundTripped = ManagerProfile.fromMap(updated.toMap());
    expect(roundTripped.email, 'pooja.patil@narmada.com');
    expect(roundTripped.password, 'Pass@789');
  });

  test('deleteTenant removes tenant and all associated records only', () {
    repository.deleteTenant(MockSeedData.sahyadriId);
    final snap = repository.snapshot;

    expect(snap.tenants.any((t) => t.id == MockSeedData.sahyadriId), isFalse);
    expect(
      snap.managers.any((m) => m.tenantId == MockSeedData.sahyadriId),
      isFalse,
    );
    expect(
      snap.feedItems.any((f) => f.tenantId == MockSeedData.sahyadriId),
      isFalse,
    );
    expect(
      snap.farmers.any((f) => f.tenantId == MockSeedData.sahyadriId),
      isFalse,
    );
    expect(
      snap.musterCycles.any((c) => c.tenantId == MockSeedData.sahyadriId),
      isFalse,
    );
    expect(
      snap.feedIssues.any((i) => i.tenantId == MockSeedData.sahyadriId),
      isFalse,
    );
    expect(
      snap.payments.any((p) => p.tenantId == MockSeedData.sahyadriId),
      isFalse,
    );

    // Other tenants remain completely intact
    expect(snap.tenants.any((t) => t.id == MockSeedData.godavariId), isTrue);
    expect(
      snap.managers.any((m) => m.tenantId == MockSeedData.godavariId),
      isTrue,
    );
  });

  test('FIFO stock lots sell remaining old stock at old rate before new rate',
      () {
    final feed = repository.addFeedItem(
      tenantId: MockSeedData.sahyadriId,
      type: FeedType.pellets,
      nameEn: 'Indranil Feed',
      nameMr: 'इंद्रनील फीड',
      unit: FeedUnit.bag50Kg,
      unitWeightKg: 50,
      unitPrice: 1700,
      initialStock: 100,
      lowStockThreshold: 10,
    );

    // 1. Sell 80 bags from initial 100 @ 1700 -> 20 remain @ 1700
    final firstSale = repository.issueFeed(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: 'mus_s_dec1',
      farmerId: 'frm_s_1',
      feedItemId: feed.id,
      quantity: 80,
      issuedDate: MockSeedData.referenceToday,
    );
    expect(firstSale.totalCost, 80 * 1700);

    // 2. Restock 50 bags at new rate 1800 -> old 20 stay @ 1700, new 50 @ 1800
    repository.restockFeed(
      tenantId: MockSeedData.sahyadriId,
      feedItemId: feed.id,
      quantityToAdd: 50,
      newUnitPrice: 1800,
    );
    var updatedFeed =
        repository.snapshot.feedItems.firstWhere((f) => f.id == feed.id);
    expect(updatedFeed.stockQty, 70);
    expect(updatedFeed.activeUnitPrice, 1700);
    expect(updatedFeed.effectiveStockLots.length, 2);
    expect(updatedFeed.stockValue, (20 * 1700) + (50 * 1800));

    // 3. Sell 10 bags -> still billed strictly at old rate 1700 (10 remain @ 1700)
    final oldRateSale = repository.issueFeed(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: 'mus_s_dec1',
      farmerId: 'frm_s_1',
      feedItemId: feed.id,
      quantity: 10,
      issuedDate: MockSeedData.referenceToday,
    );
    expect(oldRateSale.totalCost, 10 * 1700);
    expect(oldRateSale.rateBreakdown.length, 1);

    // 4. Sell 20 bags -> 10 from old lot (1700) + 10 from new lot (1800) = 35,000
    final splitSale = repository.issueFeed(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: 'mus_s_dec1',
      farmerId: 'frm_s_1',
      feedItemId: feed.id,
      quantity: 20,
      issuedDate: MockSeedData.referenceToday,
    );
    expect(splitSale.totalCost, (10 * 1700) + (10 * 1800));
    expect(splitSale.rateBreakdown.length, 2);
    expect(splitSale.rateBreakdown[0].quantity, 10);
    expect(splitSale.rateBreakdown[0].unitPrice, 1700);
    expect(splitSale.rateBreakdown[1].quantity, 10);
    expect(splitSale.rateBreakdown[1].unitPrice, 1800);

    // Old lot exhausted -> active selling rate now switches to 1800
    updatedFeed =
        repository.snapshot.feedItems.firstWhere((f) => f.id == feed.id);
    expect(updatedFeed.stockQty, 40);
    expect(updatedFeed.activeUnitPrice, 1800);
    expect(updatedFeed.effectiveStockLots.length, 1);

    // 5. Next sale uses 1800
    final newRateSale = repository.issueFeed(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: 'mus_s_dec1',
      farmerId: 'frm_s_1',
      feedItemId: feed.id,
      quantity: 5,
      issuedDate: MockSeedData.referenceToday,
    );
    expect(newRateSale.totalCost, 5 * 1800);

    // Verify Firestore toMap/fromMap preserves stockLots, unitWeightKg & rateBreakdown
    final roundFeed = FeedItem.fromMap(updatedFeed.toMap());
    expect(roundFeed.unitWeightKg, 50);
    expect(roundFeed.effectiveStockLots.first.unitPrice, 1800);
    final roundIssue = FeedIssueEntry.fromMap(splitSale.toMap());
    expect(roundIssue.unitWeightKg, 50);
    expect(roundIssue.rateBreakdown.length, 2);
    expect(roundIssue.rateBreakdown[0].unitPrice, 1700);
    expect(roundIssue.rateBreakdown[1].unitPrice, 1800);
  });

  test('member ID uniqueness, edit, and cascade delete work correctly', () {
    final m1 = repository.addFarmer(
      tenantId: MockSeedData.sahyadriId,
      name: 'Aditya Shinde',
      marathiName: 'आदित्य शिंदे',
      cattleGroupCode: 'M-12',
      phone: '9800000012',
    );
    expect(m1.cattleGroupCode, 'M-12');

    // Duplicate Member ID rejected (case-insensitive)
    expect(
      () => repository.addFarmer(
        tenantId: MockSeedData.sahyadriId,
        name: 'Duplicate User',
        marathiName: 'डुप्लिकेट',
        cattleGroupCode: 'm-12',
        phone: '9800000099',
      ),
      throwsArgumentError,
    );

    final m2 = repository.addFarmer(
      tenantId: MockSeedData.sahyadriId,
      name: 'Sagar More',
      marathiName: 'सागर मोरे',
      cattleGroupCode: 'M-13',
      phone: '9800000013',
    );

    // Edit fails if colliding with another member's ID
    expect(
      () => repository.updateFarmer(
        tenantId: MockSeedData.sahyadriId,
        farmerId: m2.id,
        name: 'Sagar More',
        marathiName: 'सागर मोरे',
        cattleGroupCode: 'M-12',
        phone: '9800000013',
      ),
      throwsArgumentError,
    );

    // Valid edit succeeds
    final edited = repository.updateFarmer(
      tenantId: MockSeedData.sahyadriId,
      farmerId: m2.id,
      name: 'Sagar Patil',
      marathiName: 'सागर पाटील',
      cattleGroupCode: 'M-14',
      phone: '9800000014',
    );
    expect(edited.name, 'Sagar Patil');
    expect(edited.cattleGroupCode, 'M-14');

    // Cascade delete removes member and their entries only
    final feed = repository.addFeedItem(
      tenantId: MockSeedData.sahyadriId,
      type: FeedType.pellets,
      nameEn: 'Test Feed',
      nameMr: 'टेस्ट फीड',
      unit: FeedUnit.bag50Kg,
      unitWeightKg: 50,
      unitPrice: 1500,
      initialStock: 20,
      lowStockThreshold: 5,
    );
    repository.issueFeed(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: 'mus_s_dec1',
      farmerId: m2.id,
      feedItemId: feed.id,
      quantity: 2,
      issuedDate: MockSeedData.referenceToday,
    );
    repository.recordPayment(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: 'mus_s_dec1',
      farmerId: m2.id,
      amount: 1000,
      paymentDate: MockSeedData.referenceToday,
      mode: PaymentMode.cash,
    );

    // Unpaid balance MUST block deleting member.
    expect(
      () => repository.deleteFarmer(
        tenantId: MockSeedData.sahyadriId,
        farmerId: m2.id,
      ),
      throwsStateError,
    );
    expect(
      repository.snapshot.farmers.any((f) => f.id == m2.id && !f.isDeleted),
      isTrue,
    );

    // Pay the remaining ₹2,000 so all bags are paid/settled (total ₹3,000).
    repository.recordPayment(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: 'mus_s_dec1',
      farmerId: m2.id,
      amount: 2000,
      paymentDate: MockSeedData.referenceToday,
      mode: PaymentMode.upi,
    );

    // Soft-delete preserves farmer record (marked isDeleted) and all history.
    repository.deleteFarmer(tenantId: MockSeedData.sahyadriId, farmerId: m2.id);
    final deletedM2 =
        repository.snapshot.farmers.firstWhere((f) => f.id == m2.id);
    expect(deletedM2.isDeleted, isTrue);
    expect(deletedM2.deletedAt, isNotNull);
    expect(
      repository.snapshot.feedIssues.any((i) => i.farmerId == m2.id),
      isTrue,
    );
    expect(
      repository.snapshot.payments.any((p) => p.farmerId == m2.id),
      isTrue,
    );
    expect(
      repository.snapshot.farmers.any((f) => f.id == m1.id && !f.isDeleted),
      isTrue,
    );
  });

  test('saveAdminName persists admin names independently per admin email', () {
    repository.saveAdminName(
      email: 'hasetanmay90@gmail.com',
      name: 'Tanmay Hase',
    );
    repository.saveAdminName(
      email: 'vaibhavpawase143@gmail.com',
      name: 'Vaibhav Pawase',
    );
    repository.saveAdminName(
      email: 'rutikbhalke20@gmail.com',
      name: 'Rutik Bhalke',
    );

    expect(
      repository.snapshot.adminNames['hasetanmay90@gmail.com'],
      'Tanmay Hase',
    );
    expect(
      repository.snapshot.adminNames['vaibhavpawase143@gmail.com'],
      'Vaibhav Pawase',
    );
    expect(
      repository.snapshot.adminNames['rutikbhalke20@gmail.com'],
      'Rutik Bhalke',
    );
  });

  test('custom feed categories support add, edit, delete, and round-trip', () {
    final added = repository.addFeedCategory(
      tenantId: MockSeedData.sahyadriId,
      name: 'Makka Atta',
    );
    expect(added.name, 'Makka Atta');

    expect(
      () => repository.addFeedCategory(
        tenantId: MockSeedData.sahyadriId,
        name: 'makka atta',
      ),
      throwsArgumentError,
    );

    final updated = repository.updateFeedCategory(
      tenantId: MockSeedData.sahyadriId,
      categoryId: 'pellets',
      name: 'Indranil Pellets',
    );
    expect(updated.name, 'Indranil Pellets');

    repository.deleteFeedCategory(
      tenantId: MockSeedData.sahyadriId,
      categoryId: 'cottonseedCake',
    );

    final tenant = repository.snapshot.tenants
        .firstWhere((t) => t.id == MockSeedData.sahyadriId);
    final roundTenant = DairyTenant.fromMap(tenant.toMap());
    expect(
      roundTenant.effectiveFeedCategories.any((c) => c.name == 'Makka Atta'),
      isTrue,
    );
    expect(
      roundTenant.effectiveFeedCategories
          .any((c) => c.name == 'Indranil Pellets'),
      isTrue,
    );
    expect(
      roundTenant.effectiveFeedCategories.any((c) => c.id == 'cottonseedCake'),
      isFalse,
    );
  });

  test('createTenant generates unique license keys across fresh repositories', () {
    final repoA = InMemoryDairyRepository(
      clockProvider: () => MockSeedData.referenceToday,
    );
    final repoB = InMemoryDairyRepository(
      clockProvider: () => MockSeedData.referenceToday,
    );

    final tenantA1 = repoA.createTenant(
      name: 'Alpha Dairy',
      marathiName: 'अल्फा डेअरी',
      location: 'Pune',
      phone: '9876543210',
      initialManagerName: 'Ramesh',
      initialManagerEmail: 'ramesh@alpha.in',
      initialManagerPhone: '9876543210',
      initialManagerPassword: 'Password1!',
    );
    final tenantA2 = repoA.createTenant(
      name: 'Beta Dairy',
      marathiName: 'बीटा डेअरी',
      location: 'Nashik',
      phone: '9876543211',
      initialManagerName: 'Suresh',
      initialManagerEmail: 'suresh@beta.in',
      initialManagerPhone: '9876543211',
      initialManagerPassword: 'Password1!',
    );
    final tenantB1 = repoB.createTenant(
      name: 'Gamma Dairy',
      marathiName: 'गॅमा डेअरी',
      location: 'Satara',
      phone: '9876543212',
      initialManagerName: 'Mahesh',
      initialManagerEmail: 'mahesh@gamma.in',
      initialManagerPhone: '9876543212',
      initialManagerPassword: 'Password1!',
    );

    expect(tenantA1.license.licenseKey, isNot(tenantA2.license.licenseKey));
    expect(tenantA1.license.licenseKey, isNot(tenantB1.license.licenseKey));
    expect(tenantA1.license.licenseKey, startsWith('DAIRY-2026-'));
  });

  test('deleteManager removes only the specified manager', () {
    final beforeCount = repository.snapshot.managers.length;
    final targetId = repository.snapshot.managers.first.id;

    repository.deleteManager(targetId);

    expect(repository.snapshot.managers, hasLength(beforeCount - 1));
    expect(
      repository.snapshot.managers.any((m) => m.id == targetId),
      isFalse,
    );
  });

  test('updateTenantLicense updates key, dates, and status with validation', () {
    final issue = DateTime(2026, 3, 1);
    final expiry = DateTime(2027, 3, 1);

    expect(
      repository.updateTenantLicense(
        tenantId: MockSeedData.sahyadriId,
        licenseKey: 'bad',
        issueDate: issue,
        expiryDate: expiry,
        status: LicenseStatus.active,
      ),
      isFalse,
    );
    expect(
      repository.updateTenantLicense(
        tenantId: MockSeedData.sahyadriId,
        licenseKey: 'DAIRY-2026-NEW99',
        issueDate: expiry,
        expiryDate: issue,
        status: LicenseStatus.active,
      ),
      isFalse,
    );

    final ok = repository.updateTenantLicense(
      tenantId: MockSeedData.sahyadriId,
      licenseKey: 'dairy-2026-new99',
      issueDate: issue,
      expiryDate: expiry,
      status: LicenseStatus.expired,
    );
    expect(ok, isTrue);

    final updated = repository.snapshot.tenants
        .firstWhere((t) => t.id == MockSeedData.sahyadriId)
        .license;
    expect(updated.licenseKey, 'DAIRY-2026-NEW99');
    expect(updated.issueDate, issue);
    expect(updated.expiryDate, expiry);
    expect(updated.status, LicenseStatus.expired);
  });

  test('updateTenantSettings persists per-tenant paymentCollectionMode', () {
    repository.updateTenantSettings(
      tenantId: MockSeedData.sahyadriId,
      ownerOrManagerName: 'Ramesh',
      contactNo: '9876543210',
      musterFrequency: MusterFrequency.days15,
      paymentCollectionMode: DairyPaymentCollectionMode.milkBillDeduction,
    );

    final updated = repository.snapshot.tenants
        .firstWhere((t) => t.id == MockSeedData.sahyadriId);
    expect(
      updated.paymentCollectionMode,
      DairyPaymentCollectionMode.milkBillDeduction,
    );
    final roundTripped = DairyTenant.fromMap(updated.toMap());
    expect(
      roundTripped.paymentCollectionMode,
      DairyPaymentCollectionMode.milkBillDeduction,
    );
  });

  test('PdfReportService builds valid PDF bytes for group report', () async {
    final tenant = repository.snapshot.tenants
        .firstWhere((t) => t.id == MockSeedData.sahyadriId);
    final farmer = repository.snapshot.farmers
        .firstWhere((f) => f.tenantId == MockSeedData.sahyadriId);
    final report = PeriodReportData(
      periodType: ReportPeriodType.month,
      periodLabel: 'Dec 2026',
      totalOpeningBalance: 500,
      totalFeedAmount: 3000,
      totalPaymentsAmount: 1000,
      totalPendingBalance: 2500,
      memberRows: [
        MemberReportRow(
          farmer: farmer,
          openingBalance: 500,
          feedAmount: 3000,
          paymentsAmount: 1000,
          pendingBalance: 2500,
          issueEntries: const [],
          paymentRecords: const [],
        ),
      ],
    );

    final bytes = await PdfReportService.buildGroupReportPdf(
      tenant: tenant,
      report: report,
      language: AppLanguage.english,
      strings: StringsProvider.of(AppLanguage.english),
    );
    expect(bytes, isNotEmpty);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('milkBillDeduction settles current muster and defers marked entries', () {
    final cleanRepo = InMemoryDairyRepository(
      clockProvider: () => MockSeedData.referenceToday,
    );
    final created = cleanRepo.createTenant(
      name: 'Clean Dairy',
      marathiName: 'क्लीन डेअरी',
      location: 'Pune',
      phone: '9876543210',
      initialManagerName: 'Ramesh',
      initialManagerPhone: '9876543210',
    );
    cleanRepo.updateTenantSettings(
      tenantId: created.id,
      ownerOrManagerName: 'Ramesh',
      contactNo: '9876543210',
      musterFrequency: MusterFrequency.days15,
      paymentCollectionMode: DairyPaymentCollectionMode.milkBillDeduction,
      musterPaymentDays: const [22, 7],
    );

    final tenant = cleanRepo.snapshot.tenants
        .firstWhere((t) => t.id == created.id);
    expect(tenant.effectiveMusterPaymentDays, [22, 7]);

    final activeCycle = cleanRepo.snapshot.musterCycles.firstWhere(
      (c) => c.tenantId == created.id && c.status == MusterStatus.active,
    );
    final farmer = cleanRepo.addFarmer(
      tenantId: created.id,
      name: 'Member Three',
      marathiName: 'सभासद ३',
      cattleGroupCode: 'M-3',
      phone: '9800000003',
    );
    final feed = cleanRepo.addFeedItem(
      tenantId: created.id,
      type: FeedType.pellets,
      nameEn: 'Hira',
      nameMr: 'हिरा',
      unit: FeedUnit.bag50Kg,
      unitPrice: 1500,
      initialStock: 20,
      lowStockThreshold: 0,
    );

    // Issue 1 bag cut in current muster, and 2 bags deferred to next muster
    final cutEntry = cleanRepo.issueFeed(
      tenantId: created.id,
      musterCycleId: activeCycle.id,
      farmerId: farmer.id,
      feedItemId: feed.id,
      quantity: 1,
      issuedDate: MockSeedData.referenceToday,
      deferToNextMuster: false,
    );
    final deferredEntry = cleanRepo.issueFeed(
      tenantId: created.id,
      musterCycleId: activeCycle.id,
      farmerId: farmer.id,
      feedItemId: feed.id,
      quantity: 2,
      issuedDate: MockSeedData.referenceToday,
      deferToNextMuster: true,
    );

    final summaryActive = cleanRepo
        .computeFarmerMusterSummaries(created.id, activeCycle.id)
        .firstWhere((s) => s.farmer.id == farmer.id);
    // In active muster, all feed taken is shown as pending for this muster's milk bill
    expect(
      summaryActive.netPendingBalance,
      cutEntry.totalCost + deferredEntry.totalCost,
    );

    // Move to next muster: non-deferred entries are settled in previous muster;
    // ONLY deferred entries carry forward into the next muster's openingCarryForward.
    final nextCycle = cleanRepo.settleAndStartNextMusterCycle(
      tenantId: created.id,
      currentCycleId: activeCycle.id,
    );
    final summaryNext = cleanRepo
        .computeFarmerMusterSummaries(created.id, nextCycle.id)
        .firstWhere((s) => s.farmer.id == farmer.id);
    expect(summaryNext.openingCarryForward, deferredEntry.totalCost);
    expect(summaryNext.netPendingBalance, deferredEntry.totalCost);
  });

  test('incremental tenant backup exports only new records after lastBackupAt', () {
    repository.updateBackupSettings(
      tenantId: MockSeedData.sahyadriId,
      backupFrequency: BackupFrequency.musterWise,
      backupEmail: 'manager@sahyadri.in',
    );

    final firstBackup =
        repository.exportTenantBackupData(MockSeedData.sahyadriId);
    expect(firstBackup['schedule'], 'musterWise');
    expect(firstBackup['incremental'], isFalse);
    expect((firstBackup['feedIssues'] as List), isNotEmpty);

    // Mark lastBackupAt as referenceToday -> subsequent backup has 0 old issues
    repository.updateBackupSettings(
      tenantId: MockSeedData.sahyadriId,
      backupFrequency: BackupFrequency.monthly,
      backupEmail: 'manager@sahyadri.in',
      lastBackupAt: MockSeedData.referenceToday.add(const Duration(minutes: 1)),
    );
    final secondBackup =
        repository.exportTenantBackupData(MockSeedData.sahyadriId);
    expect(secondBackup['incremental'], isTrue);
    expect((secondBackup['feedIssues'] as List), isEmpty);
    expect((secondBackup['farmers'] as List), isEmpty);

    // Issue new feed after lastBackupAt -> only that new entry is included
    final activeCycle = repository.snapshot.musterCycles.firstWhere(
      (c) =>
          c.tenantId == MockSeedData.sahyadriId &&
          c.status == MusterStatus.active,
    );
    final farmer = repository.snapshot.farmers
        .firstWhere((f) => f.tenantId == MockSeedData.sahyadriId);
    final feed = repository.snapshot.feedItems
        .firstWhere((f) => f.tenantId == MockSeedData.sahyadriId);
    repository.issueFeed(
      tenantId: MockSeedData.sahyadriId,
      musterCycleId: activeCycle.id,
      farmerId: farmer.id,
      feedItemId: feed.id,
      quantity: 1,
      issuedDate: MockSeedData.referenceToday.add(const Duration(hours: 2)),
    );

    final thirdBackup =
        repository.exportTenantBackupData(MockSeedData.sahyadriId);
    expect((thirdBackup['feedIssues'] as List), hasLength(1));
  });
}

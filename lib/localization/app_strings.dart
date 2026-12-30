import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/tenant_models.dart';

class AppStrings {
  const AppStrings({
    required this.appTitle,
    required this.navDashboard,
    required this.navFeed,
    required this.navMuster,
    required this.navAdmin,
    required this.roleSuperAdmin,
    required this.roleManager,
    required this.switchRoleOrTenant,
    required this.selectRoleAndDairy,
    required this.crossDairyControlDesc,
    required this.lightMode,
    required this.darkMode,
    required this.activeMusterCycle,
    required this.muster15DayBadge,
    required this.firstHalfLabel,
    required this.secondHalfLabel,
    required this.statusActive,
    required this.statusSettled,
    required this.totalFeedIssued,
    required this.paymentsReceived,
    required this.netPendingCarryForward,
    required this.openingCarryForward,
    required this.totalStockValue,
    required this.lowStockAlerts,
    required this.allStockHealthy,
    required this.quickActions,
    required this.issueFeedAction,
    required this.recordPaymentAction,
    required this.restockAction,
    required this.addFeedTypeAction,
    required this.addFarmerAction,
    required this.recentFeedLedger,
    required this.feedHishobTitle,
    required this.remainingStock,
    required this.ratePerUnit,
    required this.lowStockBadge,
    required this.allFeedsFilter,
    required this.feedCatalogAndStock,
    required this.issuanceHistory,
    required this.noFeedIssuesYet,
    required this.musterLedgerTitle,
    required this.selectMusterCycle,
    required this.settleAndStartNextCycle,
    required this.settleConfirmTitle,
    required this.settleConfirmMessage,
    required this.feedTakenInCycle,
    required this.settledBadge,
    required this.viewDetailedHishob,
    required this.detailedHishobTitle,
    required this.paymentHistory,
    required this.noPaymentsInCycle,
    required this.selectFarmer,
    required this.selectFeedItem,
    required this.quantityLabel,
    required this.estimatedTotal,
    required this.notesOptional,
    required this.amountLabel,
    required this.paymentModeLabel,
    required this.saveEntry,
    required this.cancel,
    required this.confirm,
    required this.availableStockPrefix,
    required this.addStockQtyLabel,
    required this.newRateOptionalLabel,
    required this.feedNameEnLabel,
    required this.feedNameMrLabel,
    required this.feedCategoryLabel,
    required this.unitLabelText,
    required this.lowStockThresholdLabel,
    required this.farmerNameEnLabel,
    required this.farmerNameMrLabel,
    required this.cattleGroupCodeLabel,
    required this.phoneLabel,
    required this.superAdminHeader,
    required this.totalDairies,
    required this.activeLicenses,
    required this.expiredLicenses,
    required this.crossDairyStockValue,
    required this.crossDairyPendingDues,
    required this.createDairyTenant,
    required this.dairyNameEnLabel,
    required this.dairyNameMrLabel,
    required this.locationLabel,
    required this.initialManagerNameLabel,
    required this.manageManagers,
    required this.addManager,
    required this.managerNameLabel,
    required this.activeStatus,
    required this.inactiveStatus,
    required this.licenseManagement,
    required this.licenseSimulatorLabel,
    required this.licenseActiveLabel,
    required this.licenseExpired1YrLabel,
    required this.issueDateLabel,
    required this.expiryDateLabel,
    required this.licenseKeyLabel,
    required this.openInManagerMode,
    required this.previewLockScreen,
    required this.licenseExpiredTitle,
    required this.licenseExpiredSubtitle,
    required this.enterLicenseKeyHint,
    required this.activateLicenseBtn,
    required this.licenseEmptyError,
    required this.licenseInvalidError,
    required this.licenseActivatedToast,
    required this.switchToSuperAdminEscape,
    required this.feedTypePellets,
    required this.feedTypeMineral,
    required this.feedTypeBypassFat,
    required this.feedTypeCottonseed,
    required this.feedTypeSilage,
    required this.unitBag50,
    required this.unitBag25,
    required this.unitKg,
    required this.unitTon,
    required this.modeCash,
    required this.modeUpi,
    required this.modeBank,
    required this.modeAdjustment,
    required this.stockInsufficientError,
    required this.invalidInputError,
    required this.entrySavedSuccess,
    required this.tenantCreatedSuccess,
    required this.cycleSettledSuccess,
    required this.cycleSettledSuccess10Day,
    required this.loginTitle,
    required this.loginSubtitle,
    required this.selectRoleLabel,
    required this.emailLabel,
    required this.passwordLabel,
    required this.signInButton,
    required this.logoutTooltip,
    required this.loginEmptyEmailError,
    required this.loginInvalidEmailError,
    required this.loginEmptyPasswordError,
    required this.loginInvalidAdminError,
    required this.loginInvalidManagerError,
    required this.switchAccountSignOut,
    required this.navSettings,
    required this.navMuster10Day,
    required this.activeMuster10DayCycle,
    required this.muster10DayBadge,
    required this.muster10DayLedgerTitle,
    required this.settleAndStartNext10DayCycle,
    required this.settle10DayConfirmTitle,
    required this.settle10DayConfirmMessage,
    required this.firstTenLabel,
    required this.secondTenLabel,
    required this.thirdTenLabel,
    required this.settingsTitle,
    required this.settingsSubtitle,
    required this.ownerOrManagerNameLabel,
    required this.contactNumberLabel,
    required this.musterScheduleLabel,
    required this.musterOption15Days,
    required this.musterOption10Days,
    required this.musterBreakdownTitle,
    required this.muster15DayBreakdown,
    required this.muster10DayBreakdown,
    required this.saveSettingsBtn,
    required this.settingsSavedSuccess,
    required this.navMembers,
    required this.membersTitle,
    required this.addMemberAction,
    required this.memberIdLabel,
    required this.memberNameEnLabel,
    required this.memberNameMrLabel,
    required this.whatsappNoLabel,
    required this.viewProfileBtn,
    required this.memberProfileTitle,
    required this.searchMembersHint,
    required this.noMembersYet,
    required this.feedSummaryByItemTitle,
    required this.totalFeedAllTimeLabel,
    required this.totalPaidAllTimeLabel,
    required this.currentMusterStatusLabel,
    required this.allFeedEntriesTitle,
    required this.allPaymentEntriesTitle,
    required this.navReports,
    required this.reportsTitle,
    required this.reportTypeMuster,
    required this.reportTypeMonth,
    required this.reportTypeYear,
    required this.reportTypeDateRange,
    required this.customDateRangeTitle,
    required this.selectDateRangeLabel,
    required this.choosePeriodSubtitle,
    required this.musterTabLabel,
    required this.fromDateLabel,
    required this.toDateLabel,
    required this.applyRangeBtn,
    required this.openCalendarBtn,
    required this.quickPresetsLabel,
    required this.presetToday,
    required this.presetLast7Days,
    required this.presetLast15Days,
    required this.presetLast30Days,
    required this.presetThisMonth,
    required this.presetLastMonth,
    required this.daysSelectedSuffix,
    required this.singleDaySelectedLabel,
    required this.invalidDateRangeError,
    required this.noEntriesInRangeHint,
    required this.selectYearLabel,
    required this.selectMonthLabel,
    required this.viewPrintReportBtn,
    required this.shareWhatsAppBtn,
    required this.shareHishobWhatsAppBtn,
    required this.copyReportBtn,
    required this.printReportBtn,
    required this.reportPreviewTitle,
    required this.reportCopiedToast,
    required this.whatsappUnavailableToast,
    required this.memberBreakdownTitle,
    required this.paidShortLabel,
    required this.pendingShortLabel,
    required this.feedShortLabel,
    required this.forgotPasswordBtn,
    required this.resetPasswordTitle,
    required this.resetPasswordSubtitle,
    required this.sendResetLinkBtn,
    required this.resetLinkSentToast,
    required this.authNotConfiguredError,
    required this.authServerError,
    required this.navDairies,
    required this.licenseSummaryTitle,
    required this.expiringSoonLicenses,
    required this.expiringSoonSubtitle,
    required this.allFilterLabel,
    required this.manageDairiesTitle,
    required this.viewAllDetailsBtn,
    required this.dairyDetailsTitle,
    required this.searchDairiesHint,
    required this.noDairiesMatchFilter,
    required this.activeManagersCountLabel,
    required this.membersCountLabel,
    required this.daysRemainingLabel,
    required this.changePasswordTitle,
    required this.oldPasswordLabel,
    required this.newPasswordLabel,
    required this.savePasswordBtn,
    required this.passwordChangedSuccess,
    required this.wrongOldPasswordError,
    required this.weakPasswordError,
    required this.samePasswordError,
    required this.requiresRecentLoginError,
    required this.editManagerTitle,
    required this.managerEmailLabel,
    required this.managerPasswordLabel,
    required this.duplicateManagerEmailError,
    required this.managerPasswordLengthError,
    required this.managerAccessDisabledError,
    required this.managerDisabledTitle,
    required this.managerDisabledSubtitle,
    required this.deleteDairyBtn,
    required this.deleteDairyStep1Title,
    required this.deleteDairyStep1Message,
    required this.continueBtn,
    required this.deleteDairyStep2Title,
    required this.deleteDairyStep2Message,
    required this.deleteDairyConfirmCheckbox,
    required this.deletePermanentlyBtn,
    required this.dairyDeletedToast,
    required this.fifoLotsLabel,
    required this.oldRateActiveNote,
    required this.kgPerUnitLabel,
    required this.stockQtyUnitsLabel,
    required this.ratePerSingleGonLabel,
    required this.kgGonUnitSuffix,
    required this.dairyNameLabel,
    required this.qtyShortLabel,
    required this.editMemberAction,
    required this.deleteMemberAction,
    required this.deleteMemberStep1Title,
    required this.deleteMemberStep1Message,
    required this.deleteMemberStep2Title,
    required this.deleteMemberStep2Message,
    required this.deleteMemberConfirmCheckbox,
    required this.memberDeletedToast,
    required this.memberUpdatedToast,
    required this.duplicateMemberIdPrefix,
    required this.searchDropdownHint,
    required this.searchMemberOrIdHint,
    required this.noSearchResultsText,
    required this.feedNameLabel,
    required this.memberNameLabel,
    required this.licenseKeyOrContactAdminNote,
    required this.adminNameSectionTitle,
    required this.adminNameLabel,
    required this.saveNameBtn,
    required this.adminNameSavedToast,
    required this.feedCategoriesTitle,
    required this.manageFeedTypesBtn,
    required this.manageFeedTypesTitle,
    required this.feedCategoryNameLabel,
    required this.editFeedCategoryTitle,
    required this.deleteFeedCategoryTitle,
    required this.deleteFeedCategoryMessage,
    required this.duplicateCategoryError,
    required this.feedCategoryAddedToast,
    required this.feedCategoryUpdatedToast,
    required this.feedCategoryDeletedToast,
    required this.deleteManagerAction,
    required this.deleteManagerStep1Title,
    required this.deleteManagerStep1Message,
    required this.deleteManagerStep2Title,
    required this.deleteManagerStep2Message,
    required this.deleteManagerConfirmCheckbox,
    required this.managerDeletedToast,
    required this.manageLicenseBtn,
    required this.manageLicenseTitle,
    required this.generateKeyTooltip,
    required this.licenseStatusToggleLabel,
    required this.licenseUpdatedToast,
    required this.licenseExpiryBeforeIssueError,
    required this.paymentCollectionModeLabel,
    required this.paymentCollectionMilkBill,
    required this.paymentCollectionCashOnly,
    required this.paymentCollectionBoth,
    required this.changeMusterLabel,
    required this.reportHeaderSubtitle,
    required this.financialPerformanceSummaryTitle,
    required this.feedRegisterTitle,
    required this.totalRecordsLabel,
    required this.paidMembersLabel,
    required this.pendingMembersLabel,
    required this.totalBagsLabel,
    required this.colSrNo,
    required this.colMemberName,
    required this.colOpeningCf,
    required this.colBagsQty,
    required this.colFeedAmount,
    required this.colPaidAmount,
    required this.colPaymentDate,
    required this.colPendingCf,
    required this.colStatus,
    required this.statusPaidBadge,
    required this.statusPendingBadge,
    required this.grandTotalLabel,
    required this.sharePdfWhatsAppBtn,
    required this.memberPeriodMuster,
    required this.memberPeriodMonth,
    required this.bagsTakenLabel,
    required this.deferToNextMusterLabel,
    required this.cutInCurrentMusterLabel,
    required this.musterPaymentDaysTitle,
    required this.musterPaymentDayPrefix,
    required this.milkBillCutLabel,
    required this.deferredToNextLabel,
    required this.addBtn,
    required this.confirmActionStep1Title,
    required this.confirmActionStep2Title,
    required this.confirmActionCheckbox,
    required this.backupTileTitle,
    required this.backupTileSubtitle,
    required this.backupScheduleLabel,
    required this.backupWeekly,
    required this.backupMonthly,
    required this.backupYearly,
    required this.backupEmailLabel,
    required this.takeBackupNowBtn,
    required this.sendEmailBackupBtn,
    required this.restoreBackupBtn,
    required this.restoreBackupHint,
    required this.backupSavedToast,
    required this.backupRestoredToast,
    required this.backupInvalidToast,
    required this.whatsappReceiptSectionTitle,
    required this.whatsappSendModeLabel,
    required this.whatsappModeOff,
    required this.whatsappModeManual,
    required this.whatsappModeDirect,
    required this.whatsappModeOffDesc,
    required this.whatsappModeManualDesc,
    required this.whatsappModeDirectDesc,
    required this.whatsappAutoApiNote,
    required this.whatsappReceiptTitle,
    required this.sendWhatsAppBtn,
    required this.whatsappOpenedToast,
    required this.receiptTotalLabel,
    required this.updatedPendingLabel,
    required this.doneBtn,
    required this.appearanceSectionTitle,
    required this.themeColorTitle,
    required this.themeColorSubtitle,
    required this.applyThemeBtn,
    required this.appliedBadgeLabel,
    required this.selectedBadgeLabel,
    required this.themeAppliedToast,
    required this.languageLabel,
    required this.themeSkyBlueName,
    required this.themeEmeraldName,
    required this.themeRoyalIndigoName,
    required this.themeBerryRoseName,
    required this.themeSunsetAmberName,
    required this.themeForestGreenName,
    required this.themeOceanTealName,
    required this.themePurpleCyanName,
    required this.themeMangoBerryName,
    required this.themeMidnightGoldName,
    required this.themeEmeraldLimeName,
    required this.themePlumRoseName,
    required this.themeCategoryAll,
    required this.themeCategoryStandard,
    required this.themeCategoryMix,
    required this.tapToChangeThemeHint,
    required this.payingNowLabel,
    required this.remainingPendingLabel,
    required this.accountSettledLabel,
    required this.fullAmountChip,
    required this.halfAmountChip,
    required this.clearChip,
    required this.paymentPartialSavedToast,
    required this.paymentFullSavedToast,
    required this.whatsappWebhookUrlLabel,
    required this.whatsappWebhookHint,
    required this.whatsappSentDirectlyToast,
    required this.accountSectionTitle,
    required this.backupSectionTitle,
    required this.festivalMsgBtnLabel,
    required this.festivalMsgDialogTitle,
    required this.smsFestivalMsgDialogTitle,
    required this.festivalMsgFieldLabel,
    required this.festivalMsgHint,
    required this.festivalPresetsLabel,
    required this.festivalPreviewLabel,
    required this.festivalPlaceholdersHint,
    required this.festivalDelayLabel,
    required this.festivalSaveTemplateBtn,
    required this.festivalTemplateSavedToast,
    required this.festivalSendAllBtn,
    required this.festivalStartQueueBtn,
    required this.festivalStopBtn,
    required this.festivalSkipBtn,
    required this.festivalOpenNextWhatsAppBtn,
    required this.festivalOpenNextSmsBtn,
    required this.festivalBanSafeBanner,
    required this.festivalNoWebhookBanner,
    required this.festivalSmsNoteBanner,
    required this.festivalRecipientsSummaryLabel,
    required this.festivalSentLabel,
    required this.festivalFailedLabel,
    required this.festivalSkippedLabel,
    required this.festivalCompleteToast,
    required this.festivalCancelledToast,
    required this.festivalEmptyMessageError,
    required this.festivalNoMembersError,
    required this.festivalManualQueueInfo,
    required this.insecureWebhookWarning,
    required this.smsReceiptSectionTitle,
    required this.smsModeOffDesc,
    required this.smsModeManualDesc,
    required this.smsModeDirectDesc,
    required this.smsFreeAutoApiNote,
    required this.smsWebhookUrlLabel,
    required this.smsWebhookHint,
    required this.sendSmsBtn,
    required this.smsOpenedToast,
    required this.smsUnavailableToast,
    required this.smsSentDirectlyToast,
    required this.bothSentDirectlyToast,
    required this.securitySectionTitle,
    required this.appLockTitle,
    required this.appLockSubtitleSupported,
    required this.appLockSubtitleUnsupported,
    required this.appLockAuthReasonEnable,
    required this.appLockAuthReasonDisable,
    required this.appLockAuthReasonUnlock,
    required this.appLockEnabledToast,
    required this.appLockDisabledToast,
    required this.appLockNotAvailableToast,
    required this.appLockNotEnrolledToast,
    required this.appLockCancelledToast,
    required this.appLockLockedOutToast,
    required this.appLockFailedToast,
    required this.appLockNowBtn,
    required this.appLockScreenTitle,
    required this.appLockScreenSubtitle,
    required this.appLockUnlockBtn,
    required this.setStockAlertTitle,
    required this.manageStockAlertsTitle,
    required this.setAlertChipLabel,
    required this.alertAtPrefix,
    required this.peakStockPrefix,
    required this.stockAlertHelpText,
    required this.stockAlertSavedToast,
    required this.noFeedsForAlertText,
    required this.settleAllPaymentsBtn,
    required this.bulkSettleTitle,
    required this.selectAllLabel,
    required this.clearAllLabel,
    required this.fillFullDueLabel,
    required this.resetZeroLabel,
    required this.showSettledMembersLabel,
    required this.cutAmountLabel,
    required this.skippedCarryForwardLabel,
    required this.fullCutSettledLabel,
    required this.partialCutRemainingLabel,
    required this.advanceCreditLabel,
    required this.selectedMembersCountLabel,
    required this.totalCutLabel,
    required this.totalRemainingCfLabel,
    required this.alsoCloseCycleLabel,
    required this.settleAllConfirmTitle,
    required this.bulkSettleSuccessToast,
    required this.noPendingDuesToSettle,
    required this.dueLabelShort,
    required this.deferredShortLabel,
    required this.bulkSettlementNote,
  });

  final String appTitle;
  final String navDashboard;
  final String navFeed;
  final String navMuster;
  final String navAdmin;
  final String roleSuperAdmin;
  final String roleManager;
  final String switchRoleOrTenant;
  final String selectRoleAndDairy;
  final String crossDairyControlDesc;
  final String lightMode;
  final String darkMode;
  final String activeMusterCycle;
  final String muster15DayBadge;
  final String firstHalfLabel;
  final String secondHalfLabel;
  final String statusActive;
  final String statusSettled;
  final String totalFeedIssued;
  final String paymentsReceived;
  final String netPendingCarryForward;
  final String openingCarryForward;
  final String totalStockValue;
  final String lowStockAlerts;
  final String allStockHealthy;
  final String quickActions;
  final String issueFeedAction;
  final String recordPaymentAction;
  final String restockAction;
  final String addFeedTypeAction;
  final String addFarmerAction;
  final String recentFeedLedger;
  final String feedHishobTitle;
  final String remainingStock;
  final String ratePerUnit;
  final String lowStockBadge;
  final String allFeedsFilter;
  final String feedCatalogAndStock;
  final String issuanceHistory;
  final String noFeedIssuesYet;
  final String musterLedgerTitle;
  final String selectMusterCycle;
  final String settleAndStartNextCycle;
  final String settleConfirmTitle;
  final String settleConfirmMessage;
  final String feedTakenInCycle;
  final String settledBadge;
  final String viewDetailedHishob;
  final String detailedHishobTitle;
  final String paymentHistory;
  final String noPaymentsInCycle;
  final String selectFarmer;
  final String selectFeedItem;
  final String quantityLabel;
  final String estimatedTotal;
  final String notesOptional;
  final String amountLabel;
  final String paymentModeLabel;
  final String saveEntry;
  final String cancel;
  final String confirm;
  final String availableStockPrefix;
  final String addStockQtyLabel;
  final String newRateOptionalLabel;
  final String feedNameEnLabel;
  final String feedNameMrLabel;
  final String feedCategoryLabel;
  final String unitLabelText;
  final String lowStockThresholdLabel;
  final String farmerNameEnLabel;
  final String farmerNameMrLabel;
  final String cattleGroupCodeLabel;
  final String phoneLabel;
  final String superAdminHeader;
  final String totalDairies;
  final String activeLicenses;
  final String expiredLicenses;
  final String crossDairyStockValue;
  final String crossDairyPendingDues;
  final String createDairyTenant;
  final String dairyNameEnLabel;
  final String dairyNameMrLabel;
  final String locationLabel;
  final String initialManagerNameLabel;
  final String manageManagers;
  final String addManager;
  final String managerNameLabel;
  final String activeStatus;
  final String inactiveStatus;
  final String licenseManagement;
  final String licenseSimulatorLabel;
  final String licenseActiveLabel;
  final String licenseExpired1YrLabel;
  final String issueDateLabel;
  final String expiryDateLabel;
  final String licenseKeyLabel;
  final String openInManagerMode;
  final String previewLockScreen;
  final String licenseExpiredTitle;
  final String licenseExpiredSubtitle;
  final String enterLicenseKeyHint;
  final String activateLicenseBtn;
  final String licenseEmptyError;
  final String licenseInvalidError;
  final String licenseActivatedToast;
  final String switchToSuperAdminEscape;
  final String feedTypePellets;
  final String feedTypeMineral;
  final String feedTypeBypassFat;
  final String feedTypeCottonseed;
  final String feedTypeSilage;
  final String unitBag50;
  final String unitBag25;
  final String unitKg;
  final String unitTon;
  final String modeCash;
  final String modeUpi;
  final String modeBank;
  final String modeAdjustment;
  final String stockInsufficientError;
  final String invalidInputError;
  final String entrySavedSuccess;
  final String tenantCreatedSuccess;
  final String cycleSettledSuccess;
  final String cycleSettledSuccess10Day;
  final String loginTitle;
  final String loginSubtitle;
  final String selectRoleLabel;
  final String emailLabel;
  final String passwordLabel;
  final String signInButton;
  final String logoutTooltip;
  final String loginEmptyEmailError;
  final String loginInvalidEmailError;
  final String loginEmptyPasswordError;
  final String loginInvalidAdminError;
  final String loginInvalidManagerError;
  final String switchAccountSignOut;
  final String navSettings;
  final String navMuster10Day;
  final String activeMuster10DayCycle;
  final String muster10DayBadge;
  final String muster10DayLedgerTitle;
  final String settleAndStartNext10DayCycle;
  final String settle10DayConfirmTitle;
  final String settle10DayConfirmMessage;
  final String firstTenLabel;
  final String secondTenLabel;
  final String thirdTenLabel;
  final String settingsTitle;
  final String settingsSubtitle;
  final String ownerOrManagerNameLabel;
  final String contactNumberLabel;
  final String musterScheduleLabel;
  final String musterOption15Days;
  final String musterOption10Days;
  final String musterBreakdownTitle;
  final String muster15DayBreakdown;
  final String muster10DayBreakdown;
  final String saveSettingsBtn;
  final String settingsSavedSuccess;
  final String navMembers;
  final String membersTitle;
  final String addMemberAction;
  final String memberIdLabel;
  final String memberNameEnLabel;
  final String memberNameMrLabel;
  final String whatsappNoLabel;
  final String viewProfileBtn;
  final String memberProfileTitle;
  final String searchMembersHint;
  final String noMembersYet;
  final String feedSummaryByItemTitle;
  final String totalFeedAllTimeLabel;
  final String totalPaidAllTimeLabel;
  final String currentMusterStatusLabel;
  final String allFeedEntriesTitle;
  final String allPaymentEntriesTitle;
  final String navReports;
  final String reportsTitle;
  final String reportTypeMuster;
  final String reportTypeMonth;
  final String reportTypeYear;
  final String reportTypeDateRange;
  final String customDateRangeTitle;
  final String selectDateRangeLabel;
  final String choosePeriodSubtitle;
  final String musterTabLabel;
  final String fromDateLabel;
  final String toDateLabel;
  final String applyRangeBtn;
  final String openCalendarBtn;
  final String quickPresetsLabel;
  final String presetToday;
  final String presetLast7Days;
  final String presetLast15Days;
  final String presetLast30Days;
  final String presetThisMonth;
  final String presetLastMonth;
  final String daysSelectedSuffix;
  final String singleDaySelectedLabel;
  final String invalidDateRangeError;
  final String noEntriesInRangeHint;
  final String selectYearLabel;
  final String selectMonthLabel;
  final String viewPrintReportBtn;
  final String shareWhatsAppBtn;
  final String shareHishobWhatsAppBtn;
  final String copyReportBtn;
  final String printReportBtn;
  final String reportPreviewTitle;
  final String reportCopiedToast;
  final String whatsappUnavailableToast;
  final String memberBreakdownTitle;
  final String paidShortLabel;
  final String pendingShortLabel;
  final String feedShortLabel;
  final String forgotPasswordBtn;
  final String resetPasswordTitle;
  final String resetPasswordSubtitle;
  final String sendResetLinkBtn;
  final String resetLinkSentToast;
  final String authNotConfiguredError;
  final String authServerError;
  final String navDairies;
  final String licenseSummaryTitle;
  final String expiringSoonLicenses;
  final String expiringSoonSubtitle;
  final String allFilterLabel;
  final String manageDairiesTitle;
  final String viewAllDetailsBtn;
  final String dairyDetailsTitle;
  final String searchDairiesHint;
  final String noDairiesMatchFilter;
  final String activeManagersCountLabel;
  final String membersCountLabel;
  final String daysRemainingLabel;
  final String changePasswordTitle;
  final String oldPasswordLabel;
  final String newPasswordLabel;
  final String savePasswordBtn;
  final String passwordChangedSuccess;
  final String wrongOldPasswordError;
  final String weakPasswordError;
  final String samePasswordError;
  final String requiresRecentLoginError;
  final String editManagerTitle;
  final String managerEmailLabel;
  final String managerPasswordLabel;
  final String duplicateManagerEmailError;
  final String managerPasswordLengthError;
  final String managerAccessDisabledError;
  final String managerDisabledTitle;
  final String managerDisabledSubtitle;
  final String deleteDairyBtn;
  final String deleteDairyStep1Title;
  final String deleteDairyStep1Message;
  final String continueBtn;
  final String deleteDairyStep2Title;
  final String deleteDairyStep2Message;
  final String deleteDairyConfirmCheckbox;
  final String deletePermanentlyBtn;
  final String dairyDeletedToast;
  final String fifoLotsLabel;
  final String oldRateActiveNote;
  final String kgPerUnitLabel;
  final String stockQtyUnitsLabel;
  final String ratePerSingleGonLabel;
  final String kgGonUnitSuffix;
  final String dairyNameLabel;
  final String qtyShortLabel;
  final String editMemberAction;
  final String deleteMemberAction;
  final String deleteMemberStep1Title;
  final String deleteMemberStep1Message;
  final String deleteMemberStep2Title;
  final String deleteMemberStep2Message;
  final String deleteMemberConfirmCheckbox;
  final String memberDeletedToast;
  final String memberUpdatedToast;
  final String duplicateMemberIdPrefix;
  final String searchDropdownHint;
  final String searchMemberOrIdHint;
  final String noSearchResultsText;
  final String feedNameLabel;
  final String memberNameLabel;
  final String licenseKeyOrContactAdminNote;
  final String adminNameSectionTitle;
  final String adminNameLabel;
  final String saveNameBtn;
  final String adminNameSavedToast;
  final String feedCategoriesTitle;
  final String manageFeedTypesBtn;
  final String manageFeedTypesTitle;
  final String feedCategoryNameLabel;
  final String editFeedCategoryTitle;
  final String deleteFeedCategoryTitle;
  final String deleteFeedCategoryMessage;
  final String duplicateCategoryError;
  final String feedCategoryAddedToast;
  final String feedCategoryUpdatedToast;
  final String feedCategoryDeletedToast;
  final String deleteManagerAction;
  final String deleteManagerStep1Title;
  final String deleteManagerStep1Message;
  final String deleteManagerStep2Title;
  final String deleteManagerStep2Message;
  final String deleteManagerConfirmCheckbox;
  final String managerDeletedToast;
  final String manageLicenseBtn;
  final String manageLicenseTitle;
  final String generateKeyTooltip;
  final String licenseStatusToggleLabel;
  final String licenseUpdatedToast;
  final String licenseExpiryBeforeIssueError;
  final String paymentCollectionModeLabel;
  final String paymentCollectionMilkBill;
  final String paymentCollectionCashOnly;
  final String paymentCollectionBoth;
  final String changeMusterLabel;
  final String reportHeaderSubtitle;
  final String financialPerformanceSummaryTitle;
  final String feedRegisterTitle;
  final String totalRecordsLabel;
  final String paidMembersLabel;
  final String pendingMembersLabel;
  final String totalBagsLabel;
  final String colSrNo;
  final String colMemberName;
  final String colOpeningCf;
  final String colBagsQty;
  final String colFeedAmount;
  final String colPaidAmount;
  final String colPaymentDate;
  final String colPendingCf;
  final String colStatus;
  final String statusPaidBadge;
  final String statusPendingBadge;
  final String grandTotalLabel;
  final String sharePdfWhatsAppBtn;
  final String memberPeriodMuster;
  final String memberPeriodMonth;
  final String bagsTakenLabel;
  final String deferToNextMusterLabel;
  final String cutInCurrentMusterLabel;
  final String musterPaymentDaysTitle;
  final String musterPaymentDayPrefix;
  final String milkBillCutLabel;
  final String deferredToNextLabel;
  final String addBtn;
  final String confirmActionStep1Title;
  final String confirmActionStep2Title;
  final String confirmActionCheckbox;
  final String backupTileTitle;
  final String backupTileSubtitle;
  final String backupScheduleLabel;
  final String backupWeekly;
  final String backupMonthly;
  final String backupYearly;
  final String backupEmailLabel;
  final String takeBackupNowBtn;
  final String sendEmailBackupBtn;
  final String restoreBackupBtn;
  final String restoreBackupHint;
  final String backupSavedToast;
  final String backupRestoredToast;
  final String backupInvalidToast;
  final String whatsappReceiptSectionTitle;
  final String whatsappSendModeLabel;
  final String whatsappModeOff;
  final String whatsappModeManual;
  final String whatsappModeDirect;
  final String whatsappModeOffDesc;
  final String whatsappModeManualDesc;
  final String whatsappModeDirectDesc;
  final String whatsappAutoApiNote;
  final String whatsappReceiptTitle;
  final String sendWhatsAppBtn;
  final String whatsappOpenedToast;
  final String receiptTotalLabel;
  final String updatedPendingLabel;
  final String doneBtn;
  final String appearanceSectionTitle;
  final String themeColorTitle;
  final String themeColorSubtitle;
  final String applyThemeBtn;
  final String appliedBadgeLabel;
  final String selectedBadgeLabel;
  final String themeAppliedToast;
  final String languageLabel;
  final String themeSkyBlueName;
  final String themeEmeraldName;
  final String themeRoyalIndigoName;
  final String themeBerryRoseName;
  final String themeSunsetAmberName;
  final String themeForestGreenName;
  final String themeOceanTealName;
  final String themePurpleCyanName;
  final String themeMangoBerryName;
  final String themeMidnightGoldName;
  final String themeEmeraldLimeName;
  final String themePlumRoseName;
  final String themeCategoryAll;
  final String themeCategoryStandard;
  final String themeCategoryMix;
  final String tapToChangeThemeHint;
  final String payingNowLabel;
  final String remainingPendingLabel;
  final String accountSettledLabel;
  final String fullAmountChip;
  final String halfAmountChip;
  final String clearChip;
  final String paymentPartialSavedToast;
  final String paymentFullSavedToast;
  final String whatsappWebhookUrlLabel;
  final String whatsappWebhookHint;
  final String whatsappSentDirectlyToast;
  final String accountSectionTitle;
  final String backupSectionTitle;
  final String festivalMsgBtnLabel;
  final String festivalMsgDialogTitle;
  final String smsFestivalMsgDialogTitle;
  final String festivalMsgFieldLabel;
  final String festivalMsgHint;
  final String festivalPresetsLabel;
  final String festivalPreviewLabel;
  final String festivalPlaceholdersHint;
  final String festivalDelayLabel;
  final String festivalSaveTemplateBtn;
  final String festivalTemplateSavedToast;
  final String festivalSendAllBtn;
  final String festivalStartQueueBtn;
  final String festivalStopBtn;
  final String festivalSkipBtn;
  final String festivalOpenNextWhatsAppBtn;
  final String festivalOpenNextSmsBtn;
  final String festivalBanSafeBanner;
  final String festivalNoWebhookBanner;
  final String festivalSmsNoteBanner;
  final String festivalRecipientsSummaryLabel;
  final String festivalSentLabel;
  final String festivalFailedLabel;
  final String festivalSkippedLabel;
  final String festivalCompleteToast;
  final String festivalCancelledToast;
  final String festivalEmptyMessageError;
  final String festivalNoMembersError;
  final String festivalManualQueueInfo;
  final String insecureWebhookWarning;
  final String smsReceiptSectionTitle;
  final String smsModeOffDesc;
  final String smsModeManualDesc;
  final String smsModeDirectDesc;
  final String smsFreeAutoApiNote;
  final String smsWebhookUrlLabel;
  final String smsWebhookHint;
  final String sendSmsBtn;
  final String smsOpenedToast;
  final String smsUnavailableToast;
  final String smsSentDirectlyToast;
  final String bothSentDirectlyToast;
  final String securitySectionTitle;
  final String appLockTitle;
  final String appLockSubtitleSupported;
  final String appLockSubtitleUnsupported;
  final String appLockAuthReasonEnable;
  final String appLockAuthReasonDisable;
  final String appLockAuthReasonUnlock;
  final String appLockEnabledToast;
  final String appLockDisabledToast;
  final String appLockNotAvailableToast;
  final String appLockNotEnrolledToast;
  final String appLockCancelledToast;
  final String appLockLockedOutToast;
  final String appLockFailedToast;
  final String appLockNowBtn;
  final String appLockScreenTitle;
  final String appLockScreenSubtitle;
  final String appLockUnlockBtn;
  final String setStockAlertTitle;
  final String manageStockAlertsTitle;
  final String setAlertChipLabel;
  final String alertAtPrefix;
  final String peakStockPrefix;
  final String stockAlertHelpText;
  final String stockAlertSavedToast;
  final String noFeedsForAlertText;
  final String settleAllPaymentsBtn;
  final String bulkSettleTitle;
  final String selectAllLabel;
  final String clearAllLabel;
  final String fillFullDueLabel;
  final String resetZeroLabel;
  final String showSettledMembersLabel;
  final String cutAmountLabel;
  final String skippedCarryForwardLabel;
  final String fullCutSettledLabel;
  final String partialCutRemainingLabel;
  final String advanceCreditLabel;
  final String selectedMembersCountLabel;
  final String totalCutLabel;
  final String totalRemainingCfLabel;
  final String alsoCloseCycleLabel;
  final String settleAllConfirmTitle;
  final String bulkSettleSuccessToast;
  final String noPendingDuesToSettle;
  final String dueLabelShort;
  final String deferredShortLabel;
  final String bulkSettlementNote;

  String themePresetName(AppThemePreset preset) => switch (preset) {
        AppThemePreset.skyBlue => themeSkyBlueName,
        AppThemePreset.emerald => themeEmeraldName,
        AppThemePreset.royalIndigo => themeRoyalIndigoName,
        AppThemePreset.berryRose => themeBerryRoseName,
        AppThemePreset.sunsetAmber => themeSunsetAmberName,
        AppThemePreset.forestGreen => themeForestGreenName,
        AppThemePreset.oceanTeal => themeOceanTealName,
        AppThemePreset.purpleCyan => themePurpleCyanName,
        AppThemePreset.mangoBerry => themeMangoBerryName,
        AppThemePreset.midnightGold => themeMidnightGoldName,
        AppThemePreset.emeraldLime => themeEmeraldLimeName,
        AppThemePreset.plumRose => themePlumRoseName,
      };

  String whatsappSendModeLabelOf(WhatsAppSendMode mode) => switch (mode) {
        WhatsAppSendMode.off => whatsappModeOff,
        WhatsAppSendMode.manual => whatsappModeManual,
        WhatsAppSendMode.direct => whatsappModeDirect,
      };

  String whatsappSendModeDescOf(WhatsAppSendMode mode) => switch (mode) {
        WhatsAppSendMode.off => whatsappModeOffDesc,
        WhatsAppSendMode.manual => whatsappModeManualDesc,
        WhatsAppSendMode.direct => whatsappModeDirectDesc,
      };

  String smsSendModeLabelOf(SmsSendMode mode) => switch (mode) {
        SmsSendMode.off => whatsappModeOff,
        SmsSendMode.manual => whatsappModeManual,
        SmsSendMode.direct => whatsappModeDirect,
      };

  String smsSendModeDescOf(SmsSendMode mode) => switch (mode) {
        SmsSendMode.off => smsModeOffDesc,
        SmsSendMode.manual => smsModeManualDesc,
        SmsSendMode.direct => smsModeDirectDesc,
      };

  String backupFrequencyLabelOf(BackupFrequency freq) => switch (freq) {
        BackupFrequency.musterWise => backupWeekly,
        BackupFrequency.monthly => backupMonthly,
      };

  String musterPaymentDayLabel(int index) => '$musterPaymentDayPrefix $index';

  String paymentCollectionModeLabelOf(DairyPaymentCollectionMode mode) =>
      switch (mode) {
        DairyPaymentCollectionMode.milkBillDeduction =>
          paymentCollectionMilkBill,
        DairyPaymentCollectionMode.cashOnly => paymentCollectionCashOnly,
        DairyPaymentCollectionMode.both => paymentCollectionBoth,
      };

  String duplicateMemberIdError(String code, String existingName) =>
      '$duplicateMemberIdPrefix $code ($existingName)';

  String feedTypeLabel(FeedType type) => switch (type) {
        FeedType.pellets => feedTypePellets,
        FeedType.mineralMixture => feedTypeMineral,
        FeedType.bypassFat => feedTypeBypassFat,
        FeedType.cottonseedCake => feedTypeCottonseed,
        FeedType.fodderSilage => feedTypeSilage,
      };

  String unitLabel(FeedUnit unit) => switch (unit) {
        FeedUnit.bag50Kg => unitBag50,
        FeedUnit.bag25Kg => unitBag25,
        FeedUnit.kg => unitKg,
        FeedUnit.ton => unitTon,
      };

  String feedUnitDisplay(FeedUnit unit, double unitWeightKg) {
    if (unitWeightKg > 0) {
      final qtyStr = unitWeightKg == unitWeightKg.roundToDouble()
          ? unitWeightKg.round().toString()
          : unitWeightKg.toStringAsFixed(1);
      return '$qtyStr $kgGonUnitSuffix';
    }
    return unitLabel(unit);
  }

  String paymentModeLabelOf(PaymentMode mode) => switch (mode) {
        PaymentMode.cash => modeCash,
        PaymentMode.upi => modeUpi,
        PaymentMode.bankTransfer => modeBank,
        PaymentMode.adjustment => modeAdjustment,
      };

  String licenseStatusLabel(LicenseStatus status) => switch (status) {
        LicenseStatus.active => licenseActiveLabel,
        LicenseStatus.expired => licenseExpired1YrLabel,
      };

  String musterHalfLabel(MusterHalf half) => switch (half) {
        MusterHalf.firstHalf => firstHalfLabel,
        MusterHalf.secondHalf => secondHalfLabel,
        MusterHalf.firstTen => firstTenLabel,
        MusterHalf.secondTen => secondTenLabel,
        MusterHalf.thirdTen => thirdTenLabel,
      };

  String navMusterFor(MusterFrequency frequency) => switch (frequency) {
        MusterFrequency.days15 => navMuster,
        MusterFrequency.days10 => navMuster10Day,
      };

  String activeMusterCycleFor(MusterFrequency frequency) => switch (frequency) {
        MusterFrequency.days15 => activeMusterCycle,
        MusterFrequency.days10 => activeMuster10DayCycle,
      };

  String musterCycleBadgeFor(MusterFrequency frequency) => switch (frequency) {
        MusterFrequency.days15 => muster15DayBadge,
        MusterFrequency.days10 => muster10DayBadge,
      };

  String musterLedgerTitleFor(MusterFrequency frequency) => switch (frequency) {
        MusterFrequency.days15 => musterLedgerTitle,
        MusterFrequency.days10 => muster10DayLedgerTitle,
      };

  String settleAndStartNextCycleFor(MusterFrequency frequency) =>
      switch (frequency) {
        MusterFrequency.days15 => settleAndStartNextCycle,
        MusterFrequency.days10 => settleAndStartNext10DayCycle,
      };

  String settleConfirmTitleFor(MusterFrequency frequency) => switch (frequency) {
        MusterFrequency.days15 => settleConfirmTitle,
        MusterFrequency.days10 => settle10DayConfirmTitle,
      };

  String settleConfirmMessageFor(MusterFrequency frequency) =>
      switch (frequency) {
        MusterFrequency.days15 => settleConfirmMessage,
        MusterFrequency.days10 => settle10DayConfirmMessage,
      };

  String cycleSettledSuccessFor(MusterFrequency frequency) =>
      switch (frequency) {
        MusterFrequency.days15 => cycleSettledSuccess,
        MusterFrequency.days10 => cycleSettledSuccess10Day,
      };

  String musterFrequencyLabel(MusterFrequency frequency) => switch (frequency) {
        MusterFrequency.days15 => musterOption15Days,
        MusterFrequency.days10 => musterOption10Days,
      };

  String musterStatusLabel(MusterStatus status) => switch (status) {
        MusterStatus.active => statusActive,
        MusterStatus.settled => statusSettled,
      };

  String licenseErrorText(LicenseKeyError error) => switch (error) {
        LicenseKeyError.empty => licenseEmptyError,
        LicenseKeyError.invalidFormat => licenseInvalidError,
      };

  String loginErrorText(LoginError error, UserRole role) => switch (error) {
        LoginError.emptyEmail => loginEmptyEmailError,
        LoginError.invalidEmailFormat => loginInvalidEmailError,
        LoginError.emptyPassword => loginEmptyPasswordError,
        LoginError.invalidCredentials => role == UserRole.superAdmin
            ? loginInvalidAdminError
            : loginInvalidManagerError,
        LoginError.managerAccessDisabled => managerAccessDisabledError,
        LoginError.wrongOldPassword => wrongOldPasswordError,
        LoginError.weakPassword => weakPasswordError,
        LoginError.samePassword => samePasswordError,
        LoginError.requiresRecentLogin => requiresRecentLoginError,
        LoginError.authNotConfigured => authNotConfiguredError,
        LoginError.networkOrServerError => authServerError,
      };
}

class StringsProvider {
  static AppStrings of(AppLanguage language) => switch (language) {
        AppLanguage.english => _english,
        AppLanguage.marathi => _marathi,
      };

  static const _english = AppStrings(
    appTitle: 'DairyBook',
    navDashboard: 'Home',
    navFeed: 'Feed Stock',
    navMuster: '15-Day Muster',
    navAdmin: 'SaaS Admin',
    roleSuperAdmin: 'Super Admin',
    roleManager: 'Dairy Manager',
    switchRoleOrTenant: 'Switch Role / Dairy',
    selectRoleAndDairy: 'Select Role & Dairy Tenant',
    crossDairyControlDesc: 'Cross-dairy tenants, managers & 1-year license control',
    lightMode: 'Light',
    darkMode: 'Dark',
    activeMusterCycle: 'Active 15-Day Muster',
    muster15DayBadge: '15-Day Cycle',
    firstHalfLabel: '1st–15th',
    secondHalfLabel: '16th–End',
    statusActive: 'Active',
    statusSettled: 'Settled',
    totalFeedIssued: 'Feed Issued',
    paymentsReceived: 'Payments Received',
    netPendingCarryForward: 'Pending / C/F',
    openingCarryForward: 'Opening C/F',
    totalStockValue: 'Stock Value',
    lowStockAlerts: 'Low Stock Alerts',
    allStockHealthy: 'All feed stocks are at healthy levels.',
    quickActions: 'Quick Actions',
    issueFeedAction: 'Issue Feed',
    recordPaymentAction: 'Record Payment',
    restockAction: 'Restock',
    addFeedTypeAction: 'Add Feed',
    addFarmerAction: 'Add Farmer',
    recentFeedLedger: 'Recent Feed Ledger',
    feedHishobTitle: 'Feed Distribution & Stock',
    remainingStock: 'Remaining Stock',
    ratePerUnit: 'Rate',
    lowStockBadge: 'Low Stock',
    allFeedsFilter: 'All',
    feedCatalogAndStock: 'Feed Inventory',
    issuanceHistory: 'Feed Issue Ledger',
    noFeedIssuesYet: 'No feed issued in this cycle yet.',
    musterLedgerTitle: '15-Day Payment Muster',
    selectMusterCycle: 'Muster Period',
    settleAndStartNextCycle: 'Close & Next 15-Day Muster',
    settleConfirmTitle: 'Close Current 15-Day Muster?',
    settleConfirmMessage:
        'Pending balances will carry forward automatically to the next 15-day cycle.',
    feedTakenInCycle: 'Feed Taken',
    settledBadge: 'Settled',
    viewDetailedHishob: 'View Statement',
    detailedHishobTitle: 'Member Account Statement',
    paymentHistory: 'Payment History',
    noPaymentsInCycle: 'No payments recorded in this cycle.',
    selectFarmer: 'Select Farmer / Group',
    selectFeedItem: 'Select Feed Item',
    quantityLabel: 'Quantity',
    estimatedTotal: 'Total Cost',
    notesOptional: 'Notes (optional)',
    amountLabel: 'Amount (₹)',
    paymentModeLabel: 'Payment Mode',
    saveEntry: 'Save',
    cancel: 'Cancel',
    confirm: 'Confirm',
    availableStockPrefix: 'Available:',
    addStockQtyLabel: 'Add Quantity',
    newRateOptionalLabel: 'Updated Rate ₹ (optional)',
    feedNameEnLabel: 'Feed Name (English)',
    feedNameMrLabel: 'Feed Name (Marathi)',
    feedCategoryLabel: 'Feed Category',
    unitLabelText: 'Unit',
    lowStockThresholdLabel: 'Low Stock Alert At',
    farmerNameEnLabel: 'Farmer / Group Name (English)',
    farmerNameMrLabel: 'Farmer / Group Name (Marathi)',
    cattleGroupCodeLabel: 'Group Code (e.g. GRP-105)',
    phoneLabel: 'Phone Number',
    superAdminHeader: 'Multi Tenant Dairy Control',
    totalDairies: 'Dairies',
    activeLicenses: 'Active Licenses',
    expiredLicenses: 'Expired',
    crossDairyStockValue: 'Total Stock (All)',
    crossDairyPendingDues: 'Total Dues (All)',
    createDairyTenant: 'Add New Dairy',
    dairyNameEnLabel: 'Dairy Name (English)',
    dairyNameMrLabel: 'Dairy Name (Marathi)',
    locationLabel: 'Village / Taluka / City',
    initialManagerNameLabel: 'Primary Manager Name',
    manageManagers: 'Managers',
    addManager: 'Add Manager',
    managerNameLabel: 'Manager Full Name',
    activeStatus: 'Active',
    inactiveStatus: 'Disabled',
    licenseManagement: '1-Year Software License',
    licenseSimulatorLabel: 'License State Simulator',
    licenseActiveLabel: 'Active (1-Year Valid)',
    licenseExpired1YrLabel: 'Expired (1 Year Completed)',
    issueDateLabel: 'Issued',
    expiryDateLabel: 'Expires',
    licenseKeyLabel: 'Key',
    openInManagerMode: 'Open Manager View',
    previewLockScreen: 'Test Lock Screen',
    licenseExpiredTitle: '1-Year Software License Expired',
    licenseExpiredSubtitle:
        'Operational screens are locked for this dairy tenant. Enter a valid activation key to unlock and extend validity by 1 year.',
    enterLicenseKeyHint: 'Enter License Key (XXXX-XXXX-XXX)',
    activateLicenseBtn: 'Activate License',
    licenseEmptyError: 'Please enter a license key.',
    licenseInvalidError: 'Invalid key format. Use XXXX-XXXX-XXX.',
    licenseActivatedToast: 'License activated! Extended by 1 year.',
    switchToSuperAdminEscape: 'Back to Super Admin',
    feedTypePellets: 'Feed Pellets',
    feedTypeMineral: 'Mineral Mix',
    feedTypeBypassFat: 'Bypass Fat',
    feedTypeCottonseed: 'Cottonseed Cake',
    feedTypeSilage: 'Fodder / Silage',
    unitBag50: '50kg Bag',
    unitBag25: '25kg Bag',
    unitKg: 'kg',
    unitTon: 'Ton',
    modeCash: 'Cash',
    modeUpi: 'UPI',
    modeBank: 'Bank',
    modeAdjustment: 'Adjustment',
    stockInsufficientError: 'Insufficient stock available.',
    invalidInputError: 'Please enter valid values.',
    entrySavedSuccess: 'Saved successfully.',
    tenantCreatedSuccess: 'Dairy tenant created.',
    cycleSettledSuccess: 'New 15-day muster cycle started.',
    cycleSettledSuccess10Day: 'New 10-day muster cycle started.',
    loginTitle: 'Sign In',
    loginSubtitle: 'Sign in to your dairy management account',
    selectRoleLabel: 'Select Role',
    emailLabel: 'Email Address',
    passwordLabel: 'Password',
    signInButton: 'Sign In',
    logoutTooltip: 'Logout',
    loginEmptyEmailError: 'Please enter your email address.',
    loginInvalidEmailError: 'Please enter a valid email address.',
    loginEmptyPasswordError: 'Please enter your password.',
    loginInvalidAdminError: 'Invalid Super Admin email or password.',
    loginInvalidManagerError: 'Invalid Dairy Manager email or password.',
    switchAccountSignOut: 'Sign Out to Switch Role',
    navSettings: 'Settings',
    navMuster10Day: '10-Day Muster',
    activeMuster10DayCycle: 'Active 10-Day Muster',
    muster10DayBadge: '10-Day Cycle',
    muster10DayLedgerTitle: '10-Day Payment Muster',
    settleAndStartNext10DayCycle: 'Close & Next 10-Day Muster',
    settle10DayConfirmTitle: 'Close Current 10-Day Muster?',
    settle10DayConfirmMessage:
        'Pending balances will carry forward automatically to the next 10-day cycle.',
    firstTenLabel: '1st–10th',
    secondTenLabel: '11th–20th',
    thirdTenLabel: '21st–End',
    settingsTitle: 'Dairy & Muster Settings',
    settingsSubtitle: 'Manage owner/manager info and monthly muster schedule',
    ownerOrManagerNameLabel: 'Owner / Manager Name',
    contactNumberLabel: 'Contact No.',
    musterScheduleLabel: 'Muster Schedule (Per Month)',
    musterOption15Days: '15 Days (2 Musters / Month)',
    musterOption10Days: '10 Days (3 Musters / Month)',
    musterBreakdownTitle: 'Monthly Muster Dates',
    muster15DayBreakdown:
        '• Muster 1: 1st – 15th\n• Muster 2: 16th – 28 / 29 / 30 / 31 (Month End)',
    muster10DayBreakdown:
        '• Muster 1: 1st – 10th\n• Muster 2: 11th – 20th\n• Muster 3: 21st – 28 / 29 / 30 / 31 (Month End)',
    saveSettingsBtn: 'Save Settings',
    settingsSavedSuccess: 'Settings saved successfully.',
    navMembers: 'Members',
    membersTitle: 'Dairy Members',
    addMemberAction: 'Add Member',
    memberIdLabel: 'Member ID',
    memberNameEnLabel: 'Member Name (English)',
    memberNameMrLabel: 'Member Name (Marathi)',
    whatsappNoLabel: 'WhatsApp No.',
    viewProfileBtn: 'View Profile',
    memberProfileTitle: 'Member Profile',
    searchMembersHint: 'Search by name, Member ID, or WhatsApp no.',
    noMembersYet: 'No members added yet.',
    feedSummaryByItemTitle: 'Feed Under Member Name (Item-wise)',
    totalFeedAllTimeLabel: 'Total Feed (All Cycles)',
    totalPaidAllTimeLabel: 'Total Paid (All Cycles)',
    currentMusterStatusLabel: 'Active Muster Balance',
    allFeedEntriesTitle: 'All Feed Issued',
    allPaymentEntriesTitle: 'All Payments Received',
    navReports: 'Reports',
    reportsTitle: 'Dairy Feed Reports',
    reportTypeMuster: 'Muster',
    reportTypeMonth: 'Month',
    reportTypeYear: 'Year',
    reportTypeDateRange: 'Dates',
    customDateRangeTitle: 'Date to Date',
    selectDateRangeLabel: 'Select Date to Date',
    choosePeriodSubtitle: 'Choose a muster cycle or custom date range',
    musterTabLabel: 'Muster Cycles',
    fromDateLabel: 'From Date',
    toDateLabel: 'To Date',
    applyRangeBtn: 'Apply Range',
    openCalendarBtn: 'Pick on Calendar',
    quickPresetsLabel: 'Quick Select',
    presetToday: 'Today',
    presetLast7Days: 'Last 7 Days',
    presetLast15Days: 'Last 15 Days',
    presetLast30Days: 'Last 30 Days',
    presetThisMonth: 'This Month',
    presetLastMonth: 'Last Month',
    daysSelectedSuffix: 'days selected',
    singleDaySelectedLabel: '1 day selected',
    invalidDateRangeError: 'End date must be on or after start date.',
    noEntriesInRangeHint:
        'Showing all members; no feed or payment entries found in this range.',
    selectYearLabel: 'Select Year',
    selectMonthLabel: 'Select Month',
    viewPrintReportBtn: 'View & Print',
    shareWhatsAppBtn: 'Share WhatsApp',
    shareHishobWhatsAppBtn: 'Share Statement on WhatsApp',
    copyReportBtn: 'Copy',
    printReportBtn: 'Print',
    reportPreviewTitle: 'Printable Report',
    reportCopiedToast: 'Report copied to clipboard.',
    whatsappUnavailableToast:
        'Could not open WhatsApp. Report copied to clipboard.',
    memberBreakdownTitle: 'Member-wise Report',
    paidShortLabel: 'Paid',
    pendingShortLabel: 'Pending',
    feedShortLabel: 'Feed',
    forgotPasswordBtn: 'Forgot Password?',
    resetPasswordTitle: 'Reset Password',
    resetPasswordSubtitle:
        'Enter your registered email address to receive a password reset link.',
    sendResetLinkBtn: 'Send Reset Link',
    resetLinkSentToast: 'Password reset link sent to',
    authNotConfiguredError:
        'Enable Email/Password sign-in in Firebase Console → Authentication first.',
    authServerError: 'Authentication error. Please try again.',
    navDairies: 'Dairies',
    licenseSummaryTitle: 'License & Dairy Overview',
    expiringSoonLicenses: 'Expiring Soon',
    expiringSoonSubtitle: 'Within 30 days',
    allFilterLabel: 'All',
    manageDairiesTitle: 'Manage Dairies',
    viewAllDetailsBtn: 'View All',
    dairyDetailsTitle: 'Dairy Details',
    searchDairiesHint: 'Search by dairy name or location',
    noDairiesMatchFilter: 'No dairies match this filter.',
    activeManagersCountLabel: 'Active Managers',
    membersCountLabel: 'Members',
    daysRemainingLabel: 'days left',
    changePasswordTitle: 'Change Your Password',
    oldPasswordLabel: 'Enter Old Password',
    newPasswordLabel: 'Enter New Password',
    savePasswordBtn: 'Save Password',
    passwordChangedSuccess:
        'Password changed successfully. Use your new password on next login.',
    wrongOldPasswordError: 'Old password is incorrect.',
    weakPasswordError: 'New password must be at least 6 characters.',
    samePasswordError: 'New password must be different from old password.',
    requiresRecentLoginError:
        'Please log out and sign in again before changing password.',
    editManagerTitle: 'Edit Manager',
    managerEmailLabel: 'Manager Email Address',
    managerPasswordLabel: 'Manager Password',
    duplicateManagerEmailError:
        'This email is already assigned to another manager.',
    managerPasswordLengthError:
        'Manager password must be at least 4 characters.',
    managerAccessDisabledError:
        'Your manager access has been disabled by Super Admin.',
    managerDisabledTitle: 'Manager Access Disabled',
    managerDisabledSubtitle:
        'Your access to this dairy dashboard has been turned off by the Super Admin. Please contact your administrator.',
    deleteDairyBtn: 'Delete Dairy',
    deleteDairyStep1Title: 'Delete Dairy?',
    deleteDairyStep1Message:
        'Are you sure you want to remove this dairy? All managers, members, feed stock, musters, and payments under this dairy will be deleted.',
    continueBtn: 'Continue',
    deleteDairyStep2Title: 'Final Confirmation',
    deleteDairyStep2Message:
        'This action cannot be undone. Confirm permanent deletion below.',
    deleteDairyConfirmCheckbox:
        'I understand all data for this dairy will be permanently deleted.',
    deletePermanentlyBtn: 'Delete Permanently',
    dairyDeletedToast: 'Dairy deleted successfully.',
    fifoLotsLabel: 'Stock Lots (Old → New Rate)',
    oldRateActiveNote:
        'Existing stock sells at the old rate first; new rate applies once old stock finishes.',
    kgPerUnitLabel: 'Weight per Bag (kg)',
    stockQtyUnitsLabel: 'Quantity (No. of Bags)',
    ratePerSingleGonLabel: 'Rate per Single Bag (₹)',
    kgGonUnitSuffix: 'kg Bag',
    dairyNameLabel: 'Dairy Name',
    qtyShortLabel: 'Qty',
    editMemberAction: 'Edit Member',
    deleteMemberAction: 'Delete Member',
    deleteMemberStep1Title: 'Delete Member?',
    deleteMemberStep1Message:
        'Are you sure you want to delete this member? All feed entries and payments under this member will also be removed.',
    deleteMemberStep2Title: 'Final Confirmation',
    deleteMemberStep2Message:
        'This action cannot be undone. Confirm permanent member deletion below.',
    deleteMemberConfirmCheckbox:
        'I understand this member and all their records will be permanently deleted.',
    memberDeletedToast: 'Member deleted successfully.',
    memberUpdatedToast: 'Member updated successfully.',
    duplicateMemberIdPrefix: 'Member ID already exists:',
    searchDropdownHint: 'Search...',
    searchMemberOrIdHint: 'Search by Member ID (e.g. M-12) or name...',
    noSearchResultsText: 'No matching results found.',
    feedNameLabel: 'Feed Name',
    memberNameLabel: 'Member Name',
    licenseKeyOrContactAdminNote:
        'Please enter a license key or please contact your Admin: 7666084107, 9604231760',
    adminNameSectionTitle: 'Admin Name',
    adminNameLabel: 'Name',
    saveNameBtn: 'Save Name',
    adminNameSavedToast: 'Admin name updated successfully.',
    feedCategoriesTitle: 'Feed Types',
    manageFeedTypesBtn: 'Manage Types',
    manageFeedTypesTitle: 'Manage Feed Types',
    feedCategoryNameLabel: 'Feed Type Name',
    editFeedCategoryTitle: 'Edit Feed Type',
    deleteFeedCategoryTitle: 'Delete Feed Type?',
    deleteFeedCategoryMessage:
        'Remove this feed type from the category list? Existing feed stock records will remain intact.',
    duplicateCategoryError: 'This feed type already exists.',
    feedCategoryAddedToast: 'Feed type added.',
    feedCategoryUpdatedToast: 'Feed type updated.',
    feedCategoryDeletedToast: 'Feed type deleted.',
    deleteManagerAction: 'Delete Manager',
    deleteManagerStep1Title: 'Delete Manager? (Step 1 of 2)',
    deleteManagerStep1Message:
        'Removing this manager will revoke their access to this dairy immediately.',
    deleteManagerStep2Title: 'Confirm Manager Removal (Step 2 of 2)',
    deleteManagerStep2Message:
        'This action cannot be undone. Confirm that you want to permanently remove this manager.',
    deleteManagerConfirmCheckbox:
        'I understand and want to permanently delete this manager.',
    managerDeletedToast: 'Manager deleted successfully.',
    manageLicenseBtn: 'Manage',
    manageLicenseTitle: 'Manage License',
    generateKeyTooltip: 'Generate New Key',
    licenseStatusToggleLabel: 'License Status',
    licenseUpdatedToast: 'License updated successfully.',
    licenseExpiryBeforeIssueError: 'Expiry date must be on or after issue date.',
    paymentCollectionModeLabel: 'Feed Payment Collection Mode',
    paymentCollectionMilkBill: 'Deduct from Milk Bill',
    paymentCollectionCashOnly: 'Cash / UPI',
    paymentCollectionBoth: 'Both (Milk Bill & Cash / UPI)',
    changeMusterLabel: 'Change Muster',
    reportHeaderSubtitle: 'Dairy Feed Management • Register & Accounting',
    financialPerformanceSummaryTitle: '1. FINANCIAL PERFORMANCE SUMMARY',
    feedRegisterTitle: '2. FEED REGISTER',
    totalRecordsLabel: 'Total Records',
    paidMembersLabel: 'Paid',
    pendingMembersLabel: 'Pending',
    totalBagsLabel: 'Total Bags',
    colSrNo: '#',
    colMemberName: 'MEMBER NAME',
    colOpeningCf: 'OPENING C/F',
    colBagsQty: 'BAGS / QTY',
    colFeedAmount: 'FEED AMOUNT',
    colPaidAmount: 'PAID AMOUNT',
    colPaymentDate: 'PAYMENT DATE',
    colPendingCf: 'PENDING / C/F',
    colStatus: 'STATUS',
    statusPaidBadge: 'PAID',
    statusPendingBadge: 'PENDING',
    grandTotalLabel: 'Grand Total',
    sharePdfWhatsAppBtn: 'Share PDF',
    memberPeriodMuster: 'Muster',
    memberPeriodMonth: 'Month',
    bagsTakenLabel: 'Bags / Qty Taken',
    deferToNextMusterLabel: 'Cut in Next Muster',
    cutInCurrentMusterLabel: 'Cut in This Muster',
    musterPaymentDaysTitle: 'Milk Bill Payment Dates (Day of Month)',
    musterPaymentDayPrefix: 'Muster Payment Day',
    milkBillCutLabel: 'Milk Bill Cut',
    deferredToNextLabel: 'Deferred to Next Muster',
    addBtn: 'Add',
    confirmActionStep1Title: 'Verify Details (Step 1 of 2)',
    confirmActionStep2Title: 'Final Confirmation (Step 2 of 2)',
    confirmActionCheckbox: 'I have verified the details and want to proceed.',
    backupTileTitle: 'Backup',
    backupTileSubtitle: 'Muster-wise / Monthly cloud backup',
    backupScheduleLabel: 'Backup Strategy',
    backupWeekly: 'Muster-wise',
    backupMonthly: 'Monthly',
    backupYearly: 'Yearly',
    backupEmailLabel: 'Google Drive Email',
    takeBackupNowBtn: 'Connect & Backup',
    sendEmailBackupBtn: 'Send to Email',
    restoreBackupBtn: 'Restore from Backup',
    restoreBackupHint: 'Paste full backup JSON here to restore all records',
    backupSavedToast: 'Full database backup exported & saved.',
    backupRestoredToast: 'Database restored successfully from backup.',
    backupInvalidToast: 'Invalid backup file or JSON format.',
    whatsappReceiptSectionTitle: 'WhatsApp Feed Receipt',
    whatsappSendModeLabel: 'On Bag / Feed Sale',
    whatsappModeOff: 'Off',
    whatsappModeManual: 'Manual Send',
    whatsappModeDirect: 'Direct Send',
    whatsappModeOffDesc:
        'Do not open WhatsApp or show a receipt prompt after saving a sale.',
    whatsappModeManualDesc:
        'Shows a receipt confirmation with a "Send WhatsApp" button after each sale.',
    whatsappModeDirectDesc:
        'Sends automatically via the free local script and keeps you inside the app. If offline, opens the pre-filled WhatsApp chat.',
    whatsappAutoApiNote:
        'Uses Android Accessibility auto-send to open WhatsApp, press Send, and return to DairyBook automatically.',
    whatsappReceiptTitle: 'Feed Purchase Receipt',
    sendWhatsAppBtn: 'Send WhatsApp',
    whatsappOpenedToast: 'WhatsApp opened with receipt ready to send.',
    receiptTotalLabel: 'Total Amount',
    updatedPendingLabel: 'Updated Pending Balance',
    doneBtn: 'Done',
    appearanceSectionTitle: 'Appearance & Theme',
    themeColorTitle: 'App Color Theme',
    themeColorSubtitle: 'Tap a UI preview below, then press Apply Theme',
    applyThemeBtn: 'Apply Theme',
    appliedBadgeLabel: 'Active',
    selectedBadgeLabel: 'Selected',
    themeAppliedToast: 'App theme applied:',
    languageLabel: 'Language',
    themeSkyBlueName: 'Sky Blue',
    themeEmeraldName: 'Dairy Emerald',
    themeRoyalIndigoName: 'Royal Indigo',
    themeBerryRoseName: 'Berry Rose',
    themeSunsetAmberName: 'Sunset Amber',
    themeForestGreenName: 'Forest Green',
    themeOceanTealName: 'Ocean Teal',
    themePurpleCyanName: 'Purple Cyan',
    themeMangoBerryName: 'Mango Berry',
    themeMidnightGoldName: 'Midnight Gold',
    themeEmeraldLimeName: 'Emerald Lime',
    themePlumRoseName: 'Plum Rose',
    themeCategoryAll: 'All (12)',
    themeCategoryStandard: 'Standard (6)',
    themeCategoryMix: 'Mix Colors (6)',
    tapToChangeThemeHint: 'Tap to view & change',
    payingNowLabel: 'Paying Now',
    remainingPendingLabel: 'Remaining on Account',
    accountSettledLabel: 'Account Fully Paid',
    fullAmountChip: 'Full',
    halfAmountChip: 'Half',
    clearChip: 'Clear',
    paymentPartialSavedToast: 'Payment saved! Remaining pending:',
    paymentFullSavedToast: 'Payment saved! Account fully settled.',
    whatsappWebhookUrlLabel: 'Direct Send Script / Webhook URL (Optional)',
    whatsappWebhookHint:
        'Paste your Cloud Function / WhatsApp Business API URL to send silently & stay inside the app.',
    whatsappSentDirectlyToast: 'WhatsApp receipt sent directly!',
    accountSectionTitle: 'Account & Backup',
    backupSectionTitle: 'Data Backup',
    festivalMsgBtnLabel: 'Festival Msg',
    festivalMsgDialogTitle: 'Festival WhatsApp Message (Marathi)',
    smsFestivalMsgDialogTitle: 'Festival SMS Message (Marathi)',
    festivalMsgFieldLabel: 'Marathi Festival Message',
    festivalMsgHint:
        'Edit once per festival. Use {name} and {dairy} to personalize every message safely.',
    festivalPresetsLabel: 'Quick Festival Templates',
    festivalPreviewLabel: 'Live Preview',
    festivalPlaceholdersHint: 'Tap to insert: {name} member, {dairy} dairy',
    festivalDelayLabel: 'Safe gap between each message',
    festivalSaveTemplateBtn: 'Save Msg',
    festivalTemplateSavedToast: 'Festival message saved.',
    festivalSendAllBtn: 'Send Auto One-by-One',
    festivalStartQueueBtn: 'Open One-by-One Queue',
    festivalStopBtn: 'Stop',
    festivalSkipBtn: 'Skip',
    festivalOpenNextWhatsAppBtn: 'Open WhatsApp & Next',
    festivalOpenNextSmsBtn: 'Open SMS & Next',
    festivalBanSafeBanner:
        'Ban-Safe Mode: Sends strictly one by one with safe delay + jitter, skips invalid/duplicate numbers, and personalizes {name} for every member.',
    festivalNoWebhookBanner:
        'Enable auto-send permission in Settings to send automatically, or use the safe one-by-one queue below.',
    festivalSmsNoteBanner:
        'Free background SMS via your Android SIM card (SEND_SMS permission). Note: Indian TRAI limits SIM SMS to 100/day.',
    festivalRecipientsSummaryLabel: 'Ready',
    festivalSentLabel: 'Sent',
    festivalFailedLabel: 'Failed',
    festivalSkippedLabel: 'Skipped',
    festivalCompleteToast: 'Festival broadcast finished!',
    festivalCancelledToast: 'Broadcast stopped.',
    festivalEmptyMessageError: 'Please write a festival message first.',
    festivalNoMembersError: 'No valid member phone numbers found.',
    festivalManualQueueInfo:
        'Tap to open each member\'s pre-filled message safely one by one, press Send in the app, then return for the next member.',
    insecureWebhookWarning:
        'Use an HTTPS URL (http:// is allowed only for localhost testing).',
    smsReceiptSectionTitle: 'SMS Feed Receipt',
    smsModeOffDesc:
        'Do not open SMS or show an SMS option after saving a sale.',
    smsModeManualDesc:
        'Shows a "Send SMS" option inside the receipt confirmation after each sale.',
    smsModeDirectDesc:
        'Sends automatically via the free local script and keeps you inside the app. If offline, opens your SMS app pre-filled.',
    smsFreeAutoApiNote:
        'Uses Android SIM permission (SEND_SMS) to send free SMS silently in the background.',
    smsWebhookUrlLabel: 'SMS Gateway / Webhook URL (Optional)',
    smsWebhookHint:
        'Paste your Fast2SMS / MSG91 Cloud Function URL for silent background SMS on Web & Android.',
    sendSmsBtn: 'Send SMS',
    smsOpenedToast: 'SMS app opened with receipt ready to send.',
    smsUnavailableToast: 'Could not open SMS app. Receipt copied to clipboard.',
    smsSentDirectlyToast: 'SMS receipt sent directly!',
    bothSentDirectlyToast: 'Receipt sent via WhatsApp & SMS!',
    securitySectionTitle: 'Security & App Lock',
    appLockTitle: 'Device Lock (PIN / Fingerprint / Face)',
    appLockSubtitleSupported:
        'Unlock DairyBook using your phone password, PIN, pattern, fingerprint, or face.',
    appLockSubtitleUnsupported:
        'Supported on Android/iOS mobile app (not supported in web browsers).',
    appLockAuthReasonEnable:
        'Verify your phone password, fingerprint, or face to turn on App Lock.',
    appLockAuthReasonDisable:
        'Verify your phone password, fingerprint, or face to turn off App Lock.',
    appLockAuthReasonUnlock:
        'Unlock DairyBook with your phone password, fingerprint, or face.',
    appLockEnabledToast: 'App Lock enabled! Use Fingerprint / Face / PIN to open.',
    appLockDisabledToast: 'App Lock disabled.',
    appLockNotAvailableToast:
        'Device lock is not available here. Use the Android/iOS app with screen lock enabled.',
    appLockNotEnrolledToast:
        'Set up a PIN, pattern, fingerprint, or face lock in your phone Settings first.',
    appLockCancelledToast: 'Verification cancelled.',
    appLockLockedOutToast: 'Too many attempts. Try again in a moment.',
    appLockFailedToast: 'Verification failed. Please try again.',
    appLockNowBtn: 'Lock App Now',
    appLockScreenTitle: 'DairyBook Locked',
    appLockScreenSubtitle:
        'Verify using your phone PIN, pattern, password, fingerprint, or face to continue.',
    appLockUnlockBtn: 'Unlock App',
    setStockAlertTitle: 'Set Stock Alert',
    manageStockAlertsTitle: 'Set Stock Alerts',
    setAlertChipLabel: 'Set Alert',
    alertAtPrefix: 'Alert ≤',
    peakStockPrefix: 'Peak:',
    stockAlertHelpText:
        'Bar uses your theme color while stock is above this level and turns red only when stock hits or drops below it. Set 0 to alert only when out of stock.',
    stockAlertSavedToast: 'Stock alert updated!',
    noFeedsForAlertText: 'Add a feed item first to set stock alerts.',
    settleAllPaymentsBtn: 'Settle All Payments',
    bulkSettleTitle: 'All-in-One Payment Settlement',
    selectAllLabel: 'Select All',
    clearAllLabel: 'Clear All',
    fillFullDueLabel: 'Fill Full',
    resetZeroLabel: 'Set 0',
    showSettledMembersLabel: 'Show Settled',
    cutAmountLabel: 'Cut / Pay (₹)',
    skippedCarryForwardLabel: 'Skipped • C/F',
    fullCutSettledLabel: 'Full Cut • Settled (₹0)',
    partialCutRemainingLabel: 'Partial • C/F',
    advanceCreditLabel: 'Advance Credit:',
    selectedMembersCountLabel: 'Selected',
    totalCutLabel: 'Total Cut',
    totalRemainingCfLabel: 'Remaining C/F',
    alsoCloseCycleLabel: 'Also close current muster & start next cycle',
    settleAllConfirmTitle: 'Confirm Bulk Settlement',
    bulkSettleSuccessToast: 'Bulk settlement completed!',
    noPendingDuesToSettle: 'All member dues are already settled!',
    dueLabelShort: 'Due',
    deferredShortLabel: 'Deferred',
    bulkSettlementNote: 'Bulk settlement',
  );

  static const _marathi = AppStrings(
    appTitle: 'डेअरीबुक',
    navDashboard: 'मुख्यपृष्ठ',
    navFeed: 'खाद्य साठा',
    navMuster: '१५-दिवस मस्टर',
    navAdmin: 'सुपर अ‍ॅडमिन',
    roleSuperAdmin: 'सुपर अ‍ॅडमिन',
    roleManager: 'डेअरी मॅनेजर',
    switchRoleOrTenant: 'भूमिका / डेअरी बदला',
    selectRoleAndDairy: 'भूमिका व डेअरी निवडा',
    crossDairyControlDesc: 'सर्व डेअरी टेनंट, मॅनेजर व १-वर्ष लायसन्स नियंत्रण',
    lightMode: 'लाइट',
    darkMode: 'डार्क',
    activeMusterCycle: 'सक्रिय १५-दिवसीय मस्टर',
    muster15DayBadge: '१५-दिवस सायकल',
    firstHalfLabel: '१ ते १५',
    secondHalfLabel: '१६ ते महिनाअखेर',
    statusActive: 'सक्रिय',
    statusSettled: 'पूर्ण (बंद)',
    totalFeedIssued: 'दिलेले पशुखाद्य',
    paymentsReceived: 'जमा रक्कम',
    netPendingCarryForward: 'बाकी / पुढे नेलेले',
    openingCarryForward: 'मागील बाकी',
    totalStockValue: 'साठा किंमत',
    lowStockAlerts: 'कमी साठा सूचना',
    allStockHealthy: 'सर्व पशुखाद्य साठा पुरेसा आहे.',
    quickActions: 'त्वरित नोंदी',
    issueFeedAction: 'खाद्य द्या',
    recordPaymentAction: 'जमा नोंदवा',
    restockAction: 'साठा वाढवा',
    addFeedTypeAction: 'नवीन खाद्य',
    addFarmerAction: 'नवीन सभासद',
    recentFeedLedger: 'अलीकडील पशुखाद्य हिशोब',
    feedHishobTitle: 'पशुखाद्य वाटप व साठा',
    remainingStock: 'शिल्लक साठा',
    ratePerUnit: 'दर',
    lowStockBadge: 'कमी साठा',
    allFeedsFilter: 'सर्व',
    feedCatalogAndStock: 'पशुखाद्य साठा',
    issuanceHistory: 'पशुखाद्य हिशोब नोंदवही',
    noFeedIssuesYet: 'या मस्टरमध्ये अद्याप खाद्य नोंद नाही.',
    musterLedgerTitle: '१५-दिवसीय पेमेंट मस्टर',
    selectMusterCycle: 'मस्टर कालावधी',
    settleAndStartNextCycle: 'बंद करून पुढील १५-दिवस मस्टर सुरू करा',
    settleConfirmTitle: 'सध्याचे १५-दिवस मस्टर बंद करायचे का?',
    settleConfirmMessage:
        'शिल्लक रक्कम पुढील १५-दिवसीय मस्टरमध्ये आपोआप पुढे (Carry-Forward) जाईल.',
    feedTakenInCycle: 'घेतलेले खाद्य',
    settledBadge: 'पूर्ण',
    viewDetailedHishob: 'हिशोब पहा',
    detailedHishobTitle: 'सभासद मस्टर हिशोब',
    paymentHistory: 'जमा रक्कम तपशील',
    noPaymentsInCycle: 'या कालावधीत पेमेंट नोंद नाही.',
    selectFarmer: 'शेतकरी / गोठा निवडा',
    selectFeedItem: 'पशुखाद्य प्रकार निवडा',
    quantityLabel: 'प्रमाण',
    estimatedTotal: 'एकूण रक्कम',
    notesOptional: 'टीप (ऐच्छिक)',
    amountLabel: 'रक्कम (₹)',
    paymentModeLabel: 'पेमेंट पद्धत',
    saveEntry: 'जतन करा',
    cancel: 'रद्द करा',
    confirm: 'निश्चित करा',
    availableStockPrefix: 'उपलब्ध:',
    addStockQtyLabel: 'वाढीव साठा प्रमाण',
    newRateOptionalLabel: 'नवीन दर ₹ (ऐच्छिक)',
    feedNameEnLabel: 'खाद्याचे नाव (English)',
    feedNameMrLabel: 'खाद्याचे नाव (मराठी)',
    feedCategoryLabel: 'खाद्य प्रकार',
    unitLabelText: 'एकक (Unit)',
    lowStockThresholdLabel: 'कमी साठा मर्यादा',
    farmerNameEnLabel: 'शेतकरी / गट नाव (English)',
    farmerNameMrLabel: 'शेतकरी / गट नाव (मराठी)',
    cattleGroupCodeLabel: 'गट कोड (उदा. GRP-105)',
    phoneLabel: 'मोबाईल नंबर',
    superAdminHeader: 'मल्टी टेनंट डेअरी नियंत्रण',
    totalDairies: 'डेअऱ्या',
    activeLicenses: 'सक्रिय लायसन्स',
    expiredLicenses: 'कालबाह्य',
    crossDairyStockValue: 'एकूण साठा (सर्व)',
    crossDairyPendingDues: 'एकूण येणे (सर्व)',
    createDairyTenant: 'नवीन डेअरी जोडा',
    dairyNameEnLabel: 'डेअरी नाव (English)',
    dairyNameMrLabel: 'डेअरी नाव (मराठी)',
    locationLabel: 'गाव / तालुका / शहर',
    initialManagerNameLabel: 'मुख्य मॅनेजरचे नाव',
    manageManagers: 'मॅनेजर यादी',
    addManager: 'मॅनेजर जोडा',
    managerNameLabel: 'मॅनेजरचे पूर्ण नाव',
    activeStatus: 'सक्रिय',
    inactiveStatus: 'बंद',
    licenseManagement: '१-वर्ष सॉफ्टवेअर परवाना (लायसन्स)',
    licenseSimulatorLabel: 'लायसन्स स्थिती सिम्युलेटर',
    licenseActiveLabel: 'सक्रिय (१ वर्ष वैध)',
    licenseExpired1YrLabel: 'कालबाह्य (१ वर्ष पूर्ण)',
    issueDateLabel: 'सुरुवात',
    expiryDateLabel: 'समाप्ती',
    licenseKeyLabel: 'की (Key)',
    openInManagerMode: 'मॅनेजर व्ह्यू उघडा',
    previewLockScreen: 'लॉक स्क्रीन तपासा',
    licenseExpiredTitle: '१-वर्षाचा सॉफ्टवेअर परवाना कालबाह्य झाला आहे',
    licenseExpiredSubtitle:
        'या डेअरीसाठी कामकाज स्क्रीन लॉक केल्या आहेत. अ‍ॅप पुन्हा सुरू करण्यासाठी आणि वैधता १ वर्षाने वाढवण्यासाठी वैध लायसन्स की टाका.',
    enterLicenseKeyHint: 'लायसन्स की टाका (XXXX-XXXX-XXX)',
    activateLicenseBtn: 'परवाना सक्रिय करा',
    licenseEmptyError: 'कृपया लायसन्स की टाका.',
    licenseInvalidError: 'चुकीची की. कृपया XXXX-XXXX-XXX वापरा.',
    licenseActivatedToast: 'परवाना सक्रिय झाला! वैधता १ वर्षाने वाढवली.',
    switchToSuperAdminEscape: 'सुपर अ‍ॅडमिनकडे परत जा',
    feedTypePellets: 'गोळी पेंड',
    feedTypeMineral: 'खनिज मिश्रण',
    feedTypeBypassFat: 'बायपास फॅट',
    feedTypeCottonseed: 'सरकी पेंड',
    feedTypeSilage: 'चारा / मुरघास',
    unitBag50: '५० किग्रॅ पोते',
    unitBag25: '२५ किग्रॅ पोते',
    unitKg: 'किग्रॅ',
    unitTon: 'टन',
    modeCash: 'रोख',
    modeUpi: 'यूपीआय (UPI)',
    modeBank: 'बँक',
    modeAdjustment: 'समायोजन',
    stockInsufficientError: 'पुरेसा साठा उपलब्ध नाही.',
    invalidInputError: 'कृपया योग्य माहिती भरा.',
    entrySavedSuccess: 'नोंद यशस्वीरित्या जतन झाली.',
    tenantCreatedSuccess: 'नवीन डेअरी तयार झाली.',
    cycleSettledSuccess: 'नवीन १५-दिवसीय मस्टर सुरू झाले.',
    cycleSettledSuccess10Day: 'नवीन १०-दिवसीय मस्टर सुरू झाले.',
    loginTitle: 'लॉगिन करा',
    loginSubtitle: 'तुमच्या डेअरी खात्यात लॉगिन करा',
    selectRoleLabel: 'भूमिका निवडा',
    emailLabel: 'ईमेल पत्ता',
    passwordLabel: 'पासवर्ड',
    signInButton: 'लॉगिन करा',
    logoutTooltip: 'लॉगआउट',
    loginEmptyEmailError: 'कृपया ईमेल पत्ता टाका.',
    loginInvalidEmailError: 'कृपया वैध ईमेल पत्ता टाका.',
    loginEmptyPasswordError: 'कृपया पासवर्ड टाका.',
    loginInvalidAdminError: 'सुपर अ‍ॅडमिन ईमेल किंवा पासवर्ड चुकीचा आहे.',
    loginInvalidManagerError: 'डेअरी मॅनेजर ईमेल किंवा पासवर्ड चुकीचा आहे.',
    switchAccountSignOut: 'भूमिका बदलण्यासाठी लॉगआउट करा',
    navSettings: 'सेटिंग्ज',
    navMuster10Day: '१०-दिवस मस्टर',
    activeMuster10DayCycle: 'सक्रिय १०-दिवसीय मस्टर',
    muster10DayBadge: '१०-दिवस सायकल',
    muster10DayLedgerTitle: '१०-दिवसीय पेमेंट मस्टर',
    settleAndStartNext10DayCycle: 'बंद करून पुढील १०-दिवस मस्टर सुरू करा',
    settle10DayConfirmTitle: 'सध्याचे १०-दिवस मस्टर बंद करायचे का?',
    settle10DayConfirmMessage:
        'शिल्लक रक्कम पुढील १०-दिवसीय मस्टरमध्ये आपोआप पुढे (Carry-Forward) जाईल.',
    firstTenLabel: '१ ते १०',
    secondTenLabel: '११ ते २०',
    thirdTenLabel: '२१ ते महिनाअखेर',
    settingsTitle: 'डेअरी व मस्टर सेटिंग्ज',
    settingsSubtitle: 'मालक / मॅनेजर माहिती आणि मासिक मस्टर कालावधी निवडा',
    ownerOrManagerNameLabel: 'मालक / मॅनेजर नाव',
    contactNumberLabel: 'संपर्क क्रमांक',
    musterScheduleLabel: 'मस्टर कालावधी (दरमहा)',
    musterOption15Days: '१५ दिवस (महिन्यात २ मस्टर)',
    musterOption10Days: '१० दिवस (महिन्यात ३ मस्टर)',
    musterBreakdownTitle: 'महिन्याचे मस्टर टप्पे',
    muster15DayBreakdown:
        '• मस्टर १: १ ते १५ तारीख\n• मस्टर २: १६ ते २८ / २९ / ३० / ३१ (महिनाअखेर)',
    muster10DayBreakdown:
        '• मस्टर १: १ ते १० तारीख\n• मस्टर २: ११ ते २० तारीख\n• मस्टर ३: २१ ते २८ / २९ / ३० / ३१ (महिनाअखेर)',
    saveSettingsBtn: 'सेटिंग्ज जतन करा',
    settingsSavedSuccess: 'सेटिंग्ज यशस्वीरित्या जतन झाल्या.',
    navMembers: 'सभासद',
    membersTitle: 'डेअरी सभासद',
    addMemberAction: 'सभासद जोडा',
    memberIdLabel: 'सभासद आयडी',
    memberNameEnLabel: 'सभासदाचे नाव (English)',
    memberNameMrLabel: 'सभासदाचे नाव (मराठी)',
    whatsappNoLabel: 'व्हाट्सअ‍ॅप नंबर',
    viewProfileBtn: 'प्रोफाइल पहा',
    memberProfileTitle: 'सभासद प्रोफाइल',
    searchMembersHint: 'नाव, आयडी किंवा व्हाट्सअ‍ॅप नंबरने शोधा',
    noMembersYet: 'अद्याप कोणतेही सभासद जोडलेले नाहीत.',
    feedSummaryByItemTitle: 'सभासदाच्या नावावरील एकूण खाद्य (प्रकारानुसार)',
    totalFeedAllTimeLabel: 'एकूण खाद्य (सर्व मस्टर)',
    totalPaidAllTimeLabel: 'एकूण जमा (सर्व मस्टर)',
    currentMusterStatusLabel: 'सध्याच्या मस्टरची बाकी',
    allFeedEntriesTitle: 'सर्व पशुखाद्य नोंदी',
    allPaymentEntriesTitle: 'सर्व जमा नोंदी',
    navReports: 'अहवाल',
    reportsTitle: 'पशुखाद्य अहवाल',
    reportTypeMuster: 'मस्टर',
    reportTypeMonth: 'महिना',
    reportTypeYear: 'वर्ष',
    reportTypeDateRange: 'तारीख',
    customDateRangeTitle: 'तारीख ते तारीख',
    selectDateRangeLabel: 'तारीख ते तारीख निवडा',
    choosePeriodSubtitle: 'मस्टर कालावधी किंवा स्वतःच्या तारखा निवडा',
    musterTabLabel: 'मस्टर यादी',
    fromDateLabel: 'सुरुवातीची तारीख',
    toDateLabel: 'शेवटची तारीख',
    applyRangeBtn: 'लागू करा',
    openCalendarBtn: 'कॅलेंडरवर निवडा',
    quickPresetsLabel: 'त्वरित निवड',
    presetToday: 'आज',
    presetLast7Days: 'मागील ७ दिवस',
    presetLast15Days: 'मागील १५ दिवस',
    presetLast30Days: 'मागील ३० दिवस',
    presetThisMonth: 'चालू महिना',
    presetLastMonth: 'मागील महिना',
    daysSelectedSuffix: 'दिवस निवडले',
    singleDaySelectedLabel: '१ दिवस निवडला',
    invalidDateRangeError: 'शेवटची तारीख सुरुवातीच्या तारखेपेक्षा आधी नसावी.',
    noEntriesInRangeHint:
        'सर्व सभासद दाखवत आहोत; या तारखांमध्ये कोणतीही खाद्य किंवा जमा नोंद नाही.',
    selectYearLabel: 'वर्ष निवडा',
    selectMonthLabel: 'महिना निवडा',
    viewPrintReportBtn: 'पहा व प्रिंट करा',
    shareWhatsAppBtn: 'व्हाट्सअ‍ॅप शेअर',
    shareHishobWhatsAppBtn: 'हिशोब व्हाट्सअ‍ॅपवर शेअर करा',
    copyReportBtn: 'कॉपी करा',
    printReportBtn: 'प्रिंट करा',
    reportPreviewTitle: 'प्रिंट करण्यायोग्य अहवाल',
    reportCopiedToast: 'अहवाल कॉपी केला आहे.',
    whatsappUnavailableToast:
        'व्हाट्सअ‍ॅप उघडता आले नाही. माहिती कॉपी केली आहे.',
    memberBreakdownTitle: 'सभासदनिहाय अहवाल',
    paidShortLabel: 'जमा',
    pendingShortLabel: 'बाकी',
    feedShortLabel: 'खाद्य',
    forgotPasswordBtn: 'पासवर्ड विसरलात?',
    resetPasswordTitle: 'पासवर्ड रीसेट करा',
    resetPasswordSubtitle:
        'पासवर्ड रीसेट लिंक मिळवण्यासाठी तुमचा नोंदणीकृत ईमेल पत्ता टाका.',
    sendResetLinkBtn: 'रीसेट लिंक पाठवा',
    resetLinkSentToast: 'पासवर्ड रीसेट लिंक पाठवली आहे:',
    authNotConfiguredError:
        'कृपया प्रथम Firebase Console → Authentication मध्ये Email/Password सुरू करा.',
    authServerError: 'ऑथेंटिकेशन त्रुटी. कृपया पुन्हा प्रयत्न करा.',
    navDairies: 'डेअरी',
    licenseSummaryTitle: 'लायसन्स व डेअरी आढावा',
    expiringSoonLicenses: 'लवकरच संपणारे',
    expiringSoonSubtitle: '३० दिवसांत',
    allFilterLabel: 'सर्व',
    manageDairiesTitle: 'डेअरी व्यवस्थापन',
    viewAllDetailsBtn: 'सर्व पहा',
    dairyDetailsTitle: 'डेअरी माहिती',
    searchDairiesHint: 'डेअरीचे नाव किंवा ठिकाणाने शोधा',
    noDairiesMatchFilter: 'या फिल्टरनुसार कोणतीही डेअरी आढळली नाही.',
    activeManagersCountLabel: 'सक्रिय मॅनेजर',
    membersCountLabel: 'सभासद',
    daysRemainingLabel: 'दिवस शिल्लक',
    changePasswordTitle: 'तुमचा पासवर्ड बदला',
    oldPasswordLabel: 'जुना पासवर्ड टाका',
    newPasswordLabel: 'नवीन पासवर्ड टाका',
    savePasswordBtn: 'पासवर्ड जतन करा',
    passwordChangedSuccess:
        'पासवर्ड यशस्वीरित्या बदलला आहे. पुढील लॉगिनसाठी नवीन पासवर्ड वापरा.',
    wrongOldPasswordError: 'जुना पासवर्ड चुकीचा आहे.',
    weakPasswordError: 'नवीन पासवर्ड किमान ६ अक्षरांचा असावा.',
    samePasswordError: 'नवीन पासवर्ड जुन्या पासवर्डपेक्षा वेगळा असावा.',
    requiresRecentLoginError:
        'पासवर्ड बदलण्यासाठी कृपया पुन्हा लॉगिन करा.',
    editManagerTitle: 'मॅनेजर माहिती बदला',
    managerEmailLabel: 'मॅनेजर ईमेल पत्ता',
    managerPasswordLabel: 'मॅनेजर पासवर्ड',
    duplicateManagerEmailError:
        'हा ईमेल आधीच दुसऱ्या मॅनेजरला दिलेला आहे.',
    managerPasswordLengthError: 'मॅनेजर पासवर्ड किमान ४ अक्षरांचा असावा.',
    managerAccessDisabledError:
        'सुपर अ‍ॅडमिनने तुमचा मॅनेजर प्रवेश बंद केला आहे.',
    managerDisabledTitle: 'मॅनेजर प्रवेश बंद आहे',
    managerDisabledSubtitle:
        'सुपर अ‍ॅडमिनने तुमचा या डेअरी डॅशबोर्डचा प्रवेश बंद केला आहे. कृपया प्रशासकाशी संपर्क साधा.',
    deleteDairyBtn: 'डेअरी हटवा',
    deleteDairyStep1Title: 'डेअरी हटवायची का?',
    deleteDairyStep1Message:
        'तुम्हाला ही डेअरी नक्की हटवायची का? या डेअरीचे सर्व मॅनेजर, सभासद, खाद्य साठा, मस्टर आणि पेमेंट नोंदी हटवल्या जातील.',
    continueBtn: 'पुढे जा',
    deleteDairyStep2Title: 'अंतिम खात्री करा',
    deleteDairyStep2Message:
        'ही क्रिया पूर्ववत करता येणार नाही. कायमस्वरूपी हटवण्यासाठी खाली खात्री करा.',
    deleteDairyConfirmCheckbox:
        'या डेअरीची सर्व माहिती कायमची हटवली जाईल हे मला मान्य आहे.',
    deletePermanentlyBtn: 'कायमचे हटवा',
    dairyDeletedToast: 'डेअरी यशस्वीरित्या हटवली.',
    fifoLotsLabel: 'साठा लॉट (जुना → नवीन दर)',
    oldRateActiveNote:
        'जुना साठा संपेपर्यंत जुन्या दरानेच विक्री होईल; त्यानंतर नवीन दर लागू होईल.',
    kgPerUnitLabel: 'एका बॅगचे वजन (किग्रॅ)',
    stockQtyUnitsLabel: 'एकूण बॅग (संख्या)',
    ratePerSingleGonLabel: 'एका बॅगचा दर (₹)',
    kgGonUnitSuffix: 'किग्रॅ बॅग',
    dairyNameLabel: 'डेअरी नाव',
    qtyShortLabel: 'नग',
    editMemberAction: 'सभासद माहिती बदला',
    deleteMemberAction: 'सभासद हटवा',
    deleteMemberStep1Title: 'सभासद हटवायचा का?',
    deleteMemberStep1Message:
        'तुम्हाला हा सभासद नक्की हटवायचा का? या सभासदाच्या सर्व खाद्य नोंदी आणि पेमेंट नोंदी देखील हटवल्या जातील.',
    deleteMemberStep2Title: 'अंतिम खात्री करा',
    deleteMemberStep2Message:
        'ही क्रिया पूर्ववत करता येणार नाही. कायमस्वरूपी हटवण्यासाठी खाली खात्री करा.',
    deleteMemberConfirmCheckbox:
        'हा सभासद आणि त्याच्या सर्व नोंदी कायमच्या हटवल्या जातील हे मला मान्य आहे.',
    memberDeletedToast: 'सभासद यशस्वीरित्या हटवला.',
    memberUpdatedToast: 'सभासद माहिती अद्ययावत केली.',
    duplicateMemberIdPrefix: 'हा सदस्य आयडी आधीच आहे:',
    searchDropdownHint: 'शोधा...',
    searchMemberOrIdHint: 'आयडी (उदा. M-12) किंवा नावाने शोधा...',
    noSearchResultsText: 'कोणतीही माहिती आढळली नाही.',
    feedNameLabel: 'खाद्याचे नाव',
    memberNameLabel: 'सभासदाचे नाव',
    licenseKeyOrContactAdminNote:
        'कृपया लायसन्स की टाका किंवा तुमच्या अ‍ॅडमिनशी संपर्क साधा: 7666084107, 9604231760',
    adminNameSectionTitle: 'प्रशासक नाव',
    adminNameLabel: 'नाव',
    saveNameBtn: 'नाव जतन करा',
    adminNameSavedToast: 'प्रशासकाचे नाव यशस्वीरित्या अद्ययावत केले.',
    feedCategoriesTitle: 'खाद्य प्रकार',
    manageFeedTypesBtn: 'प्रकार व्यवस्थापन',
    manageFeedTypesTitle: 'खाद्य प्रकार व्यवस्थापन',
    feedCategoryNameLabel: 'खाद्य प्रकाराचे नाव',
    editFeedCategoryTitle: 'खाद्य प्रकार बदला',
    deleteFeedCategoryTitle: 'खाद्य प्रकार हटवायचा का?',
    deleteFeedCategoryMessage:
        'हा खाद्य प्रकार यादीतून हटवायचा का? सध्याच्या खाद्य साठ्याची माहिती सुरक्षित राहील.',
    duplicateCategoryError: 'हा खाद्य प्रकार आधीच अस्तित्वात आहे.',
    feedCategoryAddedToast: 'खाद्य प्रकार जोडला.',
    feedCategoryUpdatedToast: 'खाद्य प्रकार अद्ययावत केला.',
    feedCategoryDeletedToast: 'खाद्य प्रकार हटवला.',
    deleteManagerAction: 'व्यवस्थापक हटवा',
    deleteManagerStep1Title: 'व्यवस्थापक हटवायचा का? (पायरी १ / २)',
    deleteManagerStep1Message:
        'या व्यवस्थापकाला हटवल्यास त्यांचा या डेअरीचा प्रवेश त्वरित बंद होईल.',
    deleteManagerStep2Title: 'व्यवस्थापक हटवण्याची खात्री करा (पायरी २ / २)',
    deleteManagerStep2Message:
        'ही कृती पूर्ववत करता येणार नाही. तुम्ही या व्यवस्थापकाला कायमचे हटवू इच्छिता का?',
    deleteManagerConfirmCheckbox:
        'मला समजले आहे आणि मला हा व्यवस्थापक कायमचा हटवायचा आहे.',
    managerDeletedToast: 'व्यवस्थापक यशस्वीरित्या हटवला.',
    manageLicenseBtn: 'व्यवस्थापन',
    manageLicenseTitle: 'लायसन्स व्यवस्थापन',
    generateKeyTooltip: 'नवीन की तयार करा',
    licenseStatusToggleLabel: 'लायसन्स स्थिती',
    licenseUpdatedToast: 'लायसन्स यशस्वीरित्या अद्ययावत केले.',
    licenseExpiryBeforeIssueError: 'मुदत समाप्ती तारीख जारी तारखेपेक्षा आधी नसावी.',
    paymentCollectionModeLabel: 'पशुखाद्य पेमेंट पद्धत',
    paymentCollectionMilkBill: 'दूध बिलातून कपात',
    paymentCollectionCashOnly: 'रोख / UPI',
    paymentCollectionBoth: 'दोन्ही (दूध बिल व रोख / UPI)',
    changeMusterLabel: 'मस्टर बदला',
    reportHeaderSubtitle: 'पशुखाद्य व्यवस्थापन • नोंदवही व हिशोब',
    financialPerformanceSummaryTitle: '१. आर्थिक कामगिरी सारांश',
    feedRegisterTitle: '२. पशुखाद्य नोंदवही',
    totalRecordsLabel: 'एकूण नोंदी',
    paidMembersLabel: 'जमा',
    pendingMembersLabel: 'बाकी',
    totalBagsLabel: 'एकूण गोण्या',
    colSrNo: 'क्र.',
    colMemberName: 'सभासदाचे नाव',
    colOpeningCf: 'मागील बाकी',
    colBagsQty: 'गोण्या / नग',
    colFeedAmount: 'खाद्य रक्कम',
    colPaidAmount: 'जमा रक्कम',
    colPaymentDate: 'जमा तारीख',
    colPendingCf: 'एकूण बाकी',
    colStatus: 'स्थिती',
    statusPaidBadge: 'जमा',
    statusPendingBadge: 'बाकी',
    grandTotalLabel: 'एकूण बेरीज',
    sharePdfWhatsAppBtn: 'PDF शेअर करा',
    memberPeriodMuster: 'मस्टर',
    memberPeriodMonth: 'महिना',
    bagsTakenLabel: 'घेतलेल्या गोण्या',
    deferToNextMusterLabel: 'पुढील मस्टरमधून कपात करा',
    cutInCurrentMusterLabel: 'याच मस्टरमधून कपात',
    musterPaymentDaysTitle: 'दूध बिल पेमेंट तारखा (महिन्याची तारीख)',
    musterPaymentDayPrefix: 'मस्टर पेमेंट तारीख',
    milkBillCutLabel: 'दूध बिल कपात',
    deferredToNextLabel: 'पुढील मस्टरवर वर्ग',
    addBtn: 'जोडा',
    confirmActionStep1Title: 'माहिती तपासा (पायरी १ / २)',
    confirmActionStep2Title: 'अंतिम खात्री (पायरी २ / २)',
    confirmActionCheckbox: 'मी सर्व माहिती तपासली आहे आणि मला पुढे जायचे आहे.',
    backupTileTitle: 'बॅकअप',
    backupTileSubtitle: 'मस्टर / मासिक क्लाउड बॅकअप',
    backupScheduleLabel: 'बॅकअप प्रकार',
    backupWeekly: 'मस्टरनुसार',
    backupMonthly: 'मासिक',
    backupYearly: 'वार्षिक',
    backupEmailLabel: 'Google Drive ईमेल',
    takeBackupNowBtn: 'कनेक्ट करा व बॅकअप घ्या',
    sendEmailBackupBtn: 'ईमेलवर पाठवा',
    restoreBackupBtn: 'बॅकअपमधून रिस्टोर करा',
    restoreBackupHint: 'सर्व माहिती रिस्टोर करण्यासाठी पूर्ण बॅकअप JSON येथे पेस्ट करा',
    backupSavedToast: 'पूर्ण डेटाबेस बॅकअप यशस्वीरित्या तयार केला.',
    backupRestoredToast: 'बॅकअपमधून डेटाबेस यशस्वीरित्या रिस्टोर झाला.',
    backupInvalidToast: 'बॅकअप फाइल किंवा JSON चुकीचे आहे.',
    whatsappReceiptSectionTitle: 'व्हॉट्सअ‍ॅप खाद्य पावती',
    whatsappSendModeLabel: 'बॅग / खाद्य विक्रीवर',
    whatsappModeOff: 'बंद',
    whatsappModeManual: 'मॅन्युअल',
    whatsappModeDirect: 'थेट पाठवा',
    whatsappModeOffDesc:
        'खाद्य विक्री जतन केल्यानंतर व्हॉट्सअ‍ॅप उघडणार नाही किंवा सूचना दिसणार नाही.',
    whatsappModeManualDesc:
        'प्रत्येक विक्रीनंतर पावती व "व्हॉट्सअ‍ॅप पाठवा" बटण दिसेल; गरजेनुसार पाठवा.',
    whatsappModeDirectDesc:
        'फ्री लोकल स्क्रिप्टमधून अ‍ॅप न सोडता थेट मॅसेज जातो. स्क्रिप्ट बंद असल्यास तयार व्हॉट्सअ‍ॅप चॅट आपोआप उघडेल.',
    whatsappAutoApiNote:
        'Android Accessibility परवानगीद्वारे WhatsApp उघडून मेसेज ऑटो पाठवला जातो आणि पुन्हा डेअरीबुकमध्ये परत येते.',
    whatsappReceiptTitle: 'पशुखाद्य खरेदी पावती',
    sendWhatsAppBtn: 'व्हॉट्सअ‍ॅप पाठवा',
    whatsappOpenedToast: 'तयार पावतीसह व्हॉट्सअ‍ॅप उघडले.',
    receiptTotalLabel: 'एकूण रक्कम',
    updatedPendingLabel: 'अद्ययावत बाकी',
    doneBtn: 'पूर्ण',
    appearanceSectionTitle: 'दिसणे व रंग थीम',
    themeColorTitle: 'अ‍ॅप रंग थीम',
    themeColorSubtitle: 'खालील प्रीव्ह्यू निवडा आणि "थीम लागू करा" दाबा',
    applyThemeBtn: 'थीम लागू करा',
    appliedBadgeLabel: 'सक्रिय',
    selectedBadgeLabel: 'निवडले',
    themeAppliedToast: 'अ‍ॅप थीम लागू झाली:',
    languageLabel: 'भाषा',
    themeSkyBlueName: 'स्काय ब्लू',
    themeEmeraldName: 'डेअरी एमराल्ड',
    themeRoyalIndigoName: 'रॉयल इंडिगो',
    themeBerryRoseName: 'बेरी रोझ',
    themeSunsetAmberName: 'सनसेट अंबर',
    themeForestGreenName: 'फॉरेस्ट ग्रीन',
    themeOceanTealName: 'ओशन टील',
    themePurpleCyanName: 'पर्पल सायन',
    themeMangoBerryName: 'मँगो बेरी',
    themeMidnightGoldName: 'मिडनाइट गोल्ड',
    themeEmeraldLimeName: 'एमराल्ड लाइम',
    themePlumRoseName: 'प्लम रोझ',
    themeCategoryAll: 'सर्व (१२)',
    themeCategoryStandard: 'स्टँडर्ड (६)',
    themeCategoryMix: 'मिक्स कलर्स (६)',
    tapToChangeThemeHint: 'पहा व बदलण्यासाठी क्लिक करा',
    payingNowLabel: 'आता जमा रक्कम',
    remainingPendingLabel: 'खात्यावर बाकी राहील',
    accountSettledLabel: 'खाते पूर्ण जमा',
    fullAmountChip: 'पूर्ण',
    halfAmountChip: 'अर्धी',
    clearChip: 'साफ',
    paymentPartialSavedToast: 'जमा नोंद झाली! खात्यावर बाकी:',
    paymentFullSavedToast: 'जमा नोंद झाली! खाते पूर्ण जमा.',
    whatsappWebhookUrlLabel: 'डायरेक्ट सेंड स्क्रिप्ट / Webhook URL (ऐच्छिक)',
    whatsappWebhookHint:
        'अ‍ॅप न सोडता थेट मॅसेज जाण्यासाठी Cloud Function / WhatsApp Business API URL टाका.',
    whatsappSentDirectlyToast: 'व्हॉट्सअ‍ॅप पावती थेट पाठवली गेली!',
    accountSectionTitle: 'खाते व बॅकअप',
    backupSectionTitle: 'डेटा बॅकअप',
    festivalMsgBtnLabel: 'सण मॅसेज',
    festivalMsgDialogTitle: 'सण व्हॉट्सअ‍ॅप शुभेच्छा मॅसेज (मराठी)',
    smsFestivalMsgDialogTitle: 'सण SMS शुभेच्छा मॅसेज (मराठी)',
    festivalMsgFieldLabel: 'मराठी सण शुभेच्छा मॅसेज',
    festivalMsgHint:
        'फक्त सणानुसार हा मॅसेज बदला. प्रत्येक सभासदासाठी {name} व {dairy} वापरा.',
    festivalPresetsLabel: 'तयार सण मॅसेज',
    festivalPreviewLabel: 'प्रीव्ह्यू',
    festivalPlaceholdersHint: 'जोडण्यासाठी क्लिक करा: {name} नाव, {dairy} डेअरी',
    festivalDelayLabel: 'दोन मॅसेजमधील सुरक्षित अंतर',
    festivalSaveTemplateBtn: 'मॅसेज जतन करा',
    festivalTemplateSavedToast: 'सण मॅसेज जतन झाला.',
    festivalSendAllBtn: 'सर्वांना एक-एक ऑटो पाठवा',
    festivalStartQueueBtn: 'एक-एक यादी उघडा',
    festivalStopBtn: 'थांबवा',
    festivalSkipBtn: 'वगळा',
    festivalOpenNextWhatsAppBtn: 'व्हॉट्सअ‍ॅप उघडा व पुढील',
    festivalOpenNextSmsBtn: 'SMS उघडा व पुढील',
    festivalBanSafeBanner:
        'बॅन-सुरक्षित मोड: सुरक्षित अंतराने एक-एक मॅसेज जातो, चुकीचे/डुप्लिकेट नंबर वगळले जातात आणि {name} मुळे प्रत्येक मॅसेज वेगळा राहतो.',
    festivalNoWebhookBanner:
        'ऑटो-सेंडसाठी सेटिंग्जमध्ये परवानगी द्या, किंवा खालील सुरक्षित एक-एक रांग वापरा.',
    festivalSmsNoteBanner:
        'Android SIM कार्डद्वारे (SEND_SMS परवानगी) बॅकग्राउंडमध्ये फ्री SMS पाठवला जातो (भारतात सिम SMS ची मर्यादा १००/दिवस असते).',
    festivalRecipientsSummaryLabel: 'तयार',
    festivalSentLabel: 'पाठवले',
    festivalFailedLabel: 'अयशस्वी',
    festivalSkippedLabel: 'वगळले',
    festivalCompleteToast: 'सर्व सण मॅसेज पाठवून पूर्ण!',
    festivalCancelledToast: 'पाठवणे थांबवले.',
    festivalEmptyMessageError: 'कृपया आधी सणाचा मॅसेज लिहा.',
    festivalNoMembersError: 'कोणतेही वैध मोबाईल नंबर आढळले नाहीत.',
    festivalManualQueueInfo:
        'प्रत्येक सभासदाचा तयार मॅसेज सुरक्षितपणे एक-एक उघडून Send दाबा व पुढील सभासदासाठी परत या.',
    insecureWebhookWarning:
        'सुरक्षिततेसाठी HTTPS URL वापरा (फक्त localhost टेस्टसाठी http चालेल).',
    smsReceiptSectionTitle: 'SMS खाद्य पावती',
    smsModeOffDesc:
        'खाद्य विक्री जतन केल्यानंतर SMS उघडणार नाही किंवा पर्याय दिसणार नाही.',
    smsModeManualDesc:
        'प्रत्येक विक्रीनंतर पावतीमध्ये "SMS पाठवा" बटण दिसेल.',
    smsModeDirectDesc:
        'फ्री लोकल स्क्रिप्टमधून अ‍ॅप न सोडता थेट SMS जातो. स्क्रिप्ट बंद असल्यास तयार मॅसेजसह SMS अ‍ॅप उघडेल.',
    smsFreeAutoApiNote:
        'Android SIM परवानगीद्वारे (SEND_SMS) बॅकग्राउंडमध्ये फ्री SMS आपोआप पाठवला जातो.',
    smsWebhookUrlLabel: 'SMS गेटवे / Webhook URL (ऐच्छिक)',
    smsWebhookHint:
        'वेब व Android वर अ‍ॅप न सोडता SMS जाण्यासाठी Fast2SMS / MSG91 Cloud Function URL टाका.',
    sendSmsBtn: 'SMS पाठवा',
    smsOpenedToast: 'तयार पावतीसह SMS अ‍ॅप उघडले.',
    smsUnavailableToast: 'SMS अ‍ॅप उघडता आले नाही. पावती कॉपी केली.',
    smsSentDirectlyToast: 'SMS पावती थेट पाठवली गेली!',
    bothSentDirectlyToast: 'पावती व्हॉट्सअ‍ॅप व SMS वर थेट पाठवली!',
    securitySectionTitle: 'सुरक्षा व अ‍ॅप लॉक',
    appLockTitle: 'मोबाईल लॉक (पासवर्ड / फिंगरप्रिंट / फेस)',
    appLockSubtitleSupported:
        'मोबाईल पासवर्ड, पिन, पॅटर्न, फिंगरप्रिंट किंवा फेसने अ‍ॅप उघडा.',
    appLockSubtitleUnsupported:
        'हा पर्याय Android/iOS मोबाईल अ‍ॅपवर चालतो (वेब ब्राउझरमध्ये उपलब्ध नाही).',
    appLockAuthReasonEnable:
        'अ‍ॅप लॉक सुरू करण्यासाठी मोबाईल पासवर्ड, फिंगरप्रिंट किंवा फेस तपासा.',
    appLockAuthReasonDisable:
        'अ‍ॅप लॉक बंद करण्यासाठी मोबाईल पासवर्ड, फिंगरप्रिंट किंवा फेस तपासा.',
    appLockAuthReasonUnlock:
        'डेअरीबुक उघडण्यासाठी मोबाईल पासवर्ड, फिंगरप्रिंट किंवा फेस वापरा.',
    appLockEnabledToast: 'अ‍ॅप लॉक सुरू झाले! आता फिंगरप्रिंट / फेस / पिनने अ‍ॅप उघडेल.',
    appLockDisabledToast: 'अ‍ॅप लॉक बंद केले.',
    appLockNotAvailableToast:
        'या डिव्हाइसवर लॉक उपलब्ध नाही. Android/iOS अ‍ॅपवर स्क्रीन लॉक सुरू करा.',
    appLockNotEnrolledToast:
        'कृपया आधी मोबाईल सेटिंग्जमध्ये पिन, पॅटर्न, फिंगरप्रिंट किंवा फेस लॉक सेट करा.',
    appLockCancelledToast: 'पडताळणी रद्द केली.',
    appLockLockedOutToast: 'जास्त प्रयत्न झाले. थोड्या वेळाने पुन्हा प्रयत्न करा.',
    appLockFailedToast: 'पडताळणी अयशस्वी. कृपया पुन्हा प्रयत्न करा.',
    appLockNowBtn: 'आत्ता अ‍ॅप लॉक करा',
    appLockScreenTitle: 'डेअरीबुक लॉक आहे',
    appLockScreenSubtitle:
        'पुढे जाण्यासाठी मोबाईल पिन, पॅटर्न, पासवर्ड, फिंगरप्रिंट किंवा फेसने अनलॉक करा.',
    appLockUnlockBtn: 'अ‍ॅप अनलॉक करा',
    setStockAlertTitle: 'साठा सूचना सेट करा',
    manageStockAlertsTitle: 'साठा सूचना मर्यादा सेट करा',
    setAlertChipLabel: 'सूचना सेट करा',
    alertAtPrefix: 'सूचना ≤',
    peakStockPrefix: 'कमाल:',
    stockAlertHelpText:
        'साठा या मर्यादेपेक्षा जास्त असेपर्यंत बार थीम रंगाचा राहील आणि मर्यादेवर किंवा खाली आल्यावरच लाल होईल. फक्त साठा संपल्यावर लाल करण्यासाठी 0 ठेवा.',
    stockAlertSavedToast: 'साठा सूचना जतन केली!',
    noFeedsForAlertText: 'साठा सूचना सेट करण्यासाठी आधी खाद्य प्रकार जोडा.',
    settleAllPaymentsBtn: 'सर्व पेमेंट एकत्र सेटल करा',
    bulkSettleTitle: 'एकत्रित पेमेंट सेटलमेंट',
    selectAllLabel: 'सर्व निवडा',
    clearAllLabel: 'निवड काढा',
    fillFullDueLabel: 'पूर्ण भरा',
    resetZeroLabel: '0 करा',
    showSettledMembersLabel: 'सेटल दाखवा',
    cutAmountLabel: 'कट / जमा (₹)',
    skippedCarryForwardLabel: 'वगळले • पुढे नेलेले',
    fullCutSettledLabel: 'पूर्ण कट • निरंक (₹0)',
    partialCutRemainingLabel: 'अंशतः • बाकी',
    advanceCreditLabel: 'अ‍ॅडव्हान्स जमा:',
    selectedMembersCountLabel: 'निवडलेले',
    totalCutLabel: 'एकूण कट',
    totalRemainingCfLabel: 'एकूण बाकी (पुढे)',
    alsoCloseCycleLabel: 'मस्टर बंद करून पुढील मस्टरही सुरू करा',
    settleAllConfirmTitle: 'एकत्रित सेटलमेंट निश्चित करा',
    bulkSettleSuccessToast: 'सर्व निवडलेले पेमेंट एकत्र सेटल झाले!',
    noPendingDuesToSettle: 'सर्व सभासदांचे पेमेंट आधीच निरंक आहेत!',
    dueLabelShort: 'बाकी',
    deferredShortLabel: 'पुढच्या मस्टरला',
    bulkSettlementNote: 'एकत्रित सेटलमेंट',
  );
}

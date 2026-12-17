// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'SauriMart Rider';

  @override
  String get settingsSafetyTitle => 'Safety';

  @override
  String get settingsSafetySubtitle => 'SOS, emergency calls and trip sharing';

  @override
  String get settingsLowDataTitle => 'Low-data mode';

  @override
  String get settingsLowDataSubtitle =>
      'Refresh less often, smaller photos, map on request';

  @override
  String get safetyScreenTitle => 'Safety';

  @override
  String get safetyHoldForSos => 'Press and hold to alert SauriMart';

  @override
  String get safetyCallEmergency => 'Call emergency services';

  @override
  String safetyCallEmergencySubtitle(String number) {
    return 'Police, ambulance and fire · $number';
  }

  @override
  String get safetyAlerted => 'SauriMart safety team alerted';

  @override
  String get safetyImSafe => 'I\'m safe';

  @override
  String get availabilityTitle => 'Availability & shifts';

  @override
  String shiftPlacesLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places left',
      one: '1 place left',
    );
    return '$_temp0';
  }

  @override
  String streakDays(int days) {
    return '$days-day streak';
  }

  @override
  String authCodeDigitOf(Object value, Object length) {
    return 'Digit $value of $length';
  }

  @override
  String get authCodeEmailAddress => 'Email Address';

  @override
  String get authCodeXxxxxXxxxx => 'XXXXX-XXXXX';

  @override
  String get authCodeRecoveryCode => 'Recovery code';

  @override
  String get authCodeResendEmailCode => 'Resend email code';

  @override
  String get commonClose => 'Close';

  @override
  String get authCodeCodeVerificationRequiresAConnection =>
      'Code verification requires a connection to SauriMart.';

  @override
  String get authCodeVerificationUnavailable => 'Verification unavailable';

  @override
  String get authCodeCouldNotVerifyCode => 'Could not verify code';

  @override
  String get authCodeTheCodeMayBeIncorrect =>
      'The code may be incorrect or expired. Please try again.';

  @override
  String get commonPleaseCheckYourConnectionAnd =>
      'Please check your connection and try again.';

  @override
  String get authCodeCouldNotSendCode => 'Could not send code';

  @override
  String get authCodePleaseTryAgainIfThe =>
      'Please try again. If the verification session expired, start again.';

  @override
  String get authCodeCheckYourEmailForA =>
      'Check your email for a new verification code.';

  @override
  String get authCodeCodeSent => 'Code sent';

  @override
  String get commonContinue => 'Continue';

  @override
  String get registrationTermsConditions => 'Terms & Conditions';

  @override
  String get registrationAgreeToTheTermsAnd =>
      'Agree to the terms and conditions';

  @override
  String get registrationPleaseInputYourInformation =>
      'Please input your information';

  @override
  String get registrationLetSGetStarted => 'Let\'s get Started';

  @override
  String get registrationNigeria234 => 'Nigeria (+234)';

  @override
  String get registrationGhana233 => 'Ghana (+233)';

  @override
  String get commonCountry => 'Country';

  @override
  String get resetPasswordResetPassword => 'Reset Password';

  @override
  String get resetPasswordBeAtLeast8Characters =>
      '✓  Be at least 8 characters long\n✓  Include an uppercase letter (A–Z)\n✓  Include a number (0–9)';

  @override
  String get resetPasswordPasswordMust => 'Password must:';

  @override
  String get resetPasswordChooseANewPasswordFor =>
      'Choose a new password for your account.';

  @override
  String get resetPasswordNewPassword => 'New Password';

  @override
  String get resetPasswordThisIsAPreviewYour =>
      'This is a preview. Your password has not been changed.';

  @override
  String get resetPasswordPasswordResetUnavailable =>
      'Password reset unavailable';

  @override
  String get resetPasswordCouldNotResetPasswordPlease =>
      'Could not reset password. Please try again.';

  @override
  String get resetPasswordYouCanNowSignIn =>
      'You can now sign in with your new password.';

  @override
  String get resetPasswordPasswordUpdated => 'Password updated';

  @override
  String get commonBack => 'Back';

  @override
  String get signInSignIn => 'Sign In';

  @override
  String get signInForgotPassword => 'Forgot password?';

  @override
  String get signInSignInToYourRider =>
      'Sign in to your rider account to continue.';

  @override
  String get signInWelcomeBack => 'Welcome back';

  @override
  String get signInCouldNotSignIn => 'Could not sign in';

  @override
  String get socialSignInUseADifferentEmail => 'Use a different email';

  @override
  String get socialSignInPhoneNumber => 'Phone number';

  @override
  String get socialSignInNigeria => 'Nigeria';

  @override
  String get socialSignInGhana => 'Ghana';

  @override
  String get socialSignInVerificationCode => 'Verification code';

  @override
  String get socialSignInEmailAddress => 'Email address';

  @override
  String get socialSignInCouldNotContinue => 'Could not continue';

  @override
  String get socialSignInContinueWithApple => 'Continue with Apple';

  @override
  String get socialSignInContinueWithGoogle => 'Continue with Google';

  @override
  String get socialSignInG => 'G';

  @override
  String socialSignInCouldNotContinueWith(Object providerName) {
    return 'Could not continue with $providerName';
  }

  @override
  String get availabilityBook => 'Book';

  @override
  String get commonCancel => 'Cancel';

  @override
  String availabilityAddTimeOn(Object value) {
    return 'Add time on $value';
  }

  @override
  String get availabilityNotAvailable => 'Not available';

  @override
  String get availabilityNoShiftsAreOpenRight =>
      'No shifts are open right now.';

  @override
  String get availabilityShiftsDispatchHasOpenedFor =>
      'Shifts dispatch has opened for the next two weeks. Changes close an hour before the start.';

  @override
  String get availabilityBookAShift => 'Book a shift';

  @override
  String get availabilityHelpsDispatchPlanCoverYou =>
      'Helps dispatch plan cover. You can still go online at any time.';

  @override
  String get availabilityWhenYouUsuallyRide => 'When you usually ride';

  @override
  String get commonRetry => 'Retry';

  @override
  String get availabilityAvailabilitySaved => 'Availability saved.';

  @override
  String availabilityThatOverlapsAnotherTimeOn(Object value) {
    return 'That overlaps another time on $value.';
  }

  @override
  String get availabilityTheEndTimeMustBe =>
      'The end time must be after the start time.';

  @override
  String get availableDeliveriesViewOffer => 'View offer';

  @override
  String get availableDeliveriesShowMap => 'Show map';

  @override
  String get availableDeliveriesLowDataModeIsOn => 'Low-data mode is on';

  @override
  String get availableDeliveriesShowAll => 'Show all';

  @override
  String get availableDeliveriesShowingOffersWithLocations =>
      'Showing offers with locations';

  @override
  String get availableDeliveriesRefreshDeliveries => 'Refresh deliveries';

  @override
  String get availableDeliveriesShowAllDeliveryLocations =>
      'Show all delivery locations';

  @override
  String get availableDeliveriesLocationsAreApproximate =>
      'Locations are approximate';

  @override
  String get availableDeliveriesExpandOrCollapseDeliveryList =>
      'Expand or collapse delivery list';

  @override
  String get availableDeliveriesAvailableDeliveries => 'Available Deliveries';

  @override
  String get commonCouldNotRefresh => 'Could not refresh';

  @override
  String availableDeliveriesDropOff(Object merchant) {
    return 'Drop-off: $merchant';
  }

  @override
  String availableDeliveriesPickup(Object merchant) {
    return 'Pickup: $merchant';
  }

  @override
  String get deliveriesPendingBids => 'Pending bids';

  @override
  String get deliveriesAllBatchStops => 'All batch stops';

  @override
  String deliveriesNoDeliveries(Object statusName) {
    return 'No $statusName deliveries';
  }

  @override
  String get deliveriesManageYourDeliveryRequestsAnd =>
      'Manage your delivery requests and history.';

  @override
  String get commonDeliveries => 'Deliveries';

  @override
  String get deliveriesCouldNotRefreshDeliveriesPlease =>
      'Could not refresh deliveries. Please try again.';

  @override
  String get deliveriesDeliveryUpdatesWillBeAvailable =>
      'Delivery updates will be available when connected.';

  @override
  String deliveryDetailsNavigateTo(Object label) {
    return 'Navigate to $label';
  }

  @override
  String get deliveryDetailsGetHelp => 'Get Help';

  @override
  String get deliveryDetailsTotalEarned => 'Total Earned';

  @override
  String get deliveryDetailsDeliveryEarnings => 'Delivery Earnings';

  @override
  String get deliveryDetailsNavigateAllStopsInThis =>
      'Navigate all stops in this batch';

  @override
  String get deliveryDetailsDeliveryTime => 'Delivery Time';

  @override
  String get deliveryDetailsDropOffLocation => 'Drop-off Location';

  @override
  String get deliveryDetailsPickupLocation => 'Pickup Location';

  @override
  String get deliveryDetailsOrderNumberCopied => 'Order number copied.';

  @override
  String get deliveryDetailsCopied => 'Copied';

  @override
  String get deliveryDetailsCopyOrderNumber => 'Copy order number';

  @override
  String get deliveryDetailsReviewYourDeliveryInformation =>
      'Review your delivery information.';

  @override
  String get deliveryDetailsDeliveryDetails => 'Delivery Details';

  @override
  String get deliveryDetailsSupportWillBeAvailableWhen =>
      'Support will be available when your account is connected.';

  @override
  String get deliveryDetailsCustomerPin => 'Customer PIN';

  @override
  String deliveryOfferDropOff(Object dropoff, Object dropoffDistance) {
    return 'Drop-off: $dropoff ($dropoffDistance)';
  }

  @override
  String deliveryOfferPickup(Object pickup, Object pickupDistance) {
    return 'Pickup: $pickup ($pickupDistance)';
  }

  @override
  String get deliveryOfferBackToAvailableDeliveries =>
      'Back to available deliveries';

  @override
  String get deliveryOfferViewDelivery => 'View delivery';

  @override
  String get deliveryOfferRidersInterested => 'Riders interested';

  @override
  String get deliveryOfferMatchingEndsIn => 'Matching ends in';

  @override
  String get deliveryOfferDeclineWithoutAReason => 'Decline without a reason';

  @override
  String get deliveryOfferSubmitDecline => 'Submit decline';

  @override
  String get deliveryOfferGoBack => 'Go back';

  @override
  String get deliveryOfferAddANoteOptional => 'Add a note (optional)';

  @override
  String get deliveryOfferWouldYouLikeToTell =>
      'Would you like to tell us why you can’t take this delivery?';

  @override
  String get deliveryOfferDecline => 'Decline';

  @override
  String get deliveryOfferOfferExpiresIn => 'Offer expires in';

  @override
  String get deliveryOfferReviewTheDeliveryAndAccept =>
      'Review the delivery and accept if you’re available.';

  @override
  String get activeDeliveryCustomerCanTGiveThe =>
      'Customer can’t give the code?';

  @override
  String get activeDeliveryCheckTheOrder => 'Check the order';

  @override
  String get activeDeliveryOrderNumberCopied => 'Order number copied';

  @override
  String get activeDeliveryOrder => 'Order #';

  @override
  String get activeDeliveryChat => 'Chat';

  @override
  String get activeDeliveryNavigate => 'Navigate';

  @override
  String get activeDeliveryYourEmailAppNeedsA =>
      'Your email app needs a connection to send your message.';

  @override
  String get activeDeliverySupportEmailIsUnavailableReconnect =>
      'Support email is unavailable. Reconnect to load contact details.';

  @override
  String get commonContactSupport => 'Contact support';

  @override
  String get activeDeliveryRefreshDelivery => 'Refresh delivery';

  @override
  String get activeDeliveryCanTCompleteDelivery => 'Can’t complete delivery';

  @override
  String get activeDeliverySafetyAndSos => 'Safety and SOS';

  @override
  String activeDeliveryStopOf(Object value, Object stops) {
    return 'Stop $value of $stops';
  }

  @override
  String get activeDeliveryActiveDelivery => 'Active delivery';

  @override
  String get activeDeliveryHandoverNotConfirmedCheckingDelivery =>
      'Handover not confirmed. Checking delivery status.';

  @override
  String get commonSendMessage => 'Send message';

  @override
  String get customerChatTypeAMessage => 'Type a message';

  @override
  String get customerChatNoMessagesYetYouCan =>
      'No messages yet. You can contact the customer here.';

  @override
  String get customerChatCustomerChat => 'Customer chat';

  @override
  String get customerChatMessageNotConfirmedRetryTo =>
      'Message not confirmed. Retry to send it safely.';

  @override
  String get customerUnreachableMarkDeliveryAsFailed =>
      'Mark delivery as failed';

  @override
  String get customerUnreachableEGCustomerIsHere =>
      'e.g. Customer is here but lost the text';

  @override
  String get customerUnreachableNoteForSupportOptional =>
      'Note for support (optional)';

  @override
  String get customerUnreachable2IfTheyStillCan =>
      '2. If they still can’t give the code';

  @override
  String get customerUnreachableChat => 'Chat';

  @override
  String get customerUnreachableText => 'Text';

  @override
  String get customerUnreachableCall => 'Call';

  @override
  String get customerUnreachable1TryToReachThe =>
      '1. Try to reach the customer';

  @override
  String customerUnreachableContactAttempts(Object value) {
    return 'Contact attempts: $value';
  }

  @override
  String get customerUnreachableCustomerUnavailable => 'Customer unavailable';

  @override
  String get customerUnreachableCouldNotUpdateTheDelivery =>
      'Could not update the delivery. Please try again.';

  @override
  String get customerUnreachableCustomerIsnTAnswering =>
      'Customer isn’t answering';

  @override
  String get customerUnreachableCustomerIsnTAtThe =>
      'Customer isn’t at the address';

  @override
  String get customerUnreachableWhyCouldnTYouDeliver =>
      'Why couldn’t you deliver?';

  @override
  String get customerUnreachableCouldNotSendTheRequest =>
      'Could not send the request. Please try again.';

  @override
  String get customerUnreachableCouldNotRecordTheContact =>
      'Could not record the contact. Please try again.';

  @override
  String get deliveryCodeCustomerCanTGiveThe => 'Customer can’t give the code?';

  @override
  String get deliveryCodeCustomerDeliveryCode => 'Customer delivery code';

  @override
  String deliveryCodeReceivedA4DigitCode(Object customerName) {
    return '$customerName received a 4-digit code by text or in the SauriMart app.';
  }

  @override
  String get deliveryCodeAskTheCustomerForTheir =>
      'Ask the customer for their code';

  @override
  String get deliveryCodeDeliveryCode => 'Delivery code';

  @override
  String deliveryFlowWidgetsStepOf4(Object value, Object value2) {
    return 'Step $value of 4: $value2';
  }

  @override
  String get deliveryIssueAddDetailsOptional => 'Add details (optional)';

  @override
  String get deliveryIssueWhatSTheProblem => 'What’s the problem?';

  @override
  String get deliveryIssueCanTCompleteDelivery => 'Can’t complete delivery';

  @override
  String get deliveryIssueCouldNotReportTheProblem =>
      'Could not report the problem. Please try again.';

  @override
  String get deliveryIssueReport => 'Report';

  @override
  String get deliveryIssueGoBack => 'Go back';

  @override
  String get deliveryIssueReportThisDelivery => 'Report this delivery?';

  @override
  String get deliveryOutcomeBackToHome => 'Back to home';

  @override
  String deliveryOutcomeNextStop(Object dropoffAddress) {
    return 'Next stop: $dropoffAddress';
  }

  @override
  String get deliveryOutcomeYouEarned => 'You earned';

  @override
  String get earningsInsightsSetAWeeklyGoal => 'Set a weekly goal';

  @override
  String get earningsInsightsDeliverTodayToKeepIt =>
      'Deliver today to keep it going.';

  @override
  String get earningsInsightsSave => 'Save';

  @override
  String get commonRemove => 'Remove';

  @override
  String get earningsInsightsDeliveriesPerWeek => 'Deliveries per week';

  @override
  String get earningsInsightsWeeklyGoal => 'Weekly goal';

  @override
  String get deliveryLogViewThisMonth => 'View This Month';

  @override
  String get deliveryLogResetFilters => 'Reset Filters';

  @override
  String get deliveryLogWeCouldnTFindAny =>
      'We couldn’t find any deliveries or transactions for the selected filters.';

  @override
  String get deliveryLogNoActivityForTheseFilters =>
      'No activity for these filters.';

  @override
  String get deliveryLogAllTime => 'All Time';

  @override
  String get deliveryLogLastMonth => 'Last Month';

  @override
  String get deliveryLogThisMonth => 'This Month';

  @override
  String get deliveryLogDateFilter => 'Date filter';

  @override
  String get deliveryLogWallet => 'Wallet';

  @override
  String get deliveryLogDelivery => 'Delivery';

  @override
  String get deliveryLogAllActivities => 'All Activities';

  @override
  String get deliveryLogActivityFilter => 'Activity filter';

  @override
  String get deliveryLogARecordOfYourDeliveries =>
      'A record of your deliveries and transactions.';

  @override
  String get deliveryLogDeliveryLog => 'Delivery Log';

  @override
  String get earningsSeeDetails => 'See Details';

  @override
  String get earningsDeliveriesLast7Days => 'Deliveries (last 7 days)';

  @override
  String get earningsNoEarningsYet => 'No earnings yet.';

  @override
  String get commonWeeklySummary => 'Weekly summary';

  @override
  String get earningsTotalEarnings => 'Total Earnings';

  @override
  String get earningsLast7Days => 'Last 7 Days';

  @override
  String earningsMinimumWithdrawal(Object value) {
    return 'Minimum withdrawal: $value.';
  }

  @override
  String get earningsSetUpPayoutMethod => 'Set up payout method';

  @override
  String get earningsAutomaticPayout => 'Automatic payout';

  @override
  String get earningsCurrentBalance => 'Current Balance';

  @override
  String get earningsTrackYourBalanceAndDelivery =>
      'Track your balance and delivery earnings.';

  @override
  String get earningsEarnings => 'Earnings';

  @override
  String earningsWillBeAvailableWhenYour(Object action) {
    return '$action will be available when your account is connected.';
  }

  @override
  String get weeklySummaryRating => 'Rating';

  @override
  String get weeklySummaryReferralBonuses => 'Referral bonuses';

  @override
  String get weeklySummaryBestDay => 'Best day';

  @override
  String get weeklySummaryGoOnlineToReceiveDelivery =>
      'Go online to receive delivery requests near you.';

  @override
  String get weeklySummaryYourFirstEarningWeekIn =>
      'Your first earning week in a while. Nice work!';

  @override
  String get commonTryAgain => 'Try again';

  @override
  String get weeklySummaryNextWeek => 'Next week';

  @override
  String get weeklySummaryPreviousWeek => 'Previous week';

  @override
  String get weeklySummaryYourEarningsAndDeliveriesMonday =>
      'Your earnings and deliveries, Monday to Sunday.';

  @override
  String get dashboardView => 'View';

  @override
  String get dashboardAvailableRequests => 'Available Requests';

  @override
  String get dashboardAvailableBalance => 'Available balance';

  @override
  String get dashboardWelcomeBack => 'Welcome back,';

  @override
  String get homeMatchingInProgress => 'Matching in progress';

  @override
  String get homePoliciesNeedYourReview => 'Policies need your review';

  @override
  String get homeDeliveryInProgress => 'Delivery in progress';

  @override
  String get homeSetUp => 'Set up';

  @override
  String get homeSetUpAPayoutMethod =>
      'Set up a payout method to receive your earnings.';

  @override
  String get homeNotificationPreferencesAreNotConnected =>
      'Notification preferences are not connected yet.';

  @override
  String get homePreferencesNotSaved => 'Preferences not saved';

  @override
  String get homeAccountSettingsAreNotConnected =>
      'Account settings are not connected yet.';

  @override
  String get homeSettings => 'Settings';

  @override
  String get homeAccount => 'Account';

  @override
  String get homeEarnings => 'Earnings';

  @override
  String get homeHome => 'Home';

  @override
  String get homeRequestNoLongerAvailable => 'Request no longer available';

  @override
  String get homeCouldNotUpdateYourOffline =>
      'Could not update your offline status. Check your connection.';

  @override
  String get homeStatusUpdateUnavailable => 'Status update unavailable';

  @override
  String get homeUnableToChangeAvailability => 'Unable to change availability';

  @override
  String get homeLocationUpdateUnavailable => 'Location update unavailable';

  @override
  String get homeSaurimartUsesYourLocationWhile =>
      'SauriMart Rider collects location data while you are online to find nearby deliveries and share delivery progress with dispatch, even when the app is in the background or not in use. Allow location all the time in device settings.';

  @override
  String get homeLocationWhileOnline => 'Location while online';

  @override
  String get homeYourIdentityAndVehicleMust =>
      'Your identity and vehicle must be approved before you can go online. Open Account to continue setup.';

  @override
  String get homeCompleteVerification => 'Complete verification';

  @override
  String get homeReviewPolicies => 'Review policies';

  @override
  String get homeNotNow => 'Not now';

  @override
  String get homeReviewAndAcceptTheRequired =>
      'Review and accept the required policies to continue.';

  @override
  String get homePolicyAcceptanceRequired => 'Policy acceptance required';

  @override
  String get serverRiderHomeCouldNotLoadSupportTickets =>
      'Could not load support tickets. Retry';

  @override
  String get serverRiderHomeCouldNotLoadReferralsRetry =>
      'Could not load referrals. Retry';

  @override
  String get serverRiderHomeSupport => 'Support';

  @override
  String get serverRiderHomeYourActiveDeliveryRemainsAvailable =>
      'Your active delivery remains available while service permits.';

  @override
  String get serverRiderHomeScheduledMaintenance => 'Scheduled maintenance';

  @override
  String get identityVerificationLivenessCheck => 'Liveness check';

  @override
  String get identityVerificationYourIdentityDetailsHaveBeen =>
      'Your identity details have been saved. Your application can enter review once all required identity and vehicle details are complete.';

  @override
  String get identityVerificationEditDocumentDetails => 'Edit document details';

  @override
  String get identityVerificationLivenessCheckCompleted =>
      'Liveness check completed';

  @override
  String get identityVerificationIdNumberMatched => 'ID number matched';

  @override
  String get identityVerificationYourDocumentAndLivenessCheck =>
      'Your document and liveness check are ready to submit for review.';

  @override
  String get identityVerificationBackToDocument => 'Back to document';

  @override
  String get identityVerificationLookAtTheCameraAnd =>
      'Look at the camera and follow the on-screen instructions. Find a well-lit place and remove anything covering your face.';

  @override
  String get identityVerificationIdNumber => 'ID number';

  @override
  String get identityVerificationNigeria => 'Nigeria';

  @override
  String get identityVerificationGhana => 'Ghana';

  @override
  String get identityVerificationEnterYourIdNumberThen =>
      'Enter your ID number, then photograph your document in a well-lit place.';

  @override
  String get identityVerificationHelpKeepSaurimartSecureFor =>
      'Help keep SauriMart secure for everyone.';

  @override
  String get identityVerificationASaferCommunity => 'A safer community';

  @override
  String get identityVerificationReceiveYourEarningsInYour =>
      'Receive your earnings in your chosen account.';

  @override
  String get identityVerificationGetPaid => 'Get paid';

  @override
  String get identityVerificationGetVerifiedToGoOnline =>
      'Get verified to go online and receive delivery requests.';

  @override
  String get identityVerificationAccessDeliveries => 'Access deliveries';

  @override
  String get identityVerificationWhyVerifyYourIdentity =>
      'Why verify your identity?';

  @override
  String get identityVerificationVerifyYourIdentityToActivate =>
      'Verify your identity to activate your rider account and start receiving deliveries.';

  @override
  String get identityVerificationReviewDetails => 'Review Details';

  @override
  String get identityVerificationToUpdateVerifiedIdentityInformation =>
      'To update verified identity information, open Account and raise a support ticket.';

  @override
  String get identityVerificationDocumentImageIsNotAvailable =>
      'Document image is not available.';

  @override
  String get identityVerificationUploadedDocument2 => 'Uploaded Document';

  @override
  String get identityVerificationVerificationDetails => 'Verification Details';

  @override
  String get identityVerificationYourIdentityHasBeenVerified =>
      'Your identity has been verified and your account is all set.';

  @override
  String get identityVerificationVerified => 'Verified';

  @override
  String get identityVerificationVerifyYourIdentityToKeep =>
      'Verify your identity to keep your rider account active.';

  @override
  String get identityVerificationView => 'View';

  @override
  String get identityVerificationUnableToLoadTheDocument =>
      'Unable to load the document. Please try again.';

  @override
  String get identityVerificationUploadedDocument => 'Uploaded document';

  @override
  String get identityVerificationOpenAppSettings => 'Open app settings';

  @override
  String get maintenanceCheckAgain => 'Check again';

  @override
  String get maintenanceViewActiveDelivery => 'View active delivery';

  @override
  String get maintenanceOnAnActiveDeliveryYou =>
      'On an active delivery? You can still view your delivery and contact support when service is available.';

  @override
  String get maintenanceTimesMayChangeWeLl =>
      'Times may change. We’ll keep you updated.';

  @override
  String get maintenanceScheduledMaintenance => 'Scheduled maintenance';

  @override
  String get deliveryNavigationOpenMapsApp => 'Open maps app';

  @override
  String get googleGuidanceOpenInMapsApp => 'Open in maps app';

  @override
  String get googleGuidanceEnd => 'End';

  @override
  String get navigationPracticeNetworkLoss => 'Network loss';

  @override
  String get navigationPracticeWeakGps => 'Weak GPS';

  @override
  String get navigationPracticeDeviate => 'Deviate';

  @override
  String get navigationPracticePreviewPracticeRoute => 'Preview practice route';

  @override
  String get navigationPracticeRecordedTraceOptionalJson =>
      'Recorded trace (optional JSON)';

  @override
  String get navigationPracticeLatitudeLongitude => 'Latitude, longitude';

  @override
  String get navigationPracticeDestinationCoordinates =>
      'Destination coordinates';

  @override
  String get navigationPracticeStartingCoordinates => 'Starting coordinates';

  @override
  String get navigationPracticePracticeNavigation => 'Practice navigation';

  @override
  String get navigationPracticePracticeDestination => 'Practice destination';

  @override
  String get offlineRegionSectionRestorePrevious => 'Restore previous';

  @override
  String get offlineRegionSectionUpdate => 'Update';

  @override
  String get offlineRegionSectionYouReNotOnWi =>
      'You’re not on Wi-Fi. This download uses mobile data.';

  @override
  String get offlineRegionSectionKeepsTheMapVisibleWithout =>
      'Keeps the map visible without signal. Turn-by-turn routes still need a connection for now.';

  @override
  String get offlineRegionSectionNoOfflineMapIsAvailable =>
      'No offline map is available for your area yet.';

  @override
  String get offlineRegionSectionOfflineMap => 'Offline map';

  @override
  String get notificationsNoNotificationsYet => 'No notifications yet';

  @override
  String get notificationsStayUpdatedOnYourDeliveries =>
      'Stay updated on your deliveries, account and more.';

  @override
  String get notificationsNotifications => 'Notifications';

  @override
  String get notificationsNotificationSettings => 'Notification settings';

  @override
  String get notificationsMarkAllAsRead => 'Mark all as read';

  @override
  String get notificationsPleaseTryAgain => 'Please try again.';

  @override
  String get notificationsCouldNotUpdateNotifications =>
      'Could not update notifications';

  @override
  String get sauriNotificationBannerDismissNotification =>
      'Dismiss notification';

  @override
  String get sauriNotificationBannerDismiss => 'Dismiss';

  @override
  String get sauriNotificationCardExpired => 'Expired';

  @override
  String get sauriNotificationDetailsThisRequestHasExpired =>
      'This request has expired.';

  @override
  String get sauriNotificationDetailsNotification => 'Notification';

  @override
  String get sauriNotificationOverlayPickup => 'Pickup';

  @override
  String get sauriNotificationOverlayEstEarnings => 'Est. earnings';

  @override
  String sauriNotificationOverlaySecondsLeft(Object seconds) {
    return '$seconds seconds left';
  }

  @override
  String get sauriNotificationPermissionTurnOn => 'Turn on';

  @override
  String get sauriNotificationPermissionNotificationsAreOffYouMay =>
      'Notifications are off. You may miss delivery requests while the app is closed.';

  @override
  String get sauriNotificationPermissionYouCanChangeThisAny =>
      'You can change this any time in Settings › Notifications.';

  @override
  String get sauriNotificationPermissionNotNow => 'Not now';

  @override
  String get sauriNotificationPermissionTurnOnNotifications =>
      'Turn on notifications';

  @override
  String get sauriNotificationPermissionDeliveryRequestsExpireQuicklyTurn =>
      'Delivery requests expire quickly. Turn on notifications so you hear about them even when SauriMart Rider is in the background.';

  @override
  String get sauriNotificationPermissionNeverMissADelivery =>
      'Never miss a delivery';

  @override
  String get launchGetStarted => 'Get Started';

  @override
  String get launchAcceptDeliveryRequestsHitThe =>
      'Accept delivery requests, hit the road, and get paid for every trip you complete with SauriMart.';

  @override
  String get launchRideWithUsEarnWith => 'Ride with Us.\nEarn with Us.';

  @override
  String get launchSaurimart => 'SauriMart';

  @override
  String get launchYourSavedSessionCouldNot =>
      'Your saved session could not be accessed. Please try again.';

  @override
  String get launchUnableToRestoreYourSession =>
      'Unable to restore your session';

  @override
  String get onboardingSetYourAvailability => 'Set your availability';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get payoutMethodAccountHolder => 'Account holder';

  @override
  String get payoutMethodPayoutDetailsSubmitted => 'Payout details submitted';

  @override
  String get payoutMethodNameRegisteredOnTheAccount =>
      'Name registered on the account';

  @override
  String get payoutMethodAccountHolderName => 'Account holder name';

  @override
  String get payoutMethodSelectWhereYouWantYour =>
      'Select where you want your earnings sent.';

  @override
  String get payoutMethodChooseAPayoutMethod => 'Choose a payout method';

  @override
  String get payoutMethodSelectAProvider => 'Select a provider';

  @override
  String get payoutMethodEnterYourBankName => 'Enter your bank name';

  @override
  String get payoutMethodActive => 'Active';

  @override
  String get payoutMethodNoPayoutMethodSetUp => 'No payout method set up yet';

  @override
  String get payoutMethodAccountDetailsAreUnavailableRefresh =>
      'Account details are unavailable. Refresh your account to view them.';

  @override
  String get payoutMethodPayoutMethodConfigured => 'Payout method configured';

  @override
  String get payoutMethodChooseHowYouDLike =>
      'Choose how you’d like to receive your earnings.';

  @override
  String get policiesCouldNotLoadThisPolicy =>
      'Could not load this policy version. Please try again.';

  @override
  String policiesVersion2(Object version) {
    return 'Version $version';
  }

  @override
  String policiesVersion(Object version, Object state) {
    return 'Version $version · $state';
  }

  @override
  String get policiesNoPoliciesAreCurrentlyAvailable =>
      'No policies are currently available.';

  @override
  String get policiesCouldNotLoadPoliciesCheck =>
      'Could not load policies. Check your connection and try again.';

  @override
  String get policiesReviewYourCurrentPoliciesAnd =>
      'Review your current policies and acceptance.';

  @override
  String get policiesTermsPolicies => 'Terms & Policies';

  @override
  String get countryChangeWithdrawRequest => 'Withdraw request';

  @override
  String get countryChangeSendRequest => 'Send request';

  @override
  String get countryChangeWhyAreYouMoving => 'Why are you moving?';

  @override
  String countryChangeMoveTo(Object toCountry) {
    return 'Move to $toCountry?';
  }

  @override
  String get personalInformationRetryCountries => 'Retry countries';

  @override
  String get personalInformationEditInformation => 'Edit information';

  @override
  String get personalInformationYourAccountDetails => 'Your account details.';

  @override
  String get personalInformationPersonalInformation => 'Personal Information';

  @override
  String get personalInformationPleaseTryAgain => 'Please try again.';

  @override
  String get personalInformationCouldNotSaveChanges => 'Could not save changes';

  @override
  String get personalInformationYourAccountDetailsHaveBeen =>
      'Your account details have been updated.';

  @override
  String get personalInformationInformationUpdated => 'Information updated';

  @override
  String get personalInformationAccountChangesCanBeSaved =>
      'Account changes can be saved once your account is connected.';

  @override
  String get personalInformationCountryChangeRequestsAreNot =>
      'Country-change requests are not available yet. Your current country has not changed.';

  @override
  String get personalInformationCountryChangeRequiresReview =>
      'Country change requires review';

  @override
  String get personalInformationCouldNotWithdrawTheRequest =>
      'Could not withdraw the request';

  @override
  String get personalInformationRequestNotSent => 'Request not sent';

  @override
  String get personalInformationSupportWillReviewYourCountry =>
      'Support will review your country change.';

  @override
  String get personalInformationRequestSent => 'Request sent';

  @override
  String get personalInformationWithdrawYourCurrentCountryChange =>
      'Withdraw your current country change request to make a new one.';

  @override
  String get personalInformationRequestAlreadyWaiting =>
      'Request already waiting';

  @override
  String get profileViewDetails => 'View Details';

  @override
  String get profileSignOutOfYourAccount => 'Sign out of your account';

  @override
  String get profileLogOut => 'Log Out';

  @override
  String get profileAccount => 'Account';

  @override
  String get profileInviteAFellowRiderAnd =>
      'Invite a fellow rider and earn bonuses on their deliveries.';

  @override
  String get profileReferAFriendEarnRewards => 'Refer a Friend, Earn Rewards';

  @override
  String profileHello(Object name) {
    return 'Hello, $name';
  }

  @override
  String get profileUpdate => 'Update';

  @override
  String get profileCouldNotOpenTheUpdate =>
      'Could not open the update link. Please try again.';

  @override
  String get profileUpdateSaurimartRiderToGet =>
      'Update SauriMart Rider to get the latest improvements.';

  @override
  String get profileANewVersionIsAvailable => 'A new version is available';

  @override
  String get profileAddAndManageYourDelivery =>
      'Add and manage your delivery vehicle.';

  @override
  String get profileVehicleDetails => 'Vehicle details';

  @override
  String get profileVerifyYourPersonalDetailsAnd =>
      'Verify your personal details and ID.';

  @override
  String get profileIdentityVerification => 'Identity Verification';

  @override
  String get profileManageYourVerificationAndVehicle =>
      'Manage your verification and vehicle information.';

  @override
  String get profileProfileDetails => 'Profile details';

  @override
  String get profileThisFeatureWillBeAvailable =>
      'This feature will be available when connected to your account.';

  @override
  String get referralsShareYourCodeToGet => 'Share your code to get started.';

  @override
  String get referralsNoReferralsYet => 'No referrals yet';

  @override
  String get referralsYourReferrals => 'Your Referrals';

  @override
  String get referralsHowItWorks => 'How it Works';

  @override
  String get referralsTotalEarned => 'Total Earned';

  @override
  String get referralsSuccessfulReferrals => 'Successful Referrals';

  @override
  String get referralsShare => 'Share';

  @override
  String get referralsCopyCode2 => 'Copy Code';

  @override
  String get referralsYourReferralCode => 'Your Referral Code';

  @override
  String get referralsInviteFriendsToJoinSaurimart =>
      'Invite friends to join SauriMart.';

  @override
  String get referralsInviteAFriendEarnRewards =>
      'Invite a Friend,\nEarn Rewards';

  @override
  String get referralsInviteFriendsAndEarnRewards =>
      'Invite friends and earn rewards.';

  @override
  String get referralsReferAFriend => 'Refer a Friend';

  @override
  String get referralsCopyCode => 'Copy code';

  @override
  String referralsJoinMeAsASaurimart(Object value) {
    return 'Join me as a SauriMart rider! Use my referral code: $value';
  }

  @override
  String get referralsShareYourReferralCode => 'Share your referral code';

  @override
  String get referralsReferralCodeCopied => 'Referral code copied.';

  @override
  String get referralsCopied => 'Copied';

  @override
  String get reviewsCustomer => 'Customer';

  @override
  String reviewsOutOf5Stars(Object rating) {
    return '$rating out of 5 stars';
  }

  @override
  String get reviewsNoReviewsYet => 'No reviews yet.';

  @override
  String get reviewsReviewDetails => 'Review Details';

  @override
  String reviewsLatest(Object reviews) {
    return 'Latest $reviews';
  }

  @override
  String get reviewsRatingBreakdown => 'Rating breakdown';

  @override
  String get reviewsRatingsFromCustomersOnYour =>
      'Ratings from customers on your deliveries.';

  @override
  String get reviewsReviews => 'Reviews';

  @override
  String get safetySendAgain => 'Send again';

  @override
  String get safetySendsYourLocationToThe =>
      'Sends your location to the SauriMart safety team. It does not call the police; use the call button below for that.';

  @override
  String get safetyHoldToSendSos => 'Hold to send SOS';

  @override
  String get safetyWhatIsHappening => 'What is happening?';

  @override
  String get safetyForALostOrderPayment =>
      'For a lost order, payment or account problem, use Help Center instead; it does not alert the safety team.';

  @override
  String get safetySave => 'Save';

  @override
  String get safetyPhoneNumber => 'Phone number';

  @override
  String get safetyName => 'Name';

  @override
  String get safetySomeoneWhoCanReceiveYour =>
      'Someone who can receive your trip location by text. Saved on this phone only.';

  @override
  String get safetyTrustedContact => 'Trusted contact';

  @override
  String get safetyTurnOnLocationToShare =>
      'Turn on location to share your trip.';

  @override
  String get safetySosNotSent => 'SOS not sent';

  @override
  String get safetyLocationUnavailable => 'Location unavailable';

  @override
  String get licensesCouldNotLoadLicences => 'Could not load licences.';

  @override
  String get licensesMapDataOpenstreetmapContributors =>
      'Map data © OpenStreetMap contributors';

  @override
  String get licensesSoftwareAndDataUsedBy =>
      'Software and data used by SauriMart Rider.';

  @override
  String get licensesOpenSourceLicences => 'Open-source licences';

  @override
  String get navigationSettingsYourChoiceAppliesWhenYou =>
      'Your choice applies when you navigate to a pickup or drop-off.';

  @override
  String get navigationSettingsGoodToKnow => 'Good to know';

  @override
  String get navigationSettingsPracticeSaurimartNavigation =>
      'Practice SauriMart Navigation';

  @override
  String get navigationSettingsChooseTheNavigationAppYou =>
      'Choose the navigation app you want to use for your deliveries.';

  @override
  String get navigationSettingsNavigationApp => 'Navigation App';

  @override
  String get securityKeepYourAccountSecure => 'Keep your account secure';

  @override
  String get securityChangingYourPasswordSignsYou =>
      'Changing your password signs you out on all devices.';

  @override
  String get securityAtLeast8Characters => '✓  At least 8 characters';

  @override
  String get securityPasswordRequirements => 'Password requirements';

  @override
  String get securityAfterYouEnterYourPassword =>
      'After you enter your password, a verification code is required to sign in. Sign-in verification cannot be changed in the app currently.';

  @override
  String get securitySignInVerification => 'Sign-in verification';

  @override
  String get securityTwoFactorAuthentication => 'Two-factor authentication';

  @override
  String get securityUpdateYourAccountPassword =>
      'Update your account password.';

  @override
  String get securityChangePassword => 'Change password';

  @override
  String get securityForYourSecurityPleaseSign =>
      'For your security, please sign in again with your new password.';

  @override
  String get securityPasswordChanged => 'Password changed';

  @override
  String get settingsTextsWhenAPayoutFails =>
      'Texts when a payout fails or your verification needs action';

  @override
  String get settingsSmsAlerts => 'SMS Alerts';

  @override
  String get settingsVerificationAndPayoutUpdatesTo =>
      'Verification and payout updates to your verified email';

  @override
  String get settingsEmailNotifications => 'Email Notifications';

  @override
  String get settingsAlertsAboutYourEarningsAnd =>
      'Alerts about your earnings and payouts';

  @override
  String get settingsEarningsPayouts => 'Earnings & Payouts';

  @override
  String get settingsUpdatesOnPickupDeliveryAnd =>
      'Updates on pickup, delivery and completion';

  @override
  String get settingsDeliveryUpdates => 'Delivery Updates';

  @override
  String get settingsGetNotifiedAboutNewDelivery =>
      'Get notified about new delivery requests';

  @override
  String get settingsDeliveryRequests => 'Delivery Requests';

  @override
  String get settingsGetImportantUpdatesAboutDeliveries =>
      'Get important updates about deliveries, earnings and your account.';

  @override
  String get settingsStayInTheLoop => 'Stay in the loop';

  @override
  String get settingsPermanentlyCloseYourRiderAccount =>
      'Permanently close your rider account';

  @override
  String get settingsDeleteAccount => 'Delete Account';

  @override
  String get settingsSoftwareAndDataSaurimartRider =>
      'Software and data SauriMart Rider uses';

  @override
  String get settingsOpenSourceLicences => 'Open-source licences';

  @override
  String get settingsAppVersion => 'App Version';

  @override
  String get settingsTermsPrivacyAndDataUse => 'Terms, privacy and data use';

  @override
  String get settingsTermsPolicies => 'Terms & Policies';

  @override
  String get settingsGetHelpFaqsAndSupport => 'Get help, FAQs and support';

  @override
  String get settingsHelpCenter => 'Help Center';

  @override
  String get settingsManageNavigationAndPracticeMode =>
      'Manage navigation and practice mode';

  @override
  String get settingsNavigation => 'Navigation';

  @override
  String get settingsPasswordAndAccountSecurity =>
      'Password and account security';

  @override
  String get settingsSecurityAccount => 'Security & Account';

  @override
  String get settingsChooseWhatUpdatesYouReceive =>
      'Choose what updates you receive';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get settingsThisFeatureWillBeAvailable =>
      'This feature will be available when your account is connected.';

  @override
  String get twoFactorPassword => 'Password';

  @override
  String get twoFactorConfirmItSYou => 'Confirm it’s you.';

  @override
  String get twoFactorDone => 'Done';

  @override
  String get twoFactorIVeSavedMyRecovery => 'I’ve saved my recovery codes';

  @override
  String get twoFactorCopyAllCodes => 'Copy all codes';

  @override
  String get twoFactorRecoveryCodesCopied => 'Recovery codes copied.';

  @override
  String get twoFactorRecoveryCodes => 'Recovery codes';

  @override
  String get twoFactorCodeFromYourApp => 'Code from your app';

  @override
  String get twoFactor2EnterThe6Digit => '2. Enter the 6-digit code';

  @override
  String get twoFactorSetupKeyCopied => 'Setup key copied.';

  @override
  String get twoFactorCopySetupKey => 'Copy setup key';

  @override
  String get twoFactorCanTScanEnterThis =>
      'Can’t scan? Enter this setup key instead:';

  @override
  String get twoFactorAuthenticatorQrCode => 'Authenticator QR code';

  @override
  String get twoFactorInYourAuthenticatorAppAdd =>
      'In your authenticator app, add an account and scan the code.';

  @override
  String get twoFactor1ScanThisQrCode => '1. Scan this QR code';

  @override
  String get twoFactorSetUpAuthenticator => 'Set up authenticator';

  @override
  String get twoFactorTurnOffTwoStepVerification =>
      'Turn off two-step verification';

  @override
  String get twoFactorCreateNewRecoveryCodes => 'Create new recovery codes';

  @override
  String get twoFactorSetUpAuthenticatorApp => 'Set up authenticator app';

  @override
  String get twoFactorUseAnAuthenticatorAppAs =>
      'Use an authenticator app as a second step when you sign in.';

  @override
  String get twoFactorTwoStepVerification => 'Two-step verification';

  @override
  String get twoFactorCouldnTConfirmItS => 'Couldn’t confirm it’s you';

  @override
  String get twoFactorSignInUsesEmailedCodes =>
      'Sign-in uses emailed codes again.';

  @override
  String get twoFactorTwoStepVerificationIsOff =>
      'Two-step verification is off';

  @override
  String get helpCenterOrEmailUsAt => 'Or email us at ';

  @override
  String get helpCenterChatWithSupport => 'Chat with Support';

  @override
  String get helpCenterGetInTouchWithOur =>
      'Get in touch with our support team.';

  @override
  String get helpCenterStillNeedHelp => 'Still need help?';

  @override
  String get helpCenterNoMatchingQuestionsTryAnother =>
      'No matching questions. Try another search or topic.';

  @override
  String get helpCenterClearTopic => 'Clear topic';

  @override
  String get helpCenterFrequentlyAskedQuestions => 'Frequently asked questions';

  @override
  String get helpCenterBrowseByTopic => 'Browse by topic';

  @override
  String get helpCenterSearchForAQuestion => 'Search for a question';

  @override
  String get helpCenterFindAnswersToCommonQuestions =>
      'Find answers to common questions or get support.';

  @override
  String get helpCenterHowCanWeHelpYou => 'How can we help you?';

  @override
  String get helpCenterFindAnswersAndGetSupport =>
      'Find answers and get support.';

  @override
  String get helpCenterHelpCenter => 'Help Center';

  @override
  String helpCenterCouldNotOpenAnEmail(Object supportEmail) {
    return 'Could not open an email app. Email $supportEmail.';
  }

  @override
  String get helpCenterEmailAppUnavailable => 'Email app unavailable';

  @override
  String get helpCenterDispatchChatWillBeAvailable =>
      'Dispatch chat will be available when support is connected.';

  @override
  String get supportChatTypeAMessage => 'Type a message...';

  @override
  String get supportChatNotSentTapToRetry => 'Not sent · Tap to retry';

  @override
  String get supportChatSendAMessageToStart =>
      'Send a message to start the conversation.';

  @override
  String get supportChatSaurimartSupport => 'SauriMart Support';

  @override
  String get supportChatStartAConversationWhenYou =>
      'Start a conversation when you need help.';

  @override
  String get supportChatNoSupportChatsYet => 'No support chats yet';

  @override
  String get supportChatYourConversationsWithSaurimartSupport =>
      'Your conversations with SauriMart Support.';

  @override
  String get supportChatSupportChats => 'Support Chats';

  @override
  String get supportChatMaybeLater => 'Maybe later';

  @override
  String get supportChatStartChat => 'Start Chat';

  @override
  String get supportChatGetQuickAndReliableHelp =>
      'Get quick and reliable help from the SauriMart team, right in the app.';

  @override
  String get supportChatChatWithSupport => 'Chat with Support';

  @override
  String get supportChatMessageNotSent => 'Message not sent';

  @override
  String get supportTicketsWriteAMessage => 'Write a message';

  @override
  String get supportTicketsMessagingIsAvailableOnceSupport =>
      'Messaging is available once support is connected.';

  @override
  String get supportTicketsStatusHistory => 'Status History';

  @override
  String get supportTicketsNoMessagesYet => 'No messages yet.';

  @override
  String get supportTicketsConversation => 'Conversation';

  @override
  String get supportTicketsAttachment => 'Attachment';

  @override
  String get supportTicketsTicketDetails => 'Ticket Details';

  @override
  String get supportTicketsReturnToTicket => 'Return to Ticket';

  @override
  String get supportTicketsCouldnTSubmitTicket => 'Couldn’t submit ticket';

  @override
  String get supportTicketsBackToTickets => 'Back to Tickets';

  @override
  String get supportTicketsViewTicketDetails => 'View Ticket Details';

  @override
  String get supportTicketsYourTicketWillBeSaved =>
      'Your ticket will be saved for this session. Submission is not connected yet.';

  @override
  String get supportTicketsRemoveAttachment => 'Remove attachment';

  @override
  String get supportTicketsJpgPngOrPdfUp => 'JPG, PNG or PDF, up to 5 MB';

  @override
  String get supportTicketsAttachmentOptional => 'Attachment (Optional)';

  @override
  String get supportTicketsPleaseProvideAsMuchDetail =>
      'Please provide as much detail as possible so we can assist you quickly.';

  @override
  String get supportTicketsMessageDetails => 'Message (Details) *';

  @override
  String get supportTicketsSelectACategory => 'Select a category';

  @override
  String get supportTicketsCategory2 => 'Category';

  @override
  String get supportTicketsCategory => 'Category *';

  @override
  String get supportTicketsEGPayoutNotReceived => 'e.g. Payout not received';

  @override
  String get supportTicketsTicketSubject => 'Ticket Subject *';

  @override
  String get supportTicketsLogAnIssueAskA =>
      'Log an issue, ask a question or report a problem.';

  @override
  String get supportTicketsNeedAssistance => 'Need assistance?';

  @override
  String get supportTicketsTellUsWhatSGoing =>
      'Tell us what’s going on and we’ll help you out.';

  @override
  String get supportTicketsCreateNewTicket => 'Create New Ticket';

  @override
  String get supportTicketsNeedAHandCreateA =>
      'Need a hand? Create a ticket to get started.';

  @override
  String get supportTicketsSearchTickets => 'Search tickets...';

  @override
  String get supportTicketsNewTicket => 'New Ticket';

  @override
  String get supportTicketsCreateASupportTicketAnd =>
      'Create a support ticket and our team will get back to you as soon as possible.';

  @override
  String get supportTicketsNeedHelp => 'Need help?';

  @override
  String get supportTicketsYouHavenTRaisedAny =>
      'You haven’t raised any support requests.\nNeed help with your account, earnings or deliveries?';

  @override
  String get supportTicketsNoSupportTicketsYet => 'No support tickets yet';

  @override
  String get vehicleToDeliverWithADifferent =>
      'To deliver with a different vehicle, update it here. Your account keeps one vehicle.';

  @override
  String get vehicleUpdateVehicle => 'Update Vehicle';

  @override
  String get vehicleReviewStatus => 'Review Status';

  @override
  String get vehicleRegistrationNumber => 'Registration Number';

  @override
  String get vehicleEdit => 'Edit';

  @override
  String get vehicleDocumentStatus => 'Document Status';

  @override
  String get vehicleAddAnotherVehicle => 'Add Another Vehicle';

  @override
  String get vehicleOpenAppSettings => 'Open app settings';

  @override
  String get vehicleCaptureClearPhotosOfThe =>
      'Capture clear photos of the required documents.';

  @override
  String get vehicleVehicleDocuments => 'Vehicle Documents *';

  @override
  String get vehicleEGGh12316 => 'e.g. GH-123-16';

  @override
  String get vehicleEGHondaCg125 => 'e.g. Honda CG 125';

  @override
  String get vehicleCar => 'Car';

  @override
  String get vehicleBicycle => 'Bicycle';

  @override
  String get vehicleBike => 'Bike';

  @override
  String get vehicleSelectVehicleType => 'Select vehicle type';

  @override
  String get vehicleVehicleType => 'Vehicle Type';

  @override
  String get vehicleThisRemovesTheVehicleAnd =>
      'This removes the vehicle and its documents from this session.';

  @override
  String get vehicleRemoveVehicle => 'Remove vehicle?';

  @override
  String get vehicleWeCouldnTSubmitYour =>
      'We couldn’t submit your vehicle. Check your connection and try again.';

  @override
  String get feedbackDismissMessage => 'Dismiss message';

  @override
  String get feedbackThisPartOfTheApp =>
      'This part of the app couldn’t be displayed. Please try again.';

  @override
  String get dropdownNoMatchingOptions => 'No matching options.';

  @override
  String get dropdownSearchOptions => 'Search options';

  @override
  String get sauriErrorStateSignOut => 'Sign out';

  @override
  String get sauriMapMapAvailableOnAndroidAnd =>
      'Map available on Android and iOS';

  @override
  String get deleteAccountTitle => 'Delete account';

  @override
  String get deleteAccountSubtitle =>
      'Permanently close your SauriMart Rider account';

  @override
  String get deleteAccountWhatHappens => 'What happens';

  @override
  String get deleteAccountErased =>
      'Your name, contact details, ID documents, photos, payout account, vehicle details and location are erased, and you are signed out everywhere.';

  @override
  String get deleteAccountBalance =>
      'Withdraw your balance first. If it is below the minimum withdrawal, contact support for a final settlement.';

  @override
  String get deleteAccountRecordsKept =>
      'Payment and tax records are kept for six years without your name or contact details, as the law requires, then anonymised.';

  @override
  String get deleteAccountPermanent =>
      'This cannot be undone. To ride again you would need a new account.';

  @override
  String get deleteAccountConfirmItsYou => 'Confirm it’s you';

  @override
  String get deleteAccountNoMethod =>
      'We can’t confirm it’s you from this device. Contact support to delete your account.';

  @override
  String get deleteAccountMethodPassword => 'Enter my password';

  @override
  String get deleteAccountMethodGoogle => 'Sign in with Google again';

  @override
  String get deleteAccountMethodApple => 'Sign in with Apple again';

  @override
  String get deleteAccountMethodEmail => 'Email me a code';

  @override
  String get deleteAccountPasswordLabel => 'Password';

  @override
  String deleteAccountCodeHint(String email) {
    return 'We’ll send a 6-digit code to $email.';
  }

  @override
  String get deleteAccountEmailCodeLabel => 'Email code';

  @override
  String get deleteAccountSendCode => 'Send code';

  @override
  String get deleteAccountResendCode => 'Resend';

  @override
  String get deleteAccountCodeSent => 'Code sent. Check your email.';

  @override
  String get deleteAccountTotpLabel => 'Authenticator code';

  @override
  String get deleteAccountUnderstand =>
      'I understand my account will be deleted permanently.';

  @override
  String get deleteAccountButton => 'Delete my account';

  @override
  String get deleteAccountDeleting => 'Deleting…';

  @override
  String get deleteAccountDone => 'Your account has been deleted.';

  @override
  String get deleteAccountFailedTitle => 'Account not deleted';

  @override
  String get deleteAccountFailed =>
      'We couldn’t delete your account. Please try again.';

  @override
  String get deleteAccountRetry => 'Try again';
}

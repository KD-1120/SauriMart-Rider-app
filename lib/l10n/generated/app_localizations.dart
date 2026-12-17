import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// App name shown by the operating system.
  ///
  /// In en, this message translates to:
  /// **'SauriMart Rider'**
  String get appTitle;

  /// No description provided for @settingsSafetyTitle.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get settingsSafetyTitle;

  /// No description provided for @settingsSafetySubtitle.
  ///
  /// In en, this message translates to:
  /// **'SOS, emergency calls and trip sharing'**
  String get settingsSafetySubtitle;

  /// No description provided for @settingsLowDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Low-data mode'**
  String get settingsLowDataTitle;

  /// No description provided for @settingsLowDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Refresh less often, smaller photos, map on request'**
  String get settingsLowDataSubtitle;

  /// No description provided for @safetyScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get safetyScreenTitle;

  /// No description provided for @safetyHoldForSos.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to alert SauriMart'**
  String get safetyHoldForSos;

  /// No description provided for @safetyCallEmergency.
  ///
  /// In en, this message translates to:
  /// **'Call emergency services'**
  String get safetyCallEmergency;

  /// Subtitle under the emergency call button.
  ///
  /// In en, this message translates to:
  /// **'Police, ambulance and fire · {number}'**
  String safetyCallEmergencySubtitle(String number);

  /// No description provided for @safetyAlerted.
  ///
  /// In en, this message translates to:
  /// **'SauriMart safety team alerted'**
  String get safetyAlerted;

  /// No description provided for @safetyImSafe.
  ///
  /// In en, this message translates to:
  /// **'I\'m safe'**
  String get safetyImSafe;

  /// No description provided for @availabilityTitle.
  ///
  /// In en, this message translates to:
  /// **'Availability & shifts'**
  String get availabilityTitle;

  /// Seats remaining on a shift.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 place left} other{{count} places left}}'**
  String shiftPlacesLeft(int count);

  /// No description provided for @streakDays.
  ///
  /// In en, this message translates to:
  /// **'{days}-day streak'**
  String streakDays(int days);

  /// No description provided for @authCodeDigitOf.
  ///
  /// In en, this message translates to:
  /// **'Digit {value} of {length}'**
  String authCodeDigitOf(Object value, Object length);

  /// No description provided for @authCodeEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get authCodeEmailAddress;

  /// No description provided for @authCodeXxxxxXxxxx.
  ///
  /// In en, this message translates to:
  /// **'XXXXX-XXXXX'**
  String get authCodeXxxxxXxxxx;

  /// No description provided for @authCodeRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Recovery code'**
  String get authCodeRecoveryCode;

  /// No description provided for @authCodeResendEmailCode.
  ///
  /// In en, this message translates to:
  /// **'Resend email code'**
  String get authCodeResendEmailCode;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @authCodeCodeVerificationRequiresAConnection.
  ///
  /// In en, this message translates to:
  /// **'Code verification requires a connection to SauriMart.'**
  String get authCodeCodeVerificationRequiresAConnection;

  /// No description provided for @authCodeVerificationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Verification unavailable'**
  String get authCodeVerificationUnavailable;

  /// No description provided for @authCodeCouldNotVerifyCode.
  ///
  /// In en, this message translates to:
  /// **'Could not verify code'**
  String get authCodeCouldNotVerifyCode;

  /// No description provided for @authCodeTheCodeMayBeIncorrect.
  ///
  /// In en, this message translates to:
  /// **'The code may be incorrect or expired. Please try again.'**
  String get authCodeTheCodeMayBeIncorrect;

  /// No description provided for @commonPleaseCheckYourConnectionAnd.
  ///
  /// In en, this message translates to:
  /// **'Please check your connection and try again.'**
  String get commonPleaseCheckYourConnectionAnd;

  /// No description provided for @authCodeCouldNotSendCode.
  ///
  /// In en, this message translates to:
  /// **'Could not send code'**
  String get authCodeCouldNotSendCode;

  /// No description provided for @authCodePleaseTryAgainIfThe.
  ///
  /// In en, this message translates to:
  /// **'Please try again. If the verification session expired, start again.'**
  String get authCodePleaseTryAgainIfThe;

  /// No description provided for @authCodeCheckYourEmailForA.
  ///
  /// In en, this message translates to:
  /// **'Check your email for a new verification code.'**
  String get authCodeCheckYourEmailForA;

  /// No description provided for @authCodeCodeSent.
  ///
  /// In en, this message translates to:
  /// **'Code sent'**
  String get authCodeCodeSent;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @registrationTermsConditions.
  ///
  /// In en, this message translates to:
  /// **'Terms & Conditions'**
  String get registrationTermsConditions;

  /// No description provided for @registrationAgreeToTheTermsAnd.
  ///
  /// In en, this message translates to:
  /// **'Agree to the terms and conditions'**
  String get registrationAgreeToTheTermsAnd;

  /// No description provided for @registrationPleaseInputYourInformation.
  ///
  /// In en, this message translates to:
  /// **'Please input your information'**
  String get registrationPleaseInputYourInformation;

  /// No description provided for @registrationLetSGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Let\'s get Started'**
  String get registrationLetSGetStarted;

  /// No description provided for @registrationNigeria234.
  ///
  /// In en, this message translates to:
  /// **'Nigeria (+234)'**
  String get registrationNigeria234;

  /// No description provided for @registrationGhana233.
  ///
  /// In en, this message translates to:
  /// **'Ghana (+233)'**
  String get registrationGhana233;

  /// No description provided for @commonCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get commonCountry;

  /// No description provided for @resetPasswordResetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPasswordResetPassword;

  /// No description provided for @resetPasswordBeAtLeast8Characters.
  ///
  /// In en, this message translates to:
  /// **'✓  Be at least 8 characters long\n✓  Include an uppercase letter (A–Z)\n✓  Include a number (0–9)'**
  String get resetPasswordBeAtLeast8Characters;

  /// No description provided for @resetPasswordPasswordMust.
  ///
  /// In en, this message translates to:
  /// **'Password must:'**
  String get resetPasswordPasswordMust;

  /// No description provided for @resetPasswordChooseANewPasswordFor.
  ///
  /// In en, this message translates to:
  /// **'Choose a new password for your account.'**
  String get resetPasswordChooseANewPasswordFor;

  /// No description provided for @resetPasswordNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get resetPasswordNewPassword;

  /// No description provided for @resetPasswordThisIsAPreviewYour.
  ///
  /// In en, this message translates to:
  /// **'This is a preview. Your password has not been changed.'**
  String get resetPasswordThisIsAPreviewYour;

  /// No description provided for @resetPasswordPasswordResetUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Password reset unavailable'**
  String get resetPasswordPasswordResetUnavailable;

  /// No description provided for @resetPasswordCouldNotResetPasswordPlease.
  ///
  /// In en, this message translates to:
  /// **'Could not reset password. Please try again.'**
  String get resetPasswordCouldNotResetPasswordPlease;

  /// No description provided for @resetPasswordYouCanNowSignIn.
  ///
  /// In en, this message translates to:
  /// **'You can now sign in with your new password.'**
  String get resetPasswordYouCanNowSignIn;

  /// No description provided for @resetPasswordPasswordUpdated.
  ///
  /// In en, this message translates to:
  /// **'Password updated'**
  String get resetPasswordPasswordUpdated;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @signInSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signInSignIn;

  /// No description provided for @signInForgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get signInForgotPassword;

  /// No description provided for @signInSignInToYourRider.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your rider account to continue.'**
  String get signInSignInToYourRider;

  /// No description provided for @signInWelcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get signInWelcomeBack;

  /// No description provided for @signInCouldNotSignIn.
  ///
  /// In en, this message translates to:
  /// **'Could not sign in'**
  String get signInCouldNotSignIn;

  /// No description provided for @socialSignInUseADifferentEmail.
  ///
  /// In en, this message translates to:
  /// **'Use a different email'**
  String get socialSignInUseADifferentEmail;

  /// No description provided for @socialSignInPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get socialSignInPhoneNumber;

  /// No description provided for @socialSignInNigeria.
  ///
  /// In en, this message translates to:
  /// **'Nigeria'**
  String get socialSignInNigeria;

  /// No description provided for @socialSignInGhana.
  ///
  /// In en, this message translates to:
  /// **'Ghana'**
  String get socialSignInGhana;

  /// No description provided for @socialSignInVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Verification code'**
  String get socialSignInVerificationCode;

  /// No description provided for @socialSignInEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get socialSignInEmailAddress;

  /// No description provided for @socialSignInCouldNotContinue.
  ///
  /// In en, this message translates to:
  /// **'Could not continue'**
  String get socialSignInCouldNotContinue;

  /// No description provided for @socialSignInContinueWithApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get socialSignInContinueWithApple;

  /// No description provided for @socialSignInContinueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get socialSignInContinueWithGoogle;

  /// No description provided for @socialSignInG.
  ///
  /// In en, this message translates to:
  /// **'G'**
  String get socialSignInG;

  /// No description provided for @socialSignInCouldNotContinueWith.
  ///
  /// In en, this message translates to:
  /// **'Could not continue with {providerName}'**
  String socialSignInCouldNotContinueWith(Object providerName);

  /// No description provided for @availabilityBook.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get availabilityBook;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @availabilityAddTimeOn.
  ///
  /// In en, this message translates to:
  /// **'Add time on {value}'**
  String availabilityAddTimeOn(Object value);

  /// No description provided for @availabilityNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get availabilityNotAvailable;

  /// No description provided for @availabilityNoShiftsAreOpenRight.
  ///
  /// In en, this message translates to:
  /// **'No shifts are open right now.'**
  String get availabilityNoShiftsAreOpenRight;

  /// No description provided for @availabilityShiftsDispatchHasOpenedFor.
  ///
  /// In en, this message translates to:
  /// **'Shifts dispatch has opened for the next two weeks. Changes close an hour before the start.'**
  String get availabilityShiftsDispatchHasOpenedFor;

  /// No description provided for @availabilityBookAShift.
  ///
  /// In en, this message translates to:
  /// **'Book a shift'**
  String get availabilityBookAShift;

  /// No description provided for @availabilityHelpsDispatchPlanCoverYou.
  ///
  /// In en, this message translates to:
  /// **'Helps dispatch plan cover. You can still go online at any time.'**
  String get availabilityHelpsDispatchPlanCoverYou;

  /// No description provided for @availabilityWhenYouUsuallyRide.
  ///
  /// In en, this message translates to:
  /// **'When you usually ride'**
  String get availabilityWhenYouUsuallyRide;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @availabilityAvailabilitySaved.
  ///
  /// In en, this message translates to:
  /// **'Availability saved.'**
  String get availabilityAvailabilitySaved;

  /// No description provided for @availabilityThatOverlapsAnotherTimeOn.
  ///
  /// In en, this message translates to:
  /// **'That overlaps another time on {value}.'**
  String availabilityThatOverlapsAnotherTimeOn(Object value);

  /// No description provided for @availabilityTheEndTimeMustBe.
  ///
  /// In en, this message translates to:
  /// **'The end time must be after the start time.'**
  String get availabilityTheEndTimeMustBe;

  /// No description provided for @availableDeliveriesViewOffer.
  ///
  /// In en, this message translates to:
  /// **'View offer'**
  String get availableDeliveriesViewOffer;

  /// No description provided for @availableDeliveriesShowMap.
  ///
  /// In en, this message translates to:
  /// **'Show map'**
  String get availableDeliveriesShowMap;

  /// No description provided for @availableDeliveriesLowDataModeIsOn.
  ///
  /// In en, this message translates to:
  /// **'Low-data mode is on'**
  String get availableDeliveriesLowDataModeIsOn;

  /// No description provided for @availableDeliveriesShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get availableDeliveriesShowAll;

  /// No description provided for @availableDeliveriesShowingOffersWithLocations.
  ///
  /// In en, this message translates to:
  /// **'Showing offers with locations'**
  String get availableDeliveriesShowingOffersWithLocations;

  /// No description provided for @availableDeliveriesRefreshDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Refresh deliveries'**
  String get availableDeliveriesRefreshDeliveries;

  /// No description provided for @availableDeliveriesShowAllDeliveryLocations.
  ///
  /// In en, this message translates to:
  /// **'Show all delivery locations'**
  String get availableDeliveriesShowAllDeliveryLocations;

  /// No description provided for @availableDeliveriesLocationsAreApproximate.
  ///
  /// In en, this message translates to:
  /// **'Locations are approximate'**
  String get availableDeliveriesLocationsAreApproximate;

  /// No description provided for @availableDeliveriesExpandOrCollapseDeliveryList.
  ///
  /// In en, this message translates to:
  /// **'Expand or collapse delivery list'**
  String get availableDeliveriesExpandOrCollapseDeliveryList;

  /// No description provided for @availableDeliveriesAvailableDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Available Deliveries'**
  String get availableDeliveriesAvailableDeliveries;

  /// No description provided for @commonCouldNotRefresh.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh'**
  String get commonCouldNotRefresh;

  /// No description provided for @availableDeliveriesDropOff.
  ///
  /// In en, this message translates to:
  /// **'Drop-off: {merchant}'**
  String availableDeliveriesDropOff(Object merchant);

  /// No description provided for @availableDeliveriesPickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup: {merchant}'**
  String availableDeliveriesPickup(Object merchant);

  /// No description provided for @deliveriesPendingBids.
  ///
  /// In en, this message translates to:
  /// **'Pending bids'**
  String get deliveriesPendingBids;

  /// No description provided for @deliveriesAllBatchStops.
  ///
  /// In en, this message translates to:
  /// **'All batch stops'**
  String get deliveriesAllBatchStops;

  /// No description provided for @deliveriesNoDeliveries.
  ///
  /// In en, this message translates to:
  /// **'No {statusName} deliveries'**
  String deliveriesNoDeliveries(Object statusName);

  /// No description provided for @deliveriesManageYourDeliveryRequestsAnd.
  ///
  /// In en, this message translates to:
  /// **'Manage your delivery requests and history.'**
  String get deliveriesManageYourDeliveryRequestsAnd;

  /// No description provided for @commonDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Deliveries'**
  String get commonDeliveries;

  /// No description provided for @deliveriesCouldNotRefreshDeliveriesPlease.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh deliveries. Please try again.'**
  String get deliveriesCouldNotRefreshDeliveriesPlease;

  /// No description provided for @deliveriesDeliveryUpdatesWillBeAvailable.
  ///
  /// In en, this message translates to:
  /// **'Delivery updates will be available when connected.'**
  String get deliveriesDeliveryUpdatesWillBeAvailable;

  /// No description provided for @deliveryDetailsNavigateTo.
  ///
  /// In en, this message translates to:
  /// **'Navigate to {label}'**
  String deliveryDetailsNavigateTo(Object label);

  /// No description provided for @deliveryDetailsGetHelp.
  ///
  /// In en, this message translates to:
  /// **'Get Help'**
  String get deliveryDetailsGetHelp;

  /// No description provided for @deliveryDetailsTotalEarned.
  ///
  /// In en, this message translates to:
  /// **'Total Earned'**
  String get deliveryDetailsTotalEarned;

  /// No description provided for @deliveryDetailsDeliveryEarnings.
  ///
  /// In en, this message translates to:
  /// **'Delivery Earnings'**
  String get deliveryDetailsDeliveryEarnings;

  /// No description provided for @deliveryDetailsNavigateAllStopsInThis.
  ///
  /// In en, this message translates to:
  /// **'Navigate all stops in this batch'**
  String get deliveryDetailsNavigateAllStopsInThis;

  /// No description provided for @deliveryDetailsDeliveryTime.
  ///
  /// In en, this message translates to:
  /// **'Delivery Time'**
  String get deliveryDetailsDeliveryTime;

  /// No description provided for @deliveryDetailsDropOffLocation.
  ///
  /// In en, this message translates to:
  /// **'Drop-off Location'**
  String get deliveryDetailsDropOffLocation;

  /// No description provided for @deliveryDetailsPickupLocation.
  ///
  /// In en, this message translates to:
  /// **'Pickup Location'**
  String get deliveryDetailsPickupLocation;

  /// No description provided for @deliveryDetailsOrderNumberCopied.
  ///
  /// In en, this message translates to:
  /// **'Order number copied.'**
  String get deliveryDetailsOrderNumberCopied;

  /// No description provided for @deliveryDetailsCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get deliveryDetailsCopied;

  /// No description provided for @deliveryDetailsCopyOrderNumber.
  ///
  /// In en, this message translates to:
  /// **'Copy order number'**
  String get deliveryDetailsCopyOrderNumber;

  /// No description provided for @deliveryDetailsReviewYourDeliveryInformation.
  ///
  /// In en, this message translates to:
  /// **'Review your delivery information.'**
  String get deliveryDetailsReviewYourDeliveryInformation;

  /// No description provided for @deliveryDetailsDeliveryDetails.
  ///
  /// In en, this message translates to:
  /// **'Delivery Details'**
  String get deliveryDetailsDeliveryDetails;

  /// No description provided for @deliveryDetailsSupportWillBeAvailableWhen.
  ///
  /// In en, this message translates to:
  /// **'Support will be available when your account is connected.'**
  String get deliveryDetailsSupportWillBeAvailableWhen;

  /// No description provided for @deliveryDetailsCustomerPin.
  ///
  /// In en, this message translates to:
  /// **'Customer PIN'**
  String get deliveryDetailsCustomerPin;

  /// No description provided for @deliveryOfferDropOff.
  ///
  /// In en, this message translates to:
  /// **'Drop-off: {dropoff} ({dropoffDistance})'**
  String deliveryOfferDropOff(Object dropoff, Object dropoffDistance);

  /// No description provided for @deliveryOfferPickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup: {pickup} ({pickupDistance})'**
  String deliveryOfferPickup(Object pickup, Object pickupDistance);

  /// No description provided for @deliveryOfferBackToAvailableDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Back to available deliveries'**
  String get deliveryOfferBackToAvailableDeliveries;

  /// No description provided for @deliveryOfferViewDelivery.
  ///
  /// In en, this message translates to:
  /// **'View delivery'**
  String get deliveryOfferViewDelivery;

  /// No description provided for @deliveryOfferRidersInterested.
  ///
  /// In en, this message translates to:
  /// **'Riders interested'**
  String get deliveryOfferRidersInterested;

  /// No description provided for @deliveryOfferMatchingEndsIn.
  ///
  /// In en, this message translates to:
  /// **'Matching ends in'**
  String get deliveryOfferMatchingEndsIn;

  /// No description provided for @deliveryOfferDeclineWithoutAReason.
  ///
  /// In en, this message translates to:
  /// **'Decline without a reason'**
  String get deliveryOfferDeclineWithoutAReason;

  /// No description provided for @deliveryOfferSubmitDecline.
  ///
  /// In en, this message translates to:
  /// **'Submit decline'**
  String get deliveryOfferSubmitDecline;

  /// No description provided for @deliveryOfferGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get deliveryOfferGoBack;

  /// No description provided for @deliveryOfferAddANoteOptional.
  ///
  /// In en, this message translates to:
  /// **'Add a note (optional)'**
  String get deliveryOfferAddANoteOptional;

  /// No description provided for @deliveryOfferWouldYouLikeToTell.
  ///
  /// In en, this message translates to:
  /// **'Would you like to tell us why you can’t take this delivery?'**
  String get deliveryOfferWouldYouLikeToTell;

  /// No description provided for @deliveryOfferDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get deliveryOfferDecline;

  /// No description provided for @deliveryOfferOfferExpiresIn.
  ///
  /// In en, this message translates to:
  /// **'Offer expires in'**
  String get deliveryOfferOfferExpiresIn;

  /// No description provided for @deliveryOfferReviewTheDeliveryAndAccept.
  ///
  /// In en, this message translates to:
  /// **'Review the delivery and accept if you’re available.'**
  String get deliveryOfferReviewTheDeliveryAndAccept;

  /// No description provided for @activeDeliveryCustomerCanTGiveThe.
  ///
  /// In en, this message translates to:
  /// **'Customer can’t give the code?'**
  String get activeDeliveryCustomerCanTGiveThe;

  /// No description provided for @activeDeliveryCheckTheOrder.
  ///
  /// In en, this message translates to:
  /// **'Check the order'**
  String get activeDeliveryCheckTheOrder;

  /// No description provided for @activeDeliveryOrderNumberCopied.
  ///
  /// In en, this message translates to:
  /// **'Order number copied'**
  String get activeDeliveryOrderNumberCopied;

  /// No description provided for @activeDeliveryOrder.
  ///
  /// In en, this message translates to:
  /// **'Order #'**
  String get activeDeliveryOrder;

  /// No description provided for @activeDeliveryChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get activeDeliveryChat;

  /// No description provided for @activeDeliveryNavigate.
  ///
  /// In en, this message translates to:
  /// **'Navigate'**
  String get activeDeliveryNavigate;

  /// No description provided for @activeDeliveryYourEmailAppNeedsA.
  ///
  /// In en, this message translates to:
  /// **'Your email app needs a connection to send your message.'**
  String get activeDeliveryYourEmailAppNeedsA;

  /// No description provided for @activeDeliverySupportEmailIsUnavailableReconnect.
  ///
  /// In en, this message translates to:
  /// **'Support email is unavailable. Reconnect to load contact details.'**
  String get activeDeliverySupportEmailIsUnavailableReconnect;

  /// No description provided for @commonContactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get commonContactSupport;

  /// No description provided for @activeDeliveryRefreshDelivery.
  ///
  /// In en, this message translates to:
  /// **'Refresh delivery'**
  String get activeDeliveryRefreshDelivery;

  /// No description provided for @activeDeliveryCanTCompleteDelivery.
  ///
  /// In en, this message translates to:
  /// **'Can’t complete delivery'**
  String get activeDeliveryCanTCompleteDelivery;

  /// No description provided for @activeDeliverySafetyAndSos.
  ///
  /// In en, this message translates to:
  /// **'Safety and SOS'**
  String get activeDeliverySafetyAndSos;

  /// No description provided for @activeDeliveryStopOf.
  ///
  /// In en, this message translates to:
  /// **'Stop {value} of {stops}'**
  String activeDeliveryStopOf(Object value, Object stops);

  /// No description provided for @activeDeliveryActiveDelivery.
  ///
  /// In en, this message translates to:
  /// **'Active delivery'**
  String get activeDeliveryActiveDelivery;

  /// No description provided for @activeDeliveryHandoverNotConfirmedCheckingDelivery.
  ///
  /// In en, this message translates to:
  /// **'Handover not confirmed. Checking delivery status.'**
  String get activeDeliveryHandoverNotConfirmedCheckingDelivery;

  /// No description provided for @commonSendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get commonSendMessage;

  /// No description provided for @customerChatTypeAMessage.
  ///
  /// In en, this message translates to:
  /// **'Type a message'**
  String get customerChatTypeAMessage;

  /// No description provided for @customerChatNoMessagesYetYouCan.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. You can contact the customer here.'**
  String get customerChatNoMessagesYetYouCan;

  /// No description provided for @customerChatCustomerChat.
  ///
  /// In en, this message translates to:
  /// **'Customer chat'**
  String get customerChatCustomerChat;

  /// No description provided for @customerChatMessageNotConfirmedRetryTo.
  ///
  /// In en, this message translates to:
  /// **'Message not confirmed. Retry to send it safely.'**
  String get customerChatMessageNotConfirmedRetryTo;

  /// No description provided for @customerUnreachableMarkDeliveryAsFailed.
  ///
  /// In en, this message translates to:
  /// **'Mark delivery as failed'**
  String get customerUnreachableMarkDeliveryAsFailed;

  /// No description provided for @customerUnreachableEGCustomerIsHere.
  ///
  /// In en, this message translates to:
  /// **'e.g. Customer is here but lost the text'**
  String get customerUnreachableEGCustomerIsHere;

  /// No description provided for @customerUnreachableNoteForSupportOptional.
  ///
  /// In en, this message translates to:
  /// **'Note for support (optional)'**
  String get customerUnreachableNoteForSupportOptional;

  /// No description provided for @customerUnreachable2IfTheyStillCan.
  ///
  /// In en, this message translates to:
  /// **'2. If they still can’t give the code'**
  String get customerUnreachable2IfTheyStillCan;

  /// No description provided for @customerUnreachableChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get customerUnreachableChat;

  /// No description provided for @customerUnreachableText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get customerUnreachableText;

  /// No description provided for @customerUnreachableCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get customerUnreachableCall;

  /// No description provided for @customerUnreachable1TryToReachThe.
  ///
  /// In en, this message translates to:
  /// **'1. Try to reach the customer'**
  String get customerUnreachable1TryToReachThe;

  /// No description provided for @customerUnreachableContactAttempts.
  ///
  /// In en, this message translates to:
  /// **'Contact attempts: {value}'**
  String customerUnreachableContactAttempts(Object value);

  /// No description provided for @customerUnreachableCustomerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Customer unavailable'**
  String get customerUnreachableCustomerUnavailable;

  /// No description provided for @customerUnreachableCouldNotUpdateTheDelivery.
  ///
  /// In en, this message translates to:
  /// **'Could not update the delivery. Please try again.'**
  String get customerUnreachableCouldNotUpdateTheDelivery;

  /// No description provided for @customerUnreachableCustomerIsnTAnswering.
  ///
  /// In en, this message translates to:
  /// **'Customer isn’t answering'**
  String get customerUnreachableCustomerIsnTAnswering;

  /// No description provided for @customerUnreachableCustomerIsnTAtThe.
  ///
  /// In en, this message translates to:
  /// **'Customer isn’t at the address'**
  String get customerUnreachableCustomerIsnTAtThe;

  /// No description provided for @customerUnreachableWhyCouldnTYouDeliver.
  ///
  /// In en, this message translates to:
  /// **'Why couldn’t you deliver?'**
  String get customerUnreachableWhyCouldnTYouDeliver;

  /// No description provided for @customerUnreachableCouldNotSendTheRequest.
  ///
  /// In en, this message translates to:
  /// **'Could not send the request. Please try again.'**
  String get customerUnreachableCouldNotSendTheRequest;

  /// No description provided for @customerUnreachableCouldNotRecordTheContact.
  ///
  /// In en, this message translates to:
  /// **'Could not record the contact. Please try again.'**
  String get customerUnreachableCouldNotRecordTheContact;

  /// No description provided for @deliveryCodeCustomerCanTGiveThe.
  ///
  /// In en, this message translates to:
  /// **'Customer can’t give the code?'**
  String get deliveryCodeCustomerCanTGiveThe;

  /// No description provided for @deliveryCodeCustomerDeliveryCode.
  ///
  /// In en, this message translates to:
  /// **'Customer delivery code'**
  String get deliveryCodeCustomerDeliveryCode;

  /// No description provided for @deliveryCodeReceivedA4DigitCode.
  ///
  /// In en, this message translates to:
  /// **'{customerName} received a 4-digit code by text or in the SauriMart app.'**
  String deliveryCodeReceivedA4DigitCode(Object customerName);

  /// No description provided for @deliveryCodeAskTheCustomerForTheir.
  ///
  /// In en, this message translates to:
  /// **'Ask the customer for their code'**
  String get deliveryCodeAskTheCustomerForTheir;

  /// No description provided for @deliveryCodeDeliveryCode.
  ///
  /// In en, this message translates to:
  /// **'Delivery code'**
  String get deliveryCodeDeliveryCode;

  /// No description provided for @deliveryFlowWidgetsStepOf4.
  ///
  /// In en, this message translates to:
  /// **'Step {value} of 4: {value2}'**
  String deliveryFlowWidgetsStepOf4(Object value, Object value2);

  /// No description provided for @deliveryIssueAddDetailsOptional.
  ///
  /// In en, this message translates to:
  /// **'Add details (optional)'**
  String get deliveryIssueAddDetailsOptional;

  /// No description provided for @deliveryIssueWhatSTheProblem.
  ///
  /// In en, this message translates to:
  /// **'What’s the problem?'**
  String get deliveryIssueWhatSTheProblem;

  /// No description provided for @deliveryIssueCanTCompleteDelivery.
  ///
  /// In en, this message translates to:
  /// **'Can’t complete delivery'**
  String get deliveryIssueCanTCompleteDelivery;

  /// No description provided for @deliveryIssueCouldNotReportTheProblem.
  ///
  /// In en, this message translates to:
  /// **'Could not report the problem. Please try again.'**
  String get deliveryIssueCouldNotReportTheProblem;

  /// No description provided for @deliveryIssueReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get deliveryIssueReport;

  /// No description provided for @deliveryIssueGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get deliveryIssueGoBack;

  /// No description provided for @deliveryIssueReportThisDelivery.
  ///
  /// In en, this message translates to:
  /// **'Report this delivery?'**
  String get deliveryIssueReportThisDelivery;

  /// No description provided for @deliveryOutcomeBackToHome.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get deliveryOutcomeBackToHome;

  /// No description provided for @deliveryOutcomeNextStop.
  ///
  /// In en, this message translates to:
  /// **'Next stop: {dropoffAddress}'**
  String deliveryOutcomeNextStop(Object dropoffAddress);

  /// No description provided for @deliveryOutcomeYouEarned.
  ///
  /// In en, this message translates to:
  /// **'You earned'**
  String get deliveryOutcomeYouEarned;

  /// No description provided for @earningsInsightsSetAWeeklyGoal.
  ///
  /// In en, this message translates to:
  /// **'Set a weekly goal'**
  String get earningsInsightsSetAWeeklyGoal;

  /// No description provided for @earningsInsightsDeliverTodayToKeepIt.
  ///
  /// In en, this message translates to:
  /// **'Deliver today to keep it going.'**
  String get earningsInsightsDeliverTodayToKeepIt;

  /// No description provided for @earningsInsightsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get earningsInsightsSave;

  /// No description provided for @commonRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get commonRemove;

  /// No description provided for @earningsInsightsDeliveriesPerWeek.
  ///
  /// In en, this message translates to:
  /// **'Deliveries per week'**
  String get earningsInsightsDeliveriesPerWeek;

  /// No description provided for @earningsInsightsWeeklyGoal.
  ///
  /// In en, this message translates to:
  /// **'Weekly goal'**
  String get earningsInsightsWeeklyGoal;

  /// No description provided for @deliveryLogViewThisMonth.
  ///
  /// In en, this message translates to:
  /// **'View This Month'**
  String get deliveryLogViewThisMonth;

  /// No description provided for @deliveryLogResetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset Filters'**
  String get deliveryLogResetFilters;

  /// No description provided for @deliveryLogWeCouldnTFindAny.
  ///
  /// In en, this message translates to:
  /// **'We couldn’t find any deliveries or transactions for the selected filters.'**
  String get deliveryLogWeCouldnTFindAny;

  /// No description provided for @deliveryLogNoActivityForTheseFilters.
  ///
  /// In en, this message translates to:
  /// **'No activity for these filters.'**
  String get deliveryLogNoActivityForTheseFilters;

  /// No description provided for @deliveryLogAllTime.
  ///
  /// In en, this message translates to:
  /// **'All Time'**
  String get deliveryLogAllTime;

  /// No description provided for @deliveryLogLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last Month'**
  String get deliveryLogLastMonth;

  /// No description provided for @deliveryLogThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get deliveryLogThisMonth;

  /// No description provided for @deliveryLogDateFilter.
  ///
  /// In en, this message translates to:
  /// **'Date filter'**
  String get deliveryLogDateFilter;

  /// No description provided for @deliveryLogWallet.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get deliveryLogWallet;

  /// No description provided for @deliveryLogDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get deliveryLogDelivery;

  /// No description provided for @deliveryLogAllActivities.
  ///
  /// In en, this message translates to:
  /// **'All Activities'**
  String get deliveryLogAllActivities;

  /// No description provided for @deliveryLogActivityFilter.
  ///
  /// In en, this message translates to:
  /// **'Activity filter'**
  String get deliveryLogActivityFilter;

  /// No description provided for @deliveryLogARecordOfYourDeliveries.
  ///
  /// In en, this message translates to:
  /// **'A record of your deliveries and transactions.'**
  String get deliveryLogARecordOfYourDeliveries;

  /// No description provided for @deliveryLogDeliveryLog.
  ///
  /// In en, this message translates to:
  /// **'Delivery Log'**
  String get deliveryLogDeliveryLog;

  /// No description provided for @earningsSeeDetails.
  ///
  /// In en, this message translates to:
  /// **'See Details'**
  String get earningsSeeDetails;

  /// No description provided for @earningsDeliveriesLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Deliveries (last 7 days)'**
  String get earningsDeliveriesLast7Days;

  /// No description provided for @earningsNoEarningsYet.
  ///
  /// In en, this message translates to:
  /// **'No earnings yet.'**
  String get earningsNoEarningsYet;

  /// No description provided for @commonWeeklySummary.
  ///
  /// In en, this message translates to:
  /// **'Weekly summary'**
  String get commonWeeklySummary;

  /// No description provided for @earningsTotalEarnings.
  ///
  /// In en, this message translates to:
  /// **'Total Earnings'**
  String get earningsTotalEarnings;

  /// No description provided for @earningsLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 Days'**
  String get earningsLast7Days;

  /// No description provided for @earningsMinimumWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Minimum withdrawal: {value}.'**
  String earningsMinimumWithdrawal(Object value);

  /// No description provided for @earningsSetUpPayoutMethod.
  ///
  /// In en, this message translates to:
  /// **'Set up payout method'**
  String get earningsSetUpPayoutMethod;

  /// No description provided for @earningsAutomaticPayout.
  ///
  /// In en, this message translates to:
  /// **'Automatic payout'**
  String get earningsAutomaticPayout;

  /// No description provided for @earningsCurrentBalance.
  ///
  /// In en, this message translates to:
  /// **'Current Balance'**
  String get earningsCurrentBalance;

  /// No description provided for @earningsTrackYourBalanceAndDelivery.
  ///
  /// In en, this message translates to:
  /// **'Track your balance and delivery earnings.'**
  String get earningsTrackYourBalanceAndDelivery;

  /// No description provided for @earningsEarnings.
  ///
  /// In en, this message translates to:
  /// **'Earnings'**
  String get earningsEarnings;

  /// No description provided for @earningsWillBeAvailableWhenYour.
  ///
  /// In en, this message translates to:
  /// **'{action} will be available when your account is connected.'**
  String earningsWillBeAvailableWhenYour(Object action);

  /// No description provided for @weeklySummaryRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get weeklySummaryRating;

  /// No description provided for @weeklySummaryReferralBonuses.
  ///
  /// In en, this message translates to:
  /// **'Referral bonuses'**
  String get weeklySummaryReferralBonuses;

  /// No description provided for @weeklySummaryBestDay.
  ///
  /// In en, this message translates to:
  /// **'Best day'**
  String get weeklySummaryBestDay;

  /// No description provided for @weeklySummaryGoOnlineToReceiveDelivery.
  ///
  /// In en, this message translates to:
  /// **'Go online to receive delivery requests near you.'**
  String get weeklySummaryGoOnlineToReceiveDelivery;

  /// No description provided for @weeklySummaryYourFirstEarningWeekIn.
  ///
  /// In en, this message translates to:
  /// **'Your first earning week in a while. Nice work!'**
  String get weeklySummaryYourFirstEarningWeekIn;

  /// No description provided for @commonTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get commonTryAgain;

  /// No description provided for @weeklySummaryNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get weeklySummaryNextWeek;

  /// No description provided for @weeklySummaryPreviousWeek.
  ///
  /// In en, this message translates to:
  /// **'Previous week'**
  String get weeklySummaryPreviousWeek;

  /// No description provided for @weeklySummaryYourEarningsAndDeliveriesMonday.
  ///
  /// In en, this message translates to:
  /// **'Your earnings and deliveries, Monday to Sunday.'**
  String get weeklySummaryYourEarningsAndDeliveriesMonday;

  /// No description provided for @dashboardView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get dashboardView;

  /// No description provided for @dashboardAvailableRequests.
  ///
  /// In en, this message translates to:
  /// **'Available Requests'**
  String get dashboardAvailableRequests;

  /// No description provided for @dashboardAvailableBalance.
  ///
  /// In en, this message translates to:
  /// **'Available balance'**
  String get dashboardAvailableBalance;

  /// No description provided for @dashboardWelcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back,'**
  String get dashboardWelcomeBack;

  /// No description provided for @homeMatchingInProgress.
  ///
  /// In en, this message translates to:
  /// **'Matching in progress'**
  String get homeMatchingInProgress;

  /// No description provided for @homePoliciesNeedYourReview.
  ///
  /// In en, this message translates to:
  /// **'Policies need your review'**
  String get homePoliciesNeedYourReview;

  /// No description provided for @homeDeliveryInProgress.
  ///
  /// In en, this message translates to:
  /// **'Delivery in progress'**
  String get homeDeliveryInProgress;

  /// No description provided for @homeSetUp.
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get homeSetUp;

  /// No description provided for @homeSetUpAPayoutMethod.
  ///
  /// In en, this message translates to:
  /// **'Set up a payout method to receive your earnings.'**
  String get homeSetUpAPayoutMethod;

  /// No description provided for @homeNotificationPreferencesAreNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Notification preferences are not connected yet.'**
  String get homeNotificationPreferencesAreNotConnected;

  /// No description provided for @homePreferencesNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Preferences not saved'**
  String get homePreferencesNotSaved;

  /// No description provided for @homeAccountSettingsAreNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Account settings are not connected yet.'**
  String get homeAccountSettingsAreNotConnected;

  /// No description provided for @homeSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homeSettings;

  /// No description provided for @homeAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get homeAccount;

  /// No description provided for @homeEarnings.
  ///
  /// In en, this message translates to:
  /// **'Earnings'**
  String get homeEarnings;

  /// No description provided for @homeHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeHome;

  /// No description provided for @homeRequestNoLongerAvailable.
  ///
  /// In en, this message translates to:
  /// **'Request no longer available'**
  String get homeRequestNoLongerAvailable;

  /// No description provided for @homeCouldNotUpdateYourOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not update your offline status. Check your connection.'**
  String get homeCouldNotUpdateYourOffline;

  /// No description provided for @homeStatusUpdateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Status update unavailable'**
  String get homeStatusUpdateUnavailable;

  /// No description provided for @homeUnableToChangeAvailability.
  ///
  /// In en, this message translates to:
  /// **'Unable to change availability'**
  String get homeUnableToChangeAvailability;

  /// No description provided for @homeLocationUpdateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Location update unavailable'**
  String get homeLocationUpdateUnavailable;

  /// No description provided for @homeSaurimartUsesYourLocationWhile.
  ///
  /// In en, this message translates to:
  /// **'SauriMart Rider collects location data while you are online to find nearby deliveries and share delivery progress with dispatch, even when the app is in the background or not in use. Allow location all the time in device settings.'**
  String get homeSaurimartUsesYourLocationWhile;

  /// No description provided for @homeLocationWhileOnline.
  ///
  /// In en, this message translates to:
  /// **'Location while online'**
  String get homeLocationWhileOnline;

  /// No description provided for @homeYourIdentityAndVehicleMust.
  ///
  /// In en, this message translates to:
  /// **'Your identity and vehicle must be approved before you can go online. Open Account to continue setup.'**
  String get homeYourIdentityAndVehicleMust;

  /// No description provided for @homeCompleteVerification.
  ///
  /// In en, this message translates to:
  /// **'Complete verification'**
  String get homeCompleteVerification;

  /// No description provided for @homeReviewPolicies.
  ///
  /// In en, this message translates to:
  /// **'Review policies'**
  String get homeReviewPolicies;

  /// No description provided for @homeNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get homeNotNow;

  /// No description provided for @homeReviewAndAcceptTheRequired.
  ///
  /// In en, this message translates to:
  /// **'Review and accept the required policies to continue.'**
  String get homeReviewAndAcceptTheRequired;

  /// No description provided for @homePolicyAcceptanceRequired.
  ///
  /// In en, this message translates to:
  /// **'Policy acceptance required'**
  String get homePolicyAcceptanceRequired;

  /// No description provided for @serverRiderHomeCouldNotLoadSupportTickets.
  ///
  /// In en, this message translates to:
  /// **'Could not load support tickets. Retry'**
  String get serverRiderHomeCouldNotLoadSupportTickets;

  /// No description provided for @serverRiderHomeCouldNotLoadReferralsRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not load referrals. Retry'**
  String get serverRiderHomeCouldNotLoadReferralsRetry;

  /// No description provided for @serverRiderHomeSupport.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get serverRiderHomeSupport;

  /// No description provided for @serverRiderHomeYourActiveDeliveryRemainsAvailable.
  ///
  /// In en, this message translates to:
  /// **'Your active delivery remains available while service permits.'**
  String get serverRiderHomeYourActiveDeliveryRemainsAvailable;

  /// No description provided for @serverRiderHomeScheduledMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Scheduled maintenance'**
  String get serverRiderHomeScheduledMaintenance;

  /// No description provided for @identityVerificationLivenessCheck.
  ///
  /// In en, this message translates to:
  /// **'Liveness check'**
  String get identityVerificationLivenessCheck;

  /// No description provided for @identityVerificationYourIdentityDetailsHaveBeen.
  ///
  /// In en, this message translates to:
  /// **'Your identity details have been saved. Your application can enter review once all required identity and vehicle details are complete.'**
  String get identityVerificationYourIdentityDetailsHaveBeen;

  /// No description provided for @identityVerificationEditDocumentDetails.
  ///
  /// In en, this message translates to:
  /// **'Edit document details'**
  String get identityVerificationEditDocumentDetails;

  /// No description provided for @identityVerificationLivenessCheckCompleted.
  ///
  /// In en, this message translates to:
  /// **'Liveness check completed'**
  String get identityVerificationLivenessCheckCompleted;

  /// No description provided for @identityVerificationIdNumberMatched.
  ///
  /// In en, this message translates to:
  /// **'ID number matched'**
  String get identityVerificationIdNumberMatched;

  /// No description provided for @identityVerificationYourDocumentAndLivenessCheck.
  ///
  /// In en, this message translates to:
  /// **'Your document and liveness check are ready to submit for review.'**
  String get identityVerificationYourDocumentAndLivenessCheck;

  /// No description provided for @identityVerificationBackToDocument.
  ///
  /// In en, this message translates to:
  /// **'Back to document'**
  String get identityVerificationBackToDocument;

  /// No description provided for @identityVerificationLookAtTheCameraAnd.
  ///
  /// In en, this message translates to:
  /// **'Look at the camera and follow the on-screen instructions. Find a well-lit place and remove anything covering your face.'**
  String get identityVerificationLookAtTheCameraAnd;

  /// No description provided for @identityVerificationIdNumber.
  ///
  /// In en, this message translates to:
  /// **'ID number'**
  String get identityVerificationIdNumber;

  /// No description provided for @identityVerificationNigeria.
  ///
  /// In en, this message translates to:
  /// **'Nigeria'**
  String get identityVerificationNigeria;

  /// No description provided for @identityVerificationGhana.
  ///
  /// In en, this message translates to:
  /// **'Ghana'**
  String get identityVerificationGhana;

  /// No description provided for @identityVerificationEnterYourIdNumberThen.
  ///
  /// In en, this message translates to:
  /// **'Enter your ID number, then photograph your document in a well-lit place.'**
  String get identityVerificationEnterYourIdNumberThen;

  /// No description provided for @identityVerificationHelpKeepSaurimartSecureFor.
  ///
  /// In en, this message translates to:
  /// **'Help keep SauriMart secure for everyone.'**
  String get identityVerificationHelpKeepSaurimartSecureFor;

  /// No description provided for @identityVerificationASaferCommunity.
  ///
  /// In en, this message translates to:
  /// **'A safer community'**
  String get identityVerificationASaferCommunity;

  /// No description provided for @identityVerificationReceiveYourEarningsInYour.
  ///
  /// In en, this message translates to:
  /// **'Receive your earnings in your chosen account.'**
  String get identityVerificationReceiveYourEarningsInYour;

  /// No description provided for @identityVerificationGetPaid.
  ///
  /// In en, this message translates to:
  /// **'Get paid'**
  String get identityVerificationGetPaid;

  /// No description provided for @identityVerificationGetVerifiedToGoOnline.
  ///
  /// In en, this message translates to:
  /// **'Get verified to go online and receive delivery requests.'**
  String get identityVerificationGetVerifiedToGoOnline;

  /// No description provided for @identityVerificationAccessDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Access deliveries'**
  String get identityVerificationAccessDeliveries;

  /// No description provided for @identityVerificationWhyVerifyYourIdentity.
  ///
  /// In en, this message translates to:
  /// **'Why verify your identity?'**
  String get identityVerificationWhyVerifyYourIdentity;

  /// No description provided for @identityVerificationVerifyYourIdentityToActivate.
  ///
  /// In en, this message translates to:
  /// **'Verify your identity to activate your rider account and start receiving deliveries.'**
  String get identityVerificationVerifyYourIdentityToActivate;

  /// No description provided for @identityVerificationReviewDetails.
  ///
  /// In en, this message translates to:
  /// **'Review Details'**
  String get identityVerificationReviewDetails;

  /// No description provided for @identityVerificationToUpdateVerifiedIdentityInformation.
  ///
  /// In en, this message translates to:
  /// **'To update verified identity information, open Account and raise a support ticket.'**
  String get identityVerificationToUpdateVerifiedIdentityInformation;

  /// No description provided for @identityVerificationDocumentImageIsNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Document image is not available.'**
  String get identityVerificationDocumentImageIsNotAvailable;

  /// No description provided for @identityVerificationUploadedDocument2.
  ///
  /// In en, this message translates to:
  /// **'Uploaded Document'**
  String get identityVerificationUploadedDocument2;

  /// No description provided for @identityVerificationVerificationDetails.
  ///
  /// In en, this message translates to:
  /// **'Verification Details'**
  String get identityVerificationVerificationDetails;

  /// No description provided for @identityVerificationYourIdentityHasBeenVerified.
  ///
  /// In en, this message translates to:
  /// **'Your identity has been verified and your account is all set.'**
  String get identityVerificationYourIdentityHasBeenVerified;

  /// No description provided for @identityVerificationVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get identityVerificationVerified;

  /// No description provided for @identityVerificationVerifyYourIdentityToKeep.
  ///
  /// In en, this message translates to:
  /// **'Verify your identity to keep your rider account active.'**
  String get identityVerificationVerifyYourIdentityToKeep;

  /// No description provided for @identityVerificationView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get identityVerificationView;

  /// No description provided for @identityVerificationUnableToLoadTheDocument.
  ///
  /// In en, this message translates to:
  /// **'Unable to load the document. Please try again.'**
  String get identityVerificationUnableToLoadTheDocument;

  /// No description provided for @identityVerificationUploadedDocument.
  ///
  /// In en, this message translates to:
  /// **'Uploaded document'**
  String get identityVerificationUploadedDocument;

  /// No description provided for @identityVerificationOpenAppSettings.
  ///
  /// In en, this message translates to:
  /// **'Open app settings'**
  String get identityVerificationOpenAppSettings;

  /// No description provided for @maintenanceCheckAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get maintenanceCheckAgain;

  /// No description provided for @maintenanceViewActiveDelivery.
  ///
  /// In en, this message translates to:
  /// **'View active delivery'**
  String get maintenanceViewActiveDelivery;

  /// No description provided for @maintenanceOnAnActiveDeliveryYou.
  ///
  /// In en, this message translates to:
  /// **'On an active delivery? You can still view your delivery and contact support when service is available.'**
  String get maintenanceOnAnActiveDeliveryYou;

  /// No description provided for @maintenanceTimesMayChangeWeLl.
  ///
  /// In en, this message translates to:
  /// **'Times may change. We’ll keep you updated.'**
  String get maintenanceTimesMayChangeWeLl;

  /// No description provided for @maintenanceScheduledMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Scheduled maintenance'**
  String get maintenanceScheduledMaintenance;

  /// No description provided for @deliveryNavigationOpenMapsApp.
  ///
  /// In en, this message translates to:
  /// **'Open maps app'**
  String get deliveryNavigationOpenMapsApp;

  /// No description provided for @googleGuidanceOpenInMapsApp.
  ///
  /// In en, this message translates to:
  /// **'Open in maps app'**
  String get googleGuidanceOpenInMapsApp;

  /// No description provided for @googleGuidanceEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get googleGuidanceEnd;

  /// No description provided for @navigationPracticeNetworkLoss.
  ///
  /// In en, this message translates to:
  /// **'Network loss'**
  String get navigationPracticeNetworkLoss;

  /// No description provided for @navigationPracticeWeakGps.
  ///
  /// In en, this message translates to:
  /// **'Weak GPS'**
  String get navigationPracticeWeakGps;

  /// No description provided for @navigationPracticeDeviate.
  ///
  /// In en, this message translates to:
  /// **'Deviate'**
  String get navigationPracticeDeviate;

  /// No description provided for @navigationPracticePreviewPracticeRoute.
  ///
  /// In en, this message translates to:
  /// **'Preview practice route'**
  String get navigationPracticePreviewPracticeRoute;

  /// No description provided for @navigationPracticeRecordedTraceOptionalJson.
  ///
  /// In en, this message translates to:
  /// **'Recorded trace (optional JSON)'**
  String get navigationPracticeRecordedTraceOptionalJson;

  /// No description provided for @navigationPracticeLatitudeLongitude.
  ///
  /// In en, this message translates to:
  /// **'Latitude, longitude'**
  String get navigationPracticeLatitudeLongitude;

  /// No description provided for @navigationPracticeDestinationCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Destination coordinates'**
  String get navigationPracticeDestinationCoordinates;

  /// No description provided for @navigationPracticeStartingCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Starting coordinates'**
  String get navigationPracticeStartingCoordinates;

  /// No description provided for @navigationPracticePracticeNavigation.
  ///
  /// In en, this message translates to:
  /// **'Practice navigation'**
  String get navigationPracticePracticeNavigation;

  /// No description provided for @navigationPracticePracticeDestination.
  ///
  /// In en, this message translates to:
  /// **'Practice destination'**
  String get navigationPracticePracticeDestination;

  /// No description provided for @offlineRegionSectionRestorePrevious.
  ///
  /// In en, this message translates to:
  /// **'Restore previous'**
  String get offlineRegionSectionRestorePrevious;

  /// No description provided for @offlineRegionSectionUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get offlineRegionSectionUpdate;

  /// No description provided for @offlineRegionSectionYouReNotOnWi.
  ///
  /// In en, this message translates to:
  /// **'You’re not on Wi-Fi. This download uses mobile data.'**
  String get offlineRegionSectionYouReNotOnWi;

  /// No description provided for @offlineRegionSectionKeepsTheMapVisibleWithout.
  ///
  /// In en, this message translates to:
  /// **'Keeps the map visible without signal. Turn-by-turn routes still need a connection for now.'**
  String get offlineRegionSectionKeepsTheMapVisibleWithout;

  /// No description provided for @offlineRegionSectionNoOfflineMapIsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No offline map is available for your area yet.'**
  String get offlineRegionSectionNoOfflineMapIsAvailable;

  /// No description provided for @offlineRegionSectionOfflineMap.
  ///
  /// In en, this message translates to:
  /// **'Offline map'**
  String get offlineRegionSectionOfflineMap;

  /// No description provided for @notificationsNoNotificationsYet.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get notificationsNoNotificationsYet;

  /// No description provided for @notificationsStayUpdatedOnYourDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Stay updated on your deliveries, account and more.'**
  String get notificationsStayUpdatedOnYourDeliveries;

  /// No description provided for @notificationsNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsNotifications;

  /// No description provided for @notificationsNotificationSettings.
  ///
  /// In en, this message translates to:
  /// **'Notification settings'**
  String get notificationsNotificationSettings;

  /// No description provided for @notificationsMarkAllAsRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get notificationsMarkAllAsRead;

  /// No description provided for @notificationsPleaseTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Please try again.'**
  String get notificationsPleaseTryAgain;

  /// No description provided for @notificationsCouldNotUpdateNotifications.
  ///
  /// In en, this message translates to:
  /// **'Could not update notifications'**
  String get notificationsCouldNotUpdateNotifications;

  /// No description provided for @sauriNotificationBannerDismissNotification.
  ///
  /// In en, this message translates to:
  /// **'Dismiss notification'**
  String get sauriNotificationBannerDismissNotification;

  /// No description provided for @sauriNotificationBannerDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get sauriNotificationBannerDismiss;

  /// No description provided for @sauriNotificationCardExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get sauriNotificationCardExpired;

  /// No description provided for @sauriNotificationDetailsThisRequestHasExpired.
  ///
  /// In en, this message translates to:
  /// **'This request has expired.'**
  String get sauriNotificationDetailsThisRequestHasExpired;

  /// No description provided for @sauriNotificationDetailsNotification.
  ///
  /// In en, this message translates to:
  /// **'Notification'**
  String get sauriNotificationDetailsNotification;

  /// No description provided for @sauriNotificationOverlayPickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get sauriNotificationOverlayPickup;

  /// No description provided for @sauriNotificationOverlayEstEarnings.
  ///
  /// In en, this message translates to:
  /// **'Est. earnings'**
  String get sauriNotificationOverlayEstEarnings;

  /// No description provided for @sauriNotificationOverlaySecondsLeft.
  ///
  /// In en, this message translates to:
  /// **'{seconds} seconds left'**
  String sauriNotificationOverlaySecondsLeft(Object seconds);

  /// No description provided for @sauriNotificationPermissionTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get sauriNotificationPermissionTurnOn;

  /// No description provided for @sauriNotificationPermissionNotificationsAreOffYouMay.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off. You may miss delivery requests while the app is closed.'**
  String get sauriNotificationPermissionNotificationsAreOffYouMay;

  /// No description provided for @sauriNotificationPermissionYouCanChangeThisAny.
  ///
  /// In en, this message translates to:
  /// **'You can change this any time in Settings › Notifications.'**
  String get sauriNotificationPermissionYouCanChangeThisAny;

  /// No description provided for @sauriNotificationPermissionNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get sauriNotificationPermissionNotNow;

  /// No description provided for @sauriNotificationPermissionTurnOnNotifications.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications'**
  String get sauriNotificationPermissionTurnOnNotifications;

  /// No description provided for @sauriNotificationPermissionDeliveryRequestsExpireQuicklyTurn.
  ///
  /// In en, this message translates to:
  /// **'Delivery requests expire quickly. Turn on notifications so you hear about them even when SauriMart Rider is in the background.'**
  String get sauriNotificationPermissionDeliveryRequestsExpireQuicklyTurn;

  /// No description provided for @sauriNotificationPermissionNeverMissADelivery.
  ///
  /// In en, this message translates to:
  /// **'Never miss a delivery'**
  String get sauriNotificationPermissionNeverMissADelivery;

  /// No description provided for @launchGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get launchGetStarted;

  /// No description provided for @launchAcceptDeliveryRequestsHitThe.
  ///
  /// In en, this message translates to:
  /// **'Accept delivery requests, hit the road, and get paid for every trip you complete with SauriMart.'**
  String get launchAcceptDeliveryRequestsHitThe;

  /// No description provided for @launchRideWithUsEarnWith.
  ///
  /// In en, this message translates to:
  /// **'Ride with Us.\nEarn with Us.'**
  String get launchRideWithUsEarnWith;

  /// No description provided for @launchSaurimart.
  ///
  /// In en, this message translates to:
  /// **'SauriMart'**
  String get launchSaurimart;

  /// No description provided for @launchYourSavedSessionCouldNot.
  ///
  /// In en, this message translates to:
  /// **'Your saved session could not be accessed. Please try again.'**
  String get launchYourSavedSessionCouldNot;

  /// No description provided for @launchUnableToRestoreYourSession.
  ///
  /// In en, this message translates to:
  /// **'Unable to restore your session'**
  String get launchUnableToRestoreYourSession;

  /// No description provided for @onboardingSetYourAvailability.
  ///
  /// In en, this message translates to:
  /// **'Set your availability'**
  String get onboardingSetYourAvailability;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @payoutMethodAccountHolder.
  ///
  /// In en, this message translates to:
  /// **'Account holder'**
  String get payoutMethodAccountHolder;

  /// No description provided for @payoutMethodPayoutDetailsSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Payout details submitted'**
  String get payoutMethodPayoutDetailsSubmitted;

  /// No description provided for @payoutMethodNameRegisteredOnTheAccount.
  ///
  /// In en, this message translates to:
  /// **'Name registered on the account'**
  String get payoutMethodNameRegisteredOnTheAccount;

  /// No description provided for @payoutMethodAccountHolderName.
  ///
  /// In en, this message translates to:
  /// **'Account holder name'**
  String get payoutMethodAccountHolderName;

  /// No description provided for @payoutMethodSelectWhereYouWantYour.
  ///
  /// In en, this message translates to:
  /// **'Select where you want your earnings sent.'**
  String get payoutMethodSelectWhereYouWantYour;

  /// No description provided for @payoutMethodChooseAPayoutMethod.
  ///
  /// In en, this message translates to:
  /// **'Choose a payout method'**
  String get payoutMethodChooseAPayoutMethod;

  /// No description provided for @payoutMethodSelectAProvider.
  ///
  /// In en, this message translates to:
  /// **'Select a provider'**
  String get payoutMethodSelectAProvider;

  /// No description provided for @payoutMethodEnterYourBankName.
  ///
  /// In en, this message translates to:
  /// **'Enter your bank name'**
  String get payoutMethodEnterYourBankName;

  /// No description provided for @payoutMethodActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get payoutMethodActive;

  /// No description provided for @payoutMethodNoPayoutMethodSetUp.
  ///
  /// In en, this message translates to:
  /// **'No payout method set up yet'**
  String get payoutMethodNoPayoutMethodSetUp;

  /// No description provided for @payoutMethodAccountDetailsAreUnavailableRefresh.
  ///
  /// In en, this message translates to:
  /// **'Account details are unavailable. Refresh your account to view them.'**
  String get payoutMethodAccountDetailsAreUnavailableRefresh;

  /// No description provided for @payoutMethodPayoutMethodConfigured.
  ///
  /// In en, this message translates to:
  /// **'Payout method configured'**
  String get payoutMethodPayoutMethodConfigured;

  /// No description provided for @payoutMethodChooseHowYouDLike.
  ///
  /// In en, this message translates to:
  /// **'Choose how you’d like to receive your earnings.'**
  String get payoutMethodChooseHowYouDLike;

  /// No description provided for @policiesCouldNotLoadThisPolicy.
  ///
  /// In en, this message translates to:
  /// **'Could not load this policy version. Please try again.'**
  String get policiesCouldNotLoadThisPolicy;

  /// No description provided for @policiesVersion2.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String policiesVersion2(Object version);

  /// No description provided for @policiesVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version} · {state}'**
  String policiesVersion(Object version, Object state);

  /// No description provided for @policiesNoPoliciesAreCurrentlyAvailable.
  ///
  /// In en, this message translates to:
  /// **'No policies are currently available.'**
  String get policiesNoPoliciesAreCurrentlyAvailable;

  /// No description provided for @policiesCouldNotLoadPoliciesCheck.
  ///
  /// In en, this message translates to:
  /// **'Could not load policies. Check your connection and try again.'**
  String get policiesCouldNotLoadPoliciesCheck;

  /// No description provided for @policiesReviewYourCurrentPoliciesAnd.
  ///
  /// In en, this message translates to:
  /// **'Review your current policies and acceptance.'**
  String get policiesReviewYourCurrentPoliciesAnd;

  /// No description provided for @policiesTermsPolicies.
  ///
  /// In en, this message translates to:
  /// **'Terms & Policies'**
  String get policiesTermsPolicies;

  /// No description provided for @countryChangeWithdrawRequest.
  ///
  /// In en, this message translates to:
  /// **'Withdraw request'**
  String get countryChangeWithdrawRequest;

  /// No description provided for @countryChangeSendRequest.
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get countryChangeSendRequest;

  /// No description provided for @countryChangeWhyAreYouMoving.
  ///
  /// In en, this message translates to:
  /// **'Why are you moving?'**
  String get countryChangeWhyAreYouMoving;

  /// No description provided for @countryChangeMoveTo.
  ///
  /// In en, this message translates to:
  /// **'Move to {toCountry}?'**
  String countryChangeMoveTo(Object toCountry);

  /// No description provided for @personalInformationRetryCountries.
  ///
  /// In en, this message translates to:
  /// **'Retry countries'**
  String get personalInformationRetryCountries;

  /// No description provided for @personalInformationEditInformation.
  ///
  /// In en, this message translates to:
  /// **'Edit information'**
  String get personalInformationEditInformation;

  /// No description provided for @personalInformationYourAccountDetails.
  ///
  /// In en, this message translates to:
  /// **'Your account details.'**
  String get personalInformationYourAccountDetails;

  /// No description provided for @personalInformationPersonalInformation.
  ///
  /// In en, this message translates to:
  /// **'Personal Information'**
  String get personalInformationPersonalInformation;

  /// No description provided for @personalInformationPleaseTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Please try again.'**
  String get personalInformationPleaseTryAgain;

  /// No description provided for @personalInformationCouldNotSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Could not save changes'**
  String get personalInformationCouldNotSaveChanges;

  /// No description provided for @personalInformationYourAccountDetailsHaveBeen.
  ///
  /// In en, this message translates to:
  /// **'Your account details have been updated.'**
  String get personalInformationYourAccountDetailsHaveBeen;

  /// No description provided for @personalInformationInformationUpdated.
  ///
  /// In en, this message translates to:
  /// **'Information updated'**
  String get personalInformationInformationUpdated;

  /// No description provided for @personalInformationAccountChangesCanBeSaved.
  ///
  /// In en, this message translates to:
  /// **'Account changes can be saved once your account is connected.'**
  String get personalInformationAccountChangesCanBeSaved;

  /// No description provided for @personalInformationCountryChangeRequestsAreNot.
  ///
  /// In en, this message translates to:
  /// **'Country-change requests are not available yet. Your current country has not changed.'**
  String get personalInformationCountryChangeRequestsAreNot;

  /// No description provided for @personalInformationCountryChangeRequiresReview.
  ///
  /// In en, this message translates to:
  /// **'Country change requires review'**
  String get personalInformationCountryChangeRequiresReview;

  /// No description provided for @personalInformationCouldNotWithdrawTheRequest.
  ///
  /// In en, this message translates to:
  /// **'Could not withdraw the request'**
  String get personalInformationCouldNotWithdrawTheRequest;

  /// No description provided for @personalInformationRequestNotSent.
  ///
  /// In en, this message translates to:
  /// **'Request not sent'**
  String get personalInformationRequestNotSent;

  /// No description provided for @personalInformationSupportWillReviewYourCountry.
  ///
  /// In en, this message translates to:
  /// **'Support will review your country change.'**
  String get personalInformationSupportWillReviewYourCountry;

  /// No description provided for @personalInformationRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent'**
  String get personalInformationRequestSent;

  /// No description provided for @personalInformationWithdrawYourCurrentCountryChange.
  ///
  /// In en, this message translates to:
  /// **'Withdraw your current country change request to make a new one.'**
  String get personalInformationWithdrawYourCurrentCountryChange;

  /// No description provided for @personalInformationRequestAlreadyWaiting.
  ///
  /// In en, this message translates to:
  /// **'Request already waiting'**
  String get personalInformationRequestAlreadyWaiting;

  /// No description provided for @profileViewDetails.
  ///
  /// In en, this message translates to:
  /// **'View Details'**
  String get profileViewDetails;

  /// No description provided for @profileSignOutOfYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Sign out of your account'**
  String get profileSignOutOfYourAccount;

  /// No description provided for @profileLogOut.
  ///
  /// In en, this message translates to:
  /// **'Log Out'**
  String get profileLogOut;

  /// No description provided for @profileAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get profileAccount;

  /// No description provided for @profileInviteAFellowRiderAnd.
  ///
  /// In en, this message translates to:
  /// **'Invite a fellow rider and earn bonuses on their deliveries.'**
  String get profileInviteAFellowRiderAnd;

  /// No description provided for @profileReferAFriendEarnRewards.
  ///
  /// In en, this message translates to:
  /// **'Refer a Friend, Earn Rewards'**
  String get profileReferAFriendEarnRewards;

  /// No description provided for @profileHello.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String profileHello(Object name);

  /// No description provided for @profileUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get profileUpdate;

  /// No description provided for @profileCouldNotOpenTheUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not open the update link. Please try again.'**
  String get profileCouldNotOpenTheUpdate;

  /// No description provided for @profileUpdateSaurimartRiderToGet.
  ///
  /// In en, this message translates to:
  /// **'Update SauriMart Rider to get the latest improvements.'**
  String get profileUpdateSaurimartRiderToGet;

  /// No description provided for @profileANewVersionIsAvailable.
  ///
  /// In en, this message translates to:
  /// **'A new version is available'**
  String get profileANewVersionIsAvailable;

  /// No description provided for @profileAddAndManageYourDelivery.
  ///
  /// In en, this message translates to:
  /// **'Add and manage your delivery vehicle.'**
  String get profileAddAndManageYourDelivery;

  /// No description provided for @profileVehicleDetails.
  ///
  /// In en, this message translates to:
  /// **'Vehicle details'**
  String get profileVehicleDetails;

  /// No description provided for @profileVerifyYourPersonalDetailsAnd.
  ///
  /// In en, this message translates to:
  /// **'Verify your personal details and ID.'**
  String get profileVerifyYourPersonalDetailsAnd;

  /// No description provided for @profileIdentityVerification.
  ///
  /// In en, this message translates to:
  /// **'Identity Verification'**
  String get profileIdentityVerification;

  /// No description provided for @profileManageYourVerificationAndVehicle.
  ///
  /// In en, this message translates to:
  /// **'Manage your verification and vehicle information.'**
  String get profileManageYourVerificationAndVehicle;

  /// No description provided for @profileProfileDetails.
  ///
  /// In en, this message translates to:
  /// **'Profile details'**
  String get profileProfileDetails;

  /// No description provided for @profileThisFeatureWillBeAvailable.
  ///
  /// In en, this message translates to:
  /// **'This feature will be available when connected to your account.'**
  String get profileThisFeatureWillBeAvailable;

  /// No description provided for @referralsShareYourCodeToGet.
  ///
  /// In en, this message translates to:
  /// **'Share your code to get started.'**
  String get referralsShareYourCodeToGet;

  /// No description provided for @referralsNoReferralsYet.
  ///
  /// In en, this message translates to:
  /// **'No referrals yet'**
  String get referralsNoReferralsYet;

  /// No description provided for @referralsYourReferrals.
  ///
  /// In en, this message translates to:
  /// **'Your Referrals'**
  String get referralsYourReferrals;

  /// No description provided for @referralsHowItWorks.
  ///
  /// In en, this message translates to:
  /// **'How it Works'**
  String get referralsHowItWorks;

  /// No description provided for @referralsTotalEarned.
  ///
  /// In en, this message translates to:
  /// **'Total Earned'**
  String get referralsTotalEarned;

  /// No description provided for @referralsSuccessfulReferrals.
  ///
  /// In en, this message translates to:
  /// **'Successful Referrals'**
  String get referralsSuccessfulReferrals;

  /// No description provided for @referralsShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get referralsShare;

  /// No description provided for @referralsCopyCode2.
  ///
  /// In en, this message translates to:
  /// **'Copy Code'**
  String get referralsCopyCode2;

  /// No description provided for @referralsYourReferralCode.
  ///
  /// In en, this message translates to:
  /// **'Your Referral Code'**
  String get referralsYourReferralCode;

  /// No description provided for @referralsInviteFriendsToJoinSaurimart.
  ///
  /// In en, this message translates to:
  /// **'Invite friends to join SauriMart.'**
  String get referralsInviteFriendsToJoinSaurimart;

  /// No description provided for @referralsInviteAFriendEarnRewards.
  ///
  /// In en, this message translates to:
  /// **'Invite a Friend,\nEarn Rewards'**
  String get referralsInviteAFriendEarnRewards;

  /// No description provided for @referralsInviteFriendsAndEarnRewards.
  ///
  /// In en, this message translates to:
  /// **'Invite friends and earn rewards.'**
  String get referralsInviteFriendsAndEarnRewards;

  /// No description provided for @referralsReferAFriend.
  ///
  /// In en, this message translates to:
  /// **'Refer a Friend'**
  String get referralsReferAFriend;

  /// No description provided for @referralsCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get referralsCopyCode;

  /// No description provided for @referralsJoinMeAsASaurimart.
  ///
  /// In en, this message translates to:
  /// **'Join me as a SauriMart rider! Use my referral code: {value}'**
  String referralsJoinMeAsASaurimart(Object value);

  /// No description provided for @referralsShareYourReferralCode.
  ///
  /// In en, this message translates to:
  /// **'Share your referral code'**
  String get referralsShareYourReferralCode;

  /// No description provided for @referralsReferralCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Referral code copied.'**
  String get referralsReferralCodeCopied;

  /// No description provided for @referralsCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get referralsCopied;

  /// No description provided for @reviewsCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get reviewsCustomer;

  /// No description provided for @reviewsOutOf5Stars.
  ///
  /// In en, this message translates to:
  /// **'{rating} out of 5 stars'**
  String reviewsOutOf5Stars(Object rating);

  /// No description provided for @reviewsNoReviewsYet.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet.'**
  String get reviewsNoReviewsYet;

  /// No description provided for @reviewsReviewDetails.
  ///
  /// In en, this message translates to:
  /// **'Review Details'**
  String get reviewsReviewDetails;

  /// No description provided for @reviewsLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest {reviews}'**
  String reviewsLatest(Object reviews);

  /// No description provided for @reviewsRatingBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Rating breakdown'**
  String get reviewsRatingBreakdown;

  /// No description provided for @reviewsRatingsFromCustomersOnYour.
  ///
  /// In en, this message translates to:
  /// **'Ratings from customers on your deliveries.'**
  String get reviewsRatingsFromCustomersOnYour;

  /// No description provided for @reviewsReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get reviewsReviews;

  /// No description provided for @safetySendAgain.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get safetySendAgain;

  /// No description provided for @safetySendsYourLocationToThe.
  ///
  /// In en, this message translates to:
  /// **'Sends your location to the SauriMart safety team. It does not call the police; use the call button below for that.'**
  String get safetySendsYourLocationToThe;

  /// No description provided for @safetyHoldToSendSos.
  ///
  /// In en, this message translates to:
  /// **'Hold to send SOS'**
  String get safetyHoldToSendSos;

  /// No description provided for @safetyWhatIsHappening.
  ///
  /// In en, this message translates to:
  /// **'What is happening?'**
  String get safetyWhatIsHappening;

  /// No description provided for @safetyForALostOrderPayment.
  ///
  /// In en, this message translates to:
  /// **'For a lost order, payment or account problem, use Help Center instead; it does not alert the safety team.'**
  String get safetyForALostOrderPayment;

  /// No description provided for @safetySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get safetySave;

  /// No description provided for @safetyPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get safetyPhoneNumber;

  /// No description provided for @safetyName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get safetyName;

  /// No description provided for @safetySomeoneWhoCanReceiveYour.
  ///
  /// In en, this message translates to:
  /// **'Someone who can receive your trip location by text. Saved on this phone only.'**
  String get safetySomeoneWhoCanReceiveYour;

  /// No description provided for @safetyTrustedContact.
  ///
  /// In en, this message translates to:
  /// **'Trusted contact'**
  String get safetyTrustedContact;

  /// No description provided for @safetyTurnOnLocationToShare.
  ///
  /// In en, this message translates to:
  /// **'Turn on location to share your trip.'**
  String get safetyTurnOnLocationToShare;

  /// No description provided for @safetySosNotSent.
  ///
  /// In en, this message translates to:
  /// **'SOS not sent'**
  String get safetySosNotSent;

  /// No description provided for @safetyLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Location unavailable'**
  String get safetyLocationUnavailable;

  /// No description provided for @licensesCouldNotLoadLicences.
  ///
  /// In en, this message translates to:
  /// **'Could not load licences.'**
  String get licensesCouldNotLoadLicences;

  /// No description provided for @licensesMapDataOpenstreetmapContributors.
  ///
  /// In en, this message translates to:
  /// **'Map data © OpenStreetMap contributors'**
  String get licensesMapDataOpenstreetmapContributors;

  /// No description provided for @licensesSoftwareAndDataUsedBy.
  ///
  /// In en, this message translates to:
  /// **'Software and data used by SauriMart Rider.'**
  String get licensesSoftwareAndDataUsedBy;

  /// No description provided for @licensesOpenSourceLicences.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get licensesOpenSourceLicences;

  /// No description provided for @navigationSettingsYourChoiceAppliesWhenYou.
  ///
  /// In en, this message translates to:
  /// **'Your choice applies when you navigate to a pickup or drop-off.'**
  String get navigationSettingsYourChoiceAppliesWhenYou;

  /// No description provided for @navigationSettingsGoodToKnow.
  ///
  /// In en, this message translates to:
  /// **'Good to know'**
  String get navigationSettingsGoodToKnow;

  /// No description provided for @navigationSettingsPracticeSaurimartNavigation.
  ///
  /// In en, this message translates to:
  /// **'Practice SauriMart Navigation'**
  String get navigationSettingsPracticeSaurimartNavigation;

  /// No description provided for @navigationSettingsChooseTheNavigationAppYou.
  ///
  /// In en, this message translates to:
  /// **'Choose the navigation app you want to use for your deliveries.'**
  String get navigationSettingsChooseTheNavigationAppYou;

  /// No description provided for @navigationSettingsNavigationApp.
  ///
  /// In en, this message translates to:
  /// **'Navigation App'**
  String get navigationSettingsNavigationApp;

  /// No description provided for @securityKeepYourAccountSecure.
  ///
  /// In en, this message translates to:
  /// **'Keep your account secure'**
  String get securityKeepYourAccountSecure;

  /// No description provided for @securityChangingYourPasswordSignsYou.
  ///
  /// In en, this message translates to:
  /// **'Changing your password signs you out on all devices.'**
  String get securityChangingYourPasswordSignsYou;

  /// No description provided for @securityAtLeast8Characters.
  ///
  /// In en, this message translates to:
  /// **'✓  At least 8 characters'**
  String get securityAtLeast8Characters;

  /// No description provided for @securityPasswordRequirements.
  ///
  /// In en, this message translates to:
  /// **'Password requirements'**
  String get securityPasswordRequirements;

  /// No description provided for @securityAfterYouEnterYourPassword.
  ///
  /// In en, this message translates to:
  /// **'After you enter your password, a verification code is required to sign in. Sign-in verification cannot be changed in the app currently.'**
  String get securityAfterYouEnterYourPassword;

  /// No description provided for @securitySignInVerification.
  ///
  /// In en, this message translates to:
  /// **'Sign-in verification'**
  String get securitySignInVerification;

  /// No description provided for @securityTwoFactorAuthentication.
  ///
  /// In en, this message translates to:
  /// **'Two-factor authentication'**
  String get securityTwoFactorAuthentication;

  /// No description provided for @securityUpdateYourAccountPassword.
  ///
  /// In en, this message translates to:
  /// **'Update your account password.'**
  String get securityUpdateYourAccountPassword;

  /// No description provided for @securityChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get securityChangePassword;

  /// No description provided for @securityForYourSecurityPleaseSign.
  ///
  /// In en, this message translates to:
  /// **'For your security, please sign in again with your new password.'**
  String get securityForYourSecurityPleaseSign;

  /// No description provided for @securityPasswordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed'**
  String get securityPasswordChanged;

  /// No description provided for @settingsTextsWhenAPayoutFails.
  ///
  /// In en, this message translates to:
  /// **'Texts when a payout fails or your verification needs action'**
  String get settingsTextsWhenAPayoutFails;

  /// No description provided for @settingsSmsAlerts.
  ///
  /// In en, this message translates to:
  /// **'SMS Alerts'**
  String get settingsSmsAlerts;

  /// No description provided for @settingsVerificationAndPayoutUpdatesTo.
  ///
  /// In en, this message translates to:
  /// **'Verification and payout updates to your verified email'**
  String get settingsVerificationAndPayoutUpdatesTo;

  /// No description provided for @settingsEmailNotifications.
  ///
  /// In en, this message translates to:
  /// **'Email Notifications'**
  String get settingsEmailNotifications;

  /// No description provided for @settingsAlertsAboutYourEarningsAnd.
  ///
  /// In en, this message translates to:
  /// **'Alerts about your earnings and payouts'**
  String get settingsAlertsAboutYourEarningsAnd;

  /// No description provided for @settingsEarningsPayouts.
  ///
  /// In en, this message translates to:
  /// **'Earnings & Payouts'**
  String get settingsEarningsPayouts;

  /// No description provided for @settingsUpdatesOnPickupDeliveryAnd.
  ///
  /// In en, this message translates to:
  /// **'Updates on pickup, delivery and completion'**
  String get settingsUpdatesOnPickupDeliveryAnd;

  /// No description provided for @settingsDeliveryUpdates.
  ///
  /// In en, this message translates to:
  /// **'Delivery Updates'**
  String get settingsDeliveryUpdates;

  /// No description provided for @settingsGetNotifiedAboutNewDelivery.
  ///
  /// In en, this message translates to:
  /// **'Get notified about new delivery requests'**
  String get settingsGetNotifiedAboutNewDelivery;

  /// No description provided for @settingsDeliveryRequests.
  ///
  /// In en, this message translates to:
  /// **'Delivery Requests'**
  String get settingsDeliveryRequests;

  /// No description provided for @settingsGetImportantUpdatesAboutDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Get important updates about deliveries, earnings and your account.'**
  String get settingsGetImportantUpdatesAboutDeliveries;

  /// No description provided for @settingsStayInTheLoop.
  ///
  /// In en, this message translates to:
  /// **'Stay in the loop'**
  String get settingsStayInTheLoop;

  /// No description provided for @settingsPermanentlyCloseYourRiderAccount.
  ///
  /// In en, this message translates to:
  /// **'Permanently close your rider account'**
  String get settingsPermanentlyCloseYourRiderAccount;

  /// No description provided for @settingsDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get settingsDeleteAccount;

  /// No description provided for @settingsSoftwareAndDataSaurimartRider.
  ///
  /// In en, this message translates to:
  /// **'Software and data SauriMart Rider uses'**
  String get settingsSoftwareAndDataSaurimartRider;

  /// No description provided for @settingsOpenSourceLicences.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get settingsOpenSourceLicences;

  /// No description provided for @settingsAppVersion.
  ///
  /// In en, this message translates to:
  /// **'App Version'**
  String get settingsAppVersion;

  /// No description provided for @settingsTermsPrivacyAndDataUse.
  ///
  /// In en, this message translates to:
  /// **'Terms, privacy and data use'**
  String get settingsTermsPrivacyAndDataUse;

  /// No description provided for @settingsTermsPolicies.
  ///
  /// In en, this message translates to:
  /// **'Terms & Policies'**
  String get settingsTermsPolicies;

  /// No description provided for @settingsGetHelpFaqsAndSupport.
  ///
  /// In en, this message translates to:
  /// **'Get help, FAQs and support'**
  String get settingsGetHelpFaqsAndSupport;

  /// No description provided for @settingsHelpCenter.
  ///
  /// In en, this message translates to:
  /// **'Help Center'**
  String get settingsHelpCenter;

  /// No description provided for @settingsManageNavigationAndPracticeMode.
  ///
  /// In en, this message translates to:
  /// **'Manage navigation and practice mode'**
  String get settingsManageNavigationAndPracticeMode;

  /// No description provided for @settingsNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get settingsNavigation;

  /// No description provided for @settingsPasswordAndAccountSecurity.
  ///
  /// In en, this message translates to:
  /// **'Password and account security'**
  String get settingsPasswordAndAccountSecurity;

  /// No description provided for @settingsSecurityAccount.
  ///
  /// In en, this message translates to:
  /// **'Security & Account'**
  String get settingsSecurityAccount;

  /// No description provided for @settingsChooseWhatUpdatesYouReceive.
  ///
  /// In en, this message translates to:
  /// **'Choose what updates you receive'**
  String get settingsChooseWhatUpdatesYouReceive;

  /// No description provided for @settingsNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotifications;

  /// No description provided for @settingsThisFeatureWillBeAvailable.
  ///
  /// In en, this message translates to:
  /// **'This feature will be available when your account is connected.'**
  String get settingsThisFeatureWillBeAvailable;

  /// No description provided for @twoFactorPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get twoFactorPassword;

  /// No description provided for @twoFactorConfirmItSYou.
  ///
  /// In en, this message translates to:
  /// **'Confirm it’s you.'**
  String get twoFactorConfirmItSYou;

  /// No description provided for @twoFactorDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get twoFactorDone;

  /// No description provided for @twoFactorIVeSavedMyRecovery.
  ///
  /// In en, this message translates to:
  /// **'I’ve saved my recovery codes'**
  String get twoFactorIVeSavedMyRecovery;

  /// No description provided for @twoFactorCopyAllCodes.
  ///
  /// In en, this message translates to:
  /// **'Copy all codes'**
  String get twoFactorCopyAllCodes;

  /// No description provided for @twoFactorRecoveryCodesCopied.
  ///
  /// In en, this message translates to:
  /// **'Recovery codes copied.'**
  String get twoFactorRecoveryCodesCopied;

  /// No description provided for @twoFactorRecoveryCodes.
  ///
  /// In en, this message translates to:
  /// **'Recovery codes'**
  String get twoFactorRecoveryCodes;

  /// No description provided for @twoFactorCodeFromYourApp.
  ///
  /// In en, this message translates to:
  /// **'Code from your app'**
  String get twoFactorCodeFromYourApp;

  /// No description provided for @twoFactor2EnterThe6Digit.
  ///
  /// In en, this message translates to:
  /// **'2. Enter the 6-digit code'**
  String get twoFactor2EnterThe6Digit;

  /// No description provided for @twoFactorSetupKeyCopied.
  ///
  /// In en, this message translates to:
  /// **'Setup key copied.'**
  String get twoFactorSetupKeyCopied;

  /// No description provided for @twoFactorCopySetupKey.
  ///
  /// In en, this message translates to:
  /// **'Copy setup key'**
  String get twoFactorCopySetupKey;

  /// No description provided for @twoFactorCanTScanEnterThis.
  ///
  /// In en, this message translates to:
  /// **'Can’t scan? Enter this setup key instead:'**
  String get twoFactorCanTScanEnterThis;

  /// No description provided for @twoFactorAuthenticatorQrCode.
  ///
  /// In en, this message translates to:
  /// **'Authenticator QR code'**
  String get twoFactorAuthenticatorQrCode;

  /// No description provided for @twoFactorInYourAuthenticatorAppAdd.
  ///
  /// In en, this message translates to:
  /// **'In your authenticator app, add an account and scan the code.'**
  String get twoFactorInYourAuthenticatorAppAdd;

  /// No description provided for @twoFactor1ScanThisQrCode.
  ///
  /// In en, this message translates to:
  /// **'1. Scan this QR code'**
  String get twoFactor1ScanThisQrCode;

  /// No description provided for @twoFactorSetUpAuthenticator.
  ///
  /// In en, this message translates to:
  /// **'Set up authenticator'**
  String get twoFactorSetUpAuthenticator;

  /// No description provided for @twoFactorTurnOffTwoStepVerification.
  ///
  /// In en, this message translates to:
  /// **'Turn off two-step verification'**
  String get twoFactorTurnOffTwoStepVerification;

  /// No description provided for @twoFactorCreateNewRecoveryCodes.
  ///
  /// In en, this message translates to:
  /// **'Create new recovery codes'**
  String get twoFactorCreateNewRecoveryCodes;

  /// No description provided for @twoFactorSetUpAuthenticatorApp.
  ///
  /// In en, this message translates to:
  /// **'Set up authenticator app'**
  String get twoFactorSetUpAuthenticatorApp;

  /// No description provided for @twoFactorUseAnAuthenticatorAppAs.
  ///
  /// In en, this message translates to:
  /// **'Use an authenticator app as a second step when you sign in.'**
  String get twoFactorUseAnAuthenticatorAppAs;

  /// No description provided for @twoFactorTwoStepVerification.
  ///
  /// In en, this message translates to:
  /// **'Two-step verification'**
  String get twoFactorTwoStepVerification;

  /// No description provided for @twoFactorCouldnTConfirmItS.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t confirm it’s you'**
  String get twoFactorCouldnTConfirmItS;

  /// No description provided for @twoFactorSignInUsesEmailedCodes.
  ///
  /// In en, this message translates to:
  /// **'Sign-in uses emailed codes again.'**
  String get twoFactorSignInUsesEmailedCodes;

  /// No description provided for @twoFactorTwoStepVerificationIsOff.
  ///
  /// In en, this message translates to:
  /// **'Two-step verification is off'**
  String get twoFactorTwoStepVerificationIsOff;

  /// No description provided for @helpCenterOrEmailUsAt.
  ///
  /// In en, this message translates to:
  /// **'Or email us at '**
  String get helpCenterOrEmailUsAt;

  /// No description provided for @helpCenterChatWithSupport.
  ///
  /// In en, this message translates to:
  /// **'Chat with Support'**
  String get helpCenterChatWithSupport;

  /// No description provided for @helpCenterGetInTouchWithOur.
  ///
  /// In en, this message translates to:
  /// **'Get in touch with our support team.'**
  String get helpCenterGetInTouchWithOur;

  /// No description provided for @helpCenterStillNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'Still need help?'**
  String get helpCenterStillNeedHelp;

  /// No description provided for @helpCenterNoMatchingQuestionsTryAnother.
  ///
  /// In en, this message translates to:
  /// **'No matching questions. Try another search or topic.'**
  String get helpCenterNoMatchingQuestionsTryAnother;

  /// No description provided for @helpCenterClearTopic.
  ///
  /// In en, this message translates to:
  /// **'Clear topic'**
  String get helpCenterClearTopic;

  /// No description provided for @helpCenterFrequentlyAskedQuestions.
  ///
  /// In en, this message translates to:
  /// **'Frequently asked questions'**
  String get helpCenterFrequentlyAskedQuestions;

  /// No description provided for @helpCenterBrowseByTopic.
  ///
  /// In en, this message translates to:
  /// **'Browse by topic'**
  String get helpCenterBrowseByTopic;

  /// No description provided for @helpCenterSearchForAQuestion.
  ///
  /// In en, this message translates to:
  /// **'Search for a question'**
  String get helpCenterSearchForAQuestion;

  /// No description provided for @helpCenterFindAnswersToCommonQuestions.
  ///
  /// In en, this message translates to:
  /// **'Find answers to common questions or get support.'**
  String get helpCenterFindAnswersToCommonQuestions;

  /// No description provided for @helpCenterHowCanWeHelpYou.
  ///
  /// In en, this message translates to:
  /// **'How can we help you?'**
  String get helpCenterHowCanWeHelpYou;

  /// No description provided for @helpCenterFindAnswersAndGetSupport.
  ///
  /// In en, this message translates to:
  /// **'Find answers and get support.'**
  String get helpCenterFindAnswersAndGetSupport;

  /// No description provided for @helpCenterHelpCenter.
  ///
  /// In en, this message translates to:
  /// **'Help Center'**
  String get helpCenterHelpCenter;

  /// No description provided for @helpCenterCouldNotOpenAnEmail.
  ///
  /// In en, this message translates to:
  /// **'Could not open an email app. Email {supportEmail}.'**
  String helpCenterCouldNotOpenAnEmail(Object supportEmail);

  /// No description provided for @helpCenterEmailAppUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Email app unavailable'**
  String get helpCenterEmailAppUnavailable;

  /// No description provided for @helpCenterDispatchChatWillBeAvailable.
  ///
  /// In en, this message translates to:
  /// **'Dispatch chat will be available when support is connected.'**
  String get helpCenterDispatchChatWillBeAvailable;

  /// No description provided for @supportChatTypeAMessage.
  ///
  /// In en, this message translates to:
  /// **'Type a message...'**
  String get supportChatTypeAMessage;

  /// No description provided for @supportChatNotSentTapToRetry.
  ///
  /// In en, this message translates to:
  /// **'Not sent · Tap to retry'**
  String get supportChatNotSentTapToRetry;

  /// No description provided for @supportChatSendAMessageToStart.
  ///
  /// In en, this message translates to:
  /// **'Send a message to start the conversation.'**
  String get supportChatSendAMessageToStart;

  /// No description provided for @supportChatSaurimartSupport.
  ///
  /// In en, this message translates to:
  /// **'SauriMart Support'**
  String get supportChatSaurimartSupport;

  /// No description provided for @supportChatStartAConversationWhenYou.
  ///
  /// In en, this message translates to:
  /// **'Start a conversation when you need help.'**
  String get supportChatStartAConversationWhenYou;

  /// No description provided for @supportChatNoSupportChatsYet.
  ///
  /// In en, this message translates to:
  /// **'No support chats yet'**
  String get supportChatNoSupportChatsYet;

  /// No description provided for @supportChatYourConversationsWithSaurimartSupport.
  ///
  /// In en, this message translates to:
  /// **'Your conversations with SauriMart Support.'**
  String get supportChatYourConversationsWithSaurimartSupport;

  /// No description provided for @supportChatSupportChats.
  ///
  /// In en, this message translates to:
  /// **'Support Chats'**
  String get supportChatSupportChats;

  /// No description provided for @supportChatMaybeLater.
  ///
  /// In en, this message translates to:
  /// **'Maybe later'**
  String get supportChatMaybeLater;

  /// No description provided for @supportChatStartChat.
  ///
  /// In en, this message translates to:
  /// **'Start Chat'**
  String get supportChatStartChat;

  /// No description provided for @supportChatGetQuickAndReliableHelp.
  ///
  /// In en, this message translates to:
  /// **'Get quick and reliable help from the SauriMart team, right in the app.'**
  String get supportChatGetQuickAndReliableHelp;

  /// No description provided for @supportChatChatWithSupport.
  ///
  /// In en, this message translates to:
  /// **'Chat with Support'**
  String get supportChatChatWithSupport;

  /// No description provided for @supportChatMessageNotSent.
  ///
  /// In en, this message translates to:
  /// **'Message not sent'**
  String get supportChatMessageNotSent;

  /// No description provided for @supportTicketsWriteAMessage.
  ///
  /// In en, this message translates to:
  /// **'Write a message'**
  String get supportTicketsWriteAMessage;

  /// No description provided for @supportTicketsMessagingIsAvailableOnceSupport.
  ///
  /// In en, this message translates to:
  /// **'Messaging is available once support is connected.'**
  String get supportTicketsMessagingIsAvailableOnceSupport;

  /// No description provided for @supportTicketsStatusHistory.
  ///
  /// In en, this message translates to:
  /// **'Status History'**
  String get supportTicketsStatusHistory;

  /// No description provided for @supportTicketsNoMessagesYet.
  ///
  /// In en, this message translates to:
  /// **'No messages yet.'**
  String get supportTicketsNoMessagesYet;

  /// No description provided for @supportTicketsConversation.
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get supportTicketsConversation;

  /// No description provided for @supportTicketsAttachment.
  ///
  /// In en, this message translates to:
  /// **'Attachment'**
  String get supportTicketsAttachment;

  /// No description provided for @supportTicketsTicketDetails.
  ///
  /// In en, this message translates to:
  /// **'Ticket Details'**
  String get supportTicketsTicketDetails;

  /// No description provided for @supportTicketsReturnToTicket.
  ///
  /// In en, this message translates to:
  /// **'Return to Ticket'**
  String get supportTicketsReturnToTicket;

  /// No description provided for @supportTicketsCouldnTSubmitTicket.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t submit ticket'**
  String get supportTicketsCouldnTSubmitTicket;

  /// No description provided for @supportTicketsBackToTickets.
  ///
  /// In en, this message translates to:
  /// **'Back to Tickets'**
  String get supportTicketsBackToTickets;

  /// No description provided for @supportTicketsViewTicketDetails.
  ///
  /// In en, this message translates to:
  /// **'View Ticket Details'**
  String get supportTicketsViewTicketDetails;

  /// No description provided for @supportTicketsYourTicketWillBeSaved.
  ///
  /// In en, this message translates to:
  /// **'Your ticket will be saved for this session. Submission is not connected yet.'**
  String get supportTicketsYourTicketWillBeSaved;

  /// No description provided for @supportTicketsRemoveAttachment.
  ///
  /// In en, this message translates to:
  /// **'Remove attachment'**
  String get supportTicketsRemoveAttachment;

  /// No description provided for @supportTicketsJpgPngOrPdfUp.
  ///
  /// In en, this message translates to:
  /// **'JPG, PNG or PDF, up to 5 MB'**
  String get supportTicketsJpgPngOrPdfUp;

  /// No description provided for @supportTicketsAttachmentOptional.
  ///
  /// In en, this message translates to:
  /// **'Attachment (Optional)'**
  String get supportTicketsAttachmentOptional;

  /// No description provided for @supportTicketsPleaseProvideAsMuchDetail.
  ///
  /// In en, this message translates to:
  /// **'Please provide as much detail as possible so we can assist you quickly.'**
  String get supportTicketsPleaseProvideAsMuchDetail;

  /// No description provided for @supportTicketsMessageDetails.
  ///
  /// In en, this message translates to:
  /// **'Message (Details) *'**
  String get supportTicketsMessageDetails;

  /// No description provided for @supportTicketsSelectACategory.
  ///
  /// In en, this message translates to:
  /// **'Select a category'**
  String get supportTicketsSelectACategory;

  /// No description provided for @supportTicketsCategory2.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get supportTicketsCategory2;

  /// No description provided for @supportTicketsCategory.
  ///
  /// In en, this message translates to:
  /// **'Category *'**
  String get supportTicketsCategory;

  /// No description provided for @supportTicketsEGPayoutNotReceived.
  ///
  /// In en, this message translates to:
  /// **'e.g. Payout not received'**
  String get supportTicketsEGPayoutNotReceived;

  /// No description provided for @supportTicketsTicketSubject.
  ///
  /// In en, this message translates to:
  /// **'Ticket Subject *'**
  String get supportTicketsTicketSubject;

  /// No description provided for @supportTicketsLogAnIssueAskA.
  ///
  /// In en, this message translates to:
  /// **'Log an issue, ask a question or report a problem.'**
  String get supportTicketsLogAnIssueAskA;

  /// No description provided for @supportTicketsNeedAssistance.
  ///
  /// In en, this message translates to:
  /// **'Need assistance?'**
  String get supportTicketsNeedAssistance;

  /// No description provided for @supportTicketsTellUsWhatSGoing.
  ///
  /// In en, this message translates to:
  /// **'Tell us what’s going on and we’ll help you out.'**
  String get supportTicketsTellUsWhatSGoing;

  /// No description provided for @supportTicketsCreateNewTicket.
  ///
  /// In en, this message translates to:
  /// **'Create New Ticket'**
  String get supportTicketsCreateNewTicket;

  /// No description provided for @supportTicketsNeedAHandCreateA.
  ///
  /// In en, this message translates to:
  /// **'Need a hand? Create a ticket to get started.'**
  String get supportTicketsNeedAHandCreateA;

  /// No description provided for @supportTicketsSearchTickets.
  ///
  /// In en, this message translates to:
  /// **'Search tickets...'**
  String get supportTicketsSearchTickets;

  /// No description provided for @supportTicketsNewTicket.
  ///
  /// In en, this message translates to:
  /// **'New Ticket'**
  String get supportTicketsNewTicket;

  /// No description provided for @supportTicketsCreateASupportTicketAnd.
  ///
  /// In en, this message translates to:
  /// **'Create a support ticket and our team will get back to you as soon as possible.'**
  String get supportTicketsCreateASupportTicketAnd;

  /// No description provided for @supportTicketsNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'Need help?'**
  String get supportTicketsNeedHelp;

  /// No description provided for @supportTicketsYouHavenTRaisedAny.
  ///
  /// In en, this message translates to:
  /// **'You haven’t raised any support requests.\nNeed help with your account, earnings or deliveries?'**
  String get supportTicketsYouHavenTRaisedAny;

  /// No description provided for @supportTicketsNoSupportTicketsYet.
  ///
  /// In en, this message translates to:
  /// **'No support tickets yet'**
  String get supportTicketsNoSupportTicketsYet;

  /// No description provided for @vehicleToDeliverWithADifferent.
  ///
  /// In en, this message translates to:
  /// **'To deliver with a different vehicle, update it here. Your account keeps one vehicle.'**
  String get vehicleToDeliverWithADifferent;

  /// No description provided for @vehicleUpdateVehicle.
  ///
  /// In en, this message translates to:
  /// **'Update Vehicle'**
  String get vehicleUpdateVehicle;

  /// No description provided for @vehicleReviewStatus.
  ///
  /// In en, this message translates to:
  /// **'Review Status'**
  String get vehicleReviewStatus;

  /// No description provided for @vehicleRegistrationNumber.
  ///
  /// In en, this message translates to:
  /// **'Registration Number'**
  String get vehicleRegistrationNumber;

  /// No description provided for @vehicleEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get vehicleEdit;

  /// No description provided for @vehicleDocumentStatus.
  ///
  /// In en, this message translates to:
  /// **'Document Status'**
  String get vehicleDocumentStatus;

  /// No description provided for @vehicleAddAnotherVehicle.
  ///
  /// In en, this message translates to:
  /// **'Add Another Vehicle'**
  String get vehicleAddAnotherVehicle;

  /// No description provided for @vehicleOpenAppSettings.
  ///
  /// In en, this message translates to:
  /// **'Open app settings'**
  String get vehicleOpenAppSettings;

  /// No description provided for @vehicleCaptureClearPhotosOfThe.
  ///
  /// In en, this message translates to:
  /// **'Capture clear photos of the required documents.'**
  String get vehicleCaptureClearPhotosOfThe;

  /// No description provided for @vehicleVehicleDocuments.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Documents *'**
  String get vehicleVehicleDocuments;

  /// No description provided for @vehicleEGGh12316.
  ///
  /// In en, this message translates to:
  /// **'e.g. GH-123-16'**
  String get vehicleEGGh12316;

  /// No description provided for @vehicleEGHondaCg125.
  ///
  /// In en, this message translates to:
  /// **'e.g. Honda CG 125'**
  String get vehicleEGHondaCg125;

  /// No description provided for @vehicleCar.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get vehicleCar;

  /// No description provided for @vehicleBicycle.
  ///
  /// In en, this message translates to:
  /// **'Bicycle'**
  String get vehicleBicycle;

  /// No description provided for @vehicleBike.
  ///
  /// In en, this message translates to:
  /// **'Bike'**
  String get vehicleBike;

  /// No description provided for @vehicleSelectVehicleType.
  ///
  /// In en, this message translates to:
  /// **'Select vehicle type'**
  String get vehicleSelectVehicleType;

  /// No description provided for @vehicleVehicleType.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Type'**
  String get vehicleVehicleType;

  /// No description provided for @vehicleThisRemovesTheVehicleAnd.
  ///
  /// In en, this message translates to:
  /// **'This removes the vehicle and its documents from this session.'**
  String get vehicleThisRemovesTheVehicleAnd;

  /// No description provided for @vehicleRemoveVehicle.
  ///
  /// In en, this message translates to:
  /// **'Remove vehicle?'**
  String get vehicleRemoveVehicle;

  /// No description provided for @vehicleWeCouldnTSubmitYour.
  ///
  /// In en, this message translates to:
  /// **'We couldn’t submit your vehicle. Check your connection and try again.'**
  String get vehicleWeCouldnTSubmitYour;

  /// No description provided for @feedbackDismissMessage.
  ///
  /// In en, this message translates to:
  /// **'Dismiss message'**
  String get feedbackDismissMessage;

  /// No description provided for @feedbackThisPartOfTheApp.
  ///
  /// In en, this message translates to:
  /// **'This part of the app couldn’t be displayed. Please try again.'**
  String get feedbackThisPartOfTheApp;

  /// No description provided for @dropdownNoMatchingOptions.
  ///
  /// In en, this message translates to:
  /// **'No matching options.'**
  String get dropdownNoMatchingOptions;

  /// No description provided for @dropdownSearchOptions.
  ///
  /// In en, this message translates to:
  /// **'Search options'**
  String get dropdownSearchOptions;

  /// No description provided for @sauriErrorStateSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get sauriErrorStateSignOut;

  /// No description provided for @sauriMapMapAvailableOnAndroidAnd.
  ///
  /// In en, this message translates to:
  /// **'Map available on Android and iOS'**
  String get sauriMapMapAvailableOnAndroidAnd;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently close your SauriMart Rider account'**
  String get deleteAccountSubtitle;

  /// No description provided for @deleteAccountWhatHappens.
  ///
  /// In en, this message translates to:
  /// **'What happens'**
  String get deleteAccountWhatHappens;

  /// No description provided for @deleteAccountErased.
  ///
  /// In en, this message translates to:
  /// **'Your name, contact details, ID documents, photos, payout account, vehicle details and location are erased, and you are signed out everywhere.'**
  String get deleteAccountErased;

  /// No description provided for @deleteAccountBalance.
  ///
  /// In en, this message translates to:
  /// **'Withdraw your balance first. If it is below the minimum withdrawal, contact support for a final settlement.'**
  String get deleteAccountBalance;

  /// No description provided for @deleteAccountRecordsKept.
  ///
  /// In en, this message translates to:
  /// **'Payment and tax records are kept for six years without your name or contact details, as the law requires, then anonymised.'**
  String get deleteAccountRecordsKept;

  /// No description provided for @deleteAccountPermanent.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone. To ride again you would need a new account.'**
  String get deleteAccountPermanent;

  /// No description provided for @deleteAccountConfirmItsYou.
  ///
  /// In en, this message translates to:
  /// **'Confirm it’s you'**
  String get deleteAccountConfirmItsYou;

  /// No description provided for @deleteAccountNoMethod.
  ///
  /// In en, this message translates to:
  /// **'We can’t confirm it’s you from this device. Contact support to delete your account.'**
  String get deleteAccountNoMethod;

  /// No description provided for @deleteAccountMethodPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter my password'**
  String get deleteAccountMethodPassword;

  /// No description provided for @deleteAccountMethodGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google again'**
  String get deleteAccountMethodGoogle;

  /// No description provided for @deleteAccountMethodApple.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Apple again'**
  String get deleteAccountMethodApple;

  /// No description provided for @deleteAccountMethodEmail.
  ///
  /// In en, this message translates to:
  /// **'Email me a code'**
  String get deleteAccountMethodEmail;

  /// No description provided for @deleteAccountPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get deleteAccountPasswordLabel;

  /// No description provided for @deleteAccountCodeHint.
  ///
  /// In en, this message translates to:
  /// **'We’ll send a 6-digit code to {email}.'**
  String deleteAccountCodeHint(String email);

  /// No description provided for @deleteAccountEmailCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Email code'**
  String get deleteAccountEmailCodeLabel;

  /// No description provided for @deleteAccountSendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get deleteAccountSendCode;

  /// No description provided for @deleteAccountResendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend'**
  String get deleteAccountResendCode;

  /// No description provided for @deleteAccountCodeSent.
  ///
  /// In en, this message translates to:
  /// **'Code sent. Check your email.'**
  String get deleteAccountCodeSent;

  /// No description provided for @deleteAccountTotpLabel.
  ///
  /// In en, this message translates to:
  /// **'Authenticator code'**
  String get deleteAccountTotpLabel;

  /// No description provided for @deleteAccountUnderstand.
  ///
  /// In en, this message translates to:
  /// **'I understand my account will be deleted permanently.'**
  String get deleteAccountUnderstand;

  /// No description provided for @deleteAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccountButton;

  /// No description provided for @deleteAccountDeleting.
  ///
  /// In en, this message translates to:
  /// **'Deleting…'**
  String get deleteAccountDeleting;

  /// No description provided for @deleteAccountDone.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get deleteAccountDone;

  /// No description provided for @deleteAccountFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Account not deleted'**
  String get deleteAccountFailedTitle;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn’t delete your account. Please try again.'**
  String get deleteAccountFailed;

  /// No description provided for @deleteAccountRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get deleteAccountRetry;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

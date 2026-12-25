import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_kn.dart';
import 'app_localizations_ml.dart';
import 'app_localizations_ta.dart';
import 'app_localizations_te.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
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
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('kn'),
    Locale('ml'),
    Locale('ta'),
    Locale('te'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'FoodResQ Nexus'**
  String get appTitle;

  /// No description provided for @chooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose Your Language'**
  String get chooseLanguage;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @tamil.
  ///
  /// In en, this message translates to:
  /// **'தமிழ் (Tamil)'**
  String get tamil;

  /// No description provided for @continueBtn.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueBtn;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginTitle;

  /// No description provided for @loginInstruction.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and password to sign in.'**
  String get loginInstruction;

  /// No description provided for @registerTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get registerTitle;

  /// No description provided for @registerInstruction.
  ///
  /// In en, this message translates to:
  /// **'Fill your details and choose your role.'**
  String get registerInstruction;

  /// No description provided for @otpTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify Code'**
  String get otpTitle;

  /// No description provided for @otpInstruction.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code sent to your email.'**
  String get otpInstruction;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @fullNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullNameLabel;

  /// No description provided for @phoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phoneLabel;

  /// No description provided for @otpLabel.
  ///
  /// In en, this message translates to:
  /// **'6-Digit Code'**
  String get otpLabel;

  /// No description provided for @totpLabel.
  ///
  /// In en, this message translates to:
  /// **'Admin 2FA Code (if Admin)'**
  String get totpLabel;

  /// No description provided for @selectRole.
  ///
  /// In en, this message translates to:
  /// **'Who are you?'**
  String get selectRole;

  /// No description provided for @roleDonor.
  ///
  /// In en, this message translates to:
  /// **'Food Donor'**
  String get roleDonor;

  /// No description provided for @roleRecipient.
  ///
  /// In en, this message translates to:
  /// **'Food Recipient'**
  String get roleRecipient;

  /// No description provided for @roleVolunteer.
  ///
  /// In en, this message translates to:
  /// **'Volunteer'**
  String get roleVolunteer;

  /// No description provided for @loginBtn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginBtn;

  /// No description provided for @registerBtn.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get registerBtn;

  /// No description provided for @verifyBtn.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verifyBtn;

  /// No description provided for @resendOtpBtn.
  ///
  /// In en, this message translates to:
  /// **'Send Code Again'**
  String get resendOtpBtn;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'New user? Create Account'**
  String get noAccount;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign In'**
  String get haveAccount;

  /// No description provided for @listenBtn.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get listenBtn;

  /// No description provided for @speakInput.
  ///
  /// In en, this message translates to:
  /// **'Speak'**
  String get speakInput;

  /// No description provided for @voiceAssistance.
  ///
  /// In en, this message translates to:
  /// **'Voice Assistance'**
  String get voiceAssistance;

  /// No description provided for @voiceAssistanceDesc.
  ///
  /// In en, this message translates to:
  /// **'Read instructions and buttons aloud'**
  String get voiceAssistanceDesc;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text Size'**
  String get textSize;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @logoutBtn.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get logoutBtn;

  /// No description provided for @welcomeUser.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get welcomeUser;

  /// No description provided for @roleLabel.
  ///
  /// In en, this message translates to:
  /// **'Your Role'**
  String get roleLabel;

  /// No description provided for @successLogin.
  ///
  /// In en, this message translates to:
  /// **'Signed in successfully'**
  String get successLogin;

  /// No description provided for @successRegister.
  ///
  /// In en, this message translates to:
  /// **'Account created. Please verify your code.'**
  String get successRegister;

  /// No description provided for @successVerify.
  ///
  /// In en, this message translates to:
  /// **'Account verified! You can sign in now.'**
  String get successVerify;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @orgProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Organization Profile'**
  String get orgProfileTitle;

  /// No description provided for @orgDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Organization Details'**
  String get orgDetailsTitle;

  /// No description provided for @orgDocsTitle.
  ///
  /// In en, this message translates to:
  /// **'Verification Documents'**
  String get orgDocsTitle;

  /// No description provided for @orgStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Verification Status'**
  String get orgStatusTitle;

  /// No description provided for @orgNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Organization Name'**
  String get orgNameLabel;

  /// No description provided for @orgTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Organization Type'**
  String get orgTypeLabel;

  /// No description provided for @contactPersonLabel.
  ///
  /// In en, this message translates to:
  /// **'Contact Person'**
  String get contactPersonLabel;

  /// No description provided for @addressLabel.
  ///
  /// In en, this message translates to:
  /// **'Full Address'**
  String get addressLabel;

  /// No description provided for @stateLabel.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get stateLabel;

  /// No description provided for @districtLabel.
  ///
  /// In en, this message translates to:
  /// **'District'**
  String get districtLabel;

  /// No description provided for @pinCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'PIN Code'**
  String get pinCodeLabel;

  /// No description provided for @descriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionLabel;

  /// No description provided for @regNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Registration Number'**
  String get regNumberLabel;

  /// No description provided for @saveBtn.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveBtn;

  /// No description provided for @editBtn.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get editBtn;

  /// No description provided for @uploadDocBtn.
  ///
  /// In en, this message translates to:
  /// **'Upload Document'**
  String get uploadDocBtn;

  /// No description provided for @chooseFileBtn.
  ///
  /// In en, this message translates to:
  /// **'Choose File (PDF/JPG/PNG)'**
  String get chooseFileBtn;

  /// No description provided for @statusNotSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Not Submitted'**
  String get statusNotSubmitted;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending Review'**
  String get statusPending;

  /// No description provided for @statusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get statusApproved;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// No description provided for @adminDashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Admin Dashboard'**
  String get adminDashboardTitle;

  /// No description provided for @totalOrgs.
  ///
  /// In en, this message translates to:
  /// **'Total Organizations'**
  String get totalOrgs;

  /// No description provided for @pendingRequests.
  ///
  /// In en, this message translates to:
  /// **'Pending Requests'**
  String get pendingRequests;

  /// No description provided for @approvedOrgs.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get approvedOrgs;

  /// No description provided for @rejectedOrgs.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get rejectedOrgs;

  /// No description provided for @verificationListTitle.
  ///
  /// In en, this message translates to:
  /// **'Organization Verification'**
  String get verificationListTitle;

  /// No description provided for @verificationHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Verification History'**
  String get verificationHistoryTitle;

  /// No description provided for @reviewOrgTitle.
  ///
  /// In en, this message translates to:
  /// **'Review Organization'**
  String get reviewOrgTitle;

  /// No description provided for @previewDocTitle.
  ///
  /// In en, this message translates to:
  /// **'Document Preview'**
  String get previewDocTitle;

  /// No description provided for @approveBtn.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approveBtn;

  /// No description provided for @rejectBtn.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get rejectBtn;

  /// No description provided for @confirmApproveMsg.
  ///
  /// In en, this message translates to:
  /// **'Approve this organization?'**
  String get confirmApproveMsg;

  /// No description provided for @rejectReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Rejection Reason'**
  String get rejectReasonLabel;

  /// No description provided for @rejectReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a rejection reason'**
  String get rejectReasonRequired;

  /// No description provided for @cancelBtn.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelBtn;

  /// No description provided for @confirmBtn.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirmBtn;

  /// No description provided for @filterStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Filter by Status'**
  String get filterStatusLabel;

  /// No description provided for @filterTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Filter by Type'**
  String get filterTypeLabel;

  /// No description provided for @allFilter.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allFilter;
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
      <String>['en', 'kn', 'ml', 'ta', 'te'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'kn':
      return AppLocalizationsKn();
    case 'ml':
      return AppLocalizationsMl();
    case 'ta':
      return AppLocalizationsTa();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

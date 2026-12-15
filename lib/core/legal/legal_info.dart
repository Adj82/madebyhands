import 'package:madebyhands/core/constants/support_contact.dart';

/// Facts the Terms and Conditions quote. They live here so each one is
/// changed in one place.
///
/// Version 1.0 of the terms leaves three details to fill in before the app is
/// published. While a value is empty, the sentence or line that quotes it is
/// left out of the Terms page rather than showing a blank.

/// Version number shown on the Terms page and saved when a creator agrees.
const termsVersion = '1.0';

/// Date this version took effect, for example `1 January 2027`.
const termsEffectiveDate = '15 December 2026';

/// Postal address for legal notices, for example `12 Example Road, Bhubaneswar, Odisha 751001`.
/// The terms add ", India" after it.
const noticeAddress = 'Patia, Bhubaneswar';

/// Grievance officer details (section 21 of the terms).
const grievanceOfficerName = 'Reshob Roychoudhury';
const grievanceOfficerEmail = 'reshob@madebyhands.shop';

/// Phone number of the grievance officer, for example `+91 98765 43210`.
const grievanceOfficerPhone = '+91 70447 79074';

/// Everything else (support, payments, legal notices) goes to the shared
/// address.
const legalContactEmail = supportEmail;

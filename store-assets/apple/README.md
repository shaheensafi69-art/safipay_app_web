# SafiPay Global App Store assets

Version 1.0.0, build 7.

- iphone-6.9/ contains four 1320 × 2868 JPEG screenshots.
- ipad-13/ contains four 2064 × 2752 JPEG screenshots.
- Images were captured from the Flutter app's actual page widgets on iOS simulators with synthetic data. The local capture runner is mobile_app/tool/store_capture.dart. It is not the production entry point.
- Home, wallet, cards and activity screenshots were accepted in App Store Connect Media Manager for both device families.

## Submission checklist

Apple's Add for Review validation reported contact information, export compliance, content rights, app privacy and a price tier as missing. A $0.00 price schedule has been saved. The build is attached, and the version uses manual release.

Before submission, the account owner needs to supply a reachable review contact (name, phone and email), and a working review login with access to the relevant features. Enter credentials in App Store Connect through an approved secure method. Never put passwords in this repository.

Confirm rights to third-party content and trademarks in the app, including card branding. Confirm the territories where the financial service is permitted to operate, and configure availability accordingly. Mainland China has additional compliance requirements displayed by Apple.

The privacy questionnaire has a draft list of 14 data types and name has been configured as linked to the user for app functionality. The other types need purposes, linkage and tracking answers. Review all data types against actual production backend and third-party processing, then publish the privacy details. The draft includes contact information, financial and verification data, location, user content, identifiers and purchase history. The data types and purposes require review before publication.

The export questionnaire for standard algorithms and France distribution requested documentation. Determine the actual encryption implementation and territories with the responsible compliance owner. Apple explains the requirements at https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/ . Do not select an inaccurate answer to bypass documentation.

After completing the above, add the version for review and submit the review submission. Apple approval is required before manual release to production.

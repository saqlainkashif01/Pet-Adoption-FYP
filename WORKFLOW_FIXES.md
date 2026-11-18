# Reported workflow fixes

Updated 8 November 2026 after manual testing reported email validation, missing back buttons, chat refresh, Pakistan locations and blocked adopter applications.

## What changed

| Area | Fix |
| --- | --- |
| Email | Login, signup and password-reset screens share email validation and show field errors after interaction. Incomplete Gmail addresses, missing local names, spaces, repeated dots and malformed domains are rejected. Backend signup/login/profile updates use matching structural checks. Valid Gmail and other providers remain allowed; syntax validation does not verify mailbox ownership. |
| Back navigation | Added visible Back actions to signup, password reset, health details, identity verification, questionnaire entry, map picker and the Home tabs. Chat Back now returns to its previous screen instead of pushing another Home route. The Home page controller is retained and disposed with its screen. |
| Questionnaire | Replaced requests for the unregistered concrete DialogService with its registered IDialogService. Successful Finish no longer opens a popup that can consume the navigation pop. Busy state is cleared and notified after loading/saving. |
| Applications | Adopters can submit directly from Profile → Meetups and the meetup's verification section, without first entering the payment popup. Submission returns the saved record, displays Pending status and prevents repeated taps. Backend creation and meetup linkage are one transaction, with duplicate submissions serialized per meetup. Errors no longer disappear silently. |
| Rejected applications | Rejected applications can be corrected and resubmitted. Removed the large red overlay that obstructed the form and claimed payment was the only way forward. Resubmission reuses the same application ID and resets review to Pending. |
| Chat | Inbox refreshes every five seconds and has manual refresh, error and empty states. Conversation text/focus controllers belong to the screen lifecycle, send state is visible, and times render locally. Contact-load failures do not reuse the previous contact. |
| Locations | Opening location selection no longer waits for GPS. The picker offers 16 Pakistan cities, including Lahore, Karachi, Islamabad, Rawalpindi, Faisalabad, Multan, Peshawar and Quetta. Users can tap an exact map point and enter a meeting-place description. Both coordinates and the entered place name are saved. Tile failures show a fallback message; city/address selection remains usable. |

## Retest these journeys

1. Open login/signup/reset and enter `@gmail.com`, `name@gmail`, `name@gmail.com extra`, and `a..b@gmail.com`. Expect field errors. `name@gmail.com`, `name+tag@gmail.com` and the demo account addresses pass structural validation.
2. Sign in as adopter, open Profile → Meetups → Submit application, complete profession/reason and submit. Expect Pending status and a saved record linked to that meetup. Repeated taps must not create another application.
3. Reject it as admin. Reopen as adopter, correct the explanation and resubmit. Expect Pending again, with the same application ID. Approve it as admin to test the application-based verification path without a Stripe payment.
4. Use different browser profiles/devices for donor and adopter. Open Messages on one side before sending from the other. Verify the inbox updates, open the conversation and exchange replies. Back should return to the previous screen.
5. As donor, open a meetup's location field. Choose Karachi, enter an exact public meeting place and confirm. Save the meetup and reopen it: the place name must remain, with Karachi coordinates. Repeat with Islamabad/Lahore and with GPS denied.
6. Complete the four-step questionnaire and press Finish. Return to the previous/home screen and verify saved answers when reopening.
7. Check Back on every changed form and on Favourites/Search/Messages/Profile tabs. Test gallery/location permissions on Android as well as Chrome.

Run from the root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```

For Android:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-local.ps1
```

The updated APK is `frontend/build/app/outputs/flutter-apk/app-debug.apk`. Stop an old Flutter session and start it again, or reinstall the new APK; a previously installed APK does not update merely because source files changed. An old shared/static preview also requires rebuilding before it reflects these changes.

## Verification and limits

- 17 Flutter tests passed, including questionnaire navigation and editing/resubmitting a rejected application.
- 13 backend unit/routing tests and the real-MySQL integration workflow passed. Integration checks automatic application linkage, duplicate prevention and rejected-to-Pending resubmission.
- Flutter analysis reports zero errors; existing warnings/style findings remain. Web release and Android debug builds succeeded.
- Browser checks confirmed malformed Gmail rejection, direct application submission, rejected-application resubmission, questionnaire Finish, Profile Back, two-account chat, Pakistan city selection and saved meeting-place coordinates/address. No JavaScript exceptions were captured in the successful checks.
- A Karachi selection persisted as latitude `24.8607000`, longitude `67.0011000` with the entered place name. The resubmitted application remained one database record with its meetup link intact.

Key evidence: `artifacts/workflow-final-browser.txt`, `workflow-application-saved.txt`, `workflow-chat-two.txt`, `workflow-map-saved.txt`, `workflow-final-flutter.txt`, `workflow-fixes-integration.txt`, and screenshots `workflow-resubmission-fixed.png`, `workflow-email-validation.png`, `workflow-karachi-selected.png`.

Regression checks include the actual questionnaire Finish navigation, rejected-application form editing and resubmission, backend atomic application linkage and duplicate prevention, malformed email cases, and the existing database/adoption tests. Browser evidence is in `artifacts/workflow-*.txt` and screenshots.

These changes do not provide Firebase account ownership/email delivery, Stripe keys, automatic adoption finalisation, or a complete certification of every app module. Real provider delivery and Android permission interactions still need their respective configured accounts/devices. Pakistan city centres are starting points, not exact meeting locations or an address-search geocoder.

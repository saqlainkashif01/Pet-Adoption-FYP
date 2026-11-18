# Pet Adoption App: manual workflow and test checklist

This checklist describes the current local app, including breed suggestions and lifestyle matching. It is a test plan, not a claim that every case already passed. Record Pass, Fail, or Blocked for each check; use Blocked for missing Firebase/Stripe configuration or unavailable devices.

## Preparation

From the project root, run Chrome:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```

If port 8080 is occupied, add `-Port 8081`. Keep the terminal running. For Android:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-local.ps1
```

The frontend normally opens at http://localhost:8080. API health is http://localhost:3000/api/healthz; expect `database: connected`. The API URL itself is not the app UI.

| Role | Email | Password |
| --- | --- | --- |
| Adopter | demo.adopter@example.com | PetAdopt@123 |
| Donor | demo.donor@example.com | PetAdopt@123 |
| Admin | demo.admin@example.com | PetAdopt@123 |

Use three separate browser profiles or devices for these roles. Also create disposable extra adopter/donor accounts for ownership and deactivation tests; do not disable the only admin. New signup and reset-email delivery require functioning Firebase configuration. Use dummy identity documents and fictional pet data.

Prepare a supported dog photo, supported cat photo, supported bird-species photo, unfamiliar breed photo, multi-pet photo, non-animal photo, invalid file, oversized image, and dummy verification images. Filenames such as `TEST-DOG-A`, `TEST-CAT-A`, `TEST-BIRD-A` make test records easy to find. Model labels and limits are documented in PET_DISCOVERY.md and backend/models/.

## Main journey

Donor signup/login → create pet and health/care profile → admin approves AND publishes → adopter completes questionnaire → browse recommendations/search → favourite → contact donor → exchange messages → create meetup → application/payment branch when required → identity/secure evidence → admin review → each participant confirms → verify final listing status separately.

## A. Accounts and sessions

- [ ] A01 Correct demo credentials open the corresponding adopter, donor or admin home screen.
- [ ] A02 Incorrect password produces a useful error without signing in.
- [ ] A03 Empty fields and malformed email are rejected.
- [ ] A04 New Adopter signup routes to the questionnaire; new Donor signup routes home.
- [ ] A05 Duplicate signup email is handled without producing duplicate SQL users.
- [ ] A06 Invalid password inputs fail clearly; offered special characters work consistently.
- [ ] A07 Refresh/relaunch retains a valid session and the correct role.
- [ ] A08 Logout clears the local signed-in state; relaunch does not reopen a private screen as that user.
- [ ] A09 Switch between two accounts and verify no previous user's private profile, favourites or conversations remain.
- [ ] A10 Request a password-reset email using a test Firebase account. Follow the link and try the changed password. Mark real delivery Blocked if the provider is not configured; a success message alone does not prove delivery.

## B. Donor pet creation and validation

Open the donor home action **Donate Now !**.

- [ ] B01 Create TEST-DOG-A with name, type, breed, age, gender, description and photo.
- [ ] B02 Verify empty required fields and invalid ages do not silently create bad records. Record any validation gap.
- [ ] B03 Change animal type and verify a breed from the old type cannot be saved for the new type.
- [ ] B04 Cancel the gallery picker; the app remains usable and preserves the draft.
- [ ] B05 Change/remove the image and verify the preview updates. Removing an image must not log the donor out.
- [ ] B06 Save health details in the next step: vaccination, disease and disability as applicable. Reopen and check persistence.
- [ ] B07 Confirm a new donor listing starts Pending and unpublished; adopters cannot browse or receive it as a recommendation.
- [ ] B08 Repeat creation for a cat and bird. Bird listings must not fail because of a dog/cat-only database restriction.
- [ ] B09 Open a second new listing; fields, photo and prediction receipt must not leak from the preceding draft.

## C. Breed suggestions

In Add Pet, use **Choose photo & check breed**. Adopters can use **Check breed from a photo** in pet details.

- [ ] C01 Upload one clear supported dog photo. Results show candidate labels and model scores, or an honest uncertain result.
- [ ] C02 Select a candidate as donor; animal and breed fields fill with that selection.
- [ ] C03 Manually choose a different breed afterward. The donor-stated breed remains editable; the AI result is separate information.
- [ ] C04 Repeat with a supported cat breed and a supported bird species. Bird varieties/ancestry are not promised.
- [ ] C05 Save a selected prediction and reopen the listing. Photo analysis and donor-stated breed remain separately labelled.
- [ ] C06 Replace the saved photo with a different image. Its old prediction must disappear if the image hash differs.
- [ ] C07 Try unfamiliar breeds, mixed pets, poor lighting, multiple animals and non-animal images. Record wrong suggestions even if their scores are high; uncertain detection is imperfect.
- [ ] C08 Cancel upload, upload invalid content, and upload an image over the 8 MB limit. Expect cancellation or a useful validation error, not a crash.
- [ ] C09 Try rapidly repeated recognition requests. A busy/rate-limit response should be recoverable.
- [ ] C10 With the backend unavailable, manual animal/breed selection should remain possible; recognition must not fabricate a result.

For accuracy evaluation, use independently labelled images and a fixed test set. Record true label, model version, first prediction, top-three candidates, score, uncertainty status and correctness. Report first-choice accuracy, top-three accuracy, per-class results and uncertainty rate separately. Do not calculate accuracy by averaging displayed model scores. Provider benchmark accuracy is not the app's measured accuracy.

## D. Care profiles

- [ ] D01 Expand **Care & lifestyle details** while creating a listing.
- [ ] D02 Fill size, energy, grooming, noise, cost, experience, apartment suitability, children/cat/dog compatibility, exercise and comfortable hours alone.
- [ ] D03 Leave genuinely unknown traits Unknown. Reopening must preserve the distinction between Unknown and No.
- [ ] D04 Open an existing owned listing and edit care details through its **Care & lifestyle** section.
- [ ] D05 Verify the changes persist. A donor edit returns the listing to Pending; have the admin review again before testing public recommendations.
- [ ] D06 An unrelated adopter/donor must not be able to edit these fields.

## E. Admin moderation and publication

Admin Dashboard → **Pets Config**.

- [ ] E01 Find pending test listings using search/approval/live filters.
- [ ] E02 Approve TEST-DOG-A and turn its live/publication setting on; save and reopen.
- [ ] E03 Verify it appears for adopters only after approval and live publication.
- [ ] E04 Reject TEST-CAT-A with a reason. It remains hidden from adopters; donor can review/correct it.
- [ ] E05 Edit and resubmit the rejected listing, then approve/publish it as admin.
- [ ] E06 Unpublish an approved listing; it disappears from browse, recommendations and favourite visibility. Refresh relevant screens before judging results.
- [ ] E07 Test ownership checks with a disposable second donor. Admin actions must not be available through ordinary donor/adopter accounts.

## F. Questionnaire

Adopter home → **Complete your questionnaire** / **Edit lifestyle preferences**.

- [ ] F01 Complete all four steps: Lifestyle, Household, Pet Preferences, Experience & Budget.
- [ ] F02 Missing required lifestyle/experience answers block submission with a clear message.
- [ ] F03 Next/Back preserves answers.
- [ ] F04 Dog, Cat, Bird and Any choices work. Walking-time questions apply to Dog/Any rather than Cat/Bird.
- [ ] F05 Finish saves answers and returns to the appropriate home/previous screen.
- [ ] F06 Reopen to edit; previously saved answers are prefilled.
- [ ] F07 An incomplete extra adopter cannot create a meetup or application. Test the donor trying to create a meetup for that same incomplete adopter too.

## G. Lifestyle recommendations

Use approved, live, available listings with deliberately different care profiles. Keep other answers constant when testing one criterion.

- [ ] G01 A new incomplete adopter sees the questionnaire prompt.
- [ ] G02 A completed adopter sees scores, care-information coverage, reasons, cautions and pet-detail links.
- [ ] G03 Dog-only preferences exclude cat/bird suggestions. Repeat for Cat and Bird, then Any.
- [ ] G04 A calm/sedentary profile ranks a matching calm pet ahead of an otherwise similar high-energy pet. Change preferences and refresh.
- [ ] G05 Increase walking availability and verify exercise-matching reasons change for suitable dogs.
- [ ] G06 With children at home, a pet explicitly marked unsuitable for children is excluded.
- [ ] G07 Repeat with existing cats/dogs and explicit incompatibility.
- [ ] G08 Unknown compatibility is identified as unknown rather than described as confirmed safe.
- [ ] G09 A listing with missing care details has reduced coverage and cannot earn points for unknown fields.
- [ ] G10 Allergy answers produce a caution, not a claim that a breed is allergy-safe.
- [ ] G11 Pending, rejected, unpublished and adopted listings do not appear in recommendations.
- [ ] G12 No matching pets produces a clear empty state; ordinary browsing remains available.

Scores represent the configured matching criteria, not a probability of liking a pet or successful adoption. This module does not predict a validated personality type.

## H. Browse, search and favourites

- [ ] H01 Browse animal categories and open each species' detail screen.
- [ ] H02 Search by pet name and use the Search page's animal/breed controls.
- [ ] H03 Clear search and filters; original results return.
- [ ] H04 A search with no results shows a useful empty state.
- [ ] H05 Detail fields, image, breed, owner information and care details belong to the selected pet.
- [ ] H06 Favourite a pet, open Favourites, restart and confirm persistence; remove it and confirm removal.
- [ ] H07 A private/unpublished listing does not remain publicly exposed through favourites.
- [ ] H08 A second adopter has independent favourites.

The current "NearBy" display does not itself prove a distance-based recommendation or filtering implementation. Test actual map/location behavior separately.

## I. Chat

Adopter pet details → **Adopt Now** / contact action → donor conversation.

- [ ] I01 The conversation uses the listing's correct donor.
- [ ] I02 Send a message from each role in separate sessions. Messages should update while the conversation is open; REST polling is approximately five seconds.
- [ ] I03 Close and reopen/restart; history persists.
- [ ] I04 Empty messages are rejected or ignored.
- [ ] I05 Stop the API during send; the message must not falsely appear delivered and the draft should remain recoverable.
- [ ] I06 An unrelated user cannot read the conversation or edit/delete another sender's message.
- [ ] I07 Opening another conversation does not show the previous conversation's messages/meetup state.

## J. Meetups and maps

Use the conversation's meetup action, or a meetup entry in the profile.

- [ ] J01 Create a meetup for the correct pet, donor and adopter; supply time and location.
- [ ] J02 Allow location permission and choose a map point. Save, reopen and verify coordinates and location/time.
- [ ] J03 Deny location permission. Manual map selection should remain available; Chrome may display coordinates instead of a resolved place name.
- [ ] J04 Donor and adopter confirm separately; one participant cannot accept on the other's behalf.
- [ ] J05 Reschedule an accepted meetup; both previous acceptances reset.
- [ ] J06 Invalid/missing location, invalid time or out-of-range coordinates fail clearly.
- [ ] J07 A pet that is no longer available cannot receive a new meetup.
- [ ] J08 An unrelated user cannot read/update/delete the meetup.
- [ ] J09 Create a second meetup and verify its application/payment/verification state is separate from the first.

## K. Application and verification-request branch

When the meetup verification-request state is Applied, the adopter's verification controls are locked until this meetup has an approved application or its relevant payment record. Test the two branches independently; the UI should not require both solely to satisfy this gate.

- [ ] K01 Submit an application with profession/reason for the selected meetup.
- [ ] K02 Admin → Application Config → Application: review and reject it, then test correction/resubmission.
- [ ] K03 An edited application returns to Pending review.
- [ ] K04 Approve it as admin; refresh the adopter's selected meetup and verify the appropriate controls unlock.
- [ ] K05 A pending/rejected application must not unlock the gate.
- [ ] K06 An approved application for another meetup must not unlock this meetup.
- [ ] K07 Applicant, relevant donor and admin access remain scoped; unrelated adopters cannot read applications.

## L. Identity/address and secure-meetup evidence

Use profile verification or the selected meetup's verification action. Use fictional documents only.

- [ ] L01 Save identity/address information and upload the required dummy images; reopen to verify persistence.
- [ ] L02 Cancel a picker or fail an upload; the app must not report a successful completed submission.
- [ ] L03 Standalone verification does not try to link to an empty meetup ID.
- [ ] L04 Submit secure-meetup details and proof/ID images for the correct meetup.
- [ ] L05 Admin → Meetup Config → Secure Meetup: review Pending evidence and test Valid/Invalid decisions and correction/resubmission.
- [ ] L06 Changed evidence returns to Pending review.
- [ ] L07 Check Admin → Meetup Verification links the correct adopter, application, payment and verification records.
- [ ] L08 Unrelated users cannot open private verification records; raw document links without a valid signature are denied. Signed document links expire after approximately 15 minutes; refresh the authorised screen to obtain a fresh link.

## M. Payments: conditional external test

Use Stripe TEST credentials and Android for the current payment-sheet journey. Chrome should show its platform limitation. Without configured matching keys, mark successful provider payment Blocked; the app should explain unavailability. Never substitute a manually set Paid flag for a payment test.

- [ ] M01 No keys: clear unavailable message, no paid record.
- [ ] M02 Chrome: clear platform message.
- [ ] M03 Android with matching test credentials: success using provider-documented test payment details.
- [ ] M04 Cancelled/failed payment leaves the meetup unpaid.
- [ ] M05 Invalid amounts are rejected; displayed amount and stored confirmed amount agree.
- [ ] M06 Repeated confirmation does not create duplicate payments.
- [ ] M07 Payment belongs only to the selected meetup and does not unlock another meetup.

The existing integration tests simulate provider responses; they do not prove a real Stripe transaction occurred.

## N. Profile and admin maintenance

- [ ] N01 Edit name, phone, location and profile image; save/reopen/restart and check persistence.
- [ ] N02 My pets, favourites, meetups and linked records belong to the current user.
- [ ] N03 User Config → Config User / Config Adopter / Config Donor: search and edit disposable accounts.
- [ ] N04 Disable a disposable account; access is denied. Re-enable and verify login.
- [ ] N05 Account deletion with dependent pet/meetup/payment history is blocked rather than silently destroying history.
- [ ] N06 HealthInfo Config: review health information; unrelated donors cannot change another donor's pet health.
- [ ] N07 General Config: add/edit disposable Animal Type, Breed, Vaccination, Disease and Disability records. Check the breed's parent species and dependent form choices.
- [ ] N08 Ordinary users cannot perform admin reference-data writes, even if a form exposes an add control. A server rejection is the expected permission boundary.
- [ ] N09 Delete unused test reference records only; confirm any in-use deletion error is useful and existing listings remain intact.

## O. Adoption lifecycle and final regression

- [ ] O01 After meetup acceptance and valid review, reopen every linked record and verify participants, pet and statuses agree.
- [ ] O02 Check the pet's actual listing status separately. Do not assume acceptance/review automatically sets Adopted: the current secure-review route does not implement an automatic adoption-finalisation transaction. Record a missing/unclear finalisation control as a lifecycle gap.
- [ ] O03 When a listing is explicitly marked adopted through a supported status-management path, it must leave recommendations and reject new meetup requests. Merely hiding a listing is not proof an adoption was recorded.
- [ ] O04 Test API unavailable/recovered, interrupted upload, back navigation, repeated taps, empty lists and app restart during an incomplete journey.
- [ ] O05 Repeat the main journey on Android with gallery and location permissions allowed/denied. Browser success does not certify Android permissions.

Push notifications and biometric sign-in are not implemented end-to-end modules in this codebase. Chat is REST polling, not an established Socket.IO/Firestore chat workflow. Firebase delivery, real Stripe testing, iOS/desktop and a complete physical-device journey require separate validation.

## Automated regression and reporting

From the project root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/verify-local.ps1
```

It runs local backend, MySQL integration and Flutter checks; it is not a substitute for provider delivery, physical-device tests or model accuracy evaluation.

Record failures using:

| Case | Platform/build | Role | Steps and test data | Expected | Actual | Pass/Fail/Blocked | Screenshot/log |
| --- | --- | --- | --- | --- | --- | --- | --- |
| G06 | Chrome / current | Adopter | Children at home; pet children=no | Pet excluded | | | |

Use the same test pet/meetup IDs across role changes. Clean up disposable test data only after recording evidence; do not reset the whole database to repeat a case.

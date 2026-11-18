# Listing visibility and photo fixes — 9 November 2026

Approving a pending pet in the admin form now selects Published automatically.
Saving that change makes the pet visible to adopters. The backend also publishes
approval transitions when visibility is omitted. An explicit visibility setting
is respected, so an administrator can still hide an approved listing.

The donor's original Alexa listing (pet 46) was approved but unpublished. It was
published without changing its owner, photo, care profile, or other details.
The running API was checked with an adopter identity: Alexa was returned and
her uploaded photo returned HTTP 200 with image/png content.

The Flutter publication flag now reads boolean, numeric, and string forms of
is_live correctly. An available adoption status alone does not imply publication.
Home and search show approved, published, available pets; donor Profile retains
the owner's pending and hidden listings. Adopt Now refreshes the list, and home
has refresh controls. Admin listing data refreshes after editing.

Photo widgets now use the same Flutter Image.network decoding path across home,
search, favourites, profile, details, and existing administration/verification
forms. Flutter provides in-memory image caching. Uploaded media remains served
by the backend, including its existing access controls for private documents.

Home now uses a content-sized banner and responsive, wrapping cards. Narrow
headings and controls wrap instead of forcing fixed-height or fixed-width rows.
Missing listings show an empty state rather than an unexplained blank area.

Validation:

- 18 backend unit/API tests passed.
- Real-MySQL publication/image integration test passed: pending is hidden,
  approval publishes, explicit unpublishing hides, owner access remains, uploaded
  photo is valid and served with the browser CORS header. Fixtures were removed.
- Five Chrome tests passed: publication flag parsing, home layouts at 320, 390,
  and 632 pixels with 130% text, and decoding the real uploaded Alexa photo.
- Dart analysis found no compilation errors; existing unrelated lint findings remain.

The Windows Flutter browser-test server did not serve its local CanvasKit files
correctly. Browser tests used a local test-only CDP resource fulfillment helper
in .tools and a self-contained layout asset bundle. Product image decoding used
the real backend URL. No browser security settings or production SDK files were changed.

To load these frontend changes, stop the current Flutter run and launch again:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```

These checks cover the reported listing, publication, photo, and layout failures;
they do not certify external payment/email providers or every device workflow.

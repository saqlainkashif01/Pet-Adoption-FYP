# Favourites and adopter access fixes — 9 November 2026

- DELETE requests with no payload now send an empty body, instead of the JSON
  primitive `null`, which Express's strict JSON parser rejected.
- Removing a favourite updates the shared saved list on API success and shows
  an error when deletion fails. Failed removal preserves the saved record.
  Requests are guarded per pet to prevent duplicate concurrent mutations.
- The detail heart updates from the shared saved state; its action is disabled
  while a change is in flight. Favourite cards disappear after successful removal.
- Adopter Profile saved-pet links open the read-only detail view. Donor links
  open the editor only for listings owned by that donor. The editor also checks
  access itself, and the backend restricts listing mutations to owners with the
  Donor role or administrators.
- Listing APIs include `owner_name`, displayed in available Home/Search cards
  and in the pet's owner details. Existing Alexa resolves to owner name `Donor`.
- Loading is dismissed before showing a failed pet-update dialog. Donors see
  “Save pet details”; approval/visibility controls remain administrator actions.

Validation: four Chrome regression tests passed for visible favourite removal,
detail-heart toggling and failed-removal retention, adopter read-only navigation,
and editor permission/loading guards. The real-MySQL integration test passed
for user-isolated favourite deletion, duplicate-save handling, owner-name output,
and rejection of adopter edit/delete/image-upload attempts. Test fixtures were
removed. The existing 18 backend tests also passed.

The backend has been restarted. Restart the Flutter run to load the client changes.

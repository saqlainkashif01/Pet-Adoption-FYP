# Adopter photo downloads

Desktop users can select the download icon on an available pet in Home or Search,
in an expanded lifestyle recommendation, or on the pet details screen. The button
is shown for adopter-facing, approved, published, available pets with photos.

The original uploaded bytes are downloaded, rather than a screenshot or resized
thumbnail. Filenames use a sanitized pet name, ID and image extension, such as
`alexa-46.png`. Fetch errors and unsupported responses display a message. The
button disables itself while fetching, and clicking it does not open the card.

In browsers the photo is fetched and saved through a Blob download. Chrome uses
the browser's Downloads location, or its configured Save As prompt. A webpage
cannot silently choose the user's Desktop folder. To select Desktop, enable
Chrome's “Ask where to save each file before downloading” setting.

Windows/macOS/Linux app builds use the system Downloads directory and choose a
new filename if the original already exists. Mobile photo saving is not enabled
by this desktop-specific module.

Verification on 9 November 2026: Chrome downloaded the existing Alexa image into
the isolated browser test-download directory. The downloaded PNG was 429,913
bytes and its SHA-256 matched the original backend upload exactly. Desktop native
saving has been statically checked but has not been tested on a physical native
desktop app. Browser regression tests cover the button's visibility, click
behaviour and downloaded photo alongside listing layout and decoding checks.

The automated test copy is `artifacts/pet-photo-download-check/alexa-46.png`.
Restart the Flutter app to load this feature.

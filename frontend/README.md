# Pet Adoption Flutter client

Use the [root README](../README.md) for the complete Windows Chrome setup.
Install Flutter 3.47.9 into .tools/flutter and configure MySQL, the Node API and
Firebase, then run from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```

The helper resolves dependencies, starts the API at http://localhost:3000 and
opens Flutter at http://localhost:8080. It supplies the API address using
--dart-define=API_BASE_URL=http://localhost:3000.

The client supports adopter, donor and admin workflows, including listings,
favourites, photo downloads, chat, questionnaires, meetups/applications,
identity verification and manual payment requests. Breed inference runs on the
Node backend with the included ONNX models. Python is unnecessary.

For independent Firebase ownership, update lib/firebase_options.dart and the
matching backend Firebase web API key as described in the root guide.
Android/iOS need their own platform toolchains/configuration; Chrome on Windows
is the quickest documented setup path.

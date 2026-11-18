# Breed suggestions and lifestyle matching

The app now includes photo-based breed suggestions and questionnaire-based recommendations. Neither feature requires retraining or a paid inference API. Images are sent to your own Express backend, processed locally in memory, and are not sent to an external model provider. Listing images are still uploaded separately through the existing listing flow.

## Use the features

- Donor: open Add Pet, choose **Choose photo & check breed**, then select a suggestion or choose the animal/breed manually. Expand **Care & lifestyle details** and describe the individual pet. Save the listing and complete the existing admin approval workflow.
- Existing listings: open the pet details and use **Edit care details** as the owner or admin. Donor edits return the listing to Pending review.
- Adopter: the home page contains **Recommended for your lifestyle**. Complete or edit the questionnaire there, expand suggestions to see matching reasons and unknown details, and open a pet to view its care profile. The pet details also allow adopters to check their own photo independently.
- Questionnaire completion is checked by the backend before a new meetup or adoption application, including when a donor submits a meetup for an adopter. Browse and favourite flows remain available.
- Signup sends adopters to the questionnaire and donors to their home screen. Finishing the initial questionnaire opens the home screen.

## Local setup

The model files are already downloaded in `backend/models/` on this machine. The database migration was applied without deleting existing records. Restart an already-running backend after updating code.

For a fresh checkout, from `backend/`:

```powershell
npm.cmd install
npm.cmd run models:download
npm.cmd run db:setup
npm.cmd run db:seed
```

Then use the existing root helper:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```

`models:download` pins Hugging Face revisions, checks LFS SHA-256 checksums, and records hashes in `backend/models/manifest.json`. ONNX Runtime Node and Sharp execute CPU inference directly in Express. No Python service, account, or API key is needed. Chrome and Android use the same authenticated endpoint; Android runtime interaction still needs device verification.

## Recognition models and limits

- Cat/dog: the user's fine-tuned **EfficientNetB3**, supplied in `model training files/pet_recognition_final.keras`, is now exported as `backend/models/pet_recognition_model.onnx`. Input is 300?300 RGB float32 in the raw 0?255 range, TensorFlow-style bilinear resizing, and no external normalization. The model's embedded preprocessing and existing softmax remain intact. Its 37 labels use the exact supplied training order from `pet_recognition_model.json`. The reported 93.02% test accuracy is supplied by the user; it is not an app-wide measurement. Conversion parity and a 74-photo smoke check are recorded in CUSTOM_MODEL_IMPORT.md.
- Broad animal gate and limited bird species: [ImageNet MobileNetV2 ONNX](https://huggingface.co/Heliosoph/mobilenetv2-onnx), revision `c0ec47a7c78d4a60f37c2cd8c65d6bd5e5e6289c`. Resize shortest side to 256, centre crop to 224, RGB /255 and ImageNet normalisation. Only ImageNet bird labels are available; many pet birds and colour varieties are unsupported.
- Scores use softmax over the model's full class set, never a renormalised pet-only shortlist. Scores are uncalibrated model outputs, not verified probabilities or ancestry evidence. Multi-pet photos and unsupported animals can be wrong even at high scores.
- Candidate selections fill existing catalogue fields only after donor confirmation. The API stores a signed, user-bound recognition receipt separately from the donor-stated breed. Changing a listing photo clears predictions when its SHA-256 no longer matches the analysed image.
- Missing models return a clear unavailable message and allow manual selection. Recognition accepts JPEG, PNG and WebP up to 8 MB / 25 million pixels, limits request rate and runs one request at a time.

Provenance: the custom model and deployment metadata were supplied by the user. The source Keras and exported ONNX hashes are recorded in the manifest/export report. The earlier Oxford EfficientNet-B0 + U-Net classifier is archived under `backend/models/legacy/` and is no longer loaded or downloaded. The MobileNet bird/gating model retains its Apache-2.0 licence (`backend/models/LICENSE.md`).


## Matching algorithm

`backend/api/recommendation/matching.js` implements `lifestyle-v1`, not a trained personality model. It uses explicit size, energy, grooming, cost, noise, experience, company, exercise, apartment, children, cat and dog compatibility fields. It never infers individual temperament, allergy suitability or care requirements from breed.

Only approved, live, available listings are ranked. A selected species is respected; explicit child/cat/dog household conflicts are excluded. Unknown care fields earn no points and reduce coverage. Remaining criteria use documented weights in code; the UI shows matching points, information coverage, reasons and cautions. A score is not a probability of successful adoption. Allergies always produce a caution rather than a safety claim.

Existing real listings retain unknown care information until their donors supply it. Only fictional demo listings receive demo care profiles. New schema columns are nullable JSON (`pets.care_profile`, `pets.recognition`), and questionnaire species now include `bird`. Walking time uses SMALLINT to support the API's existing 0–600 minute range.

## Verification

Verified locally on 8 November 2026:

- 12 backend unit/routing tests passed.
- The real-MySQL integration workflow passed, including actual model inference and questionnaire enforcement.
- All 12 Flutter tests passed. Analysis reports zero errors and 108 remaining warnings/info, including style findings.
- Chrome release build and Android debug APK build succeeded. The updated APK is `frontend/build/app/outputs/flutter-apk/app-debug.apk`.
- In isolated Chrome sessions, verified lifestyle suggestions, the questionnaire's Bird option, adopter photo analysis, and donor confirmation filling Dog / Samoyed. No JavaScript exceptions were observed in those checks.
- Android device runtime interactions and model accuracy across a representative dataset have not been verified.

Final logs are in `artifacts/discovery-unit-tests.txt`, `discovery-integration-tests.txt`, `discovery-flutter-tests.txt`, `discovery-analyze.txt`, `discovery-web-build.txt`, `discovery-android-final.txt`, `discovery-browser-final.txt` and `discovery-donor-confirmed.txt`. Screenshots include `discovery-pet-details.png`, `discovery-recognition.png`, and `discovery-donor-confirmed.png`.

```powershell
cd backend
npm.cmd test
npm.cmd run test:integration
```

Integration uses only `pet_adoption_local`, creates temporary records, and cleans them up. It exercises real recognition, prediction/image association, care validation, owner permissions, recommendation filtering, bird answers and questionnaire enforcement along with existing adoption workflows.

Use the existing mapped `P:/frontend` workflow for Flutter analysis, tests and builds; the real folder's apostrophe causes SDK/native-tool path failures. Smoke-test photographs are not an accuracy benchmark. Before relying on breed predictions, evaluate representative local photos, supported breeds, unfamiliar breeds, mixed pets and non-animal images.

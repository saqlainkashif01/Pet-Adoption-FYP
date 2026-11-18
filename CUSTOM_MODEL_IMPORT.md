# Custom EfficientNetB3 model: integrated and active

Updated 8 November 2026. The user's fine-tuned EfficientNetB3 now replaces the earlier EfficientNet-B0 + U-Net dog/cat classifier.

## Active files

| File | Purpose |
| --- | --- |
| `model training files/pet_recognition_final.keras` | Original user-provided checkpoint, preserved unchanged |
| `backend/models/pet_recognition_model.keras` | Byte-identical deployment copy of that checkpoint |
| `backend/models/pet_recognition_model.onnx` | Verified export used by the Node.js backend |
| `backend/models/pet_recognition_model.json` | Active configuration, checksums, preprocessing and exact ordered breed/species labels |
| `backend/models/pet_recognition_model.class_names.json` | User-provided 37 output labels, without re-sorting |
| `backend/models/pet_recognition_model.export.json` | Export provenance and reported training metric |
| `backend/models/pet_recognition_model.parity-report.json` | Keras versus ONNX runtime comparison |

The source Keras SHA-256 is `48657cdd607b2e532defef53c045412f47ee17973491f5eae205302b15869a1d`.
The model version returned by the API is `custom-pet-recognition-48657cdd607b`.

There are two active recognition models: this EfficientNetB3 for dog/cat breeds, and the existing MobileNetV2 for broad animal gating/limited bird species. The lifestyle recommendation module remains a matching algorithm.

The earlier `pets_unet.onnx` and its reference code are archived under `backend/models/legacy/` and are no longer loaded or downloaded. A backup of the earlier, different 224px MobileNet Keras checkpoint remains at `backend/models/legacy-pet-recognition-mobilenetv2.keras`; it is not active. Do not confuse it with the user's final EfficientNetB3 checkpoint.

## Preprocessing and output

- Input: float32 RGB `[1, 300, 300, 3]`, raw pixel range 0-255.
- Resize: TensorFlow-style bilinear, half-pixel centres, antialias=False.
- No external normalization. The model's embedded EfficientNet preprocessing is retained.
- No second softmax. The model already returns 37 softmax probabilities.
- Exact class order comes from the supplied `model training files/class_names.json` and `class_indices.json`. Cat and dog labels are interleaved; the previous model's label order is not reused.
- The broad animal gate still checks supported animal categories. Unclear photos remain uncertain, and donors can confirm or correct the breed.
- User-reported test accuracy: 93.02%. This is not a measured app-wide accuracy guarantee.

The converter freezes the model's exact captured preprocessing constants when the converter exposes them as extra graph inputs. No training, weight updates or quantization were performed.

## Verification

- Converted model versus Keras, three deterministic float tensors: same highest-scoring class in all cases; maximum absolute probability difference below 9e-8.
- Full image preprocessing plus exported inference versus the supplied Keras/PIL/TensorFlow preprocessing, eight real PNG photos: same highest-scoring class in all cases; maximum absolute difference below 1.7e-6.
- Small balanced smoke check: 74 labelled photos (two per breed) from the nearby test archive, 68 first-choice predictions correct: 91.89%. Six mistakes are recorded in `artifacts/efficientnetb3-smoke-evaluation.json`. This small check is not the full training test set or a reproduction of the reported 93.02% metric. It evaluates the breed model directly, not the app's separate animal gate/uncertainty rules.
- Samoyed app sample: Samoyed first, model score about 90.08%. This score is not an accuracy percentage.
- All 17 backend tests and the real-MySQL integration workflow passed using the custom model. Integration asserts the deployed model version and exercises photo analysis, donor prediction receipts, image association, listing creation and existing adoption workflows.
- The normal local API was restarted to load the replacement. No frontend/API contract changed, so Chrome and Android use it through the existing recognition endpoint.

Evidence: `artifacts/efficientnetb3-conversion.txt`, `efficientnetb3-parity.txt`, `efficientnetb3-image-parity.json`, `efficientnetb3-smoke-evaluation.json`, `efficientnetb3-backend-tests.txt`, and `efficientnetb3-integration-tests.txt`.

## Optional regeneration

Stop the backend before overwriting active model files. From the project root:

```powershell
Copy-Item -LiteralPath 'model training files/pet_recognition_final.keras' -Destination backend/models/pet_recognition_model.keras
& ./.tools/model-conversion/Scripts/python.exe backend/scripts/convert-pet-recognition.py --source backend/models/pet_recognition_model.keras --output backend/models/pet_recognition_model.onnx --reported-test-accuracy 0.9302
node backend/scripts/check-custom-model-export.js
node backend/scripts/activate-custom-model.js --labels backend/models/pet_recognition_model.class_names.json --resize=bilinear_half_pixel
```

Restart the backend only after all checks succeed. The converter defaults to EfficientNetB3 / 300px / 37 outputs and rejects the older MobileNet checkpoint. `models:download` retrieves the public bird/gating model and preserves custom model manifest entries; it does not replace the private fine-tuned model with the former public classifier.

Conversion dependencies are listed in `backend/scripts/requirements-model-conversion.txt`; Python 3.11/3.12 is recommended for supported reproduction. The existing local conversion-only environment uses Python 3.10 with Keras 3.13.2's Python-version restriction overridden; import, conversion and numerical comparisons were tested. Production inference runs in Node/ONNX and does not depend on that Python environment.

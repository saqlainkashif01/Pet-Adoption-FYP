# Pet Adoption API

Use the [root README](../README.md) for the complete Windows clone, MySQL,
Firebase, administrator and startup instructions.

Stack: Node.js 24.x, Express, MySQL 8.0, JWT, Multer, Sharp and ONNX Runtime.
Media is stored in uploads/. Firebase supports linked account authentication.
No PostgreSQL or Supabase setup is required.

After configuring the database and backend/.env, run from backend/:

```powershell
npm.cmd ci
npm.cmd run db:setup
npm.cmd start
```

Health check: http://localhost:3000/api/healthz. Tests: `npm.cmd test`.
The models/ directory includes EfficientNetB3 for 37 dog/cat breeds and
MobileNetV2 for the animal gate/bird suggestions. Lifestyle matching uses rules.
Payment requests support external bank/wallet transfers, receipt upload and
admin review; the API does not move funds itself.

Alternatively, run this helper from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-local.ps1 -BackendOnly
```

Use DB_SERVER_MODE=existing for the existing MySQL service. Do not run the
legacy demo seeder against pet_adoption.

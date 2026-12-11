const router = require('express').Router();
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const db = require('../../config/database').promise();
const { checkToken } = require('../auth/token_validation');
const { addPetValidation } = require('../../validation/pet/pet.validation');
const upload = require('../middleware/upload');
const { success, failure, isAdmin } = require('../common/response');
const pets = require('./pet.store');
const { resolvePetAgeInput } = require('./pet.age');
router.use(checkToken);

function cleanupUploadedFile(req) {
  if (req.file?.path && fs.existsSync(req.file.path)) {
    fs.unlink(req.file.path, () => {});
  }
}

function maybeUploadImage(req, res, next) {
  if (req.is('multipart/form-data')) {
    return upload.single('image')(req, res, (err) => {
      if (err) return next(err);
      res.once('finish', () => {
        if (res.statusCode >= 400) cleanupUploadedFile(req);
      });
      next();
    });
  }
  return next();
}

function parseMultipartFields(req, res, next) {
  if (req.body && typeof req.body.care_profile === 'string') {
    const trimmed = req.body.care_profile.trim();
    if (!trimmed) {
      delete req.body.care_profile;
    } else {
      try {
        req.body.care_profile = JSON.parse(trimmed);
      } catch (_) {
        return failure(res, 400, 'Invalid care profile format');
      }
    }
  }
  if (req.body && typeof req.body.is_live === 'string') {
    const lower = req.body.is_live.trim().toLowerCase();
    if (lower === 'true' || lower === '1') req.body.is_live = true;
    else if (lower === 'false' || lower === '0') req.body.is_live = false;
  }
  if (req.body && typeof req.body.is_free === 'string') {
    const lower = req.body.is_free.trim().toLowerCase();
    if (lower === 'true' || lower === '1') req.body.is_free = true;
    else if (lower === 'false' || lower === '0') req.body.is_free = false;
  }
  if (req.body && typeof req.body.is_special_needs === 'string') {
    const lower = req.body.is_special_needs.trim().toLowerCase();
    if (lower === 'true' || lower === '1') req.body.is_special_needs = true;
    else if (lower === 'false' || lower === '0') req.body.is_special_needs = false;
  }
  return next();
}

function resolveSpecialNeeds(rawIsSpecialNeeds, rawDetails) {
  const isSpecialNeeds = rawIsSpecialNeeds === true ||
    rawIsSpecialNeeds === 1 ||
    String(rawIsSpecialNeeds ?? '').trim().toLowerCase() === 'true' ||
    String(rawIsSpecialNeeds ?? '').trim() === '1';

  if (!isSpecialNeeds) {
    return { is_special_needs: 0, special_needs_details: null };
  }

  const trimmedDetails = rawDetails != null ? String(rawDetails).trim() : '';
  return {
    is_special_needs: 1,
    special_needs_details: trimmedDetails ? trimmedDetails.slice(0, 1000) : null,
  };
}

function resolveAdoptionFee(rawIsFree, rawFee, rawReason) {
  const isFree = rawIsFree === undefined || rawIsFree === null
    ? true
    : (rawIsFree === true ||
       rawIsFree === 1 ||
       String(rawIsFree).trim().toLowerCase() === 'true' ||
       String(rawIsFree).trim() === '1');

  if (isFree) {
    return { is_free: 1, adoption_fee_pkr: 0, fee_reason: null };
  }

  const feeStr = rawFee == null ? '' : String(rawFee).trim();
  const parsedFee = feeStr !== '' ? Number(feeStr) : NaN;
  if (!Number.isInteger(parsedFee) || parsedFee <= 0) {
    return { error: 'Please enter a valid adoption care fee in PKR.' };
  }

  const trimmedReason = rawReason != null ? String(rawReason).trim() : '';
  const feeReason = trimmedReason ? trimmedReason.slice(0, 120) : null;
  return { is_free: 0, adoption_fee_pkr: parsedFee, fee_reason: feeReason };
}

const CARE_FEE_FORBIDDEN_MSG = 'Only verified NGOs can set a Care Fee. Individual donor listings must be Free Adoption.';
const VERIFIED_KYC_STATUSES = ['verified', 'approved', 'valid', 'done'];

function isAttemptingCareFee(rawIsFree, rawFee) {
  const feeNum = rawFee !== undefined && rawFee !== null && String(rawFee).trim() !== ''
    ? Number(rawFee)
    : 0;
  const nonFreeFlag = rawIsFree === false ||
    rawIsFree === 0 ||
    String(rawIsFree ?? '').trim().toLowerCase() === 'false' ||
    String(rawIsFree ?? '').trim() === '0';
  return (Number.isFinite(feeNum) && feeNum > 0) || nonFreeFlag;
}

async function canSetCareFee(req, ownerRow = null) {
  if (isAdmin(req)) return { allowed: true };
  const role = String(req.user?.role || ownerRow?.role || '').trim().toLowerCase();
  if (role !== 'ngo') {
    return { allowed: false, message: CARE_FEE_FORBIDDEN_MSG };
  }
  let vStatus = String(ownerRow?.verification_status || req.user?.verification_status || '').trim().toLowerCase();
  if (!VERIFIED_KYC_STATUSES.includes(vStatus)) {
    const [uRows] = await db.query('SELECT verification_status FROM users WHERE user_id = ? LIMIT 1', [req.user.id]);
    vStatus = String(uRows[0]?.verification_status || '').trim().toLowerCase();
  }
  if (!VERIFIED_KYC_STATUSES.includes(vStatus)) {
    const [uvRows] = await db.query('SELECT verification_status FROM user_verifications WHERE user_id = ? LIMIT 1', [req.user.id]);
    vStatus = String(uvRows[0]?.verification_status || '').trim().toLowerCase();
  }
  if (!VERIFIED_KYC_STATUSES.includes(vStatus)) {
    return { allowed: false, message: CARE_FEE_FORBIDDEN_MSG };
  }
  return { allowed: true };
}
const owns = (req, pet) => isAdmin(req) || String(pet.user_id || pet.donor_id) === String(req.user.id);
const canListOrManage = (req) => isAdmin(req) || ['donor', 'adopter', 'ngo'].includes(String(req.user.role).toLowerCase());
const canEdit = (req, pet) => isAdmin(req) ||
  (['donor', 'adopter', 'ngo'].includes(String(req.user.role).toLowerCase()) && owns(req, pet));
const visible = (req, pet) => owns(req, pet) || String(pet.is_approved || '').toLowerCase() === 'approved';

function normalizeBreedLabel(value) {
  return String(value || '')
    .trim()
    .toLowerCase()
    .replace(/[_-]+/g, ' ')
    .replace(/\s+/g, ' ');
}

function extractBreedConfidence(recognition, targetBreedName = null, rawFallback = null) {
  const candidates = Array.isArray(recognition?.candidates) ? recognition.candidates : [];
  if (candidates.length > 0) {
    const normalizedTarget = normalizeBreedLabel(targetBreedName);
    const matched = normalizedTarget
      ? candidates.find((c) => normalizeBreedLabel(c?.label) === normalizedTarget)
      : null;
    const rawScore = Number((matched || candidates[0])?.score);
    if (Number.isFinite(rawScore)) {
      const clamped = Math.max(0, Math.min(1, rawScore));
      return Number(clamped.toFixed(4));
    }
  }
  if (rawFallback != null && rawFallback !== '') {
    const num = Number(rawFallback);
    if (Number.isFinite(num)) {
      const normalized = num > 1 ? num / 100 : num;
      return Number(Math.max(0, Math.min(1, normalized)).toFixed(4));
    }
  }
  return null;
}

function getBaselineBreedConfidence(pet) {
  if (pet?.breed_confidence != null && pet.breed_confidence !== '' && Number.isFinite(Number(pet.breed_confidence))) {
    return Number(pet.breed_confidence);
  }
  const { parseProfile } = require('../recommendation/profile');
  const storedRec = parseProfile(pet?.recognition);
  return extractBreedConfidence(storedRec, pet?.breed);
}

function normalizeImagePathForCompare(value) {
  const raw = String(value || '').trim();
  if (!raw) return '';
  try {
    if (/^https?:\/\//i.test(raw)) {
      return new URL(raw).pathname.replace(/^\/+/, '');
    }
  } catch (_) {}
  return raw.replace(/^\/+/, '');
}

async function hasActiveAdoptionApplications(petId) {
  const [rows] = await db.query(
    "SELECT application_id FROM adoption_applications WHERE pet_id = ? AND LOWER(status) IN ('pending', 'approved', 'completed') LIMIT 1",
    [petId],
  );
  return rows.length > 0;
}

async function validateReplacementPhotoAgainstPet(filePath, pet) {
  const inference = require('../recognition/inference');
  let prediction;
  try {
    prediction = await inference.recognize(fs.readFileSync(filePath));
  } catch (err) {
    return {
      ok: false,
      message: 'Unable to verify replacement photo. Please upload a clear photo of the same pet.',
    };
  }

  const predictedSpecies = String(prediction?.species || '').trim().toLowerCase();
  const existingSpecies = String(pet.animal || pet.category || '').trim().toLowerCase();
  if (!predictedSpecies || (existingSpecies && predictedSpecies !== existingSpecies)) {
    return {
      ok: false,
      message: 'Photo rejected: this appears to be a different animal (species mismatch). Please create a new listing instead.',
    };
  }

  const candidates = Array.isArray(prediction?.candidates) ? prediction.candidates : [];
  const topCandidate = candidates.length > 0 ? candidates[0] : null;
  const predictedBreed = String(topCandidate?.label || '').trim();
  const newConfidence = Number(topCandidate?.score ?? 0);

  if (!topCandidate || !predictedBreed || !Number.isFinite(newConfidence) || newConfidence < 0.40) {
    return {
      ok: false,
      message: 'Photo rejected: breed confidence is below 40% or animal is unclear. Please upload a clearer photo of the same pet.',
    };
  }

  const existingBreed = String(pet.breed || '').trim();
  const normalizedExisting = normalizeBreedLabel(existingBreed);
  const normalizedPredicted = normalizeBreedLabel(predictedBreed);
  if (
    existingBreed &&
    normalizedExisting !== 'unknown' &&
    normalizedExisting !== 'mixed breed' &&
    normalizedPredicted !== normalizedExisting
  ) {
    return {
      ok: false,
      message: 'Photo rejected: this appears to be a different animal (breed mismatch). Please create a new listing instead.',
    };
  }

  const baselineConfidence = getBaselineBreedConfidence(pet);
  if (baselineConfidence !== null && Math.abs(newConfidence - baselineConfidence) >= 0.10) {
    return {
      ok: false,
      message: 'Photo rejected: this appears to be a different animal (>=10% breed difference). Please create a new listing instead.',
    };
  }

  return {
    ok: true,
    prediction,
    breedConfidence: Number(newConfidence.toFixed(4)),
  };
}

async function list(req, res, field, value) {
  const conditions = []; const values = [];
  if (field) { conditions.push(`p.${field}=?`); values.push(value); }
  if (!isAdmin(req)) {
    if (field === 'user_id' && String(value) === String(req.user.id)) {
      // Donor viewing their own listings sees all their pets including Adopted
    } else {
      conditions.push(
        "((p.is_approved='Approved' AND p.is_live=1 AND LOWER(COALESCE(p.status, 'available')) NOT IN ('adopted') AND COALESCE(p.is_adopted, 0) = 0 AND COALESCE(p.has_active_return, 0) = 0) OR p.user_id=?)"
      );
      values.push(req.user.id);
    }
  }
  const [rows] = await db.query(pets.select + (conditions.length ? ' WHERE ' + conditions.join(' AND ') : '') + ' ORDER BY p.pet_id DESC', values);
  return success(res, rows.map(row => pets.present(req, row)));
}
router.get(['/', '/list'], (req, res) => list(req, res));
router.use('/recommended', require('../recommendation/recommendation.router'));
router.get(['/my-pets', '/mine'], (req, res) => list(req, res, 'user_id', req.user.id));
router.get('/user/:id', (req, res) => list(req, res, 'user_id', req.params.id));
router.get('/animal/:id', (req, res) => list(req, res, 'type_id', req.params.id));
router.get('/breed/:id', (req, res) => list(req, res, 'breed_id', req.params.id));
router.get(['/id/:id', '/:id'], async (req, res) => {
  const pet = await pets.find(req.params.id);
  if (!pet || !visible(req, pet)) return failure(res, 404, 'Pet not found');
  return success(res, pets.present(req, pet));
});
/**
 * Resolve a breed by name (creating it under `typeId` if new) or by `breed_id`,
 * treating empty strings and zero as unset.
 */
async function resolveBreed(typeId, rawBreedId, rawBreedName, fallbackName = null) {
  const rawIdStr = rawBreedId != null ? String(rawBreedId).trim() : '';
  const parsedId = rawIdStr !== '' ? Number(rawIdStr) : null;
  let breedId = Number.isFinite(parsedId) && parsedId > 0 ? parsedId : null;
  const breedName = rawBreedName != null ? String(rawBreedName).trim() : '';

  if (breedName) {
    const [existing] = await db.query(
      'SELECT breed_id, breed_name FROM breeds WHERE type_id=? AND LOWER(breed_name)=LOWER(?) LIMIT 1',
      [typeId, breedName],
    );
    if (existing.length) {
      return { breedId: existing[0].breed_id, breedName: existing[0].breed_name };
    }
    try {
      const [inserted] = await db.query(
        'INSERT INTO breeds (type_id, breed_name) VALUES (?, ?)',
        [typeId, breedName],
      );
      return { breedId: inserted.insertId, breedName };
    } catch (_) {
      const [again] = await db.query(
        'SELECT breed_id, breed_name FROM breeds WHERE type_id=? AND LOWER(breed_name)=LOWER(?) LIMIT 1',
        [typeId, breedName],
      );
      if (again.length) {
        return { breedId: again[0].breed_id, breedName: again[0].breed_name };
      }
      return { breedId: null, breedName };
    }
  }

  if (breedId != null) {
    const [breeds] = await db.query(
      'SELECT breed_id, breed_name FROM breeds WHERE breed_id=? AND type_id=?',
      [breedId, typeId],
    );
    if (breeds.length) {
      return { breedId: breeds[0].breed_id, breedName: breeds[0].breed_name };
    }
    const [anyBreed] = await db.query(
      'SELECT breed_id, breed_name FROM breeds WHERE breed_id=?',
      [breedId],
    );
    if (anyBreed.length) {
      return { breedId: anyBreed[0].breed_id, breedName: anyBreed[0].breed_name };
    }
  }

  return { breedId: null, breedName: fallbackName };
}

const SEEDED_VERIFIED_DONOR_EMAILS = ['saqlain12@gmail.com', 'saqlain15@gmail.com'];

async function requireVerifiedDonor(req, res, next) {
  if (isAdmin(req)) return next();
  let userEmail = (req.user?.email || '').trim().toLowerCase();
  if (!userEmail && req.user?.id) {
    const [uRows] = await db.query('SELECT email FROM users WHERE user_id=? LIMIT 1', [req.user.id]);
    if (uRows.length && uRows[0].email) {
      userEmail = uRows[0].email.trim().toLowerCase();
    }
  }
  if (SEEDED_VERIFIED_DONOR_EMAILS.includes(userEmail)) {
    return next();
  }
  const [rows] = await db.query(
    'SELECT verification_status FROM user_verifications WHERE user_id=? LIMIT 1',
    [req.user.id]
  );
  let status = (rows[0]?.verification_status || '').trim().toLowerCase();
  if (!['approved', 'verified', 'valid', 'done'].includes(status)) {
    const [uRows] = await db.query('SELECT verification_status FROM users WHERE user_id=? LIMIT 1', [req.user.id]);
    if (uRows.length && uRows[0].verification_status) {
      status = uRows[0].verification_status.trim().toLowerCase();
    }
  }
  if (['approved', 'verified', 'valid', 'done'].includes(status)) {
    return next();
  }
  if (status === 'pending') {
    return failure(res, 403, 'Your profile verification is under review. You will be able to list pets once approved.');
  }
  return failure(res, 403, 'Please complete your profile verification before listing a pet.');
}

router.post('/', maybeUploadImage, parseMultipartFields, requireVerifiedDonor, addPetValidation, async (req, res) => {
  if (!canListOrManage(req)) return failure(res, 403, 'Only donors, animal shelters, and adopters can list pets');
  const body = req.body;
  const imageUrl = req.file
    ? `/uploads/${req.file.filename}`
    : (typeof body.image_url === 'string' && body.image_url.trim()
        ? body.image_url.trim()
        : (typeof body.image === 'string' && body.image.trim()
            ? body.image.trim()
            : ''));
  if (!imageUrl) {
    return failure(res, 400, 'A pet image is required');
  }
  let recognition = require('../recognition/receipt').read(body.recognition_token, req.user.id);
  if (body.recognition_token && !recognition) return failure(res,400,'Recognition result expired; analyse the photo again or continue manually');
  if (req.file && recognition?.image_sha256) {
    const hash = crypto.createHash('sha256').update(fs.readFileSync(req.file.path)).digest('hex');
    if (recognition.image_sha256 !== hash) recognition = null;
  }
  const typeId = body.animal_type ?? body.animal_id ?? body.type_id;
  const [animals] = await db.query('SELECT type_name FROM animaltypes WHERE type_id=?', [typeId]);
  if (!animals.length) return failure(res, 400, 'Select an existing animal type');
  const category = animals[0].type_name.toLowerCase();

  const { breedId: resolvedBreedId, breedName: resolvedBreedName } = await resolveBreed(
    typeId,
    body.breed_id,
    body.breed,
    'Unknown',
  );

  const donorId = isAdmin(req) ? body.donor_id : req.user.id;
  const [owners] = await db.query('SELECT user_id, name, role, verification_status, org_name, organization_name FROM users WHERE user_id=?', [donorId]);
  if (!owners.length) return failure(res, 400, 'Donor does not exist');
  const ownerDisplayName = owners[0].org_name || owners[0].organization_name || owners[0].name || 'Pet Owner';
  await db.query('INSERT IGNORE INTO donors (donor_id,name) VALUES (?,?)', [donorId, ownerDisplayName]);
  const lat = (body.latitude !== undefined && body.latitude !== null && body.latitude !== '' && !isNaN(Number(body.latitude))) ? Number(body.latitude) : null;
  const lng = (body.longitude !== undefined && body.longitude !== null && body.longitude !== '' && !isNaN(Number(body.longitude))) ? Number(body.longitude) : null;
  const locLabel = (body.location_label !== undefined && body.location_label !== null && String(body.location_label).trim() !== '') ? String(body.location_label).trim() : null;

  const rawIncomingFee = body.adoption_fee_pkr !== undefined ? body.adoption_fee_pkr : body.adoption_fee;
  if (isAttemptingCareFee(body.is_free, rawIncomingFee)) {
    const careFeeAuth = await canSetCareFee(req, owners[0]);
    if (!careFeeAuth.allowed) return failure(res, 403, careFeeAuth.message);
  }
  const isIndividualDonor = !isAdmin(req) && String(req.user?.role || owners[0]?.role || '').trim().toLowerCase() !== 'ngo';
  const feeResult = isIndividualDonor
    ? { is_free: 1, adoption_fee_pkr: 0, fee_reason: null }
    : resolveAdoptionFee(body.is_free, rawIncomingFee, body.fee_reason);
  if (feeResult.error) return failure(res, 400, feeResult.error);

  const ageResult = resolvePetAgeInput(body.age, body.age_display);
  if (ageResult.error) return failure(res, 400, ageResult.error);

  const specialNeedsResult = resolveSpecialNeeds(body.is_special_needs, body.special_needs_details);

  const [result] = await db.query(`INSERT INTO pets
    (donor_id,user_id,name,type_id,breed_id,breed,age,age_display,gender,description,image_url,category,is_approved,is_live,latitude,longitude,location_label,is_free,adoption_fee_pkr,fee_reason,is_special_needs,special_needs_details)
    VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`, [donorId, donorId, body.name, typeId, resolvedBreedId, resolvedBreedName,
    ageResult.ageNumeric, ageResult.ageDisplay, body.gender, body.description || '', imageUrl, category, isAdmin(req) ? body.is_approved : 'Pending', body.is_live,
    lat, lng, locLabel, feeResult.is_free, feeResult.adoption_fee_pkr, feeResult.fee_reason,
    specialNeedsResult.is_special_needs, specialNeedsResult.special_needs_details]);
  const breedConfidence = extractBreedConfidence(recognition, resolvedBreedName, body.breed_confidence);
  await db.query(
    'UPDATE pets SET care_profile=?,recognition=?,breed_confidence=? WHERE pet_id=?',
    [JSON.stringify(body.care_profile || {}), recognition ? JSON.stringify(recognition) : null, breedConfidence, result.insertId],
  );
  try {
    const { extract1280FeatureVector } = require('../../routes/welfareRoutes');
    const embedding = await extract1280FeatureVector(imageUrl, resolvedBreedName, body.name);
    await db.query('UPDATE pets SET feature_embedding=? WHERE pet_id=?', [JSON.stringify(embedding), result.insertId]);
  } catch (err) {
    // Non-blocking embedding generation
  }

  // Cross-role notification: calculate 6-D compatibility score and notify adopters scoring >= 80%
  try {
    const { notifyMatchingAdoptersForPet } = require('../notification/notification.service');
    notifyMatchingAdoptersForPet({ petId: result.insertId }).catch(() => {});
  } catch (_) {}

  return success(res, pets.present(req, await pets.find(result.insertId)), 201);
});
async function update(req, res) {
  const id = req.params.id || req.body.pet_id;
  const pet = await pets.find(id);
  if (!pet) return failure(res, 404, 'Pet not found');
  if (!canEdit(req, pet)) return failure(res, 403, 'Only donors and listing owners can update their own listings');
  const allowed = ['name','age','age_display','description','image_url','status','is_live','care_profile','recognition','breed_confidence','latitude','longitude','location_label','is_free','adoption_fee_pkr','fee_reason','is_special_needs','special_needs_details'];
  if (isAdmin(req)) allowed.push('is_approved', 'rejection_reason');
  const rawBody = req.body || {};

  // 1. Enforce strict identity immutability (species, breed, gender)
  const lockedIdentityError = 'Species, breed, and gender are locked on existing listings. Create a new listing for a different pet.';
  const existingSpeciesName = String(pet.animal || pet.category || '').trim().toLowerCase();
  const existingTypeId = pet.type_id != null ? String(pet.type_id).trim() : '';

  const incomingTypeId = rawBody.type_id ?? rawBody.animal_id;
  if (incomingTypeId != null && String(incomingTypeId).trim() !== '' && existingTypeId && String(incomingTypeId).trim() !== existingTypeId) {
    return failure(res, 400, lockedIdentityError);
  }
  const incomingSpecies = rawBody.species ?? rawBody.animal ?? rawBody.category ?? rawBody.animal_type;
  if (incomingSpecies != null && String(incomingSpecies).trim() !== '') {
    const normalizedIncomingSpecies = String(incomingSpecies).trim().toLowerCase();
    if (/^\d+$/.test(normalizedIncomingSpecies)) {
      if (existingTypeId && normalizedIncomingSpecies !== existingTypeId) {
        return failure(res, 400, lockedIdentityError);
      }
    } else if (existingSpeciesName && normalizedIncomingSpecies !== existingSpeciesName) {
      return failure(res, 400, lockedIdentityError);
    }
  }

  const existingBreedName = normalizeBreedLabel(pet.breed);
  if (rawBody.breed != null && String(rawBody.breed).trim() !== '') {
    if (existingBreedName && normalizeBreedLabel(rawBody.breed) !== existingBreedName) {
      return failure(res, 400, lockedIdentityError);
    }
  }
  if (rawBody.breed_id != null && String(rawBody.breed_id).trim() !== '') {
    const incomingBreedIdNum = Number(rawBody.breed_id);
    const existingBreedIdNum = Number(pet.breed_id);
    if (Number.isFinite(incomingBreedIdNum) && incomingBreedIdNum > 0 && Number.isFinite(existingBreedIdNum) && existingBreedIdNum > 0 && incomingBreedIdNum !== existingBreedIdNum) {
      return failure(res, 400, lockedIdentityError);
    }
  }

  if (rawBody.gender != null && String(rawBody.gender).trim() !== '') {
    const existingGender = String(pet.gender || '').trim().toLowerCase();
    if (existingGender && String(rawBody.gender).trim().toLowerCase() !== existingGender) {
      return failure(res, 400, lockedIdentityError);
    }
  }

  // 2. Block photo changes once adoption applications exist & enforce < 10% breed-variance gate
  const existingImgNorm = normalizeImagePathForCompare(pet.image_url);
  const incomingUrlRaw = rawBody.image_url !== undefined ? rawBody.image_url : rawBody.image;
  const incomingUrlNorm = incomingUrlRaw !== undefined ? normalizeImagePathForCompare(incomingUrlRaw) : '';
  const isUrlChanged = incomingUrlRaw !== undefined && incomingUrlNorm !== '' && incomingUrlNorm !== existingImgNorm;
  const isPhotoChanging = Boolean(req.file) || isUrlChanged;

  if (isPhotoChanging) {
    const activeAppsExist = await hasActiveAdoptionApplications(id);
    if (activeAppsExist) {
      return failure(res, 403, 'Listing photo cannot be changed while adoption applications are active.');
    }
    if (!req.file && isUrlChanged) {
      return failure(res, 400, 'Please upload a replacement photo file so we can verify it matches your pet.');
    }
  }

  const body = { ...rawBody };
  delete body.category;
  delete body.recognition;
  delete body.image_url;
  delete body.breed_confidence;
  delete body.type_id;
  delete body.animal_id;
  delete body.animal_type;
  delete body.breed_id;
  delete body.breed;
  delete body.gender;

  let parsedRecognition = null;
  if (body.recognition_token) {
    parsedRecognition = require('../recognition/receipt').read(body.recognition_token, req.user.id);
    if (!parsedRecognition) return failure(res, 400, 'Recognition result expired; analyse the photo again or continue manually');
    body.recognition = JSON.stringify(parsedRecognition);
  }
  const hasExistingImage = Boolean(pet.image_url && String(pet.image_url).trim());
  if (req.file) {
    const photoGate = await validateReplacementPhotoAgainstPet(req.file.path, pet);
    if (!photoGate.ok) {
      return failure(res, 400, photoGate.message);
    }
    body.image_url = `/uploads/${req.file.filename}`;
    body.breed_confidence = photoGate.breedConfidence;
    if (!body.recognition) {
      const { probabilities, ...recSummary } = photoGate.prediction;
      body.recognition = JSON.stringify(recSummary);
    }
    const hash = crypto.createHash('sha256').update(fs.readFileSync(req.file.path)).digest('hex');
    if (parsedRecognition && parsedRecognition.image_sha256 && parsedRecognition.image_sha256 !== hash) {
      const { probabilities, ...recSummary } = photoGate.prediction;
      body.recognition = JSON.stringify(recSummary);
    }
  } else if (rawBody.image_url !== undefined) {
    const trimmedUrl = rawBody.image_url == null ? '' : String(rawBody.image_url).trim();
    if (!trimmedUrl) {
      return failure(res, 400, 'A pet image is required');
    }
    body.image_url = trimmedUrl;
  } else if (rawBody.image !== undefined && (rawBody.image === null || !String(rawBody.image).trim())) {
    return failure(res, 400, 'A pet image is required');
  } else if (!hasExistingImage) {
    return failure(res, 400, 'A pet image is required');
  }
  // Approving a pending listing publishes it unless the admin explicitly
  // requests otherwise. Already-approved listings can still be unpublished.
  if (isAdmin(req) && body.is_approved === 'Approved' &&
      pet.is_approved !== 'Approved' && body.is_live == null) body.is_live = true;
  if (body.care_profile !== undefined && body.care_profile !== null) {
    const { schema, choices, parseProfile } = require('../recommendation/profile');
    const rawCare = typeof body.care_profile === 'string'
      ? parseProfile(body.care_profile)
      : (typeof body.care_profile === 'object' ? body.care_profile : {});
    const aliasMap = {
      adult_size: 'size',
      energy_level: 'energy',
      grooming_needs: 'grooming',
      noise_level: 'noise',
      monthly_care_cost_level: 'care_budget',
      owner_experience_needed: 'experience',
      comfortable_with_children: 'children',
      comfortable_with_cats: 'cats',
      comfortable_with_dogs: 'dogs',
      suitable_for_apartment_living: 'apartment',
      daily_exercise_needed: 'exercise_minutes',
      maximum_hours_comfortably_alone: 'max_hours_alone',
    };
    const normalizedCare = {};
    for (const [key] of Object.entries(choices)) {
      const aliasKey = Object.keys(aliasMap).find((k) => aliasMap[k] === key);
      const rawVal = rawCare[key] !== undefined ? rawCare[key] : (aliasKey ? rawCare[aliasKey] : undefined);
      if (rawVal === undefined) continue;
      if (rawVal === null || String(rawVal).trim() === '') {
        normalizedCare[key] = 'unknown';
      } else {
        normalizedCare[key] = String(rawVal).trim().toLowerCase();
      }
    }
    for (const [numKey, aliasKey] of [['exercise_minutes', 'daily_exercise_needed'], ['max_hours_alone', 'maximum_hours_comfortably_alone']]) {
      const rawVal = rawCare[numKey] !== undefined ? rawCare[numKey] : rawCare[aliasKey];
      if (rawVal === undefined) continue;
      if (rawVal === null || rawVal === '' || Number(rawVal) < 0) {
        normalizedCare[numKey] = null;
      } else {
        normalizedCare[numKey] = Number(rawVal);
      }
    }
    const { error, value } = schema.validate(normalizedCare);
    if (error) return failure(res, 400, error.details[0].message);
    body.care_profile = JSON.stringify(value);
  }
  if (body.status != null && !['available', 'adopted', 'pending'].includes(String(body.status).trim().toLowerCase())) return failure(res, 400, 'Invalid pet status');
  if (body.type_id == null && body.animal_id != null) body.type_id = body.animal_id;
  if (body.type_id == null && body.animal_type != null) {
    const rawAnimalType = String(body.animal_type).trim();
    if (rawAnimalType) {
      const [matched] = await db.query(
        'SELECT type_id FROM animaltypes WHERE type_id=? OR LOWER(type_name)=LOWER(?) LIMIT 1',
        [rawAnimalType, rawAnimalType],
      );
      if (!matched.length) return failure(res, 400, 'Select an existing animal type');
      body.type_id = matched[0].type_id;
    }
  }
  const alreadyApproved =
    String(pet.is_approved || '').trim().toLowerCase() === 'approved' ||
    Boolean(pet.is_live);
  if (body.type_id != null) {
    const [animals] = await db.query('SELECT type_name FROM animaltypes WHERE type_id=?', [body.type_id]);
    if (!animals.length) return failure(res, 400, 'Select an existing animal type');
    if (alreadyApproved && String(body.type_id).trim() !== String(pet.type_id)) {
      return failure(res, 400, 'Animal type cannot be changed once a pet is approved');
    }
    body.category = animals[0].type_name.toLowerCase();
  }
  if (body.name != null && (typeof body.name !== 'string' || !body.name.trim() || body.name.length>100)) return failure(res,400,'Enter a valid pet name');
  if (body.age !== undefined || body.age_display !== undefined) {
    const ageResult = resolvePetAgeInput(body.age !== undefined ? body.age : body.age_display, body.age_display);
    if (ageResult.error) return failure(res, 400, ageResult.error);
    body.age = ageResult.ageNumeric;
    body.age_display = ageResult.ageDisplay;
  }
  if (body.gender != null && !['Male','Female'].includes(body.gender)) return failure(res,400,'Choose Male or Female');
  if (body.description === null) body.description = '';
  if (body.is_live != null && ![true,false,0,1].includes(body.is_live)) return failure(res,400,'Invalid listing visibility');
  
  const typeId = body.type_id ?? pet.type_id;
  if (body.breed_id !== undefined || body.breed !== undefined) {
    const { breedId: resolvedBreedId, breedName: resolvedBreedName } = await resolveBreed(
      typeId,
      body.breed_id,
      body.breed,
      null,
    );
    body.breed_id = resolvedBreedId;
    if (resolvedBreedName) body.breed = resolvedBreedName;
    else delete body.breed;
  }

  if (body.is_approved && !['Pending','Approved','Rejected'].includes(body.is_approved)) return failure(res, 400, 'Invalid approval status');
  if (body.latitude !== undefined) {
    body.latitude = (body.latitude !== null && body.latitude !== '' && !isNaN(Number(body.latitude))) ? Number(body.latitude) : null;
  }
  if (body.longitude !== undefined) {
    body.longitude = (body.longitude !== null && body.longitude !== '' && !isNaN(Number(body.longitude))) ? Number(body.longitude) : null;
  }
  if (body.location_label !== undefined) {
    body.location_label = (body.location_label !== null && String(body.location_label).trim() !== '') ? String(body.location_label).trim() : null;
  }
  if (rawBody.is_free !== undefined || rawBody.adoption_fee_pkr !== undefined || rawBody.adoption_fee !== undefined || rawBody.fee_reason !== undefined) {
    const rawIncomingFee = body.adoption_fee_pkr !== undefined ? body.adoption_fee_pkr : body.adoption_fee;
    if (isAttemptingCareFee(body.is_free, rawIncomingFee)) {
      const careFeeAuth = await canSetCareFee(req);
      if (!careFeeAuth.allowed) return failure(res, 403, careFeeAuth.message);
    }
    const isIndividualDonor = !isAdmin(req) && String(req.user?.role || '').trim().toLowerCase() !== 'ngo';
    if (isIndividualDonor) {
      body.is_free = 1;
      body.adoption_fee_pkr = 0;
      body.fee_reason = null;
    } else {
      const effectiveIsFree = body.is_free !== undefined
        ? body.is_free
        : (rawIncomingFee !== undefined && Number(rawIncomingFee) > 0 ? false : Boolean(pet.is_free));
      const effectiveFee = rawIncomingFee !== undefined ? rawIncomingFee : pet.adoption_fee_pkr;
      const effectiveReason = body.fee_reason !== undefined ? body.fee_reason : pet.fee_reason;
      const feeResult = resolveAdoptionFee(effectiveIsFree, effectiveFee, effectiveReason);
      if (feeResult.error) return failure(res, 400, feeResult.error);
      body.is_free = feeResult.is_free;
      body.adoption_fee_pkr = feeResult.adoption_fee_pkr;
      body.fee_reason = feeResult.fee_reason;
    }
  }
  if (rawBody.is_special_needs !== undefined || rawBody.special_needs_details !== undefined) {
    const effectiveFlag = body.is_special_needs !== undefined
      ? body.is_special_needs
      : Boolean(Number(pet.is_special_needs) !== 0 && pet.is_special_needs !== false);
    const effectiveDetails = body.special_needs_details !== undefined
      ? body.special_needs_details
      : pet.special_needs_details;
    const specialNeedsResult = resolveSpecialNeeds(effectiveFlag, effectiveDetails);
    body.is_special_needs = specialNeedsResult.is_special_needs;
    body.special_needs_details = specialNeedsResult.special_needs_details;
  }
  const entries = allowed.filter(key => body[key] !== undefined).map(key => [key, body[key]]);
  if (!entries.length) return failure(res, 400, 'No listing changes supplied');
  if (!isAdmin(req) && entries.some(([key]) => !['status','is_live'].includes(key))) {
    entries.push(['is_approved', 'Pending']);
  }
  await db.query(`UPDATE pets SET ${entries.map(([key]) => `${key}=?`).join(',')} WHERE pet_id=?`, [...entries.map(([,value]) => value), id]);
  return success(res, pets.present(req, await pets.find(id)));
}
router.put('/:id', maybeUploadImage, parseMultipartFields, update);
router.patch(['/', '/:id'], maybeUploadImage, parseMultipartFields, update);
router.post('/upload-image/:id', requireVerifiedDonor, async (req, res, next) => {
  const pet = await pets.find(req.params.id);
  if (!pet) return failure(res, 404, 'Pet not found');
  if (!canEdit(req, pet)) return failure(res, 403, 'Only listing owners can change their own listing images');
  if (await hasActiveAdoptionApplications(req.params.id)) {
    return failure(res, 403, 'Listing photo cannot be changed while adoption applications are active.');
  }
  req.existingPet = pet;
  next();
}, upload.single('image'), async (req, res) => {
  if (!req.file) return failure(res, 400, 'Choose an image to upload');
  const photoGate = await validateReplacementPhotoAgainstPet(req.file.path, req.existingPet);
  if (!photoGate.ok) {
    cleanupUploadedFile(req);
    return failure(res, 400, photoGate.message);
  }
  const { probabilities, ...recSummary } = photoGate.prediction;
  await db.query(
    'UPDATE pets SET image_url=?, recognition=?, breed_confidence=? WHERE pet_id=?',
    [`/uploads/${req.file.filename}`, JSON.stringify(recSummary), photoGate.breedConfidence, req.params.id],
  );
  return success(res, pets.present(req, await pets.find(req.params.id)));
});
router.delete('/:id', async (req, res) => {
  const targetId = req.params.id;
  if (!targetId || targetId === 'null' || targetId === 'undefined') {
    return failure(res, 400, 'Valid pet ID is required');
  }

  // Look up pet by pet_id
  let pet = await pets.find(targetId);
  if (!pet) {
    const [fallback] = await db.query('SELECT * FROM pets WHERE pet_id = ? LIMIT 1', [targetId]);
    if (fallback.length) pet = fallback[0];
  }
  if (!pet) return failure(res, 404, 'Pet not found');

  const resolvedPetId = pet.pet_id;

  // Verify ownership (owner_id / user_id / donor_id)
  const ownerIds = [pet.owner_id, pet.user_id, pet.donor_id]
    .filter((v) => v != null && String(v).trim() !== '')
    .map((v) => String(v).trim());
  const isListingOwner = ownerIds.includes(String(req.user.id).trim());
  if (!isAdmin(req) && !isListingOwner) {
    return failure(res, 403, 'You can only delete your own pet listings.');
  }

  // 1. Block only completed adoptions
  const completedAdoptionMsg =
    'Completed adoptions cannot be permanently deleted so post-adoption welfare records remain intact.';
  const isPetAdopted =
    String(pet.status || '').trim().toLowerCase() === 'adopted' ||
    Boolean(pet.is_adopted);
  if (isPetAdopted) {
    return failure(res, 409, completedAdoptionMsg);
  }

  try {
    const [completedApps] = await db.query(
      "SELECT application_id FROM adoption_applications WHERE pet_id = ? AND LOWER(status) = 'completed' LIMIT 1",
      [resolvedPetId],
    );
    if (completedApps.length) {
      return failure(res, 409, completedAdoptionMsg);
    }
  } catch (err) {
    if (err.code !== 'ER_NO_SUCH_TABLE' && err.code !== 'ER_BAD_FIELD_ERROR') {
      throw err;
    }
  }

  for (const meetupTable of ['MeetupRequest', 'meetups']) {
    try {
      const [completedMeetups] = await db.query(
        `SELECT meetup_id FROM ${meetupTable} WHERE pet_id = ? AND LOWER(status) IN ('completed', 'adopted') LIMIT 1`,
        [resolvedPetId],
      );
      if (completedMeetups.length) {
        return failure(res, 409, completedAdoptionMsg);
      }
    } catch (err) {
      if (err.code !== 'ER_NO_SUCH_TABLE' && err.code !== 'ER_BAD_FIELD_ERROR') {
        throw err;
      }
    }
  }

  // 2. Cascade-clean non-completed dependent rows in child-to-parent order
  const connection = await db.getConnection();
  const execIgnoreMissing = async (sql, params) => {
    try {
      await connection.query(sql, params);
    } catch (err) {
      if (err.code !== 'ER_NO_SUCH_TABLE' && err.code !== 'ER_BAD_FIELD_ERROR') {
        throw err;
      }
    }
  };

  try {
    await connection.beginTransaction();

    // Unlink stray reports converted to this pet
    await execIgnoreMissing(
      'UPDATE stray_reports SET converted_pet_id = NULL WHERE converted_pet_id = ?',
      [resolvedPetId],
    );

    // Unlink chat messages referencing this pet
    await execIgnoreMissing('UPDATE Message SET pet_id = NULL WHERE pet_id = ?', [resolvedPetId]);
    await execIgnoreMissing('UPDATE messages SET pet_id = NULL WHERE pet_id = ?', [resolvedPetId]);

    // Delete notifications referencing this pet or its meetups/applications
    await execIgnoreMissing(
      `DELETE FROM notifications
       WHERE (type IN ('pet', 'pet_match', 'pet_approved', 'pet_rejected') AND reference_id = ?)
          OR (type = 'meetup' AND reference_id IN (SELECT meetup_id FROM MeetupRequest WHERE pet_id = ?))
          OR (type = 'adoption' AND reference_id IN (SELECT application_id FROM adoption_applications WHERE pet_id = ?))`,
      [resolvedPetId, resolvedPetId, resolvedPetId],
    );
    await execIgnoreMissing('DELETE FROM notifications WHERE pet_id = ?', [resolvedPetId]);

    // Delete adoption records & meetup child tables before meetups/applications
    await execIgnoreMissing(
      `DELETE FROM adoptions
       WHERE pet_id = ?
          OR meetup_id IN (SELECT meetup_id FROM MeetupRequest WHERE pet_id = ?)
          OR application_id IN (SELECT application_id FROM adoption_applications WHERE pet_id = ?)`,
      [resolvedPetId, resolvedPetId, resolvedPetId],
    );

    for (const childTable of [
      'meetup_verifications',
      'SecureMeetup',
      'applications',
      'payment_intents',
      'transfer_payment_requests',
      'payments',
    ]) {
      await execIgnoreMissing(
        `DELETE FROM ${childTable} WHERE meetup_id IN (SELECT meetup_id FROM MeetupRequest WHERE pet_id = ?)`,
        [resolvedPetId],
      );
    }

    await execIgnoreMissing('DELETE FROM MeetupRequest WHERE pet_id = ?', [resolvedPetId]);
    await execIgnoreMissing('DELETE FROM meetups WHERE pet_id = ?', [resolvedPetId]);

    // Adoption applications
    await execIgnoreMissing('DELETE FROM adoption_applications WHERE pet_id = ?', [resolvedPetId]);

    // Pet return & rehoming records (child-to-parent)
    await execIgnoreMissing(
      'DELETE FROM return_request_photos WHERE request_id IN (SELECT request_id FROM pet_return_requests WHERE pet_id = ?)',
      [resolvedPetId],
    );
    await execIgnoreMissing(
      `DELETE FROM rehoming_listings
       WHERE pet_id = ?
          OR new_pet_id = ?
          OR request_id IN (SELECT request_id FROM pet_return_requests WHERE pet_id = ?)`,
      [resolvedPetId, resolvedPetId, resolvedPetId],
    );
    await execIgnoreMissing('DELETE FROM pet_return_requests WHERE pet_id = ?', [resolvedPetId]);

    // Welfare checkins & checkups
    await execIgnoreMissing('DELETE FROM welfare_checkins WHERE pet_id = ?', [resolvedPetId]);
    await execIgnoreMissing('DELETE FROM adoption_checkups WHERE pet_id = ?', [resolvedPetId]);

    // Favorites / Bookmarks
    await execIgnoreMissing('DELETE FROM favorites WHERE pet_id = ?', [resolvedPetId]);
    await execIgnoreMissing('DELETE FROM favourites WHERE pet_id = ?', [resolvedPetId]);
    await execIgnoreMissing('DELETE FROM bookmarks WHERE pet_id = ?', [resolvedPetId]);

    // Healthinfo & user reports
    await execIgnoreMissing('DELETE FROM healthinfo WHERE pet_id = ?', [resolvedPetId]);
    await execIgnoreMissing('DELETE FROM user_reports WHERE pet_id = ?', [resolvedPetId]);

    // Delete pet record
    await connection.query('DELETE FROM pets WHERE pet_id = ?', [resolvedPetId]);

    await connection.commit();

    // 10. Safely remove local uploaded image file if present
    const rawImageUrl = String(pet.image_url || '').trim();
    if (rawImageUrl) {
      let relPath = rawImageUrl;
      if (/^https?:\/\//i.test(relPath)) {
        try {
          relPath = new URL(relPath).pathname;
        } catch (_) {}
      }
      relPath = relPath.replace(/^\/+/, '');
      if (relPath.startsWith('uploads/')) {
        const uploadsDir = path.resolve(__dirname, '../../uploads');
        const filePath = path.resolve(__dirname, '../../', relPath);
        if (filePath.startsWith(uploadsDir + path.sep)) {
          try {
            await fs.promises.unlink(filePath);
          } catch (unlinkErr) {
            if (unlinkErr.code !== 'ENOENT') {
              console.warn('Could not remove pet image file:', unlinkErr.message);
            }
          }
        }
      }
    }

    return res.status(200).json({
      success: true,
      responseStatusCode: 200,
      errorCode: 'PA0004',
      message: 'Pet listing deleted successfully.',
      data: { pet_id: resolvedPetId },
    });
  } catch (err) {
    await connection.rollback();
    console.error('Failed to delete pet:', err);
    return failure(res, 500, 'Failed to delete pet: ' + (err.message || err));
  } finally {
    connection.release();
  }
});
module.exports = router;

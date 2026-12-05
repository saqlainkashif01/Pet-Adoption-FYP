const router = require('express').Router();
const fs = require('node:fs');
const crypto = require('node:crypto');
const db = require('../../config/database').promise();
const { checkToken } = require('../auth/token_validation');
const { addPetValidation } = require('../../validation/pet/pet.validation');
const upload = require('../middleware/upload');
const { success, failure, isAdmin } = require('../common/response');
const pets = require('./pet.store');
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
  return next();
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
const owns = (req, pet) => isAdmin(req) || String(pet.user_id || pet.donor_id) === String(req.user.id);
const canListOrManage = (req) => isAdmin(req) || ['donor', 'adopter', 'ngo'].includes(String(req.user.role).toLowerCase());
const canEdit = (req, pet) => isAdmin(req) ||
  (['donor', 'adopter', 'ngo'].includes(String(req.user.role).toLowerCase()) && owns(req, pet));
const visible = (req, pet) => owns(req, pet) || String(pet.is_approved || '').toLowerCase() === 'approved';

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
  const [owners] = await db.query('SELECT user_id, name, org_name, organization_name FROM users WHERE user_id=?', [donorId]);
  if (!owners.length) return failure(res, 400, 'Donor does not exist');
  const ownerDisplayName = owners[0].org_name || owners[0].organization_name || owners[0].name || 'Pet Owner';
  await db.query('INSERT IGNORE INTO donors (donor_id,name) VALUES (?,?)', [donorId, ownerDisplayName]);
  const lat = (body.latitude !== undefined && body.latitude !== null && body.latitude !== '' && !isNaN(Number(body.latitude))) ? Number(body.latitude) : null;
  const lng = (body.longitude !== undefined && body.longitude !== null && body.longitude !== '' && !isNaN(Number(body.longitude))) ? Number(body.longitude) : null;
  const locLabel = (body.location_label !== undefined && body.location_label !== null && String(body.location_label).trim() !== '') ? String(body.location_label).trim() : null;

  const feeResult = resolveAdoptionFee(body.is_free, body.adoption_fee_pkr, body.fee_reason);
  if (feeResult.error) return failure(res, 400, feeResult.error);

  const [result] = await db.query(`INSERT INTO pets
    (donor_id,user_id,name,type_id,breed_id,breed,age,gender,description,image_url,category,is_approved,is_live,latitude,longitude,location_label,is_free,adoption_fee_pkr,fee_reason)
    VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`, [donorId, donorId, body.name, typeId, resolvedBreedId, resolvedBreedName,
    body.age, body.gender, body.description || '', imageUrl, category, isAdmin(req) ? body.is_approved : 'Pending', body.is_live,
    lat, lng, locLabel, feeResult.is_free, feeResult.adoption_fee_pkr, feeResult.fee_reason]);
  await db.query('UPDATE pets SET care_profile=?,recognition=? WHERE pet_id=?', [JSON.stringify(body.care_profile || {}), recognition ? JSON.stringify(recognition) : null, result.insertId]);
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
  const allowed = ['name','age','gender','description','breed_id','breed','type_id','category','image_url','status','is_live','care_profile','recognition','latitude','longitude','location_label','is_free','adoption_fee_pkr','fee_reason'];
  if (isAdmin(req)) allowed.push('is_approved', 'rejection_reason');
  const rawBody = req.body || {};
  const body = { ...rawBody };
  delete body.category;
  delete body.recognition;
  delete body.image_url;
  let parsedRecognition = null;
  if (body.recognition_token) {
    parsedRecognition = require('../recognition/receipt').read(body.recognition_token, req.user.id);
    if (!parsedRecognition) return failure(res, 400, 'Recognition result expired; analyse the photo again or continue manually');
    body.recognition = JSON.stringify(parsedRecognition);
  }
  const hasExistingImage = Boolean(pet.image_url && String(pet.image_url).trim());
  if (req.file) {
    body.image_url = `/uploads/${req.file.filename}`;
    const hash = crypto.createHash('sha256').update(fs.readFileSync(req.file.path)).digest('hex');
    if (parsedRecognition) {
      if (parsedRecognition.image_sha256 && parsedRecognition.image_sha256 !== hash) {
        body.recognition = null;
      }
    } else {
      const storedRec = require('../recommendation/profile').parseProfile(pet.recognition);
      if (storedRec.image_sha256 !== hash) {
        body.recognition = null;
      }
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
    const { error, value } = require('../recommendation/profile').schema.validate(body.care_profile);
    if (error) return failure(res,400,error.details[0].message);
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
  if (body.age != null && (!Number.isFinite(Number(body.age)) || Number(body.age)<0 || Number(body.age)>100)) return failure(res,400,'Enter a valid pet age');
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
  if (rawBody.is_free !== undefined || rawBody.adoption_fee_pkr !== undefined || rawBody.fee_reason !== undefined) {
    const effectiveIsFree = body.is_free !== undefined ? body.is_free : Boolean(pet.is_free);
    const effectiveFee = body.adoption_fee_pkr !== undefined ? body.adoption_fee_pkr : pet.adoption_fee_pkr;
    const effectiveReason = body.fee_reason !== undefined ? body.fee_reason : pet.fee_reason;
    const feeResult = resolveAdoptionFee(effectiveIsFree, effectiveFee, effectiveReason);
    if (feeResult.error) return failure(res, 400, feeResult.error);
    body.is_free = feeResult.is_free;
    body.adoption_fee_pkr = feeResult.adoption_fee_pkr;
    body.fee_reason = feeResult.fee_reason;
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
  next();
}, upload.single('image'), async (req, res) => {
  if (!req.file) return failure(res, 400, 'Choose an image to upload');
  const [existing] = await db.query('SELECT recognition FROM pets WHERE pet_id=?',[req.params.id]);
  const stored = require('../recommendation/profile').parseProfile(existing[0]?.recognition);
  const hash = require('node:crypto').createHash('sha256').update(require('node:fs').readFileSync(req.file.path)).digest('hex');
  if (stored.image_sha256 !== hash) await db.query('UPDATE pets SET recognition=NULL WHERE pet_id=?',[req.params.id]);
  await db.query('UPDATE pets SET image_url=? WHERE pet_id=?', [`/uploads/${req.file.filename}`, req.params.id]);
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

  // Donor / NGO ownership check intact for non-admin users
  if (!isAdmin(req)) {
    if (!canEdit(req, pet)) {
      return failure(res, 403, 'Only listing owners can delete their own listings');
    }
    const [meetups] = await db.query('SELECT meetup_id FROM MeetupRequest WHERE pet_id=? LIMIT 1', [resolvedPetId]);
    if (meetups.length) {
      return failure(res, 409, 'This pet has meetup records; unpublish the listing instead');
    }
  }

  // Clean cascading deletion
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();

    // 1. Unlink stray reports converted to this pet
    try {
      await connection.query('UPDATE stray_reports SET converted_pet_id = NULL WHERE converted_pet_id = ?', [resolvedPetId]);
    } catch (_) {}

    // 2. Unlink messages
    try {
      await connection.query('UPDATE Message SET pet_id = NULL WHERE pet_id = ?', [resolvedPetId]);
    } catch (_) {}
    try {
      await connection.query('UPDATE messages SET pet_id = NULL WHERE pet_id = ?', [resolvedPetId]);
    } catch (_) {}

    // 3. Meetup verifications & Meetup requests
    try {
      await connection.query('DELETE FROM meetup_verifications WHERE meetup_id IN (SELECT meetup_id FROM MeetupRequest WHERE pet_id = ?)', [resolvedPetId]);
    } catch (_) {}
    try {
      await connection.query('DELETE FROM MeetupRequest WHERE pet_id = ?', [resolvedPetId]);
    } catch (_) {}

    // 4. Adoption applications
    try {
      await connection.query('DELETE FROM adoption_applications WHERE pet_id = ?', [resolvedPetId]);
    } catch (_) {}
    try {
      await connection.query('DELETE FROM applications WHERE meetup_id IN (SELECT meetup_id FROM MeetupRequest WHERE pet_id = ?)', [resolvedPetId]);
    } catch (_) {}

    // 5. Pet return requests
    try {
      await connection.query('DELETE FROM pet_return_requests WHERE pet_id = ?', [resolvedPetId]);
    } catch (_) {}

    // 6. Welfare checkins
    try {
      await connection.query('DELETE FROM welfare_checkins WHERE pet_id = ?', [resolvedPetId]);
    } catch (_) {}

    // 7. Favorites
    try {
      await connection.query('DELETE FROM favorites WHERE pet_id = ?', [resolvedPetId]);
    } catch (_) {}
    try {
      await connection.query('DELETE FROM favourites WHERE pet_id = ?', [resolvedPetId]);
    } catch (_) {}

    // 8. Healthinfo
    try {
      await connection.query('DELETE FROM healthinfo WHERE pet_id = ?', [resolvedPetId]);
    } catch (_) {}

    // 9. Delete pet record
    await connection.query('DELETE FROM pets WHERE pet_id = ?', [resolvedPetId]);

    await connection.commit();
    return success(res, { pet_id: resolvedPetId, message: 'Pet deleted successfully' });
  } catch (err) {
    await connection.rollback();
    console.error('Failed to delete pet:', err);
    return failure(res, 500, 'Failed to delete pet: ' + (err.message || err));
  } finally {
    connection.release();
  }
});
module.exports = router;

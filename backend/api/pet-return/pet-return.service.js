const db = require('../../config/database').promise();
const logger = require('../../config/logger');
const { sendNotification, notifyAdmins } = require('../notification/notification.service');

/**
 * Append an entry to status_timeline JSON
 */
function appendTimeline(existingTimeline, status, actorRole, actorId, note) {
  let timeline = [];
  try {
    if (Array.isArray(existingTimeline)) {
      timeline = existingTimeline;
    } else if (typeof existingTimeline === 'string' && existingTimeline.trim()) {
      timeline = JSON.parse(existingTimeline);
    }
  } catch (_) {
    timeline = [];
  }

  timeline.push({
    status,
    actor_role: actorRole,
    actor_id: actorId,
    note: note || '',
    timestamp: new Date().toISOString()
  });

  return timeline;
}

/**
 * Verifies that the user is the recorded active adopter of the pet
 */
async function verifyAdopterOwnership(petId, userId) {
  const [pets] = await db.query('SELECT * FROM pets WHERE pet_id = ?', [petId]);
  if (!pets.length) {
    return { error: 'not_found', status: 404, message: 'Pet not found' };
  }
  const pet = pets[0];

  const isAdopted = pet.is_adopted === 1 || String(pet.status).toLowerCase() === 'adopted';
  if (!isAdopted) {
    return { error: 'not_adopted', status: 400, message: 'Only currently adopted pets can be returned or rehomed' };
  }

  // 1. Check adoptions table
  let adoptionRecord = null;
  const [adoptions] = await db.query(
    'SELECT * FROM adoptions WHERE pet_id = ? AND adopter_id = ? ORDER BY adoption_id DESC LIMIT 1',
    [petId, userId]
  );
  if (adoptions.length) {
    adoptionRecord = adoptions[0];
  }

  // 2. Check meetuprequest table
  let meetupRecord = null;
  if (!adoptionRecord) {
    const [meetups] = await db.query(
      `SELECT * FROM meetuprequest 
       WHERE pet_id = ? AND adopter_id = ? AND LOWER(status) IN ('completed', 'adopted')
       ORDER BY meetup_id DESC LIMIT 1`,
      [petId, userId]
    );
    if (meetups.length) {
      meetupRecord = meetups[0];
    }
  }

  // 3. Check adoption_applications table
  let appRecord = null;
  if (!adoptionRecord && !meetupRecord) {
    const [apps] = await db.query(
      `SELECT * FROM adoption_applications 
       WHERE pet_id = ? AND adopter_id = ? AND LOWER(status) IN ('completed', 'approved')
       ORDER BY application_id DESC LIMIT 1`,
      [petId, userId]
    );
    if (apps.length) {
      appRecord = apps[0];
    }
  }

  // 4. Check adoption_checkups table
  let checkupRecord = null;
  if (!adoptionRecord && !meetupRecord && !appRecord) {
    const [checkups] = await db.query(
      'SELECT * FROM adoption_checkups WHERE pet_id = ? AND adopter_id = ? ORDER BY id DESC LIMIT 1',
      [petId, userId]
    );
    if (checkups.length) {
      checkupRecord = checkups[0];
    }
  }

  const isAdopter = Boolean(adoptionRecord || meetupRecord || appRecord || checkupRecord);
  if (!isAdopter) {
    return { error: 'forbidden', status: 403, message: 'You are not the recorded adopter of this pet' };
  }

  const donorId =
    adoptionRecord?.donor_id ||
    meetupRecord?.donor_id ||
    appRecord?.donor_id ||
    pet.donor_id ||
    pet.user_id;

  // Resolve or create adoption_id
  let adoptionId = adoptionRecord?.adoption_id || null;
  if (!adoptionId) {
    try {
      const [ins] = await db.query(
        'INSERT INTO adoptions (pet_id, adopter_id, donor_id, meetup_id, status) VALUES (?, ?, ?, ?, "Completed")',
        [petId, userId, donorId, meetupRecord?.meetup_id || null]
      );
      adoptionId = ins.insertId;
    } catch (_) {
      adoptionId = meetupRecord?.meetup_id || appRecord?.application_id || null;
    }
  }

  return { pet, adopterId: userId, donorId, adoptionId };
}

/**
 * Checks for existing active return requests for a pet
 */
async function checkActiveRequest(petId) {
  const [rows] = await db.query(
    `SELECT request_id, status FROM pet_return_requests 
     WHERE pet_id = ? AND status NOT IN ('Completed', 'Rejected', 'Cancelled', 'Published')
     LIMIT 1`,
    [petId]
  );
  return rows[0] || null;
}

/**
 * Validates photo freshness for rehoming
 */
function checkPhotoFreshness(pet, photos, requestType) {
  if (requestType !== 'public_rehoming') {
    return { fresh: true };
  }

  const list = photos || [];
  const oldUrl = String(pet.image_url || '').trim().toLowerCase();

  for (const p of list) {
    const newUrl = String(p.photo_url || '').trim().toLowerCase();
    if (oldUrl && (newUrl === oldUrl || newUrl.endsWith(oldUrl) || oldUrl.endsWith(newUrl))) {
      return {
        fresh: false,
        message: 'Rehoming listings require fresh photos. Old pet listing photos cannot be reused.'
      };
    }
  }

  const hasRehomingPhoto = list.some((p) => p.photo_type === 'rehoming_listing');
  if (!hasRehomingPhoto) {
    return {
      fresh: false,
      message: 'At least 1 fresh photo of type rehoming_listing is required for public rehoming.'
    };
  }

  return { fresh: true };
}

/**
 * Submits a new Return to Donor or Public Rehoming request
 */
async function submitReturnRequest({ adopterId, petId, requestType, reason, description, additionalInfo, photos = [], listingData = null }) {
  // 1. Verify ownership
  const verifyResult = await verifyAdopterOwnership(petId, adopterId);
  if (verifyResult.error) {
    return verifyResult;
  }
  const { pet, donorId, adoptionId } = verifyResult;

  // 2. Check for active duplicate requests
  const activeReq = await checkActiveRequest(petId);
  if (activeReq) {
    return {
      error: 'conflict',
      status: 409,
      message: `An active return or rehoming request already exists for this pet (Status: ${activeReq.status})`
    };
  }

  // 3. For public rehoming, validate listing_data and photo freshness
  if (requestType === 'public_rehoming') {
    if (!listingData || typeof listingData !== 'object' || Object.keys(listingData).length === 0) {
      return {
        error: 'bad_request',
        status: 400,
        message: 'listing_data is required for public rehoming requests'
      };
    }

    const freshness = checkPhotoFreshness(pet, photos, requestType);
    if (!freshness.fresh) {
      return {
        error: 'bad_request',
        status: 400,
        message: freshness.message
      };
    }
  }

  // 4. Initial status & timeline
  const initialStatus = requestType === 'return_to_donor'
    ? 'Donor Confirmation Pending'
    : 'Rehoming Approval Pending';

  const timelineNote = requestType === 'return_to_donor'
    ? 'Return request submitted to original donor'
    : 'Public rehoming request submitted for admin review';

  const timeline = appendTimeline([], initialStatus, 'adopter', adopterId, timelineNote);

  // 5. DB insertions
  const [insertRes] = await db.query(
    `INSERT INTO pet_return_requests 
     (pet_id, original_adoption_id, current_adopter_id, original_donor_id, request_type, reason, description, additional_info, status, donor_response, status_timeline)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending', ?)`,
    [
      petId,
      adoptionId,
      adopterId,
      donorId,
      requestType,
      reason,
      description,
      additionalInfo || null,
      initialStatus,
      JSON.stringify(timeline)
    ]
  );
  const requestId = insertRes.insertId;

  // Mark pet with active return hold
  await db.query('UPDATE pets SET has_active_return = 1 WHERE pet_id = ?', [petId]);

  // Insert photos if any
  if (photos && photos.length > 0) {
    const photoValues = photos.map((p) => [requestId, p.photo_url, p.photo_type || (requestType === 'public_rehoming' ? 'rehoming_listing' : 'current_condition')]);
    await db.query(
      'INSERT INTO return_request_photos (request_id, photo_url, photo_type) VALUES ?',
      [photoValues]
    );
  }

  // If public rehoming, insert draft rehoming_listings
  if (requestType === 'public_rehoming') {
    await db.query(
      `INSERT INTO rehoming_listings 
       (request_id, pet_id, previous_adopter_id, original_donor_id, listing_data, listing_status)
       VALUES (?, ?, ?, ?, ?, 'Pending Review')`,
      [requestId, petId, adopterId, donorId, JSON.stringify(listingData)]
    );
  }

  // 6. Role-Scoped Notifications
  // Notify Admins
  notifyAdmins({
    title: 'New Pet Return/Rehoming Request',
    message: `Adopter submitted a ${requestType === 'return_to_donor' ? 'Return to Donor' : 'Public Rehoming'} request for pet #${petId}.`,
    type: 'RETURN_REQUEST',
    referenceId: requestId,
    data: {
      return_request_id: requestId,
      pet_id: petId,
      request_type: requestType
    }
  }).catch(() => {});

  // Notify Donor
  sendNotification({
    userId: donorId,
    targetRole: 'donor',
    title: requestType === 'return_to_donor' ? 'Pet Return Request Received' : 'Pet Rehoming Notification',
    message: requestType === 'return_to_donor'
      ? `The adopter has requested to return ${pet.name || 'your previously donated pet'}. Please review and respond.`
      : `Your previously donated pet ${pet.name || ''} has been submitted for public rehoming.`,
    type: 'RETURN_REQUEST',
    referenceId: requestId,
    data: {
      return_request_id: requestId,
      pet_id: petId,
      request_type: requestType
    }
  }).catch(() => {});

  // Fetch created request to return
  return await getRequestById(requestId);
}

/**
 * Gets a full request by ID with photos, listing draft, and pet details
 */
async function getRequestById(requestId) {
  const [rows] = await db.query(
    `SELECT r.*,
            p.name AS pet_name, p.category AS species, p.breed, p.age, p.gender,
            p.image_url AS pet_image, p.status AS pet_status, p.is_adopted, p.has_active_return,
            adopter.name AS adopter_name, adopter.email AS adopter_email, adopter.phone_number AS adopter_phone,
            adopter.profile_image AS adopter_profile_image,
            donor.name AS donor_name, donor.email AS donor_email, donor.phone_number AS donor_phone,
            donor.profile_image AS donor_profile_image
     FROM pet_return_requests r
     JOIN pets p ON p.pet_id = r.pet_id
     JOIN users adopter ON adopter.user_id = r.current_adopter_id
     JOIN users donor ON donor.user_id = r.original_donor_id
     WHERE r.request_id = ?`,
    [requestId]
  );

  if (!rows.length) return null;
  const reqItem = rows[0];

  // Photos
  const [photos] = await db.query(
    'SELECT photo_id, photo_url, photo_type, uploaded_at FROM return_request_photos WHERE request_id = ?',
    [requestId]
  );
  reqItem.photos = photos;

  // Rehoming listing if any
  const [rehoming] = await db.query(
    'SELECT * FROM rehoming_listings WHERE request_id = ? LIMIT 1',
    [requestId]
  );
  reqItem.rehoming_listing = rehoming[0] || null;

  // Parse JSON fields safely
  try {
    if (typeof reqItem.status_timeline === 'string') {
      reqItem.status_timeline = JSON.parse(reqItem.status_timeline);
    }
  } catch (_) {
    reqItem.status_timeline = [];
  }

  if (reqItem.rehoming_listing && typeof reqItem.rehoming_listing.listing_data === 'string') {
    try {
      reqItem.rehoming_listing.listing_data = JSON.parse(reqItem.rehoming_listing.listing_data);
    } catch (_) {}
  }

  reqItem.handover_confirmed_by_adopter = Boolean(reqItem.handover_confirmed_by_adopter);
  reqItem.handover_confirmed_by_receiver = Boolean(reqItem.handover_confirmed_by_receiver);
  reqItem.admin_handover_confirmation = Boolean(reqItem.admin_handover_confirmation);

  return reqItem;
}

/**
 * Adopter fetches all their return requests
 */
async function getAdopterRequests(adopterId) {
  const [rows] = await db.query(
    `SELECT r.*,
            p.name AS pet_name, p.category AS species, p.breed, p.age, p.gender,
            p.image_url AS pet_image, p.status AS pet_status,
            donor.name AS donor_name, donor.email AS donor_email
     FROM pet_return_requests r
     JOIN pets p ON p.pet_id = r.pet_id
     JOIN users donor ON donor.user_id = r.original_donor_id
     WHERE r.current_adopter_id = ?
     ORDER BY r.request_id DESC`,
    [adopterId]
  );

  const results = [];
  for (const r of rows) {
    const [photos] = await db.query(
      'SELECT photo_id, photo_url, photo_type, uploaded_at FROM return_request_photos WHERE request_id = ?',
      [r.request_id]
    );
    const [rehoming] = await db.query(
      'SELECT * FROM rehoming_listings WHERE request_id = ? LIMIT 1',
      [r.request_id]
    );

    try {
      if (typeof r.status_timeline === 'string') r.status_timeline = JSON.parse(r.status_timeline);
    } catch (_) {
      r.status_timeline = [];
    }

    let rehomingObj = rehoming[0] || null;
    if (rehomingObj && typeof rehomingObj.listing_data === 'string') {
      try {
        rehomingObj.listing_data = JSON.parse(rehomingObj.listing_data);
      } catch (_) {}
    }

    results.push({
      ...r,
      photos,
      rehoming_listing: rehomingObj
    });
  }
  return results;
}

/**
 * Adopter updates listing info when status is 'Listing Information Required'
 */
async function updateListingInfo({ requestId, adopterId, listingData, photos = [] }) {
  const reqItem = await getRequestById(requestId);
  if (!reqItem) {
    return { error: 'not_found', status: 404, message: 'Request not found' };
  }
  if (String(reqItem.current_adopter_id) !== String(adopterId)) {
    return { error: 'forbidden', status: 403, message: 'Only the adopter can update listing information' };
  }
  if (reqItem.status !== 'Listing Information Required') {
    return {
      error: 'bad_request',
      status: 400,
      message: `Listing info can only be updated when status is 'Listing Information Required' (Current status: ${reqItem.status})`
    };
  }

  const updatedTimeline = appendTimeline(
    reqItem.status_timeline,
    'Rehoming Approval Pending',
    'adopter',
    adopterId,
    'Updated listing information and photos submitted by adopter'
  );

  // Update rehoming_listings
  await db.query(
    `UPDATE rehoming_listings 
     SET listing_data = ?, listing_status = 'Pending Review'
     WHERE request_id = ?`,
    [JSON.stringify(listingData), requestId]
  );

  // Insert any additional photos
  if (photos && photos.length > 0) {
    const photoValues = photos.map((p) => [requestId, p.photo_url, p.photo_type || 'rehoming_listing']);
    await db.query(
      'INSERT INTO return_request_photos (request_id, photo_url, photo_type) VALUES ?',
      [photoValues]
    );
  }

  // Update request status
  await db.query(
    'UPDATE pet_return_requests SET status = "Rehoming Approval Pending", status_timeline = ? WHERE request_id = ?',
    [JSON.stringify(updatedTimeline), requestId]
  );

  // Notify admin
  notifyAdmins({
    title: 'Rehoming Listing Info Updated',
    message: `Adopter provided updated listing information for request #${requestId}. Ready for review.`,
    type: 'pet_return',
    referenceId: requestId
  }).catch(() => {});

  return await getRequestById(requestId);
}

/**
 * Donor fetches all return requests where they are the original donor
 * STRICT PRIVACY: Strips all private adopter fields (no CNIC, proof of residence, private address)
 */
async function getDonorRequests(donorId) {
  const [rows] = await db.query(
    `SELECT r.*,
            p.name AS pet_name, p.category AS species, p.breed, p.age, p.gender,
            p.image_url AS pet_image, p.status AS pet_status,
            adopter.user_id AS adopter_id,
            adopter.name AS adopter_name,
            adopter.profile_image AS adopter_profile_image
     FROM pet_return_requests r
     JOIN pets p ON p.pet_id = r.pet_id
     JOIN users adopter ON adopter.user_id = r.current_adopter_id
     WHERE r.original_donor_id = ?
     ORDER BY r.request_id DESC`,
    [donorId]
  );

  const results = [];
  for (const r of rows) {
    const [photos] = await db.query(
      'SELECT photo_id, photo_url, photo_type, uploaded_at FROM return_request_photos WHERE request_id = ?',
      [r.request_id]
    );
    const [rehoming] = await db.query(
      'SELECT * FROM rehoming_listings WHERE request_id = ? LIMIT 1',
      [r.request_id]
    );

    try {
      if (typeof r.status_timeline === 'string') r.status_timeline = JSON.parse(r.status_timeline);
    } catch (_) {
      r.status_timeline = [];
    }

    let rehomingObj = rehoming[0] || null;
    if (rehomingObj && typeof rehomingObj.listing_data === 'string') {
      try {
        rehomingObj.listing_data = JSON.parse(rehomingObj.listing_data);
      } catch (_) {}
    }

    // Explicitly construct safe adopter object without any private fields
    const safeAdopter = {
      user_id: r.adopter_id,
      name: r.adopter_name,
      profile_image: r.adopter_profile_image
    };

    delete r.adopter_id;
    delete r.adopter_name;
    delete r.adopter_profile_image;

    results.push({
      ...r,
      adopter: safeAdopter,
      photos,
      rehoming_listing: rehomingObj
    });
  }
  return results;
}

/**
 * Donor accepts or declines a return request
 */
async function respondToReturnRequest({ requestId, donorId, response, note }) {
  const reqItem = await getRequestById(requestId);
  if (!reqItem) {
    return { error: 'not_found', status: 404, message: 'Request not found' };
  }
  if (String(reqItem.original_donor_id) !== String(donorId)) {
    return { error: 'forbidden', status: 403, message: 'Only the original donor can respond to this return request' };
  }
  if (reqItem.status !== 'Donor Confirmation Pending') {
    return {
      error: 'bad_request',
      status: 400,
      message: `Donor can only respond when status is 'Donor Confirmation Pending' (Current: ${reqItem.status})`
    };
  }

  const isAccepted = response.toLowerCase() === 'accepted' || response.toLowerCase() === 'accept';
  const newStatus = isAccepted ? 'Handover Pending' : 'Donor Declined';
  const donorResp = isAccepted ? 'accepted' : 'declined';
  const responseNote = note || null;

  const timelineNote = isAccepted
    ? `Donor accepted the return request. Note: ${responseNote || 'None'}`
    : `Donor declined the return request. Note: ${responseNote || 'None'}`;

  const updatedTimeline = appendTimeline(
    reqItem.status_timeline,
    newStatus,
    'donor',
    donorId,
    timelineNote
  );

  await db.query(
    `UPDATE pet_return_requests 
     SET status = ?, donor_response = ?, donor_response_note = ?, status_timeline = ?
     WHERE request_id = ?`,
    [newStatus, donorResp, responseNote, JSON.stringify(updatedTimeline), requestId]
  );

  // Notify Adopter
  sendNotification({
    userId: reqItem.current_adopter_id,
    targetRole: 'adopter',
    title: isAccepted ? 'Donor Accepted Return Request' : 'Donor Declined Return Request',
    message: isAccepted
      ? `The original donor accepted the return of ${reqItem.pet_name || 'your pet'}. Handover is now pending.`
      : `The original donor declined the return of ${reqItem.pet_name || 'your pet'}. Admin review will advise next options.`,
    type: 'RETURN_REQUEST',
    referenceId: requestId,
    data: {
      return_request_id: requestId,
      pet_id: reqItem.pet_id,
      status: newStatus
    }
  }).catch(() => {});

  // Notify Admin
  notifyAdmins({
    title: isAccepted ? 'Donor Accepted Return' : 'Donor Declined Return',
    message: `Donor ${isAccepted ? 'accepted' : 'declined'} return request #${requestId}. Status: ${newStatus}.`,
    type: 'pet_return',
    referenceId: requestId
  }).catch(() => {});

  return await getRequestById(requestId);
}

/**
 * Confirm physical handover (adopter, receiver/donor, or admin)
 */
async function confirmHandover({ requestId, user, photoUrl = null }) {
  const reqItem = await getRequestById(requestId);
  if (!reqItem) {
    return { error: 'not_found', status: 404, message: 'Request not found' };
  }

  const userId = user.id;
  const userRole = String(user.role || '').toLowerCase();
  const isAdopter = String(reqItem.current_adopter_id) === String(userId);
  const isReceiver = String(reqItem.original_donor_id) === String(userId);
  const isAdmin = userRole === 'admin';

  if (!isAdopter && !isReceiver && !isAdmin) {
    return { error: 'forbidden', status: 403, message: 'You are not authorized to confirm handover for this request' };
  }

  let updateFields = [];
  let updateValues = [];
  let note = '';

  if (isAdopter) {
    updateFields.push('handover_confirmed_by_adopter = TRUE');
    note = 'Physical handover confirmed by adopter';
  }
  if (isReceiver) {
    updateFields.push('handover_confirmed_by_receiver = TRUE');
    note = 'Physical handover confirmed by receiver (original donor)';
  }
  if (isAdmin) {
    updateFields.push('admin_handover_confirmation = TRUE');
    if (!isAdopter && !isReceiver) {
      updateFields.push('handover_confirmed_by_receiver = TRUE');
      note = 'Physical custody and handover verified by administrator';
    }
  }

  if (photoUrl) {
    await db.query(
      'INSERT INTO return_request_photos (request_id, photo_url, photo_type) VALUES (?, ?, "handover_proof")',
      [requestId, photoUrl]
    );
  }

  const updatedTimeline = appendTimeline(
    reqItem.status_timeline,
    reqItem.status,
    isAdmin ? 'admin' : (isAdopter ? 'adopter' : 'donor'),
    userId,
    note
  );

  updateFields.push('status_timeline = ?');
  updateValues.push(JSON.stringify(updatedTimeline));
  updateValues.push(requestId);

  await db.query(
    `UPDATE pet_return_requests SET ${updateFields.join(', ')} WHERE request_id = ?`,
    updateValues
  );

  // Notify other parties
  if (isAdopter) {
    sendNotification({
      userId: reqItem.original_donor_id,
      targetRole: 'donor',
      title: 'Adopter Confirmed Handover',
      message: `The adopter has confirmed physical handover for pet #${reqItem.pet_id}. Please confirm receipt.`,
      type: 'RETURN_REQUEST',
      referenceId: requestId,
      data: {
        return_request_id: requestId,
        pet_id: reqItem.pet_id
      }
    }).catch(() => {});
  } else if (isReceiver) {
    sendNotification({
      userId: reqItem.current_adopter_id,
      targetRole: 'adopter',
      title: 'Donor Confirmed Pet Receipt',
      message: `The donor has confirmed receiving pet #${reqItem.pet_id} back.`,
      type: 'RETURN_REQUEST',
      referenceId: requestId,
      data: {
        return_request_id: requestId,
        pet_id: reqItem.pet_id
      }
    }).catch(() => {});
  }

  return await getRequestById(requestId);
}

/**
 * Admin gets list of return requests with optional filtering
 */
async function getAdminRequests({ requestType, status, search }) {
  let query = `
    SELECT r.*,
           p.name AS pet_name, p.category AS species, p.breed, p.age, p.gender,
           p.image_url AS pet_image, p.status AS pet_status, p.is_adopted, p.has_active_return,
           adopter.name AS adopter_name, adopter.email AS adopter_email, adopter.phone_number AS adopter_phone,
           donor.name AS donor_name, donor.email AS donor_email, donor.phone_number AS donor_phone
    FROM pet_return_requests r
    JOIN pets p ON p.pet_id = r.pet_id
    JOIN users adopter ON adopter.user_id = r.current_adopter_id
    JOIN users donor ON donor.user_id = r.original_donor_id
    WHERE 1=1
  `;
  const params = [];

  if (requestType) {
    query += ' AND r.request_type = ?';
    params.push(requestType);
  }
  if (status) {
    query += ' AND r.status = ?';
    params.push(status);
  }
  if (search) {
    query += ' AND (p.name LIKE ? OR adopter.name LIKE ? OR donor.name LIKE ?)';
    const s = `%${search}%`;
    params.push(s, s, s);
  }

  query += ' ORDER BY r.request_id DESC';
  const [rows] = await db.query(query, params);

  const results = [];
  for (const r of rows) {
    const [photos] = await db.query(
      'SELECT photo_id, photo_url, photo_type, uploaded_at FROM return_request_photos WHERE request_id = ?',
      [r.request_id]
    );
    const [rehoming] = await db.query(
      'SELECT * FROM rehoming_listings WHERE request_id = ? LIMIT 1',
      [r.request_id]
    );

    try {
      if (typeof r.status_timeline === 'string') r.status_timeline = JSON.parse(r.status_timeline);
    } catch (_) {
      r.status_timeline = [];
    }

    let rehomingObj = rehoming[0] || null;
    if (rehomingObj && typeof rehomingObj.listing_data === 'string') {
      try {
        rehomingObj.listing_data = JSON.parse(rehomingObj.listing_data);
      } catch (_) {}
    }

    results.push({
      ...r,
      photos,
      rehoming_listing: rehomingObj
    });
  }
  return results;
}

/**
 * Admin reviews request with strict state transitions
 */
async function adminReview({ requestId, adminId, action, notes, reason }) {
  const reqItem = await getRequestById(requestId);
  if (!reqItem) {
    return { error: 'not_found', status: 404, message: 'Request not found' };
  }

  const currentStatus = reqItem.status;
  const normAction = action.toLowerCase();
  const adminNotes = notes || reason || '';

  let nextStatus = null;
  let rehomingStatusUpdate = null;
  let timelineNote = '';

  if (normAction === 'approve') {
    // Approve
    if (reqItem.request_type === 'return_to_donor') {
      if (!['Under Review', 'Pending', 'Donor Accepted'].includes(currentStatus)) {
        return {
          error: 'bad_request',
          status: 400,
          message: `Cannot approve return request in current status '${currentStatus}'`
        };
      }
      nextStatus = 'Handover Pending';
      timelineNote = `Admin approved return request. Handover pending. ${adminNotes}`;
    } else {
      // public_rehoming
      if (!['Rehoming Approval Pending', 'Under Review', 'Pending'].includes(currentStatus)) {
        return {
          error: 'bad_request',
          status: 400,
          message: `Cannot approve rehoming request in current status '${currentStatus}'`
        };
      }
      nextStatus = 'Approved for Publication';
      rehomingStatusUpdate = 'Approved for Publication';
      timelineNote = `Admin approved rehoming request for publication. ${adminNotes}`;
    }
  } else if (normAction === 'reject') {
    if (['Completed', 'Published', 'Rejected', 'Cancelled'].includes(currentStatus)) {
      return {
        error: 'bad_request',
        status: 400,
        message: `Cannot reject request in terminal status '${currentStatus}'`
      };
    }
    nextStatus = 'Rejected';
    rehomingStatusUpdate = 'Rejected';
    timelineNote = `Admin rejected request. Reason: ${adminNotes || 'Unspecified'}`;

    // Release pet return hold
    await db.query('UPDATE pets SET has_active_return = 0 WHERE pet_id = ?', [reqItem.pet_id]);
  } else if (normAction === 'request_more_info' || normAction === 'request more information') {
    if (!['Rehoming Approval Pending', 'Under Review', 'Pending', 'Approved for Publication'].includes(currentStatus)) {
      return {
        error: 'bad_request',
        status: 400,
        message: `Cannot request more information from status '${currentStatus}'`
      };
    }
    nextStatus = 'Listing Information Required';
    rehomingStatusUpdate = 'More Info Requested';
    timelineNote = `Admin requested more information. Notes: ${adminNotes}`;
  } else if (normAction === 'offer_public_rehoming' || normAction === 'convert_to_rehoming') {
    if (currentStatus !== 'Donor Declined') {
      return {
        error: 'bad_request',
        status: 400,
        message: `Public rehoming can only be offered after donor has declined (Current: '${currentStatus}')`
      };
    }
    nextStatus = 'Listing Information Required';
    timelineNote = `Admin offered Public Rehoming after Donor Declined. Listing info requested. ${adminNotes}`;

    // Update request_type to public_rehoming and create draft rehoming_listings if not present
    await db.query(
      'UPDATE pet_return_requests SET request_type = "public_rehoming" WHERE request_id = ?',
      [requestId]
    );

    const [existingRehoming] = await db.query(
      'SELECT rehoming_id FROM rehoming_listings WHERE request_id = ?',
      [requestId]
    );
    if (!existingRehoming.length) {
      const defaultListingData = {
        pet_name: reqItem.pet_name,
        animal_type: reqItem.species,
        breed: reqItem.breed,
        age: reqItem.age,
        gender: reqItem.gender,
        description: reqItem.description
      };
      await db.query(
        `INSERT INTO rehoming_listings 
         (request_id, pet_id, previous_adopter_id, original_donor_id, listing_data, listing_status)
         VALUES (?, ?, ?, ?, ?, 'More Info Requested')`,
        [requestId, reqItem.pet_id, reqItem.current_adopter_id, reqItem.original_donor_id, JSON.stringify(defaultListingData)]
      );
    } else {
      rehomingStatusUpdate = 'More Info Requested';
    }
  } else {
    return {
      error: 'bad_request',
      status: 400,
      message: `Invalid review action: '${action}'`
    };
  }

  const updatedTimeline = appendTimeline(
    reqItem.status_timeline,
    nextStatus,
    'admin',
    adminId,
    timelineNote
  );

  await db.query(
    'UPDATE pet_return_requests SET status = ?, admin_notes = ?, status_timeline = ? WHERE request_id = ?',
    [nextStatus, adminNotes, JSON.stringify(updatedTimeline), requestId]
  );

  if (rehomingStatusUpdate) {
    await db.query(
      'UPDATE rehoming_listings SET listing_status = ? WHERE request_id = ?',
      [rehomingStatusUpdate, requestId]
    );
  }

  // Role-Scoped Notifications
  sendNotification({
    userId: reqItem.current_adopter_id,
    targetRole: 'adopter',
    title: `Pet Return Request Update: ${nextStatus}`,
    message: timelineNote,
    type: 'pet_return',
    referenceId: requestId
  }).catch(() => {});

  return await getRequestById(requestId);
}

/**
 * Admin finalizes the return or rehoming request inside a MySQL transaction
 */
async function finalizeRequest({ requestId, adminId, body = {} }) {
  const reqItem = await getRequestById(requestId);
  if (!reqItem) {
    return { error: 'not_found', status: 404, message: 'Request not found' };
  }

  if (['Completed', 'Published', 'Rejected', 'Cancelled'].includes(reqItem.status)) {
    return {
      error: 'bad_request',
      status: 400,
      message: `Request is already in terminal state '${reqItem.status}'`
    };
  }

  // Handover confirmation gating check
  const adopterConfirmed = Boolean(reqItem.handover_confirmed_by_adopter || body.handover_confirmed_by_adopter);
  const receiverConfirmed = Boolean(
    reqItem.handover_confirmed_by_receiver ||
    body.handover_confirmed_by_receiver ||
    body.admin_physical_custody
  );
  const adminConfirmed = Boolean(
    reqItem.admin_handover_confirmation ||
    body.admin_handover_confirmation !== false
  );

  if (!adopterConfirmed || !receiverConfirmed || !adminConfirmed) {
    return {
      error: 'bad_request',
      status: 400,
      message: 'Handover must be confirmed by both adopter and receiver (or Admin physical custody) and verified by Admin before finalization'
    };
  }

  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();

    let newPetId = null;
    let nextStatus = '';
    let timelineNote = '';

    if (reqItem.request_type === 'return_to_donor') {
      nextStatus = 'Completed';
      timelineNote = 'Pet return to original donor finalized. Ownership restored to original donor.';

      // Restore pet to original donor without duplicating listing
      await conn.query(
        `UPDATE pets 
         SET donor_id = ?, user_id = ?, status = 'available', is_adopted = 0, has_active_return = 0
         WHERE pet_id = ?`,
        [reqItem.original_donor_id, reqItem.original_donor_id, reqItem.pet_id]
      );

      // Update request status
      const updatedTimeline = appendTimeline(
        reqItem.status_timeline,
        nextStatus,
        'admin',
        adminId,
        timelineNote
      );

      await conn.query(
        `UPDATE pet_return_requests 
         SET status = ?, handover_confirmed_by_adopter = TRUE, handover_confirmed_by_receiver = TRUE,
             admin_handover_confirmation = TRUE, completed_at = NOW(), status_timeline = ?
         WHERE request_id = ?`,
        [nextStatus, JSON.stringify(updatedTimeline), requestId]
      );

      // Update adoptions table if exists
      try {
        await conn.query(
          'UPDATE adoptions SET status = "Returned" WHERE pet_id = ? AND adopter_id = ?',
          [reqItem.pet_id, reqItem.current_adopter_id]
        );
      } catch (_) {}

    } else {
      // public_rehoming
      nextStatus = 'Published';
      timelineNote = 'Public rehoming finalized and published. New pet listing created.';

      const listing = reqItem.rehoming_listing;
      const listingData = listing?.listing_data || {};

      // Determine fresh photo for new listing
      const freshPhotos = (reqItem.photos || []).filter((p) => p.photo_type === 'rehoming_listing');
      const newImageUrl = freshPhotos[0]?.photo_url || reqItem.photos[0]?.photo_url || reqItem.pet_image;

      // Create new pets listing linked to original pet history
      const [newPetRes] = await conn.query(
        `INSERT INTO pets 
         (name, category, breed, age, gender, description, image_url, donor_id, user_id, type_id, breed_id, status, is_approved, is_live, is_adopted, is_rehoming, previous_pet_id, has_active_return, care_profile)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'available', 'Approved', 1, 0, 1, ?, 0, ?)`,
        [
          listingData.pet_name || reqItem.pet_name,
          listingData.animal_type || listingData.category || reqItem.species || 'dog',
          listingData.breed || reqItem.breed || 'Mixed',
          listingData.age || reqItem.age || 'Unknown',
          listingData.gender || reqItem.gender || 'Unknown',
          listingData.description || reqItem.description || '',
          newImageUrl,
          reqItem.original_donor_id,
          reqItem.original_donor_id,
          reqItem.type_id || 1,
          reqItem.breed_id || null,
          reqItem.pet_id,
          JSON.stringify({
            health_info: listingData.health_info || '',
            vaccination_info: listingData.vaccination_info || '',
            behavior_temperament: listingData.behavior_temperament || '',
            current_location: listingData.current_location || '',
            adoption_requirements: listingData.adoption_requirements || ''
          })
        ]
      );
      newPetId = newPetRes.insertId;

      // Update rehoming_listings
      await conn.query(
        `UPDATE rehoming_listings 
         SET new_pet_id = ?, listing_status = 'Published', published_at = NOW(), admin_approved_by = ?
         WHERE request_id = ?`,
        [newPetId, adminId, requestId]
      );

      // Release active return hold on original pet
      await conn.query(
        'UPDATE pets SET has_active_return = 0 WHERE pet_id = ?',
        [reqItem.pet_id]
      );

      // Update request status
      const updatedTimeline = appendTimeline(
        reqItem.status_timeline,
        nextStatus,
        'admin',
        adminId,
        `${timelineNote} New Pet ID: ${newPetId}`
      );

      await conn.query(
        `UPDATE pet_return_requests 
         SET status = ?, handover_confirmed_by_adopter = TRUE, handover_confirmed_by_receiver = TRUE,
             admin_handover_confirmation = TRUE, completed_at = NOW(), status_timeline = ?
         WHERE request_id = ?`,
        [nextStatus, JSON.stringify(updatedTimeline), requestId]
      );
    }

    await conn.commit();

    // Role-Scoped Notifications
    if (reqItem.request_type === 'return_to_donor') {
      sendNotification({
        userId: reqItem.current_adopter_id,
        targetRole: 'adopter',
        title: 'Pet Return Finalized',
        message: `The return of ${reqItem.pet_name || 'the pet'} to the original donor has been finalized.`,
        type: 'pet_return',
        referenceId: requestId
      }).catch(() => {});

      sendNotification({
        userId: reqItem.original_donor_id,
        targetRole: 'donor',
        title: 'Pet Return Finalized',
        message: `The return of ${reqItem.pet_name || 'the pet'} is complete. The pet is back under your ownership.`,
        type: 'pet_return',
        referenceId: requestId
      }).catch(() => {});
    } else {
      const petName = reqItem.pet_name || 'Pet';
      sendNotification({
        userId: reqItem.current_adopter_id,
        targetRole: 'adopter',
        title: 'Rehoming Listing Published! 🐾',
        message: `The rehoming listing for ${petName} has been officially published (New Pet #${newPetId}).`,
        type: 'pet_return',
        referenceId: newPetId
      }).catch(() => {});

      sendNotification({
        userId: reqItem.original_donor_id,
        targetRole: 'donor',
        title: 'Rehoming Listing Published! 🐾',
        message: `Your previously donated pet ${petName} is now published for rehoming (New Pet #${newPetId}, labeled as rehoming).`,
        type: 'pet_return',
        referenceId: newPetId
      }).catch(() => {});
    }

    return await getRequestById(requestId);
  } catch (err) {
    await conn.rollback();
    logger.error('Error during finalizeRequest transaction:', err);
    throw err;
  } finally {
    conn.release();
  }
}

/**
 * Donor fetches all previously donated pets with their adoption and rehoming history timeline
 */
async function getDonorPreviouslyDonatedPets(donorId) {
  const [pets] = await db.query(
    `SELECT p.* FROM pets p 
     WHERE (p.donor_id = ? OR p.user_id = ?) 
       AND (p.is_adopted = 1 
            OR p.is_rehoming = 1 
            OR p.has_active_return = 1 
            OR p.pet_id IN (SELECT pet_id FROM pet_return_requests WHERE original_donor_id = ?)
            OR p.pet_id IN (SELECT pet_id FROM adoptions WHERE donor_id = ?)
            OR p.pet_id IN (SELECT pet_id FROM meetuprequest WHERE donor_id = ? AND LOWER(status) IN ('completed', 'adopted')))
     ORDER BY p.pet_id DESC`,
    [donorId, donorId, donorId, donorId, donorId]
  );

  const list = [];
  for (const pet of pets) {
    const [adoptions] = await db.query(
      `SELECT a.adoption_id, a.pet_id, a.status, a.created_at,
              u.user_id AS adopter_id, u.name AS adopter_name, u.profile_image AS adopter_profile_image
       FROM adoptions a
       JOIN users u ON u.user_id = a.adopter_id
       WHERE a.pet_id = ?
       ORDER BY a.adoption_id DESC`,
      [pet.pet_id]
    );

    const [returns] = await db.query(
      `SELECT r.*,
              u.user_id AS adopter_id, u.name AS adopter_name, u.profile_image AS adopter_profile_image
       FROM pet_return_requests r
       JOIN users u ON u.user_id = r.current_adopter_id
       WHERE r.pet_id = ?
       ORDER BY r.request_id DESC`,
      [pet.pet_id]
    );

    const formattedReturns = [];
    for (const r of returns) {
      const [photos] = await db.query(
        'SELECT photo_id, photo_url, photo_type, uploaded_at FROM return_request_photos WHERE request_id = ?',
        [r.request_id]
      );
      const [rehoming] = await db.query(
        'SELECT * FROM rehoming_listings WHERE request_id = ? LIMIT 1',
        [r.request_id]
      );
      try {
        if (typeof r.status_timeline === 'string') r.status_timeline = JSON.parse(r.status_timeline);
      } catch (_) {
        r.status_timeline = [];
      }
      let rehomingObj = rehoming[0] || null;
      if (rehomingObj && typeof rehomingObj.listing_data === 'string') {
        try {
          rehomingObj.listing_data = JSON.parse(rehomingObj.listing_data);
        } catch (_) {}
      }

      const safeAdopter = {
        user_id: r.adopter_id,
        name: r.adopter_name,
        profile_image: r.adopter_profile_image
      };
      delete r.adopter_id;
      delete r.adopter_name;
      delete r.adopter_profile_image;

      formattedReturns.push({
        ...r,
        adopter: safeAdopter,
        photos,
        rehoming_listing: rehomingObj
      });
    }

    const [rehomedPets] = await db.query(
      'SELECT pet_id, name, image_url, status, is_approved, is_live, is_adopted FROM pets WHERE previous_pet_id = ? LIMIT 1',
      [pet.pet_id]
    );

    list.push({
      pet_id: pet.pet_id,
      name: pet.name,
      species: pet.category,
      breed: pet.breed,
      age: pet.age,
      gender: pet.gender,
      image_url: pet.image_url,
      status: pet.status,
      is_adopted: pet.is_adopted,
      is_rehoming: pet.is_rehoming,
      previous_pet_id: pet.previous_pet_id,
      has_active_return: pet.has_active_return,
      created_at: pet.created_at,
      adoptions: adoptions.map(a => ({
        adoption_id: a.adoption_id,
        status: a.status,
        created_at: a.created_at,
        adopter: {
          user_id: a.adopter_id,
          name: a.adopter_name,
          profile_image: a.adopter_profile_image
        }
      })),
      return_requests: formattedReturns,
      rehoming_pet: rehomedPets[0] || null
    });
  }

  return list;
}

module.exports = {
  verifyAdopterOwnership,
  checkActiveRequest,
  checkPhotoFreshness,
  submitReturnRequest,
  getRequestById,
  getAdopterRequests,
  updateListingInfo,
  getDonorRequests,
  getDonorPreviouslyDonatedPets,
  respondToReturnRequest,
  confirmHandover,
  getAdminRequests,
  adminReview,
  finalizeRequest
};

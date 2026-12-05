const { test } = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');
const app = require('../app');
const db = require('../config/database').promise();
const { setupPetReturnTables } = require('../api/pet-return/pet-return.setup');

test('Pet Return & Rehoming Workflow - Complete 16-Scenario Automated Test Suite', async (t) => {
  await setupPetReturnTables();

  const server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;

  const cleanup = async () => {
    server.close();
  };

  if (typeof t.after === 'function') {
    t.after(cleanup);
  } else {
    process.once('exit', () => server.close());
  }

  // Setup test users: donor, adopter, anotherAdopter, admin
  const timestamp = Date.now();
  const donorEmail = `donor_${timestamp}@example.com`;
  const adopterEmail = `adopter_${timestamp}@example.com`;
  const otherAdopterEmail = `other_${timestamp}@example.com`;
  const adminEmail = `admin_${timestamp}@example.com`;

  const [dRes] = await db.query(
    "INSERT INTO users (email, name, role, password) VALUES (?, 'Original Donor', 'Donor', 'pass123')",
    [donorEmail]
  );
  const donorId = dRes.insertId;

  const [aRes] = await db.query(
    "INSERT INTO users (email, name, role, password) VALUES (?, 'Adoptive Parent', 'Adopter', 'pass123')",
    [adopterEmail]
  );
  const adopterId = aRes.insertId;

  const [oRes] = await db.query(
    "INSERT INTO users (email, name, role, password) VALUES (?, 'Other Adopter', 'Adopter', 'pass123')",
    [otherAdopterEmail]
  );
  const otherAdopterId = oRes.insertId;

  const [admRes] = await db.query(
    "INSERT INTO users (email, name, role, password) VALUES (?, 'Platform Admin', 'Admin', 'pass123')",
    [adminEmail]
  );
  const adminId = admRes.insertId;

  // Add user_verifications with private details for adopter
  await db.query(
    `INSERT INTO user_verifications (user_id, address, cnic_number, cnic_pic, proof_of_residence, verification_status)
     VALUES (?, '123 Private Street, Lahore', '35201-1234567-1', 'uploads/cnic_front.jpg', 'uploads/utility_bill.jpg', 'Approved')
     ON DUPLICATE KEY UPDATE verification_status='Approved'`,
    [adopterId]
  );

  const donorToken = jwt.sign({ id: donorId, role: 'Donor', email: donorEmail }, process.env.ACCESS_TOKEN_SECRET, { expiresIn: '1h' });
  const adopterToken = jwt.sign({ id: adopterId, role: 'Adopter', email: adopterEmail }, process.env.ACCESS_TOKEN_SECRET, { expiresIn: '1h' });
  const otherAdopterToken = jwt.sign({ id: otherAdopterId, role: 'Adopter', email: otherAdopterEmail }, process.env.ACCESS_TOKEN_SECRET, { expiresIn: '1h' });
  const adminToken = jwt.sign({ id: adminId, role: 'Admin', email: adminEmail }, process.env.ACCESS_TOKEN_SECRET, { expiresIn: '1h' });

  // Create an adopted test pet
  const [petRes] = await db.query(
    `INSERT INTO pets (name, category, breed, age, gender, description, image_url, status, is_adopted, user_id, donor_id, is_approved, is_live, type_id)
     VALUES ('Max', 'dog', 'Golden Retriever', '3', 'Male', 'Playful dog', 'uploads/original_max.jpg', 'adopted', 1, ?, ?, 'Approved', 1, 1)`,
    [donorId, donorId]
  );
  const petId = petRes.insertId;

  // Record completed adoption in adoptions and meetuprequest
  const [adoptRes] = await db.query(
    `INSERT INTO adoptions (pet_id, adopter_id, donor_id, status)
     VALUES (?, ?, ?, 'Completed')`,
    [petId, adopterId, donorId]
  );
  const adoptionId = adoptRes.insertId;

  await db.query(
    `INSERT INTO meetuprequest (pet_id, donor_id, adopter_id, status, is_accepted_by_donor, is_accepted_by_adopter)
     VALUES (?, ?, ?, 'completed', 1, 1)`,
    [petId, donorId, adopterId]
  );

  // Create another pet that is NOT adopted
  const [unadoptedPetRes] = await db.query(
    `INSERT INTO pets (name, category, breed, age, gender, description, image_url, status, is_adopted, user_id, donor_id, is_approved, is_live, type_id)
     VALUES ('Bella', 'cat', 'Persian', '1', 'Female', 'Calm kitten', 'uploads/bella.jpg', 'available', 0, ?, ?, 'Approved', 1, 2)`,
    [donorId, donorId]
  );
  const unadoptedPetId = unadoptedPetRes.insertId;

  // -------------------------------------------------------------
  // Scenario 1: Non-adopter cannot submit return request (403)
  // -------------------------------------------------------------
  await t.test('Scenario 1: Non-adopter cannot submit return request for another person pet (403)', async () => {
    const res = await fetch(`${base}/api/pet-returns`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${otherAdopterToken}`
      },
      body: JSON.stringify({
        pet_id: petId,
        request_type: 'return_to_donor',
        reason: 'Unable to care for the pet',
        description: 'Trying to return someone else pet'
      })
    });
    const body = await res.json();
    assert.equal(res.status, 403);
    assert.equal(body.success, false);
    assert.match(body.message, /not the recorded adopter/i);
  });

  // -------------------------------------------------------------
  // Scenario 2: Unadopted pet cannot have return request submitted (400)
  // -------------------------------------------------------------
  await t.test('Scenario 2: Unadopted pet cannot have a return request submitted (400)', async () => {
    const res = await fetch(`${base}/api/pet-returns`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adopterToken}`
      },
      body: JSON.stringify({
        pet_id: unadoptedPetId,
        request_type: 'return_to_donor',
        reason: 'Unable to care for the pet',
        description: 'Returning unadopted pet'
      })
    });
    const body = await res.json();
    assert.equal(res.status, 400);
    assert.equal(body.success, false);
    assert.match(body.message, /only currently adopted pets/i);
  });

  // -------------------------------------------------------------
  // Scenario 3: Rehoming photo freshness check: old pet photo URL rejected (400)
  // -------------------------------------------------------------
  await t.test('Scenario 3: Photo freshness rule rejects reused old pet listing photos for rehoming (400)', async () => {
    const res = await fetch(`${base}/api/pet-returns`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adopterToken}`
      },
      body: JSON.stringify({
        pet_id: petId,
        request_type: 'public_rehoming',
        reason: 'Family circumstances',
        description: 'Rehoming Max',
        listing_data: {
          pet_name: 'Max',
          animal_type: 'dog',
          breed: 'Golden Retriever',
          age: '3',
          gender: 'Male',
          description: 'Friendly Golden Retriever'
        },
        photos: [
          {
            photo_url: 'uploads/original_max.jpg', // REUSED OLD URL
            photo_type: 'rehoming_listing'
          }
        ]
      })
    });
    const body = await res.json();
    assert.equal(res.status, 400);
    assert.equal(body.success, false);
    assert.match(body.message, /fresh photos/i);
  });

  // -------------------------------------------------------------
  // Scenario 4: Valid Return to Donor Request Creation
  // -------------------------------------------------------------
  let returnRequestId = null;
  await t.test('Scenario 4: Valid return_to_donor request created with hold and notifications', async () => {
    const res = await fetch(`${base}/api/pet-returns`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adopterToken}`
      },
      body: JSON.stringify({
        pet_id: petId,
        request_type: 'return_to_donor',
        reason: 'Unable to care for the pet',
        description: 'Relocating abroad soon and unable to take pet along',
        additional_info: 'Vet vaccination records up to date',
        photos: [
          {
            photo_url: 'uploads/current_condition_max.jpg',
            photo_type: 'current_condition'
          }
        ]
      })
    });
    const body = await res.json();
    assert.equal(res.status, 201);
    assert.equal(body.success, true);
    assert.equal(body.data.status, 'Donor Confirmation Pending');
    assert.equal(body.data.request_type, 'return_to_donor');
    assert.equal(String(body.data.original_donor_id), String(donorId));
    returnRequestId = Number(body.data.request_id);

    // Verify pet has active return hold
    const [petCheck] = await db.query('SELECT has_active_return, status FROM pets WHERE pet_id = ?', [petId]);
    assert.equal(petCheck[0].has_active_return, 1);
    assert.equal(petCheck[0].status, 'adopted'); // Not changed to available

    // Verify notifications were dispatched to Donor and Admin
    const [donorNotifs] = await db.query(
      'SELECT * FROM notifications WHERE user_id = ? AND reference_id = ?',
      [donorId, returnRequestId]
    );
    assert.ok(donorNotifs.length >= 1);
    assert.equal(donorNotifs[0].target_role, 'donor');

    const [adminNotifs] = await db.query(
      'SELECT * FROM notifications WHERE user_id = ? AND reference_id = ?',
      [adminId, returnRequestId]
    );
    assert.ok(adminNotifs.length >= 1);
    assert.equal(adminNotifs[0].target_role, 'admin');
  });

  // -------------------------------------------------------------
  // Scenario 5: Duplicate active request deduplication (409)
  // -------------------------------------------------------------
  await t.test('Scenario 5: Active duplicate return request for the same pet is blocked (409)', async () => {
    const res = await fetch(`${base}/api/pet-returns`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adopterToken}`
      },
      body: JSON.stringify({
        pet_id: petId,
        request_type: 'return_to_donor',
        reason: 'Financial difficulties',
        description: 'Duplicate attempt'
      })
    });
    const body = await res.json();
    assert.equal(res.status, 409);
    assert.equal(body.success, false);
    assert.match(body.message, /already exists/i);
  });

  // -------------------------------------------------------------
  // Scenario 6: Active return hold guardrail for adoption applications
  // -------------------------------------------------------------
  await t.test('Scenario 6: Pet with active return hold cannot be applied for by new adopters (409)', async () => {
    const res = await fetch(`${base}/api/adoptions/apply`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${otherAdopterToken}`
      },
      body: JSON.stringify({
        pet_id: petId,
        profession: 'Software Engineer',
        reason: 'I want to adopt Max'
      })
    });
    const body = await res.json();
    assert.equal(res.status, 409);
    assert.equal(body.success, false);
  });

  // -------------------------------------------------------------
  // Scenario 7: Donor GET endpoint strips all private adopter fields
  // -------------------------------------------------------------
  await t.test('Scenario 7: Donor GET endpoint strips private adopter fields (privacy-safe)', async () => {
    const res = await fetch(`${base}/api/pet-returns/donor`, {
      headers: { Authorization: `Bearer ${donorToken}` }
    });
    const body = await res.json();
    assert.equal(res.status, 200);
    assert.equal(body.success, true);
    assert.ok(Array.isArray(body.data));
    const item = body.data.find((r) => r.request_id === returnRequestId);
    assert.ok(item, 'Request should appear for original donor');

    // PRIVACY AUDIT: Ensure NO CNIC, residence proof, or private address
    assert.equal(item.cnic_number, undefined);
    assert.equal(item.cnic_pic, undefined);
    assert.equal(item.cnic_back_pic, undefined);
    assert.equal(item.proof_of_residence, undefined);
    assert.equal(item.address, undefined);
    assert.equal(item.adopter.cnic_number, undefined);
    assert.equal(item.adopter.proof_of_residence, undefined);
    assert.equal(item.adopter.address, undefined);
    assert.equal(item.adopter.name, 'Adoptive Parent');
  });

  // -------------------------------------------------------------
  // Scenario 8: Donor accepts return -> status Handover Pending
  // -------------------------------------------------------------
  await t.test('Scenario 8: Donor response accepted transitions status to Handover Pending', async () => {
    const res = await fetch(`${base}/api/pet-returns/${returnRequestId}/donor-response`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`
      },
      body: JSON.stringify({
        response: 'accepted',
        note: 'I will gladly welcome Max back home.'
      })
    });
    const body = await res.json();
    assert.equal(res.status, 200);
    assert.equal(body.success, true);
    assert.equal(body.data.status, 'Handover Pending');
    assert.equal(body.data.donor_response, 'accepted');

    // Verify adopter notification
    const [adopterNotifs] = await db.query(
      'SELECT * FROM notifications WHERE user_id = ? AND reference_id = ? ORDER BY id DESC LIMIT 1',
      [adopterId, returnRequestId]
    );
    assert.ok(adopterNotifs.length >= 1);
    assert.match(adopterNotifs[0].title, /accepted/i);
    assert.equal(adopterNotifs[0].target_role, 'adopter');
  });

  // -------------------------------------------------------------
  // Scenario 9: Handover confirmation gating prevents early finalization (400)
  // -------------------------------------------------------------
  await t.test('Scenario 9: Admin finalize fails if physical handover is not confirmed (400)', async () => {
    const res = await fetch(`${base}/api/pet-returns/admin/${returnRequestId}/finalize`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`
      },
      body: JSON.stringify({
        admin_handover_confirmation: true
      })
    });
    const body = await res.json();
    assert.equal(res.status, 400);
    assert.equal(body.success, false);
    assert.match(body.message, /handover must be confirmed/i);
  });

  // -------------------------------------------------------------
  // Scenario 10: Handover confirmation by adopter and donor
  // -------------------------------------------------------------
  await t.test('Scenario 10: Adopter and Donor confirm physical handover', async () => {
    // Adopter confirms
    const res1 = await fetch(`${base}/api/pet-returns/${returnRequestId}/confirm-handover`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adopterToken}`
      },
      body: JSON.stringify({
        photo_url: 'uploads/handover_photo.jpg'
      })
    });
    const body1 = await res1.json();
    assert.equal(res1.status, 200);
    assert.equal(body1.data.handover_confirmed_by_adopter, true);

    // Donor confirms
    const res2 = await fetch(`${base}/api/pet-returns/${returnRequestId}/confirm-handover`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${donorToken}`
      }
    });
    const body2 = await res2.json();
    assert.equal(res2.status, 200);
    assert.equal(body2.data.handover_confirmed_by_receiver, true);
  });

  // -------------------------------------------------------------
  // Scenario 11: Finalize return_to_donor in MySQL transaction
  // -------------------------------------------------------------
  await t.test('Scenario 11: Finalize return_to_donor restores ownership without duplicate listing', async () => {
    const res = await fetch(`${base}/api/pet-returns/admin/${returnRequestId}/finalize`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`
      },
      body: JSON.stringify({
        admin_handover_confirmation: true
      })
    });
    const body = await res.json();
    assert.equal(res.status, 200);
    assert.equal(body.success, true);
    assert.equal(body.data.status, 'Completed');

    // Verify pet was restored to donor
    const [petCheck] = await db.query('SELECT user_id, donor_id, status, is_adopted, has_active_return FROM pets WHERE pet_id = ?', [petId]);
    assert.equal(petCheck[0].user_id, donorId);
    assert.equal(petCheck[0].donor_id, donorId);
    assert.equal(petCheck[0].is_adopted, 0);
    assert.equal(petCheck[0].has_active_return, 0);
    assert.equal(petCheck[0].status, 'available');
  });

  // -------------------------------------------------------------
  // Setup second pet for Public Rehoming & Admin State Transitions
  // -------------------------------------------------------------
  const [pet2Res] = await db.query(
    `INSERT INTO pets (name, category, breed, age, gender, description, image_url, status, is_adopted, user_id, donor_id, is_approved, is_live, type_id)
     VALUES ('Luna', 'dog', 'Husky', '2', 'Female', 'Energetic Husky', 'uploads/luna_old.jpg', 'adopted', 1, ?, ?, 'Approved', 1, 1)`,
    [donorId, donorId]
  );
  const pet2Id = pet2Res.insertId;

  await db.query(
    `INSERT INTO adoptions (pet_id, adopter_id, donor_id, status)
     VALUES (?, ?, ?, 'Completed')`,
    [pet2Id, adopterId, donorId]
  );

  let rehomingRequestId = null;

  // -------------------------------------------------------------
  // Scenario 12: Valid Public Rehoming request creation
  // -------------------------------------------------------------
  await t.test('Scenario 12: Valid public_rehoming creation with fresh photos and draft listing', async () => {
    const res = await fetch(`${base}/api/pet-returns`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adopterToken}`
      },
      body: JSON.stringify({
        pet_id: pet2Id,
        request_type: 'public_rehoming',
        reason: 'Housing restrictions',
        description: 'New apartment does not permit pets over 20 lbs',
        listing_data: {
          pet_name: 'Luna',
          animal_type: 'dog',
          breed: 'Husky',
          age: '2.5',
          gender: 'Female',
          description: 'Sweet energetic Siberian Husky. House-trained and loves running.',
          health_info: 'Spayed and fully vaccinated.',
          vaccination_info: 'Rabies, DHPP up to date',
          behavior_temperament: 'Friendly with adults, loves daily exercise',
          current_location: 'Lahore, Cantt',
          adoption_requirements: 'Fenced yard preferred, experienced dog owner'
        },
        photos: [
          {
            photo_url: 'uploads/luna_fresh_front_2026.jpg',
            photo_type: 'rehoming_listing'
          }
        ]
      })
    });
    const body = await res.json();
    assert.equal(res.status, 201);
    assert.equal(body.success, true);
    assert.equal(body.data.status, 'Rehoming Approval Pending');
    assert.ok(body.data.rehoming_listing);
    assert.equal(body.data.rehoming_listing.listing_status, 'Pending Review');
    rehomingRequestId = Number(body.data.request_id);
  });

  // -------------------------------------------------------------
  // Scenario 13: Admin review - Request More Information
  // -------------------------------------------------------------
  await t.test('Scenario 13: Admin review request_more_info moves status to Listing Information Required', async () => {
    const res = await fetch(`${base}/api/pet-returns/admin/${rehomingRequestId}/review`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`
      },
      body: JSON.stringify({
        action: 'request_more_info',
        admin_notes: 'Please attach recent vaccination certificate details and clarify leash training.'
      })
    });
    const body = await res.json();
    assert.equal(res.status, 200);
    assert.equal(body.success, true);
    assert.equal(body.data.status, 'Listing Information Required');
    assert.equal(body.data.rehoming_listing.listing_status, 'More Info Requested');
  });

  // -------------------------------------------------------------
  // Scenario 14: Adopter updates listing info & status moves back to Rehoming Approval Pending
  // -------------------------------------------------------------
  await t.test('Scenario 14: Adopter submits updated listing info/photos moving request back to Rehoming Approval Pending', async () => {
    const res = await fetch(`${base}/api/pet-returns/${rehomingRequestId}/listing-info`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adopterToken}`
      },
      body: JSON.stringify({
        listing_data: {
          pet_name: 'Luna',
          animal_type: 'dog',
          breed: 'Husky',
          age: '2.5',
          gender: 'Female',
          description: 'Sweet energetic Siberian Husky. Fully leash-trained and calm on walks.',
          health_info: 'Spayed, Rabies certificate attached, healthy teeth.',
          vaccination_info: 'DHPP booster given October 2026',
          behavior_temperament: 'Friendly with adults, loves daily exercise',
          current_location: 'Lahore, Cantt',
          adoption_requirements: 'Fenced yard preferred, experienced dog owner'
        },
        photos: [
          {
            photo_url: 'uploads/luna_vaccine_proof.jpg',
            photo_type: 'current_condition'
          }
        ]
      })
    });
    const body = await res.json();
    assert.equal(res.status, 200);
    assert.equal(body.success, true);
    assert.equal(body.data.status, 'Rehoming Approval Pending');
    assert.equal(body.data.rehoming_listing.listing_status, 'Pending Review');
  });

  // -------------------------------------------------------------
  // Scenario 15: Admin review - Invalid transition rejected (400)
  // -------------------------------------------------------------
  await t.test('Scenario 15: Admin review rejects invalid state transition (400)', async () => {
    // Attempting to offer public rehoming when status is NOT 'Donor Declined'
    const res = await fetch(`${base}/api/pet-returns/admin/${rehomingRequestId}/review`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`
      },
      body: JSON.stringify({
        action: 'offer_public_rehoming'
      })
    });
    const body = await res.json();
    assert.equal(res.status, 400);
    assert.equal(body.success, false);
  });

  // -------------------------------------------------------------
  // Scenario 16: Admin finalize public_rehoming publishes new pet listing
  // -------------------------------------------------------------
  await t.test('Scenario 16: Admin finalize public_rehoming publishes new listing linked to history', async () => {
    // 1. Admin approves for publication
    const revRes = await fetch(`${base}/api/pet-returns/admin/${rehomingRequestId}/review`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`
      },
      body: JSON.stringify({
        action: 'approve',
        admin_notes: 'All requirements verified. Approved for public rehoming.'
      })
    });
    const revBody = await revRes.json();
    assert.equal(revBody.data.status, 'Approved for Publication');

    // 2. Finalize with physical custody / handover confirmed
    const finRes = await fetch(`${base}/api/pet-returns/admin/${rehomingRequestId}/finalize`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`
      },
      body: JSON.stringify({
        admin_custody_override: true,
        final_notes: 'Public rehoming listing activated.'
      })
    });
    const finBody = await finRes.json();
    assert.equal(finRes.status, 200);
    assert.equal(finBody.success, true);
    assert.equal(finBody.data.status, 'Completed - Rehoming Listing Published');
    assert.ok(finBody.data.new_pet_id, 'new_pet_id must be populated');

    // 3. Verify new pet listing in database
    const [newPets] = await db.query('SELECT * FROM pets WHERE pet_id = ?', [finBody.data.new_pet_id]);
    assert.equal(newPets.length, 1);
    assert.equal(newPets[0].status, 'available');
    assert.equal(newPets[0].is_rehoming, 1);
    assert.equal(newPets[0].previous_pet_id, pet2Id);
  });
});

















































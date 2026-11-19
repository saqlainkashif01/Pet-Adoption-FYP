const pool = require('../../config/database').promise();
const { fileUrl } = require('../common/response');

function haversineDistanceKm(lat1, lon1, lat2, lon2) {
  const toRad = (x) => (x * Math.PI) / 180;
  const R = 6371; // Earth radius in km
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Number((R * c).toFixed(1));
}

function getCoords(req) {
  const rawLat = req?.query?.lat;
  const rawLng = req?.query?.lng;
  let lat = rawLat != null && rawLat !== '' ? Number.parseFloat(rawLat) : 31.5204;
  let lng = rawLng != null && rawLng !== '' ? Number.parseFloat(rawLng) : 74.3587;
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) {
    lat = 31.5204;
    lng = 74.3587;
  }
  return { lat, lng };
}

const select = `SELECT p.*, p.type_id AS animal_id,
  COALESCE(a.type_name, p.category) AS animal,
  COALESCE(b.breed_name, p.breed) AS breed, u.email AS user_email,
  COALESCE(NULLIF(u.name,''),NULLIF(d.name,''),'Pet owner') AS owner_name,
  COALESCE(NULLIF(p.location_label,''),NULLIF(d.location,''),'') AS location,
  u.role AS owner_role,
  COALESCE(u.org_name, u.organization_name) AS shelter_org_name,
  u.verification_status AS owner_verification_status
  FROM pets p LEFT JOIN animaltypes a ON a.type_id=p.type_id
  LEFT JOIN breeds b ON b.breed_id=p.breed_id
  LEFT JOIN users u ON u.user_id=COALESCE(p.user_id, p.donor_id)
  LEFT JOIN donors d ON d.donor_id=p.donor_id`;

function present(req, row) {
  if (!row) return row;
  const { parseProfile } = require('../recommendation/profile');
  const lat =
    row.latitude != null && row.latitude !== '' && Number.isFinite(Number(row.latitude))
      ? Number(row.latitude)
      : null;
  const lng =
    row.longitude != null && row.longitude !== '' && Number.isFinite(Number(row.longitude))
      ? Number(row.longitude)
      : null;

  let distanceKm = null;
  if (lat !== null && lng !== null) {
    const coords = getCoords(req);
    distanceKm = haversineDistanceKm(coords.lat, coords.lng, lat, lng);
  }

  const locationLabel = row.location_label || row.location || null;
  const ownerRole = String(row.owner_role || row.role || '').trim().toLowerCase();
  const isShelterListing = ownerRole === 'ngo' || Boolean(row.is_shelter_listing);
  const shelterName = isShelterListing
    ? (row.shelter_name || row.shelter_org_name || row.org_name || row.organization_name || row.owner_name || null)
    : null;
  const verificationStatus = String(row.owner_verification_status || row.verification_status || '').trim().toLowerCase();
  const shelterVerified = isShelterListing && ['verified', 'approved'].includes(verificationStatus);

  return {
    ...row,
    latitude: lat,
    longitude: lng,
    location_label: locationLabel,
    distance_km: distanceKm,
    care_profile: parseProfile(row.care_profile),
    recognition: parseProfile(row.recognition),
    image_url: fileUrl(req, row.image_url),
    image: fileUrl(req, row.image_url),
    is_shelter_listing: isShelterListing,
    shelter_name: shelterName,
    shelter_verified: shelterVerified,
  };
}

async function find(id) {
  const [rows] = await pool.query(`${select} WHERE p.pet_id=?`, [id]);
  return rows[0];
}

module.exports = { select, present, find, haversineDistanceKm, getCoords };

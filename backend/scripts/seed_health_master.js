const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../.env') });
const pool = require('../config/database');

// Animal type IDs in `animaltypes`:
// 1 = Dog, 2 = Cat, 3 = Bird, null = General / Small Pets (Rabbits, multi-species)

const VACCINATIONS = [
  // Core Dog Vaccines (animal_id: 1)
  { animal_id: 1, name: 'Rabies (1-Year & 3-Year)', description: 'Core legally required viral vaccine protecting dogs against rabies.' },
  { animal_id: 1, name: 'DHPP / DAPP (Distemper, Hepatitis, Parvovirus, Parainfluenza)', description: 'Core canine combination vaccine covering distemper, adenovirus-2, parvovirus, and parainfluenza.' },
  { animal_id: 1, name: 'Canine Parvovirus', description: 'Core immunization against severe, contagious canine parvovirus enteritis.' },
  { animal_id: 1, name: 'Canine Distemper', description: 'Core immunization against canine distemper virus affecting respiratory, GI, and nervous systems.' },
  { animal_id: 1, name: 'Bordetella (Kennel Cough)', description: 'Recommended vaccine for dogs in shelters, boarding, or social environments.' },
  { animal_id: 1, name: 'Leptospirosis', description: 'Protects against bacterial leptospirosis spread via standing water or wildlife.' },
  { animal_id: 1, name: 'Canine Influenza (H3N2 / H3N8)', description: 'Bivalent flu vaccine for dogs exposed to kennels, daycares, or group housing.' },
  { animal_id: 1, name: 'Lyme Disease (Borrelia burgdorferi)', description: 'Recommended for dogs in tick-endemic areas.' },

  // Core Cat Vaccines (animal_id: 2)
  { animal_id: 2, name: 'FVRCP (Rhinotracheitis, Calicivirus, Panleukopenia)', description: 'Core feline combination vaccine protecting against herpesvirus-1, calicivirus, and panleukopenia.' },
  { animal_id: 2, name: 'Feline Rabies', description: 'Core viral vaccine protecting cats against rabies.' },
  { animal_id: 2, name: 'FeLV (Feline Leukemia Virus)', description: 'Core for kittens and recommended for outdoor or multi-cat households.' },
  { animal_id: 2, name: 'FIV (Feline Immunodeficiency Virus)', description: 'Immunization record/status for Feline Immunodeficiency Virus where applicable.' },
  { animal_id: 2, name: 'Chlamydophila Felis', description: 'Protects against feline chlamydiosis causing conjunctivitis and upper respiratory signs.' },
  { animal_id: 2, name: 'Bordetella Bronchiseptica (Feline)', description: 'Protects shelter and multi-cat household cats from respiratory Bordetella infection.' },

  // Bird Vaccines (animal_id: 3)
  { animal_id: 3, name: 'Polyomavirus (Avian)', description: 'Recommended vaccine for psittacine birds to prevent avian polyomavirus.' },
  { animal_id: 3, name: "Pacheco's Disease (Avian Herpesvirus)", description: 'Protects parrots and companion birds in aviaries or rescue facilities.' },
  { animal_id: 3, name: 'Avian Pox', description: 'Protects susceptible companion and aviary birds against avian poxvirus.' },

  // Rabbits / Small Pets / General (animal_id: null)
  { animal_id: null, name: 'RHDV2 (Rabbit Hemorrhagic Disease)', description: 'Core vaccine for pet rabbits against Rabbit Hemorrhagic Disease Virus Type 2.' },
  { animal_id: null, name: 'Myxomatosis (Rabbit)', description: 'Protects rabbits against severe viral myxomatosis transmitted by fleas and mosquitoes.' },
  { animal_id: null, name: 'Deworming & Ectoparasite Prevention (Booster)', description: 'Routine broad-spectrum internal deworming and flea/tick/mite preventive booster.' },
];

const DISEASES = [
  // Dog-specific conditions (animal_id: 1)
  { animal_id: 1, name: 'Canine Parvovirus (Recovered)', description: 'Previously treated and recovered from canine parvovirus; monitor GI sensitivity.' },
  { animal_id: 1, name: 'Kennel Cough (Infectious Tracheobronchitis)', description: 'Contagious upper respiratory cough common in shelter dogs; usually self-limiting with care.' },
  { animal_id: 1, name: 'Tick Fever (Ehrlichiosis / Babesiosis)', description: 'Tick-borne blood parasite infection; requires completed antibiotic/antiprotozoal course.' },
  { animal_id: 1, name: 'Heartworm Positive', description: 'Dirofilaria immitis infection requiring staged veterinary treatment and exercise restriction.' },
  { animal_id: 1, name: 'Hypothyroidism', description: 'Underactive thyroid managed with daily oral thyroid hormone supplementation.' },
  { animal_id: 1, name: 'Epilepsy / Seizure Disorder', description: 'Recurrent seizure condition managed with long-term anticonvulsant medication.' },
  { animal_id: 1, name: 'Atopic Dermatitis (Skin Allergy)', description: 'Chronic environmental skin allergy managed with medicated baths or allergy therapy.' },

  // Cat-specific conditions (animal_id: 2)
  { animal_id: 2, name: 'Feline Panleukopenia (Recovered)', description: 'Survived feline distemper; cleared quarantine and stable for adoption.' },
  { animal_id: 2, name: 'FIV Positive (Feline Immunodeficiency Virus)', description: 'Indoor-only cat with FIV; can live a normal lifespan with routine vet care.' },
  { animal_id: 2, name: 'FeLV Positive (Feline Leukemia Virus)', description: 'Requires indoor-only placement as an only cat or with other FeLV+ cats.' },
  { animal_id: 2, name: 'Feline Lower Urinary Tract Disease (FLUTD)', description: 'Urinary tract inflammation/crystal history managed via prescription urinary diet and hydration.' },
  { animal_id: 2, name: 'Chronic Kidney Disease (CKD)', description: 'Progressive renal insufficiency managed with renal diet, hydration, and regular labs.' },
  { animal_id: 2, name: 'Asthma / Chronic Bronchitis', description: 'Airway inflammation managed with inhalers or low-dose corticosteroids and dust-free litter.' },
  { animal_id: 2, name: 'Chronic Gingivitis / Stomatitis', description: 'Persistent oral inflammation requiring dental monitoring or soft-food diet.' },

  // Bird-specific conditions (animal_id: 3)
  { animal_id: 3, name: 'Psittacosis (Avian Chlamydiosis)', description: 'Bacterial respiratory/systemic infection treated with avian-specific doxycycline protocol.' },
  { animal_id: 3, name: 'Feather Plucking / Folliculitis', description: 'Behavioral or dermatological feather loss requiring enrichment and avian vet follow-up.' },

  // General / Multi-species conditions (animal_id: null)
  { animal_id: null, name: 'Ringworm (Dermatophytosis)', description: 'Superficial fungal skin infection; treatable with topical and oral antifungals.' },
  { animal_id: null, name: 'Ear Mites (Otodectes)', description: 'Common parasitic ear infection causing itching and dark discharge; easily treated.' },
  { animal_id: null, name: 'Mange / Scabies', description: 'Mite-induced skin condition treated with antiparasitic medication and skin support.' },
  { animal_id: null, name: 'Diabetes Mellitus', description: 'Endocrine condition managed with consistent feeding schedule and insulin therapy.' },
  { animal_id: null, name: 'Heart Murmur / Cardiomyopathy', description: 'Cardiac condition requiring periodic echocardiograms and possible cardiac medication.' },
  { animal_id: null, name: 'Food Allergy / Sensitive Stomach', description: 'Dietary intolerance managed with limited-ingredient or hydrolyzed protein diet.' },
  { animal_id: null, name: 'Inflammatory Bowel Disease (IBD)', description: 'Chronic GI inflammation managed with hypoallergenic diet and anti-inflammatory care.' },
  { animal_id: null, name: 'Cataracts / Glaucoma', description: 'Ocular condition affecting lens clarity or eye pressure; needs periodic ophthalmic checks.' },
];

const DISABILITIES = [
  // Dog-specific disabilities (animal_id: 1)
  { animal_id: 1, name: 'Hip Dysplasia', description: 'Developmental hip joint laxity; benefits from joint supplements, weight control, and low-impact exercise.' },
  { animal_id: 1, name: 'Patellar Luxation', description: 'Kneecap instability causing intermittent skipping; mild cases managed conservatively.' },
  { animal_id: 1, name: 'Spinal Injury / IVDD', description: 'Intervertebral disc disease or spinal trauma requiring ramp access and controlled activity.' },
  { animal_id: 1, name: 'Hind-Leg Paralysis (Wheelchair Assisted)', description: 'Paralyzed rear limbs; mobile and active with a custom canine wheelchair and bladder care.' },

  // Cat-specific disabilities (animal_id: 2)
  { animal_id: 2, name: 'Cerebellar Hypoplasia (Wobbly Cat Syndrome)', description: 'Non-progressive balance/coordination condition; thrives indoors with padded surfaces.' },
  { animal_id: 2, name: 'Missing Tail / Tail Injury', description: 'Partial or full tail amputation; fully healed and adapts well to indoor life.' },

  // Bird-specific disabilities (animal_id: 3)
  { animal_id: 3, name: 'Clipped / Non-Flighted Wing Injury', description: 'Permanent wing injury preventing flight; requires low perches and ladder access.' },
  { animal_id: 3, name: 'Beak Deformity (Assisted Feeding)', description: 'Congenital or healed beak injury requiring soft/chopped diet and periodic beak trims.' },

  // General / Multi-species disabilities (animal_id: null)
  { animal_id: null, name: 'Blind (Both Eyes)', description: 'Complete vision loss; navigates confidently by scent, sound, and consistent furniture layout.' },
  { animal_id: null, name: 'Blind (One Eye / Partially Sighted)', description: 'Unilateral vision loss or low vision; adapts easily to home routines.' },
  { animal_id: null, name: 'Deaf (Both Ears)', description: 'Complete hearing loss; responds well to hand signals and visual cues.' },
  { animal_id: null, name: 'Deaf (One Ear / Hearing Impaired)', description: 'Partial hearing loss; benefits from gentle approach and visual cues.' },
  { animal_id: null, name: 'Deaf & Blind', description: 'Dual sensory loss; thrives in calm, predictable environments using touch and scent cues.' },
  { animal_id: null, name: 'Three-Legged / Amputee (Front Limb)', description: 'Front-limb tripod; active and playful with non-slip flooring and weight management.' },
  { animal_id: null, name: 'Three-Legged / Amputee (Hind Limb)', description: 'Hind-limb tripod; adapts remarkably well with minimal mobility accommodations.' },
  { animal_id: null, name: 'Arthritis / Joint Stiffness', description: 'Degenerative joint stiffness; comforted by orthopedic bedding and joint support.' },
  { animal_id: null, name: 'Neurological Tremors / Balance Impairment', description: 'Mild head/body tremors or ataxia; requires safe, fall-proof living spaces.' },
  { animal_id: null, name: 'Cleft Palate / Lip', description: 'Congenital facial cleft; requires monitored feeding posture or soft food.' },
  { animal_id: null, name: 'Senior Mobility Support Needed', description: 'Age-related weakness; benefits from ramps, harnesses, and ground-floor access.' },
  { animal_id: null, name: 'Anxiety / Trauma Special Care', description: 'Emotional/behavioral sensitivity requiring patient decompression and quiet home.' },
];

async function upsertCatalog(conn, table, rows) {
  let inserted = 0;
  let updated = 0;

  for (const row of rows) {
    const [existing] = await conn.query(
      `SELECT * FROM ?? WHERE name = ? AND animal_id <=> ? LIMIT 1`,
      [table, row.name, row.animal_id]
    );

    if (existing.length === 0) {
      await conn.query(
        `INSERT INTO ?? (animal_id, name, description) VALUES (?, ?, ?)`,
        [table, row.animal_id, row.name, row.description]
      );
      inserted++;
    } else {
      const current = existing[0];
      if (current.description !== row.description) {
        const idCol = table === 'vaccinations' ? 'vaccine_id' : table === 'disease' ? 'disease_id' : 'disability_id';
        await conn.query(
          `UPDATE ?? SET description = ? WHERE ?? = ?`,
          [table, row.description, idCol, current[idCol]]
        );
        updated++;
      }
    }
  }

  return { inserted, updated };
}

async function main() {
  const conn = pool.promise();
  try {
    const vRes = await upsertCatalog(conn, 'vaccinations', VACCINATIONS);
    const dRes = await upsertCatalog(conn, 'disease', DISEASES);
    const disRes = await upsertCatalog(conn, 'disability', DISABILITIES);

    const [[vCount]] = await conn.query('SELECT COUNT(*) AS count FROM vaccinations');
    const [[dCount]] = await conn.query('SELECT COUNT(*) AS count FROM disease');
    const [[disCount]] = await conn.query('SELECT COUNT(*) AS count FROM disability');

    console.log('Seed summary:', {
      vaccinations: { ...vRes, total: vCount.count },
      disease: { ...dRes, total: dCount.count },
      disability: { ...disRes, total: disCount.count },
    });
    process.exit(0);
  } catch (err) {
    console.error('Failed to seed health master data:', err);
    process.exit(1);
  }
}

main();

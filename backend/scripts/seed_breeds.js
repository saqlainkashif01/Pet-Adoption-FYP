const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../.env') });
const mysql = require('mysql2/promise');

const SEED_DATA = {
  dog: [
    'Mixed Breed',
    'Indie / Desi Dog',
    'Gerberian Shepsky',
    'Labradoodle',
    'Goldendoodle',
    'Cockapoo',
    'Maltipoo',
    'Pomsky',
    'German Shepherd',
    'Siberian Husky',
    'Alaskan Malamute',
    'Rottweiler',
    'Doberman Pinscher',
    'Boxer',
    'Great Dane',
    'Saint Bernard',
    'Bernese Mountain Dog',
    'Belgian Malinois',
    'Cane Corso',
    'Bullmastiff',
    'Tibetan Mastiff',
    'Akita',
    'Samoyed',
    'Border Collie',
    'Australian Shepherd',
    'Pembroke Welsh Corgi',
    'Shetland Sheepdog',
    'Labrador Retriever',
    'Golden Retriever',
    'Cocker Spaniel',
    'English Springer Spaniel',
    'Weimaraner',
    'Vizsla',
    'Shih Tzu',
    'Pug',
    'Pomeranian',
    'Chihuahua',
    'Maltese',
    'Yorkshire Terrier',
    'French Bulldog',
    'English Bulldog',
    'Boston Terrier',
    'Cavalier King Charles Spaniel',
    'Bichon Frise',
    'Havanese',
    'Pekingese',
    'Papillon',
    'Miniature Pinscher',
    'Japanese Chin',
    'Lhasa Apso',
    'Beagle',
    'Dachshund',
    'Jack Russell Terrier',
    'Staffordshire Bull Terrier',
    'American Pit Bull Terrier',
    'Bull Terrier',
    'Scottish Terrier',
    'West Highland White Terrier',
    'Basset Hound',
    'Greyhound',
    'Whippet',
    'Dalmatian',
    'Chow Chow',
    'Shar-Pei',
    'Shiba Inu',
    'Keeshond',
    'Indian Spitz',
    'Japanese Spitz',
  ],
  cat: [
    'Mixed Breed',
    'Domestic Short Hair',
    'Domestic Medium Hair',
    'Domestic Long Hair',
    'Desi / Local Cat',
    'Persian',
    'Himalayan',
    'Maine Coon',
    'Ragdoll',
    'Siberian',
    'Norwegian Forest Cat',
    'Birman',
    'Turkish Angora',
    'Turkish Van',
    'Balinese',
    'British Shorthair',
    'American Shorthair',
    'Siamese',
    'Bengal',
    'Russian Blue',
    'Scottish Fold',
    'Scottish Straight',
    'Sphynx',
    'Abyssinian',
    'Burmese',
    'Bombay',
    'Exotic Shorthair',
    'Chartreux',
    'Egyptian Mau',
    'Oriental Shorthair',
    'Devon Rex',
    'Cornish Rex',
    'Manx',
    'Munchkin',
    'Savannah',
    'Tonkinese',
  ],
  bird: [
    'Budgerigar (Budgie)',
    'Cockatiel',
    'African Grey Parrot',
    'Macaw',
    'Blue-and-Gold Macaw',
    'Scarlet Macaw',
    'Indian Ringneck Parakeet',
    'Alexandrine Parakeet',
    'Lovebird',
    'Sun Conure',
    'Green-Cheeked Conure',
    'Sulphur-Crested Cockatoo',
    'Umbrella Cockatoo',
    'Eclectus Parrot',
    'Amazon Parrot',
    'Lorikeet',
    'Quaker Parrot',
    'Caique',
    'Rosella',
    'Zebra Finch',
    'Society Finch',
    'Gouldian Finch',
    'Java Sparrow',
    'Domestic Canary',
    'Fancy Pigeon',
    'Homing Pigeon',
    'Ringneck Dove',
    'Diamond Dove',
    'Other Bird',
  ],
};

async function seedBreeds(customConnection = null) {
  const shouldClose = !customConnection;
  const connection =
    customConnection ||
    (await mysql.createConnection({
      host: process.env.DB_HOST,
      port: process.env.DB_PORT || 3306,
      user: process.env.DB_USER,
      password: process.env.DB_PASS,
      database: process.env.MYSQL_DB,
    }));

  try {
    const [types] = await connection.query(
      'SELECT type_id, type_name FROM animaltypes'
    );
    const typeMap = new Map();
    for (const t of types) {
      typeMap.set(t.type_name.trim().toLowerCase(), t);
    }

    const summary = {};

    for (const [speciesKey, breeds] of Object.entries(SEED_DATA)) {
      const typeRecord = typeMap.get(speciesKey.toLowerCase());
      if (!typeRecord) {
        console.warn(`[seed_breeds] Species '${speciesKey}' not found in animaltypes table, skipping.`);
        continue;
      }

      const typeId = typeRecord.type_id;
      const typeName = typeRecord.type_name;

      const [existingRows] = await connection.query(
        'SELECT breed_id, breed_name FROM breeds WHERE type_id = ?',
        [typeId]
      );

      const existingNamesMap = new Map();
      for (const row of existingRows) {
        existingNamesMap.set(row.breed_name.trim().toLowerCase(), row);
      }

      let addedCount = 0;
      const newlyAdded = [];

      for (const breedName of breeds) {
        const normalized = breedName.trim().toLowerCase();
        if (!existingNamesMap.has(normalized)) {
          const [result] = await connection.query(
            'INSERT INTO breeds (type_id, breed_name) VALUES (?, ?)',
            [typeId, breedName.trim()]
          );
          existingNamesMap.set(normalized, {
            breed_id: result.insertId,
            breed_name: breedName.trim(),
          });
          newlyAdded.push(breedName.trim());
          addedCount++;
        }
      }

      const [finalCountRows] = await connection.query(
        'SELECT COUNT(*) as total FROM breeds WHERE type_id = ?',
        [typeId]
      );
      const totalCount = finalCountRows[0].total;

      summary[typeName] = {
        type_id: typeId,
        target_list_size: breeds.length,
        already_existed: breeds.length - addedCount,
        newly_added: addedCount,
        total_in_db: totalCount,
        added_breeds: newlyAdded,
      };

      console.log(
        `[seed_breeds] ${typeName} (type_id=${typeId}): Added ${addedCount} new breeds. Total ${typeName} breeds now in DB: ${totalCount}.`
      );
    }

    return summary;
  } finally {
    if (shouldClose && connection) {
      await connection.end();
    }
  }
}

if (require.main === module) {
  seedBreeds()
    .then((summary) => {
      console.log('\n--- Seed Breeds Summary ---');
      for (const [species, info] of Object.entries(summary)) {
        console.log(
          `${species}: ${info.newly_added} newly added, ${info.total_in_db} total in database (seeded from target list of ${info.target_list_size})`
        );
      }
      console.log('Seed completed successfully.');
      process.exit(0);
    })
    .catch((err) => {
      console.error('[seed_breeds] Error:', err);
      process.exit(1);
    });
}

module.exports = { seedBreeds, SEED_DATA };

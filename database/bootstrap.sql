-- Shareable bootstrap: schema and reference catalogues only.

-- No users, pets, messages, identities, sessions or financial records.

SET NAMES utf8mb4;

SET FOREIGN_KEY_CHECKS=0;

CREATE TABLE `adopter_preferences` (
  `preference_id` int NOT NULL AUTO_INCREMENT,
  `user_id` int NOT NULL,
  `living_space` enum('apartment','house_small_yard','house_large_yard') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `hours_away_per_day` tinyint NOT NULL,
  `activity_level` enum('sedentary','moderate','active') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `pet_experience` enum('first_time','some','experienced') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `has_other_pets` enum('none','cats','dogs','both') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'none',
  `has_children` enum('none','under_5','5_12','teenagers') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'none',
  `preferred_size` enum('small','medium','large','any') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'any',
  `preferred_energy` enum('calm','playful','high_energy','any') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'any',
  `grooming_willingness` enum('low','moderate','high') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `monthly_budget` enum('low','medium','high') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `has_allergies` enum('none','mild','severe') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'none',
  `walk_time_minutes` smallint unsigned NOT NULL DEFAULT '30',
  `noise_tolerance` enum('low','medium','high') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `preferred_species` enum('dog','cat','bird','any') COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'any',
  `is_completed` tinyint(1) DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`preference_id`),
  UNIQUE KEY `user_id` (`user_id`),
  CONSTRAINT `adopter_preferences_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `adopters` (
  `adopter_id` int NOT NULL,
  `name` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `location` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Default Location',
  `is_active` tinyint(1) DEFAULT '1',
  PRIMARY KEY (`adopter_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `animaltypes` (
  `type_id` int NOT NULL AUTO_INCREMENT,
  `type_name` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`type_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

INSERT INTO `animaltypes` (`type_id`,`type_name`) VALUES (1,'Dog');

INSERT INTO `animaltypes` (`type_id`,`type_name`) VALUES (2,'Cat');

INSERT INTO `animaltypes` (`type_id`,`type_name`) VALUES (3,'Bird');

CREATE TABLE `applications` (
  `application_id` int NOT NULL AUTO_INCREMENT,
  `user_id` int NOT NULL,
  `meetup_id` int DEFAULT NULL,
  `profession` varchar(255) DEFAULT NULL,
  `reason` text,
  `verification_status` varchar(30) NOT NULL DEFAULT 'Pending',
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`application_id`),
  KEY `user_id` (`user_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `breeds` (
  `breed_id` int NOT NULL AUTO_INCREMENT,
  `type_id` int DEFAULT NULL,
  `breed_name` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`breed_id`),
  KEY `type_id` (`type_id`),
  CONSTRAINT `breeds_ibfk_1` FOREIGN KEY (`type_id`) REFERENCES `animaltypes` (`type_id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (2,2,'Persian');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (3,3,'Budgerigar');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (4,2,'Abyssinian');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (5,2,'Bengal');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (6,2,'Birman');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (7,2,'Bombay');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (8,2,'British Shorthair');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (9,2,'Egyptian Mau');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (10,2,'Maine Coon');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (11,2,'Ragdoll');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (12,2,'Russian Blue');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (13,2,'Siamese');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (14,2,'Sphynx');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (15,1,'American Bulldog');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (16,1,'American Pit Bull Terrier');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (17,1,'Basset Hound');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (18,1,'Beagle');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (19,1,'Boxer');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (20,1,'Chihuahua');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (21,1,'English Cocker Spaniel');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (22,1,'English Setter');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (23,1,'German Shorthaired');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (24,1,'Great Pyrenees');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (25,1,'Havanese');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (26,1,'Japanese Chin');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (27,1,'Keeshond');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (28,1,'Leonberger');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (29,1,'Miniature Pinscher');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (30,1,'Newfoundland');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (31,1,'Pomeranian');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (32,1,'Pug');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (33,1,'Saint Bernard');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (34,1,'Samoyed');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (35,1,'Scottish Terrier');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (36,1,'Shiba Inu');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (37,1,'Staffordshire Bull Terrier');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (38,1,'Wheaten Terrier');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (39,1,'Yorkshire Terrier');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (40,3,'Cock');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (41,3,'Hen');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (42,3,'Ostrich');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (43,3,'Brambling');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (44,3,'Goldfinch');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (45,3,'House Finch');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (46,3,'Junco');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (47,3,'Indigo Bunting');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (48,3,'American Robin');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (49,3,'Bulbul');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (50,3,'Jay');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (51,3,'Magpie');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (52,3,'Chickadee');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (53,3,'American Dipper');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (54,3,'Kite');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (55,3,'Bald Eagle');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (56,3,'Vulture');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (57,3,'Great Grey Owl');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (58,3,'Black Grouse');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (59,3,'Ptarmigan');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (60,3,'Ruffed Grouse');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (61,3,'Prairie Grouse');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (62,3,'Peacock');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (63,3,'Quail');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (64,3,'Partridge');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (65,3,'Grey Parrot');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (66,3,'Macaw');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (67,3,'Sulphur-Crested Cockatoo');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (68,3,'Lorikeet');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (69,3,'Coucal');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (70,3,'Bee Eater');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (71,3,'Hornbill');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (72,3,'Hummingbird');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (73,3,'Jacamar');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (74,3,'Toucan');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (75,3,'Duck');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (76,3,'Red-Breasted Merganser');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (77,3,'Goose');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (78,3,'Black Swan');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (79,3,'White Stork');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (80,3,'Black Stork');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (81,3,'Spoonbill');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (82,3,'Flamingo');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (83,3,'Little Blue Heron');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (84,3,'Great Egret');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (85,3,'Bittern');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (86,3,'Crane (Bird)');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (87,3,'Limpkin');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (88,3,'Common Gallinule');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (89,3,'American Coot');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (90,3,'Bustard');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (91,3,'Ruddy Turnstone');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (92,3,'Dunlin');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (93,3,'Common Redshank');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (94,3,'Dowitcher');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (95,3,'Oystercatcher');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (96,3,'Pelican');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (97,3,'King Penguin');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES (98,3,'Albatross');

INSERT INTO `breeds` (`breed_id`,`type_id`,`breed_name`) VALUES
(99,2,'Domestic Shorthair'),(100,2,'Domestic Longhair'),(101,2,'Himalayan'),(102,2,'Turkish Angora'),(103,2,'Turkish Van'),(104,2,'Scottish Fold'),(105,2,'Munchkin'),(106,2,'American Shorthair'),(107,2,'Norwegian Forest Cat'),(108,2,'Exotic Shorthair'),(109,2,'Mixed Breed'),(110,2,'Unknown / Local Rescue'),(111,2,'Unknown'),
(112,1,'German Shepherd'),(113,1,'Labrador Retriever'),(114,1,'Golden Retriever'),(115,1,'Siberian Husky'),(116,1,'Rottweiler'),(117,1,'Doberman Pinscher'),(118,1,'Bully Kutta'),(119,1,'Gull Terr'),(120,1,'Poodle'),(121,1,'Shih Tzu'),(122,1,'French Bulldog'),(123,1,'Dachshund'),(124,1,'Border Collie'),(125,1,'Maltese'),(126,1,'Indie / Local Rescue'),(127,1,'Mixed Breed'),(128,1,'Unknown'),
(129,3,'Budgerigar (Budgie)'),(130,3,'Cockatiel'),(131,3,'Ringneck Parakeet'),(132,3,'Lovebird'),(133,3,'African Grey Parrot'),(134,3,'Cockatoo'),(135,3,'Sun Conure'),(136,3,'Finch'),(137,3,'Canary'),(138,3,'Dove / Pigeon'),(139,3,'Other Bird'),(140,3,'Mixed Breed'),(141,3,'Unknown');

CREATE TABLE `disability` (
  `disability_id` int NOT NULL AUTO_INCREMENT,
  `animal_id` int DEFAULT NULL,
  `name` varchar(255) NOT NULL,
  `description` text,
  PRIMARY KEY (`disability_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `disease` (
  `disease_id` int NOT NULL AUTO_INCREMENT,
  `animal_id` int DEFAULT NULL,
  `name` varchar(255) NOT NULL,
  `description` text,
  PRIMARY KEY (`disease_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `donors` (
  `donor_id` int NOT NULL,
  `name` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `location` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Default Location',
  `is_active` tinyint(1) DEFAULT '1',
  PRIMARY KEY (`donor_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `favorites` (
  `favorite_id` int NOT NULL AUTO_INCREMENT,
  `user_id` int NOT NULL,
  `pet_id` int NOT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`favorite_id`),
  UNIQUE KEY `favorite_user_pet` (`user_id`,`pet_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `healthinfo` (
  `health_id` int NOT NULL AUTO_INCREMENT,
  `pet_id` int NOT NULL,
  `details` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci,
  `vaccination_id` int DEFAULT NULL,
  `disease_id` int DEFAULT NULL,
  `disability_id` int DEFAULT NULL,
  PRIMARY KEY (`health_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `meetup_verifications` (
  `meetup_id` int NOT NULL,
  `adopter_verification_status` varchar(30) NOT NULL DEFAULT 'Pending',
  `payment_status` varchar(30) NOT NULL DEFAULT 'Pending',
  `application_id` int DEFAULT NULL,
  `payment_id` int DEFAULT NULL,
  `verification_id` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`meetup_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `meetuprequest` (
  `meetup_id` int NOT NULL AUTO_INCREMENT,
  `pet_id` int NOT NULL,
  `donor_id` int NOT NULL,
  `adopter_id` int NOT NULL,
  `location` text,
  `time` datetime DEFAULT NULL,
  `is_accepted_by_donor` tinyint(1) DEFAULT '0',
  `is_accepted_by_adopter` tinyint(1) DEFAULT '0',
  `latitude` decimal(10,7) DEFAULT NULL,
  `longitude` decimal(10,7) DEFAULT NULL,
  `add_verification` varchar(20) NOT NULL DEFAULT 'Pending',
  PRIMARY KEY (`meetup_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `message` (
  `message_id` int NOT NULL AUTO_INCREMENT,
  `sender_id` int NOT NULL,
  `receiver_id` int NOT NULL,
  `content` text NOT NULL,
  `timestamp` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`message_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `payment_intents` (
  `intent_id` varchar(255) NOT NULL,
  `user_id` int NOT NULL,
  `meetup_id` int NOT NULL,
  `amount` int NOT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`intent_id`),
  KEY `user_id` (`user_id`,`meetup_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `payments` (
  `payment_id` int NOT NULL AUTO_INCREMENT,
  `user_id` int NOT NULL,
  `meetup_id` int DEFAULT NULL,
  `amount` int NOT NULL,
  `stripe_intent_id` varchar(255) DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`payment_id`),
  UNIQUE KEY `stripe_intent_id` (`stripe_intent_id`),
  KEY `user_id` (`user_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `pets` (
  `pet_id` int NOT NULL AUTO_INCREMENT,
  `name` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `category` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `breed` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `age` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `gender` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `description` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci,
  `image_url` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `status` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'available',
  `donor_id` int DEFAULT NULL,
  `type_id` int DEFAULT NULL,
  `user_id` int DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `breed_id` int DEFAULT NULL,
  `is_approved` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'Pending',
  `is_live` tinyint(1) NOT NULL DEFAULT '0',
  `rejection_reason` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci,
  `care_profile` json DEFAULT NULL,
  `recognition` json DEFAULT NULL,
  PRIMARY KEY (`pet_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `refresh_sessions` (
  `token_hash` char(64) NOT NULL,
  `user_id` int NOT NULL,
  `expires_at` datetime NOT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`token_hash`),
  KEY `user_id` (`user_id`),
  KEY `expires_at` (`expires_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `securemeetup` (
  `secure_meetup_id` int NOT NULL AUTO_INCREMENT,
  `meetup_id` int NOT NULL,
  `proof_pic_url` text,
  `adopter_id_front_url` text,
  `adopter_id_back_url` text,
  `phone_number` varchar(50) DEFAULT NULL,
  `current_address` text,
  `time` datetime DEFAULT NULL,
  `submitted_by` int DEFAULT NULL,
  `approval` varchar(20) NOT NULL DEFAULT 'Pending',
  `rejection_reason` text,
  PRIMARY KEY (`secure_meetup_id`),
  UNIQUE KEY `secure_meetup_meetup` (`meetup_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `transfer_payment_requests` (
  `request_id` int NOT NULL AUTO_INCREMENT,
  `meetup_id` int DEFAULT NULL,
  `donor_id` int NOT NULL,
  `adopter_id` int NOT NULL,
  `amount` int unsigned NOT NULL,
  `method` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL,
  `account_title` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL,
  `account_number` varchar(80) COLLATE utf8mb4_unicode_ci NOT NULL,
  `bank_name` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL,
  `instructions` varchar(500) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT '',
  `status` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'Requested',
  `transaction_reference` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `receipt_path` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `submitted_at` timestamp NULL DEFAULT NULL,
  `reviewed_by` int DEFAULT NULL,
  `reviewed_at` timestamp NULL DEFAULT NULL,
  `rejection_reason` varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `payment_id` int DEFAULT NULL,
  PRIMARY KEY (`request_id`),
  UNIQUE KEY `meetup_id` (`meetup_id`),
  UNIQUE KEY `transaction_reference` (`transaction_reference`),
  KEY `donor_id` (`donor_id`),
  KEY `adopter_id` (`adopter_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `user_verifications` (
  `verification_id` int NOT NULL AUTO_INCREMENT,
  `user_id` int NOT NULL,
  `cnic_pic` text,
  `address` text,
  `proof_of_residence` text,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `cnic_back_pic` text,
  `verification_status` varchar(30) NOT NULL DEFAULT 'Pending',
  `rejection_reason` text,
  PRIMARY KEY (`verification_id`),
  UNIQUE KEY `user_id` (`user_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `users` (
  `user_id` int NOT NULL AUTO_INCREMENT,
  `name` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `email` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `password` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `phone_number` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `role` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Adopter',
  `device_id` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `firebase_uid` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `profile_image` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`user_id`),
  UNIQUE KEY `email` (`email`),
  UNIQUE KEY `unique_email` (`email`),
  UNIQUE KEY `unique_phone` (`phone_number`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `vaccinations` (
  `vaccine_id` int NOT NULL AUTO_INCREMENT,
  `animal_id` int DEFAULT NULL,
  `name` varchar(255) NOT NULL,
  `description` text,
  PRIMARY KEY (`vaccine_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

SET FOREIGN_KEY_CHECKS=1;

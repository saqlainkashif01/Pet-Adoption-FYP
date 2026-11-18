-- MySQL dump 10.13  Distrib 8.0.46, for Win64 (x86_64)
--
-- Host: 127.0.0.1    Database: pet_adoption
-- ------------------------------------------------------
-- Server version	8.0.46

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Table structure for table `adopter_preferences`
--

DROP TABLE IF EXISTS `adopter_preferences`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
) ENGINE=InnoDB AUTO_INCREMENT=58 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `adopter_preferences`
--

LOCK TABLES `adopter_preferences` WRITE;
/*!40000 ALTER TABLE `adopter_preferences` DISABLE KEYS */;
INSERT INTO `adopter_preferences` VALUES (54,81,'house_small_yard',8,'moderate','first_time','none','none','any','any','moderate','medium','none',0,'medium','any',1,'2026-11-09 12:40:02','2026-11-09 12:40:02');
/*!40000 ALTER TABLE `adopter_preferences` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `adopters`
--

DROP TABLE IF EXISTS `adopters`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `adopters` (
  `adopter_id` int NOT NULL,
  `name` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `location` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Default Location',
  `is_active` tinyint(1) DEFAULT '1',
  PRIMARY KEY (`adopter_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `adopters`
--

LOCK TABLES `adopters` WRITE;
/*!40000 ALTER TABLE `adopters` DISABLE KEYS */;
INSERT INTO `adopters` VALUES (81,'Adopter','',1);
/*!40000 ALTER TABLE `adopters` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `animaltypes`
--

DROP TABLE IF EXISTS `animaltypes`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `animaltypes` (
  `type_id` int NOT NULL AUTO_INCREMENT,
  `type_name` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`type_id`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `animaltypes`
--

LOCK TABLES `animaltypes` WRITE;
/*!40000 ALTER TABLE `animaltypes` DISABLE KEYS */;
INSERT INTO `animaltypes` VALUES (1,'Dog'),(2,'Cat'),(3,'Bird');
/*!40000 ALTER TABLE `animaltypes` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `applications`
--

DROP TABLE IF EXISTS `applications`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
) ENGINE=InnoDB AUTO_INCREMENT=24 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `applications`
--

LOCK TABLES `applications` WRITE;
/*!40000 ALTER TABLE `applications` DISABLE KEYS */;
INSERT INTO `applications` VALUES (23,81,23,'Profession','reason for saling.','Approved','2026-11-09 15:27:39');
/*!40000 ALTER TABLE `applications` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `breeds`
--

DROP TABLE IF EXISTS `breeds`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `breeds` (
  `breed_id` int NOT NULL AUTO_INCREMENT,
  `type_id` int DEFAULT NULL,
  `breed_name` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`breed_id`),
  KEY `type_id` (`type_id`),
  CONSTRAINT `breeds_ibfk_1` FOREIGN KEY (`type_id`) REFERENCES `animaltypes` (`type_id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=99 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `breeds`
--

LOCK TABLES `breeds` WRITE;
/*!40000 ALTER TABLE `breeds` DISABLE KEYS */;
INSERT INTO `breeds` VALUES (2,2,'Persian'),(3,3,'Budgerigar'),(4,2,'Abyssinian'),(5,2,'Bengal'),(6,2,'Birman'),(7,2,'Bombay'),(8,2,'British Shorthair'),(9,2,'Egyptian Mau'),(10,2,'Maine Coon'),(11,2,'Ragdoll'),(12,2,'Russian Blue'),(13,2,'Siamese'),(14,2,'Sphynx'),(15,1,'American Bulldog'),(16,1,'American Pit Bull Terrier'),(17,1,'Basset Hound'),(18,1,'Beagle'),(19,1,'Boxer'),(20,1,'Chihuahua'),(21,1,'English Cocker Spaniel'),(22,1,'English Setter'),(23,1,'German Shorthaired'),(24,1,'Great Pyrenees'),(25,1,'Havanese'),(26,1,'Japanese Chin'),(27,1,'Keeshond'),(28,1,'Leonberger'),(29,1,'Miniature Pinscher'),(30,1,'Newfoundland'),(31,1,'Pomeranian'),(32,1,'Pug'),(33,1,'Saint Bernard'),(34,1,'Samoyed'),(35,1,'Scottish Terrier'),(36,1,'Shiba Inu'),(37,1,'Staffordshire Bull Terrier'),(38,1,'Wheaten Terrier'),(39,1,'Yorkshire Terrier'),(40,3,'Cock'),(41,3,'Hen'),(42,3,'Ostrich'),(43,3,'Brambling'),(44,3,'Goldfinch'),(45,3,'House Finch'),(46,3,'Junco'),(47,3,'Indigo Bunting'),(48,3,'American Robin'),(49,3,'Bulbul'),(50,3,'Jay'),(51,3,'Magpie'),(52,3,'Chickadee'),(53,3,'American Dipper'),(54,3,'Kite'),(55,3,'Bald Eagle'),(56,3,'Vulture'),(57,3,'Great Grey Owl'),(58,3,'Black Grouse'),(59,3,'Ptarmigan'),(60,3,'Ruffed Grouse'),(61,3,'Prairie Grouse'),(62,3,'Peacock'),(63,3,'Quail'),(64,3,'Partridge'),(65,3,'Grey Parrot'),(66,3,'Macaw'),(67,3,'Sulphur-Crested Cockatoo'),(68,3,'Lorikeet'),(69,3,'Coucal'),(70,3,'Bee Eater'),(71,3,'Hornbill'),(72,3,'Hummingbird'),(73,3,'Jacamar'),(74,3,'Toucan'),(75,3,'Duck'),(76,3,'Red-Breasted Merganser'),(77,3,'Goose'),(78,3,'Black Swan'),(79,3,'White Stork'),(80,3,'Black Stork'),(81,3,'Spoonbill'),(82,3,'Flamingo'),(83,3,'Little Blue Heron'),(84,3,'Great Egret'),(85,3,'Bittern'),(86,3,'Crane (Bird)'),(87,3,'Limpkin'),(88,3,'Common Gallinule'),(89,3,'American Coot'),(90,3,'Bustard'),(91,3,'Ruddy Turnstone'),(92,3,'Dunlin'),(93,3,'Common Redshank'),(94,3,'Dowitcher'),(95,3,'Oystercatcher'),(96,3,'Pelican'),(97,3,'King Penguin'),(98,3,'Albatross'),(99,2,'Domestic Shorthair'),(100,2,'Domestic Longhair'),(101,2,'Himalayan'),(102,2,'Turkish Angora'),(103,2,'Turkish Van'),(104,2,'Scottish Fold'),(105,2,'Munchkin'),(106,2,'American Shorthair'),(107,2,'Norwegian Forest Cat'),(108,2,'Exotic Shorthair'),(109,2,'Mixed Breed'),(110,2,'Unknown / Local Rescue'),(111,2,'Unknown'),(112,1,'German Shepherd'),(113,1,'Labrador Retriever'),(114,1,'Golden Retriever'),(115,1,'Siberian Husky'),(116,1,'Rottweiler'),(117,1,'Doberman Pinscher'),(118,1,'Bully Kutta'),(119,1,'Gull Terr'),(120,1,'Poodle'),(121,1,'Shih Tzu'),(122,1,'French Bulldog'),(123,1,'Dachshund'),(124,1,'Border Collie'),(125,1,'Maltese'),(126,1,'Indie / Local Rescue'),(127,1,'Mixed Breed'),(128,1,'Unknown'),(129,3,'Budgerigar (Budgie)'),(130,3,'Cockatiel'),(131,3,'Ringneck Parakeet'),(132,3,'Lovebird'),(133,3,'African Grey Parrot'),(134,3,'Cockatoo'),(135,3,'Sun Conure'),(136,3,'Finch'),(137,3,'Canary'),(138,3,'Dove / Pigeon'),(139,3,'Other Bird'),(140,3,'Mixed Breed'),(141,3,'Unknown');
/*!40000 ALTER TABLE `breeds` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `disability`
--

DROP TABLE IF EXISTS `disability`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `disability` (
  `disability_id` int NOT NULL AUTO_INCREMENT,
  `animal_id` int DEFAULT NULL,
  `name` varchar(255) NOT NULL,
  `description` text,
  PRIMARY KEY (`disability_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `disability`
--

LOCK TABLES `disability` WRITE;
/*!40000 ALTER TABLE `disability` DISABLE KEYS */;
/*!40000 ALTER TABLE `disability` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `disease`
--

DROP TABLE IF EXISTS `disease`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `disease` (
  `disease_id` int NOT NULL AUTO_INCREMENT,
  `animal_id` int DEFAULT NULL,
  `name` varchar(255) NOT NULL,
  `description` text,
  PRIMARY KEY (`disease_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `disease`
--

LOCK TABLES `disease` WRITE;
/*!40000 ALTER TABLE `disease` DISABLE KEYS */;
/*!40000 ALTER TABLE `disease` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `donors`
--

DROP TABLE IF EXISTS `donors`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `donors` (
  `donor_id` int NOT NULL,
  `name` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `location` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Default Location',
  `is_active` tinyint(1) DEFAULT '1',
  PRIMARY KEY (`donor_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `donors`
--

LOCK TABLES `donors` WRITE;
/*!40000 ALTER TABLE `donors` DISABLE KEYS */;
INSERT INTO `donors` VALUES (82,'Donor','',1);
/*!40000 ALTER TABLE `donors` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `favorites`
--

DROP TABLE IF EXISTS `favorites`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `favorites` (
  `favorite_id` int NOT NULL AUTO_INCREMENT,
  `user_id` int NOT NULL,
  `pet_id` int NOT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`favorite_id`),
  UNIQUE KEY `favorite_user_pet` (`user_id`,`pet_id`)
) ENGINE=InnoDB AUTO_INCREMENT=31 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `favorites`
--

LOCK TABLES `favorites` WRITE;
/*!40000 ALTER TABLE `favorites` DISABLE KEYS */;
INSERT INTO `favorites` VALUES (26,81,46,'2026-11-09 14:20:04');
/*!40000 ALTER TABLE `favorites` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `healthinfo`
--

DROP TABLE IF EXISTS `healthinfo`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `healthinfo` (
  `health_id` int NOT NULL AUTO_INCREMENT,
  `pet_id` int NOT NULL,
  `details` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci,
  `vaccination_id` int DEFAULT NULL,
  `disease_id` int DEFAULT NULL,
  `disability_id` int DEFAULT NULL,
  PRIMARY KEY (`health_id`)
) ENGINE=InnoDB AUTO_INCREMENT=25 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `healthinfo`
--

LOCK TABLES `healthinfo` WRITE;
/*!40000 ALTER TABLE `healthinfo` DISABLE KEYS */;
/*!40000 ALTER TABLE `healthinfo` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `meetup_verifications`
--

DROP TABLE IF EXISTS `meetup_verifications`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `meetup_verifications`
--

LOCK TABLES `meetup_verifications` WRITE;
/*!40000 ALTER TABLE `meetup_verifications` DISABLE KEYS */;
INSERT INTO `meetup_verifications` VALUES (23,'Approved','Pending',23,NULL,39,'2026-11-09 14:30:31');
/*!40000 ALTER TABLE `meetup_verifications` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `meetuprequest`
--

DROP TABLE IF EXISTS `meetuprequest`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
) ENGINE=InnoDB AUTO_INCREMENT=34 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `meetuprequest`
--

LOCK TABLES `meetuprequest` WRITE;
/*!40000 ALTER TABLE `meetuprequest` DISABLE KEYS */;
INSERT INTO `meetuprequest` VALUES (23,46,82,81,'mozang lahore','2026-11-09 19:30:00',0,0,31.5653751,74.3473469,'Applied');
/*!40000 ALTER TABLE `meetuprequest` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `message`
--

DROP TABLE IF EXISTS `message`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `message` (
  `message_id` int NOT NULL AUTO_INCREMENT,
  `sender_id` int NOT NULL,
  `receiver_id` int NOT NULL,
  `content` text NOT NULL,
  `timestamp` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`message_id`)
) ENGINE=InnoDB AUTO_INCREMENT=32 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `message`
--

LOCK TABLES `message` WRITE;
/*!40000 ALTER TABLE `message` DISABLE KEYS */;
INSERT INTO `message` VALUES (24,81,82,'hi','2026-11-09 18:37:11'),(25,81,82,'hellow4','2026-11-09 19:19:29'),(26,82,81,'yes','2026-11-09 19:22:32'),(27,82,81,'i shared you meetup','2026-11-09 19:30:49');
/*!40000 ALTER TABLE `message` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `payment_intents`
--

DROP TABLE IF EXISTS `payment_intents`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `payment_intents` (
  `intent_id` varchar(255) NOT NULL,
  `user_id` int NOT NULL,
  `meetup_id` int NOT NULL,
  `amount` int NOT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`intent_id`),
  KEY `user_id` (`user_id`,`meetup_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `payment_intents`
--

LOCK TABLES `payment_intents` WRITE;
/*!40000 ALTER TABLE `payment_intents` DISABLE KEYS */;
/*!40000 ALTER TABLE `payment_intents` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `payments`
--

DROP TABLE IF EXISTS `payments`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
) ENGINE=InnoDB AUTO_INCREMENT=31 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `payments`
--

LOCK TABLES `payments` WRITE;
/*!40000 ALTER TABLE `payments` DISABLE KEYS */;
/*!40000 ALTER TABLE `payments` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `pets`
--

DROP TABLE IF EXISTS `pets`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
) ENGINE=InnoDB AUTO_INCREMENT=60 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `pets`
--

LOCK TABLES `pets` WRITE;
/*!40000 ALTER TABLE `pets` DISABLE KEYS */;
INSERT INTO `pets` VALUES (46,'Alexa','dog','Boxer','12','Male','beatiful','/uploads/1794227845712-956150803.png','available',82,1,82,'2026-11-09 12:37:25',19,'Approved',1,'','{}','{\"note\": \"AI suggestions can be wrong, especially for mixed or unsupported breeds. Confirm the animal and breed manually.\", \"status\": \"suggested\", \"species\": \"dog\", \"candidates\": [{\"label\": \"Boxer\", \"score\": 0.9838, \"species\": \"dog\"}, {\"label\": \"American Bulldog\", \"score\": 0.0095, \"species\": \"dog\"}, {\"label\": \"Saint Bernard\", \"score\": 0.0064, \"species\": \"dog\"}], \"analysed_at\": \"2026-11-09T12:36:01.789Z\", \"image_sha256\": \"9755aa47b605abb330888870991801a60f16f520f8bccb50583d3c8ae17be1f4\", \"model_version\": \"custom-pet-recognition-48657cdd607b\"}');
/*!40000 ALTER TABLE `pets` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `refresh_sessions`
--

DROP TABLE IF EXISTS `refresh_sessions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `refresh_sessions` (
  `token_hash` char(64) NOT NULL,
  `user_id` int NOT NULL,
  `expires_at` datetime NOT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`token_hash`),
  KEY `user_id` (`user_id`),
  KEY `expires_at` (`expires_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `refresh_sessions`
--

LOCK TABLES `refresh_sessions` WRITE;
/*!40000 ALTER TABLE `refresh_sessions` DISABLE KEYS */;
INSERT INTO `refresh_sessions` VALUES ('08342f297d3593aa64ba8863376721a01ec0bb3ddafa3f0ac411ee5326cc6687',81,'2026-12-09 19:43:18','2026-11-09 14:43:18'),('0d291d0f45de4853aa2dfbb12e41fd47c131ca146b3304a826029d6656cf37bc',82,'2026-12-09 17:34:49','2026-11-09 12:34:49'),('327368f63576037bbc43d603b89e1790f1167b554695dc75583f9b5d79a6dda7',81,'2026-12-09 18:36:11','2026-11-09 13:36:11'),('44d050993bb2b59def45edd819b29baccd3d0bb92fd499c54aef0237cdadf3a4',79,'2026-12-09 17:51:22','2026-11-09 12:51:22'),('5568fe0d4124254b2b5037b64385b04d08cf0204124331960b91df02c24d60f7',82,'2026-12-09 19:22:20','2026-11-09 14:22:20'),('69d5fcc7c51bb0131f4ab7c30fa9c40544b62027e8b83148c70d45699f008393',81,'2026-12-09 17:39:19','2026-11-09 12:39:19'),('856cf4e528174c6d468b2cf7f2a66c5f48f87dcf64f942c23a249da8452be16f',79,'2026-12-09 20:31:13','2026-11-09 15:31:13'),('85dc9a6865ffdbd2a51e97c67f1bbc0899246ed7a2525dccf9609db4ef87d025',82,'2026-12-09 17:40:59','2026-11-09 12:40:59'),('860cbd0086bfa0f0d2aed6a8ecd5dd49a59befb7aca89f0f2d304f228c6508ba',82,'2026-12-09 20:28:30','2026-11-09 15:28:30'),('861f06ce4050f07b4f644caf19e7fd72e90442bc44ecdb3766e65c144a63b3f7',79,'2026-12-09 19:34:23','2026-11-09 14:34:23'),('a7ffc91a5ffc314e4dfd8d623b275fcb4f194bcbd1034b7377e1632463b7d6ad',81,'2026-12-09 19:18:41','2026-11-09 14:18:41'),('ae02331e8d34edd8742fae7da0f6687e1304011e79556a3e494fed7473d3f9d4',82,'2026-12-09 20:48:10','2026-11-09 15:48:10'),('b2dc355ed10228f4924c847a405a6d0f2ca38316a2c14d675bcb71d3d0c8f340',82,'2026-12-09 20:36:24','2026-11-09 15:36:24'),('b4bc5a0271ac5645f8eebdbf67670b6fcd8c5d10ffc6f3ff52a8aaf793d118d8',81,'2026-12-09 17:54:24','2026-11-09 12:54:24'),('b6830993c79c7d61316ecd6273f19fcc33ba07b6129aa5790f3f78b4a72aebc0',79,'2026-12-09 17:56:04','2026-11-09 12:56:04'),('bc402e7468ca0645382e69a4091cbc87c57cd322dc8d2dae667f56ef3922595d',81,'2026-12-09 17:30:36','2026-11-09 12:30:36'),('c5b7fcfe36506d60427b3e1c51ae4524233ade71c230977aff2334d9576765cf',81,'2026-12-09 20:45:49','2026-11-09 15:45:49'),('db4e6a0b8249f7b480fde9d81fadc1f7c1b748c5622c1ae5fb747c5d96e0bb73',79,'2026-12-09 20:46:21','2026-11-09 15:46:21'),('e2fb8b1ef26ae71324fb98e6d484d9ae0f6bf7f7fa2ba59aaea4141a0d21615f',81,'2026-12-09 18:54:52','2026-11-09 13:54:52'),('e434dc242c117eb56e2ebf0ff93ada5b9f330fd68a12e39578eecb18bd2008cf',82,'2026-12-09 17:58:50','2026-11-09 12:58:50'),('f3988e9da6c90a672bcb681cd9f509f9bdc59b975c630f6e3da97ee7b5945b34',81,'2026-12-09 20:33:08','2026-11-09 15:33:08');
/*!40000 ALTER TABLE `refresh_sessions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `securemeetup`
--

DROP TABLE IF EXISTS `securemeetup`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
) ENGINE=InnoDB AUTO_INCREMENT=24 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `securemeetup`
--

LOCK TABLES `securemeetup` WRITE;
/*!40000 ALTER TABLE `securemeetup` DISABLE KEYS */;
/*!40000 ALTER TABLE `securemeetup` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `transfer_payment_requests`
--

DROP TABLE IF EXISTS `transfer_payment_requests`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `transfer_payment_requests`
--

LOCK TABLES `transfer_payment_requests` WRITE;
/*!40000 ALTER TABLE `transfer_payment_requests` DISABLE KEYS */;
/*!40000 ALTER TABLE `transfer_payment_requests` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `user_verifications`
--

DROP TABLE IF EXISTS `user_verifications`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
) ENGINE=InnoDB AUTO_INCREMENT=58 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `user_verifications`
--

LOCK TABLES `user_verifications` WRITE;
/*!40000 ALTER TABLE `user_verifications` DISABLE KEYS */;
INSERT INTO `user_verifications` VALUES (39,81,'/uploads/1794239156065-951551266.png','mozang','/uploads/1794239155900-226361113.png','2026-11-09 15:34:52',NULL,'Pending',NULL),(42,82,NULL,'',NULL,'2026-11-09 15:44:47',NULL,'Pending',NULL);
/*!40000 ALTER TABLE `user_verifications` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `users`
--

DROP TABLE IF EXISTS `users`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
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
) ENGINE=InnoDB AUTO_INCREMENT=125 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `users`
--

LOCK TABLES `users` WRITE;
/*!40000 ALTER TABLE `users` DISABLE KEYS */;
INSERT INTO `users` VALUES (79,'Administrator','admin@gmail.com','$2b$12$.4Lak9dYlm69o2SUsf0uPukEE5Gmc4CiwEsQRo3HLGyrtZHib.8uG',NULL,'Admin',NULL,NULL,NULL,'2026-11-09 11:48:29'),(81,'Adopter','adopter@gmail.com','$2b$10$pgEqvVnfRplahwVh67nDSe3KIHPpxVUJiGZ5rR49A52DcZEy5aFuW','03334773180','Adopter','Adopter_202611091730145342531','dXOgYaACIARoo81UOGEgyTTQWHl1',NULL,'2026-11-09 12:30:15'),(82,'Donor','donor@gmail.com','$2b$10$9WtLGER8n6HGcCus8vF7e.N4FnPCNt58Ks225jchr7dK2s1nwVS0O','03334773181','Donor','Donor_202611091734331298836','ETeg2E8CYKa4rSnUa10jUFB9PUo1',NULL,'2026-11-09 12:34:33');
/*!40000 ALTER TABLE `users` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `vaccinations`
--

DROP TABLE IF EXISTS `vaccinations`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vaccinations` (
  `vaccine_id` int NOT NULL AUTO_INCREMENT,
  `animal_id` int DEFAULT NULL,
  `name` varchar(255) NOT NULL,
  `description` text,
  PRIMARY KEY (`vaccine_id`)
) ENGINE=InnoDB AUTO_INCREMENT=22 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `vaccinations`
--

LOCK TABLES `vaccinations` WRITE;
/*!40000 ALTER TABLE `vaccinations` DISABLE KEYS */;
/*!40000 ALTER TABLE `vaccinations` ENABLE KEYS */;
UNLOCK TABLES;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-11-09 22:05:46

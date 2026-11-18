-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Host: 127.0.0.1
-- Generation Time: Oct 17, 2026 at 06:45 AM
-- Server version: 10.4.32-MariaDB
-- PHP Version: 8.2.12

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `pet_adoption_db`
--

-- --------------------------------------------------------

--
-- Table structure for table `adopters`
--

CREATE TABLE `adopters` (
  `adopter_id` int(11) NOT NULL,
  `name` varchar(255) DEFAULT NULL,
  `location` varchar(255) DEFAULT 'Default Location',
  `is_active` tinyint(1) DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `adopters`
--

INSERT INTO `adopters` (`adopter_id`, `name`, `location`, `is_active`) VALUES
(3, 'umer', 'Default Location', 1),
(4, 'ali', 'Default Location', 1),
(5, 'usman', 'Default Location', 1),
(6, 'ali', 'Default Location', 1),
(7, 'saqlain', 'Default Location', 1),
(8, 'saqlain', 'Default Location', 1),
(9, 'saqlain', 'Default Location', 1);

-- --------------------------------------------------------

--
-- Table structure for table `adopter_preferences`
--

CREATE TABLE `adopter_preferences` (
  `preference_id` int(11) NOT NULL,
  `user_id` int(11) NOT NULL,
  `living_space` enum('apartment','house_small_yard','house_large_yard') NOT NULL,
  `hours_away_per_day` tinyint(4) NOT NULL,
  `activity_level` enum('sedentary','moderate','active') NOT NULL,
  `pet_experience` enum('first_time','some','experienced') NOT NULL,
  `has_other_pets` enum('none','cats','dogs','both') NOT NULL DEFAULT 'none',
  `has_children` enum('none','under_5','5_12','teenagers') NOT NULL DEFAULT 'none',
  `preferred_size` enum('small','medium','large','any') NOT NULL DEFAULT 'any',
  `preferred_energy` enum('calm','playful','high_energy','any') NOT NULL DEFAULT 'any',
  `grooming_willingness` enum('low','moderate','high') NOT NULL,
  `monthly_budget` enum('low','medium','high') NOT NULL,
  `has_allergies` enum('none','mild','severe') NOT NULL DEFAULT 'none',
  `walk_time_minutes` tinyint(4) NOT NULL DEFAULT 30,
  `noise_tolerance` enum('low','medium','high') NOT NULL,
  `preferred_species` enum('dog','cat','any') NOT NULL DEFAULT 'any',
  `is_completed` tinyint(1) DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `animaltypes`
--

CREATE TABLE `animaltypes` (
  `type_id` int(11) NOT NULL,
  `type_name` varchar(100) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `breeds`
--

CREATE TABLE `breeds` (
  `breed_id` int(11) NOT NULL,
  `type_id` int(11) DEFAULT NULL,
  `breed_name` varchar(100) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `donors`
--

CREATE TABLE `donors` (
  `donor_id` int(11) NOT NULL,
  `name` varchar(255) DEFAULT NULL,
  `location` varchar(255) DEFAULT 'Default Location',
  `is_active` tinyint(1) DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `favorites`
--

CREATE TABLE `favorites` (
  `favorite_id` int(11) NOT NULL,
  `user_id` int(11) NOT NULL,
  `pet_id` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `healthinfo`
--

CREATE TABLE `healthinfo` (
  `health_id` int(11) NOT NULL,
  `pet_id` int(11) NOT NULL,
  `details` text DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `pets`
--

CREATE TABLE `pets` (
  `pet_id` int(11) NOT NULL,
  `name` varchar(100) NOT NULL,
  `category` enum('dog','cat') NOT NULL,
  `breed` varchar(100) DEFAULT NULL,
  `age` varchar(50) DEFAULT NULL,
  `gender` varchar(20) DEFAULT NULL,
  `description` text DEFAULT NULL,
  `image_url` varchar(255) DEFAULT NULL,
  `status` varchar(50) DEFAULT 'available',
  `donor_id` int(11) DEFAULT NULL,
  `type_id` int(11) DEFAULT NULL,
  `user_id` int(11) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `users`
--

CREATE TABLE `users` (
  `user_id` int(11) NOT NULL,
  `name` varchar(255) NOT NULL,
  `email` varchar(255) NOT NULL,
  `password` varchar(255) NOT NULL,
  `phone_number` varchar(50) DEFAULT NULL,
  `role` varchar(50) DEFAULT 'Adopter',
  `device_id` varchar(255) DEFAULT NULL,
  `firebase_uid` varchar(255) DEFAULT NULL,
  `profile_image` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `users`
--

INSERT INTO `users` (`user_id`, `name`, `email`, `password`, `phone_number`, `role`, `device_id`, `firebase_uid`, `profile_image`, `created_at`) VALUES
(1, 'usman', 'usman@gmail.com', '$2b$10$5haXV/8om4k0U8dQzh2ms.FGtMTDnmxYiQMEHmd8gCs6Zcp3TFnY6', '03004418255', 'Adopter', 'Adopter_202610050303306760421', '5nnGNCLPtHgo16OXVuI12Y66xUB3', NULL, '2026-10-04 21:06:58'),
(2, 'ahmad', 'ahmad@gmail.com', '$2b$10$PrAB.tGEOGMfgPi/6pBT0.UxGjMq/gUxXLi5ElyGYb6804rEfTlfq', '03154669352', 'Adopter', 'Adopter_202610050430201646855', 'IqlD70gWwXMSniirDcEhUyMWuGe2', NULL, '2026-10-04 22:33:48'),
(3, 'umer', 'umer@gmail.com', '$2b$10$dKi8EqIpIqEK6MhDdQ.ukO9Vu0LxbLGGbgkI9vqB5Z9p9rSncVLcK', '03154669351', 'Adopter', 'Adopter_202610050440595221021', 'vMBmA91EGuYB4JQNooccbSE0fPg1', NULL, '2026-10-04 22:44:27'),
(4, 'ali', 'usmanali@gil.com', '$2b$10$ULAw1K1v6RWHgcDJmxhSPO4ZT7sWtJfDmMGcz6yAiGIcfEs3f6FtG', '03014692322', 'Adopter', 'Adopter_202610050500389172575', 'oUzTseDjOAQh6fEtlskqan6zj7z1', NULL, '2026-10-04 23:04:07'),
(5, 'usman', 'usmanalai@gil.com', '$2b$10$8BoUph95U2Ull.jrEvuu1OivaSUVernvei1YfBDxJJY8/PrfEKp4m', '03023232423', 'Adopter', 'Adopter_202610050538017111266', 'JWsOzngkRHf1qMv7Abi5BSYNyav2', NULL, '2026-10-04 23:41:29'),
(6, 'ali', 'saqlaksds@dwd.com', '$2b$10$tTLyvBnh3S3J8c8sHzLJbu/EDPi56D6OkwKVOMNsLSHPWO8OXOu/G', '03012423222', 'Adopter', 'Adopter_202610050558025671261', 'dUyONyJthwdK82OTuPAxAPJKwCM2', NULL, '2026-10-05 00:01:30'),
(7, 'saqlain', 'saqlain1@gmail.com', '$2b$10$GogTewOQ779G40msUyzd7O0agKm/ddGtkioE6xyOrJv6ao8dl78ze', '03014669352', 'Adopter', 'Adopter_202610141331599805857', 'X5A19DaGV4VCNjNHxoCYA1ljCHG2', NULL, '2026-10-14 06:32:53'),
(8, 'saqlain', 'saqlain2@gmail.com', '$2b$10$Lnj4WEf8DA0CMwR.hGnad.87buXW8k2AibphIvFZNBY4lUaBP9fPC', '03014669353', 'Adopter', 'Adopter_202610150916438585138', 'G4pgzc2ZgKbOPQqUh81EO4COBmj1', NULL, '2026-10-15 04:16:45'),
(9, 'saqlain', 'saqlain6@gmail.com', '$2b$10$nasQ4fjDI8gp5qtzd6TnNefiV3eXyHReIxRJjNuApf5rHnX0uUSum', '03014669357', 'Adopter', 'Adopter_202610150943210502217', 'yzpAP3FWzPVKsjP3DdgHG7TkuS32', NULL, '2026-10-15 04:43:21');

--
-- Indexes for dumped tables
--

--
-- Indexes for table `adopters`
--
ALTER TABLE `adopters`
  ADD PRIMARY KEY (`adopter_id`);

--
-- Indexes for table `adopter_preferences`
--
ALTER TABLE `adopter_preferences`
  ADD PRIMARY KEY (`preference_id`),
  ADD UNIQUE KEY `user_id` (`user_id`);

--
-- Indexes for table `animaltypes`
--
ALTER TABLE `animaltypes`
  ADD PRIMARY KEY (`type_id`);

--
-- Indexes for table `breeds`
--
ALTER TABLE `breeds`
  ADD PRIMARY KEY (`breed_id`),
  ADD KEY `type_id` (`type_id`);

--
-- Indexes for table `donors`
--
ALTER TABLE `donors`
  ADD PRIMARY KEY (`donor_id`);

--
-- Indexes for table `favorites`
--
ALTER TABLE `favorites`
  ADD PRIMARY KEY (`favorite_id`);

--
-- Indexes for table `healthinfo`
--
ALTER TABLE `healthinfo`
  ADD PRIMARY KEY (`health_id`);

--
-- Indexes for table `pets`
--
ALTER TABLE `pets`
  ADD PRIMARY KEY (`pet_id`);

--
-- Indexes for table `users`
--
ALTER TABLE `users`
  ADD PRIMARY KEY (`user_id`),
  ADD UNIQUE KEY `email` (`email`),
  ADD UNIQUE KEY `unique_email` (`email`),
  ADD UNIQUE KEY `unique_phone` (`phone_number`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `adopter_preferences`
--
ALTER TABLE `adopter_preferences`
  MODIFY `preference_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `animaltypes`
--
ALTER TABLE `animaltypes`
  MODIFY `type_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `breeds`
--
ALTER TABLE `breeds`
  MODIFY `breed_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `favorites`
--
ALTER TABLE `favorites`
  MODIFY `favorite_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `healthinfo`
--
ALTER TABLE `healthinfo`
  MODIFY `health_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `pets`
--
ALTER TABLE `pets`
  MODIFY `pet_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `users`
--
ALTER TABLE `users`
  MODIFY `user_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=10;

--
-- Constraints for dumped tables
--

--
-- Constraints for table `adopter_preferences`
--
ALTER TABLE `adopter_preferences`
  ADD CONSTRAINT `adopter_preferences_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`) ON DELETE CASCADE;

--
-- Constraints for table `breeds`
--
ALTER TABLE `breeds`
  ADD CONSTRAINT `breeds_ibfk_1` FOREIGN KEY (`type_id`) REFERENCES `animaltypes` (`type_id`) ON DELETE CASCADE;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;

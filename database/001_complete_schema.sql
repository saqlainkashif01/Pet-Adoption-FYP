-- Additional tables used by the supplied Express services. Safe to rerun.
CREATE TABLE IF NOT EXISTS vaccinations (
  vaccine_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  animal_id INT, name VARCHAR(255) NOT NULL, description TEXT
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS Disease (
  disease_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  animal_id INT, name VARCHAR(255) NOT NULL, description TEXT
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS Disability (
  disability_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  animal_id INT, name VARCHAR(255) NOT NULL, description TEXT
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS Message (
  message_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  sender_id INT NOT NULL, receiver_id INT NOT NULL,
  content TEXT NOT NULL, timestamp DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS MeetupRequest (
  meetup_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  pet_id INT NOT NULL, donor_id INT NOT NULL, adopter_id INT NOT NULL,
  location TEXT, time DATETIME,
  is_accepted_by_donor BOOLEAN DEFAULT FALSE,
  is_accepted_by_adopter BOOLEAN DEFAULT FALSE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS SecureMeetup (
  secure_meetup_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  meetup_id INT NOT NULL, proof_pic_url TEXT, adopter_id_front_url TEXT,
  adopter_id_back_url TEXT, phone_number VARCHAR(50), current_address TEXT,
  time DATETIME, submitted_by INT
) ENGINE=InnoDB;

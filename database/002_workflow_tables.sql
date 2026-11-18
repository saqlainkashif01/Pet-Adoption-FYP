CREATE TABLE IF NOT EXISTS applications (
  application_id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL, meetup_id INT,
  profession VARCHAR(255), reason TEXT,
  verification_status VARCHAR(30) NOT NULL DEFAULT 'Pending',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX (user_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS user_verifications (
  verification_id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL UNIQUE,
  cnic_pic TEXT, address TEXT, proof_of_residence TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS payments (
  payment_id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL, meetup_id INT, amount INT NOT NULL,
  stripe_intent_id VARCHAR(255) UNIQUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX (user_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS payment_intents (
  intent_id VARCHAR(255) PRIMARY KEY,
  user_id INT NOT NULL, meetup_id INT NOT NULL, amount INT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX (user_id, meetup_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS meetup_verifications (
  meetup_id INT PRIMARY KEY,
  adopter_verification_status VARCHAR(30) NOT NULL DEFAULT 'Pending',
  payment_status VARCHAR(30) NOT NULL DEFAULT 'Pending',
  application_id INT, payment_id INT, verification_id INT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

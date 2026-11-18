CREATE TABLE IF NOT EXISTS transfer_payment_requests (
  request_id INT AUTO_INCREMENT PRIMARY KEY,
  meetup_id INT NOT NULL UNIQUE,
  donor_id INT NOT NULL, adopter_id INT NOT NULL,
  amount INT UNSIGNED NOT NULL,
  method VARCHAR(20) NOT NULL,
  account_title VARCHAR(100) NOT NULL,
  account_number VARCHAR(80) NOT NULL,
  bank_name VARCHAR(100) NOT NULL,
  instructions VARCHAR(500) NOT NULL DEFAULT '',
  status VARCHAR(20) NOT NULL DEFAULT 'Requested',
  transaction_reference VARCHAR(100) NULL UNIQUE,
  receipt_path VARCHAR(255) NULL,
  submitted_at TIMESTAMP NULL,
  reviewed_by INT NULL, reviewed_at TIMESTAMP NULL,
  rejection_reason VARCHAR(500) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX (donor_id), INDEX (adopter_id)
) ENGINE=InnoDB;

-- À exécuter une fois sur une base Wasalli existante avant d'activer la connexion sociale.
CREATE TABLE social_identities (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL,
  provider VARCHAR(20) NOT NULL,
  subject VARCHAR(255) NOT NULL,
  CONSTRAINT fk_social_identities_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  UNIQUE KEY uk_social_identity_provider_subject (provider, subject)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

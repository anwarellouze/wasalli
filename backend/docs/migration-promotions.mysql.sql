-- À exécuter une fois sur une base Wasalli existante avant d'utiliser les codes promotionnels.
CREATE TABLE promotions (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  restaurant_id BIGINT NOT NULL,
  code VARCHAR(32) NOT NULL,
  description VARCHAR(120),
  promotion_type VARCHAR(16) NOT NULL,
  discount_value DECIMAL(12,3) NOT NULL,
  expires_at DATETIME(6) NOT NULL,
  active BOOLEAN NOT NULL,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_promotions_restaurant FOREIGN KEY (restaurant_id) REFERENCES restaurants(id) ON DELETE CASCADE,
  UNIQUE KEY uk_promotions_restaurant_code (restaurant_id, code),
  INDEX idx_promotions_restaurant_active_expiry (restaurant_id, active, expires_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

ALTER TABLE orders ADD COLUMN promotion_code VARCHAR(32);

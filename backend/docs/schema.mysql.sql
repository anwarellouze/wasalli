-- Wasalli : schéma MySQL 8 (profil prod). Aligné sur les entités JPA (nommage snake_case).
-- Usage : mysql -u root -p wasalli < docs/schema.mysql.sql
SET NAMES utf8mb4;

CREATE TABLE users (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  email VARCHAR(255) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  full_name VARCHAR(255) NOT NULL,
  phone VARCHAR(255),
  bio VARCHAR(500),
  role VARCHAR(20) NOT NULL,
  account_status VARCHAR(20) NOT NULL,
  vehicle VARCHAR(255),
  created_at DATETIME(6) NOT NULL,
  INDEX idx_users_role (role)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE social_identities (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL,
  provider VARCHAR(20) NOT NULL,
  subject VARCHAR(255) NOT NULL,
  CONSTRAINT fk_social_identities_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  UNIQUE KEY uk_social_identity_provider_subject (provider, subject)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE restaurants (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  owner_id BIGINT NOT NULL,
  name VARCHAR(255) NOT NULL,
  description VARCHAR(2000),
  address VARCHAR(255),
  phone VARCHAR(255),
  image_url VARCHAR(255),
  latitude DOUBLE,
  longitude DOUBLE,
  status VARCHAR(20) NOT NULL,
  delivery_fee DECIMAL(12,3) NOT NULL,
  prep_minutes INT NOT NULL,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_restaurants_owner FOREIGN KEY (owner_id) REFERENCES users(id),
  INDEX idx_restaurants_status (status),
  INDEX idx_restaurants_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE restaurant_types (
  restaurant_id BIGINT NOT NULL,
  type_name VARCHAR(255) NOT NULL,
  PRIMARY KEY (restaurant_id, type_name),
  CONSTRAINT fk_rtypes_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE restaurant_cuisines (
  restaurant_id BIGINT NOT NULL,
  cuisine_name VARCHAR(255) NOT NULL,
  PRIMARY KEY (restaurant_id, cuisine_name),
  CONSTRAINT fk_rcuis_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE restaurant_specialties (
  restaurant_id BIGINT NOT NULL,
  specialty_name VARCHAR(255) NOT NULL,
  PRIMARY KEY (restaurant_id, specialty_name),
  CONSTRAINT fk_rspec_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE restaurant_opening_hours (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  restaurant_id BIGINT NOT NULL,
  day_of_week VARCHAR(10) NOT NULL,
  open_time TIME NOT NULL,
  close_time TIME NOT NULL,           -- close_time <= open_time : la plage passe minuit
  CONSTRAINT fk_hours_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id) ON DELETE CASCADE,
  INDEX idx_hours_rest (restaurant_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE restaurant_closures (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  restaurant_id BIGINT NOT NULL,
  start_datetime DATETIME(6) NOT NULL,   -- heure locale Africa/Tunis
  end_datetime DATETIME(6) NOT NULL,
  reason VARCHAR(30) NOT NULL,
  description VARCHAR(1000),
  status VARCHAR(20) NOT NULL,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_closures_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id) ON DELETE CASCADE,
  INDEX idx_closures_period (restaurant_id, status, start_datetime, end_datetime)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE categories (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  restaurant_id BIGINT NOT NULL,
  parent_id BIGINT,
  name VARCHAR(255) NOT NULL,
  sort_order INT NOT NULL,
  CONSTRAINT fk_categories_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id) ON DELETE CASCADE,
  CONSTRAINT fk_categories_parent FOREIGN KEY (parent_id) REFERENCES categories(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE products (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  restaurant_id BIGINT NOT NULL,
  category_id BIGINT,
  name VARCHAR(255) NOT NULL,
  description VARCHAR(1000),
  price DECIMAL(12,3) NOT NULL,
  image_url VARCHAR(255),
  available BOOLEAN NOT NULL,
  CONSTRAINT fk_products_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id) ON DELETE CASCADE,
  CONSTRAINT fk_products_cat FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE SET NULL,
  INDEX idx_products_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE product_options (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  product_id BIGINT NOT NULL,
  name VARCHAR(255) NOT NULL,
  multiple BOOLEAN NOT NULL,
  required BOOLEAN NOT NULL,
  CONSTRAINT fk_options_product FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE product_option_values (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  option_id BIGINT NOT NULL,
  name VARCHAR(255) NOT NULL,
  extra_price DECIMAL(12,3) NOT NULL,
  CONSTRAINT fk_optvalues_option FOREIGN KEY (option_id) REFERENCES product_options(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE addresses (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL,
  label VARCHAR(255),
  line VARCHAR(255) NOT NULL,
  street VARCHAR(255),
  postal_code VARCHAR(255),
  apartment VARCHAR(255),
  city VARCHAR(255),
  latitude DOUBLE,
  longitude DOUBLE,
  CONSTRAINT fk_addresses_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE rewards (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  points_cost INT NOT NULL,
  type VARCHAR(20) NOT NULL,
  reward_value DECIMAL(12,3) NOT NULL,
  active BOOLEAN NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE reward_redemptions (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL,
  reward_id BIGINT NOT NULL,
  used BOOLEAN NOT NULL,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_redemptions_user FOREIGN KEY (user_id) REFERENCES users(id),
  CONSTRAINT fk_redemptions_reward FOREIGN KEY (reward_id) REFERENCES rewards(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE orders (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  client_id BIGINT NOT NULL,
  restaurant_id BIGINT NOT NULL,
  delivery_address VARCHAR(255) NOT NULL,
  delivery_lat DOUBLE,
  delivery_lng DOUBLE,
  status VARCHAR(20) NOT NULL,
  payment_method VARCHAR(25) NOT NULL,
  subtotal DECIMAL(12,3) NOT NULL,
  delivery_fee DECIMAL(12,3) NOT NULL,
  discount DECIMAL(12,3) NOT NULL,
  tip DECIMAL(12,3) NOT NULL,
  total DECIMAL(12,3) NOT NULL,
  note VARCHAR(500),
  redemption_id BIGINT,
  promotion_code VARCHAR(32),
  rejection_reason VARCHAR(255),
  delivered_at DATETIME(6),
  created_at DATETIME(6) NOT NULL,
  updated_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_orders_client FOREIGN KEY (client_id) REFERENCES users(id),
  CONSTRAINT fk_orders_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id),
  INDEX idx_orders_client (client_id, created_at),
  INDEX idx_orders_rest (restaurant_id, status, created_at),
  INDEX idx_orders_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE order_items (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT NOT NULL,
  product_id BIGINT NOT NULL,
  product_name VARCHAR(255) NOT NULL,
  quantity INT NOT NULL,
  unit_price DECIMAL(12,3) NOT NULL,
  options VARCHAR(1000),
  line_total DECIMAL(12,3) NOT NULL,
  CONSTRAINT fk_items_order FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
  CONSTRAINT fk_items_product FOREIGN KEY (product_id) REFERENCES products(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE deliveries (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT NOT NULL UNIQUE,
  driver_id BIGINT NOT NULL,
  assigned_at DATETIME(6) NOT NULL,
  picked_up_at DATETIME(6),
  delivered_at DATETIME(6),
  delay_minutes INT NOT NULL,
  delay_reason VARCHAR(30),
  CONSTRAINT fk_deliveries_order FOREIGN KEY (order_id) REFERENCES orders(id),
  CONSTRAINT fk_deliveries_driver FOREIGN KEY (driver_id) REFERENCES users(id),
  INDEX idx_deliveries_driver (driver_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE order_messages (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT NOT NULL,
  sender_id BIGINT NOT NULL,
  message_text VARCHAR(1000) NOT NULL,
  sent_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_order_messages_order FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
  CONSTRAINT fk_order_messages_sender FOREIGN KEY (sender_id) REFERENCES users(id),
  INDEX idx_order_messages_order_sent (order_id, sent_at, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE delivery_tracking (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  delivery_id BIGINT NOT NULL,
  latitude DOUBLE NOT NULL,
  longitude DOUBLE NOT NULL,
  recorded_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_tracking_delivery FOREIGN KEY (delivery_id) REFERENCES deliveries(id) ON DELETE CASCADE,
  INDEX idx_tracking_delivery (delivery_id, recorded_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE delivery_incidents (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  delivery_id BIGINT NOT NULL,
  reason VARCHAR(30) NOT NULL,
  description VARCHAR(1000),
  delay_minutes INT,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_incidents_delivery FOREIGN KEY (delivery_id) REFERENCES deliveries(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE payments (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT NOT NULL UNIQUE,
  method VARCHAR(25) NOT NULL,
  status VARCHAR(20) NOT NULL,
  amount DECIMAL(12,3) NOT NULL,
  created_at DATETIME(6) NOT NULL,
  confirmed_at DATETIME(6),
  CONSTRAINT fk_payments_order FOREIGN KEY (order_id) REFERENCES orders(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE tips (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT NOT NULL UNIQUE,
  driver_id BIGINT NOT NULL,
  amount DECIMAL(12,3) NOT NULL,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_tips_order FOREIGN KEY (order_id) REFERENCES orders(id),
  CONSTRAINT fk_tips_driver FOREIGN KEY (driver_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE loyalty_accounts (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL UNIQUE,
  points INT NOT NULL,
  CONSTRAINT fk_loyalty_user FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE loyalty_transactions (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  account_id BIGINT NOT NULL,
  points INT NOT NULL,
  reason VARCHAR(255),
  order_id BIGINT,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_loytx_account FOREIGN KEY (account_id) REFERENCES loyalty_accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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

CREATE TABLE restaurant_subscriptions (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  restaurant_id BIGINT NOT NULL,
  plan VARCHAR(255) NOT NULL,
  price DECIMAL(12,3) NOT NULL,
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  status VARCHAR(20) NOT NULL,
  CONSTRAINT fk_subs_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id),
  INDEX idx_subs_rest (restaurant_id, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE reviews (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT NOT NULL UNIQUE,
  client_id BIGINT NOT NULL,
  restaurant_id BIGINT NOT NULL,
  driver_id BIGINT,
  restaurant_rating INT NOT NULL,
  driver_rating INT,
  review_comment VARCHAR(1000),
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_reviews_order FOREIGN KEY (order_id) REFERENCES orders(id),
  CONSTRAINT fk_reviews_client FOREIGN KEY (client_id) REFERENCES users(id),
  CONSTRAINT fk_reviews_rest FOREIGN KEY (restaurant_id) REFERENCES restaurants(id),
  CONSTRAINT fk_reviews_driver FOREIGN KEY (driver_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE notifications (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL,
  title VARCHAR(255) NOT NULL,
  message VARCHAR(1000) NOT NULL,
  is_read BOOLEAN NOT NULL,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_notif_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  INDEX idx_notif_user (user_id, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE driver_reports (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  driver_id BIGINT NOT NULL,
  client_id BIGINT NOT NULL,
  order_id BIGINT,
  reason VARCHAR(30) NOT NULL,
  description VARCHAR(2000),
  status VARCHAR(20) NOT NULL,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_reports_driver FOREIGN KEY (driver_id) REFERENCES users(id),
  CONSTRAINT fk_reports_client FOREIGN KEY (client_id) REFERENCES users(id),
  CONSTRAINT fk_reports_order FOREIGN KEY (order_id) REFERENCES orders(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE blocked_drivers (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  client_id BIGINT NOT NULL,
  driver_id BIGINT NOT NULL,
  created_at DATETIME(6) NOT NULL,
  UNIQUE KEY uq_blocked (client_id, driver_id),
  CONSTRAINT fk_blocked_client FOREIGN KEY (client_id) REFERENCES users(id),
  CONSTRAINT fk_blocked_driver FOREIGN KEY (driver_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE password_reset_codes (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  email VARCHAR(255) NOT NULL,
  code VARCHAR(10) NOT NULL,
  expires_at DATETIME(6) NOT NULL,
  verified BOOLEAN NOT NULL,
  created_at DATETIME(6) NOT NULL,
  INDEX idx_reset_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE driver_withdrawals (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  driver_id BIGINT NOT NULL,
  amount DECIMAL(12,3) NOT NULL,
  destination VARCHAR(120) NOT NULL,
  created_at DATETIME(6) NOT NULL,
  CONSTRAINT fk_withdrawals_driver FOREIGN KEY (driver_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- À exécuter une fois sur une base Wasalli existante avant d'activer la messagerie de commande.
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

-- Fix trg_users_update: was passing NEW.updated_at (timestamp) as user_id
-- which overflows INT UNSIGNED. Should be NEW.id instead.
DROP TRIGGER IF EXISTS trg_users_update;

DELIMITER //
CREATE TRIGGER trg_users_update AFTER UPDATE ON users
FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.id, 'UPDATE', 'users', 'users', NEW.id,
        JSON_OBJECT('role_id', OLD.role_id, 'email', OLD.email, 'is_active', OLD.is_active),
        JSON_OBJECT('role_id', NEW.role_id, 'email', NEW.email, 'is_active', NEW.is_active),
        NOW());
END //
DELIMITER ;

-- Also reset the user_sessions AUTO_INCREMENT which was corrupted to near INT max
ALTER TABLE user_sessions AUTO_INCREMENT = 1;

-- =====================================================================
-- Project-ReliefHub: Emergency Shelter and Relief Management System (ESRMS)
-- Phase 4 Project Submission: Applied Stored Programs in MySQL
-- =====================================================================

USE `reliefhub_esrms`;

CREATE TABLE IF NOT EXISTS `LOW_STOCK_ALERT` (
    `Alert_ID` INT NOT NULL AUTO_INCREMENT,
    `Shelter_ID` INT NOT NULL,
    `Item_ID` INT NOT NULL,
    `Current_Qty` INT NOT NULL,
    `Alert_Level` VARCHAR(20) NOT NULL,
    `Alert_Message` VARCHAR(200) NOT NULL,
    `Created_At` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`Alert_ID`),
    FOREIGN KEY (`Shelter_ID`) REFERENCES `SHELTER` (`Shelter_ID`),
    FOREIGN KEY (`Item_ID`) REFERENCES `RELIEF_ITEM` (`Item_ID`),
    CONSTRAINT `chk_alert_level` CHECK (`Alert_Level` IN ('Warning', 'Critical'))
);

CREATE TABLE IF NOT EXISTS `ALLOCATION_AUDIT_LOG` (
    `Log_ID` INT NOT NULL AUTO_INCREMENT,
    `Allocation_ID` INT NOT NULL,
    `Family_ID` INT NOT NULL,
    `Old_Shelter_ID` INT NOT NULL,
    `New_Shelter_ID` INT NOT NULL,
    `Old_Status` VARCHAR(20) NOT NULL,
    `New_Status` VARCHAR(20) NOT NULL,
    `Changed_At` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`Log_ID`),
    FOREIGN KEY (`Allocation_ID`) REFERENCES `SHELTER_ALLOCATION` (`Allocation_ID`),
    FOREIGN KEY (`Family_ID`) REFERENCES `AFFECTED_FAMILY` (`Family_ID`)
);

-- =====================================================================
-- PART A: CURSOR PROGRAMS (2)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Cursor Program 1: sp_scan_low_inventory_alerts
-- Scans all warehouse stock rows one by one and logs low-stock alerts
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS `sp_scan_low_inventory_alerts`;
DELIMITER $$

CREATE PROCEDURE `sp_scan_low_inventory_alerts`(
    IN p_min_threshold INT,
    OUT p_alerts_created INT
)
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_shelter_id INT;
    DECLARE v_shelter_name VARCHAR(100);
    DECLARE v_item_id INT;
    DECLARE v_item_name VARCHAR(100);
    DECLARE v_qty INT;
    DECLARE v_level VARCHAR(20);
    DECLARE v_msg VARCHAR(200);

    DECLARE cur_stock CURSOR FOR
        SELECT inv.Shelter_ID, s.Shelter_Name, inv.Item_ID, i.Item_Name, inv.Quantity
        FROM `INVENTORY` inv
        INNER JOIN `SHELTER` s ON inv.Shelter_ID = s.Shelter_ID
        INNER JOIN `RELIEF_ITEM` i ON inv.Item_ID = i.Item_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_alerts_created = -1;
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error while scanning inventory stock levels.';
    END;

    IF p_min_threshold IS NULL OR p_min_threshold < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Minimum threshold must be zero or a positive number.';
    END IF;

    SET p_alerts_created = 0;
    START TRANSACTION;

    OPEN cur_stock;

    stock_loop: LOOP
        FETCH cur_stock INTO v_shelter_id, v_shelter_name, v_item_id, v_item_name, v_qty;
        IF v_done = 1 THEN
            LEAVE stock_loop;
        END IF;

        IF v_qty <= p_min_threshold THEN
            SET v_level = IF(v_qty < 100, 'Critical', 'Warning');

            SET v_msg = CONCAT(v_item_name, ' at ', v_shelter_name, ' is low (', v_qty, ' left).');

            INSERT INTO `LOW_STOCK_ALERT` (`Shelter_ID`, `Item_ID`, `Current_Qty`, `Alert_Level`, `Alert_Message`)
            VALUES (v_shelter_id, v_item_id, v_qty, v_level, v_msg);

            SET p_alerts_created = p_alerts_created + 1;
        END IF;
    END LOOP;

    CLOSE cur_stock;
    COMMIT;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- Cursor Program 2: sp_refresh_shelter_occupancy_status
-- Checks every open shelter row by row and updates Full/Available status
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS `sp_refresh_shelter_occupancy_status`;
DELIMITER $$

CREATE PROCEDURE `sp_refresh_shelter_occupancy_status`(
    OUT p_shelters_checked INT,
    OUT p_marked_full INT
)
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_shelter_id INT;
    DECLARE v_capacity INT;
    DECLARE v_curr_status VARCHAR(20);
    DECLARE v_occupied INT DEFAULT 0;

    DECLARE cur_shelters CURSOR FOR
        SELECT `Shelter_ID`, `Capacity`, `Status`
        FROM `SHELTER`
        WHERE `Status` <> 'Closed';

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Failed to refresh shelter occupancy status.';
    END;

    SET p_shelters_checked = 0;
    SET p_marked_full = 0;

    START TRANSACTION;
    OPEN cur_shelters;

    shelter_loop: LOOP
        FETCH cur_shelters INTO v_shelter_id, v_capacity, v_curr_status;
        IF v_done = 1 THEN
            LEAVE shelter_loop;
        END IF;

        SELECT COALESCE(SUM(`Number_of_People`), 0)
        INTO v_occupied
        FROM `SHELTER_ALLOCATION`
        WHERE `Shelter_ID` = v_shelter_id AND `Status` = 'Active';

        IF v_occupied >= v_capacity THEN
            UPDATE `SHELTER` SET `Status` = 'Full' WHERE `Shelter_ID` = v_shelter_id;
            SET p_marked_full = p_marked_full + 1;
        ELSE
            UPDATE `SHELTER` SET `Status` = 'Available' WHERE `Shelter_ID` = v_shelter_id;
        END IF;

        SET p_shelters_checked = p_shelters_checked + 1;
    END LOOP;

    CLOSE cur_shelters;
    COMMIT;
END$$

DELIMITER ;

-- =====================================================================
-- PART B: STORED PROCEDURES (2)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Stored Procedure 1: sp_issue_relief_distribution
-- Records a relief handover, deducts inventory, and updates matching request
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS `sp_issue_relief_distribution`;
DELIMITER $$

CREATE PROCEDURE `sp_issue_relief_distribution`(
    IN p_family_id INT,
    IN p_item_id INT,
    IN p_shelter_id INT,
    IN p_qty INT,
    IN p_dist_date DATE,
    OUT p_status_msg VARCHAR(200)
)
BEGIN
    DECLARE v_stock INT DEFAULT -1;
    DECLARE v_family_exists INT DEFAULT 0;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_stock = -1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_status_msg = 'Distribution cancelled due to validation or SQL error.';
        RESIGNAL;
    END;

    IF p_qty IS NULL OR p_qty <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Distributed quantity must be greater than zero.';
    END IF;

    SELECT COUNT(*) INTO v_family_exists
    FROM `AFFECTED_FAMILY`
    WHERE `Family_ID` = p_family_id;

    IF v_family_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid Family_ID: Family record does not exist.';
    END IF;

    SELECT `Quantity` INTO v_stock
    FROM `INVENTORY`
    WHERE `Shelter_ID` = p_shelter_id AND `Item_ID` = p_item_id;

    IF v_stock = -1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'This shelter does not currently stock the requested item.';
    END IF;

    IF v_stock < p_qty THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Insufficient stock in shelter inventory for distribution.';
    END IF;

    START TRANSACTION;

    INSERT INTO `RELIEF_DISTRIBUTION` (`Family_ID`, `Item_ID`, `Shelter_ID`, `Quantity`, `Distribution_Date`)
    VALUES (p_family_id, p_item_id, p_shelter_id, p_qty, p_dist_date);

    UPDATE `INVENTORY`
    SET `Quantity` = `Quantity` - p_qty,
        `Last_Updated` = CURRENT_TIMESTAMP
    WHERE `Shelter_ID` = p_shelter_id AND `Item_ID` = p_item_id;

    UPDATE `RELIEF_REQUEST`
    SET `Status` = 'Fulfilled'
    WHERE `Family_ID` = p_family_id
      AND `Item_ID` = p_item_id
      AND `Status` IN ('Pending', 'Approved');

    COMMIT;
    SET p_status_msg = CONCAT('Success: Distributed ', p_qty, ' units and updated inventory.');
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- Stored Procedure 2: sp_admit_family_to_shelter
-- Admits a family into a shelter after checking capacity and camp status
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS `sp_admit_family_to_shelter`;
DELIMITER $$

CREATE PROCEDURE `sp_admit_family_to_shelter`(
    IN p_family_id INT,
    IN p_shelter_id INT,
    IN p_people_count INT,
    IN p_arrival_date DATE,
    OUT p_allocation_id INT,
    OUT p_message VARCHAR(200)
)
BEGIN
    DECLARE v_capacity INT DEFAULT -1;
    DECLARE v_shelter_status VARCHAR(20) DEFAULT '';
    DECLARE v_occupied INT DEFAULT 0;
    DECLARE v_family_count INT DEFAULT 0;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_capacity = -1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_allocation_id = NULL;
        SET p_message = 'Admission failed due to capacity or validation error.';
        RESIGNAL;
    END;

    IF p_people_count IS NULL OR p_people_count <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Number of people must be at least 1.';
    END IF;

    SELECT COUNT(*) INTO v_family_count FROM `AFFECTED_FAMILY` WHERE `Family_ID` = p_family_id;
    IF v_family_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Family_ID not found in AFFECTED_FAMILY.';
    END IF;

    SELECT `Capacity`, `Status` INTO v_capacity, v_shelter_status
    FROM `SHELTER`
    WHERE `Shelter_ID` = p_shelter_id;

    IF v_capacity = -1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Shelter_ID not found in SHELTER.';
    END IF;

    IF v_shelter_status = 'Closed' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot admit family: Selected shelter is Closed.';
    END IF;

    SELECT COALESCE(SUM(`Number_of_People`), 0) INTO v_occupied
    FROM `SHELTER_ALLOCATION`
    WHERE `Shelter_ID` = p_shelter_id AND `Status` = 'Active';

    IF (v_occupied + p_people_count) > v_capacity THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Admission rejected: Not enough remaining space in shelter.';
    END IF;

    START TRANSACTION;

    INSERT INTO `SHELTER_ALLOCATION` (`Family_ID`, `Shelter_ID`, `Arrival_Date`, `Departure_Date`, `Number_of_People`, `Status`)
    VALUES (p_family_id, p_shelter_id, p_arrival_date, NULL, p_people_count, 'Active');

    SET p_allocation_id = LAST_INSERT_ID();

    IF (v_occupied + p_people_count) = v_capacity THEN
        UPDATE `SHELTER` SET `Status` = 'Full' WHERE `Shelter_ID` = p_shelter_id;
    END IF;

    COMMIT;
    SET p_message = CONCAT('Admitted ', p_people_count, ' people under Allocation_ID ', p_allocation_id);
END$$

DELIMITER ;

-- =====================================================================
-- PART C: USER-DEFINED FUNCTIONS (2)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Function 1: fn_get_shelter_remaining_capacity
-- Returns remaining available spaces in a shelter (-1 if invalid shelter)
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS `fn_get_shelter_remaining_capacity`;
DELIMITER $$

CREATE FUNCTION `fn_get_shelter_remaining_capacity`(
    p_shelter_id INT
) RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_capacity INT DEFAULT 0;
    DECLARE v_occupied INT DEFAULT 0;
    DECLARE v_not_found INT DEFAULT 0;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_not_found = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN -1;

    IF p_shelter_id IS NULL OR p_shelter_id <= 0 THEN
        RETURN -1;
    END IF;

    SELECT `Capacity` INTO v_capacity
    FROM `SHELTER`
    WHERE `Shelter_ID` = p_shelter_id;

    IF v_not_found = 1 THEN
        RETURN -1;
    END IF;

    SELECT COALESCE(SUM(`Number_of_People`), 0) INTO v_occupied
    FROM `SHELTER_ALLOCATION`
    WHERE `Shelter_ID` = p_shelter_id AND `Status` = 'Active';

    IF v_capacity - v_occupied < 0 THEN
        RETURN 0;
    END IF;

    RETURN (v_capacity - v_occupied);
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- Function 2: fn_get_family_total_aid_received
-- Returns total relief item units received by a family (-1 if not found)
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS `fn_get_family_total_aid_received`;
DELIMITER $$

CREATE FUNCTION `fn_get_family_total_aid_received`(
    p_family_id INT
) RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE v_total_units INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN -1;

    IF p_family_id IS NULL OR p_family_id <= 0 THEN
        RETURN -1;
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM `AFFECTED_FAMILY`
    WHERE `Family_ID` = p_family_id;

    IF v_exists = 0 THEN
        RETURN -1;
    END IF;

    SELECT COALESCE(SUM(`Quantity`), 0) INTO v_total_units
    FROM `RELIEF_DISTRIBUTION`
    WHERE `Family_ID` = p_family_id;

    RETURN v_total_units;
END$$

DELIMITER ;

-- =====================================================================
-- PART D: TRIGGERS (2)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Trigger 1: trg_before_distribution_validate (BEFORE INSERT)
-- Blocks distribution if quantity <= 0 or shelter lacks sufficient stock
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS `trg_before_distribution_validate`;
DELIMITER $$

CREATE TRIGGER `trg_before_distribution_validate`
BEFORE INSERT ON `RELIEF_DISTRIBUTION`
FOR EACH ROW
BEGIN
    DECLARE v_available INT DEFAULT -1;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_available = -1;

    IF NEW.`Quantity` <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Trigger Validation Failed: Quantity must be greater than 0.';
    END IF;

    SELECT `Quantity` INTO v_available
    FROM `INVENTORY`
    WHERE `Shelter_ID` = NEW.`Shelter_ID`
      AND `Item_ID` = NEW.`Item_ID`;

    IF v_available = -1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Trigger Validation Failed: Item is not stocked at this shelter.';
    END IF;

    IF NEW.`Quantity` > v_available THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Trigger Validation Failed: Distributed quantity exceeds available stock.';
    END IF;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- Trigger 2: trg_after_allocation_audit (AFTER UPDATE)
-- Prevents reopening a Checked_Out allocation and logs status/shelter changes
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS `trg_after_allocation_audit`;
DELIMITER $$

CREATE TRIGGER `trg_after_allocation_audit`
AFTER UPDATE ON `SHELTER_ALLOCATION`
FOR EACH ROW
BEGIN
    IF OLD.`Status` = 'Checked_Out' AND NEW.`Status` = 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Trigger Rule Violation: Checked-out stay cannot be reopened as Active.';
    END IF;

    IF OLD.`Status` <> NEW.`Status` OR OLD.`Shelter_ID` <> NEW.`Shelter_ID` THEN
        INSERT INTO `ALLOCATION_AUDIT_LOG` (
            `Allocation_ID`, `Family_ID`, `Old_Shelter_ID`, `New_Shelter_ID`, `Old_Status`, `New_Status`
        ) VALUES (
            NEW.`Allocation_ID`, NEW.`Family_ID`, OLD.`Shelter_ID`, NEW.`Shelter_ID`, OLD.`Status`, NEW.`Status`
        );
    END IF;
END$$

DELIMITER ;

-- =====================================================================
-- EXECUTION & DEMONSTRATION STATEMENTS
-- =====================================================================

-- 1. Execute Cursor Program 1
CALL `sp_scan_low_inventory_alerts`(200, @alerts_logged);
SELECT @alerts_logged AS Total_Alerts_Created;
SELECT Alert_ID, Shelter_ID, Item_ID, Current_Qty, Alert_Level, Alert_Message FROM `LOW_STOCK_ALERT`;

-- 2. Execute Cursor Program 2
CALL `sp_refresh_shelter_occupancy_status`(@checked, @full_count);
SELECT @checked AS Shelters_Checked, @full_count AS Marked_Full;
SELECT Shelter_ID, Shelter_Name, Capacity, Status FROM `SHELTER`;

-- 3. Execute Stored Procedure 1
CALL `sp_issue_relief_distribution`(104, 1, 1, 5, '2026-10-18', @dist_msg);
SELECT @dist_msg AS Procedure_Result;

-- 4. Execute Stored Procedure 2
CALL `sp_admit_family_to_shelter`(105, 2, 4, '2026-10-18', @new_alloc_id, @admit_msg);
SELECT @new_alloc_id AS New_Allocation_ID, @admit_msg AS Admission_Status;

-- 5. Execute User-Defined Function 1
SELECT Shelter_ID, Shelter_Name, Capacity,
       `fn_get_shelter_remaining_capacity`(Shelter_ID) AS Remaining_Beds
FROM `SHELTER`;
SELECT `fn_get_shelter_remaining_capacity`(999) AS Invalid_Shelter_Test;

-- 6. Execute User-Defined Function 2
SELECT Family_ID, Head_Name, Family_Size,
       `fn_get_family_total_aid_received`(Family_ID) AS Total_Relief_Units
FROM `AFFECTED_FAMILY`;
SELECT `fn_get_family_total_aid_received`(999) AS Invalid_Family_Test;

-- 7. Demonstrate Trigger 1 (Automatic validation: block over-stock distribution)
-- Expected error: Trigger Validation Failed: Distributed quantity exceeds available stock.
INSERT INTO `RELIEF_DISTRIBUTION` (`Family_ID`, `Item_ID`, `Shelter_ID`, `Quantity`, `Distribution_Date`)
VALUES (101, 1, 1, 5000, '2026-10-18');

-- 8. Demonstrate Trigger 2 (Automatic audit logging on transfer/checkout + rule block)
UPDATE `SHELTER_ALLOCATION`
SET `Status` = 'Checked_Out', `Departure_Date` = '2026-10-18'
WHERE `Allocation_ID` = 504;

SELECT Log_ID, Allocation_ID, Family_ID, Old_Status, New_Status, Changed_At
FROM `ALLOCATION_AUDIT_LOG`;
-- ============================================================
-- Project-ReliefHub (ESRMS) - Phase 2: ER Modeling and Table Design
-- ============================================================

CREATE DATABASE IF NOT EXISTS `reliefhub_esrms`;
USE `reliefhub_esrms`;

DROP TABLE IF EXISTS `VOLUNTEER`;
DROP TABLE IF EXISTS `ORGANIZATION`;
DROP TABLE IF EXISTS `RELIEF_DISTRIBUTION`;
DROP TABLE IF EXISTS `RELIEF_REQUEST`;
DROP TABLE IF EXISTS `INVENTORY`;
DROP TABLE IF EXISTS `RELIEF_ITEM`;
DROP TABLE IF EXISTS `SHELTER_ALLOCATION`;
DROP TABLE IF EXISTS `SHELTER`;
DROP TABLE IF EXISTS `AFFECTED_FAMILY`;
DROP TABLE IF EXISTS `DISASTER`;

-- 1. DISASTER
CREATE TABLE `DISASTER` (
    `Disaster_ID` INT NOT NULL AUTO_INCREMENT,
    `Disaster_Name` VARCHAR(100) NOT NULL,
    `Disaster_Type` VARCHAR(50) NOT NULL,
    `Start_Date` DATE NOT NULL,
    `End_Date` DATE NULL,
    `Severity` VARCHAR(20) NOT NULL DEFAULT 'Medium',
    `Location` VARCHAR(150) NOT NULL,
    `Status` VARCHAR(20) NOT NULL DEFAULT 'Active',
    PRIMARY KEY (`Disaster_ID`),
    CONSTRAINT `chk_disaster_status` CHECK (`Status` IN ('Active', 'Closed', 'Cancelled')),
    CONSTRAINT `chk_disaster_dates` CHECK (`End_Date` IS NULL OR `End_Date` >= `Start_Date`)
);

-- 2. AFFECTED_FAMILY
CREATE TABLE `AFFECTED_FAMILY` (
    `Family_ID` INT NOT NULL AUTO_INCREMENT,
    `Head_Name` VARCHAR(100) NOT NULL,
    `Phone` VARCHAR(20) NULL,
    `Family_Size` INT NOT NULL DEFAULT 1,
    `Address` TEXT NOT NULL,
    `Disaster_ID` INT NOT NULL,
    PRIMARY KEY (`Family_ID`),
    CONSTRAINT `chk_family_size` CHECK (`Family_Size` > 0),
    FOREIGN KEY (`Disaster_ID`) REFERENCES `DISASTER` (`Disaster_ID`)
);

-- 3. SHELTER
CREATE TABLE `SHELTER` (
    `Shelter_ID` INT NOT NULL AUTO_INCREMENT,
    `Shelter_Name` VARCHAR(100) NOT NULL,
    `Location` VARCHAR(150) NOT NULL,
    `Capacity` INT NOT NULL,
    `Status` VARCHAR(20) NOT NULL DEFAULT 'Available',
    PRIMARY KEY (`Shelter_ID`),
    CONSTRAINT `chk_shelter_capacity` CHECK (`Capacity` > 0),
    CONSTRAINT `chk_shelter_status` CHECK (`Status` IN ('Available', 'Full', 'Closed'))
);

-- 4. SHELTER_ALLOCATION
CREATE TABLE `SHELTER_ALLOCATION` (
    `Allocation_ID` INT NOT NULL AUTO_INCREMENT,
    `Family_ID` INT NOT NULL,
    `Shelter_ID` INT NOT NULL,
    `Arrival_Date` DATE NOT NULL,
    `Departure_Date` DATE NULL,
    `Number_of_People` INT NOT NULL,
    `Status` VARCHAR(20) NOT NULL DEFAULT 'Active',
    PRIMARY KEY (`Allocation_ID`),
    CONSTRAINT `chk_alloc_people` CHECK (`Number_of_People` > 0),
    CONSTRAINT `chk_alloc_dates` CHECK (`Departure_Date` IS NULL OR `Departure_Date` >= `Arrival_Date`),
    FOREIGN KEY (`Family_ID`) REFERENCES `AFFECTED_FAMILY` (`Family_ID`),
    FOREIGN KEY (`Shelter_ID`) REFERENCES `SHELTER` (`Shelter_ID`)
);

-- 5. RELIEF_ITEM
CREATE TABLE `RELIEF_ITEM` (
    `Item_ID` INT NOT NULL AUTO_INCREMENT,
    `Item_Name` VARCHAR(100) NOT NULL UNIQUE,
    `Category` VARCHAR(50) NOT NULL,
    `Unit` VARCHAR(20) NOT NULL,
    PRIMARY KEY (`Item_ID`)
);

-- 6. INVENTORY
CREATE TABLE `INVENTORY` (
    `Inventory_ID` INT NOT NULL AUTO_INCREMENT,
    `Shelter_ID` INT NOT NULL,
    `Item_ID` INT NOT NULL,
    `Quantity` INT NOT NULL DEFAULT 0,
    `Last_Updated` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`Inventory_ID`),
    CONSTRAINT `uq_shelter_item` UNIQUE (`Shelter_ID`, `Item_ID`),
    CONSTRAINT `chk_inventory_qty` CHECK (`Quantity` >= 0),
    FOREIGN KEY (`Shelter_ID`) REFERENCES `SHELTER` (`Shelter_ID`),
    FOREIGN KEY (`Item_ID`) REFERENCES `RELIEF_ITEM` (`Item_ID`)
);

-- 7. RELIEF_REQUEST
CREATE TABLE `RELIEF_REQUEST` (
    `Request_ID` INT NOT NULL AUTO_INCREMENT,
    `Family_ID` INT NOT NULL,
    `Item_ID` INT NOT NULL,
    `Quantity_Requested` INT NOT NULL DEFAULT 1,
    `Request_Date` DATE NOT NULL,
    `Status` VARCHAR(20) NOT NULL DEFAULT 'Pending',
    `Priority` VARCHAR(20) NOT NULL DEFAULT 'Medium',
    PRIMARY KEY (`Request_ID`),
    CONSTRAINT `chk_req_qty` CHECK (`Quantity_Requested` > 0),
    CONSTRAINT `chk_req_status` CHECK (`Status` IN ('Pending', 'Approved', 'Rejected', 'Fulfilled')),
    CONSTRAINT `chk_req_priority` CHECK (`Priority` IN ('Low', 'Medium', 'High', 'Critical')),
    FOREIGN KEY (`Family_ID`) REFERENCES `AFFECTED_FAMILY` (`Family_ID`),
    FOREIGN KEY (`Item_ID`) REFERENCES `RELIEF_ITEM` (`Item_ID`)
);

-- 8. RELIEF_DISTRIBUTION
CREATE TABLE `RELIEF_DISTRIBUTION` (
    `Distribution_ID` INT NOT NULL AUTO_INCREMENT,
    `Family_ID` INT NOT NULL,
    `Item_ID` INT NOT NULL,
    `Shelter_ID` INT NOT NULL,
    `Quantity` INT NOT NULL DEFAULT 1,
    `Distribution_Date` DATE NOT NULL,
    PRIMARY KEY (`Distribution_ID`),
    CONSTRAINT `chk_dist_qty` CHECK (`Quantity` > 0),
    FOREIGN KEY (`Family_ID`) REFERENCES `AFFECTED_FAMILY` (`Family_ID`),
    FOREIGN KEY (`Item_ID`) REFERENCES `RELIEF_ITEM` (`Item_ID`),
    FOREIGN KEY (`Shelter_ID`) REFERENCES `SHELTER` (`Shelter_ID`)
);

-- 9. ORGANIZATION
CREATE TABLE `ORGANIZATION` (
    `Organization_ID` INT NOT NULL AUTO_INCREMENT,
    `Organization_Name` VARCHAR(100) NOT NULL UNIQUE,
    `Type` VARCHAR(50) NOT NULL,
    `Phone` VARCHAR(20) NOT NULL,
    `Location` VARCHAR(150) NOT NULL,
    PRIMARY KEY (`Organization_ID`)
);

-- 10. VOLUNTEER
CREATE TABLE `VOLUNTEER` (
    `Volunteer_ID` INT NOT NULL AUTO_INCREMENT,
    `Name` VARCHAR(100) NOT NULL,
    `Phone` VARCHAR(20) NOT NULL,
    `Skill` VARCHAR(100) NOT NULL,
    `Availability` VARCHAR(30) NOT NULL DEFAULT 'Available',
    `Organization_ID` INT NOT NULL,
    PRIMARY KEY (`Volunteer_ID`),
    FOREIGN KEY (`Organization_ID`) REFERENCES `ORGANIZATION` (`Organization_ID`)
);
-- ==================================================================
-- Project-ReliefHub: Emergency Shelter and Relief Management System (ESRMS)
-- Phase 3 Project Submission: Database Normalization & Table Implementation
-- =====================================================================

DROP DATABASE IF EXISTS `reliefhub_esrms`;
CREATE DATABASE `reliefhub_esrms`;
USE `reliefhub_esrms`;

-- ---------------------------------------------------------------------
-- 1. DISASTER (BCNF)
-- ---------------------------------------------------------------------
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

-- ---------------------------------------------------------------------
-- 2. ORGANIZATION (BCNF)
-- ---------------------------------------------------------------------
CREATE TABLE `ORGANIZATION` (
    `Organization_ID` INT NOT NULL AUTO_INCREMENT,
    `Organization_Name` VARCHAR(100) NOT NULL UNIQUE,
    `Type` VARCHAR(50) NOT NULL,
    `Phone` VARCHAR(20) NOT NULL,
    `Location` VARCHAR(150) NOT NULL,
    PRIMARY KEY (`Organization_ID`)
);

-- ---------------------------------------------------------------------
-- 3. SHELTER (BCNF)
-- ---------------------------------------------------------------------
CREATE TABLE `SHELTER` (
    `Shelter_ID` INT NOT NULL AUTO_INCREMENT,
    `Shelter_Name` VARCHAR(100) NOT NULL,
    `Location` VARCHAR(150) NOT NULL,
    `Capacity` INT NOT NULL,
    `Status` VARCHAR(20) NOT NULL DEFAULT 'Available',
    `Organization_ID` INT NOT NULL,
    PRIMARY KEY (`Shelter_ID`),
    FOREIGN KEY (`Organization_ID`) REFERENCES `ORGANIZATION` (`Organization_ID`),
    CONSTRAINT `chk_shelter_capacity` CHECK (`Capacity` > 0),
    CONSTRAINT `chk_shelter_status` CHECK (`Status` IN ('Available', 'Full', 'Closed'))
);

-- ---------------------------------------------------------------------
-- 4. AFFECTED_FAMILY (BCNF)
-- ---------------------------------------------------------------------
CREATE TABLE `AFFECTED_FAMILY` (
    `Family_ID` INT NOT NULL AUTO_INCREMENT,
    `Head_Name` VARCHAR(100) NOT NULL,
    `Phone` VARCHAR(20) NULL,
    `Family_Size` INT NOT NULL DEFAULT 1,
    `Address` TEXT NOT NULL,
    `Disaster_ID` INT NOT NULL,
    PRIMARY KEY (`Family_ID`),
    FOREIGN KEY (`Disaster_ID`) REFERENCES `DISASTER` (`Disaster_ID`),
    CONSTRAINT `chk_family_size` CHECK (`Family_Size` > 0)
);

-- ---------------------------------------------------------------------
-- 5. SHELTER_ALLOCATION (BCNF)
-- ---------------------------------------------------------------------
CREATE TABLE `SHELTER_ALLOCATION` (
    `Allocation_ID` INT NOT NULL AUTO_INCREMENT,
    `Family_ID` INT NOT NULL,
    `Shelter_ID` INT NOT NULL,
    `Arrival_Date` DATE NOT NULL,
    `Departure_Date` DATE NULL,
    `Number_of_People` INT NOT NULL,
    `Status` VARCHAR(20) NOT NULL DEFAULT 'Active',
    PRIMARY KEY (`Allocation_ID`),
    FOREIGN KEY (`Family_ID`) REFERENCES `AFFECTED_FAMILY` (`Family_ID`),
    FOREIGN KEY (`Shelter_ID`) REFERENCES `SHELTER` (`Shelter_ID`),
    CONSTRAINT `chk_alloc_people` CHECK (`Number_of_People` > 0),
    CONSTRAINT `chk_alloc_dates` CHECK (`Departure_Date` IS NULL OR `Departure_Date` >= `Arrival_Date`)
);

-- ---------------------------------------------------------------------
-- 6. RELIEF_ITEM (BCNF)
-- ---------------------------------------------------------------------
CREATE TABLE `RELIEF_ITEM` (
    `Item_ID` INT NOT NULL AUTO_INCREMENT,
    `Item_Name` VARCHAR(100) NOT NULL UNIQUE,
    `Category` VARCHAR(50) NOT NULL,
    `Unit` VARCHAR(20) NOT NULL,
    PRIMARY KEY (`Item_ID`),
    CONSTRAINT `chk_item_category` CHECK (`Category` IN ('Food', 'Water', 'Medical', 'Bedding', 'Hygiene', 'Other'))
);

-- ---------------------------------------------------------------------
-- 7. INVENTORY (BCNF)
-- ---------------------------------------------------------------------
CREATE TABLE `INVENTORY` (
    `Inventory_ID` INT NOT NULL AUTO_INCREMENT,
    `Shelter_ID` INT NOT NULL,
    `Item_ID` INT NOT NULL,
    `Quantity` INT NOT NULL DEFAULT 0,
    `Last_Updated` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`Inventory_ID`),
    CONSTRAINT `uq_shelter_item` UNIQUE (`Shelter_ID`, `Item_ID`),
    FOREIGN KEY (`Shelter_ID`) REFERENCES `SHELTER` (`Shelter_ID`),
    FOREIGN KEY (`Item_ID`) REFERENCES `RELIEF_ITEM` (`Item_ID`),
    CONSTRAINT `chk_inventory_qty` CHECK (`Quantity` >= 0)
);

-- ---------------------------------------------------------------------
-- 8. RELIEF_REQUEST (BCNF)
-- ---------------------------------------------------------------------
CREATE TABLE `RELIEF_REQUEST` (
    `Request_ID` INT NOT NULL AUTO_INCREMENT,
    `Family_ID` INT NOT NULL,
    `Item_ID` INT NOT NULL,
    `Quantity_Requested` INT NOT NULL DEFAULT 1,
    `Request_Date` DATE NOT NULL,
    `Status` VARCHAR(20) NOT NULL DEFAULT 'Pending',
    `Priority` VARCHAR(20) NOT NULL DEFAULT 'Medium',
    PRIMARY KEY (`Request_ID`),
    FOREIGN KEY (`Family_ID`) REFERENCES `AFFECTED_FAMILY` (`Family_ID`),
    FOREIGN KEY (`Item_ID`) REFERENCES `RELIEF_ITEM` (`Item_ID`),
    CONSTRAINT `chk_req_qty` CHECK (`Quantity_Requested` > 0),
    CONSTRAINT `chk_req_status` CHECK (`Status` IN ('Pending', 'Approved', 'Rejected', 'Fulfilled')),
    CONSTRAINT `chk_req_priority` CHECK (`Priority` IN ('Low', 'Medium', 'High', 'Critical'))
);

-- ---------------------------------------------------------------------
-- 9. RELIEF_DISTRIBUTION (BCNF)
-- ---------------------------------------------------------------------
CREATE TABLE `RELIEF_DISTRIBUTION` (
    `Distribution_ID` INT NOT NULL AUTO_INCREMENT,
    `Family_ID` INT NOT NULL,
    `Item_ID` INT NOT NULL,
    `Shelter_ID` INT NOT NULL,
    `Quantity` INT NOT NULL DEFAULT 1,
    `Distribution_Date` DATE NOT NULL,
    PRIMARY KEY (`Distribution_ID`),
    FOREIGN KEY (`Family_ID`) REFERENCES `AFFECTED_FAMILY` (`Family_ID`),
    FOREIGN KEY (`Item_ID`) REFERENCES `RELIEF_ITEM` (`Item_ID`),
    FOREIGN KEY (`Shelter_ID`) REFERENCES `SHELTER` (`Shelter_ID`),
    CONSTRAINT `chk_dist_qty` CHECK (`Quantity` > 0)
);

-- ---------------------------------------------------------------------
-- 10. VOLUNTEER (BCNF)
-- ---------------------------------------------------------------------
CREATE TABLE `VOLUNTEER` (
    `Volunteer_ID` INT NOT NULL AUTO_INCREMENT,
    `Name` VARCHAR(100) NOT NULL,
    `Phone` VARCHAR(20) NOT NULL,
    `Skill` VARCHAR(100) NOT NULL,
    `Availability` VARCHAR(30) NOT NULL DEFAULT 'Available',
    `Organization_ID` INT NOT NULL,
    PRIMARY KEY (`Volunteer_ID`),
    FOREIGN KEY (`Organization_ID`) REFERENCES `ORGANIZATION` (`Organization_ID`),
    CONSTRAINT `chk_vol_availability` CHECK (`Availability` IN ('Available', 'Deployed', 'On Leave'))
);

-- =====================================================================
-- SAMPLE DATA INSERTION (DML)
-- ==========================================
-- Disasters
INSERT INTO `DISASTER` (`Disaster_ID`, `Disaster_Name`, `Disaster_Type`, `Start_Date`, `End_Date`, `Severity`, `Location`, `Status`) VALUES
(1, 'Cyclone Vardah', 'Cyclone', '2026-10-01', '2026-10-08', 'Critical', 'Chennai Coastal Zone', 'Closed'),
(2, 'Assam River Flood', 'Flood', '2026-10-12', NULL, 'High', 'Brahmaputra Valley, Assam', 'Active'),
(3, 'Wayanad Landslide', 'Landslide', '2026-10-15', NULL, 'Critical', 'Meppadi, Wayanad', 'Active');

-- Organizations
INSERT INTO `ORGANIZATION` (`Organization_ID`, `Organization_Name`, `Type`, `Phone`, `Location`) VALUES
(1, 'Indian Red Cross Society', 'NGO', '+91-11-23716441', 'National Headquarters, New Delhi'),
(2, 'National Disaster Response Force', 'Government Agency', '+91-11-24363260', 'NDRF HQ, New Delhi'),
(3, 'Oxfam Humanitarian India', 'International NGO', '+91-11-46538000', 'Regional Logistics Hub, Guwahati');

-- Shelters
INSERT INTO `SHELTER` (`Shelter_ID`, `Shelter_Name`, `Location`, `Capacity`, `Status`, `Organization_ID`) VALUES
(1, 'Central Relief Camp Alpha', 'Indoor Stadium Complex, Guwahati', 450, 'Available', 1),
(2, 'Govt Higher Secondary Camp', 'Model School Campus, Silchar', 250, 'Available', 1),
(3, 'Hillside Evacuation Center', 'Community Hall, Kalpetta, Wayanad', 180, 'Available', 2),
(4, 'Coastal Resettlement Center', 'Port Community Center, Chennai', 300, 'Closed', 3);

-- Affected Families
INSERT INTO `AFFECTED_FAMILY` (`Family_ID`, `Head_Name`, `Phone`, `Family_Size`, `Address`, `Disaster_ID`) VALUES
(101, 'Bhaben Hazarika', '+91-9864011223', 5, 'Village Majuli, Sector 4, Assam', 2),
(102, 'Ramesh Chandra Das', '+91-9435099881', 4, 'Ward 7, Silchar Riverbank, Assam', 2),
(103, 'Sujatha Varghese', '+91-9744155662', 3, 'Chooralmala Estate Line, Wayanad', 3),
(104, 'Manoj Kumar Nath', '+91-9854233441', 6, 'Kaziranga Buffer Village 2, Assam', 2),
(105, 'Karthik Subramanian', '+91-9840177889', 4, 'Fishermen Colony, Ennore, Chennai', 1);

-- Shelter Allocations
INSERT INTO `SHELTER_ALLOCATION` (`Allocation_ID`, `Family_ID`, `Shelter_ID`, `Arrival_Date`, `Departure_Date`, `Number_of_People`, `Status`) VALUES
(501, 101, 1, '2026-10-13', NULL, 5, 'Active'),
(502, 102, 2, '2026-10-14', NULL, 4, 'Active'),
(503, 103, 3, '2026-10-16', NULL, 3, 'Active'),
(504, 104, 1, '2026-10-16', NULL, 6, 'Active'),
(505, 105, 4, '2026-10-02', '2026-10-09', 4, 'Checked_Out');

-- Relief Items
INSERT INTO `RELIEF_ITEM` (`Item_ID`, `Item_Name`, `Category`, `Unit`) VALUES
(1, 'Packaged Ready-to-Eat Food', 'Food', 'Carton (24 meals)'),
(2, 'Purified Drinking Water 1L', 'Water', 'Crate (12 bottles)'),
(3, 'Trauma & Emergency First Aid Kit', 'Medical', 'Kit'),
(4, 'Woolen Thermal Blanket', 'Bedding', 'Piece'),
(5, 'Family Hygiene & Sanitation Kit', 'Hygiene', 'Kit'),
(6, 'Infant Nutrition Formula Pack', 'Food', 'Tin (800g)');

-- Shelter Inventory
INSERT INTO `INVENTORY` (`Inventory_ID`, `Shelter_ID`, `Item_ID`, `Quantity`, `Last_Updated`) VALUES
(1, 1, 1, 350, '2026-10-16 09:30:00'),
(2, 1, 2, 800, '2026-10-16 09:30:00'),
(3, 1, 4, 200, '2026-10-16 11:15:00'),
(4, 2, 1, 180, '2026-10-15 14:00:00'),
(5, 2, 2, 450, '2026-10-15 14:00:00'),
(6, 2, 5, 90,  '2026-10-15 16:30:00'),
(7, 3, 3, 75,  '2026-10-16 08:00:00'),
(8, 3, 4, 140, '2026-10-16 08:00:00');

-- Relief Requests
INSERT INTO `RELIEF_REQUEST` (`Request_ID`, `Family_ID`, `Item_ID`, `Quantity_Requested`, `Request_Date`, `Status`, `Priority`) VALUES
(801, 101, 4, 3, '2026-10-14', 'Fulfilled', 'High'),
(802, 103, 3, 2, '2026-10-16', 'Approved',  'Critical'),
(803, 104, 6, 2, '2026-10-17', 'Pending',   'Critical'),
(804, 102, 5, 1, '2026-10-15', 'Fulfilled', 'Medium'),
(805, 101, 1, 2, '2026-10-17', 'Approved',  'High');

-- Relief Distribution
INSERT INTO `RELIEF_DISTRIBUTION` (`Distribution_ID`, `Family_ID`, `Item_ID`, `Shelter_ID`, `Quantity`, `Distribution_Date`) VALUES
(901, 101, 4, 1, 3, '2026-10-14'),
(902, 102, 5, 2, 1, '2026-10-15'),
(903, 101, 2, 1, 4, '2026-10-15'),
(904, 103, 4, 3, 2, '2026-10-16'),
(905, 104, 1, 1, 2, '2026-10-17');

-- Volunteers
INSERT INTO `VOLUNTEER` (`Volunteer_ID`, `Name`, `Phone`, `Skill`, `Availability`, `Organization_ID`) VALUES
(301, 'Ananya Sharma', '+91-9811223344', 'First Aid & Triage', 'Deployed', 1),
(302, 'Dr. Arindam Borah', '+91-9435012345', 'Trauma Surgery', 'Deployed', 2),
(303, 'Pooja Nair', '+91-9744098765', 'Supply Chain Logistics', 'Available', 1),
(304, 'Gaurav Sen', '+91-9833445566', 'Search and Rescue', 'Deployed', 2),
(305, 'Nandita Goswami', '+91-9864077889', 'Child Psychosocial Care', 'Available', 3);

-- =====================================================================
-- MULTI-TABLE JOIN VERIFICATION QUERIES
-- =====================================================================

-- Query 1: Active Shelter Lodging Manifest (4-Table JOIN)
SELECT 
    f.Family_ID,
    f.Head_Name,
    f.Family_Size,
    s.Shelter_Name,
    s.Location AS Shelter_Location,
    a.Arrival_Date,
    a.Status AS Allocation_Status,
    d.Disaster_Name
FROM AFFECTED_FAMILY f
INNER JOIN SHELTER_ALLOCATION a ON f.Family_ID = a.Family_ID
INNER JOIN SHELTER s ON a.Shelter_ID = s.Shelter_ID
INNER JOIN DISASTER d ON f.Disaster_ID = d.Disaster_ID
WHERE a.Status = 'Active'
ORDER BY a.Arrival_Date ASC;

-- Query 2: Multi-Shelter Inventory Stock Level Audit (3-Table JOIN)
SELECT 
    s.Shelter_Name,
    s.Location AS Depot_Location,
    i.Category,
    i.Item_Name,
    inv.Quantity AS Stock_On_Hand,
    i.Unit
FROM INVENTORY inv
INNER JOIN SHELTER s ON inv.Shelter_ID = s.Shelter_ID
INNER JOIN RELIEF_ITEM i ON inv.Item_ID = i.Item_ID
WHERE inv.Quantity > 0
ORDER BY s.Shelter_Name, inv.Quantity DESC;

-- Query 3: Urgent Family Aid Requisitions & Priority Triage (3-Table JOIN)
SELECT 
    r.Request_ID,
    f.Head_Name AS Family_Head,
    f.Phone AS Contact_Number,
    i.Item_Name AS Requested_Supply,
    r.Quantity_Requested,
    r.Request_Date,
    r.Priority,
    r.Status AS Request_Status
FROM RELIEF_REQUEST r
INNER JOIN AFFECTED_FAMILY f ON r.Family_ID = f.Family_ID
INNER JOIN RELIEF_ITEM i ON r.Item_ID = i.Item_ID
WHERE r.Status IN ('Pending', 'Approved')
ORDER BY FIELD(r.Priority, 'Critical', 'High', 'Medium', 'Low'), r.Request_Date ASC;

-- Query 4: Verified Aid Handover Distribution Audit (4-Table JOIN)
SELECT 
    d.Distribution_ID,
    d.Distribution_Date,
    f.Head_Name AS Beneficiary_Head,
    s.Shelter_Name AS Issuing_Depot,
    i.Item_Name AS Distributed_Item,
    d.Quantity,
    i.Unit
FROM RELIEF_DISTRIBUTION d
INNER JOIN AFFECTED_FAMILY f ON d.Family_ID = f.Family_ID
INNER JOIN SHELTER s ON d.Shelter_ID = s.Shelter_ID
INNER JOIN RELIEF_ITEM i ON d.Item_ID = i.Item_ID
ORDER BY d.Distribution_Date DESC, d.Distribution_ID DESC;

-- Query 5: Volunteer Deployment & Organization Roster (2-Table JOIN)
SELECT 
    v.Volunteer_ID,
    v.Name AS Volunteer_Name,
    v.Phone AS Contact_Phone,
    v.Skill AS Assigned_Capability,
    v.Availability,
    o.Organization_Name,
    o.Type AS Organization_Type
FROM VOLUNTEER v
INNER JOIN ORGANIZATION o ON v.Organization_ID = o.Organization_ID
ORDER BY v.Availability, v.Name ASC;

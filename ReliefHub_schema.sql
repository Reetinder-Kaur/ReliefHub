
-- ============================================================
-- PHASE 3: UNIVERSAL RELATION (NORMALIZATION DEMONSTRATION)
-- ============================================================

CREATE TABLE RELIEFHUB_UNIVERSAL (
  
    Disaster_ID INT,
    Disaster_Name VARCHAR(100),
    Disaster_Type VARCHAR(50),
    Disaster_Start_Date DATE,
    Disaster_Severity VARCHAR(20),
    Disaster_Location VARCHAR(150),

  
    Organization_ID INT,
    Organization_Name VARCHAR(100),
    Organization_Type VARCHAR(50),
    Organization_Phone VARCHAR(20),

    -- Shelter attributes
    Shelter_ID INT,
    Shelter_Name VARCHAR(100),
    Shelter_Location VARCHAR(150),
    Shelter_Capacity INT,

  
    Family_ID INT,
    Head_Name VARCHAR(100),
    Family_Phone VARCHAR(20),
    Family_Size INT,
    Family_Address TEXT,

    Allocation_ID INT,
    Arrival_Date DATE,
    Departure_Date DATE,
    Number_of_People INT,
    Allocation_Status VARCHAR(20),

 
    Item_ID INT,
    Item_Name VARCHAR(100),
    Item_Category VARCHAR(50),
    Item_Unit VARCHAR(20),

 
    Inventory_ID INT,
    Inventory_Quantity INT,
    Last_Updated TIMESTAMP,

  
    Request_ID INT,
    Quantity_Requested INT,
    Request_Date DATE,
    Request_Status VARCHAR(20),
    Priority VARCHAR(20),


    Distribution_ID INT,
    Distribution_Quantity INT,
    Distribution_Date DATE,


    Volunteer_ID INT,
    Volunteer_Name VARCHAR(100),
    Volunteer_Phone VARCHAR(20),
    Volunteer_Skill VARCHAR(100),
    Volunteer_Availability VARCHAR(30)
);

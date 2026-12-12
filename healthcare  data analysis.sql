CREATE DATABASE IF NOT EXISTS hospital_analytics;
USE hospital_analytics;

-- 1. PATIENTS (parent table)
DROP TABLE patients;
CREATE TABLE IF NOT EXISTS patients (
    Id VARCHAR(36) PRIMARY KEY,
    BIRTHDATE DATE,
    DEATHDATE DATE,
    PREFIX VARCHAR(20),
    FIRST VARCHAR(100),
    LAST VARCHAR(100),
    SUFFIX VARCHAR(20),
    MAIDEN VARCHAR(100),
    MARITAL VARCHAR(10),
    RACE VARCHAR(100),
    ETHNICITY VARCHAR(100),
    GENDER VARCHAR(10),
    BIRTHPLACE VARCHAR(255),
    ADDRESS VARCHAR(255),
    CITY VARCHAR(100),
    STATE VARCHAR(100),
    COUNTY VARCHAR(100),
    ZIP VARCHAR(20),
    LAT DECIMAL(10,7),
    LON DECIMAL(10,7)
);
SHOW VARIABLES LIKE 'secure_file_priv';
select count(*) from patients;
LOAD DATA LOW_PRIORITY INFILE
'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/patients.csv'
IGNORE
INTO TABLE patients
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Id, BIRTHDATE, DEATHDATE, PREFIX, `FIRST`, `LAST`, SUFFIX, MAIDEN, MARITAL, RACE, ETHNICITY, GENDER, BIRTHPLACE, ADDRESS, CITY, STATE, COUNTY, ZIP, LAT, LON);
SHOW WARNINGS;
select * from patients;

select count(*) from patients;

CREATE TABLE IF NOT EXISTS organizations (
    Id VARCHAR(36) PRIMARY KEY,
    NAME VARCHAR(255),
    ADDRESS VARCHAR(255),
    CITY VARCHAR(100),
    STATE VARCHAR(100),
    ZIP VARCHAR(20),
    LAT DECIMAL(10,7),
    LON DECIMAL(10,7),
    PHONE VARCHAR(20),
    REVENUE DECIMAL(15,2),
    UTILIZATION INT
);
select * from organizations;
select count(*)  organizations;

CREATE TABLE IF NOT EXISTS payers (
    Id VARCHAR(36) PRIMARY KEY,
    NAME VARCHAR(255),
    ADDRESS VARCHAR(255),
    CITY VARCHAR(100),
    STATE_HEADQUARTERED VARCHAR(50),
    ZIP VARCHAR(20),
    PHONE VARCHAR(50)
);
select * from payers;
select count(*) from payers;

DROP TABLE encounters;
CREATE TABLE IF NOT EXISTS encounters (
    Id VARCHAR(36) PRIMARY KEY,
    START DATETIME,
    STOP DATETIME,
    PATIENT VARCHAR(36),
    ORGANIZATION VARCHAR(36),
    PAYER VARCHAR(36),
    ENCOUNTERCLASS VARCHAR(50),
    CODE BIGINT,
    DESCRIPTION VARCHAR(255),
    BASE_ENCOUNTER_COST DECIMAL(12,2),
    TOTAL_CLAIM_COST DECIMAL(12,2),
    PAYER_COVERAGE DECIMAL(12,2),
    REASONCODE BIGINT,
    REASONDESCRIPTION VARCHAR(255),

    FOREIGN KEY (PATIENT) REFERENCES patients(Id),
    FOREIGN KEY (ORGANIZATION) REFERENCES organizations(Id),
    FOREIGN KEY (PAYER) REFERENCES payers(Id)
);
SHOW WARNINGS;
select * from encounters;
select count(*)  from encounters;
SHOW VARIABLES LIKE 'secure_file_priv';
LOAD DATA INFILE
'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/encounters.csv'
INTO TABLE encounters
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(@id, @start, @stop, PATIENT, ORGANIZATION, PAYER,
 ENCOUNTERCLASS, CODE, DESCRIPTION, BASE_ENCOUNTER_COST,
 TOTAL_CLAIM_COST, PAYER_COVERAGE, REASONCODE, REASONDESCRIPTION)
SET
    Id = @id,
    `START` = STR_TO_DATE(@start, '%Y-%m-%dT%H:%i:%SZ'),
    `STOP` = STR_TO_DATE(NULLIF(@stop, ''), '%Y-%m-%dT%H:%i:%SZ');
SHOW WARNINGS;
select count(*) from encounters;
select * from encounters;

CREATE TABLE IF NOT EXISTS procedures (
    START DATETIME,
    STOP DATETIME,
    PATIENT VARCHAR(36),
    ENCOUNTER VARCHAR(36),
    CODE BIGINT,
    DESCRIPTION VARCHAR(255),
    BASE_COST DECIMAL(12,2),
    REASONCODE BIGINT,
    REASONDESCRIPTION VARCHAR(255),

    FOREIGN KEY (PATIENT) REFERENCES patients(Id),
    FOREIGN KEY (ENCOUNTER) REFERENCES encounters(Id)
);
LOAD DATA INFILE
'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/procedures.csv'
INTO TABLE procedures
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(@start, @stop, PATIENT, ENCOUNTER, CODE,
 DESCRIPTION, @base_cost, @reasoncode, @reasondescription)
SET
    START = STR_TO_DATE(@start, '%Y-%m-%dT%H:%i:%SZ'),
    STOP = STR_TO_DATE(NULLIF(@stop, ''), '%Y-%m-%dT%H:%i:%SZ'),
    BASE_COST = NULLIF(@base_cost, ''),
    REASONCODE = NULLIF(@reasoncode, ''),
    REASONDESCRIPTION = NULLIF(@reasondescription, '');
select *  from procedures;
select count(*) from procedures;
show tables;

-- 1.Patient Demographics: Which age groups, genders, and races have the highest number of healthcare encounters? Compare their utilization patterns.
USE hospital_analytics;

SELECT
    CASE
        WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) < 18 THEN 'Below 18'
        WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) BETWEEN 18 AND 30 THEN '18-30'
        WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) BETWEEN 31 AND 45 THEN '31-45'
        WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) BETWEEN 46 AND 60 THEN '46-60'
        ELSE 'Above 60'
    END AS Age_Group,
    p.GENDER,
    p.RACE,
    COUNT(e.Id) AS Total_Encounters
FROM patients p
INNER JOIN encounters e
    ON p.Id = e.PATIENT
WHERE p.BIRTHDATE IS NOT NULL
GROUP BY Age_Group, p.GENDER, p.RACE
ORDER BY Total_Encounters DESC
LIMIT 1;



-- 2.Hospital Performance: Which organizations handle the most encounters, and how do their patient volumes compare with the overall average?
SELECT
    o.Id AS Organization_ID,
    o.NAME AS Organization_Name,
    COUNT(e.Id) AS Total_Encounters,
    COUNT(DISTINCT e.PATIENT) AS Total_Patients,
    ROUND(AVG_COUNT.Avg_Encounters, 2) AS Overall_Average
FROM organizations o
INNER JOIN encounters e
    ON o.Id = e.ORGANIZATION
CROSS JOIN (
    SELECT AVG(org_total) AS Avg_Encounters
    FROM (
        SELECT COUNT(*) AS org_total
        FROM encounters
        GROUP BY ORGANIZATION
    ) AS totals
) AS AVG_COUNT
GROUP BY o.Id, o.NAME, AVG_COUNT.Avg_Encounters
ORDER BY Total_Encounters DESC;

-- 3.Patient Analysis: Find patients who visited more than one organization. Show their visit counts and the organizations they visited.
SELECT
    e.PATIENT,
    COUNT(e.Id) AS Total_Visits,
    COUNT(DISTINCT e.ORGANIZATION) AS Total_Organizations,
    GROUP_CONCAT(DISTINCT o.NAME SEPARATOR ', ') AS Organizations_Visited
FROM encounters e
INNER JOIN organizations o
    ON e.ORGANIZATION = o.Id
GROUP BY e.PATIENT
HAVING COUNT(DISTINCT e.ORGANIZATION) > 1
ORDER BY Total_Organizations DESC, Total_Visits DESC;

-- 4.Payer Analysis: Which insurance providers cover the highest number of encounters, and which organizations depend most on each payer?
SELECT
    p.Id AS Payer_ID,
    p.NAME AS Payer_Name,
    COUNT(e.Id) AS Total_Encounters,
    COUNT(DISTINCT e.ORGANIZATION) AS Total_Organizations,
    GROUP_CONCAT(DISTINCT o.NAME SEPARATOR ', ') AS Organizations
FROM payers p
INNER JOIN encounters e
    ON p.Id = e.PAYER
INNER JOIN organizations o
    ON e.ORGANIZATION = o.Id
GROUP BY p.Id, p.NAME
ORDER BY Total_Encounters DESC;
-- 5.Healthcare Trends: How have patient encounters changed month by month and year by year? Identify periods with unusually high or low activity.
WITH Date_Data AS (
    SELECT
        DATE_FORMAT(`START`, '%Y-%m') AS Month_Period,
        YEAR(`START`) AS Year_Period
    FROM encounters
),
Monthly AS (
    SELECT Month_Period AS Period, COUNT(*) AS Visits
    FROM Date_Data
    GROUP BY Month_Period
),
Yearly AS (
    SELECT CAST(Year_Period AS CHAR) AS Period, COUNT(*) AS Visits
    FROM Date_Data
    GROUP BY Year_Period
),
Trends AS (
    SELECT 'Monthly' AS Type, Period, Visits FROM Monthly
    UNION ALL
    SELECT 'Yearly', Period, Visits FROM Yearly
)
SELECT *,
    RANK() OVER (PARTITION BY Type ORDER BY Visits DESC) AS Visit_Rank,
    LAG(Visits) OVER (PARTITION BY Type ORDER BY Period) AS Previous_Visits,
    CASE
        WHEN Visits > AVG(Visits) OVER (PARTITION BY Type) * 1.2 THEN 'High'
        WHEN Visits < AVG(Visits) OVER (PARTITION BY Type) * 0.8 THEN 'Low'
        ELSE 'Normal'
    END AS Activity
FROM Trends
ORDER BY Type, Period;
-- 6. Patient History: Identify patients with repeated encounters within 30 days. Calculate the number of repeat visits and the time between visits.
WITH Visit_Gaps AS (
    SELECT
        PATIENT,
        `START` AS Visit_Date,
        LAG(`START`) OVER (
            PARTITION BY PATIENT ORDER BY `START`
        ) AS Previous_Visit
    FROM encounters
),
Repeat_Visits AS (
    SELECT *,
        DATEDIFF(Visit_Date, Previous_Visit) AS Days_Between
    FROM Visit_Gaps
    WHERE Previous_Visit IS NOT NULL
)
SELECT
    PATIENT,
    COUNT(*) OVER (PARTITION BY PATIENT) AS Repeat_Visit_Count,
    Previous_Visit,
    Visit_Date,
    Days_Between
FROM Repeat_Visits
WHERE Days_Between BETWEEN 0 AND 30
ORDER BY Repeat_Visit_Count DESC, PATIENT;

-- 7.Organization Comparison: Find organizations whose encounter counts are above the average. Rank them from highest to lowest.
WITH Org_Visits AS (
    SELECT
        o.Id,
        o.NAME AS Organization,
        COUNT(e.Id) AS Total_Encounters
    FROM organizations o
    LEFT JOIN encounters e
        ON o.Id = e.ORGANIZATION
    GROUP BY o.Id, o.NAME
)
SELECT
    Id,
    Organization,
    Total_Encounters,
    ROUND(AVG(Total_Encounters) OVER(), 2) AS Overall_Average,
    RANK() OVER (ORDER BY Total_Encounters DESC) AS Org_Rank
FROM Org_Visits
ORDER BY Total_Encounters DESC;

-- 8.Data Quality: Identify duplicate records, missing values, invalid dates, and records with missing or unmatched patient, organization, or payer relationships.

WITH Duplicate_Records AS (
    SELECT PATIENT, ORGANIZATION, PAYER, `START`, STOP,
           COUNT(*) AS Total
    FROM encounters
    GROUP BY PATIENT, ORGANIZATION, PAYER, `START`, STOP
    HAVING COUNT(*) > 1
),
Quality_Checks AS (

    -- 1. Duplicate records
    SELECT 'Duplicate Encounters' AS Issue,
           COALESCE(SUM(Total - 1), 0) AS Issue_Count
    FROM Duplicate_Records

    UNION ALL

    -- 2. Missing values
    SELECT 'Missing Values',
           SUM(
               (PATIENT IS NULL) +
               (ORGANIZATION IS NULL) +
               (PAYER IS NULL) +
               (`START` IS NULL) +
               (STOP IS NULL)
           )
    FROM encounters

    UNION ALL

    -- 3. Invalid encounter dates
    SELECT 'Invalid Encounter Dates', COUNT(*)
    FROM encounters
    WHERE `START` > STOP

    UNION ALL

    -- 4. Invalid patient dates
    SELECT 'Invalid Patient Dates', COUNT(*)
    FROM patients
    WHERE BIRTHDATE > CURDATE()
       OR DEATHDATE < BIRTHDATE

    UNION ALL

    -- 5. Missing patient relationship
    SELECT 'Missing Patient', COUNT(*)
    FROM encounters
    WHERE PATIENT IS NULL

    UNION ALL

    -- 6. Unmatched patient relationship
    SELECT 'Unmatched Patient', COUNT(*)
    FROM encounters e
    LEFT JOIN patients p ON e.PATIENT = p.Id
    WHERE e.PATIENT IS NOT NULL AND p.Id IS NULL

    UNION ALL

    -- 7. Missing organization relationship
    SELECT 'Missing Organization', COUNT(*)
    FROM encounters
    WHERE ORGANIZATION IS NULL

    UNION ALL

    -- 8. Unmatched organization relationship
    SELECT 'Unmatched Organization', COUNT(*)
    FROM encounters e
    LEFT JOIN organizations o ON e.ORGANIZATION = o.Id
    WHERE e.ORGANIZATION IS NOT NULL AND o.Id IS NULL

    UNION ALL

    -- 9. Missing payer relationship
    SELECT 'Missing Payer', COUNT(*)
    FROM encounters
    WHERE PAYER IS NULL

    UNION ALL

    -- 10. Unmatched payer relationship
    SELECT 'Unmatched Payer', COUNT(*)
    FROM encounters e
    LEFT JOIN payers p ON e.PAYER = p.Id
    WHERE e.PAYER IS NOT NULL AND p.Id IS NULL
)
SELECT *
FROM Quality_Checks;

-- 9.Identify the most common birth years among patients and compare patient counts across birth-year groups.
SELECT
    YEAR(BIRTHDATE) AS Birth_Year,
    COUNT(*) AS Total_Patients
FROM patients
WHERE BIRTHDATE IS NOT NULL
GROUP BY YEAR(BIRTHDATE)
ORDER BY Total_Patients DESC;

-- 10.Encounter Duration Analysis: Find the average, minimum, and maximum duration of healthcare encounters for each organization.
WITH Duration_Data AS (
    SELECT
        ORGANIZATION,
        TIMESTAMPDIFF(HOUR, START, STOP) AS Duration
    FROM encounters
    WHERE STOP IS NOT NULL
)
SELECT
    o.NAME AS Organization,
    ROUND(AVG(d.Duration), 2) AS Avg_Duration,
    MIN(d.Duration) AS Min_Duration,
    MAX(d.Duration) AS Max_Duration
FROM Duration_Data d
JOIN organizations o ON d.ORGANIZATION = o.Id
GROUP BY o.Id, o.NAME;

-- 11.Uninsured Patient Analysis: Identify patients who have received healthcare services without insurance and calculate their total encounters.
WITH Uninsured AS (
    SELECT
        e.PATIENT,
        COUNT(e.Id) AS Total_Encounters
    FROM encounters e
    JOIN payers p ON e.PAYER = p.Id
    WHERE p.NAME = 'NO_INSURANCE'
    GROUP BY e.PATIENT
)
SELECT *
FROM Uninsured
ORDER BY Total_Encounters DESC;
-- 12. Procedure Analysis: Which procedures are performed most frequently, and which patients and organizations are associated with them?
SELECT
    pr.CODE,
    pr.DESCRIPTION,
    COUNT(*) AS Total_Procedures,
    COUNT(DISTINCT pr.PATIENT) AS Total_Patients,
    COUNT(DISTINCT e.ORGANIZATION) AS Total_Organizations,
    GROUP_CONCAT(DISTINCT o.NAME) AS Organizations,
    DENSE_RANK() OVER (ORDER BY COUNT(*) DESC) AS Procedure_Rank
FROM procedures pr
LEFT JOIN encounters e
    ON pr.ENCOUNTER = e.Id
LEFT JOIN organizations o
    ON e.ORGANIZATION = o.Id
GROUP BY pr.CODE, pr.DESCRIPTION
ORDER BY Total_Procedures DESC
LIMIT 20;
-- 13.Patient Segmentation: Divide patients into groups based on their number of encounters—High, Medium, and Low utilization. Compare the groups by age and gender.
WITH Patient_Visits AS (
    SELECT
        p.Id AS Patient_ID,
        TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) AS Age,
        p.GENDER,
        COUNT(e.Id) AS Total_Encounters
    FROM patients p
    LEFT JOIN encounters e
        ON p.Id = e.PATIENT
    GROUP BY p.Id, p.BIRTHDATE, p.GENDER
),
Patient_Segments AS (
    SELECT *,
        CASE
            WHEN Total_Encounters >= 30 THEN 'High'
            WHEN Total_Encounters BETWEEN 10 AND 29 THEN 'Medium'
            ELSE 'Low'
        END AS Utilization_Group
    FROM Patient_Visits 
)
SELECT
    Utilization_Group,
    COUNT(*) AS Total_Patients,
    ROUND(AVG(Age), 1) AS Average_Age,
    SUM(CASE WHEN GENDER = 'M' THEN 1 ELSE 0 END) AS Male_Patients,
    SUM(CASE WHEN GENDER = 'F' THEN 1 ELSE 0 END) AS Female_Patients,
    ROUND(AVG(Total_Encounters), 1) AS Average_Encounters
FROM Patient_Segments
GROUP BY Utilization_Group
ORDER BY
    CASE Utilization_Group
        WHEN 'High' THEN 1
        WHEN 'Medium' THEN 2
        WHEN 'Low' THEN 3
    END;
    
-- 14. Patient Activity Ranking: Rank patients based on their total encounters. Identify the top 10 patients and compare their activity with the overall patient average.
WITH Patient_Activity AS (
    SELECT
        PATIENT,
        COUNT(Id) AS Total_Encounters
    FROM encounters
    GROUP BY PATIENT
),
Patient_Ranking AS (
    SELECT
        PATIENT,
        Total_Encounters,
        DENSE_RANK() OVER (
            ORDER BY Total_Encounters DESC
        ) AS Patient_Rank,
        ROUND(AVG(Total_Encounters) OVER (), 2) AS Overall_Average
    FROM Patient_Activity
)
SELECT
    PATIENT,
    Total_Encounters,
    Patient_Rank,
    Overall_Average,
    ROUND(Total_Encounters - Overall_Average, 2) AS Difference_From_Average,
    CASE
        WHEN Total_Encounters > Overall_Average THEN 'Above Average'
        WHEN Total_Encounters < Overall_Average THEN 'Below Average'
        ELSE 'Equal to Average'
    END AS Activity_Status
FROM Patient_Ranking
WHERE Patient_Rank <= 10
ORDER BY Patient_Rank;

# 2
SELECT
    P.PATIENT,
    P.Total_Encounters,
    RANK() OVER (
        ORDER BY P.Total_Encounters DESC
    ) AS Patient_Rank,
    ROUND(A.Overall_Average, 2) AS Overall_Average,
    ROUND(
        P.Total_Encounters - A.Overall_Average, 2
    ) AS Difference_From_Average
FROM (
    SELECT
        PATIENT,
        COUNT(Id) AS Total_Encounters
    FROM encounters
    GROUP BY PATIENT
) AS P
CROSS JOIN (
    SELECT AVG(Visit_Count) AS Overall_Average
    FROM (
        SELECT COUNT(Id) AS Visit_Count
        FROM encounters
        GROUP BY PATIENT
    ) AS X
) AS A
ORDER BY P.Total_Encounters DESC
LIMIT 10;

#3
CREATE TEMPORARY TABLE Patient_Summary AS
SELECT
    PATIENT,
    COUNT(Id) AS Total_Encounters
FROM encounters
GROUP BY PATIENT;

SET @overall_avg = (
    SELECT AVG(Total_Encounters)
    FROM Patient_Summary
);
# 3
CREATE TEMPORARY TABLE Patient_Summary AS
SELECT
    PATIENT,
    COUNT(Id) AS Total_Encounters
FROM encounters
GROUP BY PATIENT;

SELECT
    PATIENT,
    Total_Encounters,
    @rank := @rank + 1 AS Patient_Rank,
    ROUND(@overall_avg, 2) AS Overall_Average,
    ROUND(Total_Encounters - @overall_avg, 2) AS Difference_From_Average,
    CASE
        WHEN Total_Encounters > @overall_avg THEN 'Above Average'
        WHEN Total_Encounters < @overall_avg THEN 'Below Average'
        ELSE 'Equal to Average'
    END AS Activity_Status
FROM Patient_Summary
CROSS JOIN (SELECT @rank := 0) AS Rank_Setup
ORDER BY Total_Encounters DESC
LIMIT 10;


-- 15.Repeat Visit Trends: Use LAG() to compare each patient's current encounter date with their previous encounter date. Identify patients whose visits are becoming more frequent.
WITH Visit_Gaps AS (
    SELECT
        PATIENT,
        `START` AS Current_Visit,
        LAG(`START`) OVER (
            PARTITION BY PATIENT
            ORDER BY `START`
        ) AS Previous_Visit
    FROM encounters
),
Visit_Comparison AS (
    SELECT
        PATIENT,
        Current_Visit,
        Previous_Visit,
        DATEDIFF(Current_Visit, Previous_Visit) AS Current_Gap,
        LAG(DATEDIFF(Current_Visit, Previous_Visit)) OVER (
            PARTITION BY PATIENT
            ORDER BY Current_Visit
        ) AS Previous_Gap
    FROM Visit_Gaps
    WHERE Previous_Visit IS NOT NULL
)
SELECT
    PATIENT,
    Current_Visit,
    Previous_Visit,
    Current_Gap,
    Previous_Gap,
    CASE
        WHEN Current_Gap < Previous_Gap THEN 'More Frequent'
        WHEN Current_Gap > Previous_Gap THEN 'Less Frequent'
        ELSE 'Same Frequency'
    END AS Visit_Trend
FROM Visit_Comparison
WHERE Current_Gap < Previous_Gap
ORDER BY PATIENT, Current_Visit;

#2
SELECT *
FROM (
    SELECT
        PATIENT,
        Current_Visit,
        Previous_Visit,
        Current_Gap,
        LAG(Current_Gap) OVER (
            PARTITION BY PATIENT
            ORDER BY Current_Visit
        ) AS Previous_Gap
    FROM (
        SELECT
            PATIENT,
            `START` AS Current_Visit,
            LAG(`START`) OVER (
                PARTITION BY PATIENT
                ORDER BY `START`
            ) AS Previous_Visit,
            DATEDIFF(
                `START`,
                LAG(`START`) OVER (
                    PARTITION BY PATIENT
                    ORDER BY `START`
                )
            ) AS Current_Gap
        FROM encounters
    ) AS Visit_Data
    WHERE Previous_Visit IS NOT NULL
) AS Trend_Data
WHERE Current_Gap < Previous_Gap
ORDER BY PATIENT, Current_Visit;

#3

CREATE TEMPORARY TABLE Patient_Visit_Gaps AS
SELECT
    PATIENT,
    `START` AS Current_Visit,
    LAG(`START`) OVER (
        PARTITION BY PATIENT
        ORDER BY `START`
    ) AS Previous_Visit
FROM encounters;
SELECT *
FROM (
    SELECT
        PATIENT,
        Current_Visit,
        Previous_Visit,
        DATEDIFF(Current_Visit, Previous_Visit) AS Current_Gap,
        LAG(DATEDIFF(Current_Visit, Previous_Visit)) OVER (
            PARTITION BY PATIENT
            ORDER BY Current_Visit
        ) AS Previous_Gap
    FROM Patient_Visit_Gaps
    WHERE Previous_Visit IS NOT NULL
) AS Visit_Trends
WHERE Current_Gap < Previous_Gap
ORDER BY PATIENT, Current_Visit;
-- 16.Organization Ranking: Rank organizations by patient volume and procedure activity. Identify organizations that perform well in both areas.
WITH Organization_Activity AS (
    SELECT
        o.Id AS Organization_ID,
        o.NAME AS Organization_Name,
        COUNT(DISTINCT e.PATIENT) AS Total_Patients,
        COUNT(pr.ENCOUNTER) AS Total_Procedures
    FROM organizations o
    LEFT JOIN encounters e
        ON o.Id = e.ORGANIZATION
    LEFT JOIN procedures pr
        ON e.Id = pr.ENCOUNTER
    GROUP BY o.Id, o.NAME
),
Organization_Ranking AS (
    SELECT *,
        RANK() OVER (
            ORDER BY Total_Patients DESC
        ) AS Patient_Rank,
        RANK() OVER (
            ORDER BY Total_Procedures DESC
        ) AS Procedure_Rank
    FROM Organization_Activity
)
SELECT *,
    Patient_Rank + Procedure_Rank AS Combined_Rank_Score,
    CASE
        WHEN Patient_Rank <= 3 AND Procedure_Rank <= 3
            THEN 'High Performance'
        WHEN Patient_Rank <= 5 AND Procedure_Rank <= 5
            THEN 'Good Performance'
        ELSE 'Needs Improvement'
    END AS Performance_Category
FROM Organization_Ranking
ORDER BY Combined_Rank_Score;

#2 
SELECT
    O.Organization_ID,
    O.Organization_Name,
    O.Total_Patients,
    O.Total_Procedures,

    (
        SELECT COUNT(*)
        FROM (
            SELECT
                ORGANIZATION,
                COUNT(DISTINCT PATIENT) AS Patient_Count
            FROM encounters
            GROUP BY ORGANIZATION
        ) AS P
        WHERE P.Patient_Count > O.Total_Patients
    ) + 1 AS Patient_Rank,

    (
        SELECT COUNT(*)
        FROM (
            SELECT
                e.ORGANIZATION,
                COUNT(pr.ENCOUNTER) AS Procedure_Count
            FROM encounters e
            LEFT JOIN procedures pr
                ON e.Id = pr.ENCOUNTER
            GROUP BY e.ORGANIZATION
        ) AS X
        WHERE X.Procedure_Count > O.Total_Procedures
    ) + 1 AS Procedure_Rank

FROM (
    SELECT
        o.Id AS Organization_ID,
        o.NAME AS Organization_Name,
        COUNT(DISTINCT e.PATIENT) AS Total_Patients,
        COUNT(pr.ENCOUNTER) AS Total_Procedures
    FROM organizations o
    LEFT JOIN encounters e
        ON o.Id = e.ORGANIZATION
    LEFT JOIN procedures pr
        ON e.Id = pr.ENCOUNTER
    GROUP BY o.Id, o.NAME
) AS O

ORDER BY Patient_Rank + Procedure_Rank
LIMIT 10;

#3

CREATE TEMPORARY TABLE Org_Summary AS
SELECT
    o.Id AS Organization_ID,
    o.NAME AS Organization_Name,
    COUNT(DISTINCT e.PATIENT) AS Total_Patients,
    COUNT(DISTINCT pr.ENCOUNTER) AS Total_Procedures
FROM organizations o
LEFT JOIN encounters e
    ON o.Id = e.ORGANIZATION
LEFT JOIN procedures pr
    ON e.Id = pr.ENCOUNTER
GROUP BY o.Id, o.NAME;
SELECT
    *,
    RANK() OVER (
        ORDER BY Total_Patients DESC
    ) AS Patient_Rank,
    RANK() OVER (
        ORDER BY Total_Procedures DESC
    ) AS Procedure_Rank,
    RANK() OVER (
        ORDER BY Total_Patients DESC
    ) +
    RANK() OVER (
        ORDER BY Total_Procedures DESC
    ) AS Combined_Rank_Score,
    CASE
        WHEN RANK() OVER (ORDER BY Total_Patients DESC) = 1
         AND RANK() OVER (ORDER BY Total_Procedures DESC) = 1
        THEN 'Top Performance'
        ELSE 'Other'
    END AS Performance_Category
FROM Org_Summary
ORDER BY Combined_Rank_Score;

-- 17.Payer Risk Analysis: Identify payers and organizations with unusual encounter patterns. Compare payer distribution across organizations and highlight high dependency on individual payers.

WITH Payer_Data AS (
    SELECT
        o.NAME AS Organization,
        p.NAME AS Payer,
        COUNT(e.Id) AS Total_Encounters
    FROM encounters e
    JOIN organizations o ON e.ORGANIZATION = o.Id
    JOIN payers p ON e.PAYER = p.Id
    GROUP BY o.NAME, p.Id, p.NAME
)
SELECT *,
    SUM(Total_Encounters) OVER (
        PARTITION BY Organization
    ) AS Organization_Total,
    ROUND(
        100.0 * Total_Encounters /
        SUM(Total_Encounters) OVER (
            PARTITION BY Organization
        ), 2
    ) AS Payer_Percentage,
    RANK() OVER (
        PARTITION BY Organization
        ORDER BY Total_Encounters DESC
    ) AS Payer_Rank,
    CASE
        WHEN 100.0 * Total_Encounters /
             SUM(Total_Encounters) OVER (
                 PARTITION BY Organization
             ) > 50 THEN 'High Dependency'
        ELSE 'Normal'
    END AS Risk_Level
FROM Payer_Data
ORDER BY Total_Encounters DESC;

#2
SELECT
    P.Organization,
    P.Payer,
    P.Total_Encounters,
    O.Organization_Total,
    ROUND(
        P.Total_Encounters * 100.0 /
        O.Organization_Total, 2
    ) AS Payer_Percentage
FROM (
    SELECT
        o.Id AS Organization_ID,
        o.NAME AS Organization,
        p.NAME AS Payer,
        COUNT(e.Id) AS Total_Encounters
    FROM encounters e
    JOIN organizations o ON e.ORGANIZATION = o.Id
    JOIN payers p ON e.PAYER = p.Id
    GROUP BY o.Id, o.NAME, p.Id, p.NAME
) P
JOIN (
    SELECT ORGANIZATION, COUNT(*) AS Organization_Total
    FROM encounters
    GROUP BY ORGANIZATION
) O ON P.Organization_ID = O.ORGANIZATION
ORDER BY Payer_Percentage DESC;
#3
CREATE TEMPORARY TABLE Payer_Summary AS
SELECT
    e.ORGANIZATION,
    p.NAME AS Payer,
    COUNT(*) AS Total_Encounters
FROM encounters e
JOIN payers p ON e.PAYER = p.Id
GROUP BY e.ORGANIZATION, p.Id, p.NAME;
SELECT *,
    ROUND(
        100.0 * Total_Encounters /
        SUM(Total_Encounters) OVER (
            PARTITION BY ORGANIZATION
        ), 2
    ) AS Payer_Percentage,
    CASE
        WHEN 100.0 * Total_Encounters /
             SUM(Total_Encounters) OVER (
                 PARTITION BY ORGANIZATION
             ) > 50 THEN 'High Dependency'
        ELSE 'Normal'
    END AS Risk_Level
FROM Payer_Summary
ORDER BY Payer_Percentage DESC;

 --  18.Identify patients with the longest average encounter duration. Compare treatment duration across different age groups and genders.
 WITH Duration_Data AS (
    SELECT
        p.Id AS Patient_ID,
        CASE
            WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 18 THEN 'Below 18'
            WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 30 THEN '19-30'
            WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 45 THEN '31-45'
            WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 60 THEN '46-60'
            ELSE 'Above 60'
        END AS Age_Group,
        p.GENDER,
        AVG(TIMESTAMPDIFF(HOUR, e.START, e.STOP)) AS Avg_Duration
    FROM patients p
    JOIN encounters e ON p.Id = e.PATIENT
    WHERE e.STOP IS NOT NULL
    GROUP BY p.Id, Age_Group, p.GENDER
)
SELECT *
FROM Duration_Data
ORDER BY Avg_Duration DESC;

#2
SELECT *
FROM (
    SELECT
        p.Id AS Patient_ID,
        CASE
            WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 18 THEN 'Below 18'
            WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 30 THEN '19-30'
            WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 45 THEN '31-45'
            WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 60 THEN '46-60'
            ELSE 'Above 60'
        END AS Age_Group,
        p.GENDER,
        AVG(TIMESTAMPDIFF(HOUR, e.START, e.STOP)) AS Avg_Duration
    FROM patients p
    JOIN encounters e ON p.Id = e.PATIENT
    WHERE e.STOP IS NOT NULL
    GROUP BY p.Id, Age_Group, p.GENDER
) AS Duration_Data
ORDER BY Avg_Duration DESC;
#3
SELECT
    p.Id AS Patient_ID,
    CASE
        WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 18 THEN 'Below 18'
        WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 30 THEN '19-30'
        WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 45 THEN '31-45'
        WHEN TIMESTAMPDIFF(YEAR, p.BIRTHDATE, CURDATE()) <= 60 THEN '46-60'
        ELSE 'Above 60'
    END AS Age_Group,
    p.GENDER,
    AVG(TIMESTAMPDIFF(HOUR, e.START, e.STOP)) AS Avg_Duration
FROM patients p
INNER JOIN encounters e
    ON p.Id = e.PATIENT
WHERE e.STOP IS NOT NULL
GROUP BY p.Id, p.BIRTHDATE, p.GENDER
ORDER BY Avg_Duration DESC;

SELECT
    PATIENT,
    START,
    LAG(START) OVER (
        PARTITION BY PATIENT
        ORDER BY START
    ) AS Previous_Visit
FROM encounters; 
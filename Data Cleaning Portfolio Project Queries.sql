/*

Cleaning Data in SQL Queries

*/
select *
from PortfolioProject..NashvilleHousing
order by [UniqueID ]

--------------------------------------------------------------------------------------------------------------------------

-- Standardize Date Format

select SaleDate, CONVERT(Date,Saledate)
from PortfolioProject..NashvilleHousing

--UPDATE NashvilleHousing
--SET SaleDate = CONVERT(Date,Saledate)
-- ABOVE DOES NOT WORK AS IT JUST CONVERTS IT BACK TO DATETIME

-- BELOW WORKS AS THE COLUMN BEING ADDED (SalesDateConverted) IS DATE AND NOT DATETIME
ALTER TABLE NashvilleHousing
ADD SaleDateConverted DATE

UPDATE NashvilleHousing
SET SaleDateConverted = CONVERT(Date,Saledate)

select SaleDateConverted
from PortfolioProject..NashvilleHousing

 --------------------------------------------------------------------------------------------------------------------------
-- Populate Property Address data

SELECT *
FROM PortfolioProject..NashvilleHousing
ORDER BY ParcelID;

-- Step 1: Preview how we can fill in missing PropertyAddress values
-- We perform a self-join (table joined to itself) to find other rows with the same ParcelID but not the same UniqueID
-- This allows us to use the address from another record in the same parcel
SELECT 
    a.ParcelID, 
    a.PropertyAddress,
    b.ParcelID, 
    b.PropertyAddress,
    ISNULL(a.PropertyAddress, b.PropertyAddress) AS PropertyAddress_Filled
        -- If a.PropertyAddress is NULL, return b.PropertyAddress in the result
        -- This does NOT modify the table yet, just previews what the filled value would be
FROM PortfolioProject.dbo.NashvilleHousing a
JOIN PortfolioProject.dbo.NashvilleHousing b
    ON a.ParcelID = b.ParcelID
   AND a.[UniqueID ] <> b.[UniqueID ]  -- Include parcel IDs (where there are multiple rows) but only where Unique ID's do not match
WHERE a.PropertyAddress IS NULL           -- Only look at rows that currently have NULL addresses

-- Step 2: Update the table to fill in missing PropertyAddress values
-- This permanently writes the data into the PropertyAddress column
UPDATE a
SET PropertyAddress = ISNULL(a.PropertyAddress, b.PropertyAddress)
    -- For rows where a.PropertyAddress is NULL, copy the value from b.PropertyAddress
FROM PortfolioProject.dbo.NashvilleHousing a
JOIN PortfolioProject.dbo.NashvilleHousing b
    ON a.ParcelID = b.ParcelID
   AND a.[UniqueID ] <> b.[UniqueID ]  
WHERE a.PropertyAddress IS NULL           

--------------------------------------------------------------------------------------------------------------------------
-- Breaking out Address into Individual Columns (Address, City, State)

SELECT PropertyAddress
FROM PortfolioProject..NashvilleHousing

 -- The column containing the full address, e.g., '810 Westboro Dr, Nashville'
-- Start at the first character of the address
-- Find the position of the first comma in the address

SELECT 
SUBSTRING(PropertyAddress, 1, CHARINDEX(',', PropertyAddress) -1) as address,
-- Extract everything from the start (position 1) up to (and including) the comma
-- Using -1 removes the comma
-- CHARINDEX is a nested function and is run first, the output (which is a number) is then evaulated bu the outer function SUBSTRING
SUBSTRING(PropertyAddress, CHARINDEX(',', PropertyAddress) +1, LEN(PropertyAddress))
-- Adding +1 means it will start after the comma.
FROM PortfolioProject..NashvilleHousing

ALTER TABLE NashvilleHousing
ADD PropertySplitAddress NVARCHAR(255)

UPDATE NashvilleHousing
SET PropertySplitAddress = SUBSTRING(PropertyAddress, 1, CHARINDEX(',', PropertyAddress) -1)

ALTER TABLE NashvilleHousing
ADD PropertySplitCity NVARCHAR(255)

UPDATE NashvilleHousing
SET PropertySplitCity = SUBSTRING(PropertyAddress, CHARINDEX(',', PropertyAddress) +1, LEN(PropertyAddress))


SELECT *
FROM PortfolioProject..NashvilleHousing



-- A SIMPLER WAY USING PARSING

SELECT OwnerAddress
FROM PortfolioProject..NashvilleHousing

-- REPLACE(string, old, new) replaces all commas , with periods
-- PARSENAME ('object_name', object_piece) object_piece = an integer 1–4, indicating which piece to return
SELECT
PARSENAME (REPLACE(OwnerAddress, ',', '.'), 3)
--PARSENAME splits the string by periods and returns the "nth part from the end"
--Here, 3 = third-to-last part (counting from the right)
--Example: '123 Main St, Apt 4, Nashville' = '123 Main St. Apt 4. Nashville'
--Third-to-last part = '123 Main St' (the street portion)
,PARSENAME (REPLACE(OwnerAddress, ',', '.'), 2)
,PARSENAME (REPLACE(OwnerAddress, ',', '.'), 1)
FROM PortfolioProject..NashvilleHousing

ALTER TABLE NashvilleHousing
ADD OwnerSplitAddress NVARCHAR(255)

UPDATE NashvilleHousing
SET OwnerSplitAddress = PARSENAME (REPLACE(OwnerAddress, ',', '.'), 3)


ALTER TABLE NashvilleHousing
ADD OwnerSplitCity NVARCHAR(255)

UPDATE NashvilleHousing
SET OwnerSplitCity = PARSENAME (REPLACE(OwnerAddress, ',', '.'), 2)

ALTER TABLE NashvilleHousing
ADD OwnerSplitState NVARCHAR(255)

UPDATE NashvilleHousing
SET OwnerSplitState = PARSENAME (REPLACE(OwnerAddress, ',', '.'), 1)

SELECT *
FROM PortfolioProject..NashvilleHousing
--------------------------------------------------------------------------------------------------------------------------
-- Change Y and N to Yes and No in "Sold as Vacant" field

SELECT DISTINCT(SoldAsVacant), Count(SoldAsVacant)
--DISTINCT tells SQL to return only unique values from the column. It will return only one of each possibility.
FROM PortfolioProject..NashvilleHousing
GROUP BY SoldAsVacant
ORDER BY 2

SELECT SoldAsVacant,
	CASE WHEN SoldAsVacant = 'Y' THEN 'YES'
		 WHEN SoldAsVacant = 'N' THEN 'NO'
		 ELSE SoldAsVacant
		 END
FROM PortfolioProject..NashvilleHousing

UPDATE NashvilleHousing -- This updates the original column and skips adding a new column with the updates
SET SoldAsVacant =
CASE WHEN SoldAsVacant = 'Y' THEN 'YES'
		 WHEN SoldAsVacant = 'N' THEN 'NO'
		 ELSE SoldAsVacant
		 END

-----------------------------------------------------------------------------------------------------------------------------------------------------------
-- Remove Duplicates -- It is better instead to put the duplicates in a temp table, rather than delete
WITH RowNumCTE AS(
SELECT *,
    ROW_NUMBER() 
        -- Assigns a sequential number to rows within each duplicate group
    OVER (
        PARTITION BY 
            ParcelID, 
            PropertyAddress, 
            SalePrice, 
            SaleDate, 
            LegalReference
            -- Defines which columns must match for rows to be considered as 'duplicates'
        ORDER BY UniqueID
            -- Determines which row is numbered first within each duplicate group
    ) AS row_num
FROM PortfolioProject..NashvilleHousing

)
--DELETE from RowNumCTE
--Where row_num > 1

-- Above is used to delete everything in row_num greater than 1

Select * from RowNumCTE
ORDER BY PropertyAddress

---------------------------------------------------------------------------------------------------------
-- Delete Unused Columns --Often used for derived columns or views rather than raw data columns

SELECT *
FROM PortfolioProject..NashvilleHousing
 
ALTER TABLE PortfolioProject..NashvilleHousing
DROP COLUMN SaleDate, OwnerAddress, TaxDistrict, PropertyAddress






-----------------------------------------------------------------------------------------------
-----------------------------------------------------------------------------------------------

--- Importing Data using OPENROWSET and BULK INSERT	

--  More advanced and looks cooler, but have to configure server appropriately to do correctly
--  Wanted to provide this in case you wanted to try it


--sp_configure 'show advanced options', 1;
--RECONFIGURE;
--GO
--sp_configure 'Ad Hoc Distributed Queries', 1;
--RECONFIGURE;
--GO


--USE PortfolioProject 

--GO 

--EXEC master.dbo.sp_MSset_oledb_prop N'Microsoft.ACE.OLEDB.12.0', N'AllowInProcess', 1 

--GO 

--EXEC master.dbo.sp_MSset_oledb_prop N'Microsoft.ACE.OLEDB.12.0', N'DynamicParameters', 1 

--GO 


---- Using BULK INSERT

--USE PortfolioProject;
--GO
--BULK INSERT nashvilleHousing FROM 'C:\Temp\SQL Server Management Studio\Nashville Housing Data for Data Cleaning Project.csv'
--   WITH (
--      FIELDTERMINATOR = ',',
--      ROWTERMINATOR = '\n'
--);
--GO


---- Using OPENROWSET
--USE PortfolioProject;
--GO
--SELECT * INTO nashvilleHousing
--FROM OPENROWSET('Microsoft.ACE.OLEDB.12.0',
--    'Excel 12.0; Database=C:\Users\alexf\OneDrive\Documents\SQL Server Management Studio\Nashville Housing Data for Data Cleaning Project.csv', [Sheet1$]);
--GO



















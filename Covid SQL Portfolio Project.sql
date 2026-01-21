--select *
--from PortfolioProject.dbo.CovidDeaths
--order by 3,4

--select *
--from PortfolioProject.dbo.CovidVaccinations
--order by 3,4

select Location, date, total_cases, new_cases, total_deaths, population
from PortfolioProject..CovidDeaths
order by 1,2

-- Below shows you the imported data type for the database (or you can look at the columns of the specific table under 'tables')
SELECT 
    COLUMN_NAME, 
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'CovidVaccinations';

-- Looking at total cases vs total deaths
-- Shows percentage of deaths based on the daily tally of total cases/total deaths.
select Location, date, total_cases, total_deaths, (total_deaths/total_cases)*100 as Death_Percentage
from PortfolioProject..CovidDeaths
Where location like '%Kingdom%'
order by 3

--Total cases vs population
-- Shows what percentage of population has gotten covid
select Location, date, total_cases, population, (total_cases/population)*100 as HadCovid
from PortfolioProject..CovidDeaths
Where location like '%Kingdom%'
order by 3

--Which countries have the highest infection rates
select Location, population, MAX(total_cases) AS HighestInfectionCount, MAX((total_cases/population))*100 as PercentPopulationInfected 
--Double parentheses is optional as division has higher precedence to MAX() and will be calculated first anyway.
--The inner parentheses just make it explicit: divide first (inner parentheses = higher precedence), then pass the result to MAX() - the outer parantheses.
from PortfolioProject..CovidDeaths
GROUP BY location, population
ORDER BY PercentPopulationInfected desc

--Showing countries with highest death count per population
Select Location, MAX(cast(total_deaths as int)) as TotalDeathCount --total_deaths is varchar and data doesn't read quite right, so cast to int
from PortfolioProject..CovidDeaths
WHERE Continent IS NOT null
GROUP BY location
ORDER BY TotalDeathCount  desc

--BY CONTINENT

-- Deaths by continent per population
-- The continents are also under 'location' and using these columns instead of the continent column actually gives more correct results
Select location, MAX(cast(total_deaths as int)) as TotalDeathCount --total_deaths is varchar and data doesn't read quite right, so cast to int
from PortfolioProject..CovidDeaths
WHERE Continent IS null
GROUP BY location
ORDER BY TotalDeathCount  desc

--Showing countries with highest death count per continent - the figures are innacurate though.
Select continent, MAX(cast(total_deaths as int)) as TotalDeathCount --total_deaths is varchar and data doesn't read quite right, so cast to int
from PortfolioProject..CovidDeaths
WHERE Continent IS NOT null
GROUP BY continent
ORDER BY TotalDeathCount  desc

-- GLOBAL

-- When using GROUP BY date, SQL collapses all rows with the same date into one row.
-- Columns that are not aggregated (like total_cases or total_deaths) 
-- vary across those rows, so SQL doesn’t know which value to pick.
select date,SUM(new_cases) AS GlobalCases,
SUM(cast(new_deaths as int)) as GlobalDeaths, -- because new_deaths is nvarchar
SUM(cast(new_deaths as int))/SUM(new_cases)*100 as DeathPercentage
from PortfolioProject..CovidDeaths
Where continent is not NULL
Group by date -- Will consolidate everything into dates
order by 2

--Overall number - taking out the date and group by date will just provide one large sum to date
select SUM(new_cases) AS GlobalCases,
SUM(cast(new_deaths as int)) as GlobalDeaths, -- because new_deaths is nvarchar
SUM(cast(new_deaths as int))/SUM(new_cases)*100 as DeathPercentage
from PortfolioProject..CovidDeaths
Where continent is not NULL
order by 2

-- Total population vs vaccination
SELECT 
    dea.continent, dea.location, dea.date, population,-- population is only in one table, so doesn't need specifying
	vac.new_vaccinations,
    -- Calculate cumulative vaccinations per location
    -- CONVERT(int, vac.new_vaccinations) ensures the column is numeric so SUM() works
    -- SUM(...) OVER(...) is a window function: it gives a running total without collapsing rows
    -- PARTITION BY dea.location resets the cumulative sum when the location changes
    SUM(CONVERT(int, vac.new_vaccinations)) 
        OVER (PARTITION BY dea.location ORDER BY dea.date) AS CumulativeVaccinations
	-- ORDER BY inside OVER() turns the sum into a running total
	-- that resets per location and accumulates by date
FROM PortfolioProject..CovidDeaths dea
JOIN PortfolioProject..CovidVaccinations vac
    ON dea.location = vac.location
    AND dea.date = vac.date
WHERE dea.continent IS NOT NULL
ORDER BY dea.location, dea.date;

-- USE CTE to find out total percentage of vaccinated people per location

-- We need to use a CTE to temporarily store the table as-is so we can perform the select *, (CumulativeVaccinations/Population)*100. We wouldn't be able to do this witin the
-- original table this way
-- Define a CTE named PopvsVac to calculate cumulative vaccinations per location
WITH PopvsVac (Continent, Location, Date, Population, new_vaccinations, CumulativeVaccinations) AS
(
   -- The number of columns in the CTE definition must match the number of columns in the SELECT
    SELECT 
        dea.continent, 
        dea.location, 
        dea.date, 
        population, 
        vac.new_vaccinations,
        -- Calculate cumulative vaccinations for each location over time
        SUM(CONVERT(int, vac.new_vaccinations)) 
            OVER (PARTITION BY dea.location ORDER BY dea.date) AS CumulativeVaccinations
    FROM PortfolioProject..CovidDeaths dea
    JOIN PortfolioProject..CovidVaccinations vac
        ON dea.location = vac.location
        AND dea.date = vac.date
    WHERE dea.continent IS NOT NULL
    -- ORDER BY is not allowed here in a CTE; final row order should be controlled in the outer SELECT
)
-- Select all columns from the CTE and calculate percentage of population vaccinated
SELECT 
    *, 
    (CumulativeVaccinations / Population) * 100 AS CumulativePercentVaccinated
FROM PopvsVac

-- USE TEMP TABLE to find out total percentage of vaccinated people per location

--DROP TABLE if exists #PercentPopulationVaccinated - Use this if you need to alter the table
CREATE TABLE #PercentPopulationVaccinated
(Continent nvarchar(255), Location nvarchar(255), Date datetime, Population numeric, new_vaccinations numeric, CumulativeVaccinations numeric)
INSERT INTO #PercentPopulationVaccinated
SELECT dea.continent, dea.location, dea.date, population, vac.new_vaccinations,
SUM(CONVERT(int, vac.new_vaccinations)) 
OVER (PARTITION BY dea.location ORDER BY dea.date) AS CumulativeVaccinations
FROM PortfolioProject..CovidDeaths dea
    JOIN PortfolioProject..CovidVaccinations vac
        ON dea.location = vac.location
        AND dea.date = vac.date
WHERE dea.continent IS NOT NULL

SELECT 
    *, (CumulativeVaccinations / Population) * 100 AS CumulativePercentVaccinated
FROM #PercentPopulationVaccinated

--USING VIEWS to store data for later visualisations

CREATE VIEW PercentPopulationVaccinated AS
SELECT 
dea.continent, 
dea.location, 
dea.date, 
population, 
vac.new_vaccinations,
SUM(CONVERT(int, vac.new_vaccinations)) 
OVER (PARTITION BY dea.location ORDER BY dea.date) AS CumulativeVaccinations
FROM PortfolioProject..CovidDeaths dea
    JOIN PortfolioProject..CovidVaccinations vac
        ON dea.location = vac.location
        AND dea.date = vac.date
WHERE dea.continent IS NOT NULL

SELECT *
FROM PercentPopulationVaccinated

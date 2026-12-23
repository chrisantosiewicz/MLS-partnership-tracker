-- Every population row is plausible for an MLS metro and cites its source.
SELECT area_name, population, reference_date, source_url
FROM stg_market_population
WHERE population NOT BETWEEN 500000 AND 30000000
   OR reference_date IS NULL
   OR source_url IS NULL;

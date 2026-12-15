-- Development only. Use an isolated database with synthetic records.
CREATE SCHEMA openbudget_demo;
SET search_path TO openbudget_demo;
CREATE TABLE entries (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 currency text NOT NULL DEFAULT 'KES',
 amount bigint NOT NULL CHECK (amount <> 0),
 category text NOT NULL,
 date date NOT NULL,
 note text NOT NULL DEFAULT ''
);
CREATE TABLE limits (
 month date NOT NULL CHECK (extract(day from month) = 1),
 category text NOT NULL,
 currency text NOT NULL DEFAULT 'KES',
 cap bigint NOT NULL CHECK (cap > 0),
 PRIMARY KEY(month,category)
);
CREATE TABLE preferences (key text PRIMARY KEY, value text NOT NULL);
CREATE VIEW monthly AS
 SELECT date_trunc('month',date)::date AS month, currency,
 sum(greatest(amount,0)) AS income, sum(greatest(-amount,0)) AS spent,
 sum(amount) AS net FROM entries GROUP BY 1,2;

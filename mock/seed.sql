INSERT INTO preferences VALUES ('currency','KES');
INSERT INTO entries(amount,category,date,note) VALUES
 (8500000,'Salary','2026-12-01','Demo payroll'),
 (-2200000,'Home','2026-12-02','Rent'),
 (-410000,'Food','2026-12-05','Groceries'),
 (-80000,'Transport','2026-11-30','Commute');
INSERT INTO limits(month,category,cap) VALUES ('2026-12-01','Food',500000);

-- rsg-range creates these tables by itself (Config.AutoDatabase). Import them by hand only when that is off.
CREATE TABLE IF NOT EXISTS rsg_range_players (citizenid VARCHAR(20) NOT NULL PRIMARY KEY, steps TINYINT UNSIGNED NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS rsg_range_scores (citizenid VARCHAR(20) NOT NULL, challenge VARCHAR(20) NOT NULL, name VARCHAR(60) NOT NULL DEFAULT '', score INT UNSIGNED NOT NULL DEFAULT 0, medal TINYINT UNSIGNED NOT NULL DEFAULT 0, updated INT UNSIGNED NOT NULL DEFAULT 0, PRIMARY KEY (citizenid, challenge), KEY best (challenge, score));

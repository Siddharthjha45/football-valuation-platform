WITH player_stats AS (
    SELECT 
        a.player_id,
        g.season,
        g.competition_id,
        COUNT(a.player_id) AS total_appearances,
        SUM(a.minutes_played) AS total_minutes,
        SUM(a.goals) AS total_goals,
        SUM(a.assists) AS total_assists
    FROM appearances a
    JOIN games g ON a.game_id = g.game_id
    WHERE g.competition_id IN ('GB1', 'ES1', 'L1', 'IT1', 'FR1')
      AND g.season BETWEEN 2021 AND 2025
    GROUP BY a.player_id, g.season, g.competition_id
    HAVING SUM(a.minutes_played) >= 900
),
player_club_minutes AS (
    SELECT 
        a.player_id,
        g.season,
        g.competition_id,
        a.player_club_id AS club_id,
        SUM(a.minutes_played) AS club_minutes
    FROM appearances a
    JOIN games g ON a.game_id = g.game_id
    WHERE g.competition_id IN ('GB1', 'ES1', 'L1', 'IT1', 'FR1')
      AND g.season BETWEEN 2021 AND 2025
    GROUP BY a.player_id, g.season, g.competition_id, a.player_club_id
),
primary_club AS (
    SELECT player_id, season, competition_id, club_id
    FROM (
        SELECT 
            player_id, season, competition_id, club_id,
            ROW_NUMBER() OVER (
                PARTITION BY player_id, season, competition_id
                ORDER BY club_minutes DESC, club_id ASC
            ) AS rn
        FROM player_club_minutes
    ) t
    WHERE rn = 1
),
uefa_stats AS (
    SELECT 
        a.player_id,
        g.season,
        SUM(CASE WHEN g.competition_id = 'CL' THEN a.minutes_played ELSE 0 END) AS cl_minutes,
        SUM(CASE WHEN g.competition_id = 'CL' THEN a.goals + a.assists ELSE 0 END) AS cl_ga,
        SUM(CASE WHEN g.competition_id IN ('EL', 'UCOL') THEN a.minutes_played ELSE 0 END) AS el_ucol_minutes
    FROM appearances a
    JOIN games g ON a.game_id = g.game_id
    WHERE g.competition_id IN ('CL', 'EL', 'UCOL')
      AND g.season BETWEEN 2021 AND 2025
    GROUP BY a.player_id, g.season
),
ranked_valuations AS (
    SELECT 
        player_id,
        CASE 
            WHEN MONTH(date) >= 7 THEN YEAR(date) 
            ELSE YEAR(date) - 1 
        END AS season,
        market_value_in_eur,
        ROW_NUMBER() OVER (
            PARTITION BY player_id, 
                         CASE WHEN MONTH(date) >= 7 THEN YEAR(date) ELSE YEAR(date) - 1 END 
            ORDER BY date DESC
        ) AS rn
    FROM player_valuations
    WHERE date BETWEEN '2018-07-01' AND '2026-06-30'
),
final_val AS (
    SELECT player_id, season, market_value_in_eur
    FROM ranked_valuations
    WHERE rn = 1
),
val_history AS (
    SELECT 
        player_id,
        season,
        market_value_in_eur,
        LAG(market_value_in_eur) OVER (
            PARTITION BY player_id ORDER BY season
        ) AS prev_season_val,
        MAX(market_value_in_eur) OVER (
            PARTITION BY player_id 
            ORDER BY season 
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS prior_peak_val
    FROM final_val
),
club_players_prior AS (
    SELECT 
        a.player_club_id AS club_id,
        g.season,
        a.player_id
    FROM appearances a
    JOIN games g ON a.game_id = g.game_id
    WHERE g.competition_id IN ('GB1', 'ES1', 'L1', 'IT1', 'FR1')
      AND g.season BETWEEN 2020 AND 2024
    GROUP BY a.player_club_id, g.season, a.player_id
    HAVING SUM(a.minutes_played) >= 450
),
club_strength_prior AS (
    SELECT 
        cp.club_id,
        cp.season + 1 AS target_season,
        AVG(fv.market_value_in_eur) AS prev_club_avg_val,
        SUM(fv.market_value_in_eur) AS prev_club_total_val
    FROM club_players_prior cp
    JOIN final_val fv
      ON cp.player_id = fv.player_id
     AND cp.season = fv.season
    GROUP BY cp.club_id, cp.season
),
player_data AS (
    SELECT 
        player_id,
        name,
        position,
        sub_position,
        foot,
        height_in_cm,
        country_of_citizenship,
        date_of_birth
    FROM players
)
SELECT 
    ps.player_id,
    ps.season,
    ps.competition_id,
    pc.club_id,
    ps.total_appearances,
    ps.total_minutes,
    ps.total_goals,
    ps.total_assists,
    COALESCE(us.cl_minutes, 0) AS cl_minutes,
    COALESCE(us.cl_ga, 0) AS cl_ga,
    COALESCE(us.el_ucol_minutes, 0) AS el_ucol_minutes,
    cs.prev_club_avg_val,
    cs.prev_club_total_val,
    vh.prev_season_val,
    vh.prior_peak_val,
    vh.market_value_in_eur,
    pd.name,
    pd.position,
    pd.sub_position,
    pd.foot,
    pd.height_in_cm,
    pd.country_of_citizenship,
    TIMESTAMPDIFF(YEAR, pd.date_of_birth, CONCAT(ps.season, '-07-01')) AS age
FROM player_stats ps
JOIN val_history vh 
  ON ps.player_id = vh.player_id 
 AND ps.season = vh.season
JOIN player_data pd 
  ON ps.player_id = pd.player_id
LEFT JOIN primary_club pc
  ON ps.player_id = pc.player_id
 AND ps.season = pc.season
 AND ps.competition_id = pc.competition_id
LEFT JOIN uefa_stats us
  ON ps.player_id = us.player_id
 AND ps.season = us.season
LEFT JOIN club_strength_prior cs
  ON pc.club_id = cs.club_id
 AND ps.season = cs.target_season
WHERE vh.market_value_in_eur IS NOT NULL
ORDER BY ps.season DESC, vh.market_value_in_eur DESC;
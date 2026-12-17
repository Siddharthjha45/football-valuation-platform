CREATE DATABASE IF NOT EXISTS football_valuation;
USE football_valuation;

-- 1. Competitions (Leagues)
CREATE TABLE competitions (
    competition_id VARCHAR(20) PRIMARY KEY,
    competition_code VARCHAR(100),
    name VARCHAR(100),
    sub_type VARCHAR(50),
    type VARCHAR(50),
    country_id INT,
    country_name VARCHAR(100),
    domestic_league_code VARCHAR(20),
    confederation VARCHAR(50),
    url VARCHAR(255),
    is_major_national_league BOOLEAN
);

-- 2. Clubs
CREATE TABLE clubs (
    club_id INT PRIMARY KEY,
    club_code VARCHAR(100),
    name VARCHAR(150),
    domestic_competition_id VARCHAR(20),
    total_market_value VARCHAR(50),
    squad_size INT,
    average_age DECIMAL(4,1),
    foreigners_number INT,
    foreigners_percentage DECIMAL(5,2),
    national_team_players INT,
    stadium_name VARCHAR(150),
    stadium_seats INT,
    net_transfer_record VARCHAR(50),
    coach_name VARCHAR(100),
    last_season INT,
    filename VARCHAR(255),
    url VARCHAR(255)
);

-- 3. Players
CREATE TABLE players (
    player_id INT PRIMARY KEY,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    name VARCHAR(150),
    last_season INT,
    current_club_id INT,
    player_code VARCHAR(150),
    country_of_birth VARCHAR(100),
    city_of_birth VARCHAR(100),
    country_of_citizenship VARCHAR(100),
    date_of_birth DATE,
    sub_position VARCHAR(100),
    position VARCHAR(50),
    foot VARCHAR(20),
    height_in_cm INT,
    contract_expiration_date DATE,
    agent_name VARCHAR(150),
    image_url VARCHAR(255),
    url VARCHAR(255),
    current_club_domestic_competition_id VARCHAR(20),
    current_club_name VARCHAR(150),
    market_value_in_eur BIGINT,
    highest_market_value_in_eur BIGINT
);

-- 4. Games (for season & league mapping)
CREATE TABLE games (
    game_id INT PRIMARY KEY,
    competition_id VARCHAR(20),
    season INT,
    round VARCHAR(100),
    date DATE,
    home_club_id INT,
    away_club_id INT,
    home_club_goals INT,
    away_club_goals INT,
    home_club_position INT,
    away_club_position INT,
    home_club_manager_name VARCHAR(150),
    away_club_manager_name VARCHAR(150),
    stadium VARCHAR(150),
    attendance INT,
    referee VARCHAR(150),
    url VARCHAR(255),
    home_club_formation VARCHAR(50),
    away_club_formation VARCHAR(50),
    home_club_name VARCHAR(150),
    away_club_name VARCHAR(150),
    aggregate VARCHAR(20),
    competition_type VARCHAR(50),
    INDEX idx_games_comp_season (competition_id, season)
);

-- 5. Appearances (match-level player stats)
CREATE TABLE appearances (
    appearance_id VARCHAR(50) PRIMARY KEY,
    game_id INT,
    player_id INT,
    player_club_id INT,
    player_current_club_id INT,
    date DATE,
    player_name VARCHAR(150),
    competition_id VARCHAR(20),
    yellow_cards INT,
    red_cards INT,
    goals INT,
    assists INT,
    minutes_played INT,
    INDEX idx_app_player_comp (player_id, competition_id),
    INDEX idx_app_game (game_id)
);

-- 6. Historical Player Valuations
CREATE TABLE player_valuations (
    player_id INT,
    date DATE,
    market_value_in_eur BIGINT,
    current_club_id INT,
    player_club_domestic_competition_id VARCHAR(20),
    INDEX idx_val_player_date (player_id, date)
);

-- 7. Transfers
CREATE TABLE transfers (
    player_id INT,
    transfer_date DATE,
    transfer_season VARCHAR(20),
    from_club_id INT,
    to_club_id INT,
    from_club_name VARCHAR(150),
    to_club_name VARCHAR(150),
    transfer_fee BIGINT,
    market_value_in_eur BIGINT,
    player_name VARCHAR(150),
    INDEX idx_trans_player_date (player_id, transfer_date)
);
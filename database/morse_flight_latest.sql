-- MySQL dump 10.13  Distrib 8.0.46, for Win64 (x86_64)
--
-- Host: 127.0.0.1    Database: morse_flight
-- ------------------------------------------------------
-- Server version	8.0.46

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

CREATE DATABASE IF NOT EXISTS morse_flight;
USE morse_flight;
--
-- Table structure for table `game_sessions`
--

DROP TABLE IF EXISTS `game_sessions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `game_sessions` (
  `session_id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `level_id` int NOT NULL,
  `score` int unsigned DEFAULT '0',
  `total_questions` tinyint unsigned DEFAULT '5',
  `correct_answers` tinyint unsigned DEFAULT '0',
  `incorrect_answers` tinyint unsigned DEFAULT '0',
  `status` enum('In Progress','Completed','Abandoned') DEFAULT 'In Progress',
  `date_played` datetime DEFAULT CURRENT_TIMESTAMP,
  `date_completed` datetime DEFAULT NULL,
  PRIMARY KEY (`session_id`),
  KEY `fk_session_player` (`player_id`),
  KEY `fk_session_level` (`level_id`),
  CONSTRAINT `fk_session_level` FOREIGN KEY (`level_id`) REFERENCES `levels` (`level_id`),
  CONSTRAINT `fk_session_player` FOREIGN KEY (`player_id`) REFERENCES `players` (`player_id`)
) ENGINE=InnoDB AUTO_INCREMENT=8 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `levels`
--

DROP TABLE IF EXISTS `levels`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `levels` (
  `level_id` int NOT NULL AUTO_INCREMENT,
  `level_name` varchar(20) NOT NULL,
  `required_letters` tinyint unsigned NOT NULL,
  PRIMARY KEY (`level_id`),
  UNIQUE KEY `level_name` (`level_name`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `morse_letters`
--

DROP TABLE IF EXISTS `morse_letters`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `morse_letters` (
  `letter_id` int NOT NULL AUTO_INCREMENT,
  `letter` char(1) NOT NULL,
  `morse_code` varchar(6) NOT NULL,
  PRIMARY KEY (`letter_id`),
  UNIQUE KEY `letter` (`letter`),
  UNIQUE KEY `morse_code` (`morse_code`)
) ENGINE=InnoDB AUTO_INCREMENT=27 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `morse_questions`
--

DROP TABLE IF EXISTS `morse_questions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `morse_questions` (
  `question_id` int NOT NULL AUTO_INCREMENT,
  `level_id` int NOT NULL,
  `plane_direction` enum('Landing','Takeoff') NOT NULL,
  PRIMARY KEY (`question_id`),
  KEY `fk_question_level` (`level_id`),
  CONSTRAINT `fk_question_level` FOREIGN KEY (`level_id`) REFERENCES `levels` (`level_id`)
) ENGINE=InnoDB AUTO_INCREMENT=31 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `players`
--

DROP TABLE IF EXISTS `players`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `players` (
  `player_id` int NOT NULL AUTO_INCREMENT,
  `username` varchar(25) NOT NULL,
  `email` varchar(255) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `date_registered` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`player_id`),
  UNIQUE KEY `email` (`email`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `questions_letters`
--

DROP TABLE IF EXISTS `questions_letters`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `questions_letters` (
  `question_letter_id` int NOT NULL AUTO_INCREMENT,
  `question_id` int NOT NULL,
  `letter_id` int NOT NULL,
  `sequence_position` tinyint unsigned NOT NULL,
  PRIMARY KEY (`question_letter_id`),
  UNIQUE KEY `uq_question_position` (`question_id`,`sequence_position`),
  KEY `fk_ql_letter` (`letter_id`),
  CONSTRAINT `fk_ql_letter` FOREIGN KEY (`letter_id`) REFERENCES `morse_letters` (`letter_id`),
  CONSTRAINT `fk_ql_question` FOREIGN KEY (`question_id`) REFERENCES `morse_questions` (`question_id`)
) ENGINE=InnoDB AUTO_INCREMENT=96 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `session_questions`
--

DROP TABLE IF EXISTS `session_questions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `session_questions` (
  `session_question_id` int NOT NULL AUTO_INCREMENT,
  `session_id` int NOT NULL,
  `question_id` int NOT NULL,
  `question_number` tinyint unsigned NOT NULL,
  `player_answer` varchar(100) DEFAULT NULL,
  `is_correct` tinyint(1) DEFAULT NULL,
  `answered_at` datetime DEFAULT NULL,
  PRIMARY KEY (`session_question_id`),
  UNIQUE KEY `uq_session_question` (`session_id`,`question_id`),
  UNIQUE KEY `uq_session_question_number` (`session_id`,`question_number`),
  KEY `fk_sq_question` (`question_id`),
  CONSTRAINT `fk_sq_question` FOREIGN KEY (`question_id`) REFERENCES `morse_questions` (`question_id`),
  CONSTRAINT `fk_sq_session` FOREIGN KEY (`session_id`) REFERENCES `game_sessions` (`session_id`)
) ENGINE=InnoDB AUTO_INCREMENT=31 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

--
-- Initial difficulty levels
--
INSERT INTO levels (level_name, required_letters)
VALUES
    ('Easy', 2),
    ('Medium', 3),
    ('Hard', 5);

--
-- Initial Morse alphabet
--
INSERT INTO morse_letters (letter, morse_code)
VALUES
('A', '.-'),
('B', '-...'),
('C', '-.-.'),
('D', '-..'),
('E', '.'),
('F', '..-.'),
('G', '--.'),
('H', '....'),
('I', '..'),
('J', '.---'),
('K', '-.-'),
('L', '.-..'),
('M', '--'),
('N', '-.'),
('O', '---'),
('P', '.--.'),
('Q', '--.-'),
('R', '.-.'),
('S', '...'),
('T', '-'),
('U', '..-'),
('V', '...-'),
('W', '.--'),
('X', '-..-'),
('Y', '-.--'),
('Z', '--..');

/*!40101 SET character_set_client = @saved_cs_client */;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-11-24 16:00:22


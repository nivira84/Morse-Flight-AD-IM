const express = require('express');
const cors = require('cors');
app.use(cors({ origin: ["https://morseflight.onrender.com", "http://localhost:3000"] }));
require('dotenv').config();

const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');

const authenticateToken = require('./middleware/authMiddleware');

const db = require('./config/db');
const promiseDb = db.promise();

const { generateQuestions } = require('./utils/questionGenerator');

const app = express();

// Middleware
app.use(cors());
app.use(express.json());

// Main route
app.get('/', (req, res) => {
    res.json({
        message: 'Welcome to Morse Flight API!',
        status: 'Backend is running'
    });
});

// GET all difficulty levels
app.get('/api/levels', (req, res) => {
    const sql = 'SELECT * FROM levels';

    db.query(sql, (err, results) => {
        if (err) {
            console.error('Error fetching levels:', err.message);

            return res.status(500).json({
                message: 'Failed to retrieve levels'
            });
        }

        res.json(results);
    });
});


// GET all Morse code letters
app.get('/api/morse-letters', async (req, res) => {
    try {
        const [results] = await promiseDb.query(
            'SELECT letter, morse_code FROM morse_letters ORDER BY letter ASC'
        );

        res.json(results);

    } catch (err) {
        console.error('Error fetching Morse letters:', err.message);

        res.status(500).json({
            message: 'Failed to retrieve Morse letters'
        });
    }
});

// POST: Create a new game session
app.post('/api/sessions', authenticateToken, async (req, res) => {
    let transactionStarted = false;

    try {
        const { level_id } = req.body;
        const player_id = req.user.player_id;

        // Validate input
        if (!player_id || !level_id) {
            return res.status(400).json({
                message: 'Player ID and Level ID are required.'
            });
        }

        // Get selected difficulty
        const [levels] = await promiseDb.execute(
            'SELECT * FROM levels WHERE level_id = ?',
            [level_id]
        );

        if (levels.length === 0) {
            return res.status(404).json({
                message: 'Difficulty level not found.'
            });
        }

        const selectedLevel = levels[0];

        // Check if player exists
        const [players] = await promiseDb.execute(
            'SELECT player_id FROM players WHERE player_id = ?',
            [player_id]
        );

        if (players.length === 0) {
            return res.status(404).json({
                message: 'Player not found.'
            });
        }

        // Start database transaction
        await promiseDb.beginTransaction();
        transactionStarted = true;

        // Generate 5 questions
        const questions = generateQuestions(
            selectedLevel.required_letters
        );

        // Create game session
        const [sessionResult] = await promiseDb.execute(
            `INSERT INTO game_sessions
            (player_id, level_id, total_questions)
            VALUES (?, ?, ?)`,
            [player_id, selectedLevel.level_id, 5]
        );

        const sessionId = sessionResult.insertId;


        // Get all Morse alphabet letter IDs
        const [letterRows] = await promiseDb.execute(
            'SELECT letter_id, letter FROM morse_letters'
        );

        // Create a lookup for each letter's database ID
        const letterMap = {};

        letterRows.forEach(row => {
            letterMap[row.letter] = row.letter_id;
        });

        // Save all 5 generated questions
        for (const question of questions) {

            // Insert question into morse_questions
            const [questionResult] = await promiseDb.execute(
                `INSERT INTO morse_questions
                (level_id, plane_direction)
                VALUES (?, ?)`,
                [selectedLevel.level_id, question.plane_direction]
            );

            const questionId = questionResult.insertId;

            // Save each letter in the question
            for (let i = 0; i < question.letters.length; i++) {
                const letter = question.letters[i];
                const letterId = letterMap[letter];

                if (!letterId) {
                    throw new Error(`Letter ${letter} not found in database.`);
                }

                await promiseDb.execute(
                    `INSERT INTO questions_letters
                    (question_id, letter_id, sequence_position)
                    VALUES (?, ?, ?)`,
                    [questionId, letterId, i + 1]
                );
            }

            // Connect question to the game session
            await promiseDb.execute(
                `INSERT INTO session_questions
                (session_id, question_id, question_number)
                VALUES (?, ?, ?)`,
                [sessionId, questionId, question.question_number]
            );
        }


        // Commit transaction
        await promiseDb.commit();
        transactionStarted = false;

        // Send response
        res.status(201).json({
            message: 'Game session created successfully!',
            session_id: sessionId,
            player_id: player_id,
            level: selectedLevel.level_name,
            questions: questions
        });

    
        } catch (error) {
            // Roll back transaction if something fails
            if (transactionStarted) {
                await promiseDb.rollback();
                transactionStarted = false;
            }

            console.error('Error creating game session:', error);

            res.status(500).json({
                message: 'Failed to create game session.'
            });
        }
    });



// POST: Submit an answer
app.post('/api/sessions/:session_id/answer', authenticateToken, async (req, res) => {
    let transactionStarted = false;
    try {
        const { session_id } = req.params;
        const { question_number, player_answer } = req.body;

        // Validate session ID
        const numericSessionId = Number(session_id);

        if (
            !Number.isInteger(numericSessionId) ||
            numericSessionId <= 0
        ) {
    return res.status(400).json({
        message: 'Invalid session ID.'
    });
}
        // Validate input
        if (
            question_number === undefined ||
            question_number === null ||
            player_answer === undefined ||
            player_answer === null
        ) {
            return res.status(400).json({
                message: 'Question number and player answer are required.'
            });
        }

        // Validate question number
        if (
            !Number.isInteger(question_number) ||
            question_number < 1 ||
            question_number > 5
        ) {
            return res.status(400).json({
                message: 'Invalid question number.'
            });
        }       

        // Validate player answer
        if (
            typeof player_answer !== 'string' ||
            player_answer.length > 100
        ) {
            return res.status(400).json({
                message: 'Player answer must be a valid string with a maximum of 100 characters.'
            });
        }

        // Normalize player answer
        const normalizedAnswer = player_answer.trim()
            ?  player_answer
                .trim()
                .split('/')
                .map(group => group.trim())
                .join(' / ')
                .split(' ')
                .filter(word => word !== '')
                .join(' ')
            : '';

        // Validate Morse code format only when an answer is provided
        if (normalizedAnswer !== '') {
            const morseGroups = normalizedAnswer.split('/');

            const isValidMorse = morseGroups.every(group => {
                const trimmedGroup = group.trim();

                return (
                    trimmedGroup.length > 0 &&
                    [...trimmedGroup].every(symbol =>
                        symbol === '.' || symbol === '-'
                    )
                );
            });

             if (
                !isValidMorse ||
                (!normalizedAnswer.includes('.') && !normalizedAnswer.includes('-'))
            ) {
                return res.status(400).json({
                    message: 'Invalid Morse code format. Use dots, dashes, and forward slashes only.'
             });
            }
        }

        // Start database transaction
        await promiseDb.beginTransaction();
        transactionStarted = true;

        // Check if game session exists
        const [sessions] = await promiseDb.execute(
            `SELECT session_id, status
            FROM game_sessions
            WHERE session_id = ? AND player_id = ?
            FOR UPDATE`,
            [session_id, req.user.player_id]
        );

        if (sessions.length === 0) {
            await promiseDb.rollback();
            transactionStarted = false;

            return res.status(404).json({
                message: 'Game session not found.'
            });
        }

        // Check if game session is still active
        if (sessions[0].status !== 'In Progress') {
            await promiseDb.rollback();
            transactionStarted = false;

            return res.status(400).json({
                message: 'This game session is no longer active.'
            });
        }

        // Check if question belongs to this session
        const [questions] = await promiseDb.execute(
            `SELECT
                sq.session_question_id,
                sq.question_id,
                sq.player_answer,
                GROUP_CONCAT(
                    ml.morse_code
                    ORDER BY ql.sequence_position
                    SEPARATOR ' / '
                ) AS correct_answer
             FROM session_questions sq
             JOIN questions_letters ql
                ON sq.question_id = ql.question_id
             JOIN morse_letters ml
                ON ql.letter_id = ml.letter_id
             WHERE sq.session_id = ?
             AND sq.question_number = ?
             GROUP BY
                sq.session_question_id,
                sq.question_id,
                sq.player_answer`,
            [session_id, question_number]
        );

        if (questions.length === 0) {
            await promiseDb.rollback();
            transactionStarted = false;

            return res.status(404).json({
                message: 'Question not found in this game session.'
            });
        }

        // Check if question has already been answered
        if (questions[0].player_answer !== null) {
            await promiseDb.rollback();
            transactionStarted = false;

            return res.status(400).json({
                message: 'This question has already been answered.'
            });
        }

        // Compare player's answer with the correct Morse answer
        const isCorrect =
            normalizedAnswer === questions[0].correct_answer;

        // Save player's answer
        await promiseDb.execute(
            `UPDATE session_questions
             SET player_answer = ?,
                 is_correct = ?,
                 answered_at = CURRENT_TIMESTAMP
             WHERE session_question_id = ?`,
            [
                normalizedAnswer,
                isCorrect,
                questions[0].session_question_id
            ]
        );

        // Update game session score
        if (isCorrect) {
            await promiseDb.execute(
                `UPDATE game_sessions
                 SET score = score + 1,
                     correct_answers = correct_answers + 1
                 WHERE session_id = ?`,
                [session_id]
            );
        } else {
            await promiseDb.execute(
                `UPDATE game_sessions
                 SET incorrect_answers = incorrect_answers + 1
                 WHERE session_id = ?`,
                [session_id]
            );
        }

        // Count answered questions
        const [answerCounts] = await promiseDb.execute(
            `SELECT COUNT(*) AS answered_count
             FROM session_questions
             WHERE session_id = ?
             AND player_answer IS NOT NULL`,
            [session_id]
        );

        const sessionCompleted =
            answerCounts[0].answered_count === 5;

        // Mark session as completed if all questions are answered
        if (sessionCompleted) {
            await promiseDb.execute(
                `UPDATE game_sessions
                 SET status = 'Completed',
                     date_completed = CURRENT_TIMESTAMP
                 WHERE session_id = ?`,
                [session_id]
            );
        }

        // Get updated game session details
        const [updatedSession] = await promiseDb.execute(
            `SELECT score, correct_answers, incorrect_answers, status
             FROM game_sessions
             WHERE session_id = ?`,
            [session_id]
        );

        // Commit successful transaction
        await promiseDb.commit();
        transactionStarted = false;

        // Send answer result
        res.json({
            message: 'Answer submitted successfully!',
            is_correct: isCorrect,
            score: updatedSession[0].score,
            correct_answers: updatedSession[0].correct_answers,
            incorrect_answers: updatedSession[0].incorrect_answers,
            session_completed: sessionCompleted
        });

    } catch (error) {
        // Roll back transaction if something fails
        if (transactionStarted) {
            await promiseDb.rollback();
            transactionStarted = false;
        }

        console.error('Error submitting answer:', error);

        res.status(500).json({
            message: 'Failed to submit answer.'
        });
    }
});

// GET: Retrieve game session results
app.get('/api/sessions/:session_id/results', authenticateToken, async (req, res) => {
    try {
        const { session_id } = req.params;

                // Check if game session exists
        const [sessions] = await promiseDb.execute(
            `SELECT *
            FROM game_sessions
            WHERE session_id = ? AND player_id = ?`,
            [session_id, req.user.player_id]
        );

        if (sessions.length === 0) {
            return res.status(404).json({
                message: 'Game session not found.'
            });
        }

                // Check if game session is completed
        if (sessions[0].status !== 'Completed') {
            return res.status(400).json({
                message: 'Game session is not yet completed.'
            });
        }

                // Retrieve all questions and player answers
        const [questionResults] = await promiseDb.execute(
            `SELECT
                sq.question_number,
                mq.plane_direction,
                GROUP_CONCAT(
                    ml.letter
                    ORDER BY ql.sequence_position
                    SEPARATOR ''
                ) AS letters,
                sq.player_answer,
                sq.is_correct
             FROM session_questions sq
             JOIN morse_questions mq
                ON sq.question_id = mq.question_id
             JOIN questions_letters ql
                ON sq.question_id = ql.question_id
             JOIN morse_letters ml
                ON ql.letter_id = ml.letter_id
             WHERE sq.session_id = ?
             GROUP BY
                sq.question_number,
                mq.plane_direction,
                sq.player_answer,
                sq.is_correct
             ORDER BY sq.question_number`,
            [session_id]
        );

            // Send final game results
        res.json({
            message: 'Game results retrieved successfully!',
            session_id: sessions[0].session_id,
            player_id: sessions[0].player_id,
            level_id: sessions[0].level_id,
            score: sessions[0].score,
            total_questions: sessions[0].total_questions,
            correct_answers: sessions[0].correct_answers,
            incorrect_answers: sessions[0].incorrect_answers,
            status: sessions[0].status,
            date_played: sessions[0].date_played,
            date_completed: sessions[0].date_completed,
            questions: questionResults
        });

    } catch (error) {
        console.error('Error retrieving game results:', error);

        res.status(500).json({
            message: 'Failed to retrieve game results.'
        });
    }
});

// PATCH: Abandon a game session

app.patch('/api/sessions/:session_id/abandon', authenticateToken, async (req, res) => {
    let transactionStarted = false;

    try {
        const { session_id } = req.params;

        // Validate session ID
        const numericSessionId = Number(session_id);

        if (
            !Number.isInteger(numericSessionId) ||
            numericSessionId <= 0
        ) {
            return res.status(400).json({
                message: 'Invalid session ID.'
            });
        }

        // Start database transaction
        await promiseDb.beginTransaction();
        transactionStarted = true;

        // Check if session exists and lock the row
        const [sessions] = await promiseDb.execute(
            `SELECT session_id, status
             FROM game_sessions
             WHERE session_id = ? AND player_id = ?
             FOR UPDATE`,
            [session_id, req.user.player_id]
        );

        if (sessions.length === 0) {
            await promiseDb.rollback();
            transactionStarted = false;

            return res.status(404).json({
                message: 'Game session not found.'
            });
        }

        // Check if session is still active
        if (sessions[0].status !== 'In Progress') {
            await promiseDb.rollback();
            transactionStarted = false;

            return res.status(400).json({
                message: 'This game session cannot be abandoned.'
            });
        }

        // Mark session as abandoned
        await promiseDb.execute(
            `UPDATE game_sessions
             SET status = 'Abandoned'
             WHERE session_id = ? AND player_id = ?`,
            [session_id, req.user.player_id]
        );

        // Commit successful transaction
        await promiseDb.commit();
        transactionStarted = false;

        res.json({
            message: 'Game session abandoned successfully!',
            session_id: numericSessionId,
            status: 'Abandoned'
        });

    } catch (error) {
        // Roll back transaction if something fails
        if (transactionStarted) {
            await promiseDb.rollback();
            transactionStarted = false;
        }

        console.error('Error abandoning game session:', error);

        res.status(500).json({
            message: 'Failed to abandon game session.'
        });
    }
});


// POST: Register a new player
app.post('/api/auth/register', async (req, res) => {
    try {
        let { username, email, password } = req.body;

        // Validate required fields
        if (!username || !email || !password) {
            return res.status(400).json({
                message: 'Username, email, and password are required.'
            });
        }

        // Clean input
        username = username.trim();
        email = email.trim().toLowerCase();

        // Validate username
        if (username.length < 3 || username.length > 25) {
            return res.status(400).json({
                message: 'Username must be between 3 and 25 characters.'
            });
        }

       // Validate email
       const atIndex = email.indexOf('@');
       const dotIndex = email.lastIndexOf('.');

        if (
            email.length > 255 ||
            atIndex <= 0 ||
            dotIndex <= atIndex + 1 ||
            dotIndex === email.length - 1 ||
            email.includes(' ')
        ) {
            return res.status(400).json({
                message: 'Please provide a valid email address.'
        });
    }

        // Validate password
        if (
            typeof password !== 'string' ||
            password.length < 8 ||
            Buffer.byteLength(password, 'utf8') > 72
        ) {
            return res.status(400).json({
                message: 'Password must be at least 8 characters and no more than 72 bytes.'
            });
        }

        // Hash password
        const passwordHash = await bcrypt.hash(password, 12);

        // Save player in database
        const [result] = await promiseDb.execute(
            `INSERT INTO players (username, email, password_hash)
             VALUES (?, ?, ?)`,
            [username, email, passwordHash]
        );

        // Send safe player information
        res.status(201).json({
            message: 'Player registered successfully!',
            player: {
                player_id: result.insertId,
                username: username,
                email: email
            }
        });

    } catch (error) {
        if (error.code === 'ER_DUP_ENTRY') {
            return res.status(409).json({
                message: 'This email address is already registered.'
            });
        }

        console.error('Error registering player:', error);

        res.status(500).json({
            message: 'Failed to register player.'
        });
    }
});

// POST: Login an existing player

app.post('/api/auth/login', async (req, res) => {
    try {
        let { email, password } = req.body;

        // Validate required fields
        if (!email || !password) {
            return res.status(400).json({
                message: 'Email and password are required.'
            });
        }

        // Clean email
        email = email.trim().toLowerCase();

        // Find player by email
        const [players] = await promiseDb.execute(
            `SELECT player_id, username, email, password_hash
             FROM players
             WHERE email = ?`,
            [email]
        );

        // Check if player exists
        if (players.length === 0) {
            return res.status(401).json({
                message: 'Invalid email or password.'
            });
        }

        const player = players[0];

        // Verify password
        const isPasswordValid = await bcrypt.compare(
            password,
            player.password_hash
        );

        if (!isPasswordValid) {
            return res.status(401).json({
                message: 'Invalid email or password.'
            });
        }

        // Generate authentication token
        const token = jwt.sign(
            { player_id: player.player_id },
            process.env.JWT_SECRET,
            { expiresIn: '7d' }
        );

        // Send login response
        res.json({
            message: 'Login successful!',
            token: token,
            player: {
                player_id: player.player_id,
                username: player.username,
                email: player.email
            }
        });

    } catch (error) {
        console.error('Error logging in:', error);

        res.status(500).json({
            message: 'Failed to log in.'
        });
    }
});


// GET: Retrieve player's game statistics and history
app.get('/api/sessions/my-sessions', authenticateToken, async (req, res) => {
    try {
        const playerId = req.user.player_id;

        // Retrieve aggregate statistics from completed games
        const [stats] = await promiseDb.execute(
            `SELECT
                COUNT(*) AS total_games,
                COALESCE(MAX(score), 0) AS best_score,
                COALESCE(ROUND(AVG(score), 2), 0) AS average_score,
                COALESCE(
                    ROUND(
                        SUM(correct_answers) * 100.0 /
                        NULLIF(SUM(correct_answers + incorrect_answers), 0),
                        2
                    ), 0
                ) AS accuracy,
                COALESCE(
                    SUM(TIMESTAMPDIFF(SECOND, date_played, date_completed)),
                    0
                ) AS total_playtime_seconds
             FROM game_sessions
             WHERE player_id = ? AND status = 'Completed'`,
            [playerId]
        );

        // Retrieve all game sessions for history
        const [history] = await promiseDb.execute(
            `SELECT
                gs.session_id,
                l.level_name AS difficulty,
                gs.score,
                gs.total_questions,
                gs.correct_answers,
                gs.incorrect_answers,
                gs.status,
                gs.date_played,
                gs.date_completed,
                CASE
                    WHEN gs.date_completed IS NOT NULL
                    THEN TIMESTAMPDIFF(SECOND, gs.date_played, gs.date_completed)
                    ELSE TIMESTAMPDIFF(SECOND, gs.date_played, NOW())
                END AS duration_seconds
             FROM game_sessions gs
             JOIN levels l ON gs.level_id = l.level_id
             WHERE gs.player_id = ?
                AND gs.status = 'Completed'
             ORDER BY gs.date_played DESC`,
            [playerId]
        );

        res.json({
            message: 'Player statistics and game history retrieved successfully!',
            statistics: stats[0],
            history: history
        });

    } catch (error) {
        console.error('Error retrieving player statistics:', error);

        res.status(500).json({
            message: 'Failed to retrieve player statistics and game history.'
        });
    }
});

// Start server
const PORT = process.env.PORT || 3000;

app.listen(PORT, () => {
    console.log(`Morse Flight API is running on port ${PORT}`);
});



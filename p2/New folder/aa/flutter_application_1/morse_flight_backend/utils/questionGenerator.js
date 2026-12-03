
const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

function generateRandomLetters(length) {
    let letters = '';

    for (let i = 0; i < length; i++) {
        const randomIndex = Math.floor(Math.random() * alphabet.length);
        letters += alphabet[randomIndex];
    }

    return letters;
}


function generateQuestions(requiredLetters) {
    const questions = [];

    // Randomly decide which direction gets 3 questions
    const landingCount = Math.random() < 0.5 ? 2 : 3;
    const takeoffCount = 5 - landingCount;

    // Create a mixture of directions
    const directions = [
        ...Array(landingCount).fill('Landing'),
        ...Array(takeoffCount).fill('Takeoff')
    ];

    // Shuffle directions randomly
    for (let i = directions.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));

        [directions[i], directions[j]] =
            [directions[j], directions[i]];
    }

    // Generate five questions
    for (let i = 0; i < 5; i++) {
        const letters = generateRandomLetters(requiredLetters);

        questions.push({
            question_number: i + 1,
            letters: letters,
            plane_direction: directions[i]
        });
    }

    return questions;
}


module.exports = {
    generateRandomLetters,
    generateQuestions
};

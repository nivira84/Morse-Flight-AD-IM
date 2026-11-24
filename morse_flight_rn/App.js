import React, { useEffect, useState } from 'react';
import {
  SafeAreaView, View, Text, TextInput, TouchableOpacity,
  ScrollView, StyleSheet, ActivityIndicator, StatusBar, Platform
} from 'react-native';

const API_URL = Platform.OS === 'web'
  ? 'http://localhost:3000'
  : 'http://10.0.2.2:3000';

export default function App() {
  const [screen, setScreen] = useState('login');
  const [mode, setMode] = useState('login');
  const [username, setUsername] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [token, setToken] = useState('');
  const [player, setPlayer] = useState(null);
  const [levels, setLevels] = useState([]);
  const [level, setLevel] = useState(null);
  const [session, setSession] = useState(null);
  const [questionIndex, setQuestionIndex] = useState(0);
  const [answer, setAnswer] = useState('');
  const [results, setResults] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  // BACKEND REQUEST
  async function api(path, options = {}, authToken = token) {
    let response;

    try {
      response = await fetch(API_URL + path, {
        ...options,
        headers: {
          'Content-Type': 'application/json',
          ...(authToken ? { Authorization: `Bearer ${authToken}` } : {}),
          ...options.headers,
        },
      });
    } catch (error) {
      console.log('ACTUAL API ERROR:', error);
      console.log('ERROR MESSAGE:', error.message);

      throw new Error(error.message);
    }

    const data = await response.json().catch(() => ({}));

    if (!response.ok) {
      throw new Error(data.message || 'Request failed.');
    }

    return data;
  }

  // LOAD LEVELS
  async function loadLevels() {
    const data = await api('/api/levels', {}, '');
    setLevels(Array.isArray(data) ? data : data.levels || []);
  }

  useEffect(() => {
    loadLevels().catch(e => setError(e.message));
  }, []);

  // LOGIN / REGISTER
  async function authenticate() {
    setError('');

    if (!email.trim() || !password) {
      setError('Enter your email and password.');
      return;
    }

    if (mode === 'register' && !username.trim()) {
      setError('Enter your username.');
      return;
    }

    setLoading(true);

    try {
      if (mode === 'register') {
        await api('/api/auth/register', {
          method: 'POST',
          body: JSON.stringify({ username, email, password }),
        }, '');
      }

      const data = await api('/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email, password }),
      }, '');

      setToken(data.token);
      setPlayer(data.player);
      await loadLevels();
      setScreen('home');

    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  }

  // START GAME
  async function startGame(selectedLevel) {
    setLoading(true);
    setError('');

    try {
      const data = await api('/api/sessions', {
        method: 'POST',
        body: JSON.stringify({ level_id: selectedLevel.level_id }),
      });

      if (!data.session_id || !data.questions?.length) {
        throw new Error('No questions received from backend.');
      }

      setLevel(selectedLevel);
      setSession(data);
      setQuestionIndex(0);
      setAnswer('');
      setScreen('game');

    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  }

  // SUBMIT ANSWER
  async function submitAnswer() {
    if (!answer.trim()) {
      setError('Enter your Morse code first.');
      return;
    }

    const question = session.questions[questionIndex];

    setLoading(true);
    setError('');

    try {
      const data = await api(
        `/api/sessions/${session.session_id}/answer`,
        {
          method: 'POST',
          body: JSON.stringify({
            question_number: question.question_number,
            player_answer: answer.trim(),
          }),
        }
      );

      if (data.session_completed) {
        const finalResults = await api(
          `/api/sessions/${session.session_id}/results`
        );

        setResults(finalResults);
        setScreen('results');
      } else {
        setQuestionIndex(index => index + 1);
        setAnswer('');
      }

    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  }

  // REUSABLE BUTTON
  function Button({ title, onPress, secondary = false }) {
    return (
      <TouchableOpacity
        style={[styles.button, secondary && styles.secondary]}
        onPress={onPress}
        disabled={loading}
      >
        <Text style={[styles.buttonText, secondary && styles.secondaryText]}>
          {title}
        </Text>
      </TouchableOpacity>
    );
  }

  const question = session?.questions?.[questionIndex];

  return (
    <SafeAreaView style={styles.container}>
      <StatusBar barStyle="light-content" />

      <ScrollView contentContainerStyle={styles.page}>
        <Text style={styles.logo}>✈ MORSE FLIGHT</Text>

        {/* LOGIN / REGISTER */}
        {(screen === 'login') && (
          <>
            <Text style={styles.heading}>
              {mode === 'login' ? 'Pilot Login' : 'Create Account'}
            </Text>

            {mode === 'register' && (
              <TextInput
                style={styles.input}
                placeholder="Username"
                placeholderTextColor="#aaa"
                value={username}
                onChangeText={setUsername}
              />
            )}

            <TextInput
              style={styles.input}
              placeholder="Email"
              placeholderTextColor="#aaa"
              autoCapitalize="none"
              value={email}
              onChangeText={setEmail}
            />

            <TextInput
              style={styles.input}
              placeholder="Password"
              placeholderTextColor="#aaa"
              secureTextEntry
              value={password}
              onChangeText={setPassword}
            />

            <Button
              title={loading ? 'PLEASE WAIT...' : mode.toUpperCase()}
              onPress={authenticate}
            />

            <Button
              secondary
              title={mode === 'login' ? 'CREATE ACCOUNT' : 'BACK TO LOGIN'}
              onPress={() => {
                setMode(mode === 'login' ? 'register' : 'login');
                setError('');
              }}
            />
          </>
        )}

        {/* HOME */}
        {screen === 'home' && (
          <>
            <Text style={styles.heading}>
              Welcome, {player?.username || 'Pilot'}
            </Text>

            <Text style={styles.subtitle}>Choose Difficulty</Text>

            {levels.map(item => (
              <Button
                key={item.level_id}
                title={`${item.level_name} - ${item.required_letters} Letters`}
                onPress={() => startGame(item)}
              />
            ))}

            <Button
              secondary
              title="LOG OUT"
              onPress={() => {
                setToken('');
                setPlayer(null);
                setScreen('login');
              }}
            />
          </>
        )}

        {/* GAME */}
        {screen === 'game' && (
          <>
            <Text style={styles.heading}>
              {level?.level_name} Training
            </Text>

            {question && (
              <>
                <Text style={styles.subtitle}>
                  Question {questionIndex + 1} of {session.questions.length}
                </Text>

                <Text style={styles.heading}>
                  {question.plane_direction === 'Landing'
                    ? '🛬 LANDING'
                    : '🛫 TAKEOFF'}
                </Text>

                <Text style={styles.subtitle}>
                  Decode these letters:
                </Text>

                <Text style={styles.signal}>
                  {question.letters.split('').join('   ')}
                </Text>

                <Text style={styles.answer}>
                  {answer || 'Your Morse code appears here'}
                </Text>

                <View style={styles.row}>
                  <View style={styles.half}>
                    <Button title="DOT  •" onPress={() => setAnswer(a => a + '.')} />
                  </View>
                  <View style={styles.half}>
                    <Button title="DASH  −" onPress={() => setAnswer(a => a + '-')} />
                  </View>
                </View>

                <Button
                  title="NEXT LETTER  /"
                  onPress={() => setAnswer(a => a + ' / ')}
                />

                <Button
                  secondary
                  title="CLEAR"
                  onPress={() => setAnswer('')}
                />

                <Button
                  title="SUBMIT ANSWER"
                  onPress={submitAnswer}
                />
              </>
            )}
          </>
        )}

        {/* RESULTS */}
        {screen === 'results' && (
          <>
            <Text style={styles.heading}>Mission Complete!</Text>

            <Text style={styles.score}>
              Score: {results?.score ?? 0} / {results?.total_questions ?? 5}
            </Text>

            <Text style={styles.subtitle}>
              Correct: {results?.correct_answers ?? 0}
            </Text>

            <Text style={styles.subtitle}>
              Incorrect: {results?.incorrect_answers ?? 0}
            </Text>

            {(results?.questions || []).map((item, index) => (
              <View key={index} style={styles.review}>
                <Text style={styles.reviewTitle}>
                  Question {item.question_number}
                </Text>
                <Text style={styles.subtitle}>{item.letters}</Text>
                <Text style={styles.subtitle}>
                  Your answer: {item.player_answer || 'No answer'}
                </Text>
                <Text style={{
                  color: item.is_correct ? '#59d8c8' : '#ff8585',
                  fontWeight: 'bold',
                }}>
                  {item.is_correct ? 'CORRECT' : 'INCORRECT'}
                </Text>
              </View>
            ))}

            <Button
              title="RETURN HOME"
              onPress={() => {
                setSession(null);
                setResults(null);
                setScreen('home');
              }}
            />
          </>
        )}

        {error ? <Text style={styles.error}>{error}</Text> : null}

        {loading && (
          <ActivityIndicator color="#59d8c8" style={{ margin: 15 }} />
        )}
      </ScrollView>
    </SafeAreaView>
  );
}

// DESIGN
const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: '#071321',
  },
  page: {
    flexGrow: 1,
    justifyContent: 'center',
    padding: 22,
  },
  logo: {
    color: '#59d8c8',
    fontSize: 27,
    fontWeight: 'bold',
    textAlign: 'center',
    marginBottom: 30,
  },
  heading: {
    color: 'white',
    fontSize: 23,
    fontWeight: 'bold',
    marginVertical: 15,
    textAlign: 'center',
  },
  subtitle: {
    color: '#aab8c8',
    marginVertical: 8,
    textAlign: 'center',
  },
  input: {
    backgroundColor: '#14283b',
    color: 'white',
    padding: 15,
    borderRadius: 9,
    marginVertical: 7,
  },
  button: {
    backgroundColor: '#20aaa6',
    padding: 15,
    borderRadius: 9,
    alignItems: 'center',
    marginVertical: 6,
  },
  buttonText: {
    color: '#061923',
    fontWeight: 'bold',
  },
  secondary: {
    backgroundColor: 'transparent',
    borderWidth: 1,
    borderColor: '#466075',
  },
  secondaryText: {
    color: 'white',
  },
  signal: {
    color: 'white',
    fontSize: 38,
    fontWeight: 'bold',
    textAlign: 'center',
    marginVertical: 25,
  },
  answer: {
    color: '#59d8c8',
    backgroundColor: '#14283b',
    padding: 17,
    borderRadius: 9,
    fontSize: 19,
    marginVertical: 15,
  },
  row: {
    flexDirection: 'row',
    gap: 8,
  },
  half: {
    flex: 1,
  },
  score: {
    color: '#59d8c8',
    fontSize: 30,
    textAlign: 'center',
    fontWeight: 'bold',
  },
  review: {
    backgroundColor: '#14283b',
    padding: 15,
    borderRadius: 9,
    marginVertical: 6,
  },
  reviewTitle: {
    color: '#59d8c8',
    fontWeight: 'bold',
  },
  error: {
    color: '#ff8585',
    textAlign: 'center',
    marginTop: 15,
  },
});


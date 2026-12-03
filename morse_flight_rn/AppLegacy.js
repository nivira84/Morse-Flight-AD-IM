
import React, { useEffect, useState } from 'react';
import {
  View, Text, TextInput, TouchableOpacity, ScrollView,
  SafeAreaView, StyleSheet, ActivityIndicator
} from 'react-native';

const API = (
  process.env.EXPO_PUBLIC_API_URL || 'https://morse-flight-backend.onrender.com'
).replace(/\/+$/, '');

const COLORS = {
  bg: '#0B1220',
  panel: '#131E33',
  gold: '#FFB020',
  blue: '#4FC3F7',
  green: '#3DDC84',
  red: '#FF5252',
  white: '#FFFFFF',
  muted: '#7D8BA6',
};

const MORSE = {
  A: '.-', B: '-...', C: '-.-.', D: '-..', E: '.',
  F: '..-.', G: '--.', H: '....', I: '..', J: '.---',
  K: '-.-', L: '.-..', M: '--', N: '-.', O: '---',
  P: '.--.', Q: '--.-', R: '.-.', S: '...', T: '-',
  U: '..-', V: '...-', W: '.--', X: '-..-',
  Y: '-.--', Z: '--..',
};

const showMorse = s => String(s || '')
  .replace(/\./g, '•')
  .replace(/-/g, '—');

export default function App() {
  const [screen, setScreen] = useState('auth');
  const [mode, setMode] = useState('login');
  const [username, setUsername] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [token, setToken] = useState('');
  const [player, setPlayer] = useState(null);
  const [levels, setLevels] = useState([]);
  const [level, setLevel] = useState(null);
  const [session, setSession] = useState(null);
  const [index, setIndex] = useState(0);
  const [answer, setAnswer] = useState('');
  const [results, setResults] = useState(null);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  const question = session?.questions?.[index];

  // BACKEND CONNECTION
  async function api(path, options = {}, auth = token) {
    const res = await fetch(API + path, {
      ...options,
      headers: {
        'Content-Type': 'application/json',
        ...(auth ? { Authorization: `Bearer ${auth}` } : {}),
      },
    });

    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw Error(data.message || 'Request failed');
    return data;
  }

  async function loadLevels(auth = '') {
    const data = await api('/api/levels', {}, auth);
    setLevels(Array.isArray(data) ? data : data.levels || []);
  }

  useEffect(() => {
    loadLevels().catch(e => setError(e.message));
  }, []);

  // LOGIN / REGISTER
  async function authenticate() {
    setLoading(true);
    setError('');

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
      await loadLevels(data.token);
      setScreen('home');
      setPassword('');
    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  }

  // START GAME
  async function startGame(item) {
    setLoading(true);
    setError('');

    try {
      const data = await api('/api/sessions', {
        method: 'POST',
        body: JSON.stringify({ level_id: item.level_id }),
      });

      if (!data.questions?.length) throw Error('No questions received.');

      setLevel(item);
      setSession(data);
      setIndex(0);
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
    if (!answer.trim()) return setError('Enter your Morse code.');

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
        const final = await api(
          `/api/sessions/${session.session_id}/results`
        );
        setResults(final);
        setScreen('results');
      } else {
        setIndex(i => i + 1);
        setAnswer('');
      }
    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  }

  // REUSABLE UI
  function Button({ title, onPress, outline = false, color }) {
    return (
      <TouchableOpacity
        style={[
          s.button,
          outline && s.outline,
          color && { backgroundColor: color },
        ]}
        onPress={onPress}
        disabled={loading}
      >
        <Text style={[
          s.buttonText,
          outline && { color: COLORS.white },
        ]}>
          {title}
        </Text>
      </TouchableOpacity>
    );
  }

  function Panel({ children }) {
    return <View style={s.panel}>{children}</View>;
  }

  function Header() {
    return (
      <View style={{ alignItems: 'center', marginBottom: 25 }}>
        <Text style={{ color: COLORS.gold, fontSize: 45 }}>✈</Text>
        <Text style={s.logo}>MORSE FLIGHT</Text>
        <Text style={s.muted}>AIR TRAFFIC CONTROL · MORSE TRAINER</Text>
      </View>
    );
  }

  // MAIN SCREENS
  function AuthScreen() {
    return (
      <Panel>
        <Header />
        <Text style={s.heading}>
          {mode === 'login' ? 'PILOT LOGIN' : 'CREATE ACCOUNT'}
        </Text>

        {mode === 'register' && (
          <TextInput
            style={s.input}
            placeholder="Username"
            placeholderTextColor={COLORS.muted}
            value={username}
            onChangeText={setUsername}
          />
        )}

        <TextInput
          style={s.input}
          placeholder="Email"
          placeholderTextColor={COLORS.muted}
          value={email}
          onChangeText={setEmail}
          autoCapitalize="none"
          keyboardType="email-address"
        />

        <TextInput
          style={s.input}
          placeholder="Password"
          placeholderTextColor={COLORS.muted}
          value={password}
          onChangeText={setPassword}
          secureTextEntry
        />

        <Button
          title={mode === 'login' ? 'LOGIN' : 'REGISTER'}
          onPress={authenticate}
        />

        <Button
          outline
          title={mode === 'login' ? 'CREATE ACCOUNT' : 'BACK TO LOGIN'}
          onPress={() => setMode(mode === 'login' ? 'register' : 'login')}
        />
      </Panel>
    );
  }

  function HomeScreen() {
    return (
      <Panel>
        <Header />
        <Text style={s.heading}>
          WELCOME, {player?.username || 'PILOT'}
        </Text>
        <Text style={s.muted}>SELECT DIFFICULTY</Text>

        {levels.map(item => (
          <Button
            key={item.level_id}
            title={`${item.level_name} · ${item.required_letters} LETTERS`}
            color={level?.level_id === item.level_id
              ? COLORS.green : '#202C42'}
            onPress={() => setLevel(item)}
          />
        ))}

        <Button
          title="START SHIFT"
          onPress={() => level && startGame(level)}
        />

        <Button outline title="MORSE CHART" onPress={() => setScreen('chart')} />
        <Button outline title="TUTORIAL" onPress={() => setScreen('tutorial')} />
        <Button outline title="LOG OUT" onPress={() => {
          setToken('');
          setPlayer(null);
          setLevel(null);
          setScreen('auth');
        }} />
      </Panel>
    );
  }

  function GameScreen() {
    if (!question) return null;

    const incoming = question.plane_direction === 'Landing';

    return (
      <Panel>
        <Text style={s.muted}>
          AIRCRAFT {index + 1} / {session.questions.length}
        </Text>

        <Text style={[s.heading, { color: incoming ? COLORS.blue : COLORS.gold }]}>
          {incoming ? '🛬 LANDING' : '🛫 TAKEOFF'}
        </Text>

        <View style={s.sky}>
          <Text style={{ fontSize: 55 }}>✈</Text>
          <Text style={s.muted}>MORSE FLIGHT AIRSPACE</Text>
        </View>

        <Text style={s.muted}>DECODE THESE LETTERS</Text>
        <Text style={s.signal}>
          {question.letters.split('').join('   ')}
        </Text>

        <Text style={s.answer}>
          {showMorse(answer) || 'YOUR TRANSMISSION'}
        </Text>

        <View style={s.row}>
          <View style={{ flex: 1 }}>
            <Button title="DOT  •" onPress={() => setAnswer(a => a + '.')} />
          </View>
          <View style={{ flex: 1 }}>
            <Button title="DASH  —" onPress={() => setAnswer(a => a + '-')} />
          </View>
        </View>

        <Button title="NEXT LETTER  /" onPress={() => setAnswer(a => a + ' / ')} />
        <Button outline title="CLEAR" onPress={() => setAnswer('')} />
        <Button title="TRANSMIT" color={COLORS.green} onPress={submitAnswer} />
      </Panel>
    );
  }

  function ResultsScreen() {
    return (
      <Panel>
        <Header />
        <Text style={s.heading}>MISSION COMPLETE</Text>
        <Text style={s.score}>
          {results?.score ?? 0} / {results?.total_questions ?? 5}
        </Text>

        <Text style={s.muted}>
          CORRECT: {results?.correct_answers ?? 0}
        </Text>
        <Text style={s.muted}>
          INCORRECT: {results?.incorrect_answers ?? 0}
        </Text>

        {(results?.questions || []).map((item, i) => (
          <View key={i} style={s.review}>
            <Text style={s.white}>
              AIRCRAFT {item.question_number}: {item.letters}
            </Text>
            <Text style={s.muted}>
              Your answer: {item.player_answer || 'No answer'}
            </Text>
            <Text style={{
              color: item.is_correct ? COLORS.green : COLORS.red,
              fontWeight: 'bold',
            }}>
              {item.is_correct ? 'CORRECT' : 'INCORRECT'}
            </Text>
          </View>
        ))}

        <Button title="RETURN HOME" onPress={() => {
          setSession(null);
          setResults(null);
          setScreen('home');
        }} />
      </Panel>
    );
  }

  function ChartScreen() {
    return (
      <Panel>
        <Text style={s.heading}>MORSE CODE CHART</Text>
        <View style={s.chart}>
          {Object.entries(MORSE).map(([letter, code]) => (
            <View key={letter} style={s.chartCell}>
              <Text style={s.white}>{letter}</Text>
              <Text style={{ color: COLORS.blue }}>
                {showMorse(code)}
              </Text>
            </View>
          ))}
        </View>
        <Button title="BACK" onPress={() => setScreen('home')} />
      </Panel>
    );
  }

  function TutorialScreen() {
    return (
      <Panel>
        <Text style={s.heading}>QUICK TUTORIAL</Text>
        {[
          '01 · Read the aircraft landing or takeoff request.',
          '02 · Decode the displayed letters.',
          '03 · Enter dots and dashes in the correct order.',
          '04 · Use NEXT LETTER to separate characters.',
          '05 · Transmit your answer.',
        ].map(item => (
          <Text key={item} style={s.tutorial}>{item}</Text>
        ))}
        <Button title="BACK" onPress={() => setScreen('home')} />
      </Panel>
    );
  }

  return (
    <SafeAreaView style={s.container}>
      <ScrollView contentContainerStyle={s.page}>
        {screen === 'auth' && <AuthScreen />}
        {screen === 'home' && <HomeScreen />}
        {screen === 'game' && <GameScreen />}
        {screen === 'results' && <ResultsScreen />}
        {screen === 'chart' && <ChartScreen />}
        {screen === 'tutorial' && <TutorialScreen />}

        {!!error && <Text style={s.error}>{error}</Text>}
        {loading && <ActivityIndicator color={COLORS.gold} size="large" />}
      </ScrollView>
    </SafeAreaView>
  );
}

// COMPACT DESIGN STYLES
const s = StyleSheet.create({
  container: { flex: 1, backgroundColor: COLORS.bg },
  page: { flexGrow: 1, justifyContent: 'center', padding: 16 },
  panel: {
    backgroundColor: COLORS.panel,
    borderRadius: 16,
    borderWidth: 1,
    borderColor: '#29364C',
    padding: 18,
    marginBottom: 15,
  },
  logo: {
    color: COLORS.white,
    fontSize: 29,
    fontWeight: '900',
    letterSpacing: 3,
  },
  heading: {
    color: COLORS.white,
    fontSize: 21,
    fontWeight: '900',
    textAlign: 'center',
    marginVertical: 15,
  },
  muted: {
    color: COLORS.muted,
    textAlign: 'center',
    marginVertical: 8,
    fontSize: 12,
  },
  white: { color: COLORS.white, fontWeight: 'bold' },
  input: {
    backgroundColor: COLORS.bg,
    color: COLORS.white,
    padding: 14,
    borderRadius: 10,
    marginVertical: 7,
  },
  button: {
    backgroundColor: COLORS.gold,
    padding: 14,
    borderRadius: 11,
    alignItems: 'center',
    marginVertical: 6,
  },
  outline: {
    backgroundColor: 'transparent',
    borderWidth: 1,
    borderColor: COLORS.gold,
  },
  buttonText: {
    color: '#111827',
    fontWeight: '900',
    letterSpacing: 1,
  },
  sky: {
    height: 135,
    backgroundColor: '#0F2A4A',
    borderRadius: 12,
    justifyContent: 'center',
    alignItems: 'center',
    marginVertical: 15,
  },
  signal: {
    color: COLORS.blue,
    fontSize: 27,
    textAlign: 'center',
    fontWeight: 'bold',
    marginVertical: 15,
  },
  answer: {
    color: COLORS.white,
    backgroundColor: COLORS.bg,
    padding: 16,
    borderRadius: 10,
    textAlign: 'center',
    fontSize: 19,
    marginVertical: 10,
  },
  row: { flexDirection: 'row', gap: 10 },
  score: {
    color: COLORS.gold,
    fontSize: 42,
    fontWeight: '900',
    textAlign: 'center',
  },
  review: {
    backgroundColor: COLORS.bg,
    padding: 12,
    borderRadius: 10,
    marginVertical: 5,
  },
  chart: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    justifyContent: 'space-between',
  },
  chartCell: {
    width: '23%',
    backgroundColor: COLORS.bg,
    padding: 10,
    alignItems: 'center',
    borderRadius: 8,
    marginBottom: 8,
  },
  tutorial: {
    color: COLORS.white,
    backgroundColor: COLORS.bg,
    padding: 13,
    borderRadius: 9,
    marginVertical: 5,
  },
  error: {
    color: COLORS.red,
    textAlign: 'center',
    padding: 10,
  },
});

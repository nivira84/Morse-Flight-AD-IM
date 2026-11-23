import React, { useEffect, useRef, useState } from 'react';
import {
  SafeAreaView,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from 'react-native';

type Direction = 'INCOMING' | 'OUTGOING';
type Difficulty = 'EASY' | 'NORMAL' | 'DIFFICULT';

interface DifficultyConfig {
  label: string;
  lettersCount: number;
  timeLimit: number;
  points: number;
}

interface Aircraft {
  id: number;
  callsign: string;
  direction: Direction;
  letters: string;
}

const DIFFICULTY_CONFIG: Record<Difficulty, DifficultyConfig> = {
  EASY: { label: 'Easy', lettersCount: 2, timeLimit: 35, points: 100 },
  NORMAL: { label: 'Normal', lettersCount: 3, timeLimit: 30, points: 200 },
  DIFFICULT: { label: 'Difficult', lettersCount: 5, timeLimit: 20, points: 350 },
};

const MORSE_MAP: Record<string, string> = {
  A: '.-',
  B: '-...',
  C: '-.-.',
  D: '-..',
  E: '.',
  F: '..-.',
  G: '--.',
  H: '....',
  I: '..',
  J: '.---',
  K: '-.-',
  L: '.-..',
  M: '--',
  N: '-.',
  O: '---',
  P: '.--.',
  Q: '--.-',
  R: '.-.',
  S: '...',
  T: '-',
  U: '..-',
  V: '...-',
  W: '.--',
  X: '-..-',
  Y: '-.--',
  Z: '--..',
};

const LETTERS = Object.keys(MORSE_MAP);

function generateMockAircraft(difficulty: Difficulty, id: number): Aircraft {
  const { lettersCount } = DIFFICULTY_CONFIG[difficulty];
  const direction: Direction = Math.random() < 0.5 ? 'INCOMING' : 'OUTGOING';
  let letters = '';
  for (let i = 0; i < lettersCount; i++) {
    letters += LETTERS[Math.floor(Math.random() * LETTERS.length)];
  }
  const flightNum = Math.floor(100 + Math.random() * 899);
  return {
    id,
    callsign: direction === 'INCOMING' ? `MF-${flightNum}` : `DEP-${flightNum}`,
    direction,
    letters,
  };
}

function encodeLettersToMorse(letters: string): string {
  return letters
    .split('')
    .map((ch) => MORSE_MAP[ch] ?? '')
    .join(' ');
}

export default function App() {
  const [difficulty, setDifficulty] = useState<Difficulty>('EASY');
  const [aircraft, setAircraft] = useState<Aircraft | null>(null);
  const [morseInput, setMorseInput] = useState<string>('');
  const [timeLeft, setTimeLeft] = useState<number>(DIFFICULTY_CONFIG.EASY.timeLimit);
  const [score, setScore] = useState<number>(0);
  const [correctCount, setCorrectCount] = useState<number>(0);
  const [incorrectCount, setIncorrectCount] = useState<number>(0);
  const [statusMessage, setStatusMessage] = useState<string>(
    'Select a difficulty and start shift.'
  );
  const [isLocked, setIsLocked] = useState<boolean>(false);

  const counterRef = useRef<number>(1);
  const nextTimeoutRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const clearNextTimeout = () => {
    if (nextTimeoutRef.current) {
      clearTimeout(nextTimeoutRef.current);
      nextTimeoutRef.current = null;
    }
  };

  useEffect(() => {
    return () => clearNextTimeout();
  }, []);

  const spawnAircraft = (diff: Difficulty) => {
    clearNextTimeout();
    const nextPlane = generateMockAircraft(diff, counterRef.current++);
    setAircraft(nextPlane);
    setMorseInput('');
    setTimeLeft(DIFFICULTY_CONFIG[diff].timeLimit);
    setIsLocked(false);
    setStatusMessage(
      nextPlane.direction === 'INCOMING'
        ? 'Incoming aircraft approaching — process landing transmission!'
        : 'Outgoing aircraft preparing — process takeoff transmission!'
    );
  };

  const startSession = (diff: Difficulty = difficulty) => {
    setDifficulty(diff);
    setScore(0);
    setCorrectCount(0);
    setIncorrectCount(0);
    spawnAircraft(diff);
  };

  const handleSubmit = (timedOut = false) => {
    if (!aircraft || isLocked) return;

    // One attempt per aircraft: lock immediately upon submission or timeout
    setIsLocked(true);

    const expected = encodeLettersToMorse(aircraft.letters);
    const normalizedInput = morseInput.trim();
    const isCorrect = !timedOut && normalizedInput === expected;

    if (isCorrect) {
      const earned = DIFFICULTY_CONFIG[difficulty].points;
      setScore((prev) => prev + earned);
      setCorrectCount((prev) => prev + 1);
      setStatusMessage(
        aircraft.direction === 'INCOMING'
          ? `CLEARED TO LAND (+${earned} pts)`
          : `CLEARED FOR TAKEOFF (+${earned} pts)`
      );
    } else {
      setIncorrectCount((prev) => prev + 1);
      setStatusMessage(
        timedOut
          ? `TIME EXPIRED — Operation failed (Expected: ${expected})`
          : `TRANSMISSION FAILED — Operation failed (Expected: ${expected})`
      );
    }

    // Aircraft disappears after validation, then next aircraft appears
    nextTimeoutRef.current = setTimeout(() => {
      setAircraft(null);
      nextTimeoutRef.current = setTimeout(() => {
        spawnAircraft(difficulty);
      }, 450);
    }, 1100);
  };

  useEffect(() => {
    if (!aircraft || isLocked) return;

    if (timeLeft <= 0) {
      handleSubmit(true);
      return;
    }

    const timer = setInterval(() => {
      setTimeLeft((prev) => (prev > 0 ? prev - 1 : 0));
    }, 1000);

    return () => clearInterval(timer);
  }, [aircraft, isLocked, timeLeft]);

  const appendSymbol = (symbol: string) => {
    if (!aircraft || isLocked) return;
    setMorseInput((prev) => `${prev}${symbol}`);
  };

  const handleBackspace = () => {
    if (!aircraft || isLocked) return;
    setMorseInput((prev) => prev.slice(0, -1));
  };

  const handleClear = () => {
    if (!aircraft || isLocked) return;
    setMorseInput('');
  };

  const incomingActive = aircraft?.direction === 'INCOMING';
  const outgoingActive = aircraft?.direction === 'OUTGOING';

  return (
    <SafeAreaView style={styles.container}>
      <Text style={styles.title}>MORSE FLIGHT ATC</Text>

      {/* Difficulty Selector */}
      <View style={styles.row}>
        {(['EASY', 'NORMAL', 'DIFFICULT'] as Difficulty[]).map((level) => {
          const active = difficulty === level;
          return (
            <TouchableOpacity
              key={level}
              style={[styles.diffBtn, active && styles.diffBtnActive]}
              onPress={() => startSession(level)}
            >
              <Text style={[styles.diffText, active && styles.diffTextActive]}>
                {DIFFICULTY_CONFIG[level].label}
              </Text>
              <Text style={styles.diffSub}>
                {DIFFICULTY_CONFIG[level].lettersCount}L · {DIFFICULTY_CONFIG[level].timeLimit}s
              </Text>
            </TouchableOpacity>
          );
        })}
      </View>

      {/* Score & Counters */}
      <View style={styles.statsBar}>
        <View style={styles.statBox}>
          <Text style={styles.statLabel}>SCORE</Text>
          <Text style={styles.statValue}>{score}</Text>
        </View>
        <View style={styles.statBox}>
          <Text style={styles.statLabel}>CORRECT</Text>
          <Text style={[styles.statValue, styles.okText]}>{correctCount}</Text>
        </View>
        <View style={styles.statBox}>
          <Text style={styles.statLabel}>INCORRECT</Text>
          <Text style={[styles.statValue, styles.errText]}>{incorrectCount}</Text>
        </View>
        <View style={styles.statBox}>
          <Text style={styles.statLabel}>TIMER</Text>
          <Text style={styles.statValue}>{aircraft ? `${timeLeft}s` : '--'}</Text>
        </View>
      </View>

      {/* Four Indicator Lights */}
      <View style={styles.lightsGrid}>
        <LightPill label="Incoming (Landing)" active={incomingActive} color="#22c55e" />
        <LightPill label="Outgoing (Takeoff)" active={outgoingActive} color="#38bdf8" />
        <LightPill label="Landing Available" active={incomingActive} color="#f59e0b" />
        <LightPill label="Takeoff Available" active={outgoingActive} color="#a855f7" />
      </View>

      {/* Aircraft & Assigned Letters Display */}
      <View style={styles.radarCard}>
        {aircraft ? (
          <>
            <Text style={styles.callsign}>
              {aircraft.callsign} · {aircraft.direction}
            </Text>
            <Text style={styles.letters}>{aircraft.letters}</Text>
          </>
        ) : (
          <Text style={styles.noAircraft}>NO ACTIVE AIRCRAFT ON RADAR</Text>
        )}
        <Text style={styles.statusMsg}>{statusMessage}</Text>
      </View>

      {/* Morse Sequence Display */}
      <View style={styles.morseBox}>
        <Text style={styles.morseLabel}>TRANSMISSION SEQUENCE (use space between letters)</Text>
        <Text style={styles.morseValue}>{morseInput || ' '}</Text>
      </View>

      {/* Morse Input Controls */}
      <View style={styles.row}>
        <TouchableOpacity
          style={[styles.keyBtn, (!aircraft || isLocked) && styles.disabled]}
          onPress={() => appendSymbol('.')}
          disabled={!aircraft || isLocked}
        >
          <Text style={styles.keyText}>• DOT</Text>
        </TouchableOpacity>
        <TouchableOpacity
          style={[styles.keyBtn, (!aircraft || isLocked) && styles.disabled]}
          onPress={() => appendSymbol('-')}
          disabled={!aircraft || isLocked}
        >
          <Text style={styles.keyText}>— DASH</Text>
        </TouchableOpacity>
        <TouchableOpacity
          style={[styles.secondaryBtn, (!aircraft || isLocked) && styles.disabled]}
          onPress={() => appendSymbol(' ')}
          disabled={!aircraft || isLocked}
        >
          <Text style={styles.secondaryText}>SPACE</Text>
        </TouchableOpacity>
      </View>

      <View style={styles.row}>
        <TouchableOpacity
          style={[styles.secondaryBtn, (!aircraft || isLocked) && styles.disabled]}
          onPress={handleBackspace}
          disabled={!aircraft || isLocked}
        >
          <Text style={styles.secondaryText}>DEL</Text>
        </TouchableOpacity>
        <TouchableOpacity
          style={[styles.secondaryBtn, (!aircraft || isLocked) && styles.disabled]}
          onPress={handleClear}
          disabled={!aircraft || isLocked}
        >
          <Text style={styles.secondaryText}>CLEAR</Text>
        </TouchableOpacity>
        <TouchableOpacity
          style={[styles.transmitBtn, (!aircraft || isLocked) && styles.disabled]}
          onPress={() => handleSubmit(false)}
          disabled={!aircraft || isLocked}
        >
          <Text style={styles.transmitText}>TRANSMIT (1 TRY)</Text>
        </TouchableOpacity>
      </View>
    </SafeAreaView>
  );
}

function LightPill({
  label,
  active,
  color,
}: {
  label: string;
  active: boolean;
  color: string;
}) {
  return (
    <View style={[styles.lightPill, active && { borderColor: color, backgroundColor: '#1e293b' }]}>
      <View
        style={[
          styles.dot,
          { backgroundColor: active ? color : '#334155' },
        ]}
      />
      <Text style={[styles.lightText, active && styles.lightTextActive]} numberOfLines={1}>
        {label}
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: '#0b1120',
    padding: 16,
    justifyContent: 'space-between',
  },
  title: {
    color: '#f8fafc',
    fontSize: 22,
    fontWeight: '800',
    textAlign: 'center',
    letterSpacing: 1.5,
  },
  row: {
    flexDirection: 'row',
    gap: 8,
  },
  diffBtn: {
    flex: 1,
    backgroundColor: '#1e293b',
    paddingVertical: 8,
    paddingHorizontal: 6,
    borderRadius: 8,
    alignItems: 'center',
    borderWidth: 1,
    borderColor: '#334155',
  },
  diffBtnActive: {
    borderColor: '#38bdf8',
    backgroundColor: '#0f172a',
  },
  diffText: {
    color: '#cbd5e1',
    fontWeight: '700',
    fontSize: 13,
  },
  diffTextActive: {
    color: '#38bdf8',
  },
  diffSub: {
    color: '#94a3b8',
    fontSize: 11,
    marginTop: 2,
  },
  statsBar: {
    flexDirection: 'row',
    gap: 8,
  },
  statBox: {
    flex: 1,
    backgroundColor: '#111827',
    borderRadius: 8,
    padding: 8,
    alignItems: 'center',
    borderWidth: 1,
    borderColor: '#1f2937',
  },
  statLabel: {
    color: '#94a3b8',
    fontSize: 10,
    fontWeight: '700',
  },
  statValue: {
    color: '#f8fafc',
    fontSize: 16,
    fontWeight: '800',
    marginTop: 2,
  },
  okText: { color: '#4ade80' },
  errText: { color: '#f87171' },
  lightsGrid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 8,
  },
  lightPill: {
    width: '48.8%',
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    backgroundColor: '#111827',
    borderRadius: 8,
    padding: 10,
    borderWidth: 1,
    borderColor: '#1f2937',
  },
  dot: {
    width: 12,
    height: 12,
    borderRadius: 6,
  },
  lightText: {
    color: '#64748b',
    fontSize: 12,
    fontWeight: '600',
    flex: 1,
  },
  lightTextActive: {
    color: '#f8fafc',
  },
  radarCard: {
    backgroundColor: '#111827',
    borderRadius: 12,
    padding: 16,
    alignItems: 'center',
    borderWidth: 1,
    borderColor: '#1e293b',
  },
  callsign: {
    color: '#38bdf8',
    fontSize: 13,
    fontWeight: '700',
    letterSpacing: 1,
  },
  letters: {
    color: '#f8fafc',
    fontSize: 36,
    fontWeight: '900',
    letterSpacing: 8,
    marginVertical: 8,
  },
  noAircraft: {
    color: '#64748b',
    fontSize: 15,
    fontWeight: '700',
    marginVertical: 14,
  },
  statusMsg: {
    color: '#cbd5e1',
    fontSize: 12,
    textAlign: 'center',
  },
  morseBox: {
    backgroundColor: '#0f172a',
    borderRadius: 10,
    padding: 12,
    borderWidth: 1,
    borderColor: '#334155',
  },
  morseLabel: {
    color: '#94a3b8',
    fontSize: 11,
    marginBottom: 4,
  },
  morseValue: {
    color: '#fbbf24',
    fontSize: 22,
    fontWeight: '800',
    letterSpacing: 3,
    minHeight: 30,
  },
  keyBtn: {
    flex: 1,
    backgroundColor: '#2563eb',
    paddingVertical: 14,
    borderRadius: 10,
    alignItems: 'center',
  },
  keyText: {
    color: '#ffffff',
    fontWeight: '800',
    fontSize: 15,
  },
  secondaryBtn: {
    backgroundColor: '#1e293b',
    paddingVertical: 14,
    paddingHorizontal: 14,
    borderRadius: 10,
    alignItems: 'center',
    borderWidth: 1,
    borderColor: '#334155',
  },
  secondaryText: {
    color: '#e2e8f0',
    fontWeight: '700',
    fontSize: 13,
  },
  transmitBtn: {
    flex: 1.4,
    backgroundColor: '#16a34a',
    paddingVertical: 14,
    borderRadius: 10,
    alignItems: 'center',
  },
  transmitText: {
    color: '#ffffff',
    fontWeight: '800',
    fontSize: 13,
  },
  disabled: {
    opacity: 0.4,
  },
});
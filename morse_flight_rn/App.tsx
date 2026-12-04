import React, { useEffect, useRef, useState } from 'react';
import {
  ActivityIndicator,
  Animated,
  BackHandler,
  Easing,
  Modal,
  Platform,
  ScrollView,
  StatusBar,
  StyleSheet,
  Text,
  TextInput,
  TouchableOpacity,
  useWindowDimensions,
  View,
  Image,
} from 'react-native';

import { Ionicons, MaterialIcons } from '@expo/vector-icons';

// ============================================================================
// 1. TYPES & CONSTANTS
// ============================================================================

type ScreenName = 'login' | 'home' | 'difficulty' | 'game';
type DifficultyKey = 'easy' | 'normal' | 'difficult';
type FlightStatus = 'LANDING' | 'TAKEOFF' | 'HOLDING';

interface DifficultyConfig {
  key: DifficultyKey;
  label: string;
  lettersCount: number;
  morseHint: string;
  pointsPerQuestion: number;
  timeLimit: number;
}

interface QuestionItem {
  question_number: number;
  letters: string[];
  status: FlightStatus;
}

// Shape returned by GET /api/levels
interface LevelItem {
  level_id: number | string;
  level_name: string;
  required_letters: number;
}

interface HistoryRecord {
  id: string;
  date: string;
  difficulty: string;
  score: number;
  correctCount: number;
  totalQuestions: number;
}

const COLORS = {
  navyDark: '#102533',
  navyPanel: '#163042',
  slateInput: '#465B69',
  teal: '#1DA59E',
  tealLight: '#58B6C0',
  gold: '#F2C96B',
  goldDark: '#D9AE4E',
  skyBlue: '#2EA8E5',
  skyLight: '#75C9F2',
  white: '#FFFFFF',
  mutedText: '#B7C7D1',
  danger: '#E05A5A',
  success: '#34C77B',
};

const GAME = {
  bg: '#0B1220',
  panel: '#131E33',
  panelDeep: '#0C1423',
  border: '#29364C',
  gold: '#FFB020',
  blue: '#4FC3F7',
  green: '#3DDC84',
  red: '#FF5252',
  white: '#FFFFFF',
  muted: '#7D8BA6',
};

// Show each letter's Morse code under the keypad (training mode).
// Set to false to hide it, because it gives away the answer.
const SHOW_MORSE_HINT = true;

const showMorse = (code: string) => code.replace(/\./g, '•').replace(/-/g, '—');
const sleep = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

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

const DIFFICULTIES: DifficultyConfig[] = [
  {
    key: 'easy',
    label: 'Easy',
    lettersCount: 2,
    morseHint: '. .- ... -.--', // EASY
    pointsPerQuestion: 10,
    timeLimit: 25,
  },
  {
    key: 'normal',
    label: 'Normal',
    lettersCount: 3,
    morseHint: '-. --- .-. -- .- .-..', // NORMAL
    pointsPerQuestion: 20,
    timeLimit: 15,
  },
  {
    key: 'difficult',
    label: 'Difficult',
    lettersCount: 5,
    morseHint: '-.. .. ..-. ..-. .. -.-. ..- .-.. -', // DIFFICULT
    pointsPerQuestion: 30,
    timeLimit: 10,
  },
];

const LEVEL_META: Record<
  DifficultyKey,
  { icon: keyof typeof MaterialIcons.glyphMap; color: string; role: string }
> = {
  easy:      { icon: 'flight-land',   color: '#4CD08A', role: 'Student controller' },
  normal:    { icon: 'radar',         color: '#FFB300', role: 'Certified controller' },
  difficult: { icon: 'local-airport', color: '#FF6B6B', role: 'Chief of the tower' },
};

function KeyHint({ k, label }: { k: string; label: string }) {
  return (
    <View style={styles.lvlKeyHint}>
      <View style={styles.lvlKeyBox}>
        <Text style={styles.lvlKeyChar}>{k}</Text>
      </View>
      <Text style={styles.lvlKeyLabel}>{label}</Text>
    </View>
  );
}


// ============================================================================
// 2. BACKEND / DATABASE SERVICE HOOKS (Real backend, same endpoints as the original App.js)
// ============================================================================

// Same backend address as the original App.js (do not change)
const API =
  Platform.OS === 'web' ? 'https://morseflight.onrender.com' : 'https://morseflight.onrender.com';

// ============================================================================
// 3. HELPERS (questions now come from the server)
// ============================================================================

// ============================================================================
// 4. DECORATIVE ARTWORK COMPONENTS (Clean, Watermark-Free Illustrations)
// ============================================================================

// Tower size lives here: change these numbers and the plane's flight height follows.
const GROUND_H = 34; // runway strip height (tower & terminal stand on it)
const TOWER_PARTS = { antenna: 34, roof: 16, cab: 36, shaft: 220 };
const TOWER_TOP =
  GROUND_H + TOWER_PARTS.antenna + TOWER_PARTS.roof + TOWER_PARTS.cab + TOWER_PARTS.shaft;
const PLANE_BOTTOM = TOWER_TOP + 24; // plane always flies 24px above the antenna tip
const PLANE_GLYPH = 120;
// Second plane: smaller + higher + slower = looks farther away
const FAR_PLANE_GLYPH = 56;
const FAR_PLANE_BOTTOM = PLANE_BOTTOM + PLANE_GLYPH + 20; // always above the first plane
const SCENE_COMPACT_HEIGHT = FAR_PLANE_BOTTOM + FAR_PLANE_GLYPH + 24;

function AnimatedTowerArt({ compact = false }: { compact?: boolean }) {
    const planeProgress = useRef(new Animated.Value(0)).current;
  const farPlaneProgress = useRef(new Animated.Value(0.45)).current; // starts mid-screen
  const [sceneWidth, setSceneWidth] = useState<number>(360);

  useEffect(() => {
    const native = Platform.OS !== 'web';

    // Near plane: fast
    const nearLoop = Animated.loop(
      Animated.timing(planeProgress, {
        toValue: 1,
        duration: 7000,
        easing: Easing.linear,
        useNativeDriver: native,
      })
    );

    // Far plane: slow (finishes its first pass, then loops from the left edge)
    const farRun = Animated.sequence([
      Animated.timing(farPlaneProgress, {
        toValue: 1,
        duration: 12000 * 0.55,
        easing: Easing.linear,
        useNativeDriver: native,
      }),
      Animated.loop(
        Animated.timing(farPlaneProgress, {
          toValue: 1,
          duration: 12000,
          easing: Easing.linear,
          useNativeDriver: native,
        })
      ),
    ]);

    nearLoop.start();
    farRun.start();
    return () => {
      nearLoop.stop();
      farRun.stop();
    };
  }, [planeProgress, farPlaneProgress]);

  // Near plane (contrail + glyph) is ~250 wide: fully off-screen at both ends.
  const PLANE_WIDTH = 250;
  const translateX = planeProgress.interpolate({
    inputRange: [0, 1],
    outputRange: [-PLANE_WIDTH, sceneWidth + 20],
  });
  const translateY = planeProgress.interpolate({
    inputRange: [0, 0.5, 1],
    outputRange: [10, 0, -6],
  });
  const planeScale = planeProgress.interpolate({
    inputRange: [0, 0.5, 1],
    outputRange: [0.92, 1.08, 0.96],
  });

  // Far plane (~120 wide): barely changes size, drifts slowly
  const FAR_PLANE_WIDTH = 120;
  const farTranslateX = farPlaneProgress.interpolate({
    inputRange: [0, 1],
    outputRange: [-FAR_PLANE_WIDTH, sceneWidth + 20],
  });
  const farTranslateY = farPlaneProgress.interpolate({
    inputRange: [0, 0.5, 1],
    outputRange: [4, 0, -3],
  });

  return (
    <View
      style={[styles.towerScene, compact && styles.towerSceneCompact]}
      onLayout={(e) => setSceneWidth(e.nativeEvent.layout.width)}
    >
      {/* Sky clouds */}
      <View style={[styles.cloud, { top: '8%', left: '10%', width: 90, height: 28 }]} />
      <View style={[styles.cloud, { top: '30%', right: '8%', width: 110, height: 32 }]} />
      <View style={[styles.cloud, { bottom: '34%', left: '4%', width: 130, height: 38 }]} />

        {/* Far airplane: smaller, higher, hazier and slower = distance */}
      <Animated.View
        style={[
          styles.farPlaneWrap,
          { transform: [{ translateX: farTranslateX }, { translateY: farTranslateY }, { rotate: '-4deg' }] },
        ]}
      >
        <View style={styles.farContrail} />
        <Text style={styles.farPlaneGlyph}>✈</Text>
      </Animated.View>

      {/* Large airplane crossing the full screen, always above the tower */}
      <Animated.View
        style={[
          styles.flyingPlaneWrap,
          { transform: [{ translateX }, { translateY }, { scale: planeScale }, { rotate: '-6deg' }] },
        ]}
      >
        <View style={styles.contrail} />
        <Text style={styles.flyingPlaneGlyph}>✈</Text>
      </Animated.View>

      {/* Taller ATC control tower */}
      <View style={styles.towerStructure}>
        <View style={styles.towerAntenna} />
        <View style={styles.towerCabRoof} />
        <View style={styles.towerCabWindows}>
          <View style={styles.cabPane} />
          <View style={styles.cabPane} />
          <View style={styles.cabPane} />
        </View>
        <View style={styles.towerShaft}>
          <View style={styles.towerStripe} />
        </View>
      </View>

      {/* Bigger terminal building (2 rows of windows + entrance) */}
      <View style={styles.terminalBuilding}>
        <View style={styles.terminalWindowRow}>
          {[0, 1, 2, 3, 4].map((i) => (
            <View key={`a${i}`} style={styles.terminalWindow} />
          ))}
        </View>
        <View style={styles.terminalWindowRow}>
          {[0, 1, 2, 3, 4].map((i) => (
            <View key={`b${i}`} style={styles.terminalWindow} />
          ))}
        </View>
        <View style={styles.terminalDoor} />
      </View>

      {/* Runway */}
      <View style={styles.runwayGround}>
        <View style={styles.runwayDashRow}>
          <View style={styles.runwayDash} />
          <View style={styles.runwayDash} />
          <View style={styles.runwayDash} />
          <View style={styles.runwayDash} />
        </View>
      </View>
    </View>
  );
}

function DriftingPlane() {
  const progress = useRef(new Animated.Value(0)).current;
  const [panelWidth, setPanelWidth] = useState<number>(360);

  useEffect(() => {
    const loop = Animated.loop(
      Animated.timing(progress, {
        toValue: 1,
        duration: 14000,
        easing: Easing.linear,
        useNativeDriver: Platform.OS !== 'web',
      })
    );
    loop.start();
    return () => loop.stop();
  }, [progress]);

  const PLANE_SIZE = 46;
  const translateX = progress.interpolate({
    inputRange: [0, 1],
    outputRange: [-PLANE_SIZE - 20, panelWidth + 20],
  });
  // gentle up/down bob while it crosses
  const translateY = progress.interpolate({
    inputRange: [0, 0.25, 0.5, 0.75, 1],
    outputRange: [0, -8, 0, 8, 0],
  });

  return (
    <View
      style={StyleSheet.absoluteFill}
      pointerEvents="none"
      onLayout={(e) => setPanelWidth(e.nativeEvent.layout.width)}
    >
      <Animated.Text
        style={[
          styles.driftingPlane,
          { transform: [{ translateX }, { translateY }, { rotate: '-14deg' }] },
        ]}
      >
        ✈
      </Animated.Text>
    </View>
  );
}

/**
 * Home background: DAYTIME view from INSIDE the control tower.
 */
function ControlTowerInteriorBackdrop() {
  const { width, height } = useWindowDimensions();

  return (
    <View
      pointerEvents="none"
      style={[
        StyleSheet.absoluteFill,
        { backgroundColor: '#1B3140' },
      ]}
    >
      <Image
        source={require('./assets/towerportrait.png')}
        style={{
          width: width * 1.25,
          height: height * 1.25,
          position: 'absolute',
          left: -width * 0.125,
          top: -height * 0.125,
        }}
        resizeMode="cover"
      />
    </View>
  );
}

const STARS: Array<[number, number, number]> = [
  [8, 12, 2], [20, 30, 3], [34, 10, 2], [46, 24, 2], [58, 8, 3],
  [70, 34, 2], [82, 16, 2], [92, 28, 3], [14, 52, 2], [62, 50, 2],
];

function StatBox({ value, label, color }: { value: string | number; label: string; color: string }) {
  return (
    <View style={styles.gStatBox}>
      <Text style={[styles.gStatValue, { color }]}>{value}</Text>
      <Text style={styles.gStatLabel}>{label}</Text>
    </View>
  );
}

function IndicatorLight({ label, active, color }: { label: string; active: boolean; color: string }) {
  return (
    <View style={styles.gLightItem}>
      <View
        style={[
          styles.gLightDot,
          active && {
            backgroundColor: color,
            shadowColor: color,
            shadowOpacity: 0.9,
            shadowRadius: 10,
            shadowOffset: { width: 0, height: 0 },
            elevation: 6,
          },
        ]}
      />
      <Text style={[styles.gLightLabel, active && { color: GAME.white, fontWeight: '700' }]}>{label}</Text>
    </View>
  );
}

/**
 *  status   : LANDING -> plane descends and touches down; TAKEOFF -> waits on the runway
 *  isNight  : random day/night, chosen once per aircraft
 *  outcome  : null while waiting. 'done' -> plane exits (lifts off / rolls away).
 *             'fail' -> plane stays, turns red and fades.
 *  questionKey changes for every new aircraft and restarts the arrival animation.
 */
function GameFlightScene({
  status,
  isNight,
  questionKey,
  outcome,
  large = false,
}: {
  status: FlightStatus;
  isNight: boolean;
  questionKey: string;
  outcome: 'done' | 'fail' | null;
  large?: boolean;
}) {
  const native = Platform.OS !== 'web';
  const { width: windowWidth, height: windowHeight } =
  useWindowDimensions();

const isMobileWeb =
  Platform.OS === 'web' && windowWidth < 600;

const sceneHeight = isMobileWeb
  ? 145
  : windowHeight < 760
    ? 105
    : large
      ? 280
      : 260;
  const arrive = useRef(new Animated.Value(0)).current;
  const leave = useRef(new Animated.Value(0)).current;
  const [w, setW] = useState<number>(320);
  const landing = status === 'LANDING';
  const LANDING_MS = 8000; //slow landing

  useEffect(() => {
    arrive.setValue(0);
    leave.setValue(0);
    Animated.timing(arrive, {
      toValue: 1,
      duration: landing ? LANDING_MS : 700,
      easing: landing ? Easing.inOut(Easing.sin) : Easing.out(Easing.cubic),
      useNativeDriver: native,
    }).start();
  }, [questionKey]);

  useEffect(() => {
    if (!outcome) return;
    Animated.timing(leave, {
      toValue: 1,
      duration: 1100,
      easing: Easing.in(Easing.cubic),
      useNativeDriver: native,
    }).start();
  }, [outcome]);

  const failed = outcome === 'fail';
  const arriveX = arrive.interpolate({
    inputRange: [0, 1],
    outputRange: landing ? [-80, w * 0.45] : [w * 0.2, w * 0.2],
  });
  const arriveY = arrive.interpolate({
    inputRange: [0, 1],
    outputRange: landing ? [-120, 0] : [0, 0],
  });
  const arriveOpacity = arrive.interpolate({
    inputRange: [0, 1],
    outputRange: landing ? [1, 1] : [0, 1],
  });
  const leaveX = leave.interpolate({ inputRange: [0, 1], outputRange: [0, failed ? 0 : w] });
  const leaveY = leave.interpolate({
    inputRange: [0, 1],
    outputRange: [0, landing || failed ? 0 : -110],
  });
  const leaveOpacity = failed
    ? leave.interpolate({ inputRange: [0, 1], outputRange: [1, 0] })
    : leave.interpolate({ inputRange: [0, 0.85, 1], outputRange: [1, 1, 0] });
  const rotate = landing
    ? arrive.interpolate({ inputRange: [0, 1], outputRange: ['12deg', '0deg'] })
    : leave.interpolate({ inputRange: [0, 1], outputRange: ['0deg', failed ? '0deg' : '-20deg'] });

  const sky = isNight ? '#13315C' : '#4FA8E8';
  const runwayColor = isNight ? '#232C3A' : '#5B6670';
  const dashColor = isNight ? '#9AA6B6' : '#E3E8EC';

  return (
        <View
        style={[styles.gScene, { backgroundColor: sky, height: sceneHeight, width: '100%'}]}
        onLayout={(e) => setW(e.nativeEvent.layout.width)}
    >
      {isNight ? (
        <>
          {STARS.map(([x, y, size], i) => (
            <View
              key={i}
              style={{
                position: 'absolute',
                left: `${x}%`,
                top: `${y}%`,
                width: size,
                height: size,
                borderRadius: size / 2,
                backgroundColor: '#FFFFFF',
                opacity: 0.85,
              }}
            />
          ))}
          <View style={styles.gMoon} />
        </>
      ) : (
        <>
          <View style={styles.gSun} />
          <View style={[styles.gCloud, { top: '18%', left: '12%', width: 90, height: 24 }]} />
          <View style={[styles.gCloud, { top: '38%', left: '58%', width: 70, height: 20 }]} />
        </>
      )}

      <View style={[styles.gRunway, { backgroundColor: runwayColor }]}>
        {Array.from({ length: 10 }).map((_, i) => (
          <View key={i} style={[styles.gRunwayDash, { backgroundColor: dashColor }]} />
        ))}
      </View>

      <Animated.View
        style={[
          styles.gPlane,
          {
            opacity: Animated.multiply(arriveOpacity, leaveOpacity),
            transform: [
              { translateX: Animated.add(arriveX, leaveX) },
              { translateY: Animated.add(arriveY, leaveY) },
              { rotate },
            ],
          },
        ]}
      >
        <Text
            style={[
                styles.gPlaneGlyph,
                large && { fontSize: 130, lineHeight: 95},
                failed && { color: GAME.red },
            ]}
        >
            ✈
        </Text>
      </Animated.View>
    </View>
  );
}

// ============================================================================
// 5. MAIN APP COMPONENT (4-SCREEN FLOW)
// ============================================================================

export default function App() {
  const { height } = useWindowDimensions();

  // Navigation State
  const [screen, setScreen] = useState<ScreenName>('login');
  const [showMorseHints, setShowMorseHints] = useState(true);

  // Auth & User State
  const [pilotName, setPilotName] = useState<string>('Pilot');
  const [email, setEmail] = useState<string>('');
  const [password, setPassword] = useState<string>('');
  const [authError, setAuthError] = useState<string>('');
  const [registerModalVisible, setRegisterModalVisible] = useState<boolean>(false);
  const [regName, setRegName] = useState<string>('');
  const [regEmail, setRegEmail] = useState<string>('');
  const [regPassword, setRegPassword] = useState<string>('');

  // History State
  const [historyModalVisible, setHistoryModalVisible] = useState<boolean>(false);
  const [gameHistory, setGameHistory] = useState<HistoryRecord[]>([]);

  // Gameplay State
  const [selectedDifficulty, setSelectedDifficulty] = useState<DifficultyConfig>(DIFFICULTIES[1]);
  const [questions, setQuestions] = useState<QuestionItem[]>([]);
  const [morseRefVisible, setMorseRefVisible] = useState<boolean>(false);
  const [currentIndex, setCurrentIndex] = useState<number>(0);
  const [userInput, setUserInput] = useState<string>('');
  const [score, setScore] = useState<number>(0);
  const [correctCount, setCorrectCount] = useState<number>(0);
  const [feedback, setFeedback] = useState<{ type: 'correct' | 'wrong'; message: string } | null>(null);
  const [hasSubmittedCurrent, setHasSubmittedCurrent] = useState<boolean>(false);
  const [summaryModalVisible, setSummaryModalVisible] = useState<boolean>(false);
  const [wrongCount, setWrongCount] = useState<number>(0);
  const [timeLeft, setTimeLeft] = useState<number>(30);
  const [nightFlags, setNightFlags] = useState<boolean[]>([]); // random day/night per aircraft
  const [outcome, setOutcome] = useState<'done' | 'fail' | null>(null);
  const [abandonVisible, setAbandonVisible] = useState<boolean>(false);
  const runIdRef = useRef<number>(0); // bumps on start/abandon so stale timers do nothing

  // Backend state
  const [token, setToken] = useState<string>('');
  const [levels, setLevels] = useState<LevelItem[]>([]);
  const [sessionId, setSessionId] = useState<string | number | null>(null);
  const [finalResults, setFinalResults] = useState<any>(null);
  const [loading, setLoading] = useState<boolean>(false);
  const [error, setError] = useState<string>('');

  const totalQuestions = questions.length;



  // --------------------------------------------------------------------------
  // BACKEND CONNECTION (same logic as the original App.js)
  // --------------------------------------------------------------------------
  async function api(path: string, options: RequestInit = {}, auth: string = token): Promise<any> {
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

  async function loadLevels(auth: string = '') {
    const data = await api('/api/levels', {}, auth);
    setLevels(Array.isArray(data) ? data : data.levels || []);
  }

  useEffect(() => {
    loadLevels().catch(() => {});
  }, []);

  // --------------------------------------------------------------------------
  // Screen 1 Handlers: Login & Create Account
  // --------------------------------------------------------------------------
  const loginRequest = async (loginEmail: string, loginPassword: string) => {
    const data = await api(
      '/api/auth/login',
      { method: 'POST', body: JSON.stringify({ email: loginEmail, password: loginPassword }) },
      ''
    );
    setToken(data.token);
    setPilotName(data.player?.username || 'Pilot');
    await loadLevels(data.token);
    setScreen('home');
  };

  const handleLogin = async () => {
    if (!email.trim() || !password.trim()) {
      setAuthError('Please enter your pilot email and password.');
      return;
    }
    setLoading(true);
    setAuthError('');
    try {
      await loginRequest(email.trim(), password);
      setPassword('');
    } catch (e: any) {
      setAuthError(e.message);
    } finally {
      setLoading(false);
    }
  };

  const handleCreateAccount = async () => {
    if (!regName.trim() || !regEmail.trim() || !regPassword.trim()) {
      setAuthError('Please fill in name, email and password.');
      return;
    }
    setLoading(true);
    setAuthError('');
    try {
      await api(
        '/api/auth/register',
        {
          method: 'POST',
          body: JSON.stringify({
            username: regName.trim(),
            email: regEmail.trim(),
            password: regPassword,
          }),
        },
        ''
      );
      await loginRequest(regEmail.trim(), regPassword);
      setEmail(regEmail.trim());
      setRegisterModalVisible(false);
      setRegName('');
      setRegEmail('');
      setRegPassword('');
    } catch (e: any) {
      setAuthError(e.message);
    } finally {
      setLoading(false);
    }
  };

  const handleLogout = () => {
    setToken('');
    setPilotName('Pilot');
    setPassword('');
    setAuthError('');
    setSessionId(null);
    setQuestions([]);
    setFinalResults(null);
    setGameHistory([]);
    setScreen('login');
  };

  // --------------------------------------------------------------------------
  // Screen 3 -> 4 Handler: Start a session on the selected difficulty
  // --------------------------------------------------------------------------
  const startGameWithDifficulty = async (diff: DifficultyConfig) => {
    const level =
      levels.find((l) => Number(l.required_letters) === diff.lettersCount) ||
      levels.find((l) => String(l.level_name).toLowerCase().includes(diff.key));

    if (!level) {
      setError('This difficulty is not available on the server.');
      return;
    }

    setLoading(true);
    setError('');
    try {
      const data = await api('/api/sessions', {
  method: 'POST',
  body: JSON.stringify({ level_id: level.level_id }),
});

if (!data.questions?.length) throw Error('No questions received.');

setSelectedDifficulty(diff);
setSessionId(data.session_id);

setQuestions(
  data.questions.map((q: any): QuestionItem => ({
    question_number: q.question_number,
    letters: String(q.letters).split(''),
    status: q.plane_direction === 'Landing' ? 'LANDING' : 'TAKEOFF',
  }))
);

// Reset previous game session
setCurrentIndex(0);
setUserInput('');
setScore(0);
setCorrectCount(0);
setFeedback(null);
setHasSubmittedCurrent(false);
setFinalResults(null);
setSummaryModalVisible(false);
setWrongCount(0);
setOutcome(null);
setAbandonVisible(false);
setTimeLeft(diff.timeLimit);

setNightFlags(data.questions.map(() => Math.random() < 0.5));

runIdRef.current += 1;
setScreen('game');
    } catch (e: any) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  };

  // --------------------------------------------------------------------------
  // Screen 4 Handlers: Morse Input, Submit to server, Next Question
  // --------------------------------------------------------------------------
    const appendMorseToken = (symbol: '.' | '-' | ' / ') => {
    if (hasSubmittedCurrent || loading) return;
    const letterCount = questions[currentIndex]?.letters.length ?? 0;
    setUserInput((prev) => {
      const parts = prev.split('/');
      if (symbol === ' / ') {
        if (!prev.trim() || prev.trimEnd().endsWith('/')) return prev; // nothing typed yet
        if (parts.length >= letterCount) return prev; // already on the last letter
        return prev + ' / ';
      }
      if (parts[parts.length - 1].trim().length >= 4) return prev; // Morse letters max 4 symbols
      return prev + symbol;
    });
  };

  const handleBackspace = () => {
    if (hasSubmittedCurrent || loading) return;
    setUserInput((prev) => (prev.endsWith(' / ') ? prev.slice(0, -3) : prev.slice(0, -1)));
  };

  const goToNextQuestion = () => {
    setCurrentIndex((prev) => prev + 1);
    setUserInput('');
    setFeedback(null);
    setOutcome(null);
    setHasSubmittedCurrent(false);
    setTimeLeft(selectedDifficulty.timeLimit);
  };

  // ONE attempt per aircraft: send to the backend, play the exit animation,
  // then the aircraft disappears and the next one is generated.
  const submitAnswer = async (auto: boolean = false) => {
    const currentQ = questions[currentIndex];
    if (!currentQ || loading || hasSubmittedCurrent) return;

    const answer = auto ? '' : userInput.trim();
    if (!answer && !auto && timeLeft > 0) return; // manual transmit needs an answer

    const runId = runIdRef.current;
    setLoading(true);
    setError('');
    setHasSubmittedCurrent(true); // locks the keypad: no retries

    try {
      const data = await api(`/api/sessions/${sessionId}/answer`, {
        method: 'POST',
        body: JSON.stringify({
          question_number: currentQ.question_number,
          player_answer: answer,
        }),
      });

      const knowsResult = typeof data.is_correct === 'boolean';
      if (typeof data.score === 'number') setScore(data.score);
      if (knowsResult) {
        if (data.is_correct) setCorrectCount((prev) => prev + 1);
        else setWrongCount((prev) => prev + 1);
        setFeedback(
          data.is_correct
            ? { type: 'correct', message: 'CLEARED!' }
            : { type: 'wrong', message: 'MISSED!' }
        );
      }
      setOutcome(knowsResult && !data.is_correct ? 'fail' : 'done');

      await sleep(1300); // let the aircraft leave the screen
      if (runId !== runIdRef.current) return; // player abandoned meanwhile

      if (data.session_completed) {
        const final = await api(`/api/sessions/${sessionId}/results`);
        if (runId !== runIdRef.current) return;
        setFinalResults(final);

        await loadGameHistory();

        setSummaryModalVisible(true);
      } else {
        goToNextQuestion();
      }
    } catch (e: any) {
      setError(e.message);
      setHasSubmittedCurrent(false); // request failed, so the attempt did not count
    } finally {
      setLoading(false);
    }
  };

// Enter: move to the next letter; on the last letter, transmit
  const handleEnter = () => {
    const q = questions[currentIndex];
    if (!q || hasSubmittedCurrent || loading) return;
    const parts = userInput.split('/').map((p) => p.trim());
    if (!parts[parts.length - 1]) return; // current letter is still empty
    if (parts.length < q.letters.length) appendMorseToken(' / ');
    else submitAnswer(false);
  };

  // Latest handlers for the timer / keyboard effects (avoids stale closures)
  const submitRef = useRef<(auto?: boolean) => void>(() => {});
  const appendRef = useRef<(symbol: '.' | '-' | ' / ') => void>(() => {});
  const backspaceRef = useRef<() => void>(() => {});
  const enterRef = useRef<() => void>(() => {});
  enterRef.current = handleEnter;
  submitRef.current = submitAnswer;
  appendRef.current = appendMorseToken;
  backspaceRef.current = handleBackspace;

  // Countdown: runs only while an aircraft is waiting for an answer
  useEffect(() => {
    if (
      screen !== 'game' ||
      !questions.length ||
      hasSubmittedCurrent ||
      abandonVisible ||
      summaryModalVisible
    ) {
      return;
    }
    const id = setInterval(() => setTimeLeft((t) => (t <= 1 ? 0 : t - 1)), 1000);
    return () => clearInterval(id);
  }, [screen, questions.length, hasSubmittedCurrent, abandonVisible, summaryModalVisible, currentIndex]);

  // Time is up: auto-transmit whatever was typed
  useEffect(() => {
    if (timeLeft === 0 && screen === 'game' && !hasSubmittedCurrent && !summaryModalVisible) {
      submitRef.current(true);
    }
  }, [timeLeft]);

  // Android hardware back button opens the abandon dialog during a game
  useEffect(() => {
    if (screen !== 'game') return;
    const sub = BackHandler.addEventListener('hardwareBackPress', () => {
      if (summaryModalVisible) return false;
      setAbandonVisible(true);
      return true;
    });
    return () => sub.remove();
  }, [screen, summaryModalVisible]);

  // Chrome keyboard shortcuts: V = dot, N = dash, Space = next letter, Backspace, Enter = transmit
  useEffect(() => {
    const doc = (globalThis as any).document;
    if (Platform.OS !== 'web' || !doc || screen !== 'game') return;
    const onKey = (e: any) => {
      if (abandonVisible || summaryModalVisible) return;
      const k = String(e.key).toLowerCase();
      if (k === 'v') appendRef.current('.');
      else if (k === 'n') appendRef.current('-');
      else if (k === ' ') {
        e.preventDefault();
        appendRef.current(' / ');
      } else if (k === 'backspace') backspaceRef.current();
        else if (k === 'enter') {
        if (!e.repeat) enterRef.current(); // ignore a held-down key
      }
    };
    doc.addEventListener('keydown', onKey);
    return () => doc.removeEventListener('keydown', onKey);
  }, [screen, abandonVisible, summaryModalVisible]);

  //game history
  const loadGameHistory = async () => {
  try {
    const data = await api('/api/sessions/my-sessions');

    const history = data.history ?? [];

    setGameHistory(
      history.map((item: any) => ({
        id: String(item.session_id),
        date: new Date(
          item.date_completed ?? item.date_played
        ).toLocaleString(),
        difficulty: item.difficulty,
        score: Number(item.score ?? 0),
        correctCount: Number(item.correct_answers ?? 0),
        totalQuestions: Number(item.total_questions ?? 0),
      }))
    );

  } catch (error) {
    console.error('Failed to load game history:', error);
  }
};

  // Leaving mid-game: mark the session as abandoned, then go back to difficulty
  const abandonSession = async () => {
    runIdRef.current += 1; // cancels any pending auto-advance
    const id = sessionId;
    setAbandonVisible(false);
    setSessionId(null);
    setQuestions([]);
    setUserInput('');
    setScreen('difficulty');
    if (id != null) {
      try {
        await api(`/api/sessions/${id}/abandon`, { method: 'POST' });
      } catch {
        /* ignore: the player has already left the game */
      }
    }
  };

  // ==========================================================================
  // RENDER SCREEN 1: PILOT LOGIN
  // ==========================================================================
  const renderLoginScreen = () => (
  <View style={styles.loginScreen}>
    {/* Full-screen animated airport background */}
    <View style={StyleSheet.absoluteFill} pointerEvents="none">
      <AnimatedTowerArt />
    </View>

    {/* Dark tint so the login panel and text remain readable */}
    <View style={styles.loginBackdropTint} pointerEvents="none" />

    <ScrollView
      contentContainerStyle={styles.loginScrollContent}
      keyboardShouldPersistTaps="handled"
      showsVerticalScrollIndicator={false}
    >
      {/* Glass-style login panel */}
      <View style={styles.loginGlassPanel}>
        <View style={styles.loginBrand}>
          <Text style={styles.loginBrandIcon}>✈</Text>
          <Text style={styles.brandTitleTeal}>MORSE FLIGHT</Text>
          <Text style={styles.loginMorseSubtitle}>
            -- --- .-. ... . / ..-. .-.. .. --. .... -
          </Text>
          <Text style={styles.loginSubtitle}>PILOT LOGIN</Text>
        </View>

        <View style={styles.inputGroup}>
          <Text style={styles.loginFieldLabel}>EMAIL ADDRESS</Text>
          <View style={styles.loginInputWrap}>
            <Ionicons name="mail-outline" size={19} color="#AFCBD5" />
            <TextInput
              style={styles.loginTextInput}
              placeholder="Enter your email"
              placeholderTextColor="#AFC0CA"
              autoCapitalize="none"
              keyboardType="email-address"
              value={email}
              onChangeText={setEmail}
            />
          </View>

          <Text style={styles.loginFieldLabel}>PASSWORD</Text>
          <View style={styles.loginInputWrap}>
            <Ionicons name="lock-closed-outline" size={19} color="#AFCBD5" />
            <TextInput
              style={styles.loginTextInput}
              placeholder="Enter your password"
              placeholderTextColor="#AFC0CA"
              secureTextEntry
              value={password}
              onChangeText={setPassword}
            />
          </View>
        </View>

        {authError ? (
          <Text style={styles.errorText}>{authError}</Text>
        ) : null}

        <TouchableOpacity
          style={styles.primaryTealBtn}
          onPress={handleLogin}
          activeOpacity={0.85}
          disabled={loading}
        >
          {loading ? (
            <ActivityIndicator color="#FFFFFF" />
          ) : (
            <Text style={styles.primaryTealBtnText}>LOG IN</Text>
          )}
        </TouchableOpacity>

        <TouchableOpacity
          style={styles.loginCreateAccount}
          onPress={() => {
            setAuthError('');
            setRegisterModalVisible(true);
          }}
          activeOpacity={0.8}
        >
          <Text style={styles.loginCreateText}>
            New pilot? <Text style={styles.loginCreateHighlight}>Create an account</Text>
          </Text>
        </TouchableOpacity>

        <View style={styles.loginDivider} />

        <Text style={styles.loginFooter}>
          TRANSMIT IN MORSE. GUIDE THE SKIES.
        </Text>
      </View>
    </ScrollView>

    {/* Registration modal remains functional */}
    <Modal
      visible={registerModalVisible}
      transparent
      animationType="fade"
      onRequestClose={() => setRegisterModalVisible(false)}
    >
      <View style={styles.modalOverlay}>
        <View style={styles.modalCard}>
          <Text style={styles.modalTitle}>Create Pilot Account</Text>

          <TextInput
            style={styles.pillInput}
            placeholder="Name"
            placeholderTextColor={COLORS.mutedText}
            value={regName}
            onChangeText={setRegName}
          />

          <TextInput
            style={styles.pillInput}
            placeholder="Email"
            placeholderTextColor={COLORS.mutedText}
            autoCapitalize="none"
            keyboardType="email-address"
            value={regEmail}
            onChangeText={setRegEmail}
          />

          <TextInput
            style={styles.pillInput}
            placeholder="Password"
            placeholderTextColor={COLORS.mutedText}
            secureTextEntry
            value={regPassword}
            onChangeText={setRegPassword}
          />

          {authError ? <Text style={styles.errorText}>{authError}</Text> : null}

          <TouchableOpacity
            style={styles.primaryTealBtn}
            onPress={handleCreateAccount}
            disabled={loading}
          >
            {loading ? (
              <ActivityIndicator color="#FFFFFF" />
            ) : (
              <Text style={styles.primaryTealBtnText}>
                REGISTER & ENTER TOWER
              </Text>
            )}
          </TouchableOpacity>

          <TouchableOpacity
            style={[styles.outlineBtn, { marginTop: 10 }]}
            onPress={() => setRegisterModalVisible(false)}
          >
            <Text style={styles.outlineBtnText}>Cancel</Text>
          </TouchableOpacity>
        </View>
      </View>
    </Modal>
  </View>
);

  // ==========================================================================
  // RENDER SCREEN 2: HOME / MAIN MENU (Inside ATC Tower Backdrop)
  // ==========================================================================
const renderWingsButton = () => (
  <TouchableOpacity
    onPress={async () => {
      await loadGameHistory();
      setHistoryModalVisible(true);
    }}
    style={styles.topBarBtn}
    accessibilityLabel="Game history"
  >
    <View style={styles.pilotWings}>
      <View style={styles.wingLeft} />
      <View style={styles.wingsCenter}>
        <Text style={styles.wingsPlane}>✈</Text>
      </View>
      <View style={styles.wingRight} />
    </View>
  </TouchableOpacity>
);

const renderHistoryModal = () => (
  <Modal visible={historyModalVisible} transparent animationType="slide">
    <View style={styles.modalOverlay}>
      <View style={styles.modalCard}>
        <Text style={styles.modalTitle}>Flight & Game History</Text>
        <ScrollView style={{ maxHeight: 260, width: '100%' }}>
          {gameHistory.map((item) => (
            <View key={item.id} style={styles.historyRow}>
              <View>
                <Text style={styles.historyDiff}>{item.difficulty} Mode</Text>
                <Text style={styles.historyDate}>{item.date}</Text>
              </View>
              <View style={{ alignItems: 'flex-end' }}>
                <Text style={styles.historyScore}>{item.score} pts</Text>
                <Text style={styles.historyDate}>
                  {item.correctCount}/{item.totalQuestions} cleared
                </Text>
              </View>
            </View>
          ))}
        </ScrollView>
        <TouchableOpacity
          style={[styles.primaryTealBtn, { marginTop: 14 }]}
          onPress={() => setHistoryModalVisible(false)}
        >
          <Text style={styles.primaryTealBtnText}>Close</Text>
        </TouchableOpacity>
      </View>
    </View>
  </Modal>
);

  const renderHomeScreen = () => (
  <View style={styles.homeContainer}>
    <ControlTowerInteriorBackdrop />

    {/* Top Bar */}
    <View style={styles.topBar}>
      <Text style={styles.pilotBadge}>Tower Officer: {pilotName}</Text>

      <TouchableOpacity
        onPress={async () => {
          setHistoryModalVisible(true);
          loadGameHistory();
        }}
        style={styles.topBarBtn}
        accessibilityLabel="Game history"
      >
        <View style={styles.pilotWings}>
          <View style={styles.wingLeft} />
          <View style={styles.wingsCenter}>
            <Text style={styles.wingsPlane}>✈</Text>
          </View>
          <View style={styles.wingRight} />
        </View>
      </TouchableOpacity>
    </View>

    <View style={styles.homeCenterContent} pointerEvents="box-none">
        <Text style={styles.morseTitleBanner}>-- --- .-. ... . / ..-. .-.. .. --. .... -</Text>
        <Text style={styles.homeMainTitle}>MORSE FLIGHT</Text>
        <Text style={styles.homeTagline}>Transmit in Morse. Guide the skies.</Text>

        <TouchableOpacity
          style={styles.goldActionBtn}
          onPress={() => setScreen('difficulty')}
          activeOpacity={0.85}
        >
          <Text style={styles.goldActionBtnText}>START</Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={styles.goldActionBtn}
          onPress={handleLogout}
          activeOpacity={0.85}
        >
          <Text style={styles.goldActionBtnText}>EXIT</Text>
        </TouchableOpacity>
      </View>
      {renderHistoryModal()}
    </View>
  );

  // ==========================================================================
  // RENDER SCREEN 3: CHOOSE DIFFICULTY
  // ==========================================================================
 const renderDifficultyScreen = () => (
  <View style={styles.lvlScreen}>
    <Image
      source={require('./assets/towerportrait.png')}
      style={styles.lvlBg}
      resizeMode="cover"
    />
    {/* tint over the image: lower the last number for less tint */}
    <View style={styles.lvlVeil} pointerEvents="none" />

    <View style={styles.topBar}>
      <TouchableOpacity
        onPress={() => setScreen('home')}
        style={[styles.topBarBtn,
            { flexDirection: 'row', alignItems: 'center', gap: 8 },
          ]}
        >
       <Text style={[
        styles.homeTopText,
          { fontSize: 28, transform: [{ scaleX: -1 }] }
        ]}>
          ✈ 
      </Text>
      </TouchableOpacity>

  <Text style={styles.pilotBadge}>Tower Officer: {pilotName}</Text>

  {renderWingsButton()}
</View>

    <ScrollView contentContainerStyle={styles.lvlContent}>
      <View style={styles.lvlColumn}>
        <Text style={styles.lvlWelcome}>Welcome, {pilotName}</Text>
        <Text style={styles.lvlIntro}>
          Guide each plane by transmitting the correct Morse signal.{'\n'}
          Send letters in exact order. 5 planes per flight.
        </Text>

        <View style={styles.lvlPanel}>
          <KeyHint k="V" label="DOT  ·" />
          <KeyHint k="N" label="DASH  —" />
        </View>

        <Text style={styles.lvlSectionLabel}>SELECT DIFFICULTY</Text>

        {error ? <Text style={styles.errorText}>{error}</Text> : null}

        {DIFFICULTIES.map((diff) => {
          const meta = LEVEL_META[diff.key];
          return (
            <TouchableOpacity
              key={diff.key}
              style={[styles.lvlCard, { borderColor: meta.color + '80' }]}
              onPress={() => startGameWithDifficulty(diff)}
              activeOpacity={0.85}
              disabled={loading}
            >
              <View style={[styles.lvlIconCircle, { backgroundColor: meta.color + '2E' }]}>
                <MaterialIcons name={meta.icon} size={28} color={meta.color} />
              </View>

              <View style={{ flex: 1 }}>
                <Text style={[styles.lvlCardTitle, { color: meta.color }]}>
                  {diff.label.toUpperCase()}
                </Text>
                <Text style={styles.lvlCardSub}>
                  {meta.role} · transmit {diff.lettersCount} letters per plane
                </Text>
              </View>

              {loading ? (
                <ActivityIndicator color="#FFFFFF" />
              ) : (
                <Ionicons name="chevron-forward" size={22} color="#FFFFFF" />
              )}
            </TouchableOpacity>
          );
        })}

        <TouchableOpacity style={styles.lvlRefBtn} onPress={() => setMorseRefVisible(true)}>
          <Ionicons name="book-outline" size={18} color="#FFB300" />
          <Text style={styles.lvlRefBtnText}>Morse code reference</Text>
        </TouchableOpacity>
      </View>
    </ScrollView>

    {/* Morse reference */}
    <Modal
      visible={morseRefVisible}
      transparent
      animationType="slide"
      onRequestClose={() => setMorseRefVisible(false)}
    >
      <View style={styles.modalOverlay}>
        <View style={styles.modalCard}>
          <Text style={styles.modalTitle}>Morse Code Reference</Text>
          <ScrollView
            style={{ maxHeight: 360, width: '100%' }}
            contentContainerStyle={styles.lvlMorseGrid}
          >
            {Object.entries(MORSE_MAP).map(([letter, code]) => (
              <View key={letter} style={styles.lvlMorseCell}>
                <Text style={styles.lvlMorseLetter}>{letter}</Text>
                <Text style={styles.lvlMorseCode}>{showMorse(code)}</Text>
              </View>
            ))}
          </ScrollView>
          <TouchableOpacity
            style={[styles.primaryTealBtn, { marginTop: 14 }]}
            onPress={() => setMorseRefVisible(false)}
          >
            <Text style={styles.primaryTealBtnText}>Close</Text>
          </TouchableOpacity>
        </View>
      </View>
    </Modal>
    {renderHistoryModal()}
  </View>
);

// ==========================================================================
// RENDER SCREEN 4: GAMEPLAY
// ==========================================================================
const renderGameScreen = () => {
  const currentQ = questions[currentIndex];
  if (!currentQ) return null;

  const isLanding = currentQ.status === 'LANDING';
  const isNight = nightFlags[currentIndex] ?? false;
  const segments = userInput.split('/').map((part) => part.trim());
  const activeLetter = Math.min(
    segments.length - 1,
    currentQ.letters.length - 1
  );
  const locked = hasSubmittedCurrent || loading;
  const canNextLetter =
    !locked &&
    !!segments[activeLetter] &&
    segments.length < currentQ.letters.length;

  const timePct = Math.max(
    0,
    Math.min(1, timeLeft / selectedDifficulty.timeLimit)
  );
  const timeColor = timeLeft <= 5 ? GAME.red : GAME.blue;

  return (
    <View style={styles.gScreen}>

      {/* TOP BAR */}
      <View style={styles.topBar}>
        <TouchableOpacity
          onPress={() => setAbandonVisible(true)}
          style={styles.topBarBtn}
        >
        <Text style={[
          styles.homeTopText,
          { fontSize: 28, transform: [{ scaleX: -1 }] }
        ]}>
         ✈
        </Text>
        </TouchableOpacity>

        <Text style={styles.gDifficultyTag}>
          {selectedDifficulty.label} · {currentIndex + 1}/{totalQuestions}
        </Text>
      </View>

      {/* MAIN GAME CONTENT */}
      <View
        style={{
          flex: 1,
          alignItems: 'center',
          paddingHorizontal: 12,
          paddingTop: 3,
          paddingBottom: 3,
        }}
      >

        <View style={styles.gColumnStack}>

          {/* 1. TIMER AND SCORE */}
          <View style={styles.gStatsRow}>
            <StatBox value={score} label="SCORE" color={GAME.gold} />
            <StatBox value={correctCount} label="CORRECT" color={GAME.green} />
            <StatBox value={wrongCount} label="WRONG" color={GAME.red} />
            <StatBox value={`${timeLeft}s`} label="TIME" color={timeColor} />
          </View>

          <View style={styles.gTimerTrack}>
            <View
              style={[
                styles.gTimerFill,
                {
                  width: `${timePct * 100}%`,
                  backgroundColor: timeColor,
                },
              ]}
            />
          </View>

          {/* LIGHTS */}
          <View style={styles.gLightsRow}>
            <IndicatorLight
              label="INCOMING"
              active={isLanding}
              color={GAME.gold}
            />
            <IndicatorLight
              label="OUTGOING"
              active={!isLanding}
              color={GAME.gold}
            />
            <IndicatorLight
              label={'LANDING\nAVAILABLE'}
              active={isLanding}
              color={GAME.green}
            />
            <IndicatorLight
              label={'TAKEOFF\nAVAILABLE'}
              active={!isLanding}
              color={GAME.green}
            />
          </View>

          {/* 2. AIRCRAFT ANIMATION */}
          <GameFlightScene
            status={currentQ.status}
            isNight={isNight}
            questionKey={`${sessionId}-${currentIndex}`}
            outcome={outcome}
            large={false}
          />

          {/* 3. QUESTION */}
          <View style={styles.gPanel}>
            <Text style={styles.gPanelTitle}>
              {isLanding ? 'REQUESTING LANDING' : 'REQUESTING TAKEOFF'}
            </Text>

            <View style={styles.gTilesRow}>
              {currentQ.letters.map((letter, i) => (
                <View
                  key={i}
                  style={[
                    styles.gTile,
                    i === activeLetter &&
                      !hasSubmittedCurrent &&
                      styles.gTileActive,
                  ]}
                >
                  <Text style={styles.gTileChar}>{letter}</Text>
                  <Text style={styles.gTileMorse}>
                    {showMorse(segments[i] || '')}
                  </Text>
                </View>
              ))}
            </View>

            {feedback ? (
              <Text
                style={[
                  styles.gFeedback,
                  {
                    color:
                      feedback.type === 'correct'
                        ? GAME.green
                        : GAME.red,
                  },
                ]}
              >
                {feedback.message}
              </Text>
            ) : null}
          </View>

          {error ? (
            <Text style={styles.errorText}>{error}</Text>
          ) : null}

          {/* 4. DOT AND DASH */}
          <View style={styles.gKeysRow}>
            <TouchableOpacity
              style={[
                styles.gKeyCard,
                locked && styles.disabledBtn,
              ]}
              onPress={() => appendMorseToken('.')}
              disabled={locked}
              activeOpacity={0.8}
            >
              <Text style={styles.gKeyTitle}>DOT  •</Text>
              {Platform.OS === 'web' ? (
                <Text style={styles.gKeyHint}>[V]</Text>
              ) : null}
            </TouchableOpacity>

            <TouchableOpacity
              style={[
                styles.gKeyCard,
                locked && styles.disabledBtn,
              ]}
              onPress={() => appendMorseToken('-')}
              disabled={locked}
              activeOpacity={0.8}
            >
              <Text style={styles.gKeyTitle}>DASH  —</Text>
              {Platform.OS === 'web' ? (
                <Text style={styles.gKeyHint}>[N]</Text>
              ) : null}
            </TouchableOpacity>
          </View>

          {/* 5. BACK AND NEXT LETTER */}
          <View style={styles.gKeysRow}>
            <TouchableOpacity
              style={[
                styles.gOutlineBtn,
                (locked || !userInput) && styles.disabledBtn,
              ]}
              onPress={handleBackspace}
              disabled={locked || !userInput}
              activeOpacity={0.8}
            >
              <Text style={styles.gOutlineText}>⌫  BACK</Text>
            </TouchableOpacity>

            <TouchableOpacity
              style={[
                styles.gOutlineBtn,
                !canNextLetter && styles.disabledBtn,
              ]}
              onPress={() => appendMorseToken(' / ')}
              disabled={!canNextLetter}
              activeOpacity={0.8}
            >
              <Text style={styles.gOutlineText}>⇥  NEXT LETTER</Text>
            </TouchableOpacity>
          </View>

          {/* 6. TRANSMIT */}
          <TouchableOpacity
            style={[
              styles.gTransmitBtn,
              (locked || !userInput.trim()) && styles.disabledBtn,
            ]}
            onPress={() => submitAnswer(false)}
            disabled={locked || !userInput.trim()}
            activeOpacity={0.85}
          >
            <Text style={styles.gTransmitText}>
              {loading ? 'SENDING...' : '📡  TRANSMIT'}
            </Text>
          </TouchableOpacity>

          {/* 7. MORSE CODE */}
          {SHOW_MORSE_HINT ? (
            <View style={styles.gPanel}>
              <View
                style={{
                  flexDirection: 'row',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                }}
              >
                <Text style={styles.gRefTitle}>MORSE CODE</Text>

                <TouchableOpacity
                  onPress={() =>
                    setShowMorseHints((prev) => !prev)
                  }
                  activeOpacity={0.7}
                >
                  <Ionicons
                    name={
                      showMorseHints
                        ? 'chevron-up'
                        : 'chevron-down'
                    }
                    size={22}
                    color="#FFFFFF"
                  />
                </TouchableOpacity>
              </View>

              {showMorseHints && (
                <View style={styles.gRefRow}>
                  {currentQ.letters.map((letter, i) => (
                    <View key={i} style={styles.gRefChip}>
                      <Text style={styles.gRefLetter}>
                        {letter}
                      </Text>
                      <Text style={styles.gRefCode}>
                        {showMorse(MORSE_MAP[letter] || '')}
                      </Text>
                    </View>
                  ))}
                </View>
              )}
            </View>
          ) : null}

        </View>
      </View>

      {/* ABANDON CONFIRMATION MODAL */}
      <Modal
        visible={abandonVisible}
        transparent
        animationType="fade"
        onRequestClose={() => setAbandonVisible(false)}
      >
        <View style={styles.abandonOverlay}>
          <View style={styles.abandonCard}>
            <Text style={styles.abandonTitle}>ABANDON SHIFT?</Text>

            <Text style={styles.abandonBody}>
              Leaving now will mark this game session as abandoned.
              Are you sure?
            </Text>

            <View style={styles.abandonActions}>
              <TouchableOpacity
                onPress={() => setAbandonVisible(false)}
              >
                <Text style={styles.abandonContinue}>
                  CONTINUE PLAYING
                </Text>
              </TouchableOpacity>

              <TouchableOpacity
                style={styles.abandonBtn}
                onPress={abandonSession}
              >
                <Text style={styles.abandonBtnText}>ABANDON</Text>
              </TouchableOpacity>
            </View>
          </View>
        </View>
      </Modal>

      {/* SHIFT COMPLETE MODAL */}
      <Modal
        visible={summaryModalVisible}
        transparent
        animationType="fade"
      >
        <View style={styles.modalOverlay}>
          <View style={styles.modalCard}>
            <Text style={styles.modalTitle}>Shift Complete!</Text>

            <Text style={styles.summaryStat}>
              Difficulty: {selectedDifficulty.label}
            </Text>

            <Text style={styles.summaryStat}>
              Transmissions Cleared:{' '}
              {finalResults?.correct_answers ?? correctCount} /{' '}
              {finalResults?.total_questions ?? totalQuestions}
            </Text>

            <Text style={styles.summaryScoreHighlight}>
              {finalResults?.score ?? score} PTS
            </Text>

            <TouchableOpacity
              style={styles.primaryTealBtn}
              onPress={() => {
                setSummaryModalVisible(false);
                setScreen('difficulty');
              }}
              disabled={loading}
            >
              <Text style={styles.primaryTealBtnText}>
                Play Again
              </Text>
            </TouchableOpacity>

            <TouchableOpacity
              style={[styles.outlineBtn, { marginTop: 10 }]}
              onPress={() => {
                setSummaryModalVisible(false);
                setScreen('home');
              }}
            >
              <Text style={styles.outlineBtnText}>
                Back to Tower Home
              </Text>
            </TouchableOpacity>
          </View>
        </View>
      </Modal>

    </View>
  );
};

  return (
    <View style={styles.rootContainer}>
      <StatusBar barStyle="light-content" />
      {screen === 'login' && renderLoginScreen()}
      {screen === 'home' && renderHomeScreen()}
      {screen === 'difficulty' && renderDifficultyScreen()}
      {screen === 'game' && renderGameScreen()}
    </View>
  );
}


// ============================================================================
// 6. STYLES
// ============================================================================

const styles = StyleSheet.create({
  rootContainer: {
    flex: 1,
    width: '100%',
    backgroundColor: COLORS.navyDark,
  },

    // --- SCREEN 1: MOBILE LOGIN ---
  loginScreen: {
    flex: 1,
    backgroundColor: '#102533',
    overflow: 'hidden',
  },
  loginBackdropTint: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
    backgroundColor: 'rgba(5, 17, 29, 0.38)',
  },
  loginScrollContent: {
    flexGrow: 1,
    justifyContent: 'center',
    alignItems: 'center',
    paddingHorizontal: 22,
    paddingVertical: 35,
  },
  loginGlassPanel: {
    width: '100%',
    maxWidth: 420,
    backgroundColor: 'rgba(12, 31, 46, 0.84)',
    borderWidth: 1,
    borderColor: 'rgba(120, 205, 210, 0.55)',
    borderRadius: 25,
    paddingHorizontal: 23,
    paddingVertical: 28,
    alignItems: 'center',
    shadowColor: '#000000',
    shadowOffset: { width: 0, height: 10 },
    shadowOpacity: 0.35,
    shadowRadius: 18,
    elevation: 12,
  },
  loginBrand: {
    alignItems: 'center',
    marginBottom: 27,
  },
  loginBrandIcon: {
    fontSize: 38,
    color: '#65D4D0',
    marginBottom: 3,
  },
  driftingPlane: {
  position: 'absolute',
  top: '48%',
  left: 0,
  fontSize: 46,
  color: '#65D4D0',
  zIndex: 10,
  opacity: 0.9,
  textShadowColor: 'rgba(101, 212, 208, 0.5)',
  textShadowOffset: { width: 0, height: 2 },
  textShadowRadius: 6,
},
  brandTitleTeal: {
    fontSize: 29,
    fontWeight: '900',
    color: '#65D4D0',
    letterSpacing: 2,
    textAlign: 'center',
  },
  loginMorseSubtitle: {
    color: '#A9D8DC',
    fontSize: 9,
    letterSpacing: 2,
    marginTop: 7,
  },
  loginSubtitle: {
    fontSize: 14,
    fontWeight: '800',
    color: '#FFFFFF',
    letterSpacing: 3,
    marginTop: 17,
  },
  inputGroup: {
    width: '100%',
    gap: 10,
    marginBottom: 18,
  },
  loginFieldLabel: {
    color: '#C3D9E0',
    fontSize: 10,
    fontWeight: '800',
    letterSpacing: 1.5,
    marginTop: 5,
  },
  loginInputWrap: {
    minHeight: 53,
    width: '100%',
    flexDirection: 'row',
    alignItems: 'center',
    gap: 11,
    backgroundColor: 'rgba(255,255,255,0.10)',
    borderWidth: 1,
    borderColor: 'rgba(190,225,230,0.24)',
    borderRadius: 13,
    paddingHorizontal: 15,
  },
  loginTextInput: {
    flex: 1,
    color: '#FFFFFF',
    fontSize: 15,
    paddingVertical: 12,
  },
  loginCreateAccount: {
    paddingVertical: 17,
  },
  loginCreateText: {
    color: '#D2E1E6',
    fontSize: 13,
  },
  loginCreateHighlight: {
    color: '#65D4D0',
    fontWeight: '800',
  },
  loginDivider: {
    height: 1,
    width: '75%',
    backgroundColor: 'rgba(255,255,255,0.17)',
    marginBottom: 13,
  },
  loginFooter: {
    color: '#9DBAC5',
    fontSize: 9,
    fontWeight: '700',
    letterSpacing: 1.3,
    textAlign: 'center',
  },
  errorText: {
    color: COLORS.gold,
    fontSize: 13,
    marginBottom: 10,
    textAlign: 'center',
  },
  pillInput: {
  width: '100%',
  minHeight: 52,
  backgroundColor: 'rgba(255,255,255,0.10)',
  borderWidth: 1,
  borderColor: 'rgba(190,225,230,0.3)',
  borderRadius: 14,
  paddingHorizontal: 16,
  paddingVertical: 12,
  color: '#FFFFFF',
  fontSize: 15,
  marginBottom: 12,
},
  primaryTealBtn: {
    width: '100%',
    maxWidth: 340,
    backgroundColor: COLORS.teal,
    borderRadius: 24,
    paddingVertical: 14,
    alignItems: 'center',
    marginTop: 4,
  },
  primaryTealBtnText: {
    color: COLORS.white,
    fontSize: 16,
    fontWeight: '700',
  },
  outlineBtn: {
    width: '100%',
    maxWidth: 340,
    borderWidth: 1.5,
    borderColor: COLORS.mutedText,
    borderRadius: 24,
    paddingVertical: 13,
    alignItems: 'center',
    marginTop: 12,
  },
  outlineBtnText: {
    color: COLORS.white,
    fontSize: 15,
    fontWeight: '700',
  },
  flightTrailText: {
    color: COLORS.teal,
    fontSize: 16,
    fontWeight: '700',
    marginTop: 26,
    letterSpacing: 3,
  },

  // --- TOWER ARTWORK ---
    // --- TOWER ARTWORK ---
  towerScene: {
    flex: 1,
    backgroundColor: COLORS.skyBlue,
    justifyContent: 'flex-end',
    position: 'relative',
    overflow: 'hidden',
  },
  towerSceneCompact: {
    height: SCENE_COMPACT_HEIGHT,
  },
  cloud: {
    position: 'absolute',
    backgroundColor: 'rgba(255,255,255,0.75)',
    borderRadius: 20,
  },
  flyingPlaneWrap: {
    position: 'absolute',
    bottom: PLANE_BOTTOM,
    left: 0,
    flexDirection: 'row',
    alignItems: 'center',
    zIndex: 5,
  },
  flyingPlaneGlyph: {
    fontSize: PLANE_GLYPH,
    lineHeight: PLANE_GLYPH + 10,
    color: COLORS.white,
  },
  contrail: {
    width: 120,
    height: 6,
    backgroundColor: 'rgba(255,255,255,0.7)',
    borderRadius: 3,
    marginRight: -10,
  },
    farPlaneWrap: {
    position: 'absolute',
    bottom: FAR_PLANE_BOTTOM,
    left: 0,
    flexDirection: 'row',
    alignItems: 'center',
    opacity: 0.7,
    zIndex: 4,
  },
  farPlaneGlyph: {
    fontSize: FAR_PLANE_GLYPH,
    lineHeight: FAR_PLANE_GLYPH + 6,
    color: '#EAF6FF',
  },
  farContrail: {
    width: 56,
    height: 3,
    backgroundColor: 'rgba(255,255,255,0.5)',
    borderRadius: 2,
    marginRight: -6,
  },
  towerStructure: {
    position: 'absolute',
    right: '9%',
    bottom: GROUND_H,
    alignItems: 'center',
    zIndex: 3,
  },
  towerAntenna: {
    width: 4,
    height: TOWER_PARTS.antenna,
    backgroundColor: '#253746',
  },
  towerCabRoof: {
    width: 104,
    height: TOWER_PARTS.roof,
    backgroundColor: '#1E2D3B',
    borderTopLeftRadius: 10,
    borderTopRightRadius: 10,
  },
  towerCabWindows: {
    width: 94,
    height: TOWER_PARTS.cab,
    backgroundColor: '#3A7CA5',
    flexDirection: 'row',
    justifyContent: 'space-around',
    alignItems: 'center',
    paddingHorizontal: 5,
  },
  cabPane: {
    width: 22,
    height: 26,
    backgroundColor: '#BCE6FF',
    borderRadius: 2,
  },
  towerShaft: {
    width: 46,
    height: TOWER_PARTS.shaft,
    backgroundColor: '#DCE6ED',
    alignItems: 'center',
  },
  towerStripe: {
    width: '100%',
    height: 20,
    backgroundColor: COLORS.teal,
    marginTop: 50,
  },
  terminalBuilding: {
    width: '58%',
    height: 110,
    backgroundColor: '#CBD8E0',
    marginLeft: 14,
    borderTopLeftRadius: 8,
    borderTopRightRadius: 8,
    justifyContent: 'center',
    paddingHorizontal: 16,
    gap: 10,
  },
  terminalWindowRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
  },
  terminalWindow: {
    width: '15%',
    height: 24,
    backgroundColor: '#2C495E',
    borderRadius: 3,
  },
  terminalDoor: {
    position: 'absolute',
    bottom: 0,
    alignSelf: 'center',
    width: 44,
    height: 26,
    backgroundColor: '#1E2D3B',
    borderTopLeftRadius: 6,
    borderTopRightRadius: 6,
  },
  runwayGround: {
    height: GROUND_H,
    backgroundColor: '#3B4248',
    justifyContent: 'center',
    paddingHorizontal: 20,
  },
  runwayDashRow: {
    flexDirection: 'row',
    justifyContent: 'space-around',
  },
  runwayDash: {
    width: 36,
    height: 4,
    backgroundColor: COLORS.gold,
    borderRadius: 2,
  },

  // --- SCREEN 2: HOME / ATC TOWER INTERIOR ---
  homeContainer: {
    flex: 1,
    width: '100%',
    backgroundColor: '#6DB9EE',
    position: 'relative',
    overflow: 'hidden',
  },
  homeCenterContent: {
    position: 'absolute',
    top: -55,
    left: 0,
    right: 0,
    bottom: 0,
    justifyContent: 'center',
    alignItems: 'center',
    width: '100%',
    paddingHorizontal: 24,
    zIndex: 1,
  },

  interiorBackdrop: {
    justifyContent: 'space-between',
  },
  windowArea: {
    height: '60%',
    overflow: 'hidden',
    backgroundColor: '#6DB9EE',
  },
  skyUpper: {
    position: 'absolute',
    top: 0,
    right: 0,
    bottom: 0,
    left: 0,
    backgroundColor: '#5FB1EC',
  },
  skyHaze: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: '30%',
    height: '34%',
    backgroundColor: '#BFE5F8',
    opacity: 0.85,
  },
  sunGlow: {
    position: 'absolute',
    top: '10%',
    right: '16%',
    width: 90,
    height: 90,
    borderRadius: 45,
    backgroundColor: 'rgba(255, 244, 190, 0.45)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  sunCore: {
    width: 44,
    height: 44,
    borderRadius: 22,
    backgroundColor: '#FFF3B0',
  },
  skyCloud: {
    position: 'absolute',
    backgroundColor: 'rgba(255,255,255,0.88)',
    borderRadius: 18,
  },
  distantPlane: {
    position: 'absolute',
    top: '22%',
    left: 0,
  },
  distantPlaneGlyph: {
    fontSize: 36,
    color: '#FFFFFF',
  },
  grass: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
    backgroundColor: '#86B66F',
  },
  apron: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
    backgroundColor: '#9AA5AC',
  },
  skyline: {
    position: 'absolute',
    left: 0,
    right: 0,
    flexDirection: 'row',
    alignItems: 'flex-end',
    paddingHorizontal: '6%',
    gap: 6,
  },
  farBuilding: {
    backgroundColor: '#C6D4DC',
    borderTopLeftRadius: 3,
    borderTopRightRadius: 3,
  },
  farTowerShaft: {
    width: 7,
    height: 42,
    backgroundColor: '#D9E3E9',
  },
  farTowerCab: {
    position: 'absolute',
    right: '6%',
    bottom: 38,
    width: 22,
    height: 10,
    backgroundColor: '#3A7CA5',
    borderRadius: 2,
  },
  runway: {
    position: 'absolute',
    bottom: 0,
    height: 0,
    borderBottomColor: '#4A5258',
    borderLeftColor: 'transparent',
    borderRightColor: 'transparent',
  },
  runwayCenterDash: {
    position: 'absolute',
    backgroundColor: '#F4F1DD',
    borderRadius: 1,
  },
  glassGlare: {
    position: 'absolute',
    top: 0,
    bottom: 0,
    left: '44%',
    width: 46,
    backgroundColor: 'rgba(255,255,255,0.10)',
    transform: [{ skewX: '-18deg' }],
  },
  frameHeader: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: 22,
    backgroundColor: '#1F3441',
  },
  framePostLeft: {
    position: 'absolute',
    top: 0,
    bottom: 0,
    left: '-4%',
    width: '13%',
    backgroundColor: '#243B49',
    transform: [{ skewX: '-5deg' }],
  },
  framePostRight: {
    position: 'absolute',
    top: 0,
    bottom: 0,
    right: '-4%',
    width: '13%',
    backgroundColor: '#243B49',
    transform: [{ skewX: '5deg' }],
  },
  frameMullion: {
    position: 'absolute',
    top: 0,
    bottom: 0,
    width: 6,
    backgroundColor: 'rgba(31, 52, 65, 0.9)',
  },
  frameSill: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
    height: 14,
    backgroundColor: '#2A4352',
    borderTopWidth: 3,
    borderTopColor: '#4B7391',
  },
  controlDesk: {
    height: '40%',
    backgroundColor: '#34536A',
    borderTopWidth: 4,
    borderTopColor: '#5A86A6',
    paddingHorizontal: 16,
    paddingTop: 16,
    flexDirection: 'row',
    justifyContent: 'space-around',
    alignItems: 'flex-start',
  },
  consolePanel: {
    width: '30%',
    backgroundColor: '#213747',
    borderRadius: 10,
    padding: 10,
    gap: 8,
  },
  keyGrid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 6,
  },
  consoleKey: {
    width: '22%',
    aspectRatio: 1,
    backgroundColor: COLORS.tealLight,
    borderRadius: 4,
    opacity: 0.9,
  },
  monitorBlock: {
    width: '34%',
    gap: 8,
  },
  monitorScreen: {
    backgroundColor: '#0D212E',
    borderWidth: 2,
    borderColor: '#5A86A6',
    borderRadius: 8,
    padding: 10,
    gap: 7,
  },
  monitorLine: {
    height: 6,
    backgroundColor: COLORS.teal,
    borderRadius: 3,
  },
  keyboardStrip: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 4,
    backgroundColor: '#213747',
    borderRadius: 8,
    padding: 6,
  },
  keyboardKey: {
    width: '28%',
    height: 10,
    backgroundColor: '#4A6A80',
    borderRadius: 3,
  },
  radarScreen: {
    width: 104,
    height: 104,
    borderRadius: 14,
    backgroundColor: '#0D212E',
    borderWidth: 2,
    borderColor: COLORS.teal,
    alignItems: 'center',
    justifyContent: 'center',
    padding: 6,
  },
  radarRingOuter: {
    width: 68,
    height: 68,
    borderRadius: 34,
    borderWidth: 1.5,
    borderColor: 'rgba(29,165,158,0.7)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  radarRingInner: {
    width: 34,
    height: 34,
    borderRadius: 17,
    borderWidth: 1,
    borderColor: 'rgba(29,165,158,0.55)',
  },
  radarSweepWrap: {
    position: 'absolute',
    width: 68,
    height: 68,
    alignItems: 'center',
  },
  radarSweepLine: {
    width: 2,
    height: 34,
    backgroundColor: COLORS.tealLight,
  },
  radarBlip: {
    position: 'absolute',
    top: 14,
    right: 16,
    width: 7,
    height: 7,
    borderRadius: 4,
    backgroundColor: COLORS.gold,
  },
  radarLabel: {
    color: COLORS.teal,
    fontSize: 9,
    fontWeight: '700',
    marginTop: 6,
  },
  switchRow: {
    flexDirection: 'row',
    gap: 10,
  },
  statusLed: {
    width: 12,
    height: 12,
    borderRadius: 6,
  },
  topBar: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingHorizontal: 20,
    paddingTop: Platform.OS === 'android' ? 32 : 24,
    paddingBottom: 8,
    zIndex: 10,
    elevation: 10,
  },
  topBarBtn: {
    paddingVertical: 6,
    paddingHorizontal: 8,
  },
  homeTopText: {
    fontSize: 16,
    fontWeight: '700',
    color: COLORS.white,
  },
  pilotBadge: {
    fontSize: 13,
    fontWeight: '700',
    color: COLORS.navyPanel,
    backgroundColor: 'rgba(255,255,255,0.75)',
    paddingHorizontal: 10,
    paddingVertical: 4,
    borderRadius: 12,
  },
  pilotWings: {
    flexDirection: 'row',
    alignItems: 'center',
  },
  wingsCenter: {
    width: 32,
    height: 32,
    borderRadius: 16,
    backgroundColor: COLORS.gold,
    borderWidth: 2,
    borderColor: COLORS.navyDark,
    alignItems: 'center',
    justifyContent: 'center',
    zIndex: 2,
  },
  wingsPlane: {
    fontSize: 16,
    color: COLORS.navyDark,
  },
  wingLeft: {
    width: 20,
    height: 10,
    marginRight: -4,
    backgroundColor: COLORS.goldDark,
    borderTopLeftRadius: 12,
    borderBottomLeftRadius: 3,
    borderTopRightRadius: 2,
    transform: [{ rotate: '-8deg' }],
  },
  wingRight: {
    width: 20,
    height: 10,
    marginLeft: -4,
    backgroundColor: COLORS.goldDark,
    borderTopRightRadius: 12,
    borderBottomRightRadius: 3,
    borderTopLeftRadius: 2,
    transform: [{ rotate: '8deg' }],
  },

  morseTitleBanner: {
    fontSize: 15,
    fontWeight: '800',
    color: COLORS.navyDark,
    letterSpacing: 1.5,
    marginBottom: 4,
    textAlign: 'center',
  },
  homeMainTitle: {
    fontSize: 38,
    fontWeight: '900',
    color: '#0A161F',
    letterSpacing: 1.5,
    textAlign: 'center',
  },
  homeTagline: {
    fontSize: 16,
    fontWeight: '700',
    color: '#102533',
    marginTop: 4,
    marginBottom: 34,
    textAlign: 'center',
  },
  goldActionBtn: {
    width: '100%',
    maxWidth: 340,
    backgroundColor: COLORS.gold,
    borderRadius: 14,
    paddingVertical: 18,
    alignItems: 'center',
    marginBottom: 18,
    shadowColor: '#000',
    shadowOffset: { width: 0, height: 3 },
    shadowOpacity: 0.2,
    shadowRadius: 4,
    elevation: 4,
  },
  goldActionBtnText: {
    fontSize: 26,
    fontWeight: '900',
    color: '#0B161E',
    letterSpacing: 1,
  },

  // --- SCREEN 3: CHOOSE DIFFICULTY ---
  navyScreenContainer: {
    flex: 1,
    backgroundColor: 'transparent'
  },
  whiteNavText: {
    color: COLORS.white,
    fontSize: 16,
    fontWeight: '700',
  },
  difficultyContent: {
    flexGrow: 1,
    alignItems: 'center',
    justifyContent: 'center',
    paddingHorizontal: 24,
    paddingBottom: 32,
  },
  brandTitleTealLarge: {
    fontSize: 34,
    fontWeight: '900',
    color: COLORS.teal,
    letterSpacing: 1.5,
    textAlign: 'center',
  },
  chooseDifficultySubtitle: {
    fontSize: 20,
    fontWeight: '600',
    color: COLORS.white,
    marginTop: 10,
    marginBottom: 28,
  },
  diffRow: {
    width: '100%',
    maxWidth: 680,
    flexDirection: 'column',
    gap: 18,
    marginBottom: 18,
  },
  diffRowWide: {
    flexDirection: 'row',
    justifyContent: 'space-between',
  },
  difficultyCard: {
    width: '100%',
    backgroundColor: COLORS.teal,
    borderRadius: 16,
    paddingVertical: 26,
    paddingHorizontal: 20,
    alignItems: 'center',
    justifyContent: 'center',
  },
  difficultyCardWide: {
    width: '47%',
  },
  difficultCardCenter: {
    maxWidth: 330,
  },
  difficultyCardTitle: {
    fontSize: 20,
    fontWeight: '800',
    color: COLORS.white,
    marginBottom: 6,
  },
  difficultyCardMorse: {
    fontSize: 15,
    fontWeight: '700',
    color: COLORS.white,
    letterSpacing: 1.5,
  },

  lvlScreen: { 
    flex: 1, 
    backgroundColor: '#1B3140' 
  },
  lvlBg: { 
    position: 'absolute', 
    top: 0, left: 0, 
    width: '100%', 
    height: '100%' 
  },

  lvlVeil: {
  position: 'absolute', 
  top: 0, 
  left: 0, 
  width: '100%', 
  height: '100%',
  backgroundColor: 'rgba(11,18,32,0.45)',
},

  lvlContent: { 
    flexGrow: 1,
    justifyContent: 'center',
    alignItems: 'center',
    paddingHorizontal: 24,
    paddingTop: 20,
    paddingBottom: 30, 
  },

  lvlColumn: { 
    width: '100%',
    maxWidth: 520,
    alignItems: 'center',
  },

  lvlWelcome: { 
    color: '#FFFFFF',
    fontSize: 22,
    fontWeight: '700' 
  },

  lvlIntro: { 
    color: 'rgba(255,255,255,0.7)', 
    marginTop: 4, 
    marginBottom: 16, 
    lineHeight: 20 
  },

  lvlPanel: {
    flexDirection: 'row',
    gap: 12,
    backgroundColor: '#14233B',
    borderRadius: 16,
    borderWidth: 1,
    borderColor: 'rgba(255,255,255,0.1)',
    padding: 16,
  },
  lvlKeyHint: { 
    flex: 1, 
    flexDirection: 'row', 
    alignItems: 'center', 
    gap: 6 
  },

  lvlKeyBox: {
    width: 28, height: 28, borderRadius: 6,
    backgroundColor: '#1B3050', borderWidth: 1, borderColor: '#FFB300',
    alignItems: 'center', justifyContent: 'center',
  },
  lvlKeyChar: { 
    color: '#FFB300', 
    fontWeight: '700' 
  },

  lvlKeyLabel: { 
    color: 'rgba(255,255,255,0.7)', 
    fontSize: 11, 
    flexShrink: 1 
  },

  lvlSectionLabel: { 
    color: '#4FC3F7', 
    letterSpacing: 2, 
    marginTop: 20, 
    marginBottom: 10 
  },

  lvlCard: {
    flexDirection: 'row', alignItems: 'center',
    backgroundColor: '#14233B', borderRadius: 16, borderWidth: 1,
    padding: 16, marginBottom: 12,
  },
  lvlIconCircle: {
    width: 52, height: 52, 
    borderRadius: 26,
    alignItems: 'center', 
    justifyContent: 'center', 
    marginRight: 14,
  },

  lvlCardTitle: { 
    fontSize: 18, 
    fontWeight: '700', 
    letterSpacing: 1.5 
  },
  lvlCardSub: { 
    color: 'rgba(255,255,255,0.7)', 
    fontSize: 13, 
    marginTop: 2 
  },

  lvlRefBtn: {
    height: 48, 
    borderRadius: 24, 
    borderWidth: 1, 
    borderColor: '#FFB300',
    flexDirection: 'row', 
    alignItems: 'center', 
    justifyContent: 'center',
    gap: 8, marginTop: 12,
  },
  lvlRefBtnText: { 
    color: '#FFB300' 
  },

  lvlMorseGrid: { 
    flexDirection: 'row', 
    flexWrap: 'wrap', 
    gap: 8, 
    justifyContent: 'center' },

  lvlMorseCell: {
    width: '30%', 
    backgroundColor: '#1B3050', 
    borderRadius: 12,
    borderWidth: 1, 
    borderColor: 'rgba(255,255,255,0.1)',
    paddingVertical: 8, alignItems: 'center',
  },
  lvlMorseLetter: { 
    color: '#FFFFFF', 
    fontSize: 20, 
    fontWeight: '700' 
  },

  lvlMorseCode: { 
    color: '#4FC3F7', 
    fontSize: 16, 
    letterSpacing: 3 
  },

  // --- SCREEN 4: GAMEPLAY ---
  scoreBadge: {
    color: COLORS.gold,
    fontSize: 17,
    fontWeight: '800',
  },
  gameContent: {
    flexGrow: 1,
    alignItems: 'center',
    paddingHorizontal: 22,
    paddingTop: 8,
    paddingBottom: 32,
  },
  gameDifficultyHeader: {
    fontSize: 22,
    fontWeight: '800',
    color: COLORS.white,
  },
  questionCounter: {
    fontSize: 15,
    fontWeight: '600',
    color: COLORS.mutedText,
    marginTop: 4,
    marginBottom: 14,
  },
  statusIndicatorRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    marginBottom: 14,
  },
  statusIconBox: {
    borderWidth: 2,
    borderColor: '#0A161F',
    backgroundColor: 'rgba(255,255,255,0.1)',
    borderRadius: 8,
    paddingHorizontal: 10,
    paddingVertical: 4,
  },
  statusIconEmoji: {
    fontSize: 20,
  },
  statusLabelText: {
    fontSize: 16,
    fontWeight: '700',
    color: COLORS.white,
    letterSpacing: 1,
  },
  targetLettersText: {
    fontSize: 38,
    fontWeight: '900',
    color: COLORS.white,
    letterSpacing: 8,
    marginBottom: 18,
  },
  answerBox: {
    width: '100%',
    maxWidth: 420,
    minHeight: 52,
    backgroundColor: COLORS.slateInput,
    borderRadius: 12,
    justifyContent: 'center',
    paddingHorizontal: 18,
    marginBottom: 14,
  },
  answerBoxText: {
    fontSize: 20,
    fontWeight: '800',
    color: COLORS.white,
    letterSpacing: 2,
  },
  answerPlaceholder: {
    fontSize: 17,
    fontWeight: '700',
    color: COLORS.white,
    opacity: 0.9,
    letterSpacing: 0,
  },
  feedbackBanner: {
    width: '100%',
    maxWidth: 420,
    borderRadius: 10,
    paddingVertical: 10,
    paddingHorizontal: 14,
    marginBottom: 14,
    alignItems: 'center',
  },
  feedbackBannerText: {
    color: COLORS.white,
    fontSize: 15,
    fontWeight: '800',
  },
  morsePadRow: {
    width: '100%',
    maxWidth: 480,
    flexDirection: 'row',
    justifyContent: 'space-between',
    gap: 14,
    marginBottom: 14,
  },
  morseKeyBtn: {
    flex: 1,
    backgroundColor: COLORS.teal,
    borderRadius: 14,
    paddingVertical: 16,
    alignItems: 'center',
  },
  morseKeyText: {
    fontSize: 19,
    fontWeight: '800',
    color: '#0A161F',
  },
  spaceKeyBtn: {
    width: '65%',
    maxWidth: 260,
    backgroundColor: COLORS.teal,
    borderRadius: 14,
    paddingVertical: 15,
    alignItems: 'center',
    marginBottom: 14,
  },
  clearKeyBtn: {
    width: '100%',
    maxWidth: 420,
    backgroundColor: COLORS.slateInput,
    borderRadius: 14,
    paddingVertical: 14,
    alignItems: 'center',
    marginBottom: 14,
  },
  clearKeyText: {
    fontSize: 18,
    fontWeight: '800',
    color: COLORS.white,
    letterSpacing: 1,
  },
  nextKeyBtn: {
    width: '100%',
    maxWidth: 420,
    backgroundColor: COLORS.tealLight,
    borderRadius: 14,
    paddingVertical: 15,
    alignItems: 'center',
  },
  nextKeyText: {
    fontSize: 18,
    fontWeight: '800',
    color: COLORS.white,
    letterSpacing: 1,
  },
  disabledBtn: {
    opacity: 0.5,
  },

    // --- GAMEPLAY (matches reference screenshots) ---
  gScreen: { flex: 1, width: '100%', backgroundColor: GAME.bg },
  gDifficultyTag: { color: GAME.muted, fontSize: 13, fontWeight: '700', letterSpacing: 1 },
  gContent: { flexGrow: 1, alignItems: 'center', paddingHorizontal: 12,  paddingTop: 4, paddingBottom: 6},
  gColumn: { width: '100%', maxWidth: 520 },
  gColumnWide:{width: '100%', maxWidth: 1100, flex: 1, flexDirection: 'row', gap: 24, alignItems: 'stretch'},
  gColLeft: { flex: 1.1 },
  gColRight: { flex: 1 },
  gPlaneGlyphLarge: { fontSize: 130, lineHeight: 95 },
  gStatsRow: { flexDirection: 'row', justifyContent: 'space-between', marginTop: 2, marginBottom: 5 },
  gStatBox: { flex: 1, alignItems: 'center' },
  gStatValue: { fontSize: 19, fontWeight: '800' },
  gStatLabel: { color: GAME.muted, fontSize: 10, letterSpacing: 1, marginTop: 1 },
  gTimerTrack: {
    height: 5,
    borderRadius: 3,
    backgroundColor: '#1B2538',
    overflow: 'hidden',
    marginBottom: 7,
  },
  gTimerFill: { height: '100%', borderRadius: 3 },
  gLightsRow: { flexDirection: 'row', justifyContent: 'space-between', marginBottom: 7 },
  gLightItem: { flex: 1, alignItems: 'center' },
  gLightDot: { width: 20, height: 20, borderRadius: 10, backgroundColor: '#222B3C' },
  gLightLabel: {
    color: GAME.muted,
    fontSize: 8,
    letterSpacing: 0.5,
    marginTop: 3,
    textAlign: 'center',
  },
  
  gScene: { 
    height: 120, 
    borderRadius: 14, 
    overflow: 'hidden', 
    marginBottom: 7 },
  gSun: {
    position: 'absolute',
    top: 16,
    right: 24,
    width: 30,
    height: 30,
    borderRadius: 16,
    backgroundColor: '#FFE08A',
  },
  gMoon: {
    position: 'absolute',
    top: 16,
    right: 24,
    width: 30,
    height: 30,
    borderRadius: 16,
    backgroundColor: '#E8EEF7',
  },
  gCloud: { position: 'absolute', backgroundColor: 'rgba(255,255,255,0.8)', borderRadius: 14 },
  gRunway: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
    height: 40,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-around',
  },
  gRunwayDash: { width: 12, height: 3, borderRadius: 2 },
  gPlane: { position: 'absolute', left: 0, bottom: 14 },
  gPlaneGlyph: { fontSize: 38, lineHeight: 44, color: '#FFFFFF' },

  gPanel: {
  backgroundColor: GAME.panel,
  borderRadius: 14,
  borderWidth: 1,
  borderColor: GAME.border,
  padding: 12,
  marginBottom: 5,
},

  gPanelTitle: {
    color: GAME.gold,
    fontSize: 10,
    letterSpacing: 1.2,
    textAlign: 'center',
    marginBottom: 6,
  },
  gTilesRow: { flexDirection: 'row', justifyContent: 'center', flexWrap: 'wrap', gap: 7 },
  gTile: {
    width: 48,
    height: 64,
    borderRadius: 9,
    backgroundColor: GAME.panelDeep,
    borderWidth: 1,
    borderColor: GAME.border,
    alignItems: 'center',
    justifyContent: 'center',
  },
  gTileActive: { borderColor: GAME.gold, borderWidth: 2 },
  gTileChar: { color: '#E8EEF7', fontSize: 23, fontWeight: '700' },
  gTileMorse: { color: GAME.blue, fontSize: 10, marginTop: 2, minHeight: 13, letterSpacing: 1 },
  gFeedback: { textAlign: 'center', fontWeight: '800', marginTop: 5, letterSpacing: 1 },
  gKeysRow: { flexDirection: 'row', gap: 8, marginBottom: 3},
gKeyCard: {
  flex: 1,
  borderRadius: 12,
  borderWidth: 1.5,
  borderColor: GAME.gold,
  backgroundColor: GAME.panel,
  paddingVertical: 10,
  alignItems: 'center',
},
gKeyTitle: { color: GAME.white, fontSize: 17, fontWeight: '800', letterSpacing: 1 },
gKeyHint: { color: GAME.muted, fontSize: 9, marginTop: 2 },

gOutlineBtn: {
  flex: 1,
  borderRadius: 20,
  borderWidth: 1.5,
  borderColor: '#E8EEF7',
  paddingVertical: 12,
  alignItems: 'center',
  justifyContent: 'center',
},
gOutlineText: { color: GAME.gold, fontWeight: '800', fontSize: 14},

gTransmitBtn: {
  backgroundColor: GAME.green,
  borderRadius: 18,
  paddingVertical: 10,
  alignItems: 'center',
  marginBottom: 4,
},

gTransmitText: { color: '#0B1220', fontWeight: '900', letterSpacing: 2, fontSize: 16 },

gRefTitle: {
  color: GAME.gold,
  fontWeight: '800',
  letterSpacing: 1.2,
  fontSize: 14,
  marginBottom: 7,
},
gRefRow: { flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'center', gap: 6 },
gRefChip: {
  flexDirection: 'row',
  alignItems: 'center',
  gap: 7,
  backgroundColor: GAME.panelDeep,
  borderRadius: 9,
  paddingHorizontal: 11,
  paddingVertical: 8,
},
gRefLetter: { color: GAME.white, fontWeight: '800', fontSize: 13 },
gRefCode: { color: GAME.blue, fontWeight: '700', letterSpacing: 1.5, fontSize: 13 },

  // --- ABANDON DIALOG ---
  abandonOverlay: {
    flex: 1,
    backgroundColor: 'rgba(3, 8, 16, 0.72)',
    justifyContent: 'center',
    alignItems: 'center',
    padding: 20,
  },
  abandonCard: {
    width: '100%',
    maxWidth: 500,
    backgroundColor: '#141F36',
    borderRadius: 28,
    padding: 24,
  },
  abandonTitle: { color: '#E8EEF7', fontSize: 24, letterSpacing: 0.5, marginBottom: 14 },
  abandonBody: { color: '#D5DCE8', fontSize: 14, lineHeight: 20, marginBottom: 22 },
  abandonActions: {
    flexDirection: 'row',
    justifyContent: 'flex-end',
    alignItems: 'center',
    gap: 22,
  },
  abandonContinue: { color: GAME.gold, fontWeight: '600', letterSpacing: 0.5 },
  abandonBtn: {
    backgroundColor: GAME.red,
    borderRadius: 20,
    paddingHorizontal: 22,
    paddingVertical: 10,
  },
  abandonBtnText: { color: '#2A0E0E', fontWeight: '600', letterSpacing: 0.5 },
  
  // --- MODALS ---
  modalOverlay: {
    flex: 1,
    backgroundColor: 'rgba(8, 18, 26, 0.78)',
    justifyContent: 'center',
    alignItems: 'center',
    padding: 20,
  },
  modalCard: {
    width: '100%',
    maxWidth: 380,
    backgroundColor: COLORS.navyPanel,
    borderRadius: 18,
    padding: 22,
    alignItems: 'center',
    gap: 12,
    borderWidth: 1,
    borderColor: COLORS.teal,
  },
  modalTitle: {
    fontSize: 22,
    fontWeight: '800',
    color: COLORS.white,
    marginBottom: 6,
  },
  historyRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    paddingVertical: 10,
    borderBottomWidth: 1,
    borderBottomColor: 'rgba(255,255,255,0.12)',
  },
  historyDiff: {
    color: COLORS.white,
    fontSize: 15,
    fontWeight: '700',
  },
  historyDate: {
    color: COLORS.mutedText,
    fontSize: 12,
  },
  historyScore: {
    color: COLORS.gold,
    fontSize: 16,
    fontWeight: '800',
  },
  summaryStat: {
    color: COLORS.white,
    fontSize: 16,
    fontWeight: '600',
  },
  summaryScoreHighlight: {
    color: COLORS.gold,
    fontSize: 32,
    fontWeight: '900',
    marginVertical: 6,
  },
 gColumnStack: {
  width: '100%',
  maxWidth: 900,
  flex: 1,
  justifyContent: 'flex-start',
  alignSelf: 'center',
  gap: 4,
},
});

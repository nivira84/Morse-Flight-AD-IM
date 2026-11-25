import React, { useEffect, useRef, useState } from 'react';
import {
  Animated,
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
} from 'react-native';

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
}

interface QuestionItem {
  letters: string[];
  expectedMorse: string;
  status: FlightStatus;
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
  },
  {
    key: 'normal',
    label: 'Normal',
    lettersCount: 3,
    morseHint: '-. --- .-. -- .- .-..', // NORMAL
    pointsPerQuestion: 20,
  },
  {
    key: 'difficult',
    label: 'Difficult',
    lettersCount: 5,
    morseHint: '-.. .. ..-. ..-. .. -.-. ..- .-.. -', // DIFFICULT
    pointsPerQuestion: 30,
  },
];

const FLIGHT_STATUSES: FlightStatus[] = ['LANDING', 'TAKEOFF', 'HOLDING'];
const TOTAL_QUESTIONS = 5;

// ============================================================================
// 2. BACKEND / DATABASE SERVICE HOOKS (Ready for Team API Integration)
// ============================================================================

const apiService = {
  async loginPilot(email: string, password: string): Promise<{ name: string; email: string }> {
    // TODO: Replace with fetch('http://<YOUR_BACKEND_IP>/api/login', ...)
    await new Promise((res) => setTimeout(res, 250));
    const displayName = email.trim() ? email.split('@')[0] : 'Pilot';
    return { name: displayName, email: email.trim() || 'pilot@morseflight.atc' };
  },

  async registerPilot(name: string, email: string, password: string): Promise<{ name: string; email: string }> {
    // TODO: Replace with fetch('http://<YOUR_BACKEND_IP>/api/register', ...)
    await new Promise((res) => setTimeout(res, 250));
    return { name: name.trim() || 'Cadet Pilot', email: email.trim() };
  },

  async saveGameResult(record: HistoryRecord): Promise<void> {
    // TODO: Replace with POST to your team's game_history table endpoint
    console.log('[API Hook] Saving game result:', record);
  },
};

// ============================================================================
// 3. HELPER FUNCTIONS
// ============================================================================

function generateQuestions(lettersCount: number, count = TOTAL_QUESTIONS): QuestionItem[] {
  const alphabet = Object.keys(MORSE_MAP);
  const questions: QuestionItem[] = [];

  for (let q = 0; q < count; q++) {
    const letters: string[] = [];
    for (let i = 0; i < lettersCount; i++) {
      const randomLetter = alphabet[Math.floor(Math.random() * alphabet.length)];
      letters.push(randomLetter);
    }
    const expectedMorse = letters.map((l) => MORSE_MAP[l]).join(' / ');
    const status = FLIGHT_STATUSES[q % FLIGHT_STATUSES.length];
    questions.push({ letters, expectedMorse, status });
  }

  return questions;
}

function normalizeMorseInput(raw: string): string {
  return raw
    .trim()
    .split('/')
    .map((part) => part.trim())
    .filter(Boolean)
    .join(' / ');
}

// ============================================================================
// 4. DECORATIVE ARTWORK COMPONENTS (Clean, Watermark-Free Illustrations)
// ============================================================================

function AnimatedTowerArt({ compact = false }: { compact?: boolean }) {
  const planeProgress = useRef(new Animated.Value(0)).current;

  useEffect(() => {
    const loop = Animated.loop(
      Animated.sequence([
        Animated.timing(planeProgress, {
          toValue: 1,
          duration: 5500,
          easing: Easing.inOut(Easing.ease),
          useNativeDriver: Platform.OS !== 'web',
        }),
        Animated.timing(planeProgress, {
          toValue: 0,
          duration: 0,
          useNativeDriver: Platform.OS !== 'web',
        }),
      ])
    );
    loop.start();
    return () => loop.stop();
  }, [planeProgress]);

  const translateX = planeProgress.interpolate({
    inputRange: [0, 1],
    outputRange: [-110, 260],
  });

  const translateY = planeProgress.interpolate({
    inputRange: [0, 0.5, 1],
    outputRange: [28, -14, -36],
  });

  return (
    <View style={[styles.towerScene, compact && styles.towerSceneCompact]}>
      {/* Sky clouds */}
      <View style={[styles.cloud, { top: '18%', left: '12%', width: 90, height: 28 }]} />
      <View style={[styles.cloud, { top: '28%', right: '14%', width: 110, height: 32 }]} />
      <View style={[styles.cloud, { bottom: '28%', left: '6%', width: 130, height: 38 }]} />

      {/* Animated Flying Airplane */}
      <Animated.View
        style={[
          styles.flyingPlaneWrap,
          {
            transform: [{ translateX }, { translateY }, { rotate: '-14deg' }],
          },
        ]}
      >
        <Text style={styles.flyingPlaneGlyph}>✈</Text>
        <View style={styles.contrail} />
      </Animated.View>

      {/* ATC Control Tower Illustration */}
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

      {/* Terminal Building & Runway */}
      <View style={styles.terminalBuilding}>
        <View style={styles.terminalWindowRow}>
          <View style={styles.terminalWindow} />
          <View style={styles.terminalWindow} />
          <View style={styles.terminalWindow} />
          <View style={styles.terminalWindow} />
        </View>
      </View>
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

function ControlTowerInteriorBackdrop() {
  return (
    <View pointerEvents="none" style={[StyleSheet.absoluteFill, styles.interiorBackdrop]}>
      {/* Upper Observation Window Frame */}
      <View style={styles.windowFrameTop}>
        <View style={styles.windowStrutLeft} />
        <View style={styles.windowStrutRight} />
      </View>

      {/* Lower Control Desk & Radar Consoles */}
      <View style={styles.controlDesk}>
        <View style={styles.radarScreen}>
          <View style={styles.radarRingOuter}>
            <View style={styles.radarRingInner} />
            <View style={styles.radarBlip} />
          </View>
          <Text style={styles.radarLabel}>ATC RADAR ACTIVE</Text>
        </View>

        <View style={styles.consoleSwitches}>
          <View style={styles.switchRow}>
            <View style={[styles.statusLed, { backgroundColor: COLORS.teal }]} />
            <View style={[styles.statusLed, { backgroundColor: COLORS.gold }]} />
            <View style={[styles.statusLed, { backgroundColor: COLORS.teal }]} />
          </View>
          <View style={styles.consoleBar} />
          <View style={[styles.consoleBar, { width: '70%' }]} />
        </View>
      </View>
    </View>
  );
}

// ============================================================================
// 5. MAIN APP COMPONENT (4-SCREEN FLOW)
// ============================================================================

export default function App() {
  const { width } = useWindowDimensions();
  const isWideScreen = width >= 760;

  // Navigation State
  const [screen, setScreen] = useState<ScreenName>('login');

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
  const [gameHistory, setGameHistory] = useState<HistoryRecord[]>([
    {
      id: 'sample-1',
      date: 'Today',
      difficulty: 'Normal',
      score: 80,
      correctCount: 4,
      totalQuestions: 5,
    },
  ]);

  // Gameplay State
  const [selectedDifficulty, setSelectedDifficulty] = useState<DifficultyConfig>(DIFFICULTIES[1]);
  const [questions, setQuestions] = useState<QuestionItem[]>([]);
  const [currentIndex, setCurrentIndex] = useState<number>(0);
  const [userInput, setUserInput] = useState<string>('');
  const [score, setScore] = useState<number>(0);
  const [correctCount, setCorrectCount] = useState<number>(0);
  const [feedback, setFeedback] = useState<{ type: 'correct' | 'wrong'; message: string } | null>(null);
  const [hasSubmittedCurrent, setHasSubmittedCurrent] = useState<boolean>(false);
  const [summaryModalVisible, setSummaryModalVisible] = useState<boolean>(false);

  // --------------------------------------------------------------------------
  // Screen 1 Handlers: Login & Create Account
  // --------------------------------------------------------------------------
  const handleLogin = async () => {
    if (!email.trim() || !password.trim()) {
      setAuthError('Please enter your pilot email and password.');
      return;
    }
    setAuthError('');
    const user = await apiService.loginPilot(email, password);
    setPilotName(user.name);
    setScreen('home');
  };

  const handleCreateAccount = async () => {
    if (!regName.trim() || !regEmail.trim() || !regPassword.trim()) {
      return;
    }
    const user = await apiService.registerPilot(regName, regEmail, regPassword);
    setPilotName(user.name);
    setEmail(user.email);
    setPassword(regPassword);
    setRegisterModalVisible(false);
    setRegName('');
    setRegEmail('');
    setRegPassword('');
    setScreen('home');
  };

  // --------------------------------------------------------------------------
  // Screen 3 -> 4 Handler: Start Round on Selected Difficulty
  // --------------------------------------------------------------------------
  const startGameWithDifficulty = (diff: DifficultyConfig) => {
    setSelectedDifficulty(diff);
    setQuestions(generateQuestions(diff.lettersCount, TOTAL_QUESTIONS));
    setCurrentIndex(0);
    setUserInput('');
    setScore(0);
    setCorrectCount(0);
    setFeedback(null);
    setHasSubmittedCurrent(false);
    setSummaryModalVisible(false);
    setScreen('game');
  };

  // --------------------------------------------------------------------------
  // Screen 4 Handlers: Morse Input & Next Question
  // --------------------------------------------------------------------------
  const appendMorseToken = (token: '.' | '-' | ' / ') => {
    if (hasSubmittedCurrent) return;
    setUserInput((prev) => {
      if (token === ' / ') {
        if (!prev.trim() || prev.endsWith('/ ')) return prev;
        return prev + ' / ';
      }
      return prev + token;
    });
  };

  const handleClearInput = () => {
    if (hasSubmittedCurrent) return;
    setUserInput('');
  };

  const handleNextOrSubmit = async () => {
    const currentQ = questions[currentIndex];
    if (!currentQ) return;

    if (!hasSubmittedCurrent) {
      if (!userInput.trim()) return;

      const cleanedUser = normalizeMorseInput(userInput);
      const isCorrect = cleanedUser === currentQ.expectedMorse;

      setHasSubmittedCurrent(true);
      if (isCorrect) {
        setScore((prev) => prev + selectedDifficulty.pointsPerQuestion);
        setCorrectCount((prev) => prev + 1);
        setFeedback({
          type: 'correct',
          message: `CLEARED! +${selectedDifficulty.pointsPerQuestion} pts`,
        });
      } else {
        setFeedback({
          type: 'wrong',
          message: `MISSED! Expected: ${currentQ.expectedMorse}`,
        });
      }
      return;
    }

    if (currentIndex + 1 < questions.length) {
      setCurrentIndex((prev) => prev + 1);
      setUserInput('');
      setFeedback(null);
      setHasSubmittedCurrent(false);
    } else {
      const finalRecord: HistoryRecord = {
        id: String(Date.now()),
        date: new Date().toLocaleDateString(),
        difficulty: selectedDifficulty.label,
        score,
        correctCount,
        totalQuestions: TOTAL_QUESTIONS,
      };
      setGameHistory((prev) => [finalRecord, ...prev]);
      await apiService.saveGameResult(finalRecord);
      setSummaryModalVisible(true);
    }
  };

  // ==========================================================================
  // RENDER SCREEN 1: PILOT LOGIN
  // ==========================================================================
  const renderLoginScreen = () => (
    <ScrollView contentContainerStyle={styles.loginScrollContainer} bounces={false}>
      <View style={[styles.loginWrapper, isWideScreen && styles.loginWrapperWide]}>
        <View style={[styles.loginPanel, isWideScreen && styles.loginPanelWide]}>
          <Text style={styles.topPlaneIcon}>✈</Text>

          <Text style={styles.brandTitleTeal}>MORSE FLIGHT</Text>
          <Text style={styles.loginSubtitle}>Pilot Login</Text>

          <View style={styles.inputGroup}>
            <TextInput
              style={styles.pillInput}
              placeholder="Email:"
              placeholderTextColor={COLORS.mutedText}
              autoCapitalize="none"
              keyboardType="email-address"
              value={email}
              onChangeText={setEmail}
            />
            <TextInput
              style={styles.pillInput}
              placeholder="Password:"
              placeholderTextColor={COLORS.mutedText}
              secureTextEntry
              value={password}
              onChangeText={setPassword}
            />
          </View>

          {authError ? <Text style={styles.errorText}>{authError}</Text> : null}

          <TouchableOpacity style={styles.primaryTealBtn} onPress={handleLogin} activeOpacity={0.85}>
            <Text style={styles.primaryTealBtnText}>Login</Text>
          </TouchableOpacity>

          <TouchableOpacity
            style={styles.outlineBtn}
            onPress={() => setRegisterModalVisible(true)}
            activeOpacity={0.85}
          >
            <Text style={styles.outlineBtnText}>Create Account</Text>
          </TouchableOpacity>

          <Text style={styles.flightTrailText}>• • • ─ ─ ─ • • •  ✈</Text>
        </View>

        <View style={[styles.loginArtPanel, isWideScreen && styles.loginArtPanelWide]}>
          <AnimatedTowerArt compact={!isWideScreen} />
        </View>
      </View>

      <Modal visible={registerModalVisible} transparent animationType="fade">
        <View style={styles.modalOverlay}>
          <View style={styles.modalCard}>
            <Text style={styles.modalTitle}>Create Pilot Account</Text>
            <TextInput
              style={styles.pillInput}
              placeholder="Callsign / Name"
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
            <TouchableOpacity style={styles.primaryTealBtn} onPress={handleCreateAccount}>
              <Text style={styles.primaryTealBtnText}>Register & Enter Tower</Text>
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
    </ScrollView>
  );

  // ==========================================================================
  // RENDER SCREEN 2: HOME / MAIN MENU (Inside ATC Tower Backdrop)
  // ==========================================================================
  const renderHomeScreen = () => (
    <View style={styles.homeContainer}>
      <ControlTowerInteriorBackdrop />

      <View style={styles.topBar}>
        <TouchableOpacity onPress={() => setScreen('login')} style={styles.topBarBtn}>
          <Text style={styles.homeTopText}>← Back</Text>
        </TouchableOpacity>

        <Text style={styles.pilotBadge}>Tower Officer: {pilotName}</Text>

        <TouchableOpacity onPress={() => setHistoryModalVisible(true)} style={styles.topBarBtn}>
          <Text style={styles.historyLinkText}>game history</Text>
        </TouchableOpacity>
      </View>

      <View style={styles.homeCenterContent}>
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
          onPress={() => setScreen('login')}
          activeOpacity={0.85}
        >
          <Text style={styles.goldActionBtnText}>EXIT</Text>
        </TouchableOpacity>
      </View>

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
    </View>
  );

  // ==========================================================================
  // RENDER SCREEN 3: CHOOSE DIFFICULTY
  // ==========================================================================
  const renderDifficultyScreen = () => (
    <View style={styles.navyScreenContainer}>
      <View style={styles.topBar}>
        <TouchableOpacity onPress={() => setScreen('home')} style={styles.topBarBtn}>
          <Text style={styles.whiteNavText}>🏠 Home</Text>
        </TouchableOpacity>
      </View>

      <ScrollView contentContainerStyle={styles.difficultyContent}>
        <Text style={styles.brandTitleTealLarge}>MORSE FLIGHT</Text>
        <Text style={styles.chooseDifficultySubtitle}>Choose difficulty</Text>

        <View style={[styles.diffRow, isWideScreen && styles.diffRowWide]}>
          {DIFFICULTIES.slice(0, 2).map((diff) => (
            <TouchableOpacity
              key={diff.key}
              style={[styles.difficultyCard, isWideScreen && styles.difficultyCardWide]}
              onPress={() => startGameWithDifficulty(diff)}
              activeOpacity={0.85}
            >
              <Text style={styles.difficultyCardTitle}>
                {diff.label} - {diff.lettersCount} letters
              </Text>
              <Text style={styles.difficultyCardMorse}>{diff.morseHint}</Text>
            </TouchableOpacity>
          ))}
        </View>

        <TouchableOpacity
          style={[styles.difficultyCard, styles.difficultCardCenter]}
          onPress={() => startGameWithDifficulty(DIFFICULTIES[2])}
          activeOpacity={0.85}
        >
          <Text style={styles.difficultyCardTitle}>
            {DIFFICULTIES[2].label} - {DIFFICULTIES[2].lettersCount} letters
          </Text>
          <Text style={styles.difficultyCardMorse}>{DIFFICULTIES[2].morseHint}</Text>
        </TouchableOpacity>
      </ScrollView>
    </View>
  );

  // ==========================================================================
  // RENDER SCREEN 4: GAMEPLAY
  // ==========================================================================
  const renderGameScreen = () => {
    const currentQ = questions[currentIndex];
    if (!currentQ) return null;

    const statusIcon =
      currentQ.status === 'LANDING' ? '🛬' : currentQ.status === 'TAKEOFF' ? '🛫' : '✈️';

    return (
      <View style={styles.navyScreenContainer}>
        <View style={styles.topBar}>
          <TouchableOpacity onPress={() => setScreen('difficulty')} style={styles.topBarBtn}>
            <Text style={styles.whiteNavText}>← Difficulties</Text>
          </TouchableOpacity>
          <Text style={styles.scoreBadge}>Score: {score}</Text>
        </View>

        <ScrollView contentContainerStyle={styles.gameContent}>
          <Text style={styles.gameDifficultyHeader}>{selectedDifficulty.label}</Text>
          <Text style={styles.questionCounter}>
            Question {currentIndex + 1} out of {TOTAL_QUESTIONS}
          </Text>

          <View style={styles.statusIndicatorRow}>
            <View style={styles.statusIconBox}>
              <Text style={styles.statusIconEmoji}>{statusIcon}</Text>
            </View>
            <Text style={styles.statusLabelText}>{currentQ.status}</Text>
          </View>

          <Text style={styles.targetLettersText}>{currentQ.letters.join(' ')}</Text>

          <View style={styles.answerBox}>
            <Text style={[styles.answerBoxText, !userInput && styles.answerPlaceholder]}>
              {userInput || 'Your answer...'}
            </Text>
          </View>

          {feedback ? (
            <View
              style={[
                styles.feedbackBanner,
                { backgroundColor: feedback.type === 'correct' ? COLORS.success : COLORS.danger },
              ]}
            >
              <Text style={styles.feedbackBannerText}>{feedback.message}</Text>
            </View>
          ) : null}

          <View style={styles.morsePadRow}>
            <TouchableOpacity
              style={[styles.morseKeyBtn, hasSubmittedCurrent && styles.disabledBtn]}
              onPress={() => appendMorseToken('.')}
              disabled={hasSubmittedCurrent}
              activeOpacity={0.8}
            >
              <Text style={styles.morseKeyText}>Dot .</Text>
            </TouchableOpacity>

            <TouchableOpacity
              style={[styles.morseKeyBtn, hasSubmittedCurrent && styles.disabledBtn]}
              onPress={() => appendMorseToken('-')}
              disabled={hasSubmittedCurrent}
              activeOpacity={0.8}
            >
              <Text style={styles.morseKeyText}>Dash -</Text>
            </TouchableOpacity>
          </View>

          <TouchableOpacity
            style={[styles.spaceKeyBtn, hasSubmittedCurrent && styles.disabledBtn]}
            onPress={() => appendMorseToken(' / ')}
            disabled={hasSubmittedCurrent}
            activeOpacity={0.8}
          >
            <Text style={styles.morseKeyText}>/ space</Text>
          </TouchableOpacity>

          <TouchableOpacity
            style={[styles.clearKeyBtn, hasSubmittedCurrent && styles.disabledBtn]}
            onPress={handleClearInput}
            disabled={hasSubmittedCurrent}
            activeOpacity={0.8}
          >
            <Text style={styles.clearKeyText}>CLEAR</Text>
          </TouchableOpacity>

          <TouchableOpacity
            style={[styles.nextKeyBtn, !userInput.trim() && styles.disabledBtn]}
            onPress={handleNextOrSubmit}
            disabled={!userInput.trim()}
            activeOpacity={0.85}
          >
            <Text style={styles.nextKeyText}>
              {!hasSubmittedCurrent
                ? 'CHECK & NEXT'
                : currentIndex + 1 < TOTAL_QUESTIONS
                ? 'NEXT'
                : 'FINISH SHIFT'}
            </Text>
          </TouchableOpacity>
        </ScrollView>

        <Modal visible={summaryModalVisible} transparent animationType="fade">
          <View style={styles.modalOverlay}>
            <View style={styles.modalCard}>
              <Text style={styles.modalTitle}>Shift Complete!</Text>
              <Text style={styles.summaryStat}>
                Difficulty: {selectedDifficulty.label}
              </Text>
              <Text style={styles.summaryStat}>
                Transmissions Cleared: {correctCount} / {TOTAL_QUESTIONS}
              </Text>
              <Text style={styles.summaryScoreHighlight}>{score} PTS</Text>

              <TouchableOpacity
                style={styles.primaryTealBtn}
                onPress={() => startGameWithDifficulty(selectedDifficulty)}
              >
                <Text style={styles.primaryTealBtnText}>Play Again</Text>
              </TouchableOpacity>

              <TouchableOpacity
                style={[styles.outlineBtn, { marginTop: 10 }]}
                onPress={() => {
                  setSummaryModalVisible(false);
                  setScreen('home');
                }}
              >
                <Text style={styles.outlineBtnText}>Back to Tower Home</Text>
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
    backgroundColor: COLORS.navyDark,
  },

  // --- SCREEN 1: LOGIN ---
  loginScrollContainer: {
    flexGrow: 1,
    backgroundColor: COLORS.navyDark,
  },
  loginWrapper: {
    flex: 1,
    flexDirection: 'column',
  },
  loginWrapperWide: {
    flexDirection: 'row',
  },
  loginPanel: {
    flex: 1,
    backgroundColor: COLORS.navyDark,
    paddingHorizontal: 28,
    paddingVertical: 32,
    justifyContent: 'center',
    alignItems: 'center',
  },
  loginPanelWide: {
    flex: 0.45,
  },
  loginArtPanel: {
    minHeight: 260,
    backgroundColor: COLORS.skyBlue,
    overflow: 'hidden',
  },
  loginArtPanelWide: {
    flex: 0.55,
    minHeight: '100%',
  },
  topPlaneIcon: {
    alignSelf: 'flex-start',
    fontSize: 46,
    color: COLORS.teal,
    marginBottom: 8,
    transform: [{ rotate: '12deg' }],
  },
  brandTitleTeal: {
    fontSize: 32,
    fontWeight: '800',
    color: COLORS.teal,
    letterSpacing: 1.5,
    textAlign: 'center',
  },
  loginSubtitle: {
    fontSize: 20,
    fontWeight: '700',
    color: COLORS.white,
    marginTop: 8,
    marginBottom: 22,
  },
  inputGroup: {
    width: '100%',
    maxWidth: 340,
    gap: 14,
    marginBottom: 18,
  },
  pillInput: {
    width: '100%',
    backgroundColor: COLORS.slateInput,
    color: COLORS.white,
    borderRadius: 24,
    paddingHorizontal: 20,
    paddingVertical: 13,
    fontSize: 15,
    fontWeight: '600',
  },
  errorText: {
    color: COLORS.gold,
    fontSize: 13,
    marginBottom: 10,
    textAlign: 'center',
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
  towerScene: {
    flex: 1,
    backgroundColor: COLORS.skyBlue,
    justifyContent: 'flex-end',
    position: 'relative',
  },
  towerSceneCompact: {
    height: 270,
  },
  cloud: {
    position: 'absolute',
    backgroundColor: 'rgba(255,255,255,0.75)',
    borderRadius: 20,
  },
  flyingPlaneWrap: {
    position: 'absolute',
    top: '26%',
    left: 20,
    flexDirection: 'row',
    alignItems: 'center',
    zIndex: 5,
  },
  flyingPlaneGlyph: {
    fontSize: 34,
    color: COLORS.white,
  },
  contrail: {
    width: 48,
    height: 3,
    backgroundColor: 'rgba(255,255,255,0.65)',
    borderRadius: 2,
    marginLeft: -4,
  },
  towerStructure: {
    position: 'absolute',
    right: '16%',
    bottom: 62,
    alignItems: 'center',
    zIndex: 3,
  },
  towerAntenna: {
    width: 4,
    height: 24,
    backgroundColor: '#253746',
  },
  towerCabRoof: {
    width: 78,
    height: 12,
    backgroundColor: '#1E2D3B',
    borderTopLeftRadius: 8,
    borderTopRightRadius: 8,
  },
  towerCabWindows: {
    width: 70,
    height: 26,
    backgroundColor: '#3A7CA5',
    flexDirection: 'row',
    justifyContent: 'space-around',
    alignItems: 'center',
    paddingHorizontal: 4,
  },
  cabPane: {
    width: 14,
    height: 18,
    backgroundColor: '#BCE6FF',
    borderRadius: 2,
  },
  towerShaft: {
    width: 34,
    height: 120,
    backgroundColor: '#DCE6ED',
    alignItems: 'center',
  },
  towerStripe: {
    width: '100%',
    height: 14,
    backgroundColor: COLORS.teal,
    marginTop: 28,
  },
  terminalBuilding: {
    width: '72%',
    height: 54,
    backgroundColor: '#CBD8E0',
    marginLeft: 18,
    borderTopLeftRadius: 6,
    borderTopRightRadius: 6,
    justifyContent: 'center',
    paddingHorizontal: 14,
  },
  terminalWindowRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
  },
  terminalWindow: {
    width: '20%',
    height: 22,
    backgroundColor: '#2C495E',
    borderRadius: 3,
  },
  runwayGround: {
    height: 34,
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
    backgroundColor: '#E8EEF2',
    justifyContent: 'space-between',
  },
  interiorBackdrop: {
    justifyContent: 'space-between',
  },
  windowFrameTop: {
    height: '58%',
    backgroundColor: '#DCE8F0',
    borderBottomWidth: 10,
    borderBottomColor: '#2A3F4D',
    flexDirection: 'row',
    justifyContent: 'space-between',
    paddingHorizontal: '18%',
  },
  windowStrutLeft: {
    width: 8,
    height: '100%',
    backgroundColor: 'rgba(42, 63, 77, 0.25)',
    transform: [{ skewX: '-12deg' }],
  },
  windowStrutRight: {
    width: 8,
    height: '100%',
    backgroundColor: 'rgba(42, 63, 77, 0.25)',
    transform: [{ skewX: '12deg' }],
  },
  controlDesk: {
    height: '42%',
    backgroundColor: '#1B3140',
    paddingHorizontal: 24,
    paddingTop: 18,
    flexDirection: 'row',
    justifyContent: 'space-around',
    alignItems: 'center',
    opacity: 0.9,
  },
  radarScreen: {
    width: 120,
    height: 120,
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
    borderColor: 'rgba(29,165,158,0.55)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  radarRingInner: {
    width: 34,
    height: 34,
    borderRadius: 17,
    borderWidth: 1,
    borderColor: 'rgba(29,165,158,0.45)',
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
  consoleSwitches: {
    width: '48%',
    backgroundColor: '#132531',
    borderRadius: 12,
    padding: 14,
    gap: 10,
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
  consoleBar: {
    height: 10,
    backgroundColor: '#2B485C',
    borderRadius: 5,
    width: '100%',
  },
  topBar: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingHorizontal: 20,
    paddingTop: Platform.OS === 'android' ? 16 : 10,
    paddingBottom: 8,
    zIndex: 10,
  },
  topBarBtn: {
    paddingVertical: 6,
    paddingHorizontal: 8,
  },
  homeTopText: {
    fontSize: 16,
    fontWeight: '700',
    color: COLORS.navyDark,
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
  historyLinkText: {
    fontSize: 16,
    fontWeight: '900',
    color: COLORS.navyDark,
    textDecorationLine: 'underline',
  },
  homeCenterContent: {
    flex: 1,
    justifyContent: 'center',
    alignItems: 'center',
    paddingHorizontal: 24,
    zIndex: 10,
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
    fontSize: 42,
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
    backgroundColor: COLORS.navyDark,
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
});
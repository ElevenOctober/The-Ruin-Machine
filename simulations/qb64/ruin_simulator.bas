' The Ruin Machine: QB64 Monte Carlo companion.
' A run ends when it cannot fund the next full scheduled wager.
OPTION _EXPLICIT

CONST DEFAULT_BANKROLL = 10000
CONST DEFAULT_BASE_BET = 100
CONST DEFAULT_WIN_PROBABILITY = 0.495#
CONST DEFAULT_BETS_PER_RUN = 2000
CONST DEFAULT_RUN_COUNT = 500
CONST MAX_INPUT_AMOUNT = 1000000000
CONST MAX_BETS_PER_RUN = 1000000
CONST MAX_RUN_COUNT = 10000
CONST MAX_TOTAL_BETS = 10000000
CONST PLOT_POINTS = 300

DECLARE SUB ReadIntegerSetting (promptText AS STRING, defaultValue AS _INTEGER64, minValue AS _INTEGER64, maxValue AS _INTEGER64, settingValue AS _INTEGER64)
DECLARE SUB ReadProbabilitySetting (defaultValue AS DOUBLE, settingValue AS DOUBLE)
DECLARE SUB RunSimulation (strategyID AS INTEGER, runCount AS _INTEGER64, maxBets AS _INTEGER64)
DECLARE SUB SimulateOneRun (strategyID AS INTEGER, initialBankroll AS _INTEGER64, baseBet AS _INTEGER64, winProbability AS DOUBLE, maxBets AS _INTEGER64, finalBankroll AS _INTEGER64, betsPlaced AS _INTEGER64, wins AS _INTEGER64, losses AS _INTEGER64, bankrupt AS INTEGER)
DECLARE SUB DrawProgress (strategyID AS INTEGER, runNumber AS _INTEGER64, runCount AS _INTEGER64, betNumber AS _INTEGER64, maxBets AS _INTEGER64, bankroll AS _INTEGER64, wins AS _INTEGER64, losses AS _INTEGER64)
DECLARE SUB DrawGraphPage
DECLARE SUB DrawResultsPage
DECLARE SUB PrintResultRow (rowNumber AS INTEGER, labelText AS STRING, flatValue AS STRING, martingaleValue AS STRING, choice AS INTEGER)
DECLARE SUB DrawTrace (strategyID AS INTEGER, colorCode AS INTEGER, graphLeft AS INTEGER, graphTop AS INTEGER, graphRight AS INTEGER, graphBottom AS INTEGER, maxBankroll AS _INTEGER64, maxBets AS _INTEGER64)
DECLARE SUB RunSelfTests
DECLARE SUB AssertRun (labelText AS STRING, strategyID AS INTEGER, initialBankroll AS _INTEGER64, baseBet AS _INTEGER64, winProbability AS DOUBLE, maxBets AS _INTEGER64, expectedBankroll AS _INTEGER64, expectedBets AS _INTEGER64, expectedWins AS _INTEGER64, expectedLosses AS _INTEGER64, expectedBankrupt AS INTEGER, failureCount AS INTEGER)
DECLARE FUNCTION StrategyName$ (strategyID AS INTEGER)
DECLARE FUNCTION FormatInteger$ (number AS _INTEGER64)
DECLARE FUNCTION FormatMoney$ (amount AS DOUBLE)
DECLARE FUNCTION FormatPercent$ (fraction AS DOUBLE)

DIM SHARED startingBankroll AS _INTEGER64
DIM SHARED baseBet AS _INTEGER64
DIM SHARED winProbability AS DOUBLE
DIM SHARED betsPerRun AS _INTEGER64
DIM SHARED monteCarloRuns AS _INTEGER64
DIM SHARED selectedStrategy AS INTEGER

DIM SHARED totalWins(1 TO 2) AS _INTEGER64
DIM SHARED totalLosses(1 TO 2) AS _INTEGER64
DIM SHARED bankruptedRuns(1 TO 2) AS _INTEGER64
DIM SHARED sumFinalBankroll(1 TO 2) AS _INTEGER64
DIM SHARED sumBetsBeforeRuin(1 TO 2) AS _INTEGER64

DIM SHARED traceBankroll(1 TO 2, 0 TO 301) AS _INTEGER64
DIM SHARED traceBetNumber(1 TO 2, 0 TO 301) AS _INTEGER64
DIM SHARED tracePointCount(1 TO 2) AS INTEGER
DIM SHARED captureTrace AS INTEGER
DIM SHARED allowProgress AS INTEGER
DIM SHARED activeRunNumber AS _INTEGER64

DIM suggestedRunCount AS _INTEGER64
DIM keyPressed AS STRING

IF LCASE$(LTRIM$(RTRIM$(COMMAND$))) = "--self-test" THEN
    RANDOMIZE 1
    RunSelfTests
    SYSTEM
END IF

SCREEN 0
WIDTH 80, 25
COLOR 10, 0
CLS
PRINT "=============================================================="
PRINT "             THE RUIN MACHINE: QB64 SIMULATOR"
PRINT "=============================================================="
PRINT
PRINT "Press Enter at a prompt to use its displayed default."
PRINT "Currency amounts are whole rupees. Probability uses 0 to 1."
PRINT "The simulator uses even-money wagers and independent outcomes."
PRINT

CALL ReadIntegerSetting("Starting bankroll (Rs.)", DEFAULT_BANKROLL, 1, MAX_INPUT_AMOUNT, startingBankroll)
CALL ReadIntegerSetting("Initial/base bet (Rs.)", DEFAULT_BASE_BET, 1, MAX_INPUT_AMOUNT, baseBet)
CALL ReadProbabilitySetting(DEFAULT_WIN_PROBABILITY, winProbability)
CALL ReadIntegerSetting("Bets per simulation", DEFAULT_BETS_PER_RUN, 1, MAX_BETS_PER_RUN, betsPerRun)

suggestedRunCount = DEFAULT_RUN_COUNT
DO
    CALL ReadIntegerSetting("Monte Carlo simulation runs", suggestedRunCount, 1, MAX_RUN_COUNT, monteCarloRuns)
    IF betsPerRun > (MAX_TOTAL_BETS \ monteCarloRuns) THEN
        PRINT
        PRINT "This would exceed "; FormatInteger$(MAX_TOTAL_BETS); " bets per strategy."
        suggestedRunCount = MAX_TOTAL_BETS \ betsPerRun
        IF suggestedRunCount < 1 THEN suggestedRunCount = 1
    ELSE
        EXIT DO
    END IF
LOOP

CALL ReadIntegerSetting("Strategy: 1 Flat, 2 Martingale, 3 Compare", 3, 1, 3, selectedStrategy)

RANDOMIZE TIMER
SCREEN 12

IF selectedStrategy = 1 OR selectedStrategy = 3 THEN
    CALL RunSimulation(1, monteCarloRuns, betsPerRun)
END IF
IF selectedStrategy = 2 OR selectedStrategy = 3 THEN
    CALL RunSimulation(2, monteCarloRuns, betsPerRun)
END IF

CALL DrawGraphPage
DO
    keyPressed = INKEY$
LOOP WHILE keyPressed = ""
IF keyPressed <> CHR$(27) THEN
    CALL DrawResultsPage
    DO
        keyPressed = INKEY$
    LOOP WHILE keyPressed = ""
END IF
SYSTEM

SUB ReadIntegerSetting (promptText AS STRING, defaultValue AS _INTEGER64, minValue AS _INTEGER64, maxValue AS _INTEGER64, settingValue AS _INTEGER64)
    DIM rawValue AS STRING
    DIM characterNumber AS INTEGER
    DIM digitValue AS INTEGER
    DIM validInput AS INTEGER
    DIM candidate AS _INTEGER64

    DO
        PRINT promptText; " ["; FormatInteger$(defaultValue); "]: ";
        LINE INPUT rawValue
        IF rawValue = "" THEN
            settingValue = defaultValue
            EXIT SUB
        END IF

        validInput = -1
        candidate = 0
        FOR characterNumber = 1 TO LEN(rawValue)
            digitValue = ASC(MID$(rawValue, characterNumber, 1)) - 48
            IF digitValue < 0 OR digitValue > 9 THEN
                validInput = 0
                EXIT FOR
            END IF
            candidate = candidate * 10 + digitValue
            IF candidate > maxValue THEN
                validInput = 0
                EXIT FOR
            END IF
        NEXT

        IF validInput <> 0 AND candidate >= minValue THEN
            settingValue = candidate
            EXIT SUB
        END IF
        PRINT "Enter a whole number from "; FormatInteger$(minValue); " to "; FormatInteger$(maxValue); "."
    LOOP
END SUB

SUB ReadProbabilitySetting (defaultValue AS DOUBLE, settingValue AS DOUBLE)
    DIM rawValue AS STRING
    DIM characterNumber AS INTEGER
    DIM digitValue AS INTEGER
    DIM decimalPoints AS INTEGER
    DIM digitCount AS INTEGER
    DIM validInput AS INTEGER
    DIM candidate AS DOUBLE

    DO
        PRINT "Win probability (0 to 1, such as 0.495) ["; LTRIM$(STR$(defaultValue)); "]: ";
        LINE INPUT rawValue
        IF rawValue = "" THEN
            settingValue = defaultValue
            EXIT SUB
        END IF

        validInput = -1
        decimalPoints = 0
        digitCount = 0
        FOR characterNumber = 1 TO LEN(rawValue)
            IF MID$(rawValue, characterNumber, 1) = "." THEN
                decimalPoints = decimalPoints + 1
                IF decimalPoints > 1 THEN
                    validInput = 0
                    EXIT FOR
                END IF
            ELSE
                digitValue = ASC(MID$(rawValue, characterNumber, 1)) - 48
                IF digitValue < 0 OR digitValue > 9 THEN
                    validInput = 0
                    EXIT FOR
                END IF
                digitCount = digitCount + 1
            END IF
        NEXT

        IF validInput <> 0 AND digitCount > 0 THEN
            candidate = VAL(rawValue)
            IF candidate >= 0 AND candidate <= 1 THEN
                settingValue = candidate
                EXIT SUB
            END IF
        END IF
        PRINT "Enter a decimal probability between 0 and 1."
    LOOP
END SUB

SUB RunSimulation (strategyID AS INTEGER, runCount AS _INTEGER64, maxBets AS _INTEGER64)
    DIM runNumber AS _INTEGER64
    DIM runUpdateInterval AS _INTEGER64
    DIM finalBalance AS _INTEGER64
    DIM betsPlaced AS _INTEGER64
    DIM wins AS _INTEGER64
    DIM losses AS _INTEGER64
    DIM bankrupt AS INTEGER

    totalWins(strategyID) = 0
    totalLosses(strategyID) = 0
    bankruptedRuns(strategyID) = 0
    sumFinalBankroll(strategyID) = 0
    sumBetsBeforeRuin(strategyID) = 0
    tracePointCount(strategyID) = 0

    runUpdateInterval = runCount \ 100
    IF runUpdateInterval < 1 THEN runUpdateInterval = 1

    FOR runNumber = 1 TO runCount
        activeRunNumber = runNumber
        captureTrace = 0
        allowProgress = 0

        IF runNumber = 1 THEN captureTrace = -1
        IF runNumber = 1 OR runNumber MOD runUpdateInterval = 0 OR runNumber = runCount THEN
            CALL DrawProgress(strategyID, runNumber, runCount, 0, maxBets, startingBankroll, 0, 0)
        END IF
        IF runNumber = 1 THEN allowProgress = -1

        CALL SimulateOneRun(strategyID, startingBankroll, baseBet, winProbability, maxBets, finalBalance, betsPlaced, wins, losses, bankrupt)

        sumFinalBankroll(strategyID) = sumFinalBankroll(strategyID) + finalBalance
        totalWins(strategyID) = totalWins(strategyID) + wins
        totalLosses(strategyID) = totalLosses(strategyID) + losses
        IF bankrupt <> 0 THEN
            bankruptedRuns(strategyID) = bankruptedRuns(strategyID) + 1
            sumBetsBeforeRuin(strategyID) = sumBetsBeforeRuin(strategyID) + betsPlaced
        END IF
    NEXT

    captureTrace = 0
    allowProgress = 0
END SUB

SUB SimulateOneRun (strategyID AS INTEGER, initialBankroll AS _INTEGER64, baseBet AS _INTEGER64, winProbability AS DOUBLE, maxBets AS _INTEGER64, finalBankroll AS _INTEGER64, betsPlaced AS _INTEGER64, wins AS _INTEGER64, losses AS _INTEGER64, bankrupt AS INTEGER)
    DIM bankroll AS _INTEGER64
    DIM plannedBet AS _INTEGER64
    DIM actualBet AS _INTEGER64
    DIM betNumber AS _INTEGER64
    DIM sampleInterval AS _INTEGER64
    DIM progressInterval AS _INTEGER64
    DIM lastTraceIndex AS INTEGER

    bankroll = initialBankroll
    plannedBet = baseBet
    betNumber = 0
    wins = 0
    losses = 0
    bankrupt = 0

    IF captureTrace <> 0 THEN
        tracePointCount(strategyID) = 1
        traceBankroll(strategyID, 0) = bankroll
        traceBetNumber(strategyID, 0) = 0
        sampleInterval = INT((CDbl(maxBets) + PLOT_POINTS - 1) / PLOT_POINTS)
        IF sampleInterval < 1 THEN sampleInterval = 1
    END IF

    progressInterval = maxBets \ 40
    IF progressInterval < 1 THEN progressInterval = 1

    DO WHILE betNumber < maxBets
        ' Never wager more than the bankroll. An unaffordable planned stake ends the run.
        IF plannedBet > bankroll THEN
            bankrupt = -1
            EXIT DO
        END IF
        actualBet = plannedBet

        IF RND < winProbability THEN
            bankroll = bankroll + actualBet
            wins = wins + 1
            plannedBet = baseBet
        ELSE
            bankroll = bankroll - actualBet
            losses = losses + 1
            IF strategyID = 2 THEN
                plannedBet = actualBet * 2
            ELSE
                plannedBet = baseBet
            END IF
        END IF
        betNumber = betNumber + 1

        IF captureTrace <> 0 THEN
            IF betNumber MOD sampleInterval = 0 OR betNumber = maxBets THEN
                IF tracePointCount(strategyID) <= PLOT_POINTS THEN
                    lastTraceIndex = tracePointCount(strategyID)
                    traceBankroll(strategyID, lastTraceIndex) = bankroll
                    traceBetNumber(strategyID, lastTraceIndex) = betNumber
                    tracePointCount(strategyID) = tracePointCount(strategyID) + 1
                END IF
            END IF
        END IF

        IF allowProgress <> 0 THEN
            IF betNumber MOD progressInterval = 0 OR betNumber = maxBets THEN
                CALL DrawProgress(strategyID, activeRunNumber, monteCarloRuns, betNumber, maxBets, bankroll, wins, losses)
            END IF
        END IF
    LOOP

    IF captureTrace <> 0 THEN
        lastTraceIndex = tracePointCount(strategyID) - 1
        IF traceBetNumber(strategyID, lastTraceIndex) <> betNumber THEN
            IF tracePointCount(strategyID) <= PLOT_POINTS THEN
                lastTraceIndex = tracePointCount(strategyID)
                traceBankroll(strategyID, lastTraceIndex) = bankroll
                traceBetNumber(strategyID, lastTraceIndex) = betNumber
                tracePointCount(strategyID) = tracePointCount(strategyID) + 1
            END IF
        END IF
    END IF

    IF bankroll = 0 THEN bankrupt = -1
    finalBankroll = bankroll
    betsPlaced = betNumber
END SUB

SUB DrawProgress (strategyID AS INTEGER, runNumber AS _INTEGER64, runCount AS _INTEGER64, betNumber AS _INTEGER64, maxBets AS _INTEGER64, bankroll AS _INTEGER64, wins AS _INTEGER64, losses AS _INTEGER64)
    DIM progressFraction AS DOUBLE
    DIM fillRight AS INTEGER

    CLS
    COLOR 15, 0
    LINE (10, 10)-(630, 470), 8, B
    COLOR 11, 0
    LOCATE 2, 4
    PRINT "THE RUIN MACHINE  /  QB64 MONTE CARLO"

    COLOR 15, 0
    LOCATE 5, 4
    PRINT "Strategy: "; StrategyName$(strategyID)
    LOCATE 7, 4
    PRINT "Simulation run: "; FormatInteger$(runNumber); " / "; FormatInteger$(runCount)
    LOCATE 8, 4
    PRINT "Bets in this run: "; FormatInteger$(betNumber); " / "; FormatInteger$(maxBets)
    LOCATE 10, 4
    PRINT "Current bankroll: "; FormatMoney$(CDbl(bankroll))
    LOCATE 11, 4
    PRINT "Wins: "; FormatInteger$(wins); "     Losses: "; FormatInteger$(losses)

    progressFraction = ((CDbl(runNumber) - 1) + CDbl(betNumber) / CDbl(maxBets)) / CDbl(runCount)
    IF progressFraction < 0 THEN progressFraction = 0
    IF progressFraction > 1 THEN progressFraction = 1
    LINE (38, 175)-(602, 201), 8, B
    fillRight = 40 + CINT(progressFraction * 560)
    IF fillRight > 600 THEN fillRight = 600
    IF fillRight > 40 THEN LINE (40, 177)-(fillRight, 199), 10, BF

    COLOR 14, 0
    LOCATE 15, 4
    PRINT "Configured win probability: "; FormatPercent$(winProbability)
    LOCATE 17, 4
    PRINT "Base wager: "; FormatMoney$(CDbl(baseBet)); "   Starting bankroll: "; FormatMoney$(CDbl(startingBankroll))
    COLOR 7, 0
    LOCATE 23, 4
    PRINT "Random outcomes use QB64's RND generator."
END SUB

SUB DrawGraphPage
    DIM strategyID AS INTEGER
    DIM pointNumber AS INTEGER
    DIM maxGraphBankroll AS _INTEGER64
    DIM graphLeft AS INTEGER
    DIM graphTop AS INTEGER
    DIM graphRight AS INTEGER
    DIM graphBottom AS INTEGER
    DIM gridY AS INTEGER
    DIM modeText AS STRING
    DIM expectedBaseNet AS DOUBLE

    SCREEN 12
    CLS
    COLOR 15, 0
    LINE (10, 10)-(630, 470), 8, B
    COLOR 11, 0
    LOCATE 2, 4
    PRINT "THE RUIN MACHINE  /  BANKROLL OVER TIME"

    COLOR 15, 0
    IF selectedStrategy = 3 THEN
        modeText = "Strategy: Flat Bet and Martingale comparison"
    ELSE
        modeText = "Strategy: " + StrategyName$(selectedStrategy)
    END IF
    LOCATE 4, 4
    PRINT modeText
    LOCATE 5, 4
    PRINT "Win P: "; FormatPercent$(winProbability); "  Loss P: "; FormatPercent$(1 - winProbability); "  House edge: "; FormatPercent$(1 - 2 * winProbability)

    expectedBaseNet = CDbl(baseBet) * (2 * winProbability - 1)
    LOCATE 6, 4
    PRINT "EV per "; FormatMoney$(CDbl(baseBet)); " base wager: "; FormatMoney$(expectedBaseNet)

    IF selectedStrategy = 3 THEN
        COLOR 14, 0
        LOCATE 8, 25
        PRINT "FLAT BET"
        COLOR 11, 0
        LOCATE 8, 43
        PRINT "MARTINGALE"
    ELSE
        COLOR 14, 0
        LOCATE 8, 25
        PRINT StrategyName$(selectedStrategy)
    END IF

    graphLeft = 75
    graphTop = 130
    graphRight = 610
    graphBottom = 388
    LINE (graphLeft, graphTop)-(graphRight, graphBottom), 7, B

    maxGraphBankroll = startingBankroll
    FOR strategyID = 1 TO 2
        IF tracePointCount(strategyID) > 0 THEN
            FOR pointNumber = 0 TO tracePointCount(strategyID) - 1
                IF traceBankroll(strategyID, pointNumber) > maxGraphBankroll THEN
                    maxGraphBankroll = traceBankroll(strategyID, pointNumber)
                END IF
            NEXT
        END IF
    NEXT
    IF maxGraphBankroll < 1 THEN maxGraphBankroll = 1

    FOR pointNumber = 1 TO 3
        gridY = graphTop + CINT((graphBottom - graphTop) * pointNumber / 4)
        LINE (graphLeft, gridY)-(graphRight, gridY), 8
    NEXT
    COLOR 7, 0
    LOCATE 10, 2
    PRINT "Rs."; LTRIM$(STR$(maxGraphBankroll))
    LOCATE 23, 2
    PRINT "Rs.0"
    LOCATE 24, 31
    PRINT "BET NUMBER  (0 TO "; FormatInteger$(betsPerRun); ")"

    IF selectedStrategy = 1 OR selectedStrategy = 3 THEN
        CALL DrawTrace(1, 14, graphLeft, graphTop, graphRight, graphBottom, maxGraphBankroll, betsPerRun)
    END IF
    IF selectedStrategy = 2 OR selectedStrategy = 3 THEN
        CALL DrawTrace(2, 11, graphLeft, graphTop, graphRight, graphBottom, maxGraphBankroll, betsPerRun)
    END IF

    COLOR 15, 0
    LOCATE 26, 4
    PRINT "Representative path: the first run for each selected strategy."
    LOCATE 27, 4
    PRINT "Press any key for aggregate results, or Esc to exit."
END SUB

SUB DrawTrace (strategyID AS INTEGER, colorCode AS INTEGER, graphLeft AS INTEGER, graphTop AS INTEGER, graphRight AS INTEGER, graphBottom AS INTEGER, maxBankroll AS _INTEGER64, maxBets AS _INTEGER64)
    DIM pointNumber AS INTEGER
    DIM lastPoint AS INTEGER
    DIM previousX AS INTEGER
    DIM previousY AS INTEGER
    DIM currentX AS INTEGER
    DIM currentY AS INTEGER
    DIM maxY AS INTEGER
    DIM lastBetNumber AS _INTEGER64

    lastPoint = tracePointCount(strategyID) - 1
    IF lastPoint < 0 THEN EXIT SUB
    maxY = graphBottom - CINT(CDbl(traceBankroll(strategyID, 0)) / CDbl(maxBankroll) * (graphBottom - graphTop))
    previousX = graphLeft
    previousY = maxY

    FOR pointNumber = 1 TO lastPoint
        currentX = graphLeft + CINT(CDbl(traceBetNumber(strategyID, pointNumber)) / CDbl(maxBets) * (graphRight - graphLeft))
        currentY = graphBottom - CINT(CDbl(traceBankroll(strategyID, pointNumber)) / CDbl(maxBankroll) * (graphBottom - graphTop))
        LINE (previousX, previousY)-(currentX, currentY), colorCode
        previousX = currentX
        previousY = currentY
    NEXT

    lastBetNumber = traceBetNumber(strategyID, lastPoint)
    IF lastBetNumber < maxBets THEN
        LINE (previousX, previousY)-(graphRight, previousY), colorCode
    END IF
END SUB

SUB DrawResultsPage
    DIM totalFlatBets AS _INTEGER64
    DIM totalMartingaleBets AS _INTEGER64
    DIM flatAverageFinal AS DOUBLE
    DIM martingaleAverageFinal AS DOUBLE
    DIM flatBankruptcyRate AS DOUBLE
    DIM martingaleBankruptcyRate AS DOUBLE
    DIM expectedBaseNet AS DOUBLE
    DIM houseEdge AS DOUBLE
    DIM flatRuinAverage AS STRING
    DIM martingaleRuinAverage AS STRING
    DIM flatWinRateText AS STRING
    DIM martingaleWinRateText AS STRING

    SCREEN 12
    CLS
    COLOR 15, 0
    LINE (10, 10)-(630, 470), 8, B
    COLOR 11, 0
    LOCATE 2, 4
    PRINT "THE RUIN MACHINE  /  MONTE CARLO RESULTS"

    houseEdge = 1 - 2 * winProbability
    expectedBaseNet = CDbl(baseBet) * (2 * winProbability - 1)
    COLOR 15, 0
    LOCATE 4, 4
    PRINT "Win P "; FormatPercent$(winProbability); " | Loss P "; FormatPercent$(1 - winProbability); " | House edge "; FormatPercent$(houseEdge)
    LOCATE 5, 4
    PRINT "Expected net per "; FormatMoney$(CDbl(baseBet)); " base wager: "; FormatMoney$(expectedBaseNet)

    COLOR 14, 0
    IF selectedStrategy = 3 THEN
        LOCATE 7, 30
        PRINT "FLAT BET"
        COLOR 11, 0
        LOCATE 7, 54
        PRINT "MARTINGALE"
    ELSE
        LOCATE 7, 34
        PRINT StrategyName$(selectedStrategy)
    END IF

    totalFlatBets = totalWins(1) + totalLosses(1)
    totalMartingaleBets = totalWins(2) + totalLosses(2)
    flatAverageFinal = CDbl(sumFinalBankroll(1)) / CDbl(monteCarloRuns)
    martingaleAverageFinal = CDbl(sumFinalBankroll(2)) / CDbl(monteCarloRuns)
    flatBankruptcyRate = CDbl(bankruptedRuns(1)) / CDbl(monteCarloRuns)
    martingaleBankruptcyRate = CDbl(bankruptedRuns(2)) / CDbl(monteCarloRuns)
    flatWinRateText = "n/a"
    martingaleWinRateText = "n/a"
    IF totalFlatBets > 0 THEN flatWinRateText = FormatPercent$(CDbl(totalWins(1)) / CDbl(totalFlatBets))
    IF totalMartingaleBets > 0 THEN martingaleWinRateText = FormatPercent$(CDbl(totalWins(2)) / CDbl(totalMartingaleBets))

    flatRuinAverage = "n/a"
    martingaleRuinAverage = "n/a"
    IF bankruptedRuns(1) > 0 THEN
        flatRuinAverage = LTRIM$(STR$(INT(CDbl(sumBetsBeforeRuin(1)) / CDbl(bankruptedRuns(1)) * 10 + 0.5) / 10))
    END IF
    IF bankruptedRuns(2) > 0 THEN
        martingaleRuinAverage = LTRIM$(STR$(INT(CDbl(sumBetsBeforeRuin(2)) / CDbl(bankruptedRuns(2)) * 10 + 0.5) / 10))
    END IF

    CALL PrintResultRow(9, "Runs", FormatInteger$(monteCarloRuns), FormatInteger$(monteCarloRuns), selectedStrategy)
    CALL PrintResultRow(10, "Bankruptcy", FormatPercent$(flatBankruptcyRate), FormatPercent$(martingaleBankruptcyRate), selectedStrategy)
    CALL PrintResultRow(11, "Survival", FormatPercent$(1 - flatBankruptcyRate), FormatPercent$(1 - martingaleBankruptcyRate), selectedStrategy)
    CALL PrintResultRow(12, "Average final bankroll", FormatMoney$(flatAverageFinal), FormatMoney$(martingaleAverageFinal), selectedStrategy)
    CALL PrintResultRow(13, "Mean change vs start", FormatMoney$(flatAverageFinal - CDbl(startingBankroll)), FormatMoney$(martingaleAverageFinal - CDbl(startingBankroll)), selectedStrategy)
    CALL PrintResultRow(14, "Avg bets before ruin", flatRuinAverage, martingaleRuinAverage, selectedStrategy)
    CALL PrintResultRow(15, "Total wins", FormatInteger$(totalWins(1)), FormatInteger$(totalWins(2)), selectedStrategy)
    CALL PrintResultRow(16, "Total losses", FormatInteger$(totalLosses(1)), FormatInteger$(totalLosses(2)), selectedStrategy)
    CALL PrintResultRow(17, "Bets placed", FormatInteger$(totalFlatBets), FormatInteger$(totalMartingaleBets), selectedStrategy)
    CALL PrintResultRow(18, "Observed win rate", flatWinRateText, martingaleWinRateText, selectedStrategy)

    COLOR 7, 0
    LOCATE 21, 4
    PRINT "Bankruptcy means reaching zero or being unable to fund the next full bet."
    LOCATE 22, 4
    PRINT "Survival means completing all requested bets with a positive balance."
    LOCATE 23, 4
    PRINT "Average bets before ruin includes bankrupt runs only."
    LOCATE 25, 4
    PRINT "Theoretical EV is per fixed base wager. Final bankroll is a simulation mean."
    COLOR 15, 0
    LOCATE 28, 4
    PRINT "Press any key to close."
END SUB

SUB PrintResultRow (rowNumber AS INTEGER, labelText AS STRING, flatValue AS STRING, martingaleValue AS STRING, choice AS INTEGER)
    COLOR 15, 0
    LOCATE rowNumber, 4
    PRINT LEFT$(labelText + SPACE$(24), 24);
    IF choice = 3 THEN
        LOCATE rowNumber, 30
        PRINT LEFT$(flatValue + SPACE$(22), 22);
        LOCATE rowNumber, 54
        PRINT LEFT$(martingaleValue + SPACE$(22), 22);
    ELSEIF choice = 1 THEN
        LOCATE rowNumber, 34
        PRINT LEFT$(flatValue + SPACE$(42), 42);
    ELSE
        LOCATE rowNumber, 34
        PRINT LEFT$(martingaleValue + SPACE$(42), 42);
    END IF
END SUB

SUB RunSelfTests
    DIM failureCount AS INTEGER

    failureCount = 0
    captureTrace = 0
    allowProgress = 0
    monteCarloRuns = 1
    PRINT "Deterministic checks for the shared simulation routine"
    CALL AssertRun("Flat Bet: all wins", 1, 500, 50, 1, 3, 650, 3, 3, 0, 0, failureCount)
    CALL AssertRun("Flat Bet: stop before unaffordable wager", 1, 55, 20, 0, 5, 15, 2, 0, 2, -1, failureCount)
    CALL AssertRun("Martingale: doubles after losses", 2, 100, 20, 0, 5, 40, 2, 0, 2, -1, failureCount)
    CALL AssertRun("Martingale: resets after wins", 2, 100, 20, 1, 3, 160, 3, 3, 0, 0, failureCount)
    CALL AssertRun("No initial funds for base wager", 1, 10, 20, 0.5, 5, 10, 0, 0, 0, -1, failureCount)
    CALL AssertRun("Zero bankroll on final requested bet", 1, 20, 20, 0, 1, 0, 1, 0, 1, -1, failureCount)

    IF failureCount = 0 THEN
        PRINT "All 6 checks passed."
    ELSE
        PRINT failureCount; " check(s) failed."
    END IF
END SUB

SUB AssertRun (labelText AS STRING, strategyID AS INTEGER, initialBankroll AS _INTEGER64, baseBet AS _INTEGER64, winProbability AS DOUBLE, maxBets AS _INTEGER64, expectedBankroll AS _INTEGER64, expectedBets AS _INTEGER64, expectedWins AS _INTEGER64, expectedLosses AS _INTEGER64, expectedBankrupt AS INTEGER, failureCount AS INTEGER)
    DIM finalBankroll AS _INTEGER64
    DIM betsPlaced AS _INTEGER64
    DIM wins AS _INTEGER64
    DIM losses AS _INTEGER64
    DIM bankrupt AS INTEGER

    CALL SimulateOneRun(strategyID, initialBankroll, baseBet, winProbability, maxBets, finalBankroll, betsPlaced, wins, losses, bankrupt)
    IF finalBankroll = expectedBankroll AND betsPlaced = expectedBets AND wins = expectedWins AND losses = expectedLosses AND bankrupt = expectedBankrupt THEN
        PRINT "PASS: "; labelText
    ELSE
        failureCount = failureCount + 1
        PRINT "FAIL: "; labelText
        PRINT "  final/bets/wins/losses/bankrupt = "; FormatInteger$(finalBankroll); " / "; FormatInteger$(betsPlaced); " / "; FormatInteger$(wins); " / "; FormatInteger$(losses); " / "; bankrupt
    END IF
END SUB

FUNCTION StrategyName$ (strategyID AS INTEGER)
    IF strategyID = 1 THEN
        StrategyName$ = "FLAT BET"
    ELSE
        StrategyName$ = "MARTINGALE"
    END IF
END FUNCTION

FUNCTION FormatInteger$ (number AS _INTEGER64)
    FormatInteger$ = LTRIM$(STR$(number))
END FUNCTION

FUNCTION FormatMoney$ (amount AS DOUBLE)
    DIM absoluteAmount AS DOUBLE
    DIM wholeAmount AS _INTEGER64
    DIM cents AS INTEGER
    DIM signText AS STRING
    DIM centsText AS STRING

    signText = ""
    IF amount < 0 THEN signText = "-"
    absoluteAmount = ABS(amount)
    wholeAmount = INT(absoluteAmount)
    cents = INT((absoluteAmount - CDbl(wholeAmount)) * 100 + 0.5)
    IF cents >= 100 THEN
        wholeAmount = wholeAmount + 1
        cents = 0
    END IF
    centsText = LTRIM$(STR$(cents))
    IF LEN(centsText) < 2 THEN centsText = "0" + centsText
    FormatMoney$ = signText + "Rs." + FormatInteger$(wholeAmount) + "." + centsText
END FUNCTION

FUNCTION FormatPercent$ (fraction AS DOUBLE)
    DIM roundedPercent AS DOUBLE
    DIM signText AS STRING

    signText = ""
    IF fraction < 0 THEN signText = "-"
    roundedPercent = INT(ABS(fraction) * 1000 + 0.5) / 10
    FormatPercent$ = signText + LTRIM$(STR$(roundedPercent)) + "%"
END FUNCTION

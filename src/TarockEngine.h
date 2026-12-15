/*
    Copyright (C) 2026 smatkovi

    This file is part of harbour-tarock.

    harbour-tarock is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    harbour-tarock is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with harbour-tarock. If not, see <https://www.gnu.org/licenses/>.

    SPDX-License-Identifier: GPL-3.0-or-later
*/
#ifndef TAROCKENGINE_H
#define TAROCKENGINE_H

#include "LearnEngine.h"
#include "core/Ai.h"
#include "core/TarockCore.h"
#include "net/LanTable.h"

#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

// LearnEngine.h rather than a forward declaration on purpose: QML reads the
// `learn` property, and a property whose type is still incomplete when moc
// sees it has no metatype at runtime — tarockEngine.learn then arrives in QML
// as `undefined`, which silently switches off the whole learning mode.

// The QML facade of the rule core (docs/design.md §5). Seat 0 is always the
// local player; the others are computer players, and from M7 on people on
// other devices. The core itself never sleeps: animation phases decouple it
// from the table, a timer paces the computer moves, and a watchdog recovers a
// lost animation.
//
// Everything a seat must not see is filtered here, not in QML: hand() returns
// the local cards only, and seats() reports a partner as "unknown" until the
// called king falls.
class TarockEngine : public QObject
{
    Q_OBJECT

    // --- match and phase ----------------------------------------------------
    Q_PROPERTY(QObject* table READ tableObject CONSTANT)
    Q_PROPERTY(bool active READ active NOTIFY stateChanged)
    Q_PROPERTY(bool canResume READ canResume NOTIFY stateChanged)
    Q_PROPERTY(QString profileKey READ profileKey NOTIFY settingsChanged)
    Q_PROPERTY(QString profileName READ profileName NOTIFY settingsChanged)
    Q_PROPERTY(int players READ players NOTIFY stateChanged)
    Q_PROPERTY(int phase READ phase NOTIFY stateChanged)
    Q_PROPERTY(QString phaseName READ phaseName NOTIFY stateChanged)
    Q_PROPERTY(QString status READ status NOTIFY stateChanged)
    Q_PROPERTY(int actor READ actor NOTIFY stateChanged)
    Q_PROPERTY(bool myTurn READ myTurn NOTIFY stateChanged)
    Q_PROPERTY(int handNumber READ handNumber NOTIFY stateChanged)
    Q_PROPERTY(int handsPerMatch READ handsPerMatch NOTIFY settingsChanged)

    // --- the table ----------------------------------------------------------
    Q_PROPERTY(QVariantList seats READ seats NOTIFY stateChanged)
    Q_PROPERTY(QVariantList hand READ hand NOTIFY stateChanged)
    Q_PROPERTY(QVariantList trick READ trick NOTIFY stateChanged)
    Q_PROPERTY(QVariantList talonHalves READ talonHalves NOTIFY stateChanged)
    // Strohmandeln: je Sitz die drei Päckchen, jedes mit der Zahl der
    // verdeckten Karten und dem offen liegenden Deckblatt (strohmandeln.md
    // §4). Leer in jedem anderen Profil.
    Q_PROPERTY(QVariantList strawmen READ strawmen NOTIFY stateChanged)
    // Was jeder Sitz zuletzt aus seinen Strohmännern offen ins Blatt genommen
    // hat -- der Gegner muss es sehen (§4.2), also steht es am Tisch.
    Q_PROPERTY(QVariantList strawmenTaken READ strawmenTaken NOTIFY stateChanged)
    Q_PROPERTY(QVariantList discardTray READ discardTray NOTIFY stateChanged)
    Q_PROPERTY(int discardTarget READ discardTarget NOTIFY stateChanged)
    Q_PROPERTY(QVariantList openDiscards READ openDiscards NOTIFY stateChanged)
    Q_PROPERTY(int trickNumber READ trickNumber NOTIFY stateChanged)
    Q_PROPERTY(int tricksTotal READ tricksTotal NOTIFY stateChanged)

    // --- decisions ----------------------------------------------------------
    Q_PROPERTY(QVariantList options READ options NOTIFY stateChanged)
    Q_PROPERTY(QVariantList bonusOptions READ bonusOptions NOTIFY stateChanged)
    Q_PROPERTY(QVariantList kontraTargets READ kontraTargets NOTIFY stateChanged)
    Q_PROPERTY(QString contractName READ contractName NOTIFY stateChanged)
    Q_PROPERTY(QString calledCard READ calledCard NOTIFY stateChanged)
    Q_PROPERTY(int calledCardId READ calledCardId NOTIFY stateChanged)
    // The seat that took the trick now lying on the table, -1 while one is
    // still being played. The table highlights the winning card with it during
    // the pause, before the trick flies away.
    Q_PROPERTY(int trickWinner READ trickWinner NOTIFY stateChanged)

    // --- result -------------------------------------------------------------
    Q_PROPERTY(bool handOver READ handOver NOTIFY stateChanged)
    Q_PROPERTY(bool matchOver READ matchOver NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap ledger READ ledger NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap liveCount READ liveCount NOTIFY stateChanged)

    // --- learning mode ------------------------------------------------------
    // QML reaches the whole learning mode through this one object:
    // tarockEngine.learn.why(…), tarockEngine.learn.level, … (design.md §7.2).
    Q_PROPERTY(LearnEngine* learn READ learn CONSTANT)

    // --- presentation -------------------------------------------------------
    Q_PROPERTY(int visualPhase READ visualPhase NOTIFY visualPhaseChanged)
    Q_PROPERTY(bool paused READ paused WRITE setPaused NOTIFY pausedChanged)
    Q_PROPERTY(QString deck READ deck WRITE setDeck NOTIFY settingsChanged)
    Q_PROPERTY(int difficulty READ difficulty WRITE setDifficulty NOTIFY settingsChanged)
    Q_PROPERTY(bool animationsEnabled READ animationsEnabled WRITE setAnimationsEnabled NOTIFY settingsChanged)
    // Per cent of the normal duration: 100 is normal, 50 twice as fast.
    Q_PROPERTY(int animationSpeed READ animationSpeed WRITE setAnimationSpeed NOTIFY settingsChanged)
    // Der fertige Stich bleibt liegen, bis der Spieler weiterschaltet
    // (continueTrick), statt nach einer Pause von selbst zum Gewinner zu
    // fliegen; und der aufgedeckte Talon bleibt offen, bis er angetippt
    // wird. Beides voreingestellt an.
    Q_PROPERTY(bool waitAfterTrick READ waitAfterTrick WRITE setWaitAfterTrick NOTIFY settingsChanged)
    Q_PROPERTY(bool waitAfterReveal READ waitAfterReveal WRITE setWaitAfterReveal NOTIFY settingsChanged)
    // Messages on the table (a refused move, a passed lesson step) stay until
    // they are tapped instead of fading after a few seconds. On by default.
    Q_PROPERTY(bool waitAfterNotice READ waitAfterNotice WRITE setWaitAfterNotice NOTIFY settingsChanged)

public:
    enum VisualPhase { Idle = 0, CardFlight = 1, TrickPause = 2, TrickFlight = 3, Reveal = 4 };
    Q_ENUM(VisualPhase)

    explicit TarockEngine(QObject* parent = nullptr);
    ~TarockEngine() override;

    // --- commands -----------------------------------------------------------
    // --- Tisch über Netz oder Bluetooth (docs/design.md §8) ---------------
    // Der Gastgeber eröffnet, die Gäste treten bei, dann startet er die
    // Partie; freie Plätze spielt der Computer. Ein Gast schickt Wünsche und
    // bekommt nach jeder Änderung den Zustand, den sein Platz sehen darf.
    Q_INVOKABLE bool hostTable(const QString& profileKey, int players);
    Q_INVOKABLE void startTableMatch();
    Q_INVOKABLE void joinTable(const QString& address);
    Q_INVOKABLE void joinTableBluetooth(const QString& address);
    Q_INVOKABLE void leaveTable();

    Q_INVOKABLE void startMatch(const QString& profileKey, int players);
    Q_INVOKABLE void resume();
    Q_INVOKABLE void newMatch();
    Q_INVOKABLE void nextHand();
    // One action. `type` is the lower-case ActionType name ("bid", "pass",
    // "hold", "vorhand", "callking", "calltarock", "taketalon", "concede",
    // "discard", "confirmdiscard", "bonus", "kontra", "ready", "play").
    Q_INVOKABLE bool act(const QString& type, int a = -1, int b = -1);
    // The same, but a warning the table has already shown no longer stops it.
    Q_INVOKABLE bool actConfirmed(const QString& type, int a = -1, int b = -1);
    Q_INVOKABLE void completeCardAnimation();
    // Schaltet einen liegenden Stich weiter (Phase TrickPause -> TrickFlight);
    // mit waitAfterTrick der einzige Weg, sonst kürzt es die Pause ab.
    Q_INVOKABLE void continueTrick();
    Q_INVOKABLE void completeTrickAnimation();
    Q_INVOKABLE void completeReveal();

    Q_INVOKABLE QString cardLabel(int cardId) const;
    Q_INVOKABLE QString cardKey(int cardId) const;
    Q_INVOKABLE QString contractLabel(int contractId) const;
    Q_INVOKABLE QString bonusLabel(int bonusId) const;
    Q_INVOKABLE QVariantList lastTrick() const;
    // Every finished trick of the running hand, oldest first, for the trick
    // review: { number, leader, winner, cards: [{ id, seat, ... }] }. Stays
    // readable after the hand until the next one is dealt.
    Q_INVOKABLE QVariantList playedTricks() const;
    Q_INVOKABLE QStringList profileKeys() const;
    // Die Sitzzahlen, die dieses Regelprofil kennt: Königrufen vier und fünf,
    // das ungarische Blatt vier, Tapp-Tarock drei.
    Q_INVOKABLE QVariantList seatOptionsFor(const QString& profileKey) const;
    // Die Sitzzahl, mit der eine Partie unter diesen Regeln wirklich beginnt.
    Q_INVOKABLE int seatsFor(const QString& profileKey, int wanted) const;
    Q_INVOKABLE QString profileNameFor(const QString& key) const;

    // --- properties ---------------------------------------------------------
    // Der Tisch über Netz oder Bluetooth; die QML-Seite liest ihn direkt.
    QObject* tableObject() { return &m_table; }
    bool active() const { return m_active; }
    bool canResume() const { return m_hasSaved && !m_active; }
    QString profileKey() const;
    QString profileName() const;
    int players() const { return m_core.players(); }
    int phase() const { return static_cast<int>(m_core.phase()); }
    QString phaseName() const;
    QString status() const;
    int actor() const { return m_active ? m_core.actor() : -1; }
    bool myTurn() const;
    int handNumber() const { return m_core.handNumber() + 1; }
    int handsPerMatch() const { return m_handsPerMatch; }

    QVariantList seats() const;
    QVariantList hand() const;
    QVariantList trick() const;
    QVariantList talonHalves() const;
    QVariantList strawmen() const;
    QVariantList strawmenTaken() const;
    QVariantList discardTray() const;
    int discardTarget() const;
    QVariantList openDiscards() const;
    int trickNumber() const { return m_core.trickNumber(); }
    int tricksTotal() const;

    QVariantList options() const;
    QVariantList bonusOptions() const;
    QVariantList kontraTargets() const;
    QString contractName() const;
    QString calledCard() const;
    int calledCardId() const;
    int trickWinner() const;

    bool handOver() const { return m_active && m_core.handOver(); }
    bool matchOver() const;
    QVariantMap ledger() const;
    QVariantMap liveCount() const;

    int visualPhase() const { return static_cast<int>(m_visualPhase); }
    bool paused() const { return m_paused; }
    void setPaused(bool value);
    QString deck() const { return m_deck; }
    // Die Adresse des Kartenbildes im eingestellten Deck; leer, wenn es das
    // Bild nicht gibt -- dann zeichnet Card.qml die Karte wie bisher selbst.
    // cardId -1 ist die Rückseite.
    Q_INVOKABLE QString deckPath(int cardId) const;
    // Welche Decks liegen auf diesem Gerät? Immer "modern" (gezeichnet), dazu
    // jedes Deck aus assets/decks, das seine deck.json mitbringt.
    Q_INVOKABLE QStringList deckKeys() const;
    Q_INVOKABLE QString deckName(const QString& key) const;
    // Die Namen zu deckKeys(), in derselben Reihenfolge -- damit die
    // Einstellungsseiten kein JavaScript dafür brauchen (Qt 4.7).
    Q_INVOKABLE QStringList deckNames() const;
    void setDeck(const QString& value);
    int difficulty() const { return static_cast<int>(m_difficulty); }
    void setDifficulty(int value);
    bool animationsEnabled() const { return m_animationsEnabled; }
    void setAnimationsEnabled(bool value);
    int animationSpeed() const { return m_animationSpeed; }
    void setAnimationSpeed(int value);
    bool waitAfterTrick() const { return m_waitAfterTrick; }
    void setWaitAfterTrick(bool value);
    bool waitAfterReveal() const { return m_waitAfterReveal; }
    void setWaitAfterReveal(bool value);
    bool waitAfterNotice() const { return m_waitAfterNotice; }
    void setWaitAfterNotice(bool value);

    LearnEngine* learn() const { return m_learn; }

    // Test hook.
    const tarock::TarockCore& core() const { return m_core; }

    // --- hooks for the learning mode ----------------------------------------
    // The hint engine ranks with the very same player the opponents use.
    const tarock::AiPlayer& ai() const { return m_ai; }
    // A lesson installs a fixed deal and replays scripted moves; it is the
    // only writer besides the engine itself, and it drives the core directly,
    // without the animation pipeline (design.md §7.6).
    tarock::TarockCore& coreForLearning();
    // A lesson changed the core behind the engine's back: tell the table.
    void lessonStateChanged();

signals:
    void stateChanged();
    void settingsChanged();
    void visualPhaseChanged();
    void pausedChanged();
    void resetVisuals();
    void matchStarted();
    void handFinished();
    void cardAnimationRequested(int cardId, int seat);
    void trickAnimationRequested(int winnerSeat);
    void revealRequested(const QString& what);   // "talon", "skart"
    void actionRejected(const QVariantMap& reason);
    // Allowed, but it costs something. The table shows the sentence and asks
    // again; a confirmed repeat goes through actConfirmed().
    void actionWarned(const QVariantMap& reason, const QString& type, int a, int b);
    void speech(int seat, const QString& formula);

private:
    QVariantMap cardMap(tarock::Card card, bool legal = true) const;
    QVariantMap reasonMap(const tarock::Reason& reason) const;
    QString seatName(int seat) const;
    QString speechFor(const tarock::Action& action) const;
    bool seatIsComputer(int seat) const;
    // Schickt jedem Gast den Zustand, den sein Platz sehen darf.
    void publishViews();

    bool attempt(const QString& type, int a, int b, bool confirmed);
    bool perform(int seat, const tarock::Action& action);
    void setVisualPhase(VisualPhase phase);
    int trickPauseMs() const;
    void finishIdle();
    void scheduleComputer();

private slots:
    // Der Tisch über Netz oder Bluetooth.
    void onTableRequest(int seat, const QString& type, int a, int b);
    void onTableView(const QString& state, const QVariantList& schrift, const QVariantList& geld);
    void onTableMatchStarted(const QString& profileKey, int players, int seat);
    void onTableRefused(const QString& reason);
    void onTableClosed(const QString& reason);
    // Qt 4.7 connects by signature, so these cannot be lambdas or plain
    // methods. Qt 5 still connects to them by pointer.
    void runComputer();
    void onTrickPauseTimeout();
    void onWatchdogTimeout();

private:
    void loadSettings();
    void setAsideForGuest();
    void saveSettings();
    void persist();
    void clearSaved();

    tarock::TarockCore m_core;
    LanTable m_table;
    tarock::AiPlayer m_ai;
    LearnEngine* m_learn = nullptr;
    tarock::ProfileId m_profileId = tarock::ProfileId::AtKrOoe2023;
    tarock::Difficulty m_difficulty = tarock::Difficulty::Club;

    bool m_active = false;
    bool m_hasSaved = false;
    bool m_paused = false;
    // Gast: ein Wunsch ist unterwegs, der nächste Zustand steht noch aus.
    // Ohne das schickt ein hängengebliebener Finger denselben Wunsch hundert
    // Mal, und am Tisch käme er hundert Mal an.
    bool m_awaitingView = false;
    // Gastgeber: der Wunsch eines Gastes, der während einer Tischanimation
    // kam. Er wird nicht abgelehnt, sondern nachgeholt, sobald der Tisch
    // wieder still steht -- sonst fragt der Gast im Kreis.
    struct PendingRequest {
        int seat = -1;
        QString type;
        int a = -1;
        int b = -1;
    };
    QList<PendingRequest> m_pendingRequests;
    bool m_animationsEnabled = true;
    int m_animationSpeed = 100;
    bool m_waitAfterTrick = true;
    bool m_waitAfterReveal = true;
    bool m_waitAfterNotice = true;
    // Guest: a view that arrived while the table was still showing the
    // previous trick or the talon. It is applied once the table is idle, so
    // the finished trick does not vanish under the player's eyes.
    bool m_hasPendingView = false;
    QString m_pendingView;
    QVariantList m_pendingSchrift;
    QVariantList m_pendingGeld;
    // Guest: the first view of a match only sets the table up; only the
    // views after it are compared with the one before.
    bool m_guestHasView = false;
    int m_handsPerMatch = 4;         // one Radl at a table of four
    // Voreinstellung ist das historische Blatt; fehlt es auf dem Gerät,
    // zeichnet Card.qml die Karten wie bisher selbst.
    QString m_deck = QStringLiteral("iug1904");
    bool m_deckPicked = false;

    VisualPhase m_visualPhase = Idle;
    QTimer m_aiTimer;
    QTimer m_trickPauseTimer;
    QTimer m_watchdog;
    // The trick that is being flown away; kept so the table can still draw it.
    QVariantList m_flyingTrick;
    int m_flyingWinner = -1;
    // Running totals over the hands of the match, per seat.
    QVector<int> m_matchSchrift;
    QVector<int> m_matchGeld;
};

#endif // TAROCKENGINE_H

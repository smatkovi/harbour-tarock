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

    The hand of the local player as an overlapping fan (docs/design.md §6.2).
    Twelve tall cards have to fit the width of a portrait phone, so the cards
    overlap by between 38 % and 72 % of their width; from eleven cards on, the
    suits are set apart by one small padding, tarock first.

    Legality is always visible: a card the rules refuse is drawn dimmed and a
    tap on it does not play but shows its dimReason — the hook the learning
    mode of M6 turns into the "why not?" dialog.
*/
import QtQuick 2.6
import "."

Item {
    id: fan

    property var engine: null
    // One entry of tarockEngine.hand per card (docs/design.md §5):
    // { id, key, label, suit, power, legal, warn, bound, boundTrick,
    //   recommended, dimReason }
    property var cards: []
    // Ids that already lie in the discard tray; they stay in the fan, raised.
    property var chosenIds: ({})
    property bool discarding: false
    property bool interactive: true
    property string deck: "modern"
    property real cardRatio: 1.78
    property real maxCardHeight: Style.itemSizeLarge
    // The enlarged card shown above the fan while a finger rests on it.
    property real previewMaxHeight: Style.itemSizeLarge * 4

    // Touch: a short tap plays the card as before. A finger that stays or
    // slides along the fan shows the card under it large above the hand and
    // moves on with the finger; letting go after that plays nothing, so the
    // whole hand can be looked through. The table reads `touching` to keep
    // the page from swiping back meanwhile.
    property int touchIndex: -1
    property bool previewing: false
    readonly property bool touching: touchIndex >= 0
    // After the finger lifts, the enlarged card stays; tapping it plays (or
    // lays away) that card, tapping anywhere else closes it.
    property int previewIndex: -1
    readonly property bool previewOpen: previewIndex >= 0
    readonly property int shownIndex: previewing && touchIndex >= 0 ? touchIndex : previewIndex

    function closePreview() {
        previewIndex = -1
    }
    // function(reason) — set by the table, shows the "why not?" text.
    property var explain: null

    readonly property int count: cards ? cards.length : 0
    readonly property real cardWidth: {
        var room = Math.max(Style.itemSizeSmall, width - 2 * Style.paddingSmall)
        var byHeight = maxCardHeight / cardRatio
        if (count <= 1)
            return Math.min(room, byHeight)
        // Even at the tightest overlap the whole fan must fit the width.
        return Math.min(room / (1 + 0.28 * (count - 1)), byHeight)
    }
    readonly property real cardHeight: cardWidth * cardRatio
    // The x of every card, worked out once per change instead of per delegate.
    property var offsets: []

    implicitHeight: cardHeight + Style.paddingLarge

    function suitOf(index) {
        var card = cards[index]
        return card === undefined || card.suit === undefined ? -1 : card.suit
    }

    function relayout() {
        var result = []
        var total = count
        if (total <= 0) {
            offsets = result
            return
        }
        var groups = []
        var breaks = 0
        for (var i = 0; i < total; ++i) {
            if (i > 0 && fan.suitOf(i) !== fan.suitOf(i - 1))
                breaks++
            groups.push(breaks)
        }
        var card = cardWidth
        var room = Math.max(card, width - 2 * Style.paddingSmall)
        var gap = total > 10 ? Style.paddingSmall : 0
        var step = total > 1 ? (room - card - breaks * gap) / (total - 1) : 0
        if (step > card * 0.62)
            step = card * 0.62
        if (step < card * 0.28) {
            step = card * 0.28
            gap = 0
        }
        var used = card + (total - 1) * step + breaks * gap
        var start = (width - used) / 2
        for (i = 0; i < total; ++i)
            result.push(start + i * step + groups[i] * gap)
        offsets = result
    }

    // The reason as the table shows it: the worded map of the learning layer,
    // not the bare key (E_FOLLOW_TAROCK), which is only an id.
    function reasonFor(card) {
        if (engine !== null && engine.learn && engine.learn.whyCard)
            return engine.learn.whyCard(card.id)
        return card.dimReason
    }

    // The card whose visible strip lies under x: the later card covers the
    // earlier one, so the search runs from the top of the fan down.
    function indexAt(x) {
        if (count <= 0 || offsets.length < count)
            return -1
        if (x < offsets[0])
            return 0
        for (var i = count - 1; i >= 0; --i) {
            if (x >= offsets[i])
                return x < offsets[i] + cardWidth ? i : count - 1
        }
        return -1
    }

    function tap(card) {
        if (!interactive || engine === null)
            return
        if (card.legal === false) {
            if (explain)
                explain(fan.reasonFor(card))
            return
        }
        if (discarding)
            engine.act("discard", card.id)
        else
            engine.act("play", card.id)
    }

    onWidthChanged: fan.relayout()
    onCardsChanged: {
        fan.previewIndex = -1
        fan.relayout()
    }
    onCardWidthChanged: fan.relayout()
    Component.onCompleted: fan.relayout()

    Repeater {
        model: fan.cards

        Item {
            id: slot
            readonly property bool chosen: fan.chosenIds[modelData.id] === true
            width: fan.cardWidth
            height: fan.cardHeight
            x: index < fan.offsets.length ? fan.offsets[index] : 0
            y: fan.height - height - (index === fan.touchIndex || chosen ? Style.paddingLarge : 0)
            z: index === fan.touchIndex ? 100 : index
            opacity: modelData.dim === true ? 0.35 : 1.0

            Behavior on y {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }

            Card {
                anchors.fill: parent
                cardId: modelData.id
                deck: fan.deck
                faceUp: true
            }

            // Green for the move the learning mode recommends, amber for a
            // card that is allowed but gives a bonus away (§7.3, Severity
            // Warning); both stay dark until M6 fills them in.
            Rectangle {
                anchors.fill: parent
                visible: modelData.recommended === true || modelData.warn === true
                radius: Style.paddingSmall / 2
                color: "transparent"
                border.width: 2
                border.color: modelData.recommended === true ? "#7fd67f" : "#ffc266"
            }

            // A bird that is bound to a later trick carries the trick number.
            Rectangle {
                visible: modelData.bound === true
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: Style.paddingSmall / 2
                width: boundText.implicitWidth + Style.paddingSmall
                height: boundText.implicitHeight + Style.paddingSmall / 2
                radius: height / 2
                color: "#cc000000"

                Text {
                    id: boundText
                    anchors.centerIn: parent
                    font.pixelSize: Style.fontSizeTiny
                    color: Style.highlightColor
                    text: "⊘" + (modelData.boundTrick > 0 ? String(modelData.boundTrick) : "")
                }
            }

        }
    }

    MouseArea {
        id: touchArea
        anchors.fill: parent
        // Above the cards: each Card carries its own MouseArea, which would
        // take the press otherwise.
        z: 300
        // Neither the page stack (swipe back) nor the pull-down flickable
        // may take the finger away from the hand.
        preventStealing: true
        property real startX: 0
        property real startY: 0

        onPressed: {
            startX = mouse.x
            startY = mouse.y
            fan.previewing = false
            fan.previewIndex = -1
            fan.touchIndex = fan.indexAt(mouse.x)
        }
        onPositionChanged: {
            if (fan.touchIndex < 0)
                return
            if (!fan.previewing && (Math.abs(mouse.x - startX) > Style.paddingLarge
                                    || Math.abs(mouse.y - startY) > Style.paddingLarge))
                fan.previewing = true
            var i = fan.indexAt(Math.max(0, Math.min(fan.width - 1, mouse.x)))
            if (i >= 0)
                fan.touchIndex = i
        }
        onPressAndHold: {
            if (fan.touchIndex >= 0)
                fan.previewing = true
        }
        onReleased: {
            var i = fan.touchIndex
            var looked = fan.previewing
            fan.touchIndex = -1
            fan.previewing = false
            if (looked)
                fan.previewIndex = i
            else if (i >= 0 && i < fan.count)
                fan.tap(fan.cards[i])
        }
        onCanceled: {
            fan.touchIndex = -1
            fan.previewing = false
        }
    }

    // The card under the finger, large, above the hand. Full strength even
    // for a card that cannot be played now.
    Item {
        id: preview
        visible: fan.shownIndex >= 0 && fan.shownIndex < fan.count
        z: 200
        height: Math.min(fan.previewMaxHeight, fan.width * 0.55 * fan.cardRatio)
        width: height / fan.cardRatio
        y: -height - Style.paddingLarge * 2
        x: {
            if (!visible || fan.shownIndex >= fan.offsets.length)
                return 0
            var centre = fan.offsets[fan.shownIndex] + fan.cardWidth / 2
            return Math.max(0, Math.min(fan.width - width, centre - width / 2))
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -Style.paddingSmall / 2
            radius: Style.paddingSmall
            color: "#cc000000"
        }

        Card {
            anchors.fill: parent
            cardId: preview.visible ? fan.cards[fan.shownIndex].id : -1
            deck: fan.deck
            faceUp: true
        }

        // Once it stays, it says what a tap does.
        Rectangle {
            visible: fan.previewOpen
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: Style.paddingSmall
            width: hintText.implicitWidth + 2 * Style.paddingMedium
            height: hintText.implicitHeight + Style.paddingSmall
            radius: height / 2
            color: "#ee000000"

            Text {
                id: hintText
                anchors.centerIn: parent
                font.pixelSize: Style.fontSizeExtraSmall
                color: Style.highlightColor
                text: fan.discarding ? qsTr("Tap to lay it away") : qsTr("Tap to play")
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: fan.previewOpen
            onClicked: {
                var i = fan.previewIndex
                fan.previewIndex = -1
                if (i >= 0 && i < fan.count)
                    fan.tap(fan.cards[i])
            }
        }
    }
}

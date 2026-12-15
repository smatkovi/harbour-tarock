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

    The middle of the table: the cards of the running trick in a row, in the
    order they were played, each as large as a quarter of the width allows,
    with the name of the player under it. slot() and slotRotation() are public
    because the table flies its cards to exactly these points.

    While a card is in the air the table hides it here (hiddenIds) and the
    flying copy draws it; once the trick is decided the winning card is framed
    for a moment before the whole trick flies to its winner.
*/
import QtQuick 2.6
import "."

Item {
    id: area

    property var engine: null
    // tarockEngine.trick: one card map per seat that has played, with `seat`.
    property var cards: []
    // tarockEngine.seats, for the names under the cards.
    property var seats: []
    property int players: 4
    // The seat that took the trick, set by the table between the last card and
    // the trick flight; -1 while the trick is still open.
    property int winnerSeat: -1
    property var hiddenIds: ({})
    property string deck: "modern"
    property real cardRatio: 1.78
    property color feltColor: "#08492a"
    property color winnerColor: "#ffd27f"

    // At five the dealer sits out, so a trick never has more than four cards.
    readonly property int places: players >= 5 ? 4 : Math.max(2, players)
    readonly property real gap: Style.paddingSmall
    readonly property real labelHeight: Style.fontSizeTiny * 1.5
    readonly property real cardHeight: Math.max(0, Math.min(
        (width - (places - 1) * gap) / places * cardRatio,
        height - labelHeight - Style.paddingSmall))
    readonly property real cardWidth: cardHeight / cardRatio

    // The place of a seat's card: its position in the playing order, or the
    // next free one for the card that is just being played.
    function placeOf(seat) {
        for (var i = 0; i < cards.length; ++i) {
            if (cards[i].seat === seat)
                return i
        }
        return Math.min(cards.length, places - 1)
    }

    function slot(seat) {
        var used = places * cardWidth + (places - 1) * gap
        var left = (width - used) / 2
        var i = placeOf(seat)
        return Qt.point(left + i * (cardWidth + gap) + cardWidth / 2,
                        (height - labelHeight) / 2)
    }

    function slotRotation(seat) {
        return 0
    }

    function nameOf(seat) {
        if (seat >= 0 && seat < seats.length && seats[seat].name)
            return seats[seat].name
        return ""
    }

    // The felt the trick is played on.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: (parent.height - parent.labelHeight - height) / 2
        width: area.places * area.cardWidth + (area.places - 1) * area.gap + 2 * area.gap
        height: area.cardHeight + 2 * area.gap
        radius: Style.paddingSmall
        color: "transparent"
        border.color: area.feltColor
        border.width: Math.max(1, Style.paddingSmall / 2)
    }

    Repeater {
        model: area.cards

        Item {
            readonly property point place: area.slot(modelData.seat === undefined ? 0 : modelData.seat)
            readonly property bool won: area.winnerSeat >= 0 && area.winnerSeat === modelData.seat
            width: area.cardWidth
            height: area.cardHeight
            x: place.x - width / 2
            y: place.y - height / 2
            z: index
            opacity: area.hiddenIds[modelData.id] ? 0 : 1

            Rectangle {
                anchors.fill: parent
                anchors.margins: -Style.paddingSmall / 2
                visible: parent.won
                radius: Style.paddingSmall
                color: "#33ffffff"
                border.width: 2
                border.color: area.winnerColor
            }

            Card {
                anchors.fill: parent
                cardId: modelData.id
                deck: area.deck
                faceUp: true
            }

            Text {
                anchors.top: parent.bottom
                anchors.topMargin: Style.paddingSmall / 2
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width + area.gap
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.pixelSize: Style.fontSizeTiny
                font.bold: parent.won
                color: parent.won ? area.winnerColor : Style.secondaryColor
                text: area.nameOf(modelData.seat === undefined ? -1 : modelData.seat)
            }
        }
    }
}

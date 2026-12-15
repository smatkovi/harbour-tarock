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

    "What did the others play?" — every finished trick of the running hand,
    read from engine.playedTricks(): the cards in playing order, who played
    each of them, and who took the trick. Open during the hand from the bar
    at the bottom of the table and after it from the score sheet; the newest
    trick comes first, so the one that just went is on top.
*/
import QtQuick 2.6
import "."

Item {
    id: history

    property var engine: null
    // tarockEngine.seats, for the names.
    property var seats: []
    property string deck: "modern"
    property real cardRatio: 1.78
    property color panelColor: "#ff202020"
    property color shadeColor: "#99000000"
    property color winnerColor: "#ffd27f"

    property var tricks: []
    // Only the tricks the player took himself.
    property bool onlyMine: false
    property var shown: []

    visible: false
    z: 960

    function open() {
        var list = history.engine !== null && history.engine.playedTricks
                ? history.engine.playedTricks() : []
        // Newest first.
        var reversed = []
        for (var i = list.length - 1; i >= 0; --i)
            reversed.push(list[i])
        history.tricks = reversed
        history.refilter()
        history.visible = true
    }

    // Opens straight on the player's own tricks.
    function openMine() {
        history.onlyMine = true
        history.open()
    }

    function refilter() {
        var list = []
        for (var i = 0; i < history.tricks.length; ++i) {
            if (!history.onlyMine || history.tricks[i].winner === 0)
                list.push(history.tricks[i])
        }
        history.shown = list
    }

    onOnlyMineChanged: history.refilter()

    function close() {
        history.visible = false
        history.tricks = []
        history.shown = []
        history.onlyMine = false
    }

    function nameOf(seat) {
        if (seat >= 0 && seat < history.seats.length && history.seats[seat].name)
            return history.seats[seat].name
        return ""
    }

    MouseArea {
        anchors.fill: parent
        onClicked: history.close()
    }

    Rectangle {
        anchors.fill: parent
        color: history.shadeColor
    }

    Rectangle {
        id: sheet
        anchors.centerIn: parent
        width: parent.width - 2 * Style.paddingMedium
        height: Math.min(column.height + 2 * Style.paddingMedium,
                         parent.height - 2 * Style.paddingMedium)
        radius: Style.paddingSmall
        color: history.panelColor
        border.color: Style.highlightColor

        // Swallows the taps meant for the sheet itself.
        MouseArea { anchors.fill: parent }

        Flickable {
            anchors.fill: parent
            anchors.margins: Style.paddingMedium
            contentWidth: width
            contentHeight: column.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: column
                width: parent.width
                spacing: Style.paddingMedium

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Style.fontSizeSmall
                    color: Style.highlightColor
                    text: history.onlyMine ? qsTr("My tricks: %1").arg(history.shown.length)
                                           : qsTr("Tricks played")
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Style.paddingMedium

                    TableButton {
                        text: qsTr("All tricks")
                        opacity: history.onlyMine ? 0.6 : 1.0
                        onClicked: history.onlyMine = false
                    }

                    TableButton {
                        text: qsTr("My tricks")
                        opacity: history.onlyMine ? 1.0 : 0.6
                        onClicked: history.onlyMine = true
                    }
                }

                Text {
                    width: parent.width
                    visible: history.shown.length === 0
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    font.pixelSize: Style.fontSizeExtraSmall
                    color: Style.secondaryColor
                    text: history.onlyMine && history.tricks.length > 0
                          ? qsTr("You have not taken a trick yet.")
                          : qsTr("No trick has been finished yet.")
                }

                Repeater {
                    model: history.shown

                    Column {
                        id: trickColumn
                        width: column.width
                        spacing: Style.paddingSmall / 2

                        readonly property var trick: modelData
                        readonly property int shown: Math.max(4, trick.cards.length)
                        readonly property real cardWidth: Math.min(
                            (width - (shown - 1) * Style.paddingSmall) / shown,
                            width * 0.24)

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            font.pixelSize: Style.fontSizeExtraSmall
                            color: Style.primaryColor
                            text: trickColumn.trick.winner === 0
                                  ? qsTr("Trick %1 · yours").arg(trickColumn.trick.number)
                                  : qsTr("Trick %1 · taken by %2")
                                    .arg(trickColumn.trick.number)
                                    .arg(history.nameOf(trickColumn.trick.winner))
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: Style.paddingSmall

                            Repeater {
                                model: trickColumn.trick.cards

                                Column {
                                    spacing: Style.paddingSmall / 4
                                    readonly property bool won: modelData.seat === trickColumn.trick.winner

                                    Item {
                                        width: trickColumn.cardWidth
                                        height: width * history.cardRatio

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: -Style.paddingSmall / 3
                                            visible: parent.parent.won
                                            radius: Style.paddingSmall / 2
                                            color: "transparent"
                                            border.width: 2
                                            border.color: history.winnerColor
                                        }

                                        Card {
                                            anchors.fill: parent
                                            cardId: modelData.id
                                            deck: history.deck
                                            faceUp: true
                                        }
                                    }

                                    Text {
                                        width: trickColumn.cardWidth
                                        horizontalAlignment: Text.AlignHCenter
                                        // "Computer 1" breaks into two lines
                                        // rather than losing its number.
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                        font.pixelSize: Style.fontSizeTiny
                                        font.bold: parent.won
                                        color: parent.won ? history.winnerColor : Style.secondaryColor
                                        text: history.nameOf(modelData.seat)
                                    }
                                }
                            }
                        }
                    }
                }

                TableButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Close")
                    onClicked: history.close()
                }
            }
        }
    }
}

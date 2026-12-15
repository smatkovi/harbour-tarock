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

    The bidding band (docs/design.md §6.3): one chip per entry of
    tarockEngine.options, in the order the engine offers them, grouped by the
    option's `group` — "weiter" and "halten" stand apart from the games, the
    Hungarian jump bids apart again. The label is the spoken formula, so the
    player learns the table talk while he bids.

    A chip the engine marked as not reachable is not disabled but dimmed: a tap
    on it explains why instead of doing nothing (§7.3). With many games the row
    scrolls sideways; the band never grows taller than one row of chips.
*/
import QtQuick 1.1
import "."

Item {
    id: bar

    property variant engine: null
    // { type, a, b, label, speech, group, enabled, reasonKey, hint, hintText }
    property variant options: []
    // The formula the seat at turn spoke last, above the row.
    property string headline: ""
    property color panelColor: "#ff202020"
    // function(option) — set by the table, shows why an option is barred.
    signal explain(variant a1)
    property variant groups: []

    // Room the table gives the bar; past it the choices scroll.
    property real maxHeight: Style.itemSizeLarge * 3

    implicitHeight: column.height

    // The engine's group keys are ids, not words: the heading is looked up
    // here, and a key without a heading shows none rather than the raw id.
    function groupTitle(name) {
        switch (name) {
        case "bid": return qsTr("Games")
        case "call": return qsTr("Call")
        case "talon": return qsTr("Talon")
        case "discard": return qsTr("Lay away")
        case "announce": return qsTr("Announcements")
        case "holding": return qsTr("In the hand")
        case "course": return qsTr("Course of play")
        case "target": return qsTr("Targets")
        case "kontra": return qsTr("Kontra")
        }
        return ""
    }

    function leading(items) {
        var n = 0
        while (n < items.length && (items[n].type === "pass" || items[n].type === "hold"))
            n++
        return n
    }

    function regroup() {
        var result = []
        var seen = ({})
        for (var i = 0; i < options.length; ++i) {
            var option = options[i]
            var name = option.group === undefined || option.group === null ? "" : String(option.group)
            var key = "g:" + name
            if (seen[key] === undefined) {
                seen[key] = result.length
                result.push({ "name": name, "items": [] })
            }
            // "gut" / "Weiter" and "ich halte" lead their group, so the
            // answer given most often never sits below the fold.
            if (option.type === "pass" || option.type === "hold")
                result[seen[key]].items.splice(bar.leading(result[seen[key]].items), 0, option)
            else
                result[seen[key]].items.push(option)
        }
        groups = result
    }

    function labelOf(option) {
        if (option.speech)
            return option.speech
        return option.label ? option.label : ""
    }

    function choose(option) {
        if (option.enabled === false) {
            if (explain)
                explain(option)
            return
        }
        if (engine === null)
            return
        engine.act(option.type, option.a === undefined ? -1 : option.a,
                   option.b === undefined ? -1 : option.b)
    }

    onOptionsChanged: bar.regroup()
    Component.onCompleted: bar.regroup()

    Column {
        id: column
        width: parent.width
        spacing: Style.paddingSmall

        Text {
            id: headlineText
            width: parent.width
            visible: bar.headline !== ""
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.pixelSize: Style.fontSizeTiny
            color: Style.secondaryHighlightColor
            text: bar.headline
        }

        // The choices wrap onto further lines instead of scrolling sideways:
        // an option outside the screen is one nobody finds. Only when the
        // table has no room left does the block scroll, downwards.
        Flickable {
            width: parent.width
            height: Math.max(0, Math.min(groupColumn.height,
                                         bar.maxHeight - (headlineText.visible
                                                          ? headlineText.height + column.spacing : 0)))
            contentWidth: width
            contentHeight: groupColumn.height
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: groupColumn
                width: parent.width
                spacing: Style.paddingSmall

                Repeater {
                    model: bar.groups

                    Column {
                        x: Style.paddingMedium
                        width: groupColumn.width - 2 * Style.paddingMedium
                        spacing: 0

                        Text {
                            visible: bar.groupTitle(modelData.name) !== ""
                            font.pixelSize: Style.fontSizeTiny
                            color: Style.secondaryColor
                            text: bar.groupTitle(modelData.name)
                        }

                        Flow {
                            width: parent.width
                            spacing: Style.paddingSmall

                            Repeater {
                                model: modelData.items

                                TableButton {
                                    text: bar.labelOf(modelData)
                                    opacity: modelData.enabled === false ? 0.4 : 1.0
                                    onClicked: bar.choose(modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

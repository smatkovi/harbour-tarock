import QtQuick
import QtQuick.Controls

// The button the shared table uses for bids, announcements and the talon;
// the counterpart of sailfish/TableButton.qml.
Button {
    font.pixelSize: Theme.fontSizeSmall
    // Little side padding: four of them share the bar below the hand.
    leftPadding: Theme.paddingSmall
    rightPadding: Theme.paddingSmall
}

/*
    SPDX-FileCopyrightText: 2026 Custom Kickoff Folders Extension
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: root

    // Array of up to 4 QIcon / icon-name values
    property var icons: []
    property bool selected: false
    property bool isDropTarget: false

    readonly property int tileSize: Math.min(width, height)
    readonly property int pad: Math.max(1, Math.round(tileSize * 0.05))
    readonly property int gap: Math.max(1, Math.round(tileSize * 0.04))
    readonly property int cellSize: Math.max(6, Math.floor((tileSize - 2 * pad - gap) / 2))
    readonly property int twoSpan: cellSize * 2 + gap
    readonly property int originX: Math.round((tileSize - twoSpan) / 2)
    readonly property int originY: Math.round((tileSize - twoSpan) / 2)
    readonly property int centerX: Math.round((tileSize - cellSize) / 2)
    readonly property int centerY: Math.round((tileSize - cellSize) / 2)
    readonly property int iconCount: icons ? Math.min(4, icons.length) : 0

    Rectangle {
        id: tileBg
        width: root.tileSize
        height: root.tileSize
        anchors.centerIn: parent
        radius: Math.max(4, Math.round(root.tileSize * 0.20))

        color: root.isDropTarget
            ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.26)
            : (root.selected
                ? Qt.rgba(Kirigami.Theme.highlightedTextColor.r, Kirigami.Theme.highlightedTextColor.g, Kirigami.Theme.highlightedTextColor.b, 0.18)
                : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.09))

        border.width: root.isDropTarget ? 2 : 1
        border.color: root.isDropTarget
            ? Kirigami.Theme.highlightColor
            : (root.selected
                ? Qt.rgba(Kirigami.Theme.highlightedTextColor.r, Kirigami.Theme.highlightedTextColor.g, Kirigami.Theme.highlightedTextColor.b, 0.35)
                : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.18))

        scale: root.isDropTarget ? 1.07 : 1.0
        Behavior on scale {
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.OutCubic
            }
        }

        // Empty folder placeholder
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.max(10, Math.round(root.tileSize * 0.52))
            height: width
            visible: root.iconCount === 0
            source: "folder"
            opacity: 0.65
            animated: false
            selected: root.selected
        }

        // Mini-icons (1..4) always at uniform 2x2 quarter size
        Repeater {
            model: root.iconCount

            Kirigami.Icon {
                id: miniIcon
                required property int index

                width: root.cellSize
                height: root.cellSize
                animated: false
                selected: root.selected
                roundToIconSize: false
                source: root.icons[index] ?? "application-x-executable"

                x: {
                    if (root.iconCount === 1) {
                        return root.centerX;
                    }
                    if (root.iconCount === 2) {
                        return index === 0 ? root.originX : (root.originX + root.cellSize + root.gap);
                    }
                    if (root.iconCount === 3 && index === 2) {
                        // Symmetrical: 2 on top, 1 centered on bottom
                        return root.centerX;
                    }
                    return (index % 2 === 0) ? root.originX : (root.originX + root.cellSize + root.gap);
                }

                y: {
                    if (root.iconCount === 1 || root.iconCount === 2) {
                        return root.centerY;
                    }
                    return (index < 2) ? root.originY : (root.originY + root.cellSize + root.gap);
                }
            }
        }
    }
}

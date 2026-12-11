/*
    SPDX-FileCopyrightText: 2026 Custom Kickoff Folders Extension
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

FocusScope {
    id: root

    readonly property bool isOpen: kickoff.folderManager.isFolderOpen
    readonly property string folderId: kickoff.folderManager.openFolderId
    readonly property string folderName: kickoff.folderManager.openFolderName

    property bool editingTitle: false
    onEditingTitleChanged: kickoff.folderManager.isEditingFolderTitle = editingTitle
    property int insertBeforeIndex: -1
    property real indicatorX: 0
    property real indicatorY: 0
    property bool showInsertIndicator: false
    property bool backdropDropActive: false

    visible: isOpen || opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    enabled: isOpen

    Behavior on opacity {
        NumberAnimation {
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.OutCubic
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            editingTitle = false;
            clearInsertIndicator();
            root.forceActiveFocus(Qt.PopupFocusReason);
            if (kickoff.folderManager.focusRenameOnOpen) {
                startEditingTitle();
            }
        } else {
            editingTitle = false;
            clearInsertIndicator();
            backdropDropActive = false;
        }
    }

    Connections {
        target: kickoff
        function onExpandedChanged() {
            if (!kickoff.expanded) {
                kickoff.folderManager.closeFolder();
            }
        }
    }

    Connections {
        target: kickoff.folderManager
        function onCommitTitleRequested() {
            if (root.editingTitle) {
                root.commitTitleEdit();
            }
        }
    }

    function startEditingTitle(): void {
        titleEdit.text = root.folderName;
        root.editingTitle = true;
        Qt.callLater(() => {
            titleEdit.forceActiveFocus();
            titleEdit.selectAll();
        });
    }

    function commitTitleEdit(): void {
        if (!root.editingTitle) {
            return;
        }
        const trimmed = titleEdit.text.trim();
        if (trimmed.length > 0 && trimmed !== root.folderName) {
            kickoff.folderManager.renameFolder(root.folderId, trimmed);
        }
        root.editingTitle = false;
        folderGrid.forceActiveFocus();
    }

    function cancelTitleEdit(): void {
        root.editingTitle = false;
        folderGrid.forceActiveFocus();
    }

    function clearInsertIndicator(): void {
        root.insertBeforeIndex = -1;
        root.showInsertIndicator = false;
    }

    Keys.onEscapePressed: event => {
        if (root.editingTitle) {
            root.cancelTitleEdit();
        } else {
            kickoff.folderManager.closeFolder();
        }
        event.accepted = true;
    }

    // Dimmed backdrop
    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.38)

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: {
                if (root.editingTitle) {
                    root.commitTitleEdit();
                } else {
                    kickoff.folderManager.closeFolder();
                }
            }
        }

        // Dropping an app from inside the open folder onto the dimmed backdrop extracts it back to Favorites root
        DropArea {
            id: extractDropArea
            anchors.fill: parent
            enabled: root.isOpen && Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable

            property string cachedFavId: ""

            function getExtractableFavId(drag): string {
                if (drag.source === kickoff.dragSource
                    && kickoff.dragSource.sourceItem !== null
                    && !kickoff.dragSource.isFolderItem
                    && kickoff.dragSource.draggedFromFolderId === root.folderId
                    && kickoff.dragSource.draggedFavoriteId.length > 0) {
                    cachedFavId = kickoff.dragSource.draggedFavoriteId;
                    return cachedFavId;
                }
                if (drag.formats && drag.formats.indexOf("application/x-kickoff-drag") !== -1) {
                    try {
                        const p = JSON.parse(drag.getDataAsString("application/x-kickoff-drag"));
                        if (!p.isFolder && p.fromFolderId === root.folderId && p.favoriteId) {
                            cachedFavId = p.favoriteId;
                            return cachedFavId;
                        }
                    } catch (e) {}
                }
                return cachedFavId;
            }

            onEntered: drag => {
                cachedFavId = "";
                if (getExtractableFavId(drag).length > 0) {
                    root.backdropDropActive = true;
                    drag.accept(Qt.MoveAction);
                } else {
                    drag.accepted = false;
                }
            }
            onPositionChanged: drag => {
                if (getExtractableFavId(drag).length > 0) {
                    root.backdropDropActive = true;
                    drag.accept(Qt.MoveAction);
                }
            }
            onExited: {
                cachedFavId = "";
                root.backdropDropActive = false;
            }
            onDropped: drag => {
                const favId = getExtractableFavId(drag);
                cachedFavId = "";
                root.backdropDropActive = false;
                if (favId.length > 0) {
                    kickoff.folderManager.removeAppFromFolder(favId, root.folderId);
                    drag.accept(Qt.MoveAction);
                }
            }
        }
    }

    // Pill hint at bottom when dragging an app out of the card to extract it
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Kirigami.Units.largeSpacing * 2
        z: 3
        visible: root.backdropDropActive
        height: extractHintLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
        width: extractHintLabel.implicitWidth + Kirigami.Units.largeSpacing * 3
        radius: height / 2
        color: Kirigami.Theme.backgroundColor
        border.width: 2
        border.color: Kirigami.Theme.highlightColor

        PC3.Label {
            id: extractHintLabel
            anchors.centerIn: parent
            text: kickoff.folderManager.tr("Відпустіть, щоб вийняти з папки", "Drop to remove from folder")
            font.bold: true
        }
    }

    // Centered popup folder card
    Kirigami.ShadowedRectangle {
        id: card

        readonly property real cellSize: KickoffSingleton.gridCellSize
        readonly property real cardMargins: Kirigami.Units.largeSpacing
        readonly property int cols: Math.max(2, Math.min(3, Math.floor((root.width - Kirigami.Units.gridUnit * 2 - cardMargins * 2) / cellSize)))
        readonly property int appCount: kickoff.folderManager.openFolderAppsModel.count
        readonly property int neededRows: Math.max(1, Math.ceil(appCount / cols))
        readonly property real headerHeight: Kirigami.Units.gridUnit * 2
        readonly property real chromeHeight: headerHeight + 1 + cardMargins * 2 + Kirigami.Units.smallSpacing * 2
        readonly property real maxGridHeight: Math.max(cellSize, root.height - Kirigami.Units.gridUnit * 2 - chromeHeight)
        readonly property real desiredGridHeight: Math.min(neededRows * cellSize, maxGridHeight)

        anchors.centerIn: parent
        z: 2
        width: Math.min(root.width - Kirigami.Units.gridUnit, cols * cellSize + cardMargins * 2 + (folderScrollBar.visible ? folderScrollBar.implicitWidth : 0))
        height: Math.min(root.height - Kirigami.Units.gridUnit, desiredGridHeight + chromeHeight)

        radius: Kirigami.Units.cornerRadius * 2
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.18)

        shadow.size: 24
        shadow.yOffset: 6
        shadow.color: Qt.rgba(0, 0, 0, 0.35)

        scale: root.isOpen ? 1.0 : 0.94
        Behavior on scale {
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.OutCubic
            }
        }

        // Prevent clicks inside the card from closing via backdrop
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: {
                if (root.editingTitle) {
                    root.commitTitleEdit();
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: card.cardMargins
            spacing: Kirigami.Units.smallSpacing

            // Header row: centered editable title + menu/close buttons
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: card.headerHeight
                Layout.minimumHeight: card.headerHeight
                Layout.maximumHeight: card.headerHeight
                spacing: Kirigami.Units.smallSpacing

                // Left spacer to keep title centered visually
                Item {
                    Layout.preferredWidth: rightButtons.implicitWidth
                    Layout.fillHeight: true
                }

                // Centered title / inline rename field
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    MouseArea {
                        id: titleMouseArea
                        anchors.centerIn: parent
                        width: Math.min(parent.width, titleRow.implicitWidth + Kirigami.Units.largeSpacing * 2)
                        height: parent.height
                        visible: !root.editingTitle
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.startEditingTitle()

                        Rectangle {
                            anchors.fill: parent
                            radius: Kirigami.Units.cornerRadius
                            color: titleMouseArea.containsMouse
                                ? Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.08)
                                : "transparent"
                        }

                        RowLayout {
                            id: titleRow
                            anchors.centerIn: parent
                            width: Math.min(parent.width - Kirigami.Units.smallSpacing * 2, implicitWidth)
                            spacing: Kirigami.Units.smallSpacing

                            Kirigami.Heading {
                                Layout.fillWidth: true
                                level: 3
                                text: root.folderName
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                            }

                            Kirigami.Icon {
                                implicitWidth: Kirigami.Units.iconSizes.small
                                implicitHeight: Kirigami.Units.iconSizes.small
                                source: "edit-rename"
                                opacity: titleMouseArea.containsMouse ? 0.9 : 0.45
                            }
                        }

                        PC3.ToolTip.text: kickoff.folderManager.tr("Натисніть, щоб перейменувати папку", "Click to rename folder")
                        PC3.ToolTip.visible: titleMouseArea.containsMouse
                        PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }

                    PC3.TextField {
                        id: titleEdit
                        anchors.centerIn: parent
                        width: Math.min(parent.width, Kirigami.Units.gridUnit * 14)
                        visible: root.editingTitle
                        horizontalAlignment: Text.AlignHCenter
                        placeholderText: kickoff.folderManager.tr("Назва папки", "Folder name")
                        onAccepted: root.commitTitleEdit()
                        Keys.onEscapePressed: event => {
                            root.cancelTitleEdit();
                            event.accepted = true;
                        }
                    }
                }

                // Right action buttons: folder menu + close
                RowLayout {
                    id: rightButtons
                    Layout.fillHeight: false
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    PC3.ToolButton {
                        id: folderMenuBtn
                        icon.name: "overflow-menu"
                        flat: true
                        Accessible.name: kickoff.folderManager.tr("Дії з папкою", "Folder options")
                        PC3.ToolTip.text: Accessible.name
                        PC3.ToolTip.visible: hovered
                        onClicked: {
                            const actions = kickoff.folderManager.buildContextActionsForFolder(root.folderId);
                            ActionMenu.plasmoid = kickoff;
                            ActionMenu.menu.visualParent = folderMenuBtn;
                            ActionMenu.actionList = actions;
                            ActionMenu.menu.openRelative();
                        }
                    }

                    PC3.ToolButton {
                        icon.name: "window-close-symbolic"
                        flat: true
                        Accessible.name: kickoff.folderManager.tr("Закрити", "Close")
                        PC3.ToolTip.text: Accessible.name
                        PC3.ToolTip.visible: hovered
                        onClicked: kickoff.folderManager.closeFolder()
                    }
                }
            }

            // Subtle divider line
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 1
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.10)
            }

            // Grid of apps inside the folder
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: card.cellSize
                clip: true

                GridView {
                    id: folderGrid
                    anchors.fill: parent
                    anchors.rightMargin: folderScrollBar.visible ? folderScrollBar.implicitWidth : 0

                    property bool movedWithKeyboard: false
                    property bool movedWithWheel: false

                    readonly property int columns: Math.max(1, Math.floor(width / cellWidth))

                    cellWidth: KickoffSingleton.gridCellSize
                    cellHeight: KickoffSingleton.gridCellSize
                    model: kickoff.folderManager.openFolderAppsModel
                    boundsBehavior: Flickable.StopAtBounds
                    pixelAligned: true
                    reuseItems: false
                    currentIndex: count > 0 ? 0 : -1

                    delegate: FavoritesFolderGridDelegate {
                        width: folderGrid.cellWidth
                        parentFolderId: root.folderId
                    }

                    move: Transition {
                        NumberAnimation {
                            duration: Kirigami.Units.shortDuration
                            properties: "x, y"
                            easing.type: Easing.OutCubic
                        }
                    }
                    moveDisplaced: Transition {
                        NumberAnimation {
                            duration: Kirigami.Units.shortDuration
                            properties: "x, y"
                            easing.type: Easing.OutCubic
                        }
                    }

                    PC3.ScrollBar.vertical: PC3.ScrollBar {
                        id: folderScrollBar
                        parent: folderGrid.parent
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                    }

                    Kirigami.WheelHandler {
                        target: folderGrid
                        filterMouseEvents: true
                        verticalStepSize: 20 * Qt.styleHints.wheelScrollLines
                    }

                    // Reorder insertion bar inside folder
                    Rectangle {
                        parent: folderGrid.contentItem
                        z: 10
                        visible: root.showInsertIndicator
                        width: 3
                        height: Math.max(24, folderGrid.cellHeight - Kirigami.Units.largeSpacing)
                        radius: 2
                        color: Kirigami.Theme.highlightColor
                        x: root.indicatorX - width / 2
                        y: root.indicatorY + (folderGrid.cellHeight - height) / 2
                    }
                }

                // Empty folder message
                PC3.Label {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.largeSpacing * 2
                    visible: folderGrid.count === 0
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    opacity: 0.65
                    text: kickoff.folderManager.tr(
                        "Папка порожня.\nДодайте програми перетягуванням на плитку папки або через ПКМ → «Додати в папку».",
                        "Folder is empty.\nDrag apps onto the folder tile or right-click an app → \"Add to Folder\"."
                    )
                }

                // Reorder DropArea inside the folder card
                DropArea {
                    id: folderDropArea
                    anchors.fill: parent
                    z: 5
                    enabled: root.isOpen && Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable

                    function computeFolderInsert(dragX: real, dragY: real, fromIndex: int): void {
                        const pos = folderDropArea.mapToItem(folderGrid.contentItem, dragX, dragY);
                        const count = folderGrid.count;
                        const cols = Math.max(1, folderGrid.columns);
                        if (count === 0) {
                            root.clearInsertIndicator();
                            return;
                        }
                        const cellW = folderGrid.cellWidth;
                        const cellH = folderGrid.cellHeight;
                        const idx = folderGrid.indexAt(pos.x, pos.y);
                        if (idx >= 0 && idx < count) {
                            const item = folderGrid.itemAtIndex(idx);
                            const localX = item ? (pos.x - item.x) : (pos.x % cellW);
                            const relX = cellW > 0 ? (localX / cellW) : 0.5;
                            const insertBefore = relX < 0.5 ? idx : (idx + 1);
                            root.insertBeforeIndex = insertBefore;
                            if (fromIndex >= 0 && (insertBefore === fromIndex || insertBefore === fromIndex + 1)) {
                                root.showInsertIndicator = false;
                                return;
                            }
                            const barRow = Math.floor(idx / cols);
                            const barCol = (idx % cols) + (relX < 0.5 ? 0 : 1);
                            root.indicatorX = barCol * cellW;
                            root.indicatorY = barRow * cellH;
                            root.showInsertIndicator = true;
                            return;
                        }
                        root.insertBeforeIndex = count;
                        if (fromIndex >= 0 && fromIndex === count - 1) {
                            root.showInsertIndicator = false;
                            return;
                        }
                        const lastIdx = count - 1;
                        root.indicatorX = ((lastIdx % cols) + 1) * cellW;
                        root.indicatorY = Math.floor(lastIdx / cols) * cellH;
                        root.showInsertIndicator = true;
                    }

                    property var cachedDrag: null

                    function getFolderDrag(drag): var {
                        if (drag.source === kickoff.dragSource && kickoff.dragSource.sourceItem !== null && !kickoff.dragSource.isFolderItem) {
                            const info = {
                                sameFolder: kickoff.dragSource.draggedFromFolderId === root.folderId,
                                fromIdx: kickoff.dragSource.draggedIndex,
                            };
                            cachedDrag = info;
                            return info;
                        }
                        if (drag.formats && drag.formats.indexOf("application/x-kickoff-drag") !== -1) {
                            try {
                                const p = JSON.parse(drag.getDataAsString("application/x-kickoff-drag"));
                                if (!p.isFolder) {
                                    const info = {
                                        sameFolder: p.fromFolderId === root.folderId,
                                        fromIdx: p.fromIndex ?? -1,
                                    };
                                    cachedDrag = info;
                                    return info;
                                }
                            } catch (e) {}
                        }
                        return cachedDrag;
                    }

                    function handleDrag(drag): void {
                        root.backdropDropActive = false;
                        const info = getFolderDrag(drag);
                        if (info) {
                            computeFolderInsert(drag.x, drag.y, info.sameFolder ? info.fromIdx : -1);
                            drag.accept(Qt.MoveAction);
                        } else {
                            drag.accepted = false;
                        }
                    }

                    onEntered: drag => {
                        cachedDrag = null;
                        handleDrag(drag);
                    }
                    onPositionChanged: drag => handleDrag(drag)
                    onExited: {
                        cachedDrag = null;
                        root.clearInsertIndicator();
                    }
                    onDropped: drag => {
                        const insertBefore = root.insertBeforeIndex;
                        const info = getFolderDrag(drag);
                        cachedDrag = null;
                        root.clearInsertIndicator();
                        root.backdropDropActive = false;

                        if (info && info.sameFolder && info.fromIdx >= 0 && insertBefore >= 0) {
                            const toIdx = info.fromIdx < insertBefore ? (insertBefore - 1) : insertBefore;
                            if (toIdx !== info.fromIdx && toIdx >= 0 && toIdx < kickoff.folderManager.openFolderAppsModel.count) {
                                kickoff.folderManager.moveFolderApp(root.folderId, info.fromIdx, toIdx);
                                folderGrid.currentIndex = toIdx;
                            }
                            drag.accept(Qt.MoveAction);
                        }
                    }
                }
            }
        }
    }
}

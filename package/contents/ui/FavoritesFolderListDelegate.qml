/*
    SPDX-FileCopyrightText: 2026 Custom Kickoff Folders Extension
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "code/tools.js" as Tools

T.ItemDelegate {
    id: root

    required property int index
    required property var model

    readonly property bool isFolder: (model && model.isFolder === true)
    readonly property string itemId: (model && model.itemId !== undefined && model.itemId !== null) ? String(model.itemId) : ""
    readonly property string folderId: (model && model.folderId !== undefined && model.folderId !== null) ? String(model.folderId) : ""
    readonly property string folderName: (model && model.folderName !== undefined && model.folderName !== null) ? String(model.folderName) : ""
    readonly property string favoriteId: (model && model.favoriteId !== undefined && model.favoriteId !== null) ? String(model.favoriteId) : ""
    property string parentFolderId: ""

    property bool isMergeTarget: false
    property bool removalPlaceholderActive: false
    property bool compact: Plasmoid.configuration.compactMode

    readonly property Flickable view: ListView.view
    readonly property bool isCategoryListItem: false
    readonly property bool isSeparator: false
    readonly property bool isSearchResult: false

    readonly property var appInfo: !isFolder && favoriteId.length > 0
        ? kickoff.folderManager.getAppInfo(favoriteId, kickoff.folderManager.revision)
        : null

    readonly property var folderPreviewIcons: isFolder && folderId.length > 0
        ? kickoff.folderManager.getFolderPreviewIcons(folderId, kickoff.folderManager.revision)
        : []

    readonly property int folderAppCount: isFolder && folderId.length > 0
        ? kickoff.folderManager.getFolderAppCount(folderId, kickoff.folderManager.revision)
        : 0

    readonly property url appUrl: appInfo ? appInfo.url : ""
    readonly property string description: {
        if (isFolder) {
            if (folderAppCount === 0) {
                return kickoff.folderManager.tr("Порожня папка", "Empty folder");
            }
            return kickoff.folderManager.tr("Програм: ", "Apps: ") + folderAppCount;
        }
        return appInfo ? appInfo.description : "";
    }

    readonly property bool dragEnabled: enabled && Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable
    readonly property alias mouseArea: mouseArea
    readonly property bool iconAndLabelsShouldlookSelected: down

    leftPadding: KickoffSingleton.listItemMetrics.margins.left + (mirrored ? KickoffSingleton.fontMetrics.descent : 0)
    rightPadding: KickoffSingleton.listItemMetrics.margins.right + (!mirrored ? KickoffSingleton.fontMetrics.descent : 0)
    topPadding: compact ? Kirigami.Units.mediumSpacing : Kirigami.Units.smallSpacing
    bottomPadding: compact ? Kirigami.Units.mediumSpacing : Kirigami.Units.smallSpacing
    spacing: KickoffSingleton.fontMetrics.descent

    icon.width: compact ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.medium
    icon.height: compact ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.medium

    down: mouseArea.pressed || dragHandler.active
    hoverEnabled: false
    z: Drag.active ? 4 : 1

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    text: isFolder ? folderName : (appInfo ? appInfo.display : favoriteId)

    Accessible.role: Accessible.ListItem
    Accessible.name: text
    Accessible.description: description !== text ? description : ""
    Accessible.onPressAction: {
        root.forceActiveFocus();
        action.trigger();
    }

    function triggerNativeAction(actionId, actionArgument) {
        if (isFolder) {
            return false;
        }
        return kickoff.folderManager.triggerApp(favoriteId, actionId, actionArgument);
    }

    function openActionMenu(x = undefined, y = undefined) {
        let actions = [];
        if (isFolder) {
            actions = kickoff.folderManager.buildContextActionsForFolder(folderId);
        } else if (appInfo) {
            actions = appInfo.getActionList();
            const folderActions = kickoff.folderManager.buildFolderActionsForApp(favoriteId, parentFolderId);
            const favActions = Tools.createFavoriteActions(
                i18n,
                kickoff.rootModel.favoritesModel,
                favoriteId,
            ) ?? [];
            for (let i = 0; i < favActions.length; ++i) {
                if (favActions[i].actionArgument) {
                    favActions[i].actionArgument.folderManager = kickoff.folderManager;
                }
            }
            const combined = folderActions.concat(favActions);
            if (combined.length > 0) {
                if (actions.length > 0) {
                    const firstAddToIdx = actions.findIndex(a =>
                        ["addToDesktop", "addToTaskManager", "addToPanel"].includes(a?.actionId)
                    );
                    if (firstAddToIdx >= 0) {
                        actions.splice(firstAddToIdx, 0, ...combined, { type: "separator" });
                    } else {
                        actions.push({ type: "separator" }, ...combined);
                    }
                } else {
                    actions = combined;
                }
            }
        }

        if (actions && actions.length > 0) {
            ActionMenu.plasmoid = kickoff;
            ActionMenu.menu.visualParent = root;
            ActionMenu.actionList = actions;
            if (x !== undefined && y !== undefined) {
                ActionMenu.menu.open(x, y);
            } else {
                ActionMenu.menu.openRelative();
            }
        }
    }

    action: T.Action {
        onTriggered: {
            if (!root.activeFocus || dragHandler.active || touchDragHandler.active) {
                return;
            }
            if (root.view) {
                root.view.currentIndex = root.index;
            }
            if (root.isFolder) {
                kickoff.folderManager.openFolder(root.folderId, false);
                return;
            }
            if (kickoff.folderManager.triggerApp(root.favoriteId, "", null)) {
                if (kickoff.hideOnWindowDeactivate) {
                    kickoff.expanded = false;
                }
            }
        }
    }

    function performDrag(handler: DragHandler): void {
        if (!handler.active) {
            kickoff.dragSource.Drag.active = false;
            kickoff.dragSource.Drag.imageSource = "";
            kickoff.dragSource.sourceItem = null;
            kickoff.dragSource.isFolderItem = false;
            kickoff.dragSource.draggedFavoriteId = "";
            kickoff.dragSource.draggedFolderId = "";
            kickoff.dragSource.draggedFromFolderId = "";
            kickoff.dragSource.draggedIndex = -1;
            return;
        }
        iconContainer.grabToImage(result => {
            if (!handler.active) {
                return;
            }
            kickoff.dragSource.sourceItem = root;
            kickoff.dragSource.isFolderItem = root.isFolder;
            kickoff.dragSource.draggedFavoriteId = root.favoriteId;
            kickoff.dragSource.draggedFolderId = root.folderId;
            kickoff.dragSource.draggedFromFolderId = root.parentFolderId;
            kickoff.dragSource.draggedIndex = root.index;
            kickoff.dragSource.Drag.imageSource = result.url;
            const payload = JSON.stringify({
                isFolder: root.isFolder,
                favoriteId: root.favoriteId,
                folderId: root.folderId,
                fromFolderId: root.parentFolderId,
                fromIndex: root.index,
            });
            if (!root.isFolder && String(root.appUrl).length > 0) {
                kickoff.dragSource.Drag.mimeData = {
                    "text/uri-list": [root.appUrl],
                    "application/x-kickoff-drag": payload,
                };
            } else {
                kickoff.dragSource.Drag.mimeData = {
                    "application/x-kickoff-drag": payload,
                };
            }
            kickoff.dragSource.Drag.active = handler.active;
        });
    }

    DragHandler {
        id: dragHandler
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
        enabled: root.dragEnabled
        target: null
        onActiveChanged: root.performDrag(this)
    }

    DragHandler {
        id: touchDragHandler
        acceptedDevices: PointerDevice.TouchScreen
        enabled: dragHandler.enabled
        target: null
        yAxis.enabled: false
        onActiveChanged: root.performDrag(this)
    }

    contentItem: RowLayout {
        spacing: KickoffSingleton.listItemMetrics.margins.left * 2

        Item {
            id: iconContainer
            implicitWidth: root.icon.width
            implicitHeight: root.icon.height
            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter

            Rectangle {
                anchors.fill: parent
                anchors.margins: -2
                radius: Math.max(4, Math.round(root.icon.width * 0.22))
                visible: !root.isFolder && root.isMergeTarget
                color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.22)
                border.width: 2
                border.color: Kirigami.Theme.highlightColor
            }

            FolderTileIcon {
                anchors.fill: parent
                visible: root.isFolder && !root.removalPlaceholderActive
                icons: root.folderPreviewIcons
                selected: root.iconAndLabelsShouldlookSelected
                isDropTarget: root.isMergeTarget
            }

            Kirigami.Icon {
                anchors.fill: parent
                visible: !root.isFolder || root.removalPlaceholderActive
                animated: false
                selected: root.iconAndLabelsShouldlookSelected
                source: root.removalPlaceholderActive
                    ? "list-remove"
                    : (root.appInfo ? root.appInfo.decoration : "application-x-executable")
            }
        }

        Item {
            id: gridLayoutWrapper
            implicitHeight: gridLayout.implicitHeight
            Layout.fillWidth: true

            GridLayout {
                id: gridLayout
                readonly property color textColor: root.iconAndLabelsShouldlookSelected ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor

                anchors.fill: parent
                visible: !root.removalPlaceholderActive
                rows: root.compact ? 1 : 2
                columns: root.compact ? 2 : 1
                rowSpacing: 0
                columnSpacing: Kirigami.Units.largeSpacing

                PC3.Label {
                    id: label
                    Layout.fillWidth: !descriptionLabel.visible
                    Layout.preferredWidth: Math.min(gridLayoutWrapper.width, implicitWidth)
                    text: root.text
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    verticalAlignment: Text.AlignVCenter
                    maximumLineCount: 1
                    color: gridLayout.textColor
                }

                PC3.Label {
                    id: descriptionLabel
                    Layout.fillWidth: true
                    visible: text.length > 0 && (root.isFolder || (text !== label.text && Plasmoid.configuration?.appNameFormat > 1))
                    opacity: 0.75
                    text: root.description
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: root.compact ? Text.AlignRight : Text.AlignLeft
                    maximumLineCount: 1
                    color: gridLayout.textColor
                }
            }
        }

        Kirigami.Icon {
            visible: root.isFolder && !root.removalPlaceholderActive
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
            source: root.mirrored ? "arrow-left" : "arrow-right"
            opacity: 0.65
        }
    }

    MouseArea {
        id: mouseArea
        parent: root
        anchors.fill: parent
        anchors.margins: 1
        LayoutMirroring.enabled: false
        anchors.leftMargin: root.view instanceof ListView ? -root.view.leftMargin : anchors.margins
        anchors.rightMargin: root.view instanceof ListView ? -root.view.rightMargin : anchors.margins
        hoverEnabled: root.view
            && !root.view.movedWithWheel
            && kickoff.fullRepresentationItem
            && !kickoff.fullRepresentationItem.contentItem.busy
            && !kickoff.fullRepresentationItem.blockingHoverFocus
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onEntered: {
            if (kickoff.folderManager.isEditingFolderTitle) {
                return;
            }
            if (kickoff.folderManager.isFolderOpen && root.parentFolderId !== kickoff.folderManager.openFolderId) {
                return;
            }
            if (root.view && root.view.movedWithKeyboard) {
                return;
            }
            if (!root.activeFocus && !kickoff.searchField?.activeFocus) {
                root.forceActiveFocus(Qt.MouseFocusReason);
            }
            if (root.view) {
                root.view.currentIndex = root.index;
            }
        }
        onPressed: mouse => {
            if (root.view) {
                root.view.currentIndex = root.index;
            }
            root.forceActiveFocus(Qt.MouseFocusReason);

            if (mouse.button === Qt.RightButton) {
                root.openActionMenu(mouseX, mouseY);
            }
        }
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) {
                root.action.trigger();
            }
        }

        TapHandler {
            acceptedDevices: PointerDevice.TouchScreen
            onLongPressed: root.openActionMenu(point.position.x, point.position.y)
        }
    }

    background: Loader {
        active: root.ListView?.isCurrentItem ?? false
        sourceComponent: PlasmaExtras.Highlight {
            anchors.fill: parent
            z: (root.Drag.active ?? false) ? 3 : 0
            hovered: true
            pressed: root.down
            active: root.view ? root.view.activeFocus : false
        }
    }
}

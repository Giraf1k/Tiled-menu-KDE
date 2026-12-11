/*
    SPDX-FileCopyrightText: 2026 Custom Kickoff Folders Extension
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

KickoffGridView {
    id: root

    property int mergeTargetIndex: -1
    property int insertBeforeIndex: -1
    property real indicatorX: 0
    property real indicatorY: 0
    property bool showInsertIndicator: false

    model: kickoff.folderManager.rootItemsModel

    delegate: FavoritesFolderGridDelegate {
        width: root.view.cellWidth
        isMergeTarget: root.mergeTargetIndex === index
    }

    // Empty-space right click -> "Create Folder"
    MouseArea {
        parent: root.view
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.RightButton
        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                const pos = mapToItem(root.view.contentItem, mouse.x, mouse.y);
                if (root.view.indexAt(pos.x, pos.y) === -1) {
                    const actions = kickoff.folderManager.buildEmptyAreaActions();
                    if (actions.length > 0) {
                        ActionMenu.plasmoid = kickoff;
                        ActionMenu.menu.visualParent = this;
                        ActionMenu.actionList = actions;
                        ActionMenu.menu.open(mouse.x, mouse.y);
                    }
                }
            }
        }
    }

    // Crisp vertical insertion bar shown during drag reorder
    Rectangle {
        id: insertBar
        parent: root.view.contentItem
        z: 10
        visible: root.showInsertIndicator
        width: 3
        height: Math.max(24, root.view.cellHeight - Kirigami.Units.largeSpacing)
        radius: 2
        color: Kirigami.Theme.highlightColor
        x: root.indicatorX - width / 2
        y: root.indicatorY + (root.view.cellHeight - height) / 2
    }

    function clearDropIndicators(): void {
        root.mergeTargetIndex = -1;
        root.insertBeforeIndex = -1;
        root.showInsertIndicator = false;
    }

    function computeDropTarget(dragX: real, dragY: real, isFolderDrag: bool, fromIndex: int): void {
        const view = root.view;
        const pos = dropArea.mapToItem(view.contentItem, dragX, dragY);
        const count = view.count;
        const cols = Math.max(1, view.columns);

        if (count === 0) {
            clearDropIndicators();
            return;
        }

        const cellW = view.cellWidth;
        const cellH = view.cellHeight;
        const idx = view.indexAt(pos.x, pos.y);

        if (idx >= 0 && idx < count) {
            const item = view.itemAtIndex(idx);
            const localX = item ? (pos.x - item.x) : (pos.x % cellW);
            const relX = cellW > 0 ? (localX / cellW) : 0.5;

            // Center zone (22%..78%) merges apps into a folder or onto another app
            if (!isFolderDrag && idx !== fromIndex && relX >= 0.22 && relX <= 0.78) {
                root.mergeTargetIndex = idx;
                root.insertBeforeIndex = -1;
                root.showInsertIndicator = false;
                return;
            }

            // Edge zone (or dragging a folder): reorder insertion before or after idx
            const insertBefore = relX < 0.5 ? idx : (idx + 1);
            root.mergeTargetIndex = -1;
            root.insertBeforeIndex = insertBefore;

            // Skip drawing bar if dropping right next to itself (no-op)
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

        // Dropped in empty space after the last item -> append to end
        root.mergeTargetIndex = -1;
        root.insertBeforeIndex = count;
        if (fromIndex >= 0 && fromIndex === count - 1) {
            root.showInsertIndicator = false;
            return;
        }
        const lastIdx = count - 1;
        const lastRow = Math.floor(lastIdx / cols);
        const lastCol = (lastIdx % cols) + 1;
        root.indicatorX = lastCol * cellW;
        root.indicatorY = lastRow * cellH;
        root.showInsertIndicator = true;
    }

    DropArea {
        id: dropArea
        parent: root
        anchors.fill: parent
        z: 5
        enabled: Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable && !kickoff.folderManager.isFolderOpen

        readonly property bool enableAutoScroll: root.view.height < root.view.contentHeight
        readonly property real scrollUpMargin: root.header ? root.header.height * 2 : Kirigami.Units.gridUnit
        readonly property real scrollDownMargin: root.footer ? root.footer.height * 2 : Kirigami.Units.gridUnit

        property var cachedDrag: null

        function extractDragInfo(drag): var {
            if (drag.source === kickoff.dragSource && kickoff.dragSource.sourceItem !== null) {
                const src = kickoff.dragSource.sourceItem;
                const info = {
                    isInternalRoot: src.view === root.view,
                    isFolderDrag: kickoff.dragSource.isFolderItem === true,
                    draggedFavId: kickoff.dragSource.draggedFavoriteId || (src.model?.favoriteId ? String(src.model.favoriteId) : ""),
                    fromIndex: src.view === root.view ? kickoff.dragSource.draggedIndex : -1,
                };
                cachedDrag = info;
                return info;
            }
            if (drag.formats && drag.formats.indexOf("application/x-kickoff-drag") !== -1) {
                try {
                    const p = JSON.parse(drag.getDataAsString("application/x-kickoff-drag"));
                    const info = {
                        isInternalRoot: (p.fromFolderId ?? "") === "",
                        isFolderDrag: p.isFolder === true,
                        draggedFavId: p.favoriteId ?? "",
                        fromIndex: (p.fromFolderId ?? "") === "" ? (p.fromIndex ?? -1) : -1,
                    };
                    cachedDrag = info;
                    return info;
                } catch (e) {}
            }
            return cachedDrag;
        }

        function handleDragMove(drag): void {
            const info = extractDragInfo(drag);
            if (info) {
                root.computeDropTarget(drag.x, drag.y, info.isFolderDrag, info.fromIndex);
                drag.accept(info.isInternalRoot ? Qt.MoveAction : Qt.CopyAction);
            } else if (drag.hasUrls) {
                root.computeDropTarget(drag.x, drag.y, false, -1);
                drag.accept(Qt.CopyAction);
            } else {
                drag.accepted = false;
            }
        }

        onEntered: drag => {
            cachedDrag = null;
            handleDragMove(drag);
        }
        onPositionChanged: drag => handleDragMove(drag)
        onExited: {
            cachedDrag = null;
            root.clearDropIndicators();
        }

        onDropped: drag => {
            const mergeIdx = root.mergeTargetIndex;
            const insertBefore = root.insertBeforeIndex;
            const info = extractDragInfo(drag);
            cachedDrag = null;
            root.clearDropIndicators();

            if (info) {
                const isInternalRoot = info.isInternalRoot;
                const isFolderDrag = info.isFolderDrag;
                const draggedFavId = info.draggedFavId;
                const fromIndex = info.fromIndex;

                // 1. Merge onto target tile (folder or app)
                if (!isFolderDrag && mergeIdx >= 0 && mergeIdx < kickoff.folderManager.rootItemsModel.count && draggedFavId.length > 0) {
                    const targetRow = kickoff.folderManager.rootItemsModel.get(mergeIdx);
                    if (targetRow.isFolder) {
                        kickoff.folderManager.addAppToFolder(draggedFavId, targetRow.folderId);
                        drag.accept(Qt.MoveAction);
                        return;
                    } else if (targetRow.favoriteId && targetRow.favoriteId !== draggedFavId) {
                        kickoff.folderManager.createFolderWithApps(targetRow.favoriteId, draggedFavId, "", true);
                        drag.accept(Qt.MoveAction);
                        return;
                    }
                }

                // 2. Reorder within root Favorites
                if (isInternalRoot && fromIndex >= 0 && insertBefore >= 0) {
                    const toIndex = fromIndex < insertBefore ? (insertBefore - 1) : insertBefore;
                    if (toIndex !== fromIndex && toIndex >= 0 && toIndex < kickoff.folderManager.rootItemsModel.count) {
                        kickoff.folderManager.moveRootItem(fromIndex, toIndex);
                        root.view.currentIndex = toIndex;
                    }
                    drag.accept(Qt.MoveAction);
                    return;
                }

                // 3. Dragged from another category into Favorites root
                if (!isInternalRoot && !isFolderDrag && draggedFavId.length > 0) {
                    if (!kickoff.rootModel.favoritesModel.isFavorite(draggedFavId)) {
                        kickoff.rootModel.favoritesModel.addFavorite(draggedFavId);
                    }
                    drag.accept(Qt.CopyAction);
                    return;
                }
            } else if (drag.hasUrls) {
                for (const url of drag.urls) {
                    kickoff.rootModel.favoritesModel.addFavoriteTo(url, ":current");
                }
                drag.accept(Qt.CopyAction);
            }
        }

        SmoothedAnimation {
            target: root.view
            property: "contentY"
            to: 0
            velocity: 200
            running: dropArea.enableAutoScroll && dropArea.containsDrag && dropArea.drag.y <= dropArea.scrollUpMargin
        }
        SmoothedAnimation {
            target: root.view
            property: "contentY"
            to: Math.max(0, root.view.contentHeight - root.view.height)
            velocity: 200
            running: dropArea.enableAutoScroll && dropArea.containsDrag && dropArea.drag.y >= dropArea.height - dropArea.scrollDownMargin
        }
    }

    function moveCurrentBy(delta: int): void {
        const cur = root.view.currentIndex;
        const target = cur + delta;
        if (cur < 0 || target < 0 || target >= root.view.count) {
            return;
        }
        kickoff.folderManager.moveRootItem(cur, target);
        root.view.currentIndex = target;
    }

    Shortcut {
        enabled: !kickoff.folderManager.isFolderOpen && root.view.activeFocus && root.view.currentIndex >= root.view.columns
        sequence: "Ctrl+Shift+Up"
        onActivated: root.moveCurrentBy(-root.view.columns)
    }
    Shortcut {
        enabled: !kickoff.folderManager.isFolderOpen && root.view.activeFocus && root.view.currentIndex < root.view.count - root.view.columns
        sequence: "Ctrl+Shift+Down"
        onActivated: root.moveCurrentBy(root.view.columns)
    }
    Shortcut {
        enabled: !kickoff.folderManager.isFolderOpen && root.view.activeFocus && root.view.columns > 0 && root.view.currentIndex % root.view.columns > 0
        sequence: "Ctrl+Shift+Left"
        onActivated: root.moveCurrentBy(-1)
    }
    Shortcut {
        enabled: !kickoff.folderManager.isFolderOpen && root.view.activeFocus && root.view.columns > 0 && root.view.currentIndex % root.view.columns !== root.view.columns - 1
        sequence: "Ctrl+Shift+Right"
        onActivated: root.moveCurrentBy(1)
    }
}

/*
    SPDX-FileCopyrightText: 2026 Custom Kickoff Folders Extension
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasmoid

Item {
    id: root

    visible: false

    required property var favoritesModel

    property int revision: 0
    property string openFolderId: ""
    property bool focusRenameOnOpen: false
    property bool isEditingFolderTitle: false
    signal commitTitleRequested()
    readonly property bool isFolderOpen: openFolderId.length > 0 && _findFolderIndex(openFolderId) >= 0
    readonly property string openFolderName: {
        void revision;
        const idx = _findFolderIndex(openFolderId);
        return idx >= 0 ? _folders[idx].name : "";
    }

    readonly property bool isUk: Qt.locale().name.toLowerCase().startsWith("uk")
    function tr(ukText: string, enText: string): string {
        return isUk ? ukText : enText;
    }

    readonly property alias rootItemsModel: rootItemsModel
    readonly property alias openFolderAppsModel: openFolderAppsModel

    // Internal state persisted to Plasmoid.configuration.favoriteFolders
    property var _folders: [] // Array<{ id: string, name: string, items: string[] }>
    property var _order: []   // Array<string> ("folder:<id>" or "<favoriteId>")
    property var _appMap: ({}) // favoriteId -> QtObject (from Instantiator)
    property bool _loaded: false
    property bool _saving: false

    ListModel {
        id: rootItemsModel
    }

    ListModel {
        id: openFolderAppsModel
    }

    Instantiator {
        id: favoritesInstantiator
        model: root.favoritesModel
        delegate: QtObject {
            id: appEntry
            required property int index
            required property var model

            readonly property string favoriteId: (model && model.favoriteId !== undefined && model.favoriteId !== null)
                ? String(model.favoriteId)
                : ""
            readonly property string display: {
                if (!model) {
                    return "";
                }
                const val = model.compactNameWrapped ?? model.compactName ?? model.displayWrapped ?? model.display ?? "";
                return String(val);
            }
            readonly property string rawDisplay: (model && model.display !== undefined && model.display !== null)
                ? String(model.display)
                : display
            readonly property var decoration: model ? model.decoration : null
            readonly property string description: (model && model.description !== undefined && model.description !== null)
                ? String(model.description)
                : ""
            readonly property url url: (model && model.url !== undefined && model.url !== null)
                ? model.url
                : ""
            readonly property bool hasActionList: (model && model.hasActionList === true) || favoriteId.length > 0
            readonly property bool isNewlyInstalled: (model && model.isNewlyInstalled === true)
            readonly property bool isMultilineText: (model && model.isMultilineText === true)

            function getActionList(): var {
                return (model && model.actionList) ? Array.from(model.actionList) : [];
            }
        }

        onObjectAdded: (index, object) => root.scheduleSync()
        onObjectRemoved: (index, object) => root.scheduleSync()
    }

    Connections {
        target: root.favoritesModel
        function onCountChanged() { root.scheduleSync(); }
        function onModelReset() { root.scheduleSync(); }
        function onRowsInserted() { root.scheduleSync(); }
        function onRowsRemoved() { root.scheduleSync(); }
        function onRowsMoved() { root.scheduleSync(); }
        function onDataChanged() { root.scheduleSync(); }
        function onFavoritesChanged() { root.scheduleSync(); }
    }

    Connections {
        target: Plasmoid.configuration
        function onFavoriteFoldersChanged() {
            if (!root._saving) {
                root._loadFromConfig();
                root.syncAll();
            }
        }
    }

    Timer {
        id: syncTimer
        interval: 0
        repeat: false
        onTriggered: root.syncAll()
    }

    Component.onCompleted: {
        _loadFromConfig();
        syncAll();
    }

    function scheduleSync(): void {
        syncTimer.restart();
    }

    function _loadFromConfig(): void {
        _loaded = true;
        const raw = Plasmoid.configuration.favoriteFolders;
        if (!raw || typeof raw !== "string") {
            _folders = [];
            _order = [];
            return;
        }
        try {
            const parsed = JSON.parse(raw);
            const folders = Array.isArray(parsed.folders) ? parsed.folders : [];
            const cleanFolders = [];
            const seenFolderIds = {};
            for (let i = 0; i < folders.length; ++i) {
                const f = folders[i];
                if (!f || typeof f.id !== "string" || f.id.length === 0 || seenFolderIds[f.id]) {
                    continue;
                }
                seenFolderIds[f.id] = true;
                const items = Array.isArray(f.items)
                    ? f.items.filter(x => typeof x === "string" && x.length > 0)
                    : [];
                // Deduplicate items inside a folder
                const uniqueItems = [];
                for (let j = 0; j < items.length; ++j) {
                    if (uniqueItems.indexOf(items[j]) === -1) {
                        uniqueItems.push(items[j]);
                    }
                }
                cleanFolders.push({
                    id: f.id,
                    name: (typeof f.name === "string" && f.name.trim().length > 0) ? f.name : tr("Папка", "Folder"),
                    items: uniqueItems,
                });
            }
            const order = Array.isArray(parsed.order)
                ? parsed.order.filter(x => typeof x === "string" && x.length > 0)
                : [];
            _folders = cleanFolders;
            _order = order;
        } catch (e) {
            console.warn("Kickoff Folders: failed to parse favoriteFolders config:", e);
            _folders = [];
            _order = [];
        }
    }

    function _saveToConfig(): void {
        _saving = true;
        try {
            Plasmoid.configuration.favoriteFolders = JSON.stringify({
                version: 1,
                folders: _folders,
                order: _order,
            });
        } finally {
            _saving = false;
        }
    }

    function _generateFolderId(): string {
        return "f_" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 1000000).toString(36);
    }

    function _defaultNewFolderName(): string {
        const base = tr("Нова папка", "New Folder");
        let name = base;
        let n = 2;
        while (_folders.some(f => f.name === name)) {
            name = base + " " + n;
            n += 1;
        }
        return name;
    }

    function _findFolderIndex(folderId: string): int {
        if (!folderId) {
            return -1;
        }
        for (let i = 0; i < _folders.length; ++i) {
            if (_folders[i].id === folderId) {
                return i;
            }
        }
        return -1;
    }

    function _folderMembershipSet(): var {
        const set = {};
        for (let i = 0; i < _folders.length; ++i) {
            const items = _folders[i].items;
            for (let j = 0; j < items.length; ++j) {
                set[items[j]] = _folders[i].id;
            }
        }
        return set;
    }

    function _rebuildAppMap(): var {
        const map = {};
        const orderedIds = [];
        for (let i = 0; i < favoritesInstantiator.count; ++i) {
            const obj = favoritesInstantiator.objectAt(i);
            if (obj && obj.favoriteId && obj.favoriteId.length > 0) {
                if (!map[obj.favoriteId]) {
                    map[obj.favoriteId] = obj;
                    orderedIds.push(obj.favoriteId);
                }
            }
        }
        _appMap = map;
        return orderedIds;
    }

    function syncAll(): void {
        if (!_loaded) {
            _loadFromConfig();
        }
        const liveFavoriteIds = _rebuildAppMap();
        const inFolder = _folderMembershipSet();

        // Ensure every existing folder is represented in _order
        let orderChanged = false;
        const folderById = {};
        for (let i = 0; i < _folders.length; ++i) {
            folderById[_folders[i].id] = _folders[i];
            const key = "folder:" + _folders[i].id;
            if (_order.indexOf(key) === -1) {
                _order.push(key);
                orderChanged = true;
            }
        }

        // Remove stale folder keys from _order (folders that no longer exist)
        // and remove any root app keys that are currently inside a folder (no duplicates)
        const cleanedOrder = [];
        const seenKeys = {};
        for (let i = 0; i < _order.length; ++i) {
            const key = _order[i];
            if (seenKeys[key]) {
                orderChanged = true;
                continue;
            }
            if (key.startsWith("folder:")) {
                const fId = key.slice(7);
                if (!folderById[fId]) {
                    orderChanged = true;
                    continue;
                }
            } else if (inFolder[key]) {
                orderChanged = true;
                continue;
            }
            seenKeys[key] = true;
            cleanedOrder.push(key);
        }
        _order = cleanedOrder;

        // Append any newly added root favorites (not in any folder, not yet in _order)
        for (let i = 0; i < liveFavoriteIds.length; ++i) {
            const favId = liveFavoriteIds[i];
            if (!inFolder[favId] && !seenKeys[favId]) {
                _order.push(favId);
                seenKeys[favId] = true;
                orderChanged = true;
            }
        }

        if (orderChanged && liveFavoriteIds.length > 0) {
            _saveToConfig();
        }

        // Build desired visible root entries (only show live apps + all folders)
        const desiredRoot = [];
        for (let i = 0; i < _order.length; ++i) {
            const key = _order[i];
            if (key.startsWith("folder:")) {
                const fId = key.slice(7);
                const folder = folderById[fId];
                if (folder) {
                    desiredRoot.push({
                        isFolder: true,
                        itemId: key,
                        folderId: folder.id,
                        folderName: folder.name,
                        favoriteId: "",
                    });
                }
            } else if (_appMap[key]) {
                desiredRoot.push({
                    isFolder: false,
                    itemId: key,
                    folderId: "",
                    folderName: "",
                    favoriteId: key,
                });
            }
        }

        _reconcileListModel(rootItemsModel, desiredRoot, "itemId");
        _syncOpenFolderModel();
        revision += 1;
    }

    function _syncOpenFolderModel(): void {
        const idx = _findFolderIndex(openFolderId);
        if (idx < 0) {
            if (openFolderAppsModel.count > 0) {
                openFolderAppsModel.clear();
            }
            return;
        }
        const folder = _folders[idx];
        const desired = [];
        for (let i = 0; i < folder.items.length; ++i) {
            const favId = folder.items[i];
            if (_appMap[favId]) {
                desired.push({ favoriteId: favId });
            }
        }
        _reconcileListModel(openFolderAppsModel, desired, "favoriteId");
    }

    function _reconcileListModel(model: ListModel, desired: var, keyProp: string): void {
        // Fast path: same keys in same order -> update properties in place without resetting delegates
        if (model.count === desired.length) {
            let sameOrder = true;
            for (let i = 0; i < desired.length; ++i) {
                if (model.get(i)[keyProp] !== desired[i][keyProp]) {
                    sameOrder = false;
                    break;
                }
            }
            if (sameOrder) {
                for (let i = 0; i < desired.length; ++i) {
                    const row = desired[i];
                    const cur = model.get(i);
                    for (const prop in row) {
                        if (cur[prop] !== row[prop]) {
                            model.setProperty(i, prop, row[prop]);
                        }
                    }
                }
                return;
            }
        }

        // Remove entries not in desired
        const desiredKeys = {};
        for (let i = 0; i < desired.length; ++i) {
            desiredKeys[desired[i][keyProp]] = true;
        }
        for (let i = model.count - 1; i >= 0; --i) {
            if (!desiredKeys[model.get(i)[keyProp]]) {
                model.remove(i);
            }
        }

        // Insert or move to match desired order
        for (let i = 0; i < desired.length; ++i) {
            const target = desired[i];
            const targetKey = target[keyProp];
            let foundIdx = -1;
            for (let j = i; j < model.count; ++j) {
                if (model.get(j)[keyProp] === targetKey) {
                    foundIdx = j;
                    break;
                }
            }
            if (foundIdx === -1) {
                model.insert(i, target);
            } else {
                if (foundIdx !== i) {
                    model.move(foundIdx, i, 1);
                }
                const cur = model.get(i);
                for (const prop in target) {
                    if (cur[prop] !== target[prop]) {
                        model.setProperty(i, prop, target[prop]);
                    }
                }
            }
        }
    }

    // --- Read helpers ---

    function getAppInfo(favoriteId: string, rev: int): var {
        void rev;
        if (!favoriteId) {
            return null;
        }
        return _appMap[favoriteId] ?? null;
    }

    function getFolderById(folderId: string, rev: int): var {
        void rev;
        const idx = _findFolderIndex(folderId);
        return idx >= 0 ? _folders[idx] : null;
    }

    function getFolderVisibleApps(folderId: string, rev: int): var {
        void rev;
        const idx = _findFolderIndex(folderId);
        if (idx < 0) {
            return [];
        }
        const items = _folders[idx].items;
        const result = [];
        for (let i = 0; i < items.length; ++i) {
            const info = _appMap[items[i]];
            if (info) {
                result.push(info);
            }
        }
        return result;
    }

    function getFolderPreviewIcons(folderId: string, rev: int): var {
        const apps = getFolderVisibleApps(folderId, rev);
        const icons = [];
        const limit = Math.min(4, apps.length);
        for (let i = 0; i < limit; ++i) {
            icons.push(apps[i].decoration);
        }
        return icons;
    }

    function getFolderAppCount(folderId: string, rev: int): int {
        return getFolderVisibleApps(folderId, rev).length;
    }

    function getFolderForApp(favoriteId: string, rev: int): string {
        void rev;
        if (!favoriteId) {
            return "";
        }
        for (let i = 0; i < _folders.length; ++i) {
            if (_folders[i].items.indexOf(favoriteId) !== -1) {
                return _folders[i].id;
            }
        }
        return "";
    }

    function listFolders(rev: int): var {
        void rev;
        return _folders.slice();
    }

    // --- Mutations ---

    function _ensureInFavoritesModel(favoriteId: string): void {
        if (!favoriteId || !favoritesModel) {
            return;
        }
        if (!favoritesModel.isFavorite(favoriteId)) {
            favoritesModel.addFavorite(favoriteId);
        }
    }

    function _removeAppFromAllFoldersInternal(favoriteId: string, autoDeleteEmpty: bool): void {
        for (let i = _folders.length - 1; i >= 0; --i) {
            const pos = _folders[i].items.indexOf(favoriteId);
            if (pos !== -1) {
                _folders[i].items.splice(pos, 1);
                if (autoDeleteEmpty && _folders[i].items.length === 0) {
                    const emptyId = _folders[i].id;
                    _folders.splice(i, 1);
                    const ordIdx = _order.indexOf("folder:" + emptyId);
                    if (ordIdx !== -1) {
                        _order.splice(ordIdx, 1);
                    }
                    if (openFolderId === emptyId) {
                        openFolderId = "";
                        focusRenameOnOpen = false;
                    }
                }
            }
        }
    }

    function createEmptyFolder(name: string, openAfter: bool): string {
        const id = _generateFolderId();
        const folderName = (name && name.trim().length > 0) ? name.trim() : _defaultNewFolderName();
        _folders.push({ id: id, name: folderName, items: [] });
        _order.push("folder:" + id);
        _saveToConfig();
        syncAll();
        if (openAfter) {
            openFolder(id, true);
        }
        return id;
    }

    function createFolderWithApps(targetFavoriteId: string, draggedFavoriteId: string, name: string, openAfter: bool): string {
        if (!targetFavoriteId || !draggedFavoriteId || targetFavoriteId === draggedFavoriteId) {
            return "";
        }
        const id = _generateFolderId();
        const folderName = (name && name.trim().length > 0) ? name.trim() : _defaultNewFolderName();

        // Remember target's slot in _order before removing either app
        let insertAt = _order.indexOf(targetFavoriteId);

        _removeAppFromAllFoldersInternal(targetFavoriteId, true);
        _removeAppFromAllFoldersInternal(draggedFavoriteId, true);

        // Remove both apps from _order
        _order = _order.filter(k => k !== targetFavoriteId && k !== draggedFavoriteId);

        _folders.push({
            id: id,
            name: folderName,
            items: [targetFavoriteId, draggedFavoriteId],
        });

        const folderKey = "folder:" + id;
        if (insertAt >= 0 && insertAt <= _order.length) {
            _order.splice(insertAt, 0, folderKey);
        } else {
            _order.push(folderKey);
        }

        _saveToConfig();
        _ensureInFavoritesModel(targetFavoriteId);
        _ensureInFavoritesModel(draggedFavoriteId);
        syncAll();

        if (openAfter) {
            openFolder(id, true);
        }
        return id;
    }

    function createFolderAndAddApp(favoriteId: string, openAfter: bool): string {
        if (!favoriteId) {
            return "";
        }
        const id = _generateFolderId();
        const folderName = _defaultNewFolderName();
        let insertAt = _order.indexOf(favoriteId);

        _removeAppFromAllFoldersInternal(favoriteId, true);
        _order = _order.filter(k => k !== favoriteId);

        _folders.push({
            id: id,
            name: folderName,
            items: [favoriteId],
        });

        const folderKey = "folder:" + id;
        if (insertAt >= 0 && insertAt <= _order.length) {
            _order.splice(insertAt, 0, folderKey);
        } else {
            _order.push(folderKey);
        }

        _saveToConfig();
        _ensureInFavoritesModel(favoriteId);
        syncAll();

        if (openAfter) {
            openFolder(id, true);
        }
        return id;
    }

    function addAppToFolder(favoriteId: string, folderId: string): void {
        if (!favoriteId || !folderId) {
            return;
        }
        const targetIdx = _findFolderIndex(folderId);
        if (targetIdx < 0) {
            return;
        }
        if (_folders[targetIdx].items.indexOf(favoriteId) !== -1) {
            return;
        }

        // Remove from any other folder and from root order
        _removeAppFromAllFoldersInternal(favoriteId, true);
        _order = _order.filter(k => k !== favoriteId);

        // Re-find target folder index in case an empty folder before it was removed
        const idx = _findFolderIndex(folderId);
        if (idx < 0) {
            return;
        }
        _folders[idx].items.push(favoriteId);

        _saveToConfig();
        _ensureInFavoritesModel(favoriteId);
        syncAll();
    }

    function removeAppFromFolder(favoriteId: string, folderId: string): void {
        if (!favoriteId) {
            return;
        }
        const actualFolderId = folderId || getFolderForApp(favoriteId, revision);
        const idx = _findFolderIndex(actualFolderId);
        if (idx < 0) {
            return;
        }
        const folder = _folders[idx];
        const pos = folder.items.indexOf(favoriteId);
        if (pos === -1) {
            return;
        }
        folder.items.splice(pos, 1);

        const folderKey = "folder:" + actualFolderId;
        const folderOrderIdx = _order.indexOf(folderKey);

        // Place extracted app right after the folder (or at the folder's position if folder is now empty)
        if (folder.items.length === 0) {
            _folders.splice(idx, 1);
            if (folderOrderIdx !== -1) {
                _order.splice(folderOrderIdx, 1, favoriteId);
            } else {
                _order.push(favoriteId);
            }
            if (openFolderId === actualFolderId) {
                openFolderId = "";
                focusRenameOnOpen = false;
            }
        } else {
            if (folderOrderIdx !== -1) {
                _order.splice(folderOrderIdx + 1, 0, favoriteId);
            } else {
                _order.push(favoriteId);
            }
        }

        _saveToConfig();
        syncAll();
    }

    function renameFolder(folderId: string, newName: string): void {
        const idx = _findFolderIndex(folderId);
        if (idx < 0) {
            return;
        }
        const trimmed = (newName ?? "").trim();
        if (trimmed.length === 0) {
            return;
        }
        _folders[idx].name = trimmed;
        _saveToConfig();
        syncAll();
    }

    function ungroupFolder(folderId: string): void {
        const idx = _findFolderIndex(folderId);
        if (idx < 0) {
            return;
        }
        const items = _folders[idx].items.slice();
        _folders.splice(idx, 1);

        const folderKey = "folder:" + folderId;
        const ordIdx = _order.indexOf(folderKey);
        if (ordIdx !== -1) {
            _order.splice(ordIdx, 1, ...items);
        } else {
            for (let i = 0; i < items.length; ++i) {
                _order.push(items[i]);
            }
        }

        if (openFolderId === folderId) {
            openFolderId = "";
            focusRenameOnOpen = false;
        }

        _saveToConfig();
        syncAll();
    }

    function deleteFolder(folderId: string, removeAppsFromFavorites: bool): void {
        const idx = _findFolderIndex(folderId);
        if (idx < 0) {
            return;
        }
        const items = _folders[idx].items.slice();
        _folders.splice(idx, 1);

        const folderKey = "folder:" + folderId;
        _order = _order.filter(k => k !== folderKey);

        if (openFolderId === folderId) {
            openFolderId = "";
            focusRenameOnOpen = false;
        }

        if (removeAppsFromFavorites) {
            for (let i = 0; i < items.length; ++i) {
                if (favoritesModel && favoritesModel.isFavorite(items[i])) {
                    favoritesModel.removeFavorite(items[i]);
                }
            }
        } else {
            for (let i = 0; i < items.length; ++i) {
                _order.push(items[i]);
            }
        }

        _saveToConfig();
        syncAll();
    }

    function removeFavoriteCompletely(favoriteId: string): void {
        if (!favoriteId) {
            return;
        }
        _removeAppFromAllFoldersInternal(favoriteId, true);
        _order = _order.filter(k => k !== favoriteId);
        _saveToConfig();
        if (favoritesModel && favoritesModel.isFavorite(favoriteId)) {
            favoritesModel.removeFavorite(favoriteId);
        }
        syncAll();
    }

    function moveRootItem(fromVisibleIndex: int, toVisibleIndex: int): void {
        if (fromVisibleIndex < 0 || toVisibleIndex < 0
            || fromVisibleIndex >= rootItemsModel.count || toVisibleIndex >= rootItemsModel.count
            || fromVisibleIndex === toVisibleIndex) {
            return;
        }
        const fromId = rootItemsModel.get(fromVisibleIndex).itemId;
        const toId = rootItemsModel.get(toVisibleIndex).itemId;

        rootItemsModel.move(fromVisibleIndex, toVisibleIndex, 1);

        const ordFrom = _order.indexOf(fromId);
        const ordTo = _order.indexOf(toId);
        if (ordFrom !== -1 && ordTo !== -1) {
            const moved = _order.splice(ordFrom, 1)[0];
            _order.splice(ordTo, 0, moved);
            _saveToConfig();
        }
    }

    function moveFolderApp(folderId: string, fromVisibleIndex: int, toVisibleIndex: int): void {
        const idx = _findFolderIndex(folderId);
        if (idx < 0) {
            return;
        }
        if (fromVisibleIndex < 0 || toVisibleIndex < 0
            || fromVisibleIndex >= openFolderAppsModel.count || toVisibleIndex >= openFolderAppsModel.count
            || fromVisibleIndex === toVisibleIndex) {
            return;
        }
        const fromId = openFolderAppsModel.get(fromVisibleIndex).favoriteId;
        const toId = openFolderAppsModel.get(toVisibleIndex).favoriteId;

        openFolderAppsModel.move(fromVisibleIndex, toVisibleIndex, 1);

        const items = _folders[idx].items;
        const itemFrom = items.indexOf(fromId);
        const itemTo = items.indexOf(toId);
        if (itemFrom !== -1 && itemTo !== -1) {
            const moved = items.splice(itemFrom, 1)[0];
            items.splice(itemTo, 0, moved);
            _saveToConfig();
            revision += 1;
        }
    }

    function openFolder(folderId: string, focusRename: bool): void {
        if (_findFolderIndex(folderId) < 0) {
            return;
        }
        focusRenameOnOpen = !!focusRename;
        openFolderId = folderId;
        _syncOpenFolderModel();
        revision += 1;
    }

    function closeFolder(): void {
        if (openFolderId.length > 0) {
            openFolderId = "";
            focusRenameOnOpen = false;
            openFolderAppsModel.clear();
        }
    }

    function triggerApp(favoriteId: string, actionId: string, actionArgument: var): bool {
        const info = getAppInfo(favoriteId, revision);
        if (!info || !favoritesModel) {
            return false;
        }
        return favoritesModel.trigger(info.index, actionId ?? "", actionArgument ?? null);
    }

    // --- Context Menu Builders ---

    function buildFolderActionsForApp(favoriteId: string, currentFolderId: string): var {
        if (!favoriteId) {
            return [];
        }
        const actions = [];
        const assignedFolder = currentFolderId || getFolderForApp(favoriteId, revision);

        if (assignedFolder.length > 0) {
            actions.push({
                text: tr("Вийняти з папки", "Remove from Folder"),
                icon: "folder-move",
                actionId: "_kickoff_folder_extract",
                actionArgument: {
                    folderManager: root,
                    favoriteId: favoriteId,
                    folderId: assignedFolder,
                },
            });
        }

        const subActions = [];
        for (let i = 0; i < _folders.length; ++i) {
            const f = _folders[i];
            if (f.id === assignedFolder) {
                continue;
            }
            subActions.push({
                text: f.name,
                icon: "folder",
                actionId: "_kickoff_folder_add_to",
                actionArgument: {
                    folderManager: root,
                    favoriteId: favoriteId,
                    folderId: f.id,
                },
            });
        }
        if (subActions.length > 0) {
            subActions.push({ type: "separator" });
        }
        subActions.push({
            text: tr("+ Нова папка…", "+ New Folder…"),
            icon: "folder-new",
            actionId: "_kickoff_folder_create_with",
            actionArgument: {
                folderManager: root,
                favoriteId: favoriteId,
            },
        });

        actions.push({
            text: assignedFolder.length > 0
                ? tr("Перемістити в папку", "Move to Folder")
                : tr("Додати в папку", "Add to Folder"),
            icon: "folder-new",
            subActions: subActions,
        });

        return actions;
    }

    function buildContextActionsForFolder(folderId: string): var {
        return [
            {
                text: tr("Відкрити папку", "Open Folder"),
                icon: "document-open-folder",
                actionId: "_kickoff_folder_open",
                actionArgument: { folderManager: root, folderId: folderId },
            },
            {
                text: tr("Перейменувати…", "Rename…"),
                icon: "edit-rename",
                actionId: "_kickoff_folder_rename",
                actionArgument: { folderManager: root, folderId: folderId },
            },
            { type: "separator" },
            {
                text: tr("Розформувати папку (повернути в Улюблене)", "Ungroup Folder (Keep in Favorites)"),
                icon: "object-ungroup",
                actionId: "_kickoff_folder_ungroup",
                actionArgument: { folderManager: root, folderId: folderId },
            },
            {
                text: tr("Видалити папку та прибрати з Улюбленого", "Delete Folder & Remove Apps"),
                icon: "edit-delete",
                actionId: "_kickoff_folder_delete",
                actionArgument: { folderManager: root, folderId: folderId },
            },
        ];
    }

    function buildEmptyAreaActions(): var {
        return [
            {
                text: tr("Створити папку", "Create Folder"),
                icon: "folder-new",
                actionId: "_kickoff_folder_create_empty",
                actionArgument: { folderManager: root },
            },
        ];
    }

    function handleFolderAction(actionId: string, arg: var): bool {
        if (!actionId || !actionId.startsWith("_kickoff_folder_")) {
            return false;
        }
        if (actionId === "_kickoff_folder_add_to") {
            addAppToFolder(arg.favoriteId, arg.folderId);
        } else if (actionId === "_kickoff_folder_create_with") {
            createFolderAndAddApp(arg.favoriteId, true);
        } else if (actionId === "_kickoff_folder_extract") {
            removeAppFromFolder(arg.favoriteId, arg.folderId);
        } else if (actionId === "_kickoff_folder_open") {
            openFolder(arg.folderId, false);
        } else if (actionId === "_kickoff_folder_rename") {
            openFolder(arg.folderId, true);
        } else if (actionId === "_kickoff_folder_ungroup") {
            ungroupFolder(arg.folderId);
        } else if (actionId === "_kickoff_folder_delete") {
            deleteFolder(arg.folderId, true);
        } else if (actionId === "_kickoff_folder_create_empty") {
            createEmptyFolder("", true);
        }
        return true;
    }
}

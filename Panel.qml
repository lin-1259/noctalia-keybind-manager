import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import qs.Commons
import qs.Services.UI

// Noctalia plugin imports
import "scripts/kdl-parser.js" as KDLParser

Item {
    id: root

    property var pluginApi: null
    property ShellScreen screen
    property string widgetId: ""
    property string section: ""

    // State
    property var allKeybinds: []
    property var filteredKeybinds: []
    property var categories: ["All"]
    property string selectedCategory: "All"
    property string searchQuery: ""
    property string compositor: "niri"
    property string configPath: ""
    property bool loaded: false
    property int totalCount: 0
    property int conflictCount: 0

    // Panel dimensions
    implicitWidth: 680
    implicitHeight: Math.min(720, (screen?.height ?? 800) * 0.85)

    Component.onCompleted: {
        _detectAndLoad();
    }

    // ── Detect compositor and load config ──
    function _detectAndLoad() {
        var home = Qt.getenv("HOME") || "/root";
        var settings = pluginApi?.pluginSettings || {};

        // Check settings first
        if (settings.configPath && settings.configPath.length > 0) {
            configPath = settings.configPath;
            compositor = KDLParser.KDLParser.detectCompositor(configPath);
        } else if (settings.compositor && settings.compositor !== "auto") {
            compositor = settings.compositor;
            configPath = compositor === "hyprland"
                ? home + "/.config/hypr/hyprland.conf"
                : home + "/.config/niri/config.kdl";
        } else {
            // Auto-detect: check which config exists
            var niriPath = home + "/.config/niri/config.kdl";
            var hyprPath = home + "/.config/hypr/hyprland.conf";
            configPath = niriPath;
            compositor = "niri";
        }

        KDLParser.KDLParser._getHome = function() { return home; };
        _loadConfig();
    }

    // ── Load and parse config ──
    function _loadConfig() {
        allKeybinds = [];
        _loadFileRecursive(configPath, new Set());
        allKeybinds = KDLParser.KDLParser.detectConflicts(allKeybinds);

        // Extract categories
        var catSet = {};
        catSet["All"] = true;
        for (var i = 0; i < allKeybinds.length; i++) {
            catSet[allKeybinds[i].category] = true;
        }
        categories = Object.keys(catSet);

        totalCount = allKeybinds.length;
        conflictCount = allKeybinds.filter(function(kb) { return kb.conflicts.length > 0; }).length;
        loaded = true;

        _applyFilter();
    }

    // ── Recursively load config files ──
    function _loadFileRecursive(filePath, visited) {
        if (visited.has(filePath)) return;
        visited.add(filePath);

        // Read file via Qt resource or fetch IPC
        var text = _readFile(filePath);
        if (!text) return;

        var result = KDLParser.KDLParser.parseConfig(text, filePath, compositor);

        for (var i = 0; i < result.keybinds.length; i++) {
            allKeybinds.push(result.keybinds[i]);
        }

        // Load included files
        for (var j = 0; j < result.includes.length; j++) {
            _loadFileRecursive(result.includes[j], visited);
        }
    }

    // ── Read file content ──
    function _readFile(path) {
        // Try using Quickshell's IPC to read file
        try {
            var xhr = new XMLHttpRequest();
            xhr.open("GET", "file://" + path, false);
            xhr.send();
            if (xhr.status === 200 || xhr.status === 0) {
                return xhr.responseText;
            }
        } catch (e) {
            console.log("[KeybindManager] Cannot read file:", path, e);
        }
        return "";
    }

    // ── Filter keybinds ──
    function _applyFilter() {
        var result = [];
        var query = searchQuery.toLowerCase();

        for (var i = 0; i < allKeybinds.length; i++) {
            var kb = allKeybinds[i];

            // Category filter
            if (selectedCategory !== "All" && kb.category !== selectedCategory) continue;

            // Search filter
            if (query.length > 0) {
                var keyStr = KDLParser.KDLParser.formatKeySpec(kb.modifiers, kb.key).toLowerCase();
                var actionStr = kb.action.toLowerCase();
                var rawStr = kb.rawAction.toLowerCase();
                var commentStr = kb.lineComment.toLowerCase();

                if (keyStr.indexOf(query) < 0 &&
                    actionStr.indexOf(query) < 0 &&
                    rawStr.indexOf(query) < 0 &&
                    commentStr.indexOf(query) < 0) {
                    continue;
                }
            }

            result.push({ index: i, keybind: kb });
        }

        filteredKeybinds = result;
    }

    // ── Save changes back to config ──
    function _saveKeybind(index, newMods, newKey, newAction) {
        // TODO: Implement write-back logic
        console.log("[KeybindManager] Save:", index, newMods, newKey, newAction);
    }

    // ── Main layout ──
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ── Header ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preHeight: headerCol.implicitHeight + Style.marginL * 2
            color: Style.cBackground

            ColumnLayout {
                id: headerCol
                anchors.fill: parent
                anchors.margins: Style.marginL
                spacing: Style.marginM

                // Title row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Style.marginM

                    NIcon {
                        icon: "keyboard"
                        pointSize: Style.fontSizeXL
                        color: Color.mPrimary
                    }

                    Text {
                        text: "快捷键管理器"
                        font.pointSize: Style.fontSizeL
                        font.weight: Font.Bold
                        color: Color.mOnSurface
                        Layout.fillWidth: true
                    }

                    // Stats badges
                    Rectangle {
                        visible: conflictCount > 0
                        width: conflictLabel.implicitWidth + Style.marginS * 2
                        height: conflictLabel.implicitHeight + Style.marginXS * 2
                        radius: Style.radiusS
                        color: Color.mError

                        Text {
                            id: conflictLabel
                            anchors.centerIn: parent
                            text: conflictCount + " 冲突"
                            font.pointSize: Style.fontSizeXS
                            color: Color.mOnError
                        }
                    }

                    Rectangle {
                        width: countLabel.implicitWidth + Style.marginS * 2
                        height: countLabel.implicitHeight + Style.marginXS * 2
                        radius: Style.radiusS
                        color: Style.capsuleColor

                        Text {
                            id: countLabel
                            anchors.centerIn: parent
                            text: filteredKeybinds.length + " / " + totalCount
                            font.pointSize: Style.fontSizeXS
                            color: Color.mOnSurfaceVariant
                        }
                    }

                    // Refresh button
                    Rectangle {
                        width: 32
                        height: 32
                        radius: Style.radiusS
                        color: refreshMouse.containsMouse ? Color.mSurfaceVariant : "transparent"

                        NIcon {
                            anchors.centerIn: parent
                            icon: "refresh"
                            pointSize: Style.fontSizeM
                            color: Color.mOnSurface
                        }

                        MouseArea {
                            id: refreshMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                allKeybinds = [];
                                loaded = false;
                                _detectAndLoad();
                            }
                        }
                    }
                }

                // Search bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    radius: Style.radiusM
                    color: Color.mSurfaceVariant
                    border.color: searchField.activeFocus ? Color.mPrimary : "transparent"
                    border.width: searchField.activeFocus ? 1 : 0

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Style.marginM
                        anchors.rightMargin: Style.marginM
                        spacing: Style.marginS

                        NIcon {
                            icon: "search"
                            pointSize: Style.fontSizeS
                            color: Color.mOnSurfaceVariant
                        }

                        TextInput {
                            id: searchField
                            Layout.fillWidth: true
                            color: Color.mOnSurface
                            font.pointSize: Style.fontSizeS
                            selectByMouse: true
                            selectionColor: Color.mPrimary

                            Text {
                                visible: !searchField.text && !searchField.activeFocus
                                text: "搜索快捷键... (按键、动作、注释)"
                                font: searchField.font
                                color: Color.mOnSurfaceVariant
                            }

                            onTextChanged: {
                                searchQuery = text;
                                _applyFilter();
                            }
                        }

                        NIcon {
                            visible: searchField.text.length > 0
                            icon: "close"
                            pointSize: Style.fontSizeS
                            color: Color.mOnSurfaceVariant

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -8
                                onClicked: {
                                    searchField.text = "";
                                }
                            }
                        }
                    }
                }

                // Category tabs
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Style.marginXS

                    Repeater {
                        model: categories

                        Rectangle {
                            required property string modelData
                            property bool isActive: selectedCategory === modelData

                            width: catLabel.implicitWidth + Style.marginM * 2
                            height: 28
                            radius: Style.radiusS
                            color: isActive ? Color.mPrimary : (catMouse.containsMouse ? Color.mSurfaceVariant : "transparent")
                            border.color: isActive ? "transparent" : Color.mOutlineVariant
                            border.width: isActive ? 0 : 1

                            Text {
                                id: catLabel
                                anchors.centerIn: parent
                                text: modelData
                                font.pointSize: Style.fontSizeXS
                                color: isActive ? Color.mOnPrimary : Color.mOnSurfaceVariant
                            }

                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    selectedCategory = modelData;
                                    _applyFilter();
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }

        // ── Separator ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Color.mOutlineVariant
        }

        // ── Keybind list ──
        ListView {
            id: keybindList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 0
            model: filteredKeybinds

            delegate: Rectangle {
                id: delegateRoot
                required property var modelData
                property var kb: modelData.keybind
                property int idx: modelData.index
                property bool hasConflict: kb.conflicts.length > 0
                property bool hovered: hoverArea.containsMouse

                width: keybindList.width
                height: rowLayout.implicitHeight + Style.marginM * 2
                color: hovered ? Color.mSurfaceVariant : (hasConflict ? Qt.rgba(Color.mError.r, Color.mError.g, Color.mError.b, 0.08) : "transparent")

                RowLayout {
                    id: rowLayout
                    anchors.fill: parent
                    anchors.leftMargin: Style.marginL
                    anchors.rightMargin: Style.marginL
                    anchors.topMargin: Style.marginM
                    anchors.bottomMargin: Style.marginM
                    spacing: Style.marginM

                    // Category indicator
                    Rectangle {
                        Layout.preferredWidth: 4
                        Layout.fillHeight: true
                        radius: 2
                        color: hasConflict ? Color.mError : Color.mPrimary
                    }

                    // Key display
                    Rectangle {
                        Layout.preferredWidth: Math.max(100, keyLabel.implicitWidth + Style.marginM * 2)
                        Layout.preferredHeight: 32
                        radius: Style.radiusS
                        color: hasConflict ? Qt.rgba(Color.mError.r, Color.mError.g, Color.mError.b, 0.15) : Color.mPrimaryContainer

                        Text {
                            id: keyLabel
                            anchors.centerIn: parent
                            text: KDLParser.KDLParser.formatKeySpec(kb.modifiers, kb.key)
                            font.pointSize: Style.fontSizeS
                            font.weight: Font.DemiBold
                            font.family: "monospace"
                            color: hasConflict ? Color.mError : Color.mOnPrimaryContainer
                        }
                    }

                    // Action description
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: kb.action
                            font.pointSize: Style.fontSizeS
                            color: Color.mOnSurface
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: kb.lineComment.length > 0
                            Layout.fillWidth: true
                            text: kb.lineComment
                            font.pointSize: Style.fontSizeXS
                            color: Color.mOnSurfaceVariant
                            elide: Text.ElideRight
                        }
                    }

                    // Category badge
                    Rectangle {
                        visible: selectedCategory === "All"
                        width: catBadge.implicitWidth + Style.marginS * 2
                        height: catBadge.implicitHeight + Style.marginXS * 2
                        radius: Style.radiusS
                        color: Color.mSurfaceVariant

                        Text {
                            id: catBadge
                            anchors.centerIn: parent
                            text: kb.category
                            font.pointSize: Style.fontSizeXXS
                            color: Color.mOnSurfaceVariant
                        }
                    }

                    // Conflict indicator
                    NIcon {
                        visible: hasConflict
                        icon: "warning"
                        pointSize: Style.fontSizeS
                        color: Color.mError
                    }

                    // File indicator
                    Text {
                        visible: selectedCategory === "All"
                        text: kb.filePath.split('/').pop()
                        font.pointSize: Style.fontSizeXXS
                        color: Color.mOnSurfaceVariant
                    }
                }

                // Bottom border
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.leftMargin: Style.marginL
                    anchors.right: parent.right
                    anchors.rightMargin: Style.marginL
                    height: 1
                    color: Color.mOutlineVariant
                }

                MouseArea {
                    id: hoverArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        editDialog.openEdit(idx, kb);
                    }
                }
            }

            // Empty state
            Text {
                visible: filteredKeybinds.length === 0 && loaded
                anchors.centerIn: parent
                text: loaded ? "没有找到匹配的快捷键" : "加载中..."
                font.pointSize: Style.fontSizeM
                color: Color.mOnSurfaceVariant
            }
        }
    }

    // ── Edit Dialog ──
    EditDialog {
        id: editDialog
        anchors.centerIn: parent
    }
}

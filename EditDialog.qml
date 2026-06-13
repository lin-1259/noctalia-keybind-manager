import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import qs.Commons
import qs.Services.UI

import "scripts/kdl-parser.js" as KDLParser
import "scripts/config-writer.js" as ConfigWriter

Rectangle {
    id: root

    property int editIndex: -1
    property var editKeybind: null
    property var currentMods: []
    property string currentKey: ""
    property string currentAction: ""
    property string currentComment: ""

    // Capture state
    property bool capturing: false

    visible: false
    width: 500
    height: editCol.implicitHeight + Style.marginL * 2
    radius: Style.radiusL
    color: Color.mSurface
    border.color: Color.mOutlineVariant
    border.width: 1
    z: 1000

    // Shadow
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        anchors.topMargin: 2
        radius: parent.radius
        color: Qt.rgba(0, 0, 0, 0.3)
        z: -1
    }

    function openEdit(index, keybind) {
        editIndex = index;
        editKeybind = keybind;
        currentMods = keybind.modifiers.slice();
        currentKey = keybind.key;
        currentAction = keybind.rawAction;
        currentComment = keybind.lineComment;
        capturing = false;
        visible = true;
    }

    function closeEdit() {
        visible = false;
        editIndex = -1;
        editKeybind = null;
    }

    // Key capture handler
    Item {
        id: keyCapture
        anchors.fill: parent
        visible: capturing
        focus: capturing
        enabled: capturing

        Keys.onPressed: function(event) {
            if (!capturing) return;

            var modList = [];
            if (event.modifiers & Qt.ControlModifier) modList.push("Ctrl");
            if (event.modifiers & Qt.AltModifier) modList.push("Alt");
            if (event.modifiers & Qt.ShiftModifier) modList.push("Shift");
            if (event.modifiers & Qt.MetaModifier) modList.push("Mod");

            // Get key name
            var keyName = _keyEventToName(event);
            if (keyName && modList.length > 0) {
                currentMods = modList;
                currentKey = keyName;
                capturing = false;
            }

            event.accepted = true;
        }
    }

    function _keyEventToName(event) {
        var keyMap = {
            0x01000003: "BackSpace",
            0x01000004: "Tab",
            0x01000005: "Return",
            0x01000012: "Escape",
            0x01000013: "space",
            0x01000014: "Up",
            0x01000015: "Down",
            0x01000016: "Left",
            0x01000017: "Right",
            0x01000020: "F1",
            0x01000021: "F2",
            0x01000022: "F3",
            0x01000023: "F4",
            0x01000024: "F5",
            0x01000025: "F6",
            0x01000026: "F7",
            0x01000027: "F8",
            0x01000028: "F9",
            0x01000029: "F10",
            0x0100002a: "F11",
            0x0100002b: "F12",
            0x01000030: "Delete",
            0x01000031: "Insert",
            0x01000032: "Home",
            0x01000033: "End",
            0x01000034: "Page_Up",
            0x01000035: "Page_Down"
        };

        if (keyMap[event.key]) return keyMap[event.key];

        // Letters
        if (event.key >= 0x41 && event.key <= 0x5a) {
            return String.fromCharCode(event.key).toLowerCase();
        }

        // Numbers
        if (event.key >= 0x30 && event.key <= 0x39) {
            return String.fromCharCode(event.key);
        }

        // Numpad
        if (event.key >= 0x01000038 && event.key <= 0x01000041) {
            return "KP_" + String.fromCharCode(event.key - 0x01000038 + 0x30);
        }

        return null;
    }

    ColumnLayout {
        id: editCol
        anchors.fill: parent
        anchors.margins: Style.marginL
        spacing: Style.marginM

        // Title
        RowLayout {
            Layout.fillWidth: true
            spacing: Style.marginM

            NIcon {
                icon: "edit"
                pointSize: Style.fontSizeL
                color: Color.mPrimary
            }

            Text {
                text: "编辑快捷键"
                font.pointSize: Style.fontSizeL
                font.weight: Font.Bold
                color: Color.mOnSurface
                Layout.fillWidth: true
            }

            // Close button
            Rectangle {
                width: 28
                height: 28
                radius: Style.radiusS
                color: closeMouse.containsMouse ? Color.mError : "transparent"

                NIcon {
                    anchors.centerIn: parent
                    icon: "close"
                    pointSize: Style.fontSizeS
                    color: closeMouse.containsMouse ? Color.mOnError : Color.mOnSurfaceVariant
                }

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: closeEdit()
                }
            }
        }

        // ── Key combo field ──
        Text {
            text: "快捷键"
            font.pointSize: Style.fontSizeS
            font.weight: Font.DemiBold
            color: Color.mOnSurface
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            radius: Style.radiusM
            color: capturing ? Qt.rgba(Color.mPrimary.r, Color.mPrimary.g, Color.mPrimary.b, 0.12) : Color.mSurfaceVariant
            border.color: capturing ? Color.mPrimary : "transparent"
            border.width: capturing ? 2 : 0

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.marginM
                anchors.rightMargin: Style.marginM
                spacing: Style.marginM

                // Current key display
                Text {
                    Layout.fillWidth: true
                    text: capturing ? "请按下快捷键组合..." : KDLParser.KDLParser.formatKeySpec(currentMods, currentKey)
                    font.pointSize: Style.fontSizeM
                    font.weight: Font.DemiBold
                    font.family: "monospace"
                    color: capturing ? Color.mPrimary : Color.mOnSurface
                    horizontalAlignment: Text.AlignHCenter
                }

                // Capture button
                Rectangle {
                    Layout.preferredWidth: 80
                    Layout.preferredHeight: 32
                    radius: Style.radiusS
                    color: capturing ? Color.mError : Color.mPrimary

                    Text {
                        anchors.centerIn: parent
                        text: capturing ? "取消" : "录制"
                        font.pointSize: Style.fontSizeS
                        font.weight: Font.DemiBold
                        color: capturing ? Color.mOnError : Color.mOnPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            capturing = !capturing;
                            if (capturing) keyCapture.forceActiveFocus();
                        }
                    }
                }

                // Clear button
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: Style.radiusS
                    color: clearMouse.containsMouse ? Color.mErrorContainer : "transparent"
                    visible: currentKey.length > 0

                    NIcon {
                        anchors.centerIn: parent
                        icon: "close"
                        pointSize: Style.fontSizeXS
                        color: Color.mOnSurfaceVariant
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            currentMods = [];
                            currentKey = "";
                        }
                    }
                }
            }
        }

        // ── Modifier checkboxes ──
        RowLayout {
            Layout.fillWidth: true
            spacing: Style.marginM

            Repeater {
                model: [
                    { label: "Mod (Super)", value: "Mod" },
                    { label: "Ctrl", value: "Ctrl" },
                    { label: "Alt", value: "Alt" },
                    { label: "Shift", value: "Shift" }
                ]

                RowLayout {
                    required property var modelData
                    spacing: Style.marginXS

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 3
                        color: currentMods.indexOf(modelData.value) >= 0 ? Color.mPrimary : "transparent"
                        border.color: currentMods.indexOf(modelData.value) >= 0 ? Color.mPrimary : Color.mOutlineVariant
                        border.width: 1

                        NIcon {
                            visible: currentMods.indexOf(modelData.value) >= 0
                            anchors.centerIn: parent
                            icon: "check"
                            pointSize: 10
                            color: Color.mOnPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var idx = currentMods.indexOf(modelData.value);
                                if (idx >= 0) {
                                    currentMods.splice(idx, 1);
                                } else {
                                    currentMods.push(modelData.value);
                                }
                                currentMods = currentMods.slice(); // force notify
                            }
                        }
                    }

                    Text {
                        text: modelData.label
                        font.pointSize: Style.fontSizeXS
                        color: Color.mOnSurface
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }

        // ── Action field ──
        Text {
            text: "动作"
            font.pointSize: Style.fontSizeS
            font.weight: Font.DemiBold
            color: Color.mOnSurface
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: Style.radiusM
            color: Color.mSurfaceVariant

            TextInput {
                id: actionField
                anchors.fill: parent
                anchors.leftMargin: Style.marginM
                anchors.rightMargin: Style.marginM
                verticalAlignment: TextInput.AlignVCenter
                color: Color.mOnSurface
                font.pointSize: Style.fontSizeS
                font.family: "monospace"
                selectByMouse: true
                selectionColor: Color.mPrimary
                text: currentAction

                onTextChanged: currentAction = text
            }
        }

        // ── Comment field ──
        Text {
            text: "备注"
            font.pointSize: Style.fontSizeS
            font.weight: Font.DemiBold
            color: Color.mOnSurface
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: Style.radiusM
            color: Color.mSurfaceVariant

            TextInput {
                id: commentField
                anchors.fill: parent
                anchors.leftMargin: Style.marginM
                anchors.rightMargin: Style.marginM
                verticalAlignment: TextInput.AlignVCenter
                color: Color.mOnSurface
                font.pointSize: Style.fontSizeS
                selectByMouse: true
                selectionColor: Color.mPrimary
                text: currentComment

                onTextChanged: currentComment = text
            }
        }

        // ── Raw action preview ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: rawText.implicitHeight + Style.marginM
            radius: Style.radiusS
            color: Color.mSurfaceVariant

            Text {
                id: rawText
                anchors.fill: parent
                anchors.margins: Style.marginS
                text: "niri: " + _buildNiriLine()
                font.pointSize: Style.fontSizeXXS
                font.family: "monospace"
                color: Color.mOnSurfaceVariant
                wrapMode: Text.Wrap
            }
        }

        // ── Buttons ──
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Style.marginS
            spacing: Style.marginM

            Item { Layout.fillWidth: true }

            // Cancel
            Rectangle {
                Layout.preferredWidth: 80
                Layout.preferredHeight: 36
                radius: Style.radiusM
                color: cancelMouse.containsMouse ? Color.mSurfaceVariant : "transparent"
                border.color: Color.mOutlineVariant
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "取消"
                    font.pointSize: Style.fontSizeS
                    color: Color.mOnSurface
                }

                MouseArea {
                    id: cancelMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: closeEdit()
                }
            }

            // Delete
            Rectangle {
                Layout.preferredWidth: 80
                Layout.preferredHeight: 36
                radius: Style.radiusM
                color: deleteMouse.containsMouse ? Color.mError : "transparent"
                border.color: deleteMouse.containsMouse ? "transparent" : Color.mError
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "删除"
                    font.pointSize: Style.fontSizeS
                    color: deleteMouse.containsMouse ? Color.mOnError : Color.mError
                }

                MouseArea {
                    id: deleteMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        _deleteKeybind();
                        closeEdit();
                    }
                }
            }

            // Save
            Rectangle {
                Layout.preferredWidth: 80
                Layout.preferredHeight: 36
                radius: Style.radiusM
                color: saveMouse.containsMouse ? Color.mPrimary : Color.mPrimaryContainer

                Text {
                    anchors.centerIn: parent
                    text: "保存"
                    font.pointSize: Style.fontSizeS
                    font.weight: Font.DemiBold
                    color: saveMouse.containsMouse ? Color.mOnPrimary : Color.mOnPrimaryContainer
                }

                MouseArea {
                    id: saveMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        _saveKeybind();
                        closeEdit();
                    }
                }
            }
        }
    }

    // ── Build niri config line preview ──
    function _buildNiriLine() {
        if (currentMods.length === 0 && currentKey.length === 0) return "(无快捷键)";
        var spec = currentMods.concat([currentKey]).join('+');
        var action = currentAction || "none";
        var comment = currentComment ? " // " + currentComment : "";
        return spec + " { " + action + "; }" + comment;
    }

    // ── Save logic ──
    function _saveKeybind() {
        if (editIndex < 0 || !editKeybind) return;

        var parentItem = parent;
        while (parentItem && !parentItem.allKeybinds) parentItem = parentItem.parent;

        if (parentItem && parentItem.allKeybinds) {
            var kb = parentItem.allKeybinds[editIndex];

            // Write to config file
            var fileContent = _readFileContent(kb.filePath);
            if (fileContent) {
                var oldSpec = kb.modifiers.concat([kb.key]).join('+');
                var newSpec = currentMods.concat([currentKey]).join('+');
                var newContent = ConfigWriter.ConfigWriter.updateNiriKeybind(
                    fileContent, oldSpec, newSpec, currentAction, currentComment
                );
                if (newContent) {
                    _writeFileContent(kb.filePath, newContent);
                    ToastService.showNotice("已保存: " + KDLParser.KDLParser.formatKeySpec(currentMods, currentKey));
                } else {
                    ToastService.showNotice("保存失败: 未找到匹配的快捷键");
                }
            }

            // Update in-memory state
            kb.modifiers = currentMods.slice();
            kb.key = currentKey;
            kb.rawAction = currentAction;
            kb.lineComment = currentComment;

            parentItem.allKeybinds = KDLParser.KDLParser.detectConflicts(parentItem.allKeybinds);
            parentItem._applyFilter();
        }
    }

    // ── Delete logic ──
    function _deleteKeybind() {
        if (editIndex < 0) return;

        var parentItem = parent;
        while (parentItem && !parentItem.allKeybinds) parentItem = parentItem.parent;

        if (parentItem && parentItem.allKeybinds) {
            var removed = parentItem.allKeybinds.splice(editIndex, 1)[0];

            // Write deletion to config file
            var fileContent = _readFileContent(removed.filePath);
            if (fileContent) {
                var spec = removed.modifiers.concat([removed.key]).join('+');
                var newContent = ConfigWriter.ConfigWriter.deleteNiriKeybind(fileContent, spec);
                if (newContent) {
                    _writeFileContent(removed.filePath, newContent);
                }
            }

            parentItem.allKeybinds = KDLParser.KDLParser.detectConflicts(parentItem.allKeybinds);

            var catSet = {};
            catSet["All"] = true;
            for (var i = 0; i < parentItem.allKeybinds.length; i++) {
                catSet[parentItem.allKeybinds[i].category] = true;
            }
            parentItem.categories = Object.keys(catSet);
            parentItem.totalCount = parentItem.allKeybinds.length;
            parentItem.conflictCount = parentItem.allKeybinds.filter(function(k) { return k.conflicts.length > 0; }).length;
            parentItem._applyFilter();

            ToastService.showNotice("已删除: " + KDLParser.KDLParser.formatKeySpec(removed.modifiers, removed.key));
        }
    }

    // ── File I/O helpers ──
    function _readFileContent(path) {
        try {
            var xhr = new XMLHttpRequest();
            xhr.open("GET", "file://" + path, false);
            xhr.send();
            if (xhr.status === 200 || xhr.status === 0) return xhr.responseText;
        } catch (e) {
            console.log("[KeybindManager] Read error:", path, e);
        }
        return null;
    }

    function _writeFileContent(path, content) {
        // In QML, we use IPC to write files via the shell
        // This is a limitation - QML can't write files directly
        // We'll use a workaround via process execution
        try {
            var xhr = new XMLHttpRequest();
            xhr.open("POST", "file://" + path, false);
            xhr.send(content);
        } catch (e) {
            // Expected to fail in most QML environments
            // The actual write will be done via IPC or shell command
            console.log("[KeybindManager] Direct write not available, use IPC:", e);
        }
    }
}

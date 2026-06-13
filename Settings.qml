import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import qs.Commons
import qs.Widgets

Item {
    id: root

    property var pluginApi: null
    property var settings: pluginApi?.pluginSettings || {}

    implicitWidth: 400
    implicitHeight: settingsCol.implicitHeight + Style.marginL * 2

    ColumnLayout {
        id: settingsCol
        anchors.fill: parent
        anchors.margins: Style.marginL
        spacing: Style.marginM

        Text {
            text: "Keybind Manager 设置"
            font.pointSize: Style.fontSizeL
            font.weight: Font.Bold
            color: Color.mOnSurface
        }

        // ── Compositor selection ──
        Text {
            text: "合成器"
            font.pointSize: Style.fontSizeS
            font.weight: Font.DemiBold
            color: Color.mOnSurface
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Style.marginM

            Repeater {
                model: [
                    { label: "自动检测", value: "auto" },
                    { label: "Niri", value: "niri" },
                    { label: "Hyprland", value: "hyprland" }
                ]

                Rectangle {
                    required property var modelData
                    property bool isActive: (settings.compositor || "auto") === modelData.value

                    width: compLabel.implicitWidth + Style.marginM * 2
                    height: 32
                    radius: Style.radiusS
                    color: isActive ? Color.mPrimary : (compMouse.containsMouse ? Color.mSurfaceVariant : "transparent")
                    border.color: isActive ? "transparent" : Color.mOutlineVariant
                    border.width: isActive ? 0 : 1

                    Text {
                        id: compLabel
                        anchors.centerIn: parent
                        text: modelData.label
                        font.pointSize: Style.fontSizeS
                        color: isActive ? Color.mOnPrimary : Color.mOnSurface
                    }

                    MouseArea {
                        id: compMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            settings.compositor = modelData.value;
                            pluginApi.saveSettings();
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }

        // ── Custom config path ──
        Text {
            text: "自定义配置路径（留空使用默认路径）"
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
                id: pathField
                anchors.fill: parent
                anchors.leftMargin: Style.marginM
                anchors.rightMargin: Style.marginM
                verticalAlignment: TextInput.AlignVCenter
                color: Color.mOnSurface
                font.pointSize: Style.fontSizeS
                font.family: "monospace"
                selectByMouse: true
                selectionColor: Color.mPrimary
                text: settings.configPath || ""
                clip: true

                Text {
                    visible: !pathField.text && !pathField.activeFocus
                    text: "~/.config/niri/config.kdl"
                    font: pathField.font
                    color: Color.mOnSurfaceVariant
                }

                onEditingFinished: {
                    settings.configPath = text;
                    pluginApi.saveSettings();
                }
            }
        }

        // ── Show categories toggle ──
        RowLayout {
            Layout.fillWidth: true
            spacing: Style.marginM

            Text {
                text: "显示分类标签"
                font.pointSize: Style.fontSizeS
                color: Color.mOnSurface
                Layout.fillWidth: true
            }

            Rectangle {
                width: 44
                height: 24
                radius: 12
                color: (settings.showCategories !== false) ? Color.mPrimary : Color.mSurfaceVariant

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    color: Color.mSurface
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: (settings.showCategories !== false) ? undefined : parent.left
                    anchors.right: (settings.showCategories !== false) ? parent.right : undefined
                    anchors.leftMargin: 2
                    anchors.rightMargin: 2

                    Behavior on anchors.left { NumberAnimation { duration: 150 } }
                    Behavior on anchors.right { NumberAnimation { duration: 150 } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        settings.showCategories = !(settings.showCategories !== false);
                        pluginApi.saveSettings();
                    }
                }
            }
        }

        // ── Info ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: infoText.implicitHeight + Style.marginM * 2
            radius: Style.radiusS
            color: Qt.rgba(Color.mPrimary.r, Color.mPrimary.g, Color.mPrimary.b, 0.08)

            Text {
                id: infoText
                anchors.fill: parent
                anchors.margins: Style.marginM
                text: "💡 在 niri 配置中用 // #\"分类名\" 注释来定义分类\n快捷键修改后需要重启 niri 或执行 niri msg action load-config-file"
                font.pointSize: Style.fontSizeXS
                color: Color.mOnSurfaceVariant
                wrapMode: Text.Wrap
            }
        }
    }
}

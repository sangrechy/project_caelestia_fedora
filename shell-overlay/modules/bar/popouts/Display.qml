pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services

CustomMouseArea {
    id: root

    acceptedButtons: Qt.NoButton
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    onWheel: event => Displays.step(event.angleDelta.y < 0 ? 1 : -1)

    Column {
        id: content

        spacing: Tokens.spacing.medium
        width: Tokens.sizes.bar.batteryWidth

        StyledText {
            text: Tr.tr("Display: %1").arg(Displays.modeLabel)
        }

        StyledText {
            text: Displays.hasMultiple ? `${Displays.primaryName} + ${Displays.secondaryName}` : Tr.tr("Single display")
            color: Colours.palette.m3onSurfaceVariant
        }

        StyledRect {
            id: modesPill

            readonly property string current: Displays.currentMode
            readonly property Item activeBtn: {
                switch (current) {
                case "primary":
                    return primaryBtn;
                case "mirror":
                    return mirrorBtn;
                case "secondary":
                    return secondaryBtn;
                default:
                    return extendBtn;
                }
            }

            anchors.horizontalCenter: parent.horizontalCenter
            implicitWidth: modeRow.implicitWidth + Tokens.padding.extraSmall * 2
            implicitHeight: modeRow.implicitHeight + Tokens.padding.extraSmall * 2

            color: Colours.tPalette.m3surfaceContainer
            radius: Tokens.rounding.full

            StyledRect {
                id: indicator

                x: modeRow.x + (modesPill.activeBtn?.x ?? 0)
                y: modeRow.y
                width: modesPill.activeBtn?.width ?? 0
                height: modesPill.activeBtn?.height ?? 0

                color: Colours.palette.m3primary
                radius: Tokens.rounding.full

                Behavior on x {
                    Anim {}
                }
            }

            Row {
                id: modeRow

                anchors.centerIn: parent
                spacing: Tokens.spacing.small

                ModeBtn {
                    id: primaryBtn
                    mode: "primary"
                    icon: Displays.primaryIsLaptop ? "laptop_mac" : "desktop_windows"
                }

                ModeBtn {
                    id: extendBtn
                    mode: "extend"
                    icon: "monitor"
                }

                ModeBtn {
                    id: mirrorBtn
                    mode: "mirror"
                    icon: "filter_none"
                }

                ModeBtn {
                    id: secondaryBtn
                    mode: "secondary"
                    icon: "desktop_windows"
                }
            }
        }

        component ModeBtn: Item {
            required property string icon
            required property string mode

            implicitWidth: iconItem.implicitHeight + Tokens.padding.small
            implicitHeight: iconItem.implicitHeight + Tokens.padding.small

            StateLayer {
                radius: Tokens.rounding.full
                color: modesPill.current === parent.mode ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                onClicked: Displays.setMode(parent.mode)
            }

            MaterialIcon {
                id: iconItem

                anchors.centerIn: parent

                text: parent.icon
                fontStyle: Tokens.font.icon.large
                color: modesPill.current === parent.mode ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                fill: modesPill.current === parent.mode ? 1 : 0

                Behavior on fill {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }
        }
    }
}

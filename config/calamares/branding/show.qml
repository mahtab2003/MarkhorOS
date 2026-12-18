/* Markhor OS installer slideshow. GPL-3.0-or-later.
   Real Markhor screenshots (demo user), one honest line each.
   @V@ is replaced with the OS version by apply.py. */
import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation

    Timer {
        interval: 7000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    function onActivate() { presentation.currentSlide = 0; }
    function onLeave() {}

    Slide {
        Image {
            id: shot1
            source: "slide-desktop.png"
            // Slide is y=20%/height=70% of the frame (Calamares Slide.qml),
            // so size by available height or the caption clips.
            width: Math.min(parent.width - 80, (parent.height - 96) * 16 / 9)
            height: width * 9 / 16
            fillMode: Image.PreserveAspectFit
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 8
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: shot1.bottom
            anchors.topMargin: 16
            width: Math.min(parent.width - 48, 640)
            horizontalAlignment: Text.Center
            wrapMode: Text.WordWrap
            font.family: "Inter"
            font.pixelSize: 14
            color: "#1d1d1f"
            text: qsTr("<b>Installing Markhor OS @V@.</b><br/>" +
                  "Markhor, a macOS-inspired desktop written in Rust, on Debian stable.")
        }
    }

    Slide {
        Image {
            id: shot2
            source: "slide-settings.png"
            // Slide is y=20%/height=70% of the frame (Calamares Slide.qml),
            // so size by available height or the caption clips.
            width: Math.min(parent.width - 80, (parent.height - 96) * 16 / 9)
            height: width * 9 / 16
            fillMode: Image.PreserveAspectFit
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 8
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: shot2.bottom
            anchors.topMargin: 16
            width: Math.min(parent.width - 48, 640)
            horizontalAlignment: Text.Center
            wrapMode: Text.WordWrap
            font.family: "Inter"
            font.pixelSize: 14
            color: "#1d1d1f"
            text: qsTr("<b>Everything is customisable.</b><br/>" +
                  "Appearance, Dock, login screen, animations - real controls, no dead toggles.")
        }
    }

    Slide {
        Image {
            id: shot3
            source: "slide-mission.png"
            // Slide is y=20%/height=70% of the frame (Calamares Slide.qml),
            // so size by available height or the caption clips.
            width: Math.min(parent.width - 80, (parent.height - 96) * 16 / 9)
            height: width * 9 / 16
            fillMode: Image.PreserveAspectFit
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 8
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: shot3.bottom
            anchors.topMargin: 16
            width: Math.min(parent.width - 48, 640)
            horizontalAlignment: Text.Center
            wrapMode: Text.WordWrap
            font.family: "Inter"
            font.pixelSize: 14
            color: "#1d1d1f"
            text: qsTr("<b>Light, and honest about it.</b><br/>" +
                  "A hobby project built with AI assistance. No warranty; errors are expected. " +
                  "Updates come from Debian, exactly like Debian.")
        }
    }
}

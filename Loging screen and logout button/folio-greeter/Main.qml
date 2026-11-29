import QtQuick

// The greeter's face follows the desktop's shell style, so switching styles never needs sudo:
// folio-sddm-sync writes style=nyx into the palette data while the shell draws Nyx in dark mode,
// and anything else (or no data yet) keeps Folio. Nyx signs in a listed user, so with no users
// to list Folio's typed user name takes over. If the Nyx face cannot load, Folio draws instead:
// a greeter must always leave a way to sign in.
Item {
    id: root

    property bool nyxBroken
    readonly property bool nyx: config.stringValue("style") === "nyx"
        && config.stringValue("mode") === "dark" && userModel.count > 0 && !nyxBroken

    Loader {
        anchors.fill: parent
        focus: true
        source: root.nyx ? "nyx/NyxFace.qml" : "FolioFace.qml"
        onStatusChanged: {
            if (status === Loader.Error && root.nyx) {
                console.warn("greeter: the Nyx face did not load; drawing Folio");
                root.nyxBroken = true;
            }
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland

// Notification server for the Hyprland session (replaces dunst there).
// Popups appear top-right on the focused screen, newest on top, at most 5.
// Everything stays in history until dismissed or cleared.
//
//   qs ipc call notifications center    notification center: all of them (Super+`)
//   qs ipc call notifications history   re-show the latest closed one
//   qs ipc call notifications clear     dismiss everything             (Super+Shift+`)
//   qs ipc call notifications dnd       do not disturb on/off          (Super+Shift+N)
//
// Do not disturb holds back popups except critical ones; the bar shows DND.
// Same stack tag (x-dunst-stack-tag / x-canonical-private-synchronous)
// replaces the older notification, so brightness/recording don't pile up.
Scope {
    id: root

    property var popups: []
    property var arrived: ({})          // notification id → arrival time (ms), for "5 min ago"
    readonly property bool centerOpen: center.open
    readonly property int trackedCount: server.trackedNotifications.values.length
    readonly property bool trackedCritical: server.trackedNotifications.values.some(n => n.urgency === NotificationUrgency.Critical)

    onTrackedCountChanged: Status.notifCount = trackedCount
    onTrackedCriticalChanged: Status.notifHasCritical = trackedCritical
    onCenterOpenChanged: Status.notifCenterOpen = centerOpen
    Component.onCompleted: {
        Status.notifCount = trackedCount;
        Status.notifHasCritical = trackedCritical;
        Status.notifCenterOpen = centerOpen;
    }

    function tagOf(n) {
        const h = n.hints || {};
        return h["x-dunst-stack-tag"] || h["x-canonical-private-synchronous"] || "";
    }
    function show(n) { popups = [n].concat(popups.filter(p => p !== n)).slice(0, 5) }
    function hide(n) { popups = popups.filter(p => p !== n) }
    // re-show the latest notification that isn't on screen
    function historyPop() {
        const list = Array.from(server.trackedNotifications.values).filter(n => popups.indexOf(n) < 0);
        if (list.length > 0) show(list[list.length - 1]);
    }
    function toggleCenter() {
        center.targetScreen = "";
        center.open = !center.open;
        if (center.open) popups = [];   // the center shows them; don't overlap
    }
    function toggleCenterFromBar(screenName) {
        if (!center.open && Date.now() - center.closedByGrab < 300) return;
        center.targetScreen = screenName || "";
        center.open = !center.open;
        if (center.open) popups = [];
    }
    Connections {
        target: Status
        function onNotifToggleRequested(screenName) { root.toggleCenterFromBar(screenName) }
    }
    function clearAll() {
        for (const n of Array.from(server.trackedNotifications.values)) n.dismiss();
        popups = [];
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: n => {
            n.tracked = true;
            const a = Object.assign({}, root.arrived); a[n.id] = Date.now(); root.arrived = a;
            const tag = root.tagOf(n);
            if (tag !== "") {
                for (const old of Array.from(server.trackedNotifications.values))
                    if (old !== n && root.tagOf(old) === tag) old.dismiss();
            }
            if (Status.dnd && n.urgency !== NotificationUrgency.Critical) return;
            if (center.open) return;    // it appears in the open center instead
            root.show(n);
        }
    }

    IpcHandler {
        target: "notifications"

        function center(): void { root.toggleCenter() }
        function history(): void { root.historyPop() }
        function clear(): void { root.clearAll() }
        function dnd(): void { Status.toggleDnd() }
    }

    readonly property var notifServer: server   // passed on under another name (see below)
    NotificationCenter { id: center; server: root.notifServer; owner: root }

    PanelWindow {
        id: win

        screen: {
            const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
            for (const s of Quickshell.screens) if (s.name === name) return s;
            return Quickshell.screens[0];
        }
        visible: root.popups.length > 0

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "horizon-notifications"
        exclusionMode: ExclusionMode.Ignore
        anchors.top: true
        anchors.right: true
        margins.top: 6
        margins.right: 6
        implicitWidth: 400
        implicitHeight: Math.max(1, stack.implicitHeight + 20)
        color: "transparent"

        Column {
            id: stack
            x: 10
            y: 10
            width: win.width - 20
            spacing: 8

            move: Transition { NumberAnimation { properties: "y"; duration: Theme.normal; easing.type: Easing.OutQuint } }

            Repeater {
                model: root.popups
                delegate: NotificationCard {
                    onTimedOut: root.hide(notif)
                    Connections {
                        target: notif
                        function onClosed() { root.hide(notif) }
                    }
                }
            }
        }
    }
}

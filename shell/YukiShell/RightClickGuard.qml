import QtQuick

// One goes in every window. Qt 6.12 turns a right-press that nothing takes into a context-menu event, and one at the
// window's pixel 0,0 (the screen corner, for a full-screen or top-left window) reads a focus item that a window without
// the keyboard doesn't have, and crashes the shell (QQuickDeliveryAgentPrivate::contextMenuTargets). Qt skips that event
// when a right-button TapHandler watches the press; this passive watch takes no clicks from anything else.
TapHandler { acceptedButtons: Qt.RightButton }

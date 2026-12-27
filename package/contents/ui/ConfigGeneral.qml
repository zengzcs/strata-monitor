import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: page
    width: childrenRect.width
    height: childrenRect.height

    property alias cfg_url: urlField.text
    property alias cfg_intervalMs: intervalSpin.value

    TextField {
        id: urlField
        Kirigami.FormData.label: i18n("Metrics URL:")
        placeholderText: "http://192.168.1.100:8080/metrics"
        implicitWidth: Kirigami.Units.gridUnit * 24
    }

    SpinBox {
        id: intervalSpin
        Kirigami.FormData.label: i18n("Refresh (ms):")
        from: 250
        to: 60000
        stepSize: 250
        editable: true
    }
}
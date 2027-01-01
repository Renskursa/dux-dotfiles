import QtQuick
import qs.Common

// Where code is typed: with the numbers of the lines and, where KDE's syntax-highlighting is installed, in colours.
Rectangle {
    id: root

    property alias text: editor.text
    property alias readOnly: editor.readOnly
    property string language: "QML" // or GLSL, JSON, JavaScript, Python
    property int wrong: 0 // the line with a mistake
    signal edited
    signal save

    function show(line: int): void {
        const at = text.split("\n").slice(0, line - 1).reduce((all, l) => all + l.length + 1, 0);
        editor.cursorPosition = Math.min(at, editor.length);
        editor.forceActiveFocus();
    }
    function take(): void {
        editor.forceActiveFocus();
    }

    radius: Theme.cornerRadius
    color: Theme.surfaceContainerHighest

    property var colours: null
    onLanguageChanged: if (colours) colours.definition = language
    readonly property string light: Theme.isLightMode ? "Breeze Light" : "Breeze Dark"
    onLightChanged: if (colours) colours.theme = light
    Component.onCompleted: {
        try {
            colours = Qt.createQmlObject("import org.kde.syntaxhighlighting\nSyntaxHighlighter {}", editor, "colours");
            colours.textEdit = editor;
            colours.theme = light;
            colours.definition = language;
        } catch (e) {} // in one colour then
    }

    Flickable {
        id: scroll
        anchors { fill: parent; margins: Theme.spacingM; leftMargin: Theme.spacingS }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: Math.max(width, editor.x + editor.implicitWidth)
        contentHeight: Math.max(height, editor.implicitHeight)

        Rectangle {
            readonly property real tall: editor.contentHeight / Math.max(1, editor.lineCount)
            visible: root.wrong > 0 && root.wrong <= editor.lineCount
            y: (root.wrong - 1) * tall
            width: scroll.contentWidth
            height: tall
            color: Theme.error
            opacity: 0.22
        }
        Text {
            id: numbers
            horizontalAlignment: Text.AlignRight
            text: Array.from({ length: editor.lineCount }, (_, i) => i + 1).join("\n")
            font: editor.font
            color: Theme.surfaceVariantText
            opacity: 0.55
        }
        TextEdit {
            id: editor
            x: numbers.width + 14
            width: scroll.contentWidth - x
            height: scroll.contentHeight
            color: Theme.surfaceText
            selectionColor: Theme.primary
            selectedTextColor: Theme.onPrimary
            selectByMouse: true
            activeFocusOnTab: true
            textFormat: TextEdit.PlainText
            font { family: Theme.monoFontFamily; pixelSize: Theme.fontSizeSmall }
            onTextChanged: root.edited()
            onCursorRectangleChanged: {
                const c = cursorRectangle;
                if (!activeFocus)
                    return;
                scroll.contentX = c.x + x + 12 < scroll.width ? 0 : Math.max(Math.min(scroll.contentX, c.x), c.x + x + 12 - scroll.width);
                scroll.contentY = Math.max(Math.min(scroll.contentY, c.y), c.y + c.height - scroll.height);
            }
            Keys.onTabPressed: if (!readOnly) insert(cursorPosition, "    ")
            Keys.onPressed: event => {
                if (event.key === Qt.Key_S && event.modifiers & Qt.ControlModifier) {
                    root.save();
                    event.accepted = true;
                } else if (!readOnly && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) { // as far in as this line, or one step more
                    const line = text.slice(0, cursorPosition).split("\n").pop();
                    remove(selectionStart, selectionEnd);
                    insert(cursorPosition, "\n" + /^ */.exec(line)[0] + (/[{[(]$/.test(line) ? "    " : ""));
                    event.accepted = true;
                }
            }
        }
    }
}

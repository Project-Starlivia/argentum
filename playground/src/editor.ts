import * as monaco from "monaco-editor-core";
import EditorWorker from "monaco-editor-core/esm/vs/editor/common/services/editorWebWorkerMain.js?worker";
import type { Diagnostic } from "./argentum";

self.MonacoEnvironment = { getWorker: () => new EditorWorker() };

const language = "argentum";

monaco.languages.register({ id: language, extensions: [".ag"] });
monaco.languages.setLanguageConfiguration(language, {
  comments: { lineComment: "#" },
  brackets: [
    ["[", "]"],
    ["{", "}"],
  ],
});
// No colours yet: they will come from the TextMate grammar, through Shiki
// (`shikiToMonaco`), once the grammar is written.

const dark = matchMedia("(prefers-color-scheme: dark)");
const theme = () => (dark.matches ? "vs-dark" : "vs");

export function createEditor(
  element: HTMLElement,
  source: string,
  onChange: (source: string) => void,
) {
  const editor = monaco.editor.create(element, {
    value: source,
    language,
    theme: theme(),
    automaticLayout: true,
    minimap: { enabled: false },
    scrollBeyondLastLine: false,
    fontSize: 14,
    // Indentation is tabs, and a space there is an error: show both.
    insertSpaces: false,
    detectIndentation: false,
    tabSize: 4,
    renderWhitespace: "all",
    // Control characters are errors too.
    renderControlCharacters: true,
  });
  dark.addEventListener("change", () => monaco.editor.setTheme(theme()));
  const model = editor.getModel()!;
  let loading = false;
  model.onDidChangeContent(() => {
    if (!loading) onChange(model.getValue());
  });

  return {
    /**
     * Puts `source` in the editor, without calling `onChange`. Returns
     * whether the editor holds it as it is: it reads a CR without LF as a
     * line break, and drops a U+FEFF at the start.
     */
    setSource(source: string): boolean {
      loading = true;
      model.setValue(source);
      loading = false;
      return model.getValue() === source;
    },
    /** Marks the place of the error, or removes the mark. */
    mark(error: Diagnostic | null) {
      monaco.editor.setModelMarkers(
        model,
        language,
        error
          ? [
              {
                severity: monaco.MarkerSeverity.Error,
                code: error.code,
                message: error.help
                  ? `${error.message}\nhelp: ${error.help}`
                  : error.message,
                startLineNumber: error.start.line,
                startColumn: error.start.column,
                endLineNumber: error.end.line,
                endColumn: error.end.column,
              },
            ]
          : [],
      );
    },
    reveal(error: Diagnostic) {
      editor.setPosition({
        lineNumber: error.start.line,
        column: error.start.column,
      });
      editor.revealPositionInCenterIfOutsideViewport(editor.getPosition()!);
      editor.focus();
    },
  };
}

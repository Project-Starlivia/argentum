import { indentWithTab } from "@codemirror/commands";
import { indentUnit } from "@codemirror/language";
import { type Diagnostic as Mark, lintGutter, setDiagnostics } from "@codemirror/lint";
import { Compartment, EditorState } from "@codemirror/state";
import { EditorView, highlightWhitespace, keymap } from "@codemirror/view";
import { basicSetup } from "codemirror";
import type { Diagnostic, Position } from "./argentum";

// No colours yet: they will come from the tree-sitter grammar, run by
// web-tree-sitter, once the grammar is in the repository.

export function createEditor(
  parent: HTMLElement,
  onChange: (source: string) => void,
) {
  const dark = matchMedia("(prefers-color-scheme: dark)");
  const scheme = new Compartment();
  // True while an example is being put in: `onChange` is not called then.
  let loading = false;
  const view = new EditorView({
    parent,
    extensions: [
      basicSetup,
      scheme.of(EditorView.darkTheme.of(dark.matches)),
      // Only LF ends a line here, so the text is kept as it is: the CR of a
      // CRLF, a CR without LF and a U+FEFF stay, and are shown as marks.
      EditorState.lineSeparator.of("\n"),
      // Indentation is tabs, and a space there is an error: show both.
      EditorState.tabSize.of(4),
      indentUnit.of("\t"),
      keymap.of([indentWithTab]),
      highlightWhitespace(),
      lintGutter(),
      EditorView.updateListener.of((update) => {
        if (update.docChanged && !loading) onChange(update.state.doc.toString());
      }),
    ],
  });

  dark.addEventListener("change", () => {
    view.dispatch({
      effects: scheme.reconfigure(EditorView.darkTheme.of(dark.matches)),
    });
  });

  /** Where `position` is in the text. The parser counts lines by LF too. */
  function offset(position: Position): number {
    const doc = view.state.doc;
    const line = doc.line(Math.min(position.line, doc.lines));
    // A U+FEFF at the start of the text has no column.
    const bom = position.line === 1 && line.text.startsWith("﻿") ? 1 : 0;
    return Math.min(line.from + position.column - 1 + bom, line.to);
  }

  return {
    /** Puts `source` in the editor, without calling `onChange`. */
    setSource(source: string) {
      loading = true;
      view.dispatch({
        changes: { from: 0, to: view.state.doc.length, insert: source },
      });
      loading = false;
    },
    /** Marks the place of the error, or removes the mark. */
    mark(error: Diagnostic | null) {
      const marks: Mark[] = [];
      if (error) {
        const from = offset(error.start);
        marks.push({
          from,
          to: Math.max(offset(error.end), from),
          severity: "error",
          source: error.code,
          message: error.help
            ? `${error.message}\nhelp: ${error.help}`
            : error.message,
        });
      }
      view.dispatch(setDiagnostics(view.state, marks));
    },
    reveal(error: Diagnostic) {
      view.dispatch({
        selection: { anchor: offset(error.start) },
        scrollIntoView: true,
      });
      view.focus();
    },
  };
}

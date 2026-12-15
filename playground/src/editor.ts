import { indentWithTab } from "@codemirror/commands";
import { indentUnit } from "@codemirror/language";
import { type Diagnostic as Mark, lintGutter, setDiagnostics } from "@codemirror/lint";
import { Compartment, EditorState } from "@codemirror/state";
import { EditorView, keymap } from "@codemirror/view";
import { basicSetup } from "codemirror";
import type { AgDiagnostic, AgPosition } from "@starlivia/argentum";
import { highlighting } from "./highlight";

export function createEditor(
  parent: HTMLElement,
  source: string,
  onChange: (source: string) => void,
) {
  const dark = matchMedia("(prefers-color-scheme: dark)");
  const scheme = new Compartment();
  const colours = highlighting();
  const view = new EditorView({
    parent,
    doc: source,
    extensions: [
      basicSetup,
      scheme.of(EditorView.darkTheme.of(dark.matches)),
      // Only LF ends a line here, so the text is kept as it is: the CR of a
      // CRLF, a CR without LF and a U+FEFF stay, and are shown as marks.
      EditorState.lineSeparator.of("\n"),
      // Indentation is two spaces, and a tab is read as two columns.
      EditorState.tabSize.of(2),
      indentUnit.of("  "),
      keymap.of([indentWithTab]),
      lintGutter(),
      colours.extension,
      EditorView.updateListener.of((update) => {
        if (update.docChanged) onChange(update.state.doc.toString());
      }),
    ],
  });

  // Without the grammar the text is shown without colours.
  colours.start(view).catch((error) => console.error(error));

  dark.addEventListener("change", () => {
    view.dispatch({
      effects: scheme.reconfigure(EditorView.darkTheme.of(dark.matches)),
    });
  });

  /** Where `position` is in the text. The parser counts lines by LF too. */
  function offset(position: AgPosition): number {
    const doc = view.state.doc;
    const line = doc.line(Math.min(position.line, doc.lines));
    // A U+FEFF at the start of the text has no column.
    const bom = position.line === 1 && line.text.startsWith("﻿") ? 1 : 0;
    return Math.min(line.from + position.column - 1 + bom, line.to);
  }

  return {
    /** Marks the place of the error, or removes the mark. */
    mark(error: AgDiagnostic | null) {
      const marks: Mark[] = [];
      if (error) {
        const from = offset(error.span.start);
        marks.push({
          from,
          to: Math.max(offset(error.span.end), from),
          severity: "error",
          source: error.code,
          message: error.help
            ? `${error.message}\nhelp: ${error.help}`
            : error.message,
        });
      }
      view.dispatch(setDiagnostics(view.state, marks));
    },
    reveal(error: AgDiagnostic) {
      view.dispatch({
        selection: { anchor: offset(error.span.start) },
        scrollIntoView: true,
      });
      view.focus();
    },
  };
}

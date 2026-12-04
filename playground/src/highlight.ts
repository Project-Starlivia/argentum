// The colours: the tree-sitter grammar of this repository, run in the page
// by web-tree-sitter, as tree-sitter's own playground does. The query of
// the grammar says what each part is, and the part gets a class of that
// name: `string.escape` gets `ts-string ts-string-escape`.
import { StateEffect, StateField, type Extension } from "@codemirror/state";
import { Decoration, type DecorationSet, EditorView } from "@codemirror/view";
import { Language, Parser, Query } from "web-tree-sitter";
import runtimeUrl from "web-tree-sitter/web-tree-sitter.wasm?url";
import grammarUrl from "@grammar/tree-sitter-argentum.wasm?url";
import highlights from "@grammar/queries/highlights.scm?raw";

const setMarks = StateEffect.define<DecorationSet>();

const marks = StateField.define<DecorationSet>({
  create: () => Decoration.none,
  update(value, transaction) {
    for (const effect of transaction.effects) {
      if (effect.is(setMarks)) return effect.value;
    }
    // Until the text is read again, the marks move with it.
    return value.map(transaction.changes);
  },
  provide: (field) => EditorView.decorations.from(field),
});

const classes = (capture: string) =>
  capture
    .split(".")
    .map((_, i, parts) => "ts-" + parts.slice(0, i + 1).join("-"))
    .join(" ");

/** The extension, and `start`, which loads the grammar and colours `view`. */
export function highlighting(): {
  extension: Extension;
  start(view: EditorView): Promise<void>;
} {
  let colour: ((view: EditorView) => void) | null = null;
  return {
    extension: [
      marks,
      EditorView.updateListener.of((update) => {
        if (update.docChanged) colour?.(update.view);
      }),
    ],
    async start(view) {
      await Parser.init({ locateFile: () => runtimeUrl });
      const language = await Language.load(grammarUrl);
      const parser = new Parser();
      parser.setLanguage(language);
      const query = new Query(language, highlights);
      colour = (view) => {
        // The whole text is read each time: a document here is small.
        const tree = parser.parse(view.state.doc.toString());
        if (!tree) return;
        // Of two names for one part, the later in the query is used.
        const byPlace = new Map<string, { from: number; to: number; name: string }>();
        for (const { name, node } of query.captures(tree.rootNode)) {
          if (node.endIndex > node.startIndex) {
            byPlace.set(`${node.startIndex}:${node.endIndex}`, {
              from: node.startIndex,
              to: node.endIndex,
              name,
            });
          }
        }
        tree.delete();
        const set = Decoration.set(
          [...byPlace.values()].map(({ from, to, name }) =>
            Decoration.mark({ class: classes(name) }).range(from, to),
          ),
          true,
        );
        view.dispatch({ effects: setMarks.of(set) });
      };
      colour(view);
    },
  };
}

// The TextMate grammar and the tree-sitter grammar give every character of
// every valid case in tests/ the same color.
//
// The tree-sitter grammar reads a file as the parser does, and it is checked
// against the cases by itself (tree-sitter-argentum/test/cases.mjs). So what
// its query captures is what each character is.
//
// It needs the grammar built for the web: `npm run grammar`.

import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import { test } from 'node:test';
import { Language, Parser, Query } from 'web-tree-sitter';
import { root, tokenize } from './tokens.mjs';

const require = createRequire(import.meta.url);

// What a scope of the TextMate grammar is in the query of the tree-sitter
// grammar. The innermost scope that is here says what a token is.
const CAPTURES = [
  ['constant.character.escape', 'string.special'],
  ['comment', 'comment'],
  ['support.type.property-name', 'property'],
  ['string', 'string'],
  ['constant.numeric', 'number'],
  ['constant.language', 'constant.builtin'],
  ['keyword.operator.null', 'punctuation.special'],
  ['punctuation.definition.list-object', 'punctuation.special'],
  ['punctuation.separator', 'punctuation.delimiter'],
  ['punctuation.definition.inline-list', 'punctuation.bracket'],
  ['punctuation.definition.inline-objects', 'punctuation.bracket'],
  ['punctuation.definition.bracket-list', 'punctuation.bracket'],
  ['punctuation.definition.bracket-objects', 'punctuation.bracket'],
];

function captureOf(scopes) {
  for (const name of scopes.toReversed()) {
    for (const [scope, capture] of CAPTURES) {
      if (name === `${scope}.argentum` || name.startsWith(`${scope}.`)) {
        return capture;
      }
    }
  }
  return null;
}

/** What each character of `text` is by the TextMate grammar. */
function byTextMate(text) {
  const kinds = new Array(text.length).fill(null);
  let offset = 0;
  const lines = text.split(/\r?\n/);
  tokenize(text).forEach((tokens, i) => {
    for (const token of tokens) {
      kinds.fill(captureOf(token.scopes), offset + token.start, offset + token.end);
    }
    offset += lines[i].length;
    offset += text.startsWith('\r\n', offset) ? 2 : 1;
  });
  return kinds;
}

const grammarDir = join(root, 'tree-sitter-argentum');
await Parser.init({
  locateFile: () => require.resolve('web-tree-sitter/web-tree-sitter.wasm'),
});
const language = await Language.load(join(grammarDir, 'tree-sitter-argentum.wasm'));
const parser = new Parser();
parser.setLanguage(language);
const query = new Query(
  language,
  readFileSync(join(grammarDir, 'queries', 'highlights.scm'), 'utf8'),
);

/** What each character of `text` is by the tree-sitter grammar. */
function byTreeSitter(text) {
  const tree = parser.parse(text);
  const captures = query.captures(tree.rootNode).map(({ name, node }) => ({
    name,
    from: node.startIndex,
    to: node.endIndex,
  }));
  tree.delete();
  // A part inside another is written after it. Of two names for one part,
  // the later in the query is used.
  captures.sort((a, b) => (b.to - b.from) - (a.to - a.from));
  const kinds = new Array(text.length).fill(null);
  for (const { name, from, to } of captures) kinds.fill(name, from, to);
  return kinds;
}

const valid = join(root, 'tests', 'valid');

for (const name of readdirSync(valid).sort()) {
  test(name, () => {
    // VS Code takes a BOM away before the grammar sees the text.
    const text = readFileSync(join(valid, name, 'input.ag'), 'utf8').replace(/^﻿/, '');
    const expected = byTreeSitter(text);
    const actual = byTextMate(text);
    const differences = [];
    for (let i = 0; i < text.length; i++) {
      // Whitespace has no color.
      if (/\s/.test(text[i]) || expected[i] === actual[i]) continue;
      const line = text.slice(0, i).split('\n').length;
      const column = i - text.lastIndexOf('\n', i - 1);
      differences.push(
        `${line}:${column} ${JSON.stringify(text[i])}: ` +
        `tree-sitter ${expected[i]}, TextMate ${actual[i]}`,
      );
    }
    assert.deepEqual(differences, []);
  });
}

// Reads a text with the TextMate grammar, by the library VS Code uses.

import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import oniguruma from 'vscode-oniguruma';
import textmate from 'vscode-textmate';

const require = createRequire(import.meta.url);

export const root = fileURLToPath(new URL('../../..', import.meta.url));

const grammarPath = fileURLToPath(
  new URL('../syntaxes/argentum.tmLanguage.json', import.meta.url),
);

const wasm = readFileSync(require.resolve('vscode-oniguruma/release/onig.wasm'));
const onigLib = oniguruma.loadWASM(wasm.buffer).then(() => ({
  createOnigScanner: patterns => new oniguruma.OnigScanner(patterns),
  createOnigString: text => new oniguruma.OnigString(text),
}));

const registry = new textmate.Registry({
  onigLib,
  loadGrammar: async () =>
    textmate.parseRawGrammar(readFileSync(grammarPath, 'utf8'), grammarPath),
});

const grammar = await registry.loadGrammar('source.argentum');

/**
 * The tokens of `text`, one list for each line. A token is
 * `{ start, end, text, scopes }`: `start` and `end` are places in the line,
 * and `scopes` go from `source.argentum` to the innermost.
 */
export function tokenize(text) {
  let stack = textmate.INITIAL;
  return text.split(/\r?\n/).map(line => {
    const result = grammar.tokenizeLine(line, stack);
    stack = result.ruleStack;
    return result.tokens
      // The token after the end of the line.
      .filter(token => token.startIndex < line.length)
      .map(token => ({
        start: token.startIndex,
        end: Math.min(token.endIndex, line.length),
        text: line.slice(token.startIndex, token.endIndex),
        scopes: token.scopes,
      }));
  });
}

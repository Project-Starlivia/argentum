// Runs the grammar over the cases in tests/ at the root of the repository:
//
// - every valid case parses without an error;
// - every invalid case has an error, except the ones in `UNSEEN`, which
//   parse without one.
//
// Run it in tree-sitter-argentum/, after `tree-sitter generate`:
//
//     npm run cases

import { spawnSync } from 'node:child_process';
import { mkdtempSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

// The invalid cases whose error the grammar does not see, and why. The
// grammar reads them as if they were valid.
const UNSEEN = {
  // A character that cannot be written directly is not looked for.
  '001-control-char': 'bad-char',
  '093-bad-char-c1-control': 'bad-char',
  '094-bad-char-c1-control-last': 'bad-char',
  '095-bad-char-bom-in-value': 'bad-char',
  '096-bad-char-bom-second-line': 'bad-char',
  '097-bad-char-bom-twice': 'bad-char',
  '098-bad-char-not-a-character': 'bad-char',
  '099-bad-char-not-a-character-ffff': 'bad-char',
  // How deep brackets are nested is not counted.
  '064-inline-limit-list': 'inline-limit',
  '081-inline-limit-objects': 'inline-limit',
  '082-inline-limit-list-and-objects': 'inline-limit',
};

const grammar = join(dirname(fileURLToPath(import.meta.url)), '..');
const tests = join(grammar, '..', 'tests');

/** Whether each case of tests/<kind> parses without an error. */
function parse(kind) {
  const names = readdirSync(join(tests, kind)).sort();
  const paths = names.map(name => join(tests, kind, name, 'input.ag'));
  const cli = join(grammar, 'node_modules', 'tree-sitter-cli', 'cli.js');
  // The paths go in a file: they are too many for one command on Windows.
  const scratch = mkdtempSync(join(tmpdir(), 'argentum-cases-'));
  const list = join(scratch, 'paths.txt');
  writeFileSync(list, paths.map(path => path + '\n').join(''));
  const result = spawnSync(
    process.execPath,
    [cli, 'parse', '--json-summary', '--paths', list],
    { cwd: grammar, encoding: 'utf8', maxBuffer: 1 << 26 },
  );
  rmSync(scratch, { recursive: true });
  const start = result.stdout.indexOf('{\n');
  if (start < 0) {
    throw new Error(`tree-sitter parse failed:\n${result.stdout}\n${result.stderr}`);
  }
  const summaries = JSON.parse(result.stdout.slice(start)).parse_summaries;
  if (summaries.length !== names.length) {
    throw new Error(`${names.length} cases in ${kind}, ${summaries.length} parsed`);
  }
  return names.map((name, i) => ({ name, successful: summaries[i].successful }));
}

const failures = [];

for (const { name, successful } of parse('valid')) {
  if (!successful) failures.push(`valid/${name}: an error`);
}

const invalid = parse('invalid');
for (const { name, successful } of invalid) {
  if (name in UNSEEN && !successful) {
    failures.push(`invalid/${name}: an error, but it is in UNSEEN`);
  }
  if (!(name in UNSEEN) && successful) {
    failures.push(`invalid/${name}: no error`);
  }
}
for (const name of Object.keys(UNSEEN)) {
  if (!invalid.some(c => c.name === name)) {
    failures.push(`invalid/${name}: in UNSEEN, but there is no such case`);
  }
}

if (failures.length > 0) {
  console.error(failures.join('\n'));
  process.exit(1);
}
console.log('The grammar agrees with the cases in tests/.');

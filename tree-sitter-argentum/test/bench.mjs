// How fast the grammar reads: the time `tree-sitter parse` takes for texts
// like those of benches/texts_test.mbt, three times as long.
//
// Run it in tree-sitter-argentum/, after `tree-sitter generate`:
//
//     npm run bench
//
// With the folder of another grammar that reads YAML, the same data
// written in YAML is read by it too, to compare:
//
//     npm run bench -- ../../tree-sitter-yaml
//
// The times are those of the best of `RUNS` runs. They are only to compare
// one grammar with another on one machine.

import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const RUNS = 7;
// The YAML grammar counts lines in 16 bits: no text has 32768 lines.
const TIMES = 3;

const grammar = join(dirname(fileURLToPath(import.meta.url)), '..');
const other = process.argv[2] ? resolve(process.argv[2]) : null;

const repeat = (count, line) =>
  Array.from({ length: count * TIMES }, (_, i) => line(i)).join('');

const records = tab => repeat(1000, i =>
  `- id: ${i}\n` +
  `${tab}name: item-${i}\n` +
  `${tab}price: ${i}.125\n` +
  `${tab}ratio: 0.457\n` +
  `${tab}active: true\n` +
  `${tab}note: null\n` +
  `${tab}tags: [alpha, beta, gamma]\n` +
  `${tab}meta:\n` +
  `${tab}${tab}count: ${i * 3}\n` +
  `${tab}${tab}label: "quoted label ${i}"\n`);

const lines = (count, name, value) =>
  repeat(count, i => `${name}${i}: ${value(i)}\n`);

const words = i => `the value of line ${i}, with some words`;

const NESTED_DEPTH = 16;
const nested = tab => repeat(300, i => {
  let text = `n${i}:\n`;
  for (let level = 1; level <= NESTED_DEPTH; level++) {
    text += `${tab.repeat(level)}v: ${level}\n`;
    if (level < NESTED_DEPTH) text += `${tab.repeat(level)}below:\n`;
  }
  return text;
});

const MULTILINE_LINES = 8;
const multiline = (open, indent, close) => repeat(500, i => {
  let text = `text${i}${open}\n`;
  for (let j = 0; j < MULTILINE_LINES; j++) {
    text += `${indent}line ${j} of the text ${i}, with some words\n`;
  }
  return text + close;
});

// What Argentum and YAML write the same way.
const same = {
  strings: lines(5000, 'key', words),
  quoted: lines(5000, 'key', i => `"${words(i)}"`),
  escapes: lines(
    5000,
    'key',
    i => `"line ${i}: a \\"quoted\\" word,\\ta tab and a \\\\ backslash"`,
  ),
  numbers: repeat(2000, i => `n${i}: ${i}\nf${i}: ${i}.5\ne${i}: ${i}e3\n`),
  list: repeat(5000, i => `- the item ${i} of a list\n`),
  brackets: lines(
    2000,
    'row',
    i => `[${i}, 2.5, true, word, "two words", [a, b], {x: 1, y: abc}]`,
  ),
  named: lines(
    2000,
    'row',
    i => `[id: ${i}, ratio: 2.5, on: true, name: word, text: "two words"]`,
  ),
  commented: repeat(
    3000,
    i => `# a comment about the line ${i}, which is passed over\n\nkey${i}: value ${i}\n`,
  ),
};

const texts = {
  ag: {
    ...same,
    records: records('\t'),
    nested: nested('\t'),
    multiline: multiline(': "', '\t', '\t"\n'),
  },
  yaml: {
    ...same,
    records: records('  '),
    nested: nested('  '),
    multiline: multiline(': |', '  ', ''),
  },
};

const cli = join(grammar, 'node_modules', 'tree-sitter-cli', 'cli.js');
const scratch = mkdtempSync(join(tmpdir(), 'argentum-bench-'));

/** The best time of one parse of `text`, in milliseconds. */
function time(dir, name, text) {
  const path = join(scratch, name);
  writeFileSync(path, text);
  let best = Infinity;
  for (let run = 0; run < RUNS; run++) {
    const result = spawnSync(
      process.execPath,
      [cli, 'parse', '--quiet', '--time', path],
      { cwd: dir, encoding: 'utf8' },
    );
    const output = result.stdout + result.stderr;
    const match = /Parse:\s*([\d.]+) ms/.exec(output);
    if (!match) throw new Error(`tree-sitter parse failed:\n${output}`);
    if (/\((ERROR|MISSING)/.test(output)) {
      throw new Error(`${name} has an error:\n${output}`);
    }
    best = Math.min(best, Number(match[1]));
  }
  return best;
}

const rows = {};
for (const name of Object.keys(texts.ag).sort()) {
  const row = {
    KB: Math.round(texts.ag[name].length / 1024),
    'argentum ms': time(grammar, `${name}.ag`, texts.ag[name]),
  };
  if (other) row['yaml ms'] = time(other, `${name}.yaml`, texts.yaml[name]);
  rows[name] = row;
}
rmSync(scratch, { recursive: true });
console.table(rows);

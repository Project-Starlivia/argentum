// Builds dist/index.html: one self-contained page with the parser inlined. No dependencies.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { stripTypeScriptTypes } from 'node:module'
import { join } from 'node:path'

const here = import.meta.dirname
const read = (p) => readFileSync(join(here, p), 'utf8')

const parser = stripTypeScriptTypes(read('../packages/argentum/src/index.ts'))
const script = [parser, read('src/highlight.js'), read('src/app.js')].join('\n')
const html = read('src/index.html').replace('/*SCRIPT*/', () => script)

mkdirSync(join(here, 'dist'), { recursive: true })
writeFileSync(join(here, 'dist/index.html'), html)
console.log('wrote dist/index.html', html.length, 'bytes')

// A variant for embedding in a host page that provides theme variables and its own background.
const embedCss = `<style>
:root { --bg: transparent; --panel: var(--card); --ink: var(--foreground); --dim: var(--muted-foreground, #888);
	--line: var(--border); --chip: var(--secondary); --value: var(--foreground); --name: var(--info); --mark: var(--warning);
	--bad: var(--destructive); --bad-bg: var(--destructive-surface); --ok: var(--success); --str: var(--success); }
html, body { height: auto; }
body { display: block; background: none; }
header { padding: 0 0 10px; border: 0; }
main { height: 540px; padding: 0; }
</style>`
writeFileSync(join(here, 'dist/embed.html'), html.replace('</head>', () => `${embedCss}\n</head>`))

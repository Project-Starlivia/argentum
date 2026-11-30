import assert from 'node:assert/strict'
import { readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import { test } from 'node:test'
import { ArgentumError, parse } from '../src/index.ts'

const cases = join(import.meta.dirname, '../../../tests')
const names = (dir: string) =>
	readdirSync(join(cases, dir))
		.filter((f) => f.endsWith('.ag'))
		.map((f) => f.slice(0, -3))
const expected = (dir: string, name: string) => JSON.parse(readFileSync(join(cases, dir, `${name}.json`), 'utf8'))

for (const name of names('valid')) {
	test(`valid/${name}`, () => {
		assert.deepEqual(parse(readFileSync(join(cases, 'valid', `${name}.ag`))), expected('valid', name))
	})
}

for (const name of names('invalid')) {
	test(`invalid/${name}`, () => {
		assert.throws(
			() => parse(readFileSync(join(cases, 'invalid', `${name}.ag`))),
			(err) => {
				assert.ok(err instanceof ArgentumError, String(err))
				assert.deepEqual({ line: err.line, code: err.code }, expected('invalid', name))
				return true
			},
		)
	})
}

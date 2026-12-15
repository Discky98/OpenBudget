import { PGlite } from '@electric-sql/pglite'
import { readFile } from 'node:fs/promises'
import assert from 'node:assert/strict'

const db = new PGlite()
try {
  for (const file of ['schema.sql', 'seed.sql']) {
    await db.exec(await readFile(new URL(file, import.meta.url), 'utf8'))
  }
  const {rows} = await db.query("SELECT * FROM monthly ORDER BY month")
  assert.equal(rows.length, 2)
  assert.equal(Number(rows[1].net), 5890000)
  console.table(rows)
} finally {
  await db.close()
}

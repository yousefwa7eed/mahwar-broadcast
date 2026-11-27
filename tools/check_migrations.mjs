#!/usr/bin/env node
// يقارن ملفات الترحيل المحلية مقابل ما هو مطبّق فعليًا على القاعدة الحية.
// المصدر: supabase/migrations_live.json (نسخة مأخوذة من schema_migrations).
// الاستخدام: node tools/check_migrations.mjs [--update-baseline]
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const livePath = path.join(root, 'supabase', 'migrations_live.json');
const migrationsDir = path.join(root, 'supabase', 'migrations');
const baselinePath = path.join(root, 'tools', 'migrations_baseline.json');

const live = JSON.parse(fs.readFileSync(livePath, 'utf8'));
const applied = new Map(live.migrations.map((m) => [m.version, m.name]));

const joined = live.migrations
  .slice()
  .sort((a, b) => a.version.localeCompare(b.version))
  .map((m) => `${m.version}:${m.name}`)
  .join('|');
const checksum = crypto.createHash('md5').update(joined).digest('hex');
if (live.count !== live.migrations.length || checksum !== live.checksum) {
  console.error(
    `FAIL snapshot integrity: count ${live.migrations.length} vs ${live.count}, ` +
      `checksum ${checksum} vs ${live.checksum}`,
  );
  process.exit(2);
}

const local = new Map();
const duplicateVersion = [];
for (const file of fs.readdirSync(migrationsDir)) {
  const match = /^(\d{14})_(.+)\.sql$/.exec(file);
  if (!match) {
    console.error(`FAIL bad filename (want <14 digits>_<name>.sql): ${file}`);
    process.exit(2);
  }
  if (local.has(match[1])) {
    duplicateVersion.push(file);
    continue;
  }
  local.set(match[1], { name: match[2], file });
}

const missingFile = [];
const orphanFile = [];
const nameMismatch = [];

for (const [version, name] of applied) {
  const found = local.get(version);
  if (!found) missingFile.push(`${version}_${name}`);
  else if (found.name !== name) {
    nameMismatch.push(`${version}: file "${found.name}" vs applied "${name}"`);
  }
}
for (const [version, { file }] of local) {
  if (!applied.has(version)) orphanFile.push(file);
}
orphanFile.push(...duplicateVersion);
orphanFile.sort();

const baseline = fs.existsSync(baselinePath)
  ? JSON.parse(fs.readFileSync(baselinePath, 'utf8'))
  : { missingFile: [], orphanFile: [], nameMismatch: [] };

const known = new Set([
  ...baseline.missingFile,
  ...baseline.orphanFile,
  ...baseline.nameMismatch,
]);
const isNew = (item) => !known.has(item);
const newMissing = missingFile.filter(isNew);
const newOrphans = orphanFile.filter(isNew);
const newMismatch = nameMismatch.filter(isNew);

const report = { missingFile, orphanFile, nameMismatch };

if (process.argv.includes('--plan')) {
  const appliedByName = new Map();
  for (const [version, name] of applied) {
    if (!local.has(version)) appliedByName.set(name, version);
  }
  const renames = [];
  const unresolved = [];
  for (const file of orphanFile) {
    const localName = file.replace(/^\d{14}_/, '').replace(/\.sql$/, '');
    const target = appliedByName.get(localName);
    if (target) {
      renames.push({
        from: file,
        to: `${target}_${localName}.sql`,
        appliedVersion: target,
      });
      appliedByName.delete(localName);
    } else {
      unresolved.push(file);
    }
  }
  const stillMissing = [...appliedByName.entries()].map(
    ([name, version]) => `${version}_${name}.sql`,
  );
  process.stdout.write(
    `${JSON.stringify({ renames, unresolved, stillMissing }, null, 2)}\n`,
  );
  process.exit(0);
}

if (process.argv.includes('--update-baseline')) {
  fs.writeFileSync(baselinePath, `${JSON.stringify(report, null, 2)}\n`);
  console.log(
    `baseline updated: ${missingFile.length} missing, ${orphanFile.length} orphan, ` +
      `${nameMismatch.length} name mismatch`,
  );
  process.exit(0);
}

const openInBaseline = [missingFile, orphanFile, nameMismatch]
  .flat()
  .filter((item) => known.has(item)).length;

console.log(`live ${applied.size} · local ${local.size} · accepted drift ${openInBaseline}`);
if (!newMissing.length && !newOrphans.length && !newMismatch.length) {
  console.log('OK no new drift');
  process.exit(0);
}
console.error('FAIL new drift against the live project:');
for (const item of newMissing) console.error(`  applied but no file: ${item}`);
for (const item of newOrphans) console.error(`  file never applied: ${item}`);
for (const item of newMismatch) console.error(`  name mismatch: ${item}`);
process.exit(1);

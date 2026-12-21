import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { spawnSync } from "node:child_process";

const scriptPath = path.resolve("supabase/scripts/migrate_r2_private_media.mjs");
const scriptSource = fs.readFileSync(scriptPath, "utf8");

test("migrate_r2_private_media defaults to dry-run and requires all R2/Supabase env vars", () => {
  assert.match(scriptSource, /const executeMode = process\.argv\.includes\("--execute"\);/);
  assert.match(scriptSource, /const dryRun = !executeMode;/);
  assert.match(scriptSource, /if \(asset\.status === "deleted"\)/);
  assert.match(scriptSource, /R2_PRIVATE_BUCKET_NAME must differ from R2_BUCKET_NAME/);

  const res = spawnSync(process.execPath, [scriptPath, "--dry-run"], {
    env: { PATH: process.env.PATH },
    encoding: "utf8",
  });
  assert.notEqual(res.status, 0);
  assert.match(res.stderr, /Missing required environment variable/);
});

// Writes the release version into project.yml (MARKETING_VERSION).
// Called by semantic-release: node scripts/set-version.mjs 1.2.3
import { readFileSync, writeFileSync } from "node:fs";

const version = process.argv[2];
// App Store versions: up to three numeric components, no pre-release tags.
if (!/^\d+\.\d+\.\d+$/.test(version ?? "")) {
  console.error(`Invalid App Store version: "${version}"`);
  process.exit(1);
}

const file = new URL("../project.yml", import.meta.url);
const source = readFileSync(file, "utf8");
const pattern = /^(\s*MARKETING_VERSION:\s*)"[^"]*"/m;
if (!pattern.test(source)) {
  console.error("MARKETING_VERSION not found in project.yml");
  process.exit(1);
}
writeFileSync(file, source.replace(pattern, `$1"${version}"`));
console.log(`MARKETING_VERSION → ${version}`);

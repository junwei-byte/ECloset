import { readFileSync } from "node:fs";

const file = process.argv[2] ?? "contracts/openapi.yaml";
const source = readFileSync(file, "utf8");

const fail = (message) => {
  console.error(message);
  process.exit(1);
};

if (!/^openapi:\s*3\.1/m.test(source)) fail("OpenAPI document must use 3.1.x.");
if (!/^\s{2}\/v1\/health:/m.test(source)) fail("Missing /v1/health path.");
if (!/^\s{4}ErrorResponse:/m.test(source)) fail("Missing ErrorResponse schema.");

for (const field of ["code", "message", "details", "requestId"]) {
  if (!new RegExp(`^\\s{8}${field}:`, "m").test(source)) {
    fail(`ErrorResponse missing ${field}.`);
  }
}

console.log(`OpenAPI OK: ${file}`);

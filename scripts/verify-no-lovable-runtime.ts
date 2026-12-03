const root = process.cwd();
const files = [
  "package.json",
  "vite.config.ts",
  "drizzle.config.ts",
  "src",
];
const forbidden = /lovable|LOVABLE|@lovable\.dev|campus-delight-webapp\.lovable\.app/i;

const { execFileSync } = await import("node:child_process");
let output = "";
try {
  output = execFileSync("rg", ["-n", "--hidden", "--glob", "!node_modules", "--glob", "!.git", ...files], {
    cwd: root,
    encoding: "utf8",
  });
} catch (error) {
  const result = error as { stdout?: string; status?: number };
  output = result.stdout ?? "";
  if (result.status !== 1) throw error;
}

const violations = output
  .split(/\r?\n/)
  .filter((line) => line && forbidden.test(line));
if (violations.length > 0) {
  console.error("Lovable runtime reference(s) found:");
  console.error(violations.join("\n"));
  process.exit(1);
}

console.log("No Lovable runtime references found.");

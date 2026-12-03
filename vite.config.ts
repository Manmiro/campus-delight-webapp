import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import { tanstackStart } from "@tanstack/react-start/plugin/vite";
import { tanstackRouter } from "@tanstack/router-plugin/vite";
import { nitro } from "nitro/vite";
import tsconfigPaths from "vite-tsconfig-paths";
import path from "node:path";
import { loadEnv } from "vite";
import { defineConfig as defineLovableConfig } from "@lovable.dev/vite-tanstack-config";

// Load server configuration without exposing it through client definitions.
Object.assign(process.env, loadEnv(process.env['NODE_ENV'] ?? "development", process.cwd(), ""));

const entitiesAlias = [
  { find: "entities/lib/decode.js", replacement: path.resolve("node_modules/entities/lib/decode.js") },
  { find: "entities/lib/encode.js", replacement: path.resolve("node_modules/entities/lib/encode.js") },
  { find: /^entities$/, replacement: path.resolve("node_modules/entities/lib/esm/index.js") },
];

// Vercel builds use the Vercel preset; Lovable hosting needs its own config, which writes dist/.
const vercelConfig = defineConfig({
  plugins: [
    ...tanstackStart({ server: { entry: "server" } }),
    ...tanstackRouter({ autoCodeSplitting: false }),
    tailwindcss(),
    tsconfigPaths(),
    react(),
    nitro({ preset: "vercel" }),
  ],
  resolve: {
    alias: [
      { find: "entities/lib/decode.js", replacement: path.resolve("node_modules/entities/lib/decode.js") },
      { find: "entities/lib/encode.js", replacement: path.resolve("node_modules/entities/lib/encode.js") },
      { find: /^entities$/, replacement: path.resolve("node_modules/entities/lib/esm/index.js") },
    ],
  },
});

export default process.env["VERCEL"]
  ? vercelConfig
  : defineLovableConfig({
      vite: { resolve: { alias: entitiesAlias } },
      tanstackStart: { server: { entry: "server" } },
    });

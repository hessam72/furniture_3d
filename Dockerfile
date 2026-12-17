# Debian slim, not Alpine: Tailwind v4 (oxide), lightningcss and sharp ship
# glibc binaries, and their musl builds are a common source of build failures.
ARG NODE_IMAGE=node:22-bookworm-slim

# --- 1. Dependencies (full tree: the build needs devDependencies) ----------
FROM ${NODE_IMAGE} AS deps
WORKDIR /app
# .npmrc carries legacy-peer-deps; without it `npm ci` fails with ERESOLVE.
COPY package.json package-lock.json .npmrc ./
RUN npm ci --no-audit --no-fund

# --- 2. Build (next.config.mjs sets output: 'standalone') ------------------
FROM ${NODE_IMAGE} AS build
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

# --- 3. Runtime: standalone server + public + static chunks ----------------
FROM ${NODE_IMAGE} AS runtime
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    PORT=3000 \
    HOSTNAME=0.0.0.0

COPY --from=build --chown=node:node /app/.next/standalone ./
COPY --from=build --chown=node:node /app/.next/static ./.next/static
# The heavy, gitignored model folders (ktx-optimized, models, store-models) are
# not in the image; docker-compose.yml mounts them from the host. Next lists
# public/ once at startup, so restart the container after changing them.
COPY --from=build --chown=node:node /app/public ./public
# /manage uploads (lib/uploads/store.ts). Created here so a named volume
# mounted on it inherits the node user's ownership.
RUN mkdir -p data/uploads && chown -R node:node data

USER node
EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+process.env.PORT+'/api/health').then(r=>process.exit(r.ok?0:1),()=>process.exit(1))"

CMD ["node", "server.js"]

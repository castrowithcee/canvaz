# Runtime image of an instance.
#
# The build stage builds SPA and server with all dependencies, the runtime stage holds only the runtime, so
# neither sources nor toolchain ship in the image.
#
# The server never migrates on its own. Migrations run as a separate call of the same image
# (`node dist/persistence/migrate-cli.js`), so a restart never changes the schema by accident.

FROM node:22-alpine AS build
WORKDIR /app
# Manifest first: the dependency layer stays cached while only sources change.
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM node:22-alpine AS runtime
ENV NODE_ENV=production
WORKDIR /app
COPY package.json package-lock.json ./
# The SPA libraries (Excalidraw, React) are runtime dependencies in the manifest and so ship here as well,
# about 240 MB the server never loads. Moving them changes the dependency contract of the package.
# npm and corepack are removed after the install: the runtime never calls them, and their bundled
# dependencies would carry vulnerabilities into the image.
RUN apk upgrade --no-cache \
    && npm ci --omit=dev && npm cache clean --force \
    && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
        /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack
COPY --from=build /app/dist ./dist
# Mount point of the asset volume in mode `filesystem`. A named volume takes over the ownership of this
# directory when it is created, otherwise the unprivileged user could not write there.
RUN mkdir -p /var/lib/canvaz/assets && chown node:node /var/lib/canvaz/assets
USER node
EXPOSE 3000
# Liveness, not readiness: the reverse proxy decides at `/api/ready` whether this instance gets traffic. A
# missing asset store must not mark the process as dead.
HEALTHCHECK --interval=15s --timeout=5s --start-period=20s --retries=3 \
    CMD wget --quiet --spider http://127.0.0.1:3000/api/health || exit 1
CMD ["node", "dist/server/main.js"]

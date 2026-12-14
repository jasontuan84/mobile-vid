# One image: the API, with the admin's build served at /admin.
FROM node:24-alpine AS build
RUN corepack enable
WORKDIR /app
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml tsconfig.base.json ./
COPY shared/package.json shared/
COPY service/package.json service/
COPY admin/package.json admin/
RUN pnpm install --frozen-lockfile
COPY shared shared
COPY service service
COPY admin admin
RUN pnpm --filter @mobilevid/admin build \
 && pnpm --filter @mobilevid/service --prod deploy --legacy /out \
 && cp -r service/drizzle /out/drizzle \
 && cp -r admin/dist /out/admin-dist

FROM node:24-alpine
RUN apk add --no-cache ffmpeg tini
WORKDIR /app
COPY --from=build /out .
ENV NODE_ENV=production PORT=8080 DATA_DIR=/data ADMIN_DIST=/app/admin-dist
RUN mkdir -p /data && chown node:node /data
VOLUME /data
EXPOSE 8080
USER node
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["node_modules/.bin/tsx", "src/server.ts"]

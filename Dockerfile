# animated-vg: Quasar (Vite) SPA. Web build only, no electron or tauri.
FROM node:22-alpine AS build
WORKDIR /app
# Skip the electron and playwright binary downloads: not needed for the SPA build.
ENV ELECTRON_SKIP_BINARY_DOWNLOAD=1 PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 CI=1
# The postinstall script (quasar prepare) reads the project, so copy it before installing.
COPY . .
RUN npm ci --no-audit --no-fund
# GITHUB_PAGES is unset, so quasar.config.js uses publicPath "/".
RUN npx quasar build

FROM nginxinc/nginx-unprivileged:stable-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist/spa/ /usr/share/nginx/html/
EXPOSE 8080

FROM node:22-alpine AS build
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --legacy-peer-deps

COPY . .
ARG APP_NAME=admin
RUN npm run build -- ${APP_NAME}

FROM nginx:1.27-alpine
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
ARG APP_NAME=admin
COPY --from=build /app/dist/${APP_NAME}/browser /usr/share/nginx/html
EXPOSE 80

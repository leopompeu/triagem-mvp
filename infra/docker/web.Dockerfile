FROM ghcr.io/cirruslabs/flutter:stable AS build

WORKDIR /app
COPY apps/web/pubspec.yaml ./pubspec.yaml
RUN flutter pub get

COPY apps/web .
RUN flutter build web --release

FROM nginx:1.27-alpine AS web
COPY infra/docker/web.nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]

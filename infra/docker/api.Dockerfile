FROM node:22.13-alpine AS api

WORKDIR /app

COPY package*.json ./
COPY apps/api/package.json apps/api/package.json
RUN npm ci

COPY apps/api apps/api
RUN npm --workspace apps/api run build

ENV NODE_ENV=production
EXPOSE 3000
CMD ["npm", "--workspace", "apps/api", "run", "start"]

FROM node:24-alpine

LABEL org.opencontainers.image.source=https://github.com/kubapadlo/aws-deploy

WORKDIR /app

# Aktualizacja pakietow systemowych do najnowszych wersj
RUN apk upgrade --no-cache

COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

COPY index.js ./

ARG APP_VERSION=dev
ENV APP_VERSION=$APP_VERSION \
    NODE_ENV=production \
    PORT=3000

USER node
EXPOSE 3000

CMD ["node", "index.js"]

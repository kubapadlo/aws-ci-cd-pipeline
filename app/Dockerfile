FROM node:24-alpine

LABEL org.opencontainers.image.source=https://github.com/kubapadlo/aws-deploy

WORKDIR /app

# Aktualizacja pakietow systemowych do najnowszych wersj
RUN apk upgrade --no-cache

COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

# npm, yarn i corepack sa potrzebne tylko do instalacji zaleznosci
RUN rm -rf /usr/local/lib/node_modules /opt/yarn-* \
           /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
           /usr/local/bin/yarn /usr/local/bin/yarnpkg

COPY index.js ./

ARG APP_VERSION=dev
ENV APP_VERSION=$APP_VERSION \
    NODE_ENV=production \
    PORT=3000

USER node
EXPOSE 3000

CMD ["node", "index.js"]

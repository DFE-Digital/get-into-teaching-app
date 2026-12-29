FROM node:22-bookworm

WORKDIR /srv/app

COPY package.json package-lock.json* ./
RUN npm install

COPY . .
RUN mkdir -p public/uploads

ENV NODE_ENV=development
EXPOSE 1337

CMD ["npm", "run", "develop"]

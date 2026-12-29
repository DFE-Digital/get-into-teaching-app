const { factories } = require("@strapi/strapi");

const policies = ["global::published-only-without-token"];

module.exports = factories.createCoreRouter("api::content-page.content-page", {
  config: {
    find: { policies },
    findOne: { policies },
  },
});

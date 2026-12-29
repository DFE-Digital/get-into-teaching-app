const { factories } = require("@strapi/strapi");

const policies = ["global::published-only-without-token"];

module.exports = factories.createCoreRouter("api::subject-page.subject-page", {
  config: {
    find: { policies },
    findOne: { policies },
  },
});

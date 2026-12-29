const { factories } = require("@strapi/strapi");

const policies = ["global::published-only-without-token"];

module.exports = factories.createCoreRouter("api::subject-section.subject-section", {
  config: {
    find: { policies },
    findOne: { policies },
  },
});

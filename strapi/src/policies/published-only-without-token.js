// Strapi serves drafts to any caller allowed to `find` when `status=draft` is
// sent, including the public role. Only a verified API token may ask for them.
module.exports = (policyContext) => {
  const status = policyContext.request.query.status;
  const hasApiToken = policyContext.state.auth?.strategy?.name === "content-api-token";

  return !status || status === "published" || hasApiToken;
};

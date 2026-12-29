const seed = require("../seed/content.json");

const PAGE = "api::content-page.content-page";
const SUBJECT = "api::subject-page.subject-page";
const SECTION = "api::subject-section.subject-section";

// Development-only conveniences so a fresh container is immediately usable.
async function allowPublicRead(strapi) {
  const role = await strapi.db.query("plugin::users-permissions.role").findOne({ where: { type: "public" } });
  const permissions = strapi.db.query("plugin::users-permissions.permission");

  for (const uid of [PAGE, SUBJECT, SECTION]) {
    for (const verb of ["find", "findOne"]) {
      const action = `${uid}.${verb}`;
      if (!(await permissions.findOne({ where: { action, role: role.id } }))) {
        await permissions.create({ data: { action, role: role.id } });
      }
    }
  }
}

async function createAdmin(strapi) {
  const { STRAPI_ADMIN_EMAIL: email, STRAPI_ADMIN_PASSWORD: password } = process.env;
  if (!email || !password || (await strapi.service("admin::user").exists())) return;

  const role = await strapi.service("admin::role").getSuperAdmin();
  await strapi.service("admin::user").create({
    email,
    password,
    firstname: "Spike",
    lastname: "Admin",
    isActive: true,
    roles: [role.id],
  });
  strapi.log.info(`Created admin user ${email}`);
}

async function createPreviewToken(strapi) {
  const tokens = strapi.service("admin::api-token");
  if (await tokens.getByName("Rails")) return;

  const token = await tokens.create({
    name: "Rails",
    description: "Read-only token used by Rails, including for draft preview",
    type: "read-only",
    lifespan: null,
  });
  strapi.log.info(`STRAPI_API_TOKEN=${token.accessKey}`);
}

async function seedContent(strapi) {
  if ((await strapi.documents(PAGE).count({})) > 0) return;

  const sectionIds = {};
  for (const section of seed.subjectSections) {
    const created = await strapi.documents(SECTION).create({ data: section, status: "published" });
    sectionIds[section.key] = created.documentId;
  }

  for (const page of seed.contentPages) {
    await strapi.documents(PAGE).create({ data: page, status: "published" });
  }

  for (const page of seed.subjectPages) {
    await strapi.documents(SUBJECT).create({
      data: {
        ...page,
        curriculumSections: page.curriculumSections.map((key) => sectionIds[key]),
        additionalSections: page.additionalSections.map((key) => sectionIds[key]),
      },
      status: "published",
    });
  }
  strapi.log.info("Seeded content pages, subject pages and sections");
}

module.exports = {
  register() {},

  async bootstrap({ strapi }) {
    await allowPublicRead(strapi);
    await createAdmin(strapi);
    await createPreviewToken(strapi);
    await seedContent(strapi);
  },
};

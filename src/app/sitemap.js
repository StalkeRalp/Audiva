import { getSiteOrigin } from "./seo";

export default function sitemap() {
  const origin = getSiteOrigin();

  // Only the public landing page is currently intended for search indexing.
  // The rest of Audiva is personalized and requires an account.
  return [{
    url: `${origin}/`,
    changeFrequency: "weekly",
    priority: 1,
    images: [`${origin}/hero-tendances.jpg`, `${origin}/logoAudiva3.png`],
  }];
}

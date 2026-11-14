const catalog = require("../data/precutCatalog.json");

const getPrecutBrands = (req, res) => {
  const brands = catalog.brands.map(({ id, name, logoUrl, models }) => ({
    id,
    name,
    logoUrl,
    modelCount: models.length,
  }));

  return res.json({ success: true, data: brands });
};

const getPrecutBrandModels = (req, res) => {
  const brand = catalog.brands.find(({ id }) => id === req.params.brandId);

  if (!brand) {
    return res.status(404).json({
      success: false,
      message: "Vehicle brand not found.",
    });
  }

  return res.json({
    success: true,
    data: {
      brand: {
        id: brand.id,
        name: brand.name,
        logoUrl: brand.logoUrl,
      },
      models: brand.models,
    },
  });
};

const searchPrecutVehicles = (req, res) => {
  const query = String(req.query.q || "").trim().toLowerCase();

  if (!query) {
    return res.json({ success: true, data: [] });
  }

  const matches = [];

  for (const brand of catalog.brands) {
    for (const model of brand.models) {
      if (
        brand.name.toLowerCase().includes(query) ||
        model.name.toLowerCase().includes(query) ||
        model.kits.some((kit) => kit.name.toLowerCase().includes(query))
      ) {
        matches.push({
          id: model.id,
          brandId: brand.id,
          brandName: brand.name,
          brandLogoUrl: brand.logoUrl,
          name: model.name,
          imageUrl: model.imageUrl,
        });
      }

      if (matches.length === 8) {
        return res.json({ success: true, data: matches });
      }
    }
  }

  return res.json({ success: true, data: matches });
};

module.exports = {
  getPrecutBrands,
  getPrecutBrandModels,
  searchPrecutVehicles,
};

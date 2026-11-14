const express = require("express");
const {
  getPrecutBrands,
  getPrecutBrandModels,
  searchPrecutVehicles,
} = require("../controllers/precut.controller");

const router = express.Router();

router.get("/brands", getPrecutBrands);
router.get("/brands/:brandId/models", getPrecutBrandModels);
router.get("/search", searchPrecutVehicles);

module.exports = router;

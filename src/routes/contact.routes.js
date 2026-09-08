const express = require("express");

const {
    submitGeneralEnquiry,
    submitDealerEnquiry,
    submitDistributorEnquiry,
} = require("../controllers/contact.controller");

const router = express.Router();

router.post("/general", submitGeneralEnquiry);
router.post("/dealer", submitDealerEnquiry);
router.post("/distributor", submitDistributorEnquiry);

module.exports = router;
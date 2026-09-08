const {
    createOmnisendContact,
    triggerGeneralEnquiry,
    triggerDealerEnquiry,
    triggerDistributorEnquiry,
} = require("../services/omnisend.service");

/**
 * Submit General Enquiry.
 */
const submitGeneralEnquiry = async (req, res) => {
    try {
        const {
            name,
            phone,
            email,
            vehicle,
            interest,
            message,
        } = req.body;

        // Basic required-field validation
        if (!name || !phone || !email) {
            return res.status(400).json({
                success: false,
                message: "Name, phone and email are required.",
            });
        }

        // Create/update the Omnisend contact
        await createOmnisendContact({
            name,
            email,
            phone,
        });

        // Trigger General Enquiry event
        await triggerGeneralEnquiry({
            email,
            phone,
            vehicle,
            interest,
            message,
        });

        return res.status(200).json({
            success: true,
            message: "General enquiry submitted successfully.",
        });
    } catch (error) {
        console.error(
            "General enquiry error:",
            error.response?.data || error.message
        );

        return res.status(500).json({
            success: false,
            message: "Failed to submit enquiry.",
        });
    }
};

/**
 * Submit Dealer enquiry.
 */
const submitDealerEnquiry = async (req, res) => {
    try {
        const {
            name,
            phone,
            company,
            email,
            country,
            state,
            city,
            interest,
            message,
        } = req.body;

        if (!name || !phone || !company || !email) {
            return res.status(400).json({
                success: false,
                message: "Name, phone, company and email are required.",
            });
        }

        // Create/update the Omnisend contact
        await createOmnisendContact({
            name,
            email,
            phone,
            company,
            country,
            state,
            city
        });

        // Add Dealer-specific contact information
        // We'll handle these custom properties properly
        // when we finalize the contact structure.

        // Trigger Dealer event
        await triggerDealerEnquiry({
            email,
            phone,
            interest,
            message,
        });

        return res.status(200).json({
            success: true,
            message: "Dealer enquiry submitted successfully.",
        });
    } catch (error) {
        console.error(
            "Dealer enquiry error:",
            error.response?.data || error.message
        );

        return res.status(500).json({
            success: false,
            message: "Failed to submit dealer enquiry.",
        });
    }
};

/**
 * Submit Distributor enquiry.
 */
const submitDistributorEnquiry = async (req, res) => {
    try {
        const {
            name,
            phone,
            company,
            email,
            country,
            state,
            city,
            interest,
            message,
        } = req.body;

        if (!name || !phone || !company || !email) {
            return res.status(400).json({
                success: false,
                message: "Name, phone, company and email are required.",
            });
        }

        await createOmnisendContact({
            name,
            email,
            phone,
            company,
            country,
            state,
            city
        });

        await triggerDistributorEnquiry({
            email,
            phone,
            interest,
            message,
        });

        return res.status(200).json({
            success: true,
            message: "Distributor enquiry submitted successfully.",
        });
    } catch (error) {
        console.error(
            "Distributor enquiry error:",
            error.response?.data || error.message
        );

        return res.status(500).json({
            success: false,
            message: "Failed to submit distributor enquiry.",
        });
    }
};


module.exports = {
    submitGeneralEnquiry,
    submitDealerEnquiry,
    submitDistributorEnquiry,
};
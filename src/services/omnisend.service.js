const axios = require("axios");
const { env } = require("../config/env");

const omnisendAPI = axios.create({
    baseURL: "https://api.omnisend.com/v3",
    headers: {
        "X-API-KEY": env.OMNISEND_API_KEY,
        "Content-Type": "application/json",
        Accept: "application/json",
    },
});

/**
 * Create or update a contact in Omnisend.
 */
const createOmnisendContact = async ({
    name,
    email,
    phone,
    company,
    country,
    state,
    city,
}) => {
    const response = await omnisendAPI.post("/contacts", {
        identifiers: [
            {
                type: "email",
                id: email,
                channels: {
                    email: {
                        status: "nonSubscribed",
                    },
                },
            },
            {
                type: "phone",
                id: phone,
                channels: {
                    sms: {
                        status: "nonSubscribed",
                    },
                },
            },
        ],

        firstName: name,
        country,
        state,
        city,

        customProperties: {
            company,
        },

        tags: ["source:sunbarrier-website"],
    });

    return response.data;
};

/**
 * Trigger the General Enquiry custom event.
 */
const triggerGeneralEnquiry = async ({
    email,
    phone,
    vehicle,
    interest,
    message,
}) => {
    const response = await omnisendAPI.post("/events", {
        name: "General Enquiry",
        systemName: "general_enquiry",
        email,
        phone,
        fields: {
            vehicle,
            interest,
            message,
        },
    });

    return response.data;
};
/**
 * Trigger the Dealer custom event.
 */
const triggerDealerEnquiry = async ({
    email,
    phone,
    interest,
    message,
}) => {
    const response = await omnisendAPI.post("/events", {
        name: "Dealer",
        systemName: "dealer",
        email,
        phone,
        fields: {
            interest,
            message,
        },
    });

    return response.data;
};

/**
 * Trigger the Distributor custom event.
 */
const triggerDistributorEnquiry = async ({
    email,
    phone,
    interest,
    message,
}) => {
    const response = await omnisendAPI.post("/events", {
        name: "Distributor",
        systemName: "distributor",
        email,
        phone,
        fields: {
            interest,
            message,
        },
    });

    return response.data;
};

module.exports = {
    createOmnisendContact,
    triggerGeneralEnquiry,
    triggerDealerEnquiry,
    triggerDistributorEnquiry,
};
const { createDonorProfile, getDonorById, getAllDonors, updateDonor, deleteDonor } = require("./donor.service");

module.exports = {
    createDonor: (req, res) => {
        const body = req.body;
        createDonorProfile(body, (err, results) => {
            if (err) {
                console.log(err);
                return res.status(500).json({
                    success: false,
                    responseStatusCode: 500,
                    message: "Database Error " + err,
                    errorCode: "PA0006"
                });
            }
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                data: results,
                errorCode: "PA0004"
            });
        });
    },

    getDonorById: (req, res) => {
        const id = req.params.id;
        getDonorById(id, (err, result) => {
            if (err) {
                console.log(err);
                return res.status(500).json({
                    success: false,
                    responseStatusCode: 500,
                    message: "Database Error",
                    errorCode: "PA0006"
                });
            }
            if (!result) {
                return res.status(404).json({
                    success: false,
                    responseStatusCode: 404,
                    message: "Donor not found",
                    errorCode: "PA0006"
                });
            }
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                data: result,
                errorCode: "PA0004"
            });
        });
    },

    getAllDonors: (req, res) => {
        getAllDonors((err, results) => {
            if (err) {
                console.log(err);
                return res.status(500).json({
                    success: false,
                    responseStatusCode: 500,
                    message: "Database Error",
                    errorCode: "PA0006"
                });
            }
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                data: results,
                errorCode: "PA0004"
            });
        });
    },

    updateDonor: (req, res) => {
        const body = req.body;
        updateDonor(body, (err, results) => {
            if (err) {
                console.log(err);
                return res.status(500).json({
                    success: false,
                    responseStatusCode: 500,
                    message: "Database Error",
                    errorCode: "PA0006"
                });
            }
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                message: "Donor updated successfully",
                errorCode: "PA0004"
            });
        });
    },

    deleteDonor: (req, res) => {
        const data = req.body;
        deleteDonor(data, (err, results) => {
            if (err) {
                console.log(err);
                return res.status(500).json({
                    success: false,
                    responseStatusCode: 500,
                    message: "Database Error",
                    errorCode: "PA0006"
                });
            }
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                message: "Donor deleted successfully",
                errorCode: "PA0004"
            });
        });
    },
};
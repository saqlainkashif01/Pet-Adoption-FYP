const { createPet, getAllPets, getPetById, deletePet } = require("./pet.service");

module.exports = {
    createNewPet: (req, res) => {
        const body = req.body;

        createPet(body, (err, results) => {
            if (err) {
                console.log(err);
                return res.status(500).json({
                    success: false,
                    responseStatusCode: 500,
                    message: "Database Error: " + err,
                    errorCode: "PA0006"
                });
            }

            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                message: "Pet created successfully",
                data: results,
                errorCode: "PA0004"  // ✅ ADD THIS
            });
        });
    },

    fetchAllPets: (req, res) => {
        console.log("DEBUG: fetchAllPets called");
        getAllPets((err, results) => {
            if (err) {
                console.error("FATAL DATABASE ERROR:", err);
                return res.status(500).json({
                    success: false,
                    responseStatusCode: 500,
                    message: "Database Error",
                    error: err.message,
                    sqlState: err.sqlState,
                    sqlMessage: err.sqlMessage,
                    errorCode: "PA0006"
                });
            }
            console.log(`DEBUG: Found ${results ? results.length : 0} pets`);

            return res.json({
                success: true,
                responseStatusCode: 200,
                data: results,
                errorCode: "PA0004"  // ✅ ADD THIS
            });
        });
    },

    fetchPetById: (req, res) => {
        const id = req.params.id;

        getPetById(id, (err, results) => {
            if (err) {
                return res.status(500).json({
                    success: false,
                    responseStatusCode: 500,
                    message: "Error fetching pet",
                    errorCode: "PA0006"
                });
            }
            if (!results) {
                return res.status(404).json({
                    success: false,
                    responseStatusCode: 404,
                    message: "Pet not found",
                    errorCode: "PA0006"
                });
            }
            return res.json({
                success: true,
                responseStatusCode: 200,
                data: results,
                errorCode: "PA0004"  // ✅ ADD THIS
            });
        });
    },

    deletePetById: (req, res) => {
        const id = req.params.id;

        deletePet(id, (err, results) => {
            if (err) {
                return res.status(500).json({
                    success: false,
                    responseStatusCode: 500,
                    message: "Database Error: " + err,
                    errorCode: "PA0006"
                });
            }

            if (results.affectedRows === 0) {
                return res.status(404).json({
                    success: false,
                    responseStatusCode: 404,
                    message: "Pet not found",
                    errorCode: "PA0006"
                });
            }

            return res.json({
                success: true,
                responseStatusCode: 200,
                message: "Pet deleted successfully",
                errorCode: "PA0004"  // ✅ ADD THIS
            });
        });
    }
};
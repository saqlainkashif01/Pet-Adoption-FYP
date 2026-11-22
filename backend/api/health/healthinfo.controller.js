const {
    create,
    getAll,
    getById,
    update,
    deleteHealthInfo,
    getByPetId
} = require("./healthinfo.service");

module.exports = {
    createHealthInfo: (req, res) => {
        const body = req.body;
        create(body, (err, results) => {
            if (err) return res.status(500).json({
                success: false,
                responseStatusCode: 500,
                message: err.message
            });
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                message: "Health record created",
                data: results
            });
        });
    },

    getAllHealthInfo: (req, res) => {
        getAll((err, results) => {
            if (err) return res.status(500).json({
                success: false,
                responseStatusCode: 500,
                message: err.message
            });
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                data: results
            });
        });
    },

    getHealthInfoById: (req, res) => {
        const id = req.params.id;
        getById(id, (err, result) => {
            if (err) return res.status(500).json({
                success: false,
                responseStatusCode: 500,
                message: err.message
            });
            if (!result) return res.status(404).json({
                success: false,
                responseStatusCode: 404,
                message: "Health record not found"
            });
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                data: result
            });
        });
    },

    updateHealthInfo: (req, res) => {
        const body = req.body;
        update(body, (err, results) => {
            if (err) return res.status(500).json({
                success: false,
                responseStatusCode: 500,
                message: err.message
            });
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                message: "Health record updated",
                data: results
            });
        });
    },

    deleteHealthInfo: (req, res) => {
        const id = req.params.id;
        deleteHealthInfo(id, (err, results) => {
            if (err) return res.status(500).json({
                success: false,
                responseStatusCode: 500,
                message: err.message
            });
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                message: "Health record deleted",
                data: results
            });
        });
    },
    getHealthInfoByPetId: (req, res) => {
        const pet_id = req.params.pet_id;
        getByPetId(pet_id, (err, results) => {
            if (err) return res.status(500).json({
                success: false,
                responseStatusCode: 500,
                message: err.message
            });
            return res.status(200).json({
                success: true,
                responseStatusCode: 200,
                errorCode: 'PA0004',
                data: results[0] || {
                    pet_id: String(req.healthPet.pet_id),
                    pet_name: req.healthPet.name,
                    animal_id: String(req.healthPet.type_id),
                    animal_name: req.healthPet.animal
                }
            });
        });
    },
    
};

const schema = require("./user.schema");

module.exports = {
  addUserValdation: (req, res, next) => {
    // Map Flutter's camelCase to Database's snake_case
    if (req.body.phoneNumber) req.body.phone_number = req.body.phoneNumber;
    if (req.body.deviceId) req.body.device_id = req.body.deviceId;
    if (req.body.orgName) req.body.org_name = req.body.orgName;
    if (req.body.organizationName && !req.body.org_name) req.body.org_name = req.body.organizationName;
    if (req.body.registrationNumber) req.body.registration_number = req.body.registrationNumber;
    if (req.body.verificationDocUrl) req.body.verification_doc_url = req.body.verificationDocUrl;
    if (req.body.org_name && !req.body.organization_name) req.body.organization_name = req.body.org_name;

    const { error } = schema.user.validate(req.body);

    if (error) {
      console.log("Validation Error:", error.message);
      return res.status(400).json({
        success: false,
        responseStatusCode: 400,
        message: error.message,
      });
    }
    next();
  },
};

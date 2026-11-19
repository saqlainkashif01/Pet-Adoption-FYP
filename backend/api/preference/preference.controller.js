const { preferenceSchema } = require('./preference.validation');
const preferenceService = require('./preference.service');
const logger = require('../../config/logger');

const ERROR_CODES = {
  VALIDATION: 'PA0010',
  NOT_FOUND: 'PA0011',
  DB_ERROR: 'PA0012',
};

/**
 * POST /api/preference
 * Save or update the questionnaire for the authenticated user.
 */
exports.savePreference = async (req, res) => {
  try {
    const { error, value } = preferenceSchema.validate(req.body, {
      abortEarly: false,
      stripUnknown: true,
    });

    if (error) {
      return res.status(400).json({
        success: false,
        responseStatusCode: 400,
        errorCode: ERROR_CODES.VALIDATION,
        message: error.details.map((d) => d.message).join(', '),
      });
    }

    // req.user is set by your auth middleware
    const userId = req.user.id;
    const saveResult = await preferenceService.savePreference(userId, value);

    return res.status(200).json({
      success: true,
      responseStatusCode: 200,
      errorCode: 'PA0004',
      message: 'Preferences saved successfully',
      data: {
        ...value,
        vector: saveResult.vector,
        lifestyle_profile: saveResult.lifestyleProfile,
        scores: saveResult.lifestyleProfile?.scores,
      },
    });
  } catch (err) {
    logger.error('[PREFERENCE] savePreference error', err);
    return res.status(500).json({
      success: false,
      responseStatusCode: 500,
      errorCode: ERROR_CODES.DB_ERROR,
      message: 'Failed to save preferences',
    });
  }
};

/**
 * GET /api/preference
 * Fetch the current user's questionnaire.
 */
exports.getPreference = async (req, res) => {
  try {
    const userId = req.user.id;
    const data = await preferenceService.getPreference(userId);

    if (!data) {
      return res.status(404).json({
        success: false,
        responseStatusCode: 404,
        errorCode: ERROR_CODES.NOT_FOUND,
        message: 'No preferences found',
      });
    }

    return res.status(200).json({
      success: true,
      responseStatusCode: 200,
      errorCode: 'PA0004',
      data,
    });
  } catch (err) {
    logger.error('[PREFERENCE] getPreference error', err);
    return res.status(500).json({
      success: false,
      responseStatusCode: 500,
      errorCode: ERROR_CODES.DB_ERROR,
      message: 'Failed to fetch preferences',
    });
  }
};

/**
 * DELETE /api/preference
 */
exports.deletePreference = async (req, res) => {
  try {
    const userId = req.user.id;
    await preferenceService.deletePreference(userId);

    return res.status(200).json({
      success: true,
      responseStatusCode: 200,
      errorCode: 'PA0004',
      message: 'Preferences deleted',
    });
  } catch (err) {
    logger.error('[PREFERENCE] deletePreference error', err);
    return res.status(500).json({
      success: false,
      responseStatusCode: 500,
      errorCode: ERROR_CODES.DB_ERROR,
      message: 'Failed to delete preferences',
    });
  }
};
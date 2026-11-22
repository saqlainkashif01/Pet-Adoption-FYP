const { failure, isAdmin } = require('../common/response');
const userService = require("./user.service");
const { genSaltSync, hashSync, compareSync } = require("bcrypt");
const {
  generateAccessToken,
  generateRefreshToken,
} = require("../auth/refresh_token");

module.exports = {
  getUserByEmail: (req, res) => {
    const email = req.body.email;
    if (!isAdmin(req) && String(email).toLowerCase() !== String(req.user.email).toLowerCase()) return failure(res, 403, 'This account is private');
    userService.getUserByEmail(email, (err, result) => {
      if (err) {
        return res.status(500).json({
          success: false,
          message: "Database connection error",
          responseStatusCode: 500,
          errorCode: "PA0006"
        });
      }
      if (!result) {
        return res.status(404).json({
          success: false,
          message: "User not found",
          responseStatusCode: 404,
          errorCode: "PA0006"
        });
      }
      result.password = undefined;
      return res.status(200).json({
        success: true,
        data: result,
        responseStatusCode: 200,
        errorCode: "PA0004"
      });
    });
  },

  registerUser: async (req, res) => {
    const body = req.body;
    const allowedRoles = ['Adopter', 'Donor', 'user', 'ngo', 'User', 'NGO', 'adopter', 'donor'];
    if (!allowedRoles.includes(body.role)) return failure(res, 400, 'Choose a valid account role');
    if (body.org_name && !body.organization_name) body.organization_name = body.org_name;
    if (body.organization_name && !body.org_name) body.org_name = body.organization_name;
    body.email = body.email.trim().toLowerCase();

    // 1. BACKEND FORMAT VALIDATION
    const name = (body.name || '').trim();
    if (!name) {
      return res.status(400).json({
        success: false,
        message: "Enter Your Name Please",
        responseStatusCode: 400,
        errorCode: "PA0006"
      });
    }
    if (name.length < 3) {
      return res.status(400).json({
        success: false,
        message: "Name must be at least 3 characters",
        responseStatusCode: 400,
        errorCode: "PA0006"
      });
    }

    const phoneRegex = /^03[0-9]{9}$/;
    const passwordRegex = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,72}$/;

    if (!require('../../validation/users/email')(body.email)) {
      return res.status(400).json({
        success: false,
        message: "Please enter a valid email address",
        responseStatusCode: 400,
        errorCode: "PA0006"
      });
    }

    if (!phoneRegex.test(body.phone_number)) {
      return res.status(400).json({
        success: false,
        message: "Enter a valid phone number (e.g., 03123456789)",
        responseStatusCode: 400,
        errorCode: "PA0006"
      });
    }

    if (!passwordRegex.test(body.password)) {
      return res.status(400).json({
        success: false,
        message: "Password must be at least 8 chars, include uppercase, lowercase, number & special character",
        responseStatusCode: 400,
        errorCode: "PA0006"
      });
    }

    // 2. CHECK DUPLICATE EMAIL FIRST
    userService.getUserByEmail(body.email, async (err, existingEmailUser) => {
      if (err) {
        console.error("Database Error during email check:", err);
        return res.status(500).json({
          success: false,
          message: "Database connection error",
          responseStatusCode: 500,
          errorCode: "PA0006"
        });
      }

      if (existingEmailUser) {
        return res.status(409).json({
          success: false,
          message: "This email is already registered. Please login instead.",
          responseStatusCode: 409,
          errorCode: "PA0006"
        });
      }

      // 3. CHECK DUPLICATE PHONE NUMBER
      userService.getUserByPhone(body.phone_number, async (err, existingPhoneUser) => {
        if (err) {
          console.error("Database Error during phone check:", err);
          return res.status(500).json({
            success: false,
            message: "Database connection error",
            responseStatusCode: 500,
            errorCode: "PA0006"
          });
        }

        if (existingPhoneUser) {
          return res.status(409).json({
            success: false,
            message: "This phone number is already registered with another account.",
            responseStatusCode: 409,
            errorCode: "PA0006"
          });
        }

        // 4. VERIFY FIREBASE IDENTITY IF PROVIDED
        if (body.firebase_uid) {
          try {
            const identity = await require('../auth/firebase').verifyPassword(body.email, body.password);
            if (identity.localId !== body.firebase_uid) {
              return failure(res, 400, 'Firebase identity does not match this account');
            }
          } catch (error) {
            console.error("Firebase signup identity verification error:", error);
            return failure(res, error.status || 503, error.message || 'Could not verify the signup identity');
          }
        }

        // 5. HASH PASSWORD & CREATE USER
        const salt = genSaltSync(10);
        body.password = hashSync(body.password, salt);

        userService.createUser(body, (err, results) => {
          if (err) {
            console.error("Signup Error:", err);
            if (err.code === 'ER_DUP_ENTRY') return failure(res,409,'This email or phone number is already registered. Please sign in.');
            return res.status(500).json({
              success: false,
              message: "Failed to create user",
              responseStatusCode: 500,
              errorCode: "PA0006"
            });
          }

          if (String(body.role).toLowerCase() === 'ngo') {
            try {
              const { notifyAdmins } = require('../notification/notification.service');
              notifyAdmins({
                title: 'New NGO Registration',
                message: `New Animal Shelter / NGO "${body.org_name || body.organization_name || body.name}" registered and submitted verification docs.`,
                type: 'kyc',
                referenceId: results.insertId
              }).catch(() => {});
            } catch (_) {}
          }

          userService.getUserById(results.insertId, (err, user) => {
            if (err || !user) {
              return res.status(201).json({
                success: true,
                message: "User registered successfully",
                responseStatusCode: 201,
                errorCode: "PA0004",
                data: { user_id: results.insertId },
              });
            }
            return res.status(201).json({
              success: true,
              message: "User registered successfully",
              responseStatusCode: 201,
              errorCode: "PA0004",
              data: user,
            });
          });
        });
      });
    });
  },

  login: async (req,res) => {
    const { email,password } = req.body;
    if (typeof email !== 'string' || typeof password !== 'string' || !email.trim() || !password || password.length > 128) return failure(res,400,'Please enter your login and password');
    if (!require('../../validation/users/email')(email)) return failure(res,401,'Incorrect login or password');
    const db = require('../../config/database').promise();
    const [rows] = await db.query('SELECT * FROM users WHERE email=?',[email.trim().toLowerCase()]);
    if (!rows.length) return failure(res,401,'Incorrect login or password');
    const user = rows[0];
    const profileTable = user.role === 'Adopter' ? 'adopters' : user.role === 'Donor' ? 'donors' : null;
    if (profileTable) {
      const [profiles] = await db.query(`SELECT is_active FROM ${profileTable} WHERE ${user.role === 'Adopter' ? 'adopter_id' : 'donor_id'}=?`,[user.user_id]);
      if (profiles[0]?.is_active === 0) return failure(res,403,'This account has been disabled; contact support');
    }
    if (user.firebase_uid) {
      let verified = false;
      try {
        const identity = await require('../auth/firebase').verifyPassword(user.email,password);
        if (identity.localId === user.firebase_uid) {
          verified = true;
          if (!compareSync(password,user.password)) {
            await db.query('UPDATE users SET password=? WHERE user_id=?',[hashSync(password,10),user.user_id]);
          }
        }
      } catch (error) {
        if (error.status === 403) {
          return failure(res, 403, 'This account has been disabled; contact support');
        }
      }
      if (!verified) {
        if (user.password && compareSync(password, user.password)) {
          verified = true;
        }
      }
      if (!verified) return failure(res, 401, 'Incorrect login or password');
    } else if (!compareSync(password,user.password)) return failure(res,401,'Incorrect login or password');
    delete user.password;
    const payload = { id:user.user_id,email:user.email,role:user.role };
    const refreshToken = await generateRefreshToken(payload);
    const accessToken = generateAccessToken(payload);
    return res.json({ success:true,responseStatusCode:200,errorCode:'PA0004',data:{ accessToken,refreshToken,expiresIn:'3600',user } });
  },

  checkAvailability: async (req, res) => {
    try {
      const email = typeof req.body.email === 'string' ? req.body.email.trim().toLowerCase() : '';
      const phone = typeof req.body.phone === 'string'
        ? req.body.phone.trim()
        : typeof req.body.phone_number === 'string'
          ? req.body.phone_number.trim()
          : '';

      const db = require('../../config/database').promise();

      if (email) {
        const [emailRows] = await db.query('SELECT user_id FROM users WHERE LOWER(email) = ? LIMIT 1', [email]);
        if (emailRows && emailRows.length > 0) {
          return failure(res, 409, 'This email is already registered. Please log in or use a different email.');
        }
      }

      if (phone) {
        const [phoneRows] = await db.query('SELECT user_id FROM users WHERE phone_number = ? LIMIT 1', [phone]);
        if (phoneRows && phoneRows.length > 0) {
          return failure(res, 409, 'This phone number is already registered.');
        }
      }

      return res.status(200).json({
        success: true,
        responseStatusCode: 200,
        errorCode: 'PA0004',
        message: 'Available',
        data: { available: true }
      });
    } catch (error) {
      console.error('Error checking availability:', error);
      return failure(res, 500, 'Database error while checking availability');
    }
  },

  getAllUsers: (req, res) => {
    if (!isAdmin(req)) return failure(res, 403, "Only administrators can list accounts");
    userService.getUsers((err, results) => {
      if (err) {
        return res.status(500).json({
          success: false,
          message: "Database connection error",
          errorCode: "PA0006"
        });
      }
      return res.status(200).json({
        success: true,
        data: results,
        errorCode: "PA0004"
      });
    });
  },

  getUserById: (req, res) => {
    const id = req.params.id;
    userService.getUserById(id, (err, result) => {
      if (err) {
        return res.status(500).json({
          success: false,
          message: "Database error",
          errorCode: "PA0006"
        });
      }
      if (!result) return failure(res, 404, 'User not found');
      if (!isAdmin(req) && String(req.user.id) !== String(id)) {
        // Public contact card: never expose another user's phone or device identifier.
        result = {
          user_id: result.user_id,
          name: result.name,
          role: result.role,
          profile_image: result.profile_image,
          org_name: result.org_name,
          organization_name: result.organization_name,
          verification_status: result.verification_status
        };
      }
      return res.status(200).json({
        success: true,
        data: result,
        errorCode: "PA0004"
      });
    });
  },

  updateUser: (req, res) => {
    const data = { ...req.body };
    if (!isAdmin(req) && String(data.user_id) !== String(req.user.id)) return failure(res, 403, 'You can only update your own account');
    if (!isAdmin(req) && data.role != null && data.role !== req.user.role) return failure(res, 403, 'You cannot change your account role');
    if (data.role != null && !['Admin', 'Adopter', 'Donor', 'user', 'ngo', 'User', 'NGO', 'adopter', 'donor'].includes(data.role)) return failure(res, 400, 'Invalid role');
    if (data.name != null && (typeof data.name !== 'string' || !data.name.trim() || data.name.length > 100)) return failure(res, 400, 'Enter a valid name');
    if (data.email != null && !require('../../validation/users/email')(data.email)) return failure(res, 400, 'Enter a valid email');
    if (data.phone_number != null && !/^03[0-9]{9}$/.test(data.phone_number)) return failure(res, 400, 'Enter a valid phone number');
    userService.updateUser(data, (err, result) => {
      if (err) {
        if (err.status) return failure(res,err.status,err.message);
        if (err.code === 'ER_DUP_ENTRY') return failure(res,409,'Email or phone number already belongs to another account');
        return res.status(500).json({
          success: false,
          message: "Database error",
          errorCode: "PA0006"
        });
      }
      return res.status(200).json({
        success: true,
        message: "Updated successfully",
        errorCode: "PA0004"
      });
    });
  },

  deleteUser: (req, res) => {
    const data = req.body;
    if (!isAdmin(req) && String(data.user_id) !== String(req.user.id)) return failure(res, 403, 'You can only delete your own account');
    userService.deleteUser(data, (err, results) => {
      if (err) {
        if (err.status) return failure(res,err.status,err.message);
        if (err.code === 'ER_DUP_ENTRY') return failure(res,409,'Email or phone number already belongs to another account');
        return res.status(500).json({
          success: false,
          message: "Database error",
          errorCode: "PA0006"
        });
      }
      return res.status(200).json({
        success: true,
        message: "Deleted successfully",
        errorCode: "PA0004"
      });
    });
  },
};

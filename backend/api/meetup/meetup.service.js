const pool = require("../../config/database");

module.exports = {
    createMeetup: (data, callBack) => {
        pool.query(
            `INSERT INTO MeetupRequest (pet_id, donor_id, adopter_id, location, time) VALUES (?, ?, ?, ?, ?)`,
            [data.pet_id, data.donor_id, data.adopter_id, data.location, data.time],
            callBack
        );
    },

    getMeetups: (callBack) => {
        pool.query(`SELECT * FROM MeetupRequest`, callBack);
    },

    getMeetupById: (id, callBack) => {
        pool.query(`SELECT * FROM MeetupRequest WHERE meetup_id = ?`, [id], callBack);
    },

    updateMeetup: (data, callBack) => {
        let updates = [];
        let params = [];

        if (data.pet_id !== undefined) {
            updates.push("pet_id = ?");
            params.push(data.pet_id);
        }
        if (data.donor_id !== undefined) {
            updates.push("donor_id = ?");
            params.push(data.donor_id);
        }
        if (data.adopter_id !== undefined) {
            updates.push("adopter_id = ?");
            params.push(data.adopter_id);
        }
        if (data.location !== undefined) {
            updates.push("location = ?");
            params.push(typeof data.location === 'string' ? data.location.trim() : data.location);
        }
        const timeVal = data.time !== undefined ? data.time : data.date;
        if (timeVal !== undefined) {
            updates.push("time = ?");
            params.push(timeVal ? new Date(timeVal) : null);
        }
        const donorAccepted = data.is_accepted_by_donor !== undefined ? data.is_accepted_by_donor : data.accepted_by_donor;
        if (donorAccepted !== undefined) {
            updates.push("is_accepted_by_donor = ?");
            params.push(Boolean(donorAccepted));
        }
        const adopterAccepted = data.is_accepted_by_adopter !== undefined ? data.is_accepted_by_adopter : data.accepted_by_adopter;
        if (adopterAccepted !== undefined) {
            updates.push("is_accepted_by_adopter = ?");
            params.push(Boolean(adopterAccepted));
        }
        const verStatus = data.add_verification !== undefined ? data.add_verification : (data.verification_status !== undefined ? data.verification_status : data.verification);
        if (verStatus !== undefined) {
            updates.push("add_verification = ?");
            params.push(verStatus);
        }
        if (data.latitude !== undefined) {
            updates.push("latitude = ?");
            params.push(data.latitude === '' ? null : data.latitude);
        }
        if (data.longitude !== undefined) {
            updates.push("longitude = ?");
            params.push(data.longitude === '' ? null : data.longitude);
        }

        const meetupId = data.meetup_id || data.id;
        params.push(meetupId);

        const sql = `UPDATE MeetupRequest SET ${updates.join(", ")} WHERE meetup_id = ?`;

        pool.query(sql, params, callBack);
    },

    deleteMeetup: (id, callBack) => {
        pool.query(`DELETE FROM MeetupRequest WHERE meetup_id = ?`, [id], callBack);
    },

    getMeetupsByUser: (user_id, callBack) => {
        pool.query(
            `SELECT * FROM MeetupRequest WHERE donor_id = ? OR adopter_id = ?`,
            [user_id, user_id],
            callBack
        );
    },

    getMeetupsByPet: (pet_id, callBack) => {
        pool.query(`SELECT * FROM MeetupRequest WHERE pet_id = ?`, [pet_id], callBack);
    },
};

const { test } = require('node:test');
const assert = require('node:assert/strict');
const validEmail = require('../validation/users/email');
test('email policy allows only correctly formatted Gmail addresses', () => {
  for (const value of ['@gmail.com','name@gmail','name@gmail.com extra','a..b@gmail.com','name@@gmail.com','name@-gmail.com','name@gmail..com']) assert.equal(validEmail(value),false,value);
  for (const value of ['adopter@gmil.com','name@yahoo.com','name@gmail.com.evil.com','name_surname@gmail.com','demo.adopter@example.com','person@company.com.pk']) assert.equal(validEmail(value),false,value);
  for (const value of ['name@gmail.com','name+tag@gmail.com','First.Last@GMAIL.COM',' name@gmail.com ']) assert.equal(validEmail(value),true,value);
});

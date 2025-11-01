require("dotenv").config(({ path: __dirname + '/../../.env' }));

module.exports = {
    PORT: process.env.PORT,
    CONNECTION_STRING: process.env.CONNECTION_STRING,
    SERVER_URL: process.env.SERVER_URL|| 'http://10.0.2.2:3000',
    FRONT_SERVER_URL: process.env.FRONT_SERVER_URL,
    FRONT_SERVER_URL_PUBLIC: process.env.FRONT_SERVER_URL_PUBLIC,
    MAILING_EMAIL: process.env.MAILING_EMAIL,
    MAILING_PASSWORD: process.env.MAILING_PASSWORD,
    MAILING_PORT: process.env.MAILING_PORT,
    MAILING_HOST: process.env.MAILING_HOST,
    JWT_SECRET: process.env.JWT_SECRET,
    TOKEN_EXPIRATION: process.env.JWT_EXPIRES_IN || '1h', 
}
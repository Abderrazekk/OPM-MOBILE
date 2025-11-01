const nodemailer = require("nodemailer");
const path = require("path");
const fs = require("fs");
const handlebars = require("handlebars");

const { MAILING_EMAIL, MAILING_PASSWORD, MAILING_PORT, MAILING_HOST } = require("../config/config");

// Ajouter en haut du fichier emailController.js
process.env.NODE_TLS_REJECT_UNAUTHORIZED = process.env.NODE_ENV === 'development' ? '0' : '1';

const transporterOptions = {
    host: MAILING_HOST,
    secure : MAILING_PORT === 465,
    port: MAILING_PORT,
    auth: {
        user: MAILING_EMAIL,
        pass: MAILING_PASSWORD,
    },
     tls: {
    minVersion: 'TLSv1.2', // Force TLS moderne
    rejectUnauthorized: process.env.NODE_ENV === 'production'
  }
};


const transporter = nodemailer.createTransport(transporterOptions);

transporter.verify((error) => {
  if (error) {
    console.error('❌ Erreur de connexion SMTP:', {
      host: transporterOptions.host,
      port: transporterOptions.port,
      error: error.message
    });
  } else {
    console.log('✅ Serveur SMTP prêt | Statut :', 
      transporter.options.secure ? 'SSL/TLS' : 'STARTTLS',
      `| Port: ${transporterOptions.port}`
    );
  }
})

module.exports.sendMail = (to, subject, content) => {
    transporter.sendMail({
        from: MAILING_EMAIL,
        to: to,
        subject: subject,
        text: content,
    });
}


const readHTMLFile = (filePath) => {
    return new Promise((resolve, reject) => {
        fs.readFile(filePath, { encoding: 'utf-8' }, (err, html) => {
            if (err) reject(err);
            else resolve(html);
        });
    });
};

module.exports.sendEmailWithTemplate = async (to, subject, templateName, variables) => {
    try {
        if(!variables){
            throw Error("Invalid details, please provide a valid variables for template");
        }
       variables = { 
            ...variables,
            year: new Date().getFullYear(),
            SERVER_URL: variables.SERVER_URL || SERVER_URL
        };

        const templatePath = path.join(__dirname, '../templates', `${templateName}.html`);
        const template = await readHTMLFile(templatePath);

        handlebars.registerHelper('encodeURIComponent', function(value) {
            return encodeURIComponent(value);
          });
        const compiledTemplate = handlebars.compile(template);
        const htmlContent = compiledTemplate(variables);

        const mailOptions = {
            from: MAILING_EMAIL,
            to,
            subject : `[OPM] - ${subject}`,
            html: htmlContent
        };

        await transporter.sendMail(mailOptions);
    }  catch (error) {
    console.error('[EMAIL ERROR] Details:', {
      to,
      subject,
      error: error.response || error.message
    });
    throw error;;
    }
}

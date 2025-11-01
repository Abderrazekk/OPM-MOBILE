const http = require("http");
// const https = require("https");
const app = require("./app");
const { PORT } = require('./src/config/config');

const { initSocket } = require('./socket');  // Import the initSocket function
const fs = require("fs");

const options = {
  key: fs.readFileSync('./src/cert/prologic.key'),
  cert: fs.readFileSync('./src/cert/prolo-cert.pem')
}

const server = http.createServer(app);

initSocket(server);

server.listen(PORT, () => {
  console.log(`=================================`);
  console.log(`🚀 Backend opérationnel sur le port ${PORT}`);
  console.log(`📡 CORS configuré pour :`);
  console.log(`   - Flutter Web: http://localhost:5555`);
  console.log(`   - Android: http://10.0.2.2:3000`);
  console.log(`   - iOS: http://127.0.0.1:3000`);
  console.log(`=================================`);
});
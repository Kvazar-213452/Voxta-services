import express from 'express';
import http from 'http';
import dotenv from 'dotenv';
import router from './route';
import { generateKey } from './cryptoFunc';
import os from 'os';

dotenv.config();

const PORT = parseInt(process.env.PORT || '3000', 10);

const app = express();
const server = http.createServer(app);

app.use(express.json());
app.use(router);

server.listen(PORT, '0.0.0.0', () => {
  const interfaces = os.networkInterfaces();
  console.log('Server is running and available at:');
  
  for (const name of Object.keys(interfaces)) {
    for (const iface of interfaces[name] || []) {
      if (iface.family === 'IPv4' && !iface.internal) {
        console.log(`http://${iface.address}:${PORT}`);
      }
    }
  }
});

import express, { Request, Response } from 'express';
import { decryptionMsg, encryptionMsg } from './cryptoFunc'
import fs from 'fs';

const router = express.Router();

const publicKey = fs.readFileSync('public_key.pem', 'utf8');

router.get('/public_key_pc', (req: Request, res: Response) => {
    res.send(publicKey);
});

router.post('/decrypt', (req: Request, res: Response) => {
    const { data } = req.body;

    res.json({code: 1, data: decryptionMsg(data)});
});

router.post('/encryption', (req: Request, res: Response) => {
    const { key, data } = req.body;

    res.json({code: 1, data: encryptionMsg(key, data)});
});

export default router;

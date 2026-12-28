import crypto from 'crypto';
import fs from 'fs';
import { safeParseJSON } from './utils';

export function generateKey() {
    const { publicKey, privateKey } = crypto.generateKeyPairSync('rsa', {
        modulusLength: 4096,
        publicKeyEncoding: {
            type: 'spki',
            format: 'pem'
        },
        privateKeyEncoding: {
            type: 'pkcs8',
            format: 'pem'
        }
    });

    fs.writeFileSync('private_key.pem', privateKey);
    fs.writeFileSync('public_key.pem', publicKey);
}

// Key files are not stored in git, so create them on first start.
if (!fs.existsSync('private_key.pem') || !fs.existsSync('public_key.pem')) {
    generateKey();
}

export interface EncryptedData {
  key: string;
  data: string;
}

// ======= encryption_msg ENDPOINT ===========
export function encryptionMsg(publicRsaKey: string, message: string): { key: string; data: string } {
  const aesKey = crypto.randomBytes(32);
  
  const nonce = crypto.randomBytes(12);

  const cipher = crypto.createCipheriv('aes-256-gcm', aesKey, nonce);
  let encrypted = cipher.update(message, 'utf8', 'base64');
  encrypted += cipher.final('base64');
  
  const authTag = cipher.getAuthTag();

  const encryptedKeyBuffer = crypto.publicEncrypt({
    key: publicRsaKey,
    padding: crypto.constants.RSA_PKCS1_OAEP_PADDING,
    oaepHash: 'sha256'
  }, aesKey);
  const encryptedKey = encryptedKeyBuffer.toString('base64');

  const data = nonce.toString('base64') + '.' + authTag.toString('base64') + '.' + encrypted;
  console.log("good")
  return {
    key: encryptedKey,
    data: data,
  };
}

// ======= decryption_server ENDPOINT ===========
export async function decryptionMsg(encryptedData: EncryptedData): Promise<string> {
  encryptedData = safeParseJSON(encryptedData)
  const privateKey = fs.readFileSync('private_key.pem', 'utf8');
  if (!privateKey) {
    throw new Error('Private key is not available');
  }

  if (!encryptedData?.key || !encryptedData?.data) {
    throw new Error('Invalid encryptedData object');
  }

  let aesKey: Buffer;
  try {
    aesKey = crypto.privateDecrypt({
      key: privateKey,
      padding: crypto.constants.RSA_PKCS1_OAEP_PADDING,
      oaepHash: 'sha256'
    }, Buffer.from(encryptedData.key, 'base64'));
  } catch (err) {
    console.error("Error during RSA decryption:", err);
    throw new Error("Failed to decrypt AES key");
  }

  const parts = encryptedData.data.split('.');
  if (parts.length !== 3) {
    throw new Error('Invalid encrypted data format (expected 3 parts)');
  }

  const [nonceStr, authTagStr, encryptedMessage] = parts;

  if (!nonceStr || !authTagStr || !encryptedMessage) {
    throw new Error('Missing part(s) in encrypted data');
  }

  let nonce: Buffer;
  let authTag: Buffer;

  try {
    nonce = Buffer.from(nonceStr, 'base64');
    authTag = Buffer.from(authTagStr, 'base64');
  } catch (err) {
    console.error("Invalid base64 in nonce or authTag:", err);
    throw new Error('Base64 decoding failed');
  }

  try {
    const decipher = crypto.createDecipheriv('aes-256-gcm', aesKey, nonce);
    decipher.setAuthTag(authTag);

    let decrypted = decipher.update(encryptedMessage, 'base64', 'utf8');
    decrypted += decipher.final('utf8');

    return decrypted;
  } catch (err) {
    console.error("AES decryption error:", err);
    throw new Error('Failed to decrypt data');
  }
}

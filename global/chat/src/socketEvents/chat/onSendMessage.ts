import { Socket } from "socket.io";
import { Db } from "mongodb";
import { getMongoClient } from "../../models/mongoClient";
import { verifyAuth } from "../../utils/verifyAuth";
import { generateId } from "../../utils/generateId";
import { decryptionMsg, encryptionMsg } from "../../utils/cryptoFunc";
import { safeParseJSON } from "../../utils/utils";
import { getIO } from '../../main';
import { getServerIdToChat } from "../../utils/serverChats";
import { onSendMessage as onSendMessage1 } from "../../utils/sendCreateChat";

export function onSendMessage(socket: Socket): void {
  socket.on("send_message", async (data: { data: any, type: string, key: string }) => {
    try {
      const auth = verifyAuth(socket);
      if (!auth) return;

      let dataDec: any = await decryptionMsg(data.data, data.type);
      dataDec = safeParseJSON(dataDec);

      if (dataDec.typeChat === 'server') {
        let idServer = getServerIdToChat(dataDec.chatId);

        getIO().to(String(idServer)).emit("send_msg", {
          idChat: dataDec.chatId,
          from: socket.data.userId,
          idUserServer: socket.id,
          pubKey: dataDec.pubKey,
          message: dataDec.message
        });
      } else if (dataDec.typeChat === 'online') {
        const client = await getMongoClient();
        const db: Db = client.db("chats");

        const collection = db.collection<any>(dataDec.chatId);

        const messageToInsert = {
          _id: generateId(12),
          sender: dataDec.message.sender,
          content: dataDec.message.content,
          time: dataDec.message.time
        };

        await collection.insertOne(messageToInsert);

        onSendMessage1(await encryptionMsg(data.key, JSON.stringify(messageToInsert), data.type));
        // socket.emit("send_message_return", {
        //   code: 1,
        //   chatId: data.chatId,
        //   message: messageToInsert
        // });
      }
    } catch (error) {
      console.error("send_message error:", error);
      socket.emit("send_message_return", { code: 0, error: "server_error" });
    }
  });
}

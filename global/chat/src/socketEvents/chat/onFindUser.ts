import { Socket } from "socket.io";
import { getMongoClient } from "../../models/mongoClient";
import { verifyAuth } from "../../utils/verifyAuth";
import { Db } from "mongodb";

export function onFindUser(socket: Socket): void {
  socket.on("find_user", async (data: { name: string; id: string }) => {
    try {
      const auth = verifyAuth(socket);
      if (!auth) return;

      const client = await getMongoClient();

      const chatsDb: Db = client.db("chats");
      const chatCollection = chatsDb.collection<{ _id: string; participants?: string[] }>(data.id);
      const chatConfig = await chatCollection.findOne({ _id: "config" });

      const participants: string[] = chatConfig?.participants || [];

      const usersDb: Db = client.db("users");
      const foundIds: string[] = [];

      try {
        const collections = await usersDb.listCollections().toArray();

        for (const col of collections) {
          const collection = usersDb.collection<{ _id: string; name?: string }>(col.name);
          const configDoc = await collection.findOne({ _id: "config" });

          if (configDoc?.name) {
            const nameMatch = configDoc.name.toLowerCase().includes(data.name.toLowerCase());
            const notInParticipants = !participants.includes(col.name);

            if (nameMatch && notInParticipants) {
              foundIds.push(col.name);
            }
          }

          if (foundIds.length >= 10) {
            socket.emit("find_user", { code: 1, users: foundIds });
            return;
          }
        }

        socket.emit("find_user", { code: 1, users: foundIds });

      } catch (err) {
        console.error("DB error:", err);
        socket.emit("find_user", { code: 0, error: "db_error" });
      }
    } catch (error) {
      console.error("Server error:", error);
      socket.emit("find_user", { code: 0, error: "server_error" });
    }
  });
}

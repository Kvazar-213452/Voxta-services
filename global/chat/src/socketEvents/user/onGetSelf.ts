import { Socket } from 'socket.io';
import { getMongoClient } from '../../models/mongoClient';
import { verifyAuth } from '../../utils/verifyAuth';
import { Db } from 'mongodb';

export function onGetSelf(socket: Socket): void {
  socket.on('get_info_self', async (data: { type: string }) => {
    try {
      const auth = verifyAuth(socket);
      if (!auth) return;

      const client = await getMongoClient();
      const db: Db = client.db('users');
      const collection = db.collection<any>(socket.data.userId);

      const userConfig = await collection.findOne({ _id: 'config' });

      if (!userConfig) {
        socket.emit('get_info_self', { 
          code: 0,
          type: data.type
        });
        return;
      }

      socket.emit('get_info_self', {
        code: 1,
        user: transformUserData(userConfig),
        type: data.type
      });

    } catch (error) {
      socket.emit('get_info_self', {
        code: 0,
        error: 'server_error',
        type: data.type
      });
    }
  });
}

function transformUserData(user: Record<string, any>): Record<string, any> {
  return {
    avatar: user.avatar,
    desc: user.desc,
    name: user.name,
    id: user.id,
    time: user.time,
    password: user.password,
    chats: user.chats
  };
}

import { Socket } from 'socket.io';
import { verifyAuth } from '../../utils/verifyAuth';
import { getUserCodeFromId } from "../../services/friends";

export function onGetSelfFriendCode(socket: Socket): void {
  socket.on('get_info_self_frined_code', async (data: { type: string }) => {
    try {
      const auth = verifyAuth(socket);
      if (!auth) return;

      let res = await getUserCodeFromId(socket.data.userId);

      if (res.code) {
        socket.emit('get_info_self_frined_code', { 
          code: 0,
          type: data.type
        });
        return;
      } else {
        socket.emit('get_info_self_frined_code', {
            code: 1,
            code_fiend: res.data.codeVal,
            type: data.type
        });
      }
    } catch (error) {
      socket.emit('get_info_self_frined_code', {
        code: 0,
        error: 'server_error',
        type: data.type
      });
    }
  });
}
